structure selftest = struct
open HolKernel boolLib aiLib testutils
structure PublicD = hhLearnDelta
(* Legacy wire/error oracles retain their explicit V1 writer. New default
   workflow checks call PublicD directly, without this fixture override. *)
structure D = struct
  open PublicD
  val encode_snapshot = PublicD.test_encode_snapshot_v1
end
val _ = new_theory "task17_codec_fixture"
fun check label value = (tprint label; if value then OK () else die label)
val _ = check "codec fixture: colliding atoms preserve keys, tree and quotas"
  (D.test_atom_collisions ())
val _ = check "codec fixture: colliding recipes preserve keys, tree and quotas"
  (D.test_key_collisions ())
val _ = check "codec fixture: native hashes retain byte/step charges and slots"
  (D.test_hash_charges ())
fun compare_bytes (a,b) = let
  val n = Int.min (size a,size b)
  fun prefix i = if i=n then n else
    if String.sub(a,i)=String.sub(b,i) then prefix (i+1) else i+1
in if PolyML.pointerEq(a,b) then 0 else prefix 0 end
fun compare_cases n = let
  val a = String.implode (List.tabulate (n,fn _ => #"a"))
  fun changed i = String.substring(a,0,i) ^ "b" ^
    String.extract(a,i+1,NONE)
  val equal = String.implode (String.explode a)
in [(a,equal),(a,a ^ "b"),(a ^ "b",a)] @
   List.concat (map (fn i => [(a,changed i),(changed i,a)])
     (if n=0 then [] else [0,n div 2,n-1])) end
val comparator_pairs = List.concat (map compare_cases
  [0,1,2047,2048,2049,4095,4096,4097,8193]) @
  [("\000\255","\000\254"),("\255","\000")]
fun compare_parity pair = let
  val expected = String.compare pair
  val amount = compare_bytes pair
  val (native,uncharged) = D.test_compare false 0 0 pair
  val (metered,charges) = D.test_compare true amount 0 pair
in native=expected andalso null uncharged andalso metered=expected andalso
   foldl op+ 0 charges=amount andalso List.all (fn n => n<=2048) charges
end
val _ = check "codec fixture: native/chunked exact comparison and charges"
  (List.all compare_parity comparator_pairs)
val long_comparison = hd (compare_cases 8193)
val comparison_limited = ((D.test_compare true 8192 0 long_comparison; false)
  handle D.CodecFailure (D.Resource "comparison scan") => true)
val comparison_interrupted = ((D.test_compare true 8193 2 long_comparison;
  false) handle Interrupt => true)
val _ = check "codec fixture: chunk budget and interruption recover hooks"
  (comparison_limited andalso comparison_interrupted andalso
   D.test_compare_recovery false long_comparison andalso
   D.test_compare_recovery true long_comparison)
fun old_sequence tag fields = let
  fun frame s = Int.toString (size s) ^ ":" ^ s
in String.concat (map frame (tag::fields)) end
val sequence_cases = [("",[]), ("goal-dag",["", "a:b", "123"]),
  ("nodes",[String.implode (List.tabulate (10000,fn _ => #"x")), "0"])]
val _ = check "codec fixture: sequence frames match original bytes"
  (List.all (fn (tag,fields) =>
    D.test_sequence 0 tag fields = old_sequence tag fields) sequence_cases)
val sequence_at_limit = D.test_sequence 2147483644 "a" [] = "1:a"
val sequence_over_limit = ((D.test_sequence 2147483645 "a" []; false)
  handle D.CodecFailure (D.Resource "expanded bytes") => true)
val _ = D.test_set_sequence_probe (fn () => raise Interrupt)
val sequence_interrupted = ((D.test_sequence 0 "a" []; false)
  handle Interrupt => true)
val _ = D.test_set_sequence_probe (fn () => ())
val _ = check "codec fixture: sequence quota and interruption recover"
  (sequence_at_limit andalso sequence_over_limit andalso sequence_interrupted
   andalso D.test_sequence 0 "a" [] = "1:a")
datatype frame_result = FrameValues of string list | FrameError of D.codec_error
fun frame_result old initial s =
  (FrameValues (D.test_frames old initial s)
   handle D.CodecFailure e => FrameError e)
fun same_frames initial s =
  frame_result true initial s = frame_result false initial s
val max_digits = Int.toString (valOf Int.maxInt)
val frame_cases = ["", "0:", "1:a", "01:a", ":", "1:", "1:a0:",
  "+1:a", "~1:a", "-1:a", " 1:a", "1x:a", "1 :a", "0x:",
  max_digits ^ ":", max_digits ^ "0:", "0" ^ max_digits ^ "0:",
  max_digits ^ "0x:", "a" ^ max_digits ^ "0:"]
val frame_rng = ref 7
fun next_frame_rand n = (frame_rng := (!frame_rng * 25173 + 13849) mod 65536;
  !frame_rng mod n)
val frame_alphabet = "0123456789:+-~ ax"
fun random_frame () = String.implode (List.tabulate (next_frame_rand 30,
  fn _ => String.sub(frame_alphabet,next_frame_rand (size frame_alphabet))))
val random_frames = List.tabulate (4000,fn _ => random_frame ())
val valid_frames = List.tabulate (301,fn n =>
  old_sequence "goal" [String.implode (List.tabulate (n,fn _ => #"x")), ""])
val _ = check "codec fixture: frame parser matches old outcomes and quotas"
  (List.all (fn s => same_frames 0 s andalso
     same_frames (2147483647-size s) s andalso
     (size s=0 orelse same_frames (2147483648-size s) s))
     (frame_cases @ valid_frames @ random_frames))
(* Span inputs and expectations are fixed before executing either parser.
   The suffix is deliberately valid frame text: it must never complete a
   truncated frame or extend a container beyond its checked boundary. *)
val span_payloads = frame_cases @ ["3:a\000\255", "0:0:", "1::", "2:ab"] @
  map (fn n => old_sequence "goal" [String.implode
    (List.tabulate(n,fn _ => #"x")),""]) [0,1,300]
fun span_parity text = let
  val owner = "prefix" ^ text ^ "1:z0:"
  fun run initial = D.test_span_frame_parity initial owner 6 (size text)
in run 0 andalso run (2147483647-size text) andalso
   (size text=0 orelse run (2147483648-size text)) end
val _ = check "codec fixture: spans match owned outcomes and byte debits"
  (List.all span_parity span_payloads)
val span_boundary_cases = [("xx1:a1:z",2,2),("xx10:abcdefghij0:",2,1),
  ("pre1:a0:",3,3),("pre0:3:abc",3,2),("pre3:a\000\2555:other",3,5)]
val _ = check "codec fixture: spans cannot consume following owner frames"
  (List.all (fn (owner,start,len) =>
     D.test_span_frame_parity 0 owner start len) span_boundary_cases)
val _ = check "codec fixture: invalid span ranges reject before arithmetic"
  (D.test_span_bounds ())
datatype nat_result = NatValue of int | NatError of D.codec_error
fun nat_result action = (NatValue (action ())
  handle D.CodecFailure error => NatError error)
val above_max_digits = IntInf.toString
  (IntInf.fromInt (valOf Int.maxInt)+1)
val nat_cases = ["", "0", "1", "9", "10", "00", "01", "000", "1x",
  "1 ", "~0", "~1", "-1", "+1", "+0", " 0", "\t\n1", " ", "\000",
  "0x10", "0XFF", "0o7", "0b1", "1_0", "1\000", "\255", max_digits,
  above_max_digits, max_digits ^ "0", above_max_digits ^ "x",
  "0" ^ above_max_digits, "+" ^ above_max_digits, " " ^ above_max_digits,
  "\t" ^ above_max_digits, "~" ^ above_max_digits, "-" ^ above_max_digits,
  "~" ^ above_max_digits ^ "0", max_digits ^ "x", "x" ^ above_max_digits]
val canonical_nats = List.tabulate (2048,Int.toString)
fun same_nat text = let
  val expected = nat_result (fn () => D.test_nat true text)
  val surrounded = "outside" ^ text ^ ":ignored"
  val a = size "outside" and b = size "outside"+size text
in nat_result (fn () => D.test_nat false text)=expected andalso
   nat_result (fn () => D.test_decimal_slice true surrounded a b)=expected
   andalso nat_result (fn () =>
     D.test_decimal_slice false surrounded a b)=expected end
val _ = check "codec fixture: shared decimal nat/slices match frozen scanner"
  (List.all same_nat (nat_cases @ canonical_nats @ random_frames))
val _ = check "codec fixture: decimal overflow precedes malformed suffix"
  (nat_result (fn () => D.test_nat false (above_max_digits ^ "x")) =
     NatError (D.Resource "arithmetic overflow") andalso
   nat_result (fn () => D.test_nat false (" " ^ above_max_digits)) =
     NatError (D.Resource "arithmetic overflow") andalso
   nat_result (fn () => D.test_nat false ("0" ^ above_max_digits)) =
     NatError (D.Resource "arithmetic overflow") andalso
   nat_result (fn () => D.test_nat false (max_digits ^ "x")) =
     NatError (D.Malformed "integer") andalso
   nat_result (fn () => D.test_nat false max_digits) =
     NatValue (valOf Int.maxInt))
val signed_integer_cases = nat_cases @ canonical_nats @ random_frames @
  List.tabulate (2048,fn n => Int.toString (~n)) @
  [Int.toString (valOf Int.minInt),
   IntInf.toString (IntInf.fromInt (valOf Int.minInt)-1),
   "~0", "~01", "~1x", "-0", "-01", "  ~1", "~" ^ max_digits ^ "x"]
val _ = check "codec fixture: feature integers match signed scanner outcomes"
  (List.all (fn text =>
    nat_result (fn () => D.test_canonical_int false text) =
    nat_result (fn () => D.test_canonical_int true text)) signed_integer_cases)
val _ = check "codec fixture: feature integer boundaries retain exact errors"
  (D.test_canonical_int false (Int.toString (valOf Int.minInt)) =
     valOf Int.minInt andalso
   D.test_canonical_int false max_digits = valOf Int.maxInt andalso
   nat_result (fn () => D.test_canonical_int false (max_digits ^ "x")) =
     NatError (D.Malformed "noncanonical integer") andalso
   nat_result (fn () => D.test_canonical_int false (above_max_digits ^ "x")) =
     NatError (D.Resource "arithmetic overflow"))
fun row_bytes values = String.implode (map Char.chr values)
fun row_pack n = row_bytes (map (fn divisor => (n div divisor) mod 256)
  [16777216,65536,256,1])
fun row_scalar legacy number wire stop initial = D.test_row_scalar
  {legacy=legacy,number=number,wire=wire,stop=stop,initial=initial}
fun row_window legacy number payload window =
  row_scalar legacy number ("prefix" ^ payload ^ "999suffix") (6+window) 6
val row_rng = ref 11
fun row_rand () = (row_rng := (!row_rng*109+1021) mod 65536; !row_rng mod 256)
val row_word_payloads = map row_bytes
  [[0,0,0,0],[0,0,0,1],[0,0,1,0],[0,1,0,0],[1,0,0,0],
   [127,255,255,255],[128,0,0,0],[255,255,255,255]] @
  List.tabulate (512,fn _ => row_bytes (List.tabulate (4,fn _ => row_rand ())))
val _ = check "codec fixture: direct row words match frozen reader and windows"
  (List.all (fn payload => List.all (fn window =>
     row_window false false payload window =
     row_window true false payload window) [0,1,2,3,4]) row_word_payloads
   andalso
   List.all (fn (payload,value) =>
     row_window false false payload 4=(D.RowValue value,10))
     (map (fn (bytes,n) => (row_bytes bytes,n))
       [([0,0,0,0],0),([0,0,0,1],1),([0,0,1,0],256),
        ([0,1,0,0],65536),([1,0,0,0],16777216)]))
fun row_number_payload text = row_pack (size text) ^ text
val _ = check "codec fixture: numeric row slices preserve signed scalar results"
  (List.all (fn text => let
    val payload = row_number_payload text
    val expected = case nat_result (fn () => D.test_canonical_int false text) of
        NatValue n => D.RowValue n | NatError error => D.RowError error
    val direct = row_window false true payload (size payload)
  in direct=row_window true true payload (size payload) andalso
     direct=(expected,6+size payload) end) signed_integer_cases)
val row_short_payload = row_pack 1 ^ "1"
val row_overflow_payload = row_number_payload (above_max_digits ^ "0")
val _ = check "codec fixture: row bounds precede numeric overflow and suffixes"
  (row_window false true row_short_payload 5=(D.RowValue 1,11) andalso
   row_window false true row_overflow_payload (size row_overflow_payload-1) =
     (D.RowError (D.Malformed "truncated"),10) andalso
   row_window false true row_overflow_payload 3 =
     (D.RowError (D.Malformed "truncated"),6) andalso
   List.all (fn payload => List.all (fn window =>
      row_window false true payload window=row_window true true payload window)
      [0,1,2,3,size payload-1,size payload])
     (map row_number_payload ["", "1", "~1", "01", max_digits,
       above_max_digits, "~" ^ above_max_digits]))
fun row_scalar_interrupt legacy number stage = let
  val _ = D.test_set_row_probe
    (fn (at,_) => if at=stage then raise Interrupt else ())
  val payload = if number then row_short_payload else row_bytes [0,0,0,1]
  val result = row_window legacy number payload (size payload)
  val _ = D.test_set_row_probe (fn _ => ())
in result end
val _ = check "codec fixture: direct scalar Interrupt preserves cursor handoff"
  (List.all (fn (number,stage,position) =>
    row_scalar_interrupt false number stage=(D.RowInterrupt,position) andalso
    row_scalar_interrupt true number stage=(D.RowInterrupt,position))
    [(false,"word-before",6),(false,"word-after",10),
     (true,"number-before",10),(true,"number-after",11)])
fun ctx compatibility = D.context {environment = Context.snapshot (),
  compatibility = compatibility, schema = "fixture-schema",
  facts = [("a",TRUTH), ("alias",TRUTH)]}
val old = ctx "old-session"
val now = ctx "new-session"
fun obs c provenance = case D.human c
  {subject = D.Anonymous, theorem = TRUTH, features = ["f","g"],
   dependencies = SOME ["a","alias"], original_count = 2, definition = false,
   provenance = provenance} of D.Verified x => x
   | _ => raise Fail "observation"
val initial = #state (D.add {epoch = 0, observation = obs old "first"}
  (D.empty old))
val first = SOME (hhAuthority.fixture "first")
val second = SOME (hhAuthority.fixture "second")
val wire = D.encode_snapshot first initial
val loaded = D.decode_snapshot {context = now, authority = second} wire
val _ = check "codec fixture: positive certified activation"
  (#active (D.usage (D.snapshot_projection loaded)) = 1)
(* One anonymous goal with no premises needs one combined validation. *)
val direct_observation = case D.human old
  {subject=D.Anonymous,theorem=TRUTH,features=["direct"],
   dependencies=SOME [],original_count=0,definition=false,
   provenance="combined"} of
    D.Verified value => value | _ => raise Fail "combined observation"
val direct_state = #state (D.add {epoch=0,observation=direct_observation}
  (D.empty old))
val direct_round = D.decode_snapshot {context=now,authority=second}
  (D.encode_snapshot first direct_state)
val (_,direct_misses,_) = D.test_goal_stats ()
val _ = check "codec fixture: eligible anonymous goal validates once"
  (direct_misses=1 andalso
   #active (D.usage (D.snapshot_projection direct_round))=1)
val _ = check "codec fixture: combined pass checks both descriptor arities"
  (D.test_dual_arity_rejects true andalso D.test_dual_arity_rejects false andalso
   D.test_neutral_arity_rejects ())
val _ = check "codec fixture: combined goal obeys bounded work"
  (D.test_goal_budget_rejects ())
(* Native caches are exact per-recipe and per-goal, including distinct
   polymorphic instances. Neutral checks define the canonical goal directly. *)
val cache_x = mk_var ("cache_x",alpha)
val cache_b = mk_var ("cache_b",bool)
val cache_c = mk_var ("cache_c",bool)
val cache_poly = mk_eq (cache_x,cache_x)
val cache_bool = mk_eq (T,T)
val cache_repeated = mk_conj (cache_poly,
  mk_conj (cache_bool,mk_conj (cache_poly,cache_bool)))
val cache_function = mk_abs (cache_x,
  mk_abs (cache_b,mk_eq (cache_x,cache_x)))
val cache_application = mk_comb (mk_comb (cache_function,cache_x),T)
val cache_binders = mk_eq (mk_abs (cache_b,cache_b),
                          mk_abs (cache_c,cache_c))
val cache_goals = [([],cache_repeated),
  ([],mk_conj (cache_application,cache_application)),([],cache_binders)]
fun native_counts goal = let
  val (types,consts,type_hits,const_hits,expected_types,expected_consts) =
    D.test_native_goal true goal
in types=expected_types andalso consts=expected_consts andalso
   type_hits>0 andalso const_hits=consts andalso
   D.test_native_stores ()=(types,consts)
end
val _ = check "codec fixture: live type recipes and constant instances validate once"
  (List.all native_counts cache_goals)
val (neutral_types,neutral_consts,neutral_th,neutral_ch,_,_) =
  D.test_native_goal false (hd cache_goals)
val _ = check "codec fixture: neutral goals construct no native cache"
  (neutral_types=0 andalso neutral_consts=0 andalso
   neutral_th=0 andalso neutral_ch=0 andalso D.test_native_stores ()=(0,0))
val _ = D.test_native_goal true ([],T)
val truth_type_debits = D.test_native_debits ()
val _ = D.test_native_goal true ([],mk_eq (T,T))
val equality_type_debits = D.test_native_debits ()
val _ = check "codec fixture: constant validation precharges unfolded cached type work"
  (truth_type_debits=[1] andalso equality_type_debits=[5,1])
(* Safe shallow live type construction is linear in recipe nodes/edges.
   Reject exponential kernel constant matching on its prepaid unfolded fuel. *)
fun shared_type_goal levels = let
  fun frame s = Int.toString (size s) ^ ":" ^ s
  fun seq tag fields = String.concat (map frame (tag::fields))
  fun number n = Int.toString n
  val base = seq "t" ["min","bool"]
  val shared = List.tabulate (levels,fn j =>
    seq "t" ["min","fun",number j,number j])
  val inner = levels+1 and outer = levels+2 and constant = levels+3
  val variable = levels+4 and first_app = levels+5 and result = levels+6
  val nodes = base :: shared @
    [seq "t" ["min","fun",number levels,"0"],
     seq "t" ["min","fun",number levels,number inner],
     seq "C" ["min","=",number outer],
     seq "F" ["cache_shared_x",number levels],
     seq "A" [number constant,number variable],
     seq "A" [number first_app,number variable]]
in seq "goal-dag" [seq "nodes" nodes,seq "hyp" [],number result] end
val _ = D.test_native_text 1000000 (shared_type_goal 3)
val _ = check "codec fixture: shared edges retain old logical debit"
  (D.test_native_debits ()=[33])
val shared_small = shared_type_goal 3
val shared_expansion = D.test_native_bound 4000000 shared_small
val shared_exact = D.test_native_bound shared_expansion shared_small
val shared_over = ((D.test_native_bound (shared_expansion-1) shared_small;
  false) handle D.CodecFailure (D.Resource "expansion work") => true)
val _ = check "codec fixture: prepaid types obey exact expansion bound"
  (shared_expansion>0 andalso shared_exact=shared_expansion andalso shared_over)
fun rejects_before_kernel levels = let
  val attempts = ref 0
  val _ = D.test_native_probe (fn at => if at="constant" then
    (attempts := !attempts+1; raise Fail "unexpected constant matcher") else ())
  val outcome = Exn.capture (fn () =>
    D.test_native_text 1000000 (shared_type_goal levels)) ()
  val _ = D.test_native_probe (fn _ => ())
  val rejected = case outcome of
      Exn.Exn (D.CodecFailure (D.Resource "expansion work")) => true
    | Exn.Exn Interrupt => raise Interrupt | _ => false
  val (types,constants) = D.test_native_stores ()
in rejected andalso !attempts=0 andalso types=levels+3 andalso constants=0
   andalso D.test_native_debits ()=[4000001] end
val _ = check "codec fixture: shared type expansion rejects before matching"
  (List.all rejects_before_kernel [64,256,2048] andalso
   native_counts (hd cache_goals))
fun native_cancel stage = let
  val _ = D.test_native_probe (fn at =>
    if at=stage then raise Interrupt else ())
  val cancelled = ((D.test_native_goal true ([],T); false)
    handle Interrupt => true)
  val stores = D.test_native_stores ()
  val _ = D.test_native_probe (fn _ => ())
  val recovered = native_counts (hd cache_goals)
in cancelled andalso (case stage of
     "type" => stores=(0,0) | "type-store" => stores=(0,0)
   | "constant" => stores=(1,0) | "constant-check" => stores=(1,0)
   | _ => false) andalso recovered end
val _ = check "codec fixture: cancelled native construction stays local"
  (List.all native_cancel ["type","type-store","constant","constant-check"])
val before_native_failure = D.encode_retained loaded
val _ = D.test_native_probe (fn at =>
  if at="constant-check" then raise Fail "native fixture failure" else ())
val failed_native_decode = ((D.decode_snapshot
  {context=now,authority=second} wire; false)
  handle D.CodecFailure (D.Malformed "native fixture failure") => true)
val _ = D.test_native_probe (fn _ => ())
val after_native_failure = D.decode_snapshot
  {context=now,authority=second} wire
val _ = check "codec fixture: failed native construction publishes no state"
  (failed_native_decode andalso D.encode_retained loaded=before_native_failure
   andalso D.encode_retained after_native_failure=wire andalso
   D.premise_counts (D.snapshot_projection after_native_failure)=
     D.premise_counts (D.snapshot_projection loaded) andalso
   D.document_counts (D.snapshot_projection after_native_failure)=
     D.document_counts (D.snapshot_projection loaded))

(* Different goal texts share live instances without sharing whole-goal
   validation. Constructor counters are distinct from mandatory readbacks. *)
val live_texts = map (fn n => D.test_goal_text
  ([mk_var ("live_h" ^ Int.toString n,bool)],T)) [0,1,2]
fun live_options enabled entries bytes current =
  {enabled=enabled,entries=entries,bytes=bytes,current=current}
fun live_run enabled texts = D.test_live_goals
  (live_options enabled 4096 33554432 (fn () => true)) texts
val live_plain = live_run false live_texts
val live_shared = live_run true live_texts
type live_counts = {types:int,constants:int,type_checks:int,
  constant_checks:int,debits:IntInf.int list}
fun live_checks (a:live_counts,b:live_counts) =
  #type_checks a = #type_checks b andalso
  #constant_checks a = #constant_checks b andalso #debits a = #debits b
val _ = check "codec fixture: distinct goals reuse exact live instances"
  (#types live_plain=3 andalso #constants live_plain=3 andalso
   #types live_shared=1 andalso #constants live_shared=1 andalso
   live_checks (live_plain,live_shared))
val live_poly_texts = map D.test_goal_text
  [([],mk_eq(T,T)),([],mk_eq(cache_x,cache_x)),
   ([mk_var("live_poly_h",bool)],mk_eq(T,T))]
val live_poly_plain = live_run false live_poly_texts
val live_poly_shared = live_run true live_poly_texts
val _ = check "codec fixture: polymorphic live instances keep exact keys"
  (#constants live_poly_plain=5 andalso #constants live_poly_shared=3 andalso
   #types live_poly_shared < #types live_poly_plain andalso
   live_checks (live_poly_plain,live_poly_shared))
val live_wide_type = Type.mk_vartype (String.implode
  (List.tabulate(1024,fn _ => #"w")))
val live_wide_var = mk_var("live_wide_x",live_wide_type)
val live_wide_texts = map (fn n => D.test_goal_text
  ([mk_var("live_wide_h" ^ Int.toString n,bool)],
   mk_eq(live_wide_var,live_wide_var))) [0,1]
val live_wide_plain = live_run false live_wide_texts
val live_wide_small = D.test_live_goals
  (live_options true 4096 512 (fn () => true)) live_wide_texts
val _ = check "codec fixture: weighted live keys fall back before retention"
  (#constants live_wide_small=2 andalso
   live_checks(live_wide_plain,live_wide_small))
val live_full = D.test_live_goals
  (live_options true 1 33554432 (fn () => true)) live_texts
val live_zero = D.test_live_goals
  (live_options true 0 33554432 (fn () => true)) live_texts
val _ = check "codec fixture: full live memo uses ordinary construction"
  (#types live_full=1 andalso #constants live_full=3 andalso
   #types live_zero=3 andalso #constants live_zero=3 andalso
   live_checks(live_full,live_plain) andalso live_checks(live_zero,live_plain))
val live_many = map (fn n => D.test_goal_text
  ([mk_var("live_many" ^ Int.toString n,bool)],T))
  (List.tabulate(10,fn i => i))
val live_small = D.test_live_budget 16 (fn () => D.test_live_goals
  (live_options true 4096 135 (fn () => true)) live_many)
val live_many_plain = live_run false live_many
val _ = check "codec fixture: live bookkeeping budget falls back safely"
  (#types live_small > 1 andalso #types live_small < #types live_many_plain
   andalso #constants live_small=10 andalso
   live_checks(live_small,live_many_plain))
fun live_drift () = let
  val pending = ref false and armed = ref true and failures = ref 0
  fun current () = if !pending then
    (pending := false; failures := !failures+1; false) else true
  val _ = D.test_native_probe (fn at =>
    if at="constant-check" andalso !armed then
      (armed := false; pending := true) else ())
  val result = Exn.capture (fn () => D.test_live_goals
    (live_options true 4096 33554432 current) live_texts) ()
  val _ = D.test_native_probe (fn _ => ())
in case result of Exn.Res counters => !failures=1 andalso
     #types counters=3 andalso #constants counters=3 andalso
     live_checks(counters,live_plain)
   | Exn.Exn e => raise e end
val _ = check "codec fixture: live fence failure permanently disables reuse"
  (live_drift ())
fun live_cancel stage = let
  val _ = D.test_native_probe
    (fn at => if at=stage then raise Interrupt else ())
  val result = Exn.capture (fn () => live_run true live_texts) ()
  val _ = D.test_native_probe (fn _ => ())
  val recovered = live_run true live_texts
in (case result of Exn.Exn Interrupt => true | _ => false) andalso
   #types recovered=1 andalso #constants recovered=1 andalso
   live_checks(recovered,live_plain) end
val _ = check
  "codec fixture: interrupted live memo never escapes its decoder"
  (List.all live_cancel ["type","type-store","constant","constant-check"])

(* Fixed language corpus: expectations precede both implementations' runs.
   The old oracle is the corrected 2647f4c8e4 validator, fixture-only. *)
fun goal_seq tag fields = let
  fun frame s = Int.toString (size s) ^ ":" ^ s
in String.concat (map frame (tag::fields)) end
fun raw_goal nodes hyps result = goal_seq "goal-dag"
  [goal_seq "nodes" (map (fn tag::fields => goal_seq tag fields
    | [] => "") nodes),goal_seq "hyp" hyps,result]
fun live_shared_hyp text = let
  val (nodes,result) = case D.test_frames false 0 text of
      ["goal-dag",ns,_,r] => (case D.test_frames false 0 ns of
          "nodes"::xs => (map (D.test_frames false 0) xs,r)
        | _ => raise Fail "shared nodes")
    | _ => raise Fail "shared goal"
  fun shift n = let val i = valOf (Int.fromString n)
    in Int.toString (if i=0 then 0 else i+1) end
  fun node ("t"::thy::name::args) = "t"::thy::name::map shift args
    | node ["C",thy,name,t] = ["C",thy,name,shift t]
    | node ["F",name,t] = ["F",name,shift t]
    | node ["A",f,x] = ["A",shift f,shift x]
    | node _ = raise Fail "shared fixture node"
in raw_goal (hd nodes :: ["F","live_prepaid_h","0"] :: map node (tl nodes))
     ["1"] (shift result) end
val live_prepaid_texts = [shared_small,live_shared_hyp shared_small]
val live_prepaid = live_run true live_prepaid_texts
val live_prepaid_plain = live_run false live_prepaid_texts
val _ = check "codec fixture: live constant hits retain unfolded precharge"
  (#constants live_prepaid=1 andalso #constant_checks live_prepaid=2 andalso
   #debits live_prepaid=[33,33] andalso
   live_checks(live_prepaid,live_prepaid_plain))
val gb = ["t","min","bool"]
val gt = ["C","bool","T","0"]
fun unknown_type thy name = raw_goal
  [["t",thy,name],gb,["t","min","fun","0","1"],
   ["F","f","2"],["F","x","0"],["A","3","4"]] [] "5"
val goal_language_cases =
  [("truth",raw_goal [gb,gt] [] "1",true,true),
   ("free Boolean",raw_goal [gb,["F","p","0"]] [] "1",true,true),
   ("bound identity application",raw_goal
      [gb,["B","0","0"],["L","0","1"],["F","p","0"],
       ["A","2","3"]] [] "4",true,true),
   ("forward reference",raw_goal [gb,["C","bool","T","2"]]
      [] "1",false,false),
   ("out of range reference",raw_goal [gb,["C","bool","T","99"]]
      [] "1",false,false),
   ("noncanonical reference",raw_goal [gb,["C","bool","T","00"]]
      [] "1",false,false),
   ("negative reference",raw_goal [gb,["C","bool","T","~1"]]
      [] "1",false,false),
   ("type sort",raw_goal [gb,["F","p","0"],["C","bool","T","1"]]
      [] "2",false,false),
   ("term sort",raw_goal [gb,["L","0","0"]] [] "1",false,false),
   ("duplicate recipe",raw_goal [gb,gt,gt] [] "2",false,false),
   ("unreachable recipe",raw_goal [gb,["C","bool","F","0"],gt]
      [] "2",false,false),
   ("hypothesis order",raw_goal [gb,gt,["C","bool","F","0"]]
      ["1","2"] "1",false,false),
   ("duplicate hypothesis",raw_goal [gb,gt] ["1","1"] "1",false,false),
   ("node postorder",raw_goal [gb,gt,["C","bool","F","0"]]
      ["2"] "1",false,false),
   ("nonBoolean root",raw_goal [["v","'a"],["F","x","0"]]
      [] "1",false,false),
   ("nonfunction application",raw_goal [gb,gt,["A","1","1"]]
      [] "2",false,false),
   ("domain mismatch",raw_goal [gb,["v","'a"],
      ["t","min","fun","1","0"],["F","f","2"],["F","p","0"],
      ["A","3","4"]] [] "5",false,false),
   ("unbound index",raw_goal [gb,["B","0","0"]] [] "1",false,false),
   ("mistyped bound index",raw_goal [gb,["v","'a"],["B","0","0"],
      ["L","1","2"],["F","x","1"],["A","3","4"]]
      [] "5",false,false),
   ("inconsistent arity",raw_goal [gb,["t","min","fun","0"],
      ["t","min","fun","0","0"],gt] [] "3",false,false),
   ("unknown free-only type",unknown_type "absent" "absent",true,false),
   ("empty type theory",unknown_type "" "bool",true,false),
   ("empty type name",unknown_type "min" "",true,false),
   ("unknown constant",raw_goal [gb,["C","absent","absent","0"]]
      [] "1",true,false),
   ("empty constant theory",raw_goal [gb,["C","","T","0"]]
      [] "1",true,false),
   ("empty constant name",raw_goal [gb,["C","min","","0"]]
      [] "1",true,false),
   ("invalid polymorphic instance",raw_goal [gb,["C","min","=","0"]]
      [] "1",true,false),
   ("node shape",raw_goal [gb,["unknown","0"]] [] "1",false,false),
   ("root integer",raw_goal [gb,gt] [] "01",false,false),
   ("frame syntax","08:goal-dag",false,false)]
fun goal_accepts legacy active text =
  ((D.test_validate_goal legacy active text; true)
   handle D.CodecFailure (D.Malformed _) => false)
val oracle_context = D.context {environment=Context.snapshot (),
  compatibility="oracle-target",schema="oracle-schema",facts=[]}
val oracle_last_error = ref ""
fun public_goal_accepts legacy active text = let
  val wire = D.test_goal_snapshot text
  fun run () = let val loaded = D.decode_snapshot
      {context=oracle_context,authority=if active then second else NONE} wire
    in D.encode_retained loaded=wire andalso
       #active (D.usage (D.snapshot_projection loaded))=(if active then 1 else 0)
    end
in (if legacy then D.test_legacy_validation run else run ())
   handle D.CodecFailure (D.Malformed why) =>
     (oracle_last_error := why; false) end
fun language_case (name,text,neutral,active) = let
  fun results old = [goal_accepts old false text,goal_accepts old true text,
    public_goal_accepts old false text,public_goal_accepts old true text]
  val actual = map results [false,true]
  val expected = [neutral,active,neutral,active]
  val passed = List.all (fn values => values=expected) actual
  val _ = if passed then () else print ("language mismatch " ^ name ^ ": " ^
    String.concatWith " / " (map (String.concatWith "," o map Bool.toString)
      actual) ^ " public error=" ^ !oracle_last_error ^ "\n")
in check ("codec language: " ^ name) passed end
val _ = app language_case goal_language_cases
(* Warm shared native types/instances before each malformed next goal. Both
   paths must report the same error at the original validation position. *)
fun live_outcome enabled text =
  (ignore (live_run enabled (live_poly_texts @ [text])); NONE)
  handle D.CodecFailure error => SOME error
val _ = check "codec fixture: live hits retain malformed-goal error ordering"
  (List.all (fn (_,text,_,_) =>
    live_outcome true text=live_outcome false text) goal_language_cases)
val odd_type = Type.mk_vartype ""
val odd_x = mk_var ("",odd_type)
val odd_function = mk_var ("f",odd_type --> bool)
val oracle_valid_goals = cache_goals @
  [([],mk_comb (odd_function,odd_x)),([cache_b,cache_c],cache_b),
   ([],mk_eq (mk_abs (cache_x,mk_abs (cache_x,cache_x)),
              mk_abs (cache_x,mk_abs (cache_x,cache_x))))]
val _ = check "codec language: kernel goals match corrected roundtrip oracle"
  (List.all (fn goal => let val text = D.test_goal_text goal in
      List.all (fn legacy => goal_accepts legacy true text andalso
        public_goal_accepts legacy true text) [false,true]
    end) oracle_valid_goals)
(* If an earlier proof of a document has an unavailable premise, it must
   stay inactive; a later proof of the same document may still activate. *)
fun mixed_context compatibility facts = D.context
  {environment=Context.snapshot (),compatibility=compatibility,
   schema="fixture-schema",facts=facts}
val mixed_source = mixed_context "mixed-source" [("a",TRUTH),("z",TRUTH)]
val mixed_target = mixed_context "mixed-target" [("z",TRUTH)]
fun mixed_observation premise = case D.human mixed_source
  {subject=D.Anonymous,theorem=TRUTH,features=["mixed"],
   dependencies=SOME [premise],original_count=1,definition=false,
   provenance=premise} of D.Verified x => x | _ => raise Fail "mixed proof"
val mixed_a = #state (D.add {epoch=0,observation=mixed_observation "a"}
  (D.empty mixed_source))
val mixed_z = #state (D.add {epoch=0,observation=mixed_observation "z"}
  mixed_a)
val mixed_restored = D.decode_snapshot {context=mixed_target,authority=second}
  (D.encode_snapshot first mixed_z)
val _ = check "codec fixture: missing premise then same document activates"
  (#observations (D.snapshot_retained_usage mixed_restored)=2 andalso
   #active (D.usage (D.snapshot_projection mixed_restored))=1 andalso
   D.snapshot_inactive_count mixed_restored=1)

val saved_observation = case D.human old
  {subject=D.Saved "a",theorem=TRUTH,features=["f","g"],
   dependencies=SOME ["a","alias"],original_count=2,definition=false,
   provenance="saved source"} of
    D.Verified value => value | _ => raise Fail "saved observation"
val saved_state = #state (D.add {epoch=0,observation=saved_observation}
  (D.empty old))
val saved_wire = D.encode_snapshot first saved_state
val _ = D.test_reset_active_goals ()
val saved_loaded = D.decode_snapshot {context=now,authority=second} saved_wire
val _ = check "codec fixture: saved subject rebinds with checked features"
  (#active (D.usage (D.snapshot_projection saved_loaded)) = 1 andalso
   D.encode_retained saved_loaded = saved_wire andalso D.test_active_goals ()=0)
val changed_saved = mixed_context "new-session"
  [("a",FALSITY),("alias",TRUTH)]
val changed_saved_load = D.decode_snapshot
  {context=changed_saved,authority=second} saved_wire
val _ = check "codec fixture: changed saved binding remains inactive"
  (#active (D.usage (D.snapshot_projection changed_saved_load))=0 andalso
   D.snapshot_inactive_count changed_saved_load=1 andalso
   D.encode_retained changed_saved_load=saved_wire)
(* The entire premise set is checked before any target activation.  This
   applies equally to saved subjects and to earlier available premises. *)
val saved_mixed_source = mixed_context "saved-mixed-source"
  [("s",TRUTH),("a",TRUTH),("z",TRUTH)]
val saved_mixed_target = mixed_context "saved-mixed-target"
  [("s",TRUTH),("a",TRUTH)]
fun whole_mixed subject = case D.human saved_mixed_source
  {subject=subject,theorem=TRUTH,features=["saved-mixed"],
   dependencies=SOME ["a","z"],original_count=2,definition=false,
   provenance="mixed availability"} of
    D.Verified x => x | _ => raise Fail "saved mixed observation"
fun mixed_wire_for subject = D.encode_snapshot first
  (#state (D.add {epoch=0,observation=whole_mixed subject}
    (D.empty saved_mixed_source)))
val saved_mixed_wire = mixed_wire_for (D.Saved "s")
val anonymous_mixed_wire = mixed_wire_for D.Anonymous
fun retained_inactive data = let
  val result = D.decode_snapshot
    {context=saved_mixed_target,authority=second} data
  in #active (D.usage (D.snapshot_projection result))=0 andalso
     D.snapshot_inactive_count result=1 andalso D.encode_retained result=data
  end
val _ = check "codec fixture: saved subject and mixed premises stay inactive"
  (retained_inactive saved_mixed_wire)
val _ = check "codec fixture: earlier available premise cannot activate"
  (retained_inactive anonymous_mixed_wire)

(* Compare the one-owner projection against the general owner-union path:
   the second retained group is deliberately inactive for this authority. *)
val other_context = ctx "unavailable-session"
val mixed_transition = D.add {epoch=0,observation=obs other_context "inactive"}
  initial
val _ = check "codec fixture: mixed source retains incompatible owner"
  (case #outcome mixed_transition of D.Incompatible _ => true | _ => false)
val selective = SOME (hhAuthority.fixture "old-only")
val single_selective = D.decode_snapshot {context=now,authority=selective} wire
val mixed_wire = D.encode_snapshot first (#state mixed_transition)
val mixed_selective = D.decode_snapshot {context=now,authority=selective}
  mixed_wire
val single_projection = D.snapshot_projection single_selective
val mixed_projection = D.snapshot_projection mixed_selective
fun same_projection left right =
  D.usage left = D.usage right andalso
  D.premise_counts left = D.premise_counts right andalso
  D.document_counts left = D.document_counts right andalso
  D.observation_entries left = D.observation_entries right andalso
  D.encode_snapshot first left = D.encode_snapshot first right
val _ = check "codec fixture: fast projection equals forced general path"
  (same_projection single_projection (D.test_project_general single_selective)
   andalso same_projection mixed_projection
     (D.test_project_general mixed_selective))
val _ = check "codec fixture: one-owner projection equals general union"
  (D.usage single_projection = D.usage mixed_projection andalso
   D.premise_counts single_projection = D.premise_counts mixed_projection
   andalso D.document_counts single_projection =
     D.document_counts mixed_projection
   andalso D.observation_entries single_projection =
     D.observation_entries mixed_projection andalso
   D.snapshot_inactive_count mixed_selective = 1)
val single_again = D.decode_snapshot {context=now,authority=selective} wire
val reset_single = D.stored_reset single_selective
val _ = check "codec fixture: fast projection has fresh lineage and reset fence"
  (not (PolyML.pointerEq (D.lineage single_projection,
                          D.lineage (D.snapshot_projection single_again)))
   andalso PolyML.pointerEq (D.lineage single_projection,
                             D.lineage (D.snapshot_projection reset_single))
   andalso D.epoch (D.snapshot_projection reset_single) =
     D.epoch single_projection + 1)
val all_inactive_one = D.decode_snapshot {context=now,authority=NONE} wire
val all_inactive_many = D.decode_snapshot
  {context=now,authority=NONE} mixed_wire
val _ = check "codec fixture: inactive fast projection equals general path"
  (same_projection (D.snapshot_projection all_inactive_one)
     (D.test_project_general all_inactive_one))
val _ = check "codec fixture: inactive-only owner projection stays empty"
  (#active (D.usage (D.snapshot_projection all_inactive_one)) = 0 andalso
   #active (D.usage (D.snapshot_projection all_inactive_many)) = 0 andalso
   D.snapshot_inactive_count all_inactive_one = 1 andalso
   D.snapshot_inactive_count all_inactive_many = 2)
val duplicate = D.stored_add {epoch = 0, observation = obs now "second origin",
  authority = second} loaded
val round = D.decode_snapshot {context = now, authority = second}
  (D.encode_retained (#stored duplicate))
val _ = check "codec fixture: cross-witness duplicate provenance retained"
  (#outcome duplicate = D.Duplicate andalso
   #observations (D.snapshot_retained_usage (#stored duplicate)) = 2 andalso
   #payload_bytes (D.snapshot_retained_usage (#stored duplicate)) >
     #payload_bytes (D.usage initial) andalso
   #active (D.usage (D.snapshot_projection round)) = 1)
val same_origin = D.stored_add {epoch=0,observation=obs now "first",
  authority=second} (#stored duplicate)
val same_round = D.decode_snapshot {context=now,authority=second}
  (D.encode_retained (#stored same_origin))
val _ = check "codec fixture: shared origin preserves projection representative"
  (D.encode_snapshot second (D.snapshot_projection (#stored same_origin)) =
   D.encode_snapshot second (D.snapshot_projection same_round))
val inactive_groups = D.decode_snapshot {context=now,authority=NONE}
  (D.encode_retained (#stored duplicate))
val renewed = D.stored_add {epoch=0,observation=obs now "independent",
  authority=second} inactive_groups
val renewed_round = D.decode_snapshot {context=now,authority=second}
  (D.encode_retained (#stored renewed))
val _ = check
  "codec fixture: inactive owners coexist with active same-key owner"
  (#observations (D.snapshot_retained_usage (#stored renewed)) = 3 andalso
   #active (D.usage (D.snapshot_projection renewed_round)) = 1)
val denied = D.decode_snapshot {context = now,
  authority = SOME (hhAuthority.fixture "deny")} wire
val _ = check "codec fixture: denied certificate retained inactive"
  (D.snapshot_inactive_count denied = 1 andalso D.encode_retained denied = wire)
val interrupted = ((D.decode_snapshot {context = now,
  authority = SOME (hhAuthority.fixture "interrupt")} wire; false)
  handle Interrupt => true)
val after = D.decode_snapshot {context = now, authority = second} wire
val _ = check "codec fixture: interruption restores codec hooks"
  (interrupted andalso #active (D.usage (D.snapshot_projection after)) = 1)
(* An independent two-premise oracle exercises the numeric adapter as well as
   exact learned counts after distinct authorized owners are deduplicated. *)
val theorem_a = arithmeticTheory.ADD_CLAUSES
val theorem_b = arithmeticTheory.MULT_CLAUSES
val fact_pairs = [("a",theorem_a),("b",theorem_b)]
fun count_ctx compatibility = D.context {environment=Context.snapshot (),
  compatibility=compatibility,schema="count-schema",facts=fact_pairs}
val count_old = count_ctx "count-old"
val count_now = count_ctx "count-now"
val count_goal = CONJ theorem_a theorem_b
fun count_obs ctx feature_names premise origin = case D.human ctx
  {subject=D.Anonymous,theorem=count_goal,features=feature_names,
   dependencies=SOME [premise],original_count=1,definition=false,
   provenance=origin} of D.Verified x => x | _ => raise Fail "count proof"
val count_a_old = count_obs count_old ["x","y"] "a" "a-first"
val count_a = count_obs count_now ["x","y"] "a" "a-second"
val count_b = count_obs count_now ["x"] "b" "b"
val source_count = #state (D.add {epoch=0,observation=count_a_old}
  (D.empty count_old))
val group_count = D.decode_snapshot {context=count_now,authority=first}
  (D.encode_snapshot first source_count)
val add_a = D.stored_add {epoch=0,observation=count_a,authority=second}
  group_count
val add_b = D.stored_add {epoch=0,observation=count_b,authority=second}
  (#stored add_a)
val counts_before = D.snapshot_projection (#stored add_b)
val counts_after = D.snapshot_projection (D.decode_snapshot
  {context=count_now,authority=second} (D.encode_retained (#stored add_b)))
val ax = valOf (D.fact_identity count_now "a")
val bx = valOf (D.fact_identity count_now "b")
val hx = hash_string "x" and hy = hash_string "y"
fun sort_freq xs = sort (fn (a,_) => fn (b,_) => a <= b) xs
(* Interrupt and exhaust fuel inside the new active count aggregation, then
   prove that the private partial builder cannot leak into later decodes. *)
val count_wire = D.encode_retained (#stored add_b)
val _ = D.test_set_active_probe (fn () => raise Interrupt)
val count_interrupted = ((D.decode_snapshot
  {context=count_now,authority=second} count_wire; false)
  handle Interrupt => true)
val _ = D.test_set_active_probe (fn () => D.test_set_restore_limit 0)
val count_limited = ((D.decode_snapshot
  {context=count_now,authority=second} count_wire; false)
  handle D.CodecFailure (D.Resource "restore work") => true)
val _ = D.test_set_restore_limit 1000000000
val _ = D.test_set_active_probe (fn () => ())
val count_recovered = D.snapshot_projection (D.decode_snapshot
  {context=count_now,authority=second} count_wire)
val _ = check "codec fixture: active count aborts are private and recover"
  (count_interrupted andalso count_limited andalso
   D.premise_counts count_recovered = D.premise_counts counts_before andalso
   D.document_counts count_recovered = D.document_counts counts_before andalso
   D.observation_entries count_recovered = D.observation_entries counts_before)
val expected_counts = sort (fn (a,_) => fn (b,_) => a <= b)
  [(ax,{total=1,frequencies=sort_freq [(hx,1),(hy,1)]}),
   (bx,{total=1,frequencies=[(hx,1)]})]
val expected_df = {total=2,frequencies=sort_freq [(hx,2),(hy,1)]}
val _ = check "codec fixture: grouped exact premise and document counts"
  (D.premise_counts counts_before = expected_counts andalso
   D.premise_counts counts_after = expected_counts andalso
   D.document_counts counts_before = expected_df andalso
   D.document_counts counts_after = expected_df)
val baseline = hhNB.compile
  {documents=[{identity="base-a",features=[]},{identity="base-b",features=[]}],
   candidates=[{name="a",identity=ax,document="base-a",pure=false},
               {name="b",identity=bx,document="base-b",pure=false}],
   observations=[]}
fun model state = hhNB.attach_count_rows baseline
  {documents=D.document_entries state,observations=D.observation_entries state,
   counts=D.count_rows state}
fun rank state = hhNB.rank (model state)
  {pool=["a","b"],goal_features=[(hy,1.0)],n=2}
val _ = check "codec fixture: grouped NB ranking survives restore"
  (rank counts_before = ["a","b"] andalso rank counts_after = ["a","b"])

(* Compare the decoder's prepared classification with the ordinary status/
   effective path, while retaining the identical private count/insert logic. *)
val classification_facts = fact_pairs @ [("alias",theorem_a),("pure",TRUTH)]
fun classification_context label facts = D.context
  {environment=Context.snapshot (),compatibility=label,
   schema="classification-schema",facts=facts}
val classification_source = classification_context "class-source"
  classification_facts
val classification_target = classification_context "class-target"
  classification_facts
fun classification_obs subject theorem dependencies features provenance =
  case D.human classification_source
    {subject=subject,theorem=theorem,features=features,
     dependencies=SOME dependencies,original_count=length dependencies,
     definition=false,provenance=provenance} of
      D.Verified obs => obs | _ => raise Fail "classification observation"
val classification_observations =
  [classification_obs D.Anonymous count_goal ["alias","b","pure"]
     ["mixed","x"] "first",
   classification_obs D.Anonymous count_goal ["alias","b","pure"]
     ["mixed","x"] "second",
   classification_obs D.Anonymous count_goal ["alias","b","pure"]
     ["mixed","x"] "first",
   classification_obs (D.Saved "a") theorem_a ["alias","pure"]
     ["saved"] "saved",
   classification_obs D.Anonymous TRUTH ["pure"] ["logic"] "pure-only"]
val classification_state = foldl (fn (observation,state) =>
  #state (D.add {epoch=0,observation=observation} state))
  (D.empty classification_source) classification_observations
val classification_wire = D.encode_snapshot first classification_state
fun classification_decode context = D.decode_snapshot
  {context=context,authority=second} classification_wire
fun same_stored left right =
  same_projection (D.snapshot_projection left) (D.snapshot_projection right)
  andalso D.snapshot_retained_usage left=D.snapshot_retained_usage right
  andalso D.snapshot_inactive_count left=D.snapshot_inactive_count right
  andalso D.encode_retained left=D.encode_retained right
fun classification_parity (context,expected_active) = let
  val prepared = classification_decode context
  val ordinary = D.test_ordinary_restore (fn () => classification_decode context)
in same_stored prepared ordinary andalso
   #active (D.usage (D.snapshot_projection prepared))=expected_active end
val classification_loaded = classification_decode classification_target
val classification_projection = D.snapshot_projection classification_loaded
val classification_pure = valOf (D.fact_identity classification_target "pure")
val classification_alias = valOf (D.fact_identity classification_target "alias")
val classification_a = valOf (D.fact_identity classification_target "a")
val _ = check "codec fixture: prepared restore matches ordinary classification"
  (classification_parity (classification_target,3) andalso
   D.encode_retained classification_loaded=classification_wire andalso
   List.all (fn row => not (List.exists (fn p => p=classification_pure)
     (#effective row))) (D.observation_entries classification_projection)
   andalso List.exists (fn (p,_) => p=classification_alias)
     (D.premise_counts classification_projection)
   andalso not (List.exists (fn (p,_) => p=classification_a)
     (D.premise_counts classification_projection))
   andalso #total (D.document_counts classification_projection)=3)
val classification_missing_pure = classification_context "class-no-pure"
  (List.filter (fn (n,_) => n<>"pure") classification_facts)
val classification_missing_alias = classification_context "class-no-alias"
  (List.filter (fn (n,_) => n<>"alias") classification_facts)
val classification_changed_alias = classification_context "class-alias-changed"
  (map (fn (n,th) => (n,if n="alias" then theorem_b else th))
    classification_facts)
val classification_changed_subject = classification_context "class-subject-changed"
  (map (fn (n,th) => (n,if n="a" then theorem_b else th))
    classification_facts)
val _ = check "codec fixture: prepared restore retains full binding availability"
  (List.all classification_parity
    [(classification_missing_pure,0),(classification_missing_alias,1),
     (classification_changed_alias,1),(classification_changed_subject,2)])
val classification_inactive = classification_decode classification_missing_pure
val classification_refreshed = D.stored_refresh
  {context=classification_target,authority=second} classification_inactive
val classification_ordinary_refresh = D.test_ordinary_restore (fn () =>
  D.stored_refresh {context=classification_target,authority=second}
    classification_inactive)
val _ = check "codec fixture: prepared inactive reactivation matches ordinary"
  (same_stored classification_refreshed classification_ordinary_refresh andalso
   same_projection (D.snapshot_projection classification_refreshed)
     classification_projection)

(* Repeated source IDs share a row after exact rebinding. Compare against
   both the ordinary immutable count updater and direct target observations.
   Equal statements with distinct binding names must retain separate rows. *)
val count_cache_prefix = String.implode
  (List.tabulate (8193,fn _ => #"c"))
fun count_cache_context suffix facts = D.context
  {environment=Context.snapshot (),compatibility=count_cache_prefix ^ suffix,
   schema="count-cache-schema",facts=facts}
val count_cache_source = count_cache_context "source" classification_facts
val count_cache_target = count_cache_context "target" classification_facts
fun count_cache_obs context subject theorem dependencies features provenance =
  case D.human context
    {subject=subject,theorem=theorem,features=features,
     dependencies=SOME dependencies,original_count=length dependencies,
     definition=false,provenance=provenance} of
      D.Verified obs => obs | _ => raise Fail "count cache observation"
fun count_cache_observations context =
  List.concat (List.tabulate (12,fn i => let
    fun one origin = count_cache_obs context D.Anonymous count_goal
      ["a","alias","pure"] ["cache-common","cache-" ^ Int.toString i] origin
  in [one "first",one "second",one "first"] end)) @
  [count_cache_obs context (D.Saved "a") theorem_a ["alias","pure"]
     ["cache-saved"] "saved",
   count_cache_obs context D.Anonymous TRUTH ["pure"] ["cache-logic"] "logic"]
fun count_cache_state context = foldl (fn (observation,state) =>
  #state (D.add {epoch=0,observation=observation} state)) (D.empty context)
  (count_cache_observations context)
val count_cache_wire = D.encode_snapshot first
  (count_cache_state count_cache_source)
fun count_cache_decode context = D.decode_snapshot
  {context=context,authority=second} count_cache_wire
val count_cache_loaded = count_cache_decode count_cache_target
val count_cache_stats = D.test_count_cache_stats ()
val rebound_cache_stats = D.test_rebound_stats ()
val count_cache_projection = D.snapshot_projection count_cache_loaded
val count_cache_reference = D.test_ordinary_counts_restore
  (fn () => count_cache_decode count_cache_target)
val count_cache_a = valOf (D.fact_identity count_cache_target "a")
val count_cache_alias = valOf (D.fact_identity count_cache_target "alias")
val count_cache_totals = map (fn (p,{total,...}) => (p,total))
  (D.premise_counts count_cache_projection)
val _ = check "codec fixture: source count cache matches immutable updates"
  (same_stored count_cache_loaded count_cache_reference andalso
   same_projection count_cache_projection (count_cache_state count_cache_target)
   andalso count_cache_stats=(23,2) andalso
   count_cache_totals=sort (fn (a,_) => fn (b,_) => a <= b)
     [(count_cache_a,12),(count_cache_alias,13)]
   andalso #total (D.document_counts count_cache_projection)=14)
val rebound_cache_reference = D.test_uncached_rebound
  (fn () => count_cache_decode count_cache_target)
val rebound_uncached_stats = D.test_rebound_stats ()
val _ = check "codec fixture: checked rebound IDs preserve exact restore"
  (same_stored count_cache_loaded rebound_cache_reference andalso
   rebound_cache_stats=(36,17,17) andalso rebound_uncached_stats=(0,0,53))
val _ = check "codec fixture: count cache preserves mixed/inactive projection"
  (List.all (fn facts => let
    val context = count_cache_context "partial" facts
    val cached = count_cache_decode context
    val reference = D.test_ordinary_counts_restore
      (fn () => count_cache_decode context)
  in same_stored cached reference end)
    [List.filter (fn (n,_) => n<>"alias") classification_facts,
     List.filter (fn (n,_) => n<>"pure") classification_facts])
val count_cache_other_source = count_cache_context "other-source"
  classification_facts
fun count_cache_extra context = count_cache_obs context D.Anonymous count_goal
  ["a","alias","pure"] ["cache-common","cache-extra"] "extra"
val count_cache_multi_state = #state (D.add
  {epoch=0,observation=count_cache_extra count_cache_other_source}
  (count_cache_state count_cache_source))
val (count_cache_multi_inner,count_cache_multi_wire) =
  D.test_encode_mixed_owner first
  count_cache_multi_state
fun count_cache_multi_decode () = D.test_decode_inner
  {context=count_cache_target,authority=second} count_cache_multi_inner
val (count_cache_multi_projection,count_cache_multi_retained,
     count_cache_multi_inactive) = count_cache_multi_decode ()
val count_cache_multi_stats = D.test_count_cache_stats ()
val rebound_alias_stats = D.test_rebound_stats ()
val count_cache_multi_expected = #state (D.add
  {epoch=0,observation=count_cache_extra count_cache_target}
  (count_cache_state count_cache_target))
val (count_cache_multi_reference,count_cache_multi_reference_retained,
     count_cache_multi_reference_inactive) =
  D.test_ordinary_counts_restore count_cache_multi_decode
val count_cache_multi_same_retained =
  same_projection count_cache_multi_retained count_cache_multi_reference_retained
  andalso count_cache_multi_inactive=count_cache_multi_reference_inactive
val count_cache_multi_same_target = same_projection
  count_cache_multi_projection count_cache_multi_expected andalso
  same_projection count_cache_multi_projection count_cache_multi_reference
val count_cache_mixed_owner_rejected = ((D.decode_snapshot
  {context=count_cache_target,authority=second} count_cache_multi_wire; false)
  handle D.CodecFailure (D.Malformed "empty or mixed-descriptor owner") => true)
val _ = if count_cache_multi_same_retained andalso
    count_cache_multi_same_target andalso count_cache_multi_stats=(23,4)
    andalso count_cache_mixed_owner_rejected
  then () else print ("mixed-owner count diagnostics: retained=" ^
    Bool.toString count_cache_multi_same_retained ^ ", target=" ^
    Bool.toString count_cache_multi_same_target ^ ", hits=" ^
    Int.toString (#1 count_cache_multi_stats) ^ ", misses=" ^
    Int.toString (#2 count_cache_multi_stats) ^ "\n")
val _ = check "codec fixture: source IDs meet in exact canonical count rows"
  (count_cache_multi_same_retained andalso count_cache_multi_same_target
   andalso count_cache_multi_stats=(23,4) andalso count_cache_mixed_owner_rejected)
fun same_inner (projection,retained,inactive) (other,kept,hidden) =
  same_projection projection other andalso same_projection retained kept
  andalso inactive=hidden
val rebound_alias_reference = D.test_uncached_rebound count_cache_multi_decode
val _ = check "codec fixture: rebound source aliases keep authoritative IDs"
  (same_inner
     (count_cache_multi_projection,count_cache_multi_retained,
      count_cache_multi_inactive) rebound_alias_reference andalso
   rebound_alias_stats=(36,21,21))
fun rebound_limit_case cached maximum accepted = let
  val _ = D.test_set_rebound_limit maximum
  val outcome = Exn.capture (fn () => if cached then count_cache_multi_decode ()
    else D.test_uncached_rebound count_cache_multi_decode) ()
  val _ = D.test_set_rebound_limit (#observations D.limits * 21)
in case outcome of
    Exn.Res value => accepted andalso same_inner value rebound_alias_reference
  | Exn.Exn (D.CodecFailure (D.Resource "rebind intern entries")) => not accepted
  | Exn.Exn Interrupt => raise Interrupt | _ => false end
val _ = check "codec fixture: cached rebound keeps exact unique ID limit"
  (List.all (fn cached => rebound_limit_case cached 18 true andalso
     rebound_limit_case cached 17 false) [true,false])
val rebound_collision_state = #state (D.add
  {epoch=0,observation=count_cache_obs count_cache_other_source D.Anonymous
     count_goal ["a","alias","pure"] ["cache-common","cache-0"] "collision"}
  (count_cache_state count_cache_source))
val (rebound_collision_inner,_) = D.test_encode_mixed_owner first
  rebound_collision_state
fun rebound_collision_decode () = D.test_decode_inner
  {context=count_cache_target,authority=second} rebound_collision_inner
fun rebound_collision_reject cached =
  ((if cached then rebound_collision_decode ()
    else D.test_uncached_rebound rebound_collision_decode; false)
   handle D.CodecFailure (D.Malformed "rebind collision") => true)
val _ = check "codec fixture: checked rebound retains exact collision rejection"
  (rebound_collision_reject true andalso rebound_collision_reject false)
fun rebound_cancel stage = let
  val _ = D.test_set_rebound_probe
    (fn at => if at=stage then raise Interrupt else ())
  val outcome = Exn.capture (fn () => count_cache_decode count_cache_target) ()
  val _ = D.test_set_rebound_probe (fn _ => ())
  val cancelled = case outcome of Exn.Exn Interrupt => true | _ => false
in cancelled andalso same_stored (count_cache_decode count_cache_target)
     count_cache_loaded end
val _ = check "codec fixture: rebound cache cancellation is private and recovers"
  (rebound_cancel "miss" andalso rebound_cancel "hit")
(* Rebound identities from different source descriptors share exact counts;
   same-key rows and provenance across owners contribute only once. *)
val count_cache_owner = D.stored_add
  {epoch=0,observation=count_cache_obs count_cache_target D.Anonymous count_goal
     ["a","alias","pure"] ["cache-common","cache-extra"] "new-owner",
   authority=second} count_cache_loaded
val count_cache_duplicate = D.stored_add
  {epoch=0,observation=count_cache_obs count_cache_target D.Anonymous count_goal
     ["a","alias","pure"] ["cache-common","cache-0"] "third-origin",
   authority=second} (#stored count_cache_owner)
val count_cache_owners_wire = D.encode_retained (#stored count_cache_duplicate)
fun count_cache_owners_decode () = D.decode_snapshot
  {context=count_cache_target,authority=second} count_cache_owners_wire
val count_cache_owners = count_cache_owners_decode ()
val _ = check "codec fixture: count cache preserves cross-owner exact aliases"
  (same_stored count_cache_owners
     (D.test_ordinary_counts_restore count_cache_owners_decode) andalso
   same_projection (D.snapshot_projection count_cache_owners)
     (D.snapshot_projection (#stored count_cache_duplicate)) andalso
   #outcome count_cache_duplicate=D.Duplicate)
(* Force a normal add admission failure without filling the public bound.
   Both private builders must report the same error and recover afterward. *)
fun count_cache_quota ordinary = let
  val _ = D.test_set_classification_probe
    (fn () => D.test_set_observation_limit 1)
  val result = Exn.capture (fn () => if ordinary then
    D.test_ordinary_counts_restore
      (fn () => count_cache_decode count_cache_target)
    else count_cache_decode count_cache_target) ()
  val _ = D.test_set_observation_limit (#observations D.limits)
  val _ = D.test_set_classification_probe (fn () => ())
in case result of Exn.Exn (D.CodecFailure (D.Resource "semantic state")) => true
  | Exn.Exn Interrupt => raise Interrupt | _ => false end
val _ = check
  "codec fixture: count cache retains add quota failure and recovery"
  (count_cache_quota false andalso count_cache_quota true andalso
   same_stored (count_cache_decode count_cache_target) count_cache_reference)

(* DF counts documents once, independently of distinct proofs, provenance,
   effective premises and empty feature sets. The oracle retains the frozen
   persistent document updater, including its original activity decisions. *)
fun df_context label facts = D.context
  {environment=Context.snapshot (),compatibility=label,
   schema="df-stage-schema",facts=facts}
val df_source = df_context "df-source" classification_facts
val df_target = df_context "df-target" classification_facts
fun df_observations context = let
  fun obs subject theorem dependencies features origin =
    count_cache_obs context subject theorem dependencies features origin
  fun shared premise origin = obs D.Anonymous count_goal [premise]
    ["df-common","df-x"] origin
in [shared "a" "first",shared "b" "other-proof",
    shared "a" "second",shared "a" "first",
    obs D.Anonymous count_goal ["a","b","pure"]
      ["df-common","df-y"] "mixed",
    obs D.Anonymous TRUTH ["pure"] ["df-logic"] "logic",
    obs (D.Saved "a") theorem_a ["alias","pure"] ["df-saved"] "saved",
    obs D.Anonymous count_goal [] [] "empty-features",
    obs D.Anonymous count_goal ["alias"] ["df-alias"] "alias"] end
fun df_insert observations context = foldl (fn (observation,state) =>
  #state (D.add {epoch=0,observation=observation} state)) (D.empty context)
  observations
val df_wire = D.encode_snapshot first
  (df_insert (df_observations df_source) df_source)
fun df_decode context authority () = D.decode_snapshot
  {context=context,authority=authority} df_wire
fun df_run persistent action = D.test_trace_df_restore (fn () =>
  if persistent then D.test_persistent_df_restore action else action ())
fun df_attempt persistent action =
  df_run persistent (fn () => Exn.capture action ())
val (df_loaded,df_trace) = df_run false (df_decode df_target second)
val (df_reference,df_reference_trace) =
  df_run true (df_decode df_target second)
val df_projection = D.snapshot_projection df_loaded
val df_expected = {total=6,frequencies=sort_freq
  [(hash_string "df-common",2),(hash_string "df-x",1),
   (hash_string "df-y",1),(hash_string "df-logic",1),
   (hash_string "df-saved",1),(hash_string "df-alias",1)]}
val _ = check "codec fixture: staged DF matches persistent document lifecycle"
  (same_stored df_loaded df_reference andalso
   same_projection df_projection
     (df_insert (df_observations df_target) df_target) andalso
   D.document_counts df_projection=df_expected andalso
   #observations (D.usage df_projection)=7)
fun df_features trace = List.mapPartial
  (fn ("feature",f) => SOME f | _ => NONE) trace
fun df_debit_order [] = true
  | df_debit_order (("feature",_)::("debit",50)::rest) = df_debit_order rest
  | df_debit_order (("feature",_)::_) = false
  | df_debit_order (_::rest) = df_debit_order rest
val _ = check "codec fixture: staged DF preserves ordered per-feature debits"
  (df_trace=df_reference_trace andalso length (df_features df_trace)=7
   andalso df_debit_order df_trace)
val df_missing_pure = df_context "df-target"
  (List.filter (fn (n,_) => n<>"pure") classification_facts)
val df_missing_alias = df_context "df-target"
  (List.filter (fn (n,_) => n<>"alias") classification_facts)
val _ = check "codec fixture: staged DF preserves inactive and pure-only rows"
  (List.all (fn (context,authority) => let
    val (staged,trace) = df_run false (df_decode context authority)
    val (original,old_trace) = df_run true (df_decode context authority)
  in same_stored staged original andalso trace=old_trace end)
    [(df_missing_pure,second),(df_missing_alias,second),(df_target,NONE)])
val df_inactive = #1 (df_run false (df_decode df_missing_pure second))
val (df_refreshed,df_refresh_trace) = df_run false
  (fn () => D.stored_refresh {context=df_target,authority=second} df_inactive)
val (df_refresh_reference,df_refresh_old_trace) = df_run true
  (fn () => D.stored_refresh {context=df_target,authority=second} df_inactive)
val df_recontext = D.stored_recontext df_missing_pure df_loaded
val df_reactivated = D.stored_recontext df_target df_recontext
val _ = check "codec fixture: staged DF retains ordinary recontext and refresh"
  (same_stored df_refreshed df_refresh_reference andalso
   df_refresh_trace=df_refresh_old_trace andalso
   same_projection (D.snapshot_projection df_refreshed) df_projection andalso
   same_stored df_reactivated df_loaded andalso
   D.document_counts (D.snapshot_projection df_recontext) =
     {total=3,frequencies=sort_freq
       [(hash_string "df-common",1),(hash_string "df-x",1),
        (hash_string "df-alias",1)]})
val (df_owners,df_owners_trace) = df_run false count_cache_owners_decode
val (df_owners_reference,df_owners_old_trace) =
  df_run true count_cache_owners_decode
val _ = check "codec fixture: staged DF preserves cross-owner document union"
  (same_stored df_owners df_owners_reference andalso
   df_owners_trace=df_owners_old_trace)
fun df_same_error (Exn.Exn Interrupt,Exn.Exn Interrupt) = true
  | df_same_error (Exn.Exn (D.CodecFailure a),Exn.Exn (D.CodecFailure b)) = a=b
  | df_same_error _ = false
fun df_probe_failure persistent error = let
  val seen = ref 0
  val _ = D.test_set_df_probe (fn _ =>
    (seen := !seen+1; if !seen=3 then raise error else ()))
  val (outcome,trace) = df_attempt persistent (df_decode df_target second)
  val _ = D.test_set_df_probe (fn _ => ())
in (outcome,trace,!seen) end
fun df_partial_failure error interrupt = let
  val (staged,trace,seen) = df_probe_failure false error
  val (original,old_trace,old_seen) = df_probe_failure true error
  val expected = case staged of
      Exn.Exn Interrupt => interrupt
    | Exn.Exn (D.CodecFailure (D.Malformed "DF probe")) => not interrupt
    | _ => false
in expected andalso seen=3 andalso old_seen=3
   andalso df_same_error (staged,original)
   andalso trace=old_trace andalso
   same_stored (#1 (df_run false (df_decode df_target second))) df_loaded end
val _ = check "codec fixture: partial staged DF errors and Interrupt recover"
  (df_partial_failure Interrupt true andalso
   df_partial_failure (Fail "DF probe") false)
val df_total_debit = foldl (fn ((tag,n),total) =>
  if tag="debit" then total+n else total) 0 df_trace
fun df_budget persistent maximum = let
  val _ = D.test_set_restore_limit maximum
  val result = df_attempt persistent (df_decode df_target second)
  val _ = D.test_set_restore_limit 1000000000
in result end
fun df_budget_parity maximum accepted = let
  val (staged,trace) = df_budget false maximum
  val (original,old_trace) = df_budget true maximum
  val agrees = case (staged,original) of
      (Exn.Res left,Exn.Res right) => accepted andalso
        same_stored left right andalso same_stored left df_loaded
    | (Exn.Exn (D.CodecFailure (D.Resource "restore work")),
       Exn.Exn (D.CodecFailure (D.Resource "restore work"))) => not accepted
    | (Exn.Exn Interrupt,_) => raise Interrupt
    | (_,Exn.Exn Interrupt) => raise Interrupt | _ => false
in agrees andalso trace=old_trace end
val _ = check "codec fixture: staged DF retains exact restore-work boundary"
  (df_budget_parity df_total_debit true andalso
   df_budget_parity (df_total_debit-1) false andalso
   same_stored (#1 (df_run false (df_decode df_target second))) df_loaded)
val df_quota_wire = D.encode_snapshot first
  (df_insert (List.take (df_observations df_source,4)) df_source)
fun df_quota persistent = let
  val _ = D.test_set_classification_probe
    (fn () => D.test_set_observation_limit 1)
  val result = df_attempt persistent (fn () => D.decode_snapshot
    {context=df_target,authority=second} df_quota_wire)
  val _ = D.test_set_classification_probe (fn () => ())
  val _ = D.test_set_observation_limit (#observations D.limits)
in result end
val (df_quota_staged,df_quota_trace) = df_quota false
val (df_quota_original,df_quota_old_trace) = df_quota true
val _ = check "codec fixture: DF staging follows ordinary add admission"
  (df_same_error (df_quota_staged,df_quota_original) andalso
   (case df_quota_staged of
      Exn.Exn (D.CodecFailure (D.Resource "semantic state")) => true
    | _ => false)
   andalso df_quota_trace=df_quota_old_trace andalso
   length (df_features df_quota_trace)=2 andalso
   same_stored (#1 (df_run false (df_decode df_target second))) df_loaded)

val classification_calls = ref 0
fun classification_fail error () =
  (classification_calls := !classification_calls+1;
   if !classification_calls=2 then raise error else ())
val _ = D.test_set_classification_probe (classification_fail Interrupt)
val classification_interrupted = ((classification_decode classification_target;
  false) handle Interrupt => true)
val _ = classification_calls := 0
val _ = D.test_set_classification_probe
  (classification_fail (D.CodecFailure (D.Resource "classification fixture")))
val classification_failed = ((classification_decode classification_target; false)
  handle D.CodecFailure (D.Resource "classification fixture") => true)
val _ = D.test_set_classification_probe (fn () => ())
val _ = check "codec fixture: prepared partial restore failures remain private"
  (classification_interrupted andalso classification_failed andalso
   D.encode_retained classification_loaded=classification_wire andalso
   same_stored (classification_decode classification_target)
     classification_loaded andalso classification_parity (classification_target,3))

(* The newest delivery is the representative even when it sorts before
   another origin; the set alone cannot reconstruct that choice. *)
fun with_origin state c origin = #state
  (D.add {epoch=0,observation=obs c origin} state)
val rep_a = with_origin (with_origin (D.empty old) old "z") old "a"
val rep_z = with_origin (with_origin (D.empty old) old "a") old "z"
val rep_wire = D.encode_snapshot first rep_a
val other_wire = D.encode_snapshot first rep_z
val active_rep = D.decode_snapshot {context=now,authority=second} rep_wire
val inactive_rep = D.decode_snapshot {context=now,authority=NONE} rep_wire
val expected_rep = with_origin (with_origin (D.empty now) now "z") now "a"
val _ = check "codec fixture: single-owner encoder matches general bytes"
  (D.encode_snapshot first rep_a = D.test_encode_general first rep_a andalso
   D.encode_snapshot NONE rep_a = D.test_encode_general NONE rep_a andalso
   D.encode_snapshot (SOME (hhAuthority.fixture "deny")) rep_a =
     D.test_encode_general (SOME (hhAuthority.fixture "deny")) rep_a andalso
   D.encode_snapshot first (#state mixed_transition) =
     D.test_encode_general first (#state mixed_transition) andalso
   D.encode_snapshot first (D.empty old) =
     D.test_encode_general first (D.empty old))
val _ = check "codec fixture: exact representative survives both projections"
  (rep_wire <> other_wire andalso D.encode_retained active_rep = rep_wire
   andalso D.encode_retained inactive_rep = rep_wire
   andalso D.encode_snapshot second (D.snapshot_projection active_rep) =
     D.encode_snapshot second expected_rep)

(* Directly charge the fixture-only probe, avoiding a multi-gigabyte scan.
   The two charges stand for work in different owners of one snapshot. *)
fun scan_rejected action = ((action (); false)
  handle D.CodecFailure (D.Resource "comparison scan") => true)
val tiny_limit = D.test_scan_limit 1
val large_limit = D.test_scan_limit 285212672
val _ = check "codec fixture: whole-wire scan budget and final encode bound"
  (tiny_limit = 2147483647 andalso large_limit > tiny_limit andalso
   scan_rejected (fn () => D.test_scan_guard 1 1100000000 1100000000) andalso
   not (scan_rejected (fn () => D.test_scan_guard 285212672
     1100000000 1100000000)) andalso
   scan_rejected (fn () => D.test_scan_finish 285212672 2147483648))
fun credit_rejected counts = ((ignore (D.test_scan_credit 100 counts); false)
  handle D.CodecFailure (D.Resource "total incidences") => true)
val _ = check "codec fixture: incidence credit is shared and wire bounded"
  (D.test_scan_credit 100 [20,30] = tiny_limit + 12800 andalso
   D.test_scan_credit 100 [100,100] = tiny_limit + 25600 andalso
   credit_rejected [16777216,1] andalso credit_rejected [~1])
val _ = check "codec fixture: scan-budget exception restores hooks"
  (#active (D.usage (D.snapshot_projection
    (D.decode_snapshot {context=now,authority=second} wire))) = 1)

(* Recompute CRC after corrupting references, so these checks reach the
   canonical parser rather than stopping at the integrity check. *)
fun u32 wire at = foldl (fn (i,n) => n * 256 +
  Char.ord (String.sub (wire, at+i))) 0 [0,1,2,3]
fun checksum bytes = let
  val table = Vector.tabulate (256, fn n => let
    fun step 0 w = w
      | step k w = step (k-1) (Word32.xorb (Word32.>> (w,0w1),
          if Word32.andb (w,0w1)=0w0 then 0w0 else 0wxedb88320))
  in step 8 (Word32.fromInt n) end)
  fun loop i w = if i = size bytes then Word32.notb w else let
    val k = Word32.toInt (Word32.andb (Word32.xorb (w,
      Word32.fromInt (Char.ord (String.sub (bytes,i)))),0wxff))
  in loop (i+1) (Word32.xorb (Word32.>> (w,0w8),Vector.sub (table,k))) end
in StringCvt.padLeft #"0" 8
  (String.map Char.toLower (Word32.toString (loop 0 0wxffffffff))) end
fun replace wire at bytes =
  String.substring (wire,0,at) ^ bytes ^
  String.extract (wire,at+size bytes,NONE)
fun repair wire = let val prefix = String.substring (wire,0,size wire-8)
  in prefix ^ checksum prefix end
fun skip_strings wire count start = let
  fun go 0 p = p | go n p = go (n-1) (p+4+u32 wire p)
in go count start end
fun record_offsets wire = let
  val strings = u32 wire 12
  val descriptors = skip_strings wire strings 16
  val _ = if u32 wire descriptors = 1 then () else raise Fail "fixture desc"
  val descriptor = descriptors+4
  val flag = u32 wire (descriptor+12)
  val record_count = descriptor+16+(if flag=1 then 4 else 0)
  val _ = if u32 wire record_count = 1 then () else raise Fail "fixture row"
  val record = record_count+4
  val subject = u32 wire (record+8)
  val features = record+12+(if subject=1 then 4 else 0)
  val premises = skip_strings wire (u32 wire features) (features+4)
  val _ = if u32 wire premises = 2 then () else raise Fail "fixture premises"
  val origins = premises+4+4*u32 wire premises
in {descriptor=descriptor, record=record, premises=premises,
    origins=origins} end
fun malformed bytes = ((ignore (D.decode_snapshot
  {context = now, authority = second} bytes); false)
  handle D.CodecFailure (D.Malformed _) => true)
fun index_of needle haystack = let
  fun loop i =
    if i + size needle > size haystack then raise Fail "fixture text"
    else if String.substring (haystack,i,size needle)=needle then i
    else loop (i+1)
  in loop 0 end
(* Corrupt the neutral goal inside each saved premise, repair both CRCs, and
   require rejection even when another premise cannot map to the target. *)
fun malformed_saved_premise name = let
  val identity = valOf (D.fact_identity saved_mixed_source name)
  val payload = String.substring (saved_mixed_wire,24,u32 saved_mixed_wire 20)
  val at = index_of identity payload + index_of "goal-dag" identity
  val broken = repair (replace payload at "X")
  val outer = repair (replace saved_mixed_wire 24 broken)
  in ((ignore (D.decode_snapshot
    {context=saved_mixed_target,authority=second} outer); false)
      handle D.CodecFailure (D.Malformed _) => true) end
val _ = check "codec fixture: mixed premises retain neutral validation"
  (malformed_saved_premise "a" andalso malformed_saved_premise "z")

fun first_payload outer = String.substring (outer,24,u32 outer 20)
fun replace_payload outer payload = repair (replace outer 24 payload)
val inner = first_payload wire
val offsets = record_offsets inner
val invalid_ref = String.implode (List.tabulate (4, fn _ => Char.chr 255))
val bad_string = replace_payload wire
  (repair (replace inner (#record offsets) invalid_ref))
val bad_descriptor = replace_payload wire
  (repair (replace inner (#record offsets+4) invalid_ref))
val premise = String.substring (inner,#premises offsets+4,4)
val duplicate_premise = replace_payload wire (repair
  (replace inner (#premises offsets+8) premise))
val duplicate_first = D.stored_add {epoch=0,
  observation=obs now "second origin",authority=first} loaded
val updated_wire = D.encode_retained (#stored duplicate_first)
val updated_inner = first_payload updated_wire
val updated_offsets = record_offsets updated_inner
val _ = if u32 updated_inner (#origins updated_offsets) = 2 then ()
  else raise Fail "fixture origins"
val origin = String.substring (updated_inner,#origins updated_offsets+4,4)
val duplicate_origin = replace_payload updated_wire (repair
  (replace updated_inner (#origins updated_offsets+8) origin))
val non_origin = String.substring (inner,#descriptor offsets+4,4)
val representative_offset = #origins offsets + 4 +
  4 * u32 inner (#origins offsets)
val bad_representative = replace_payload wire
  (repair (replace inner representative_offset non_origin))
val fake_incidences = String.implode [Char.chr 0,Char.chr 0,
  Char.chr 0,Char.chr 1]
val bad_incidences = replace_payload wire
  (repair (replace inner (representative_offset+8) fake_incidences))
val stamp_count_offset = 24 + u32 updated_wire 20
val _ = if u32 updated_wire stamp_count_offset = 1 then ()
  else raise Fail "fixture stamp"
val bad_stamp_owner = repair (replace updated_wire (stamp_count_offset+4)
  invalid_ref)
val bad_stamp_record = repair (replace updated_wire (stamp_count_offset+8)
  invalid_ref)
val bad_stamp_origin = repair (replace updated_wire (stamp_count_offset+12)
  invalid_ref)
val zero_time = String.implode (List.tabulate (4,fn _ => Char.chr 0))
val bad_stamp_time = repair (replace updated_wire (stamp_count_offset+16)
  zero_time)
val _ = check "codec fixture: valid CRC, invalid or duplicate references"
  (List.all malformed [bad_string,bad_descriptor,duplicate_premise,
    duplicate_origin,bad_representative,bad_incidences,
    bad_stamp_owner,bad_stamp_record,
    bad_stamp_origin,bad_stamp_time])

fun row_decode legacy context authority bytes = let
  fun decode () = D.decode_snapshot {context=context,authority=authority} bytes
in if legacy then D.test_legacy_rows_restore decode else decode () end
fun row_full legacy context authority bytes = D.test_trace_df_restore
  (fn () => row_decode legacy context authority bytes)
val _ = check "codec fixture: row readers preserve full restore and debit order"
  (List.all (fn (context,authority,bytes) => let
    val (direct,trace) = row_full false context authority bytes
    val (frozen,old_trace) = row_full true context authority bytes
  in same_stored direct frozen andalso trace=old_trace end)
    [(now,second,wire),(classification_target,second,classification_wire),
     (df_target,second,df_wire),(df_missing_pure,second,df_wire),
     (df_target,NONE,df_wire),
     (count_cache_target,second,count_cache_owners_wire)])
type row_layout = {key:int, features:int, numbers:(int * int) list,
                   premises:int, next:int}
fun row_layouts bytes = let
  val descriptors = skip_strings bytes (u32 bytes 12) 16
  val _ = if u32 bytes descriptors=1 then () else raise Fail "row fixture desc"
  val descriptor = descriptors+4
  val count_at = descriptor+16+(if u32 bytes (descriptor+12)=1 then 4 else 0)
  fun numbers 0 p = ([],p)
    | numbers n p = let
        val length = u32 bytes p
        val (rest,stop) = numbers (n-1) (p+4+length)
      in ((p,length)::rest,stop) end
  fun one p : row_layout = let
    val features = p+12+(if u32 bytes (p+8)=1 then 4 else 0)
    val (values,premises) = numbers (u32 bytes features) (features+4)
    val origins = premises+4+4*u32 bytes premises
    val next = origins+4+4*u32 bytes origins+12
  in {key=u32 bytes p,features=features,numbers=values,
      premises=premises,next=next} end
  fun rows 0 _ = []
    | rows n p = let val layout = one p
      in layout :: rows (n-1) (#next layout) end
in rows (u32 bytes count_at) (count_at+4) end
val row_df_inner = first_payload df_wire
val row_known_layout = let
  fun find _ [] = raise Fail "row fixture lacks repeated document"
    | find seen ((layout:row_layout)::rest) =
        if List.exists (fn key => key= #key layout) seen then layout
        else find (#key layout::seen) rest
in find [] (row_layouts row_df_inner) end
val (row_number_at,row_number_size) = hd (#numbers row_known_layout)
val _ = if row_number_size>1 then () else raise Fail "short row fixture number"
val row_number_tail = String.substring
  (row_df_inner,row_number_at+5,row_number_size-1)
val row_changed_number =
  (if String.sub(row_df_inner,row_number_at+4)= #"1" then "2" else "1") ^
  row_number_tail
fun row_broken_number text bad_premise = let
  val inner = replace row_df_inner (row_number_at+4) text
  val inner = if bad_premise then
      replace inner (#premises row_known_layout+4) invalid_ref else inner
in replace_payload df_wire (repair inner) end
val row_bad_number = row_broken_number ("x" ^ row_number_tail) false
val row_zero_number = row_broken_number ("0" ^ row_number_tail) false
val row_mismatched_number = row_broken_number row_changed_number false
val row_bad_number_first = row_broken_number ("x" ^ row_number_tail) true
val row_bad_premise_first = row_broken_number row_changed_number true
val row_feature_quota = replace_payload df_wire (repair
  (replace row_df_inner (#features row_known_layout)
    (row_pack (#features D.limits+1))))
fun row_decode_result legacy context authority bytes =
  Exn.capture (fn () => row_decode legacy context authority bytes) ()
fun row_rejects context authority bytes expected =
  case (row_decode_result false context authority bytes,
        row_decode_result true context authority bytes) of
      (Exn.Exn (D.CodecFailure direct),Exn.Exn (D.CodecFailure frozen)) =>
        direct=frozen andalso direct=expected
    | (Exn.Exn Interrupt,_) => raise Interrupt
    | (_,Exn.Exn Interrupt) => raise Interrupt | _ => false
val _ = check "codec fixture: repeated row fields retain validation precedence"
  (row_rejects df_target second row_bad_number (D.Malformed "integer") andalso
   row_rejects df_target second row_zero_number
     (D.Malformed "noncanonical integer") andalso
   row_rejects df_target second row_mismatched_number
     (D.Malformed "inconsistent document fields") andalso
   row_rejects df_target second row_bad_number_first (D.Malformed "integer")
   andalso row_rejects df_target second row_bad_premise_first
     (D.Malformed "invalid reference") andalso
   row_rejects df_target second row_feature_quota (D.Resource "count") andalso
   List.all (fn bytes => case
       (row_decode_result false now second bytes,
        row_decode_result true now second bytes) of
        (Exn.Exn (D.CodecFailure a),Exn.Exn (D.CodecFailure b)) => a=b
      | (Exn.Exn Interrupt,_) => raise Interrupt
      | (_,Exn.Exn Interrupt) => raise Interrupt | _ => false)
     [bad_string,bad_descriptor,duplicate_premise,duplicate_origin,
      bad_representative,bad_incidences,bad_stamp_owner,bad_stamp_record,
      bad_stamp_origin,bad_stamp_time])
fun row_budget legacy maximum = let
  val _ = D.test_set_restore_limit maximum
  val result = Exn.capture
    (fn () => row_full legacy df_target second df_wire) ()
  val _ = D.test_set_restore_limit 1000000000
in result end
val _ = check "codec fixture: direct row readers retain exact restore budget"
  (List.all (fn (maximum,accepted) =>
    case (row_budget false maximum,row_budget true maximum) of
        (Exn.Res (direct,trace),Exn.Res (frozen,old_trace)) =>
          accepted andalso same_stored direct frozen andalso trace=old_trace
      | (Exn.Exn (D.CodecFailure (D.Resource "restore work")),
         Exn.Exn (D.CodecFailure (D.Resource "restore work"))) => not accepted
      | (Exn.Exn Interrupt,_) => raise Interrupt
      | (_,Exn.Exn Interrupt) => raise Interrupt | _ => false)
    [(df_total_debit,true),(df_total_debit-1,false)])
fun row_decode_interrupt legacy known stage = let
  val seen = ref 0
  val _ = D.test_set_row_probe (fn (at,cached) =>
    if at=stage andalso cached=known then
      (seen := !seen+1; raise Interrupt) else ())
  val result = row_decode_result legacy df_target second df_wire
  val _ = D.test_set_row_probe (fn _ => ())
in !seen=1 andalso (case result of Exn.Exn Interrupt => true | _ => false)
   andalso same_stored (row_decode false df_target second df_wire) df_loaded end
val _ = check "codec fixture: new and repeated numeric row Interrupt recovers"
  (List.all (fn (known,stage) =>
    row_decode_interrupt false known stage andalso
    row_decode_interrupt true known stage)
    [(false,"number-before"),(false,"number-after"),
     (true,"number-before"),(true,"number-after")])

fun unique_obs c n provenance = case D.human c
  {subject = D.Anonymous, theorem = TRUTH,
   features = ["quota-" ^ Int.toString n], dependencies = SOME [],
   original_count = 0, definition = false, provenance = provenance} of
    D.Verified x => x | _ => raise Fail "quota observation"
fun fill (i,state) = if i = #observations D.limits then state else let
  val result = D.add {epoch=0,observation=unique_obs old i "quota"} state
in case #outcome result of D.Accepted => fill (i+1,#state result)
  | _ => raise Fail "fill observations" end
val full = fill (0,D.empty old)
val full_wire = D.encode_snapshot first full
val _ = check "codec fixture: encoder bytes agree at observation quota"
  (full_wire = D.test_encode_general first full)
val full_loaded = D.decode_snapshot {context=now,authority=second} full_wire
val same = D.stored_add {epoch=0,observation=unique_obs now 0 "quota",
  authority=first} full_loaded
val extra_origin = D.stored_add
  {epoch=0,observation=unique_obs now 0 "new origin",authority=first}
  (#stored same)
val extra_proof = D.stored_add
  {epoch=0,observation=unique_obs now (#observations D.limits) "extra",
   authority=first} (#stored extra_origin)
val cross_quota = D.stored_add
  {epoch=0,observation=unique_obs now 0 "quota",authority=second}
  (#stored extra_origin)
val _ = check "codec fixture: duplicate and provenance at observation quota"
  (#outcome same = D.Duplicate andalso #outcome extra_origin = D.Duplicate
   andalso (case #outcome extra_proof of D.Rejected (D.Limit _) => true
            | _ => false)
   andalso (case #outcome cross_quota of D.Rejected (D.Limit _) => true
            | _ => false)
   andalso D.encode_retained (#stored cross_quota) =
     D.encode_retained (#stored extra_origin)
   andalso #observations (D.snapshot_retained_usage (#stored extra_proof)) =
     #observations D.limits
   andalso #payload_bytes (D.snapshot_retained_usage (#stored extra_origin)) >
     #payload_bytes (D.snapshot_retained_usage (#stored same))
   andalso D.encode_retained (#stored extra_proof) =
     D.encode_retained (#stored extra_origin))

val recorder = hhAuthority.fixture_recorder ()
val ordinary_context = ctx "ordinary-no-authority"
val _ = check "codec fixture: ordinary context cannot issue authority"
  (not (Option.isSome (D.capture_authority recorder ordinary_context)))
val promoted = valOf (D.persistence_context_of ordinary_context)
val _ = check "codec fixture: fresh ordinary context promotes"
  (Option.isSome (D.capture_authority recorder promoted))
val extended_ordinary = D.extend_context ordinary_context []
val _ = check "codec fixture: extension preserves promotion eligibility"
  (Option.isSome (D.persistence_context_of extended_ordinary))
val ordinary_snapshot = Context.snapshot ()
val _ = Context.restore ordinary_snapshot
val _ = check "codec fixture: restore rejects old ordinary promotion"
  (not (Option.isSome (D.persistence_context_of ordinary_context)))
val rebased_ordinary = D.rebase_context ordinary_context
  {environment=Context.snapshot (),equivalent=fn _ => fn _ => true}
val _ = check "codec fixture: witnessed rebase permits promotion"
  (Option.isSome (D.persistence_context_of rebased_ordinary))
val cross_ordinary = ctx "cross-command"
val cross_persistent = D.persistence_context {environment=Context.snapshot (),
  compatibility="cross-persistent",schema="fixture-schema",facts=[]}
val _ = hhAuthority.fixture_begin ()
val cross_extended = D.extend_context cross_ordinary []
val cross_persistent_extended = D.extend_context cross_persistent []
val _ = check "codec fixture: cross-command extensions cannot issue early"
  (not (Option.isSome (D.persistence_context_of cross_extended)) andalso
   not (Option.isSome (D.capture_authority recorder cross_persistent_extended)))
val pending_context = ctx "pending-ordinary"
val pending_extended = D.extend_context pending_context []
val _ = check "codec fixture: pending context cannot promote before commit"
  (not (Option.isSome (D.persistence_context_of pending_extended)))
val _ = hhAuthority.fixture_commit ()
val _ = check "codec fixture: pending extension promotes after commit"
  (Option.isSome (D.persistence_context_of pending_extended))
val _ = check "codec fixture: cross-command extensions survive commit"
  (Option.isSome (D.persistence_context_of cross_extended) andalso
   Option.isSome (D.capture_authority recorder cross_persistent_extended))
val fence_context = D.persistence_context {environment=Context.snapshot (),
  compatibility="capture-fence",schema="fixture-schema",facts=[]}
val fence_snapshot = Context.snapshot ()
val _ = check "codec fixture: fresh context can capture authority"
  (Option.isSome (D.capture_authority recorder fence_context))
val _ = Context.restore fence_snapshot
val _ = check "codec fixture: mutate and restore invalidates capture fence"
  (not (Option.isSome (D.capture_authority recorder fence_context)))
val stale_extended = D.extend_context fence_context []
val _ = check "codec fixture: extension cannot refresh a stale authority"
  (not (Option.isSome (D.capture_authority recorder stale_extended)))
val fresh_context = D.rebase_context fence_context
  {environment=Context.snapshot (),equivalent=fn _ => fn _ => true}
val _ = check "codec fixture: witnessed rebase establishes new fence"
  (Option.isSome (D.capture_authority recorder fresh_context))
val _ = if smlExecute.quse_string
    "val task17_codec_namespace = boolTheory.TRUTH" then ()
  else raise Fail "namespace fixture setup"
val namespace_context = D.persistence_context {environment=Context.snapshot (),
  compatibility="namespace-fence",schema="fixture-schema",facts=[]}
val namespace_snapshot = Context.snapshot ()
val namespace_generation = Context.mutation_serial ()
val _ = if smlExecute.quse_string
    "val task17_codec_namespace = arithmeticTheory.ADD_CLAUSES" then ()
  else raise Fail "namespace fixture rebind"
val _ = check "codec fixture: actual namespace rebind invalidates authority"
  (PolyML.pointerEq (namespace_snapshot,Context.snapshot ()) andalso
   namespace_generation = Context.mutation_serial () andalso
   not (Option.isSome (D.capture_authority recorder namespace_context)))
val extended_namespace = D.extend_context namespace_context []
val _ = check "codec fixture: context extension cannot launder namespace drift"
  (not (Option.isSome (D.capture_authority recorder extended_namespace))
   andalso not (Option.isSome
     (D.persistence_context_of extended_namespace)))


val _ = if smlExecute.quse_string
    "val task17_codec_namespace_other = boolTheory.TRUTH" then ()
  else raise Fail "namespace ABA setup"
val aba_ordinary = ctx "ordinary-aba"
val aba_context = D.persistence_context {environment=Context.snapshot (),
  compatibility="namespace-aba",schema="fixture-schema",facts=[]}
val _ = check "codec fixture: ABA context initially authorizes"
  (Option.isSome (D.capture_authority recorder aba_context))
val aba_snapshot = Context.snapshot ()
val aba_serial = Context.mutation_serial ()
val aba_values = List.filter (fn (name,_) => name <> "it")
  (#allVal PolyML.globalNameSpace ())
val aba_original = valOf (#lookupVal PolyML.globalNameSpace
  "task17_codec_namespace")
val aba_other = valOf (#lookupVal PolyML.globalNameSpace
  "task17_codec_namespace_other")
val _ = hhAuthority.fixture_enter ("task17_codec_namespace",aba_other)
val _ = hhAuthority.fixture_enter ("task17_codec_namespace",aba_original)
fun same_values ([],[]) = true
  | same_values ((n,v)::xs,(m,w)::ys) = n=m andalso
      PolyML.pointerEq (v,w) andalso same_values(xs,ys)
  | same_values _ = false
val _ = check "codec fixture: observed namespace ABA invalidates authority"
  (PolyML.pointerEq (aba_snapshot,Context.snapshot ()) andalso
   aba_serial = Context.mutation_serial () andalso
   same_values (aba_values,List.filter (fn (name,_) => name <> "it")
     (#allVal PolyML.globalNameSpace ())) andalso
   not (Option.isSome (D.capture_authority recorder aba_context)) andalso
   not (Option.isSome (D.persistence_context_of aba_ordinary)) andalso
   not (Option.isSome (D.persistence_context_of
     (D.rebase_context aba_ordinary {environment=Context.snapshot (),
       equivalent=fn _ => fn _ => true}))))

(* The previous deactivation scheme prefixed the target compatibility with
   zero, which collided with a real owner whose compatibility was "0X". *)
val collision_old = ctx "0X"
val collision_new = ctx "X"
val collision_state = #state (D.add
  {epoch=0,observation=obs collision_old "collision"} (D.empty collision_old))
val collision_stored = D.decode_snapshot {context=collision_old,authority=first}
  (D.encode_snapshot first collision_state)
val _ = check "codec fixture: collision owner initially active"
  (#active (D.usage (D.snapshot_projection collision_stored)) = 1)
val collision_value = #2 (hd (#allVal PolyML.globalNameSpace ()))
val _ = hhAuthority.fixture_enter ("task18_collision_binding",collision_value)
val collision_result = D.stored_recontext collision_new collision_stored
val _ = check "codec fixture: invalid fence defeats compatibility collision"
  (#active (D.usage (D.snapshot_projection collision_result)) = 0 andalso
   null (D.premise_counts (D.snapshot_projection collision_result)) andalso
   #observations (D.snapshot_retained_usage collision_result) = 1)

(* Anonymous documents still require active kernel validation after rebind. *)
val before_missing_constant = Context.snapshot ()
val _ = Theory.new_constant ("task18_absent_constant", bool)
val absent_term = prim_mk_const {Thy=current_theory (),
                                Name="task18_absent_constant"}
val source_context = ctx "missing-source"
val absent_observation = case D.human source_context
  {subject=D.Anonymous,theorem=Thm.REFL absent_term,features=["f"],
   dependencies=SOME [],original_count=0,definition=false,
   provenance="absent constant"} of
    D.Verified value => value | _ => raise Fail "absent observation"
val absent_wire = D.encode_snapshot first (#state (D.add
  {epoch=0,observation=absent_observation} (D.empty source_context)))
val absent_dependent = case D.human source_context
  {subject=D.Anonymous,theorem=Thm.REFL absent_term,features=["f"],
   dependencies=SOME ["a"],original_count=1,definition=false,
   provenance="absent with missing premise"} of
    D.Verified value => value | _ => raise Fail "absent dependent proof"
val absent_dependent_wire = D.encode_snapshot first (#state (D.add
  {epoch=0,observation=absent_dependent} (D.empty source_context)))
val _ = Context.restore before_missing_constant
val empty_target = D.context {environment=Context.snapshot (),
  compatibility="missing-target-empty",schema="fixture-schema",facts=[]}
val absent_inactive = D.decode_snapshot
  {context=empty_target,authority=second} absent_dependent_wire
val _ = check
  "codec fixture: unavailable premise keeps missing symbol inactive"
  (#active (D.usage (D.snapshot_projection absent_inactive))=0 andalso
   D.snapshot_inactive_count absent_inactive=1 andalso
   D.encode_retained absent_inactive=absent_dependent_wire)
val target_context = ctx "missing-target"
val _ = check "codec fixture: active rebind rejects absent kernel symbol"
  (case Exn.capture (fn () => D.decode_snapshot
    {context=target_context,authority=second} absent_wire) () of
      Exn.Exn (D.CodecFailure _) => true | Exn.Exn Interrupt => raise Interrupt
    | _ => false)
(* Mutate after live constant construction/readback but before validation
   completes. The public fence still rejects the entire restored state. *)
val native_mutation_context = ctx "native-cache-mutation"
val native_mutation_snapshot = Context.snapshot ()
val _ = D.test_native_probe (fn at => if at="constant-check" then
  Context.restore native_mutation_snapshot else ())
val native_mutation_rejected = case Exn.capture (fn () => D.decode_snapshot
  {context=native_mutation_context,authority=second} wire) () of
    Exn.Exn (D.CodecFailure (D.Unauthorized _)) => true
  | Exn.Exn Interrupt => raise Interrupt | _ => false
val _ = D.test_native_probe (fn _ => ())
val native_fresh_context = ctx "native-cache-fresh"
val native_fresh = D.decode_snapshot
  {context=native_fresh_context,authority=second} wire
val _ = check "codec fixture: native cache cannot bypass context fence"
  (native_mutation_rejected andalso
   #active (D.usage (D.snapshot_projection native_fresh))=1 andalso
   D.encode_retained native_fresh=wire)

(* Even an exact Context.restore invalidates the generation fence while the
   combined validator is running. A later fresh capture must still work. *)
val mutation_context = ctx "combined-mutation"
val mutation_snapshot = Context.snapshot ()
val _ = D.test_set_combined_probe (fn () => Context.restore mutation_snapshot)
val mutation_rejected = case Exn.capture (fn () => D.decode_snapshot
  {context=mutation_context,authority=second} wire) () of
    Exn.Exn (D.CodecFailure (D.Unauthorized _)) => true
  | Exn.Exn Interrupt => raise Interrupt | _ => false
val _ = D.test_set_combined_probe (fn () => ())
val refreshed_context = ctx "combined-refreshed"
val refreshed = D.decode_snapshot
  {context=refreshed_context,authority=second} wire
val _ = check "codec fixture: combined validation fences context mutation"
  (mutation_rejected andalso
   #active (D.usage (D.snapshot_projection refreshed))=1)

val classification_end_context = classification_context "class-end-fence"
  classification_facts
val classification_end_snapshot = Context.snapshot ()
val _ = D.test_set_classification_probe (fn () =>
  (D.test_set_classification_probe (fn () => ());
   Context.restore classification_end_snapshot))
val classification_stale = case Exn.capture
  (fn () => classification_decode classification_end_context) () of
    Exn.Exn (D.CodecFailure (D.Unauthorized _)) => true
  | Exn.Exn Interrupt => raise Interrupt | _ => false
val _ = D.test_set_classification_probe (fn () => ())
val classification_end_fresh = classification_context "class-end-fresh"
  classification_facts
val _ = check "codec fixture: prepared classification retains final context fence"
  (classification_stale andalso
   classification_parity (classification_end_fresh,3))

(* Production decode owns one memo, and drops it even when a cache hit's
   mandatory readback callback restores the exact environment pointer. *)
val live_decode_source = ctx "live-decoder-source"
val live_decode_proofs = [TRUTH,CONJ TRUTH TRUTH,REFL T,CONJ TRUTH (REFL T)]
fun live_add (proof,state) = let
  val obs = case D.human live_decode_source
    {subject=D.Anonymous,theorem=proof,features=["live"],dependencies=SOME [],
     original_count=0,definition=false,provenance="live shared validation"} of
       D.Verified value => value | _ => raise Fail "live proof rejected"
in #state (D.add {epoch=D.epoch state,observation=obs} state) end
val live_decode_state = foldl live_add (D.empty live_decode_source)
  live_decode_proofs
val live_decode_wire = D.encode_snapshot first live_decode_state
val live_decode_target = ctx "live-decoder-target"
val live_decode_loaded = D.decode_snapshot
  {context=live_decode_target,authority=second} live_decode_wire
val _ = check "codec fixture: shared live validation preserves decoded state"
  (#active (D.usage (D.snapshot_projection live_decode_loaded))=4 andalso
   D.encode_retained live_decode_loaded=live_decode_wire)
val live_decode_snapshot = Context.snapshot ()
val live_decode_builds = ref 0 and live_decode_checks = ref 0
val live_decode_mutated = ref false
val _ = D.test_native_probe (fn at =>
  if at="constant" then live_decode_builds := !live_decode_builds+1
  else if at="constant-check" then
    (live_decode_checks := !live_decode_checks+1;
     if !live_decode_checks > !live_decode_builds andalso
        not (!live_decode_mutated) then
       (live_decode_mutated := true; Context.restore live_decode_snapshot)
     else ()) else ())
val live_decode_mutation = Exn.capture (fn () => D.decode_snapshot
  {context=live_decode_target,authority=second} live_decode_wire) ()
val _ = D.test_native_probe (fn _ => ())
val live_decode_fresh = D.decode_snapshot
  {context=ctx "live-decoder-fresh",authority=second} live_decode_wire
val _ = check "codec fixture: a live hit cannot hide context restoration"
  (!live_decode_mutated andalso
   (case live_decode_mutation of
       Exn.Exn (D.CodecFailure (D.Unauthorized _)) => true
     | Exn.Exn Interrupt => raise Interrupt | _ => false) andalso
   #active (D.usage (D.snapshot_projection live_decode_fresh))=4 andalso
   D.encode_retained live_decode_fresh=live_decode_wire)

(* Compatible identity reuse must match observations made directly in the
   target context. Changed descriptors exercise the ordinary reconstruction
   path with the same goal/features; malformed source subjects must reject
   identically before either representation can be reused. *)
val identity_reuse_descriptor = "holyHammer.nb/session-v1:session:1"
fun identity_reuse_context descriptor schema facts = D.context
  {environment=Context.snapshot (),compatibility=descriptor,
   schema=schema,facts=facts}
val identity_reuse_facts = [("a",theorem_a),("alias",theorem_a)]
val identity_reuse_source = identity_reuse_context identity_reuse_descriptor
  "identity-reuse-schema" identity_reuse_facts
val identity_reuse_same = identity_reuse_context identity_reuse_descriptor
  "identity-reuse-schema" identity_reuse_facts
val identity_reuse_changed = identity_reuse_context
  "holyHammer.nb/session-v1:session:2" "identity-reuse-schema"
  identity_reuse_facts
val identity_reuse_cases =
  [(D.Anonymous,count_goal,[],["identity-long","x"],"anonymous empty"),
   (D.Anonymous,count_goal,["alias"],["identity-long","x"],"anonymous alias"),
   (D.Saved "a",theorem_a,["alias"],["identity-saved"],"saved subject")]
fun identity_reuse_observation context
    (subject,theorem,dependencies,features,provenance) =
  case D.human context {subject=subject,theorem=theorem,features=features,
    dependencies=SOME dependencies,original_count=length dependencies,
    definition=false,provenance=provenance} of
      D.Verified value => value | _ => raise Fail "identity reuse observation"
fun identity_reuse_state context cases = foldl (fn (item,state) =>
  #state (D.add {epoch=0,
    observation=identity_reuse_observation context item} state))
  (D.empty context) cases
val identity_reuse_wire = D.encode_snapshot first
  (identity_reuse_state identity_reuse_source identity_reuse_cases)
fun identity_reuse_decode context = D.decode_snapshot
  {context=context,authority=second} identity_reuse_wire
fun identity_reuse_parity context = let
  val restored = identity_reuse_decode context
  val expected = identity_reuse_state context identity_reuse_cases
in same_projection (D.snapshot_projection restored) expected andalso
   D.encode_retained restored=identity_reuse_wire andalso
   D.snapshot_inactive_count restored=0 end
val _ = check "codec identity reuse: same descriptor matches direct target"
  (identity_reuse_parity identity_reuse_same)
val _ = check "codec identity reuse: changed descriptor reconstructs keys"
  (identity_reuse_parity identity_reuse_changed)
val identity_reuse_missing = identity_reuse_context identity_reuse_descriptor
  "identity-reuse-schema" [("alias",theorem_a)]
val identity_reuse_changed_subject = identity_reuse_context
  identity_reuse_descriptor "identity-reuse-schema"
  [("a",theorem_b),("alias",theorem_a)]
fun identity_reuse_inactive_subject context = let
  val restored = identity_reuse_decode context
  val ordinary = D.test_ordinary_restore
    (fn () => identity_reuse_decode context)
  val expected = identity_reuse_state context
    (List.filter (fn (subject,_,_,_,_) => case subject of
      D.Anonymous => true | _ => false) identity_reuse_cases)
in same_stored restored ordinary andalso
   same_projection (D.snapshot_projection restored) expected andalso
   D.snapshot_inactive_count restored=1 andalso
   D.encode_retained restored=identity_reuse_wire end
val _ = check "codec identity reuse: unavailable saved subject remains inactive"
  (identity_reuse_inactive_subject identity_reuse_missing)
val _ = check "codec identity reuse: changed saved identity remains inactive"
  (identity_reuse_inactive_subject identity_reuse_changed_subject)
val identity_reuse_schema = identity_reuse_context identity_reuse_descriptor
  "identity-reuse-other-schema" identity_reuse_facts
fun identity_reuse_inactive context authority = let
  val restored = D.decode_snapshot {context=context,authority=authority}
    identity_reuse_wire
in #active (D.usage (D.snapshot_projection restored))=0 andalso
   D.snapshot_inactive_count restored=3 andalso
   D.encode_retained restored=identity_reuse_wire end
val _ = check "codec identity reuse: changed schema cannot reuse source keys"
  (identity_reuse_inactive identity_reuse_schema second)
val _ = check "codec identity reuse: same descriptor still needs authority"
  (identity_reuse_inactive identity_reuse_same NONE)
val identity_reuse_subject = old_sequence "saved"
  [valOf (D.fact_identity identity_reuse_source "a")]
val identity_reuse_anonymous = D.document_identity identity_reuse_source
  {subject=D.Anonymous,goal=dest_thm count_goal,
   features=["identity-long","x"]}
fun identity_reuse_bad_subject subject needle replacement = let
  val payload = first_payload identity_reuse_wire
  val at = index_of subject payload + index_of needle subject
in replace_payload identity_reuse_wire
     (repair (replace payload at replacement)) end
val identity_reuse_bad_wires =
  [identity_reuse_bad_subject identity_reuse_subject "saved" "savex",
   identity_reuse_bad_subject identity_reuse_anonymous "anonymous" "anonymoux"]
fun identity_reuse_error context bytes =
  ((ignore (D.decode_snapshot {context=context,authority=second} bytes); NONE)
    handle D.CodecFailure error => SOME error)
val _ = check "codec identity reuse: malformed subjects retain exact errors"
  (List.all (fn bytes => let
    val same_error = identity_reuse_error identity_reuse_same bytes
    val changed_error = identity_reuse_error identity_reuse_changed bytes
  in same_error=changed_error andalso
     (case same_error of SOME (D.Malformed _) => true | _ => false)
  end) identity_reuse_bad_wires)

(* Each saved statement is distinct. One anonymous document plus more than
   4096 premise IDs fills the ordinary whole-goal cache without changing its
   production limits. Retained per-ID proofs must still prevent
   revalidation. *)
val premise_proof_n = 4100
val premise_proof_facts = List.tabulate (premise_proof_n,fn i =>
  let val name = "proof_reuse_" ^ Int.toString i
  in (name,ASSUME (mk_var (name,bool))) end)
fun premise_proof_context compatibility facts = D.context
  {environment=Context.snapshot (),compatibility=compatibility,
   schema="premise-proof-schema",facts=facts}
val premise_proof_source = premise_proof_context "premise-proof-same"
  premise_proof_facts
val premise_proof_state = foldl (fn ((name,_),state) => let
  val observation = case D.human premise_proof_source
    {subject=D.Anonymous,theorem=TRUTH,features=["premise-proof"],
     dependencies=SOME [name],original_count=1,definition=false,
     provenance="saturated proof"} of D.Verified value => value
       | _ => raise Fail "premise proof fixture"
  in #state (D.add {epoch=0,observation=observation} state) end)
  (D.empty premise_proof_source) premise_proof_facts
val premise_proof_wire = D.encode_snapshot first premise_proof_state
fun premise_proof_decode context bytes = D.decode_snapshot
  {context=context,authority=second} bytes
fun premise_proof_run ordinary context bytes = let
  fun decode () = premise_proof_decode context bytes
  val value = if ordinary then D.test_without_premise_proofs decode
              else decode ()
  val stats = D.test_goal_stats ()
in (value,stats) end
val (premise_proof_new,(_,premise_proof_misses,premise_proof_full)) =
  premise_proof_run false premise_proof_source premise_proof_wire
val (premise_proof_old,(_,premise_proof_old_misses,_)) =
  premise_proof_run true premise_proof_source premise_proof_wire
val _ = check "codec premise proofs: per-ID reuse survives \
              \4096-goal saturation"
  (premise_proof_n>4096 andalso premise_proof_misses=premise_proof_n+1 andalso
   premise_proof_old_misses>premise_proof_misses andalso premise_proof_full>0
   andalso same_stored premise_proof_new premise_proof_old andalso
   #active (D.usage (D.snapshot_projection premise_proof_new))=premise_proof_n
   andalso D.encode_retained premise_proof_new=premise_proof_wire)
val premise_proof_changed = premise_proof_context "premise-proof-other"
  premise_proof_facts
val (premise_proof_cross,premise_proof_cross_stats) =
  premise_proof_run false premise_proof_changed premise_proof_wire
val (premise_proof_cross_old,premise_proof_cross_old_stats) =
  premise_proof_run true premise_proof_changed premise_proof_wire
val _ = check "codec premise proofs: changed descriptor retains target pass"
  (premise_proof_cross_stats=premise_proof_cross_old_stats andalso
   #2 premise_proof_cross_stats=2*premise_proof_n+1 andalso
   same_stored premise_proof_cross premise_proof_cross_old andalso
   #active (D.usage (D.snapshot_projection premise_proof_cross))=
     premise_proof_n)
val premise_subject_context = ctx "premise-proof-subject-only"
val premise_subject_obs = case D.human premise_subject_context
  {subject=D.Saved "a",theorem=TRUTH,features=["subject-only"],
   dependencies=SOME [],original_count=0,definition=false,
   provenance="subject without premise certificate"} of
    D.Verified value => value | _ => raise Fail "subject proof fixture"
val premise_subject_wire = D.encode_snapshot first
  (#state (D.add {epoch=0,observation=premise_subject_obs}
    (D.empty premise_subject_context)))
val (premise_subject_new,premise_subject_stats) =
  premise_proof_run false premise_subject_context premise_subject_wire
val (premise_subject_old,premise_subject_old_stats) =
  premise_proof_run true premise_subject_context premise_subject_wire
val _ = check "codec premise proofs: subject-only identity uses fallback"
  (premise_subject_stats=premise_subject_old_stats andalso
   #1 premise_subject_stats=1 andalso #2 premise_subject_stats=1 andalso
   same_stored premise_subject_new premise_subject_old andalso
   #active (D.usage (D.snapshot_projection premise_subject_new))=1)
val premise_proof_changed_fact = premise_proof_context "premise-proof-same"
  ((#1 (hd premise_proof_facts),TRUTH)::tl premise_proof_facts)
val premise_proof_unavailable = premise_proof_decode premise_proof_changed_fact
  premise_proof_wire
val _ = check "codec premise proofs: same descriptor still matches \
              \full identity"
  (#active (D.usage (D.snapshot_projection premise_proof_unavailable))=
     premise_proof_n-1 andalso
   D.snapshot_inactive_count premise_proof_unavailable=1 andalso
   D.encode_retained premise_proof_unavailable=premise_proof_wire)
val premise_proof_last_identity = foldl (fn ((name,_),best) => let
  val identity = valOf (D.fact_identity premise_proof_source name)
  in if String.compare (identity,best)=GREATER then identity else best end)
  "" premise_proof_facts
val premise_proof_payload = first_payload premise_proof_wire
val premise_proof_bad_at = index_of premise_proof_last_identity
  premise_proof_payload + index_of "goal-dag" premise_proof_last_identity
val premise_proof_bad_wire = replace_payload premise_proof_wire
  (repair (replace premise_proof_payload premise_proof_bad_at "X"))
fun premise_proof_error ordinary bytes =
  ((ignore (#1 (premise_proof_run ordinary premise_proof_source bytes)); NONE)
    handle D.CodecFailure error => SOME error)
val _ = check "codec premise proofs: later malformed source keeps exact error"
  (let val actual = premise_proof_error false premise_proof_bad_wire
   in actual=premise_proof_error true premise_proof_bad_wire andalso
      (case actual of SOME (D.Malformed _) => true | _ => false) end)
val _ = D.test_set_restore_limit 0
val premise_proof_resource = premise_proof_error false premise_proof_wire
val premise_proof_old_resource = premise_proof_error true premise_proof_wire
val _ = D.test_set_restore_limit 1000000000
val _ = check "codec premise proofs: restore resource limit and \
              \recovery remain"
  (premise_proof_resource=premise_proof_old_resource andalso
   (case premise_proof_resource of SOME (D.Resource "restore work") => true
      | _ => false) andalso
   #active (D.usage (D.snapshot_projection
     (premise_proof_decode premise_subject_context premise_subject_wire)))=1)

(* The owned document oracle is the frozen pre-span function. Compare full
   outcomes, expanded-byte counts, comparison steps/prefix debits and the
   exact goal requests, including failing and interrupted executions. *)
val span_collision_bytes = if hash_modulo=1002487 then [14,129,194]
  else [2,103,239,128,99,20,144]
val span_collision = String.implode (map Char.chr span_collision_bytes)
val span_hash_atoms = ["", "a", "a\000", "\000\255", "\255\000",span_collision,
  String.implode (List.tabulate (256,Char.chr))] @
  List.tabulate (129,fn n => String.implode (List.tabulate (n,
    fn i => Char.chr ((i*97+n*13) mod 256)))) @
  map (fn n => String.implode (List.tabulate (n,fn _ => #"a")))
    [2047,2048,2049,4095,4096,4097]
val _ = check "codec document spans: offset hashes match exact feature hash"
  (List.all (fn text => D.test_span_hash ("prefix" ^ text ^ "suffix")
    6 (size text)=hash_string text) span_hash_atoms)
val _ = check
  "codec document spans: distinct binary atoms retain hash collision"
  (span_collision<>"" andalso hash_string span_collision=hash_string "" andalso
   D.test_span_hash ("prefix" ^ span_collision ^ "suffix")
     6 (size span_collision)=0)
val span_goal = D.test_goal_text (dest_thm TRUTH)
val span_anonymous = old_sequence "anonymous" [span_goal]
val span_saved = old_sequence "saved-premise"
  ["span-context","binding",span_goal]
val span_saved_subject = old_sequence "saved" [span_saved]
fun span_key compatibility subject features = old_sequence "document"
  [compatibility,"span-schema",subject,old_sequence "features" features]
fun span_input key subject features : D.span_document_input =
  {key=key,compatibility="span-context",schema="span-schema",subject=subject,
   features=features}
fun span_case subject subject_fact raw = span_input
  (span_key "span-context" subject raw) subject_fact
  (mk_fast_set Int.compare (map hash_string raw))
val span_long = String.implode (List.tabulate (4096,fn _ => #"a"))
val span_raw_cases = [[],[""],["",span_collision],["a","ab","b"],
  ["a\000","a\255"],["\000","\255"],["a","bb"],["aa","ab"],
  [span_long,span_long ^ "b"],[span_long ^ "a",span_long ^ "b"]]
val span_valid_cases = List.concat (map (fn raw =>
  [span_case span_anonymous NONE raw,
   span_case span_saved_subject (SOME span_saved) raw]) span_raw_cases)
fun span_run old initial steps scan interrupt input =
  D.test_span_document old initial steps scan interrupt input
fun span_parity initial steps scan interrupt input =
  span_run true initial steps scan interrupt input =
  span_run false initial steps scan interrupt input
val _ = check "codec document spans: owned parser results and all debits match"
  (List.all (span_parity 0 1000000 2147483647 0) span_valid_cases)
val span_collision_input = span_case span_anonymous NONE ["",span_collision]
val _ = check "codec document spans: raw count includes colliding features"
  (case span_run false 0 1000000 2147483647 0 span_collision_input of
     (D.SpanDocumentValue 2,_,_,_,[("span-context",true,goal)]) =>
       goal=span_goal
   | _ => false)
val span_too_many = mk_fast_set String.compare
  (List.tabulate (513,fn n => "feature" ^ Int.toString n))
val span_malformed =
  [span_input "1:" NONE [],
   span_input (old_sequence "wrong" ["span-context","span-schema",
     span_anonymous,old_sequence "features" []]) NONE [],
   span_input (old_sequence "document" ["wrong","span-schema",
     span_anonymous,"1:"]) NONE [],
   span_input (old_sequence "document" ["span-context","span-schema",
     span_anonymous,"8:features1:"]) NONE [],
   span_input (span_key "span-context" "bad subject" ["b","a"]) NONE [],
   span_input (span_key "span-context" "bad subject" ["a","a"]) NONE [],
   span_input (span_key "span-context" "bad subject" ["",""]) NONE [],
   span_input (span_key "span-context" "bad subject" ["a"]) NONE [],
   span_case "bad subject" NONE [],
   span_case span_saved_subject (SOME "different") [],
   span_case (old_sequence "saved" ["bad identity"]) (SOME "bad identity") [],
   span_case span_anonymous NONE span_too_many]
val _ = check "codec document spans: malformed precedence and debits match"
  (List.all (fn input => span_parity 0 1000000 2147483647 0 input andalso
     (case span_run false 0 1000000 2147483647 0 input of
        (D.SpanDocumentError (D.Malformed _),_,_,_,_) => true | _ => false))
    span_malformed)
val span_all_cases = span_valid_cases @ span_malformed
val _ = check "codec document spans: expanded resource boundaries match"
  (List.all (fn input : D.span_document_input => List.all
    (fn initial => span_parity initial 1000000 2147483647 0 input)
    [2147483647-size (#key input),2147483648-size (#key input)])
    span_all_cases)
val _ = check "codec document spans: step and scan resource boundaries match"
  (List.all (fn input => List.all
      (fn n => span_parity 0 n 2147483647 0 input) [0,1,2,3,4,8,16] andalso
    List.all (fn n => span_parity 0 1000000 n 0 input) [0,1,7,64,2048,4096])
    span_all_cases)
val _ = check
  "codec document spans: interrupted comparisons retain exact trace"
  (List.all (fn input => List.all
    (fn n => span_parity 0 1000000 2147483647 n input) [1,2,3,4,8])
      span_all_cases andalso
   List.all (span_parity 0 1000000 2147483647 0) span_valid_cases)
(* Valid-but-unavailable records still validate every source document field. *)
val span_unavailable = identity_reuse_context identity_reuse_descriptor
  "identity-reuse-schema" []
val span_unavailable_good = identity_reuse_decode span_unavailable
val span_feature_payload = first_payload identity_reuse_wire
val span_feature_corrupt = replace_payload identity_reuse_wire
  (repair (replace span_feature_payload
    (index_of "identity-saved" span_feature_payload) "X"))
val _ = check
  "codec document spans: unavailable records reject malformed source"
  (#active (D.usage (D.snapshot_projection span_unavailable_good))=1 andalso
   D.encode_retained span_unavailable_good=identity_reuse_wire andalso
   List.all (fn bytes => case identity_reuse_error span_unavailable bytes of
     SOME (D.Malformed _) => true | _ => false)
     (span_feature_corrupt :: identity_reuse_bad_wires))

(* The factory is internal to each decode. Test-only counters observe calls
   to the unchanged span hash, independently of its exact returned value. *)
val feature_hash_limits = {entries=65536,bytes=16777216,budget=64000000}
fun feature_span text = ("prefix" ^ text ^ "suffix",6,size text)
fun feature_hash_run limits texts = D.test_feature_hashes limits
  (map feature_span texts)
fun feature_hash_result texts = map hash_string texts
val feature_hash_small = ["a","b","a","",""]
val feature_hash_first =
  feature_hash_run feature_hash_limits feature_hash_small
val feature_hash_fresh =
  feature_hash_run feature_hash_limits feature_hash_small
val _ = check "codec feature hash: exact hits are local to each factory"
  (feature_hash_first=(feature_hash_result feature_hash_small,3) andalso
   feature_hash_fresh=feature_hash_first)
val feature_hash_collisions = ["",span_collision,"",span_collision]
val _ = check "codec feature hash: colliding atoms keep separate exact keys"
  (feature_hash_run feature_hash_limits feature_hash_collisions=
     (feature_hash_result feature_hash_collisions,2))
val feature_hash_cap_inputs = ["a","b","a","c","c","b"]
val _ = check "codec feature hash: entry and owned-byte caps retain old hits"
  (feature_hash_run {entries=2,bytes=16777216,budget=1000000}
     feature_hash_cap_inputs=(feature_hash_result feature_hash_cap_inputs,4)
   andalso feature_hash_run {entries=65536,bytes=65,budget=1000000}
     ["a","bb","a"]=(feature_hash_result ["a","bb","a"],2) andalso
   feature_hash_run {entries=0,bytes=16777216,budget=1000000}
     ["a","a"]=(feature_hash_result ["a","a"],2))
val feature_hash_long = String.implode (List.tabulate (4096,fn _ => #"q"))
val feature_hash_oversize = feature_hash_long ^ "q"
val feature_hash_sizes = [feature_hash_long,feature_hash_long,
  feature_hash_oversize,feature_hash_oversize]
val _ = check "codec feature hash: 4096-byte atoms cache and \
              \larger ones bypass"
  (feature_hash_run feature_hash_limits feature_hash_sizes=
     (feature_hash_result feature_hash_sizes,3))
val _ = check "codec feature hash: private budget and interruption fall back"
  (feature_hash_run {entries=65536,bytes=16777216,budget=0}
     ["a","a","a"]=(feature_hash_result ["a","a","a"],3) andalso
   feature_hash_run {entries=65536,bytes=16777216,budget=2}
     ["a","b","a"]=(feature_hash_result ["a","b","a"],3) andalso
   D.test_feature_hash_interrupt ())
val feature_hash_warm = span_case span_anonymous NONE
  (mk_fast_set String.compare (List.concat span_raw_cases))
fun feature_document_run old initial steps scan interrupt input =
  D.test_feature_document old initial steps scan interrupt feature_hash_warm
    input
fun feature_document_parity initial steps scan interrupt input =
  feature_document_run true initial steps scan interrupt input =
  feature_document_run false initial steps scan interrupt input
val _ = check "codec feature hash: warm hits preserve results and raw counts"
  (List.all (feature_document_parity 0 1000000 2147483647 0)
     span_valid_cases andalso
   (case feature_document_run false 0 1000000 2147483647 0
       span_collision_input of
      (D.SpanDocumentValue 2,_,_,_,_) => true | _ => false))
val _ = check "codec feature hash: warm errors and public debits stay exact"
  (List.all (fn input : D.span_document_input =>
     feature_document_parity 0 1000000 2147483647 0 input andalso
     List.all (fn initial => feature_document_parity initial 1000000
       2147483647 0 input)
       [2147483647-size (#key input),2147483648-size (#key input)] andalso
     List.all (fn limit => feature_document_parity 0 limit 2147483647 0 input)
       [0,1,2,3,4,8,16] andalso
     List.all (fn limit => feature_document_parity 0 1000000 limit 0 input)
       [0,1,7,64,2048,4096] andalso
     List.all (fn at => feature_document_parity 0 1000000 2147483647 at input)
       [1,2,3,4,8]) span_all_cases)
(* Distinct goals and subjects share atoms across three distinct documents.
   Repeated rows of one document would only exercise the document memo. *)
val feature_decode_features = ["feature-shared","feature-other"]
val feature_decode_cases =
  [(D.Anonymous,TRUTH,[],feature_decode_features,"feature truth"),
   (D.Anonymous,CONJ TRUTH TRUTH,[],feature_decode_features,"feature conj"),
   (D.Saved "a",theorem_a,["alias"],feature_decode_features,"feature saved")]
val feature_decode_wire = D.encode_snapshot first
  (identity_reuse_state identity_reuse_source feature_decode_cases)
fun feature_decode ordinary = let
  fun decode () = D.decode_snapshot
    {context=identity_reuse_same,authority=second} feature_decode_wire
  val _ = D.test_reset_feature_hash_calls ()
  val result = if ordinary then D.test_without_feature_hashes decode
               else decode ()
in (result,D.test_feature_hash_calls_count ()) end
val (feature_decoded,feature_decoded_calls) = feature_decode false
val (feature_reference,feature_reference_calls) = feature_decode true
val (feature_decoded_fresh,feature_decoded_fresh_calls) = feature_decode false
val _ = check "codec feature hash: decoded state matches fresh plain hashing"
  (same_stored feature_decoded feature_reference andalso
   same_stored feature_decoded_fresh feature_reference andalso
   D.encode_retained feature_decoded=feature_decode_wire andalso
   feature_decoded_calls<feature_reference_calls andalso
   feature_decoded_fresh_calls=feature_decoded_calls)

(* Numeric admission membership shares the exact old admission policy. The
   ordinary registry is an independent immutable-map differential oracle. *)
(* All contexts below belong to the environment after the entire prefix.
   Fetch current bindings instead of retaining older context captures. *)
val membership_a = DB.fetch "arithmetic" "ADD_CLAUSES"
val membership_b = DB.fetch "arithmetic" "MULT_CLAUSES"
val membership_facts = [("a",membership_a),("b",membership_b),
  ("alias",membership_a),("pure",DB.fetch "bool" "TRUTH")]
val membership_target = count_cache_context "target" membership_facts
fun membership_decode_context context = D.decode_snapshot
  {context=context,authority=second} count_cache_wire
fun membership_decode () = membership_decode_context membership_target
fun membership_multi_decode () = D.test_decode_inner
  {context=membership_target,authority=second} count_cache_multi_inner
fun membership_same left right = same_stored left right andalso
  D.test_membership_ids (D.snapshot_projection left)=
    D.test_membership_ids (D.snapshot_projection right)
val membership_loaded = membership_decode ()
val membership_stats = D.test_membership_stats ()
val membership_reference = D.test_persistent_membership_restore
  (membership_decode)
val membership_pure = valOf (D.fact_identity membership_target "pure")
val membership_projection = D.snapshot_projection membership_loaded
val _ = check "codec premise membership: pure and provenance stay exact"
  (membership_same membership_loaded membership_reference andalso
   membership_stats=(39,3) andalso
   length (D.test_membership_ids membership_projection)=3 andalso
   List.exists (fn p => p=membership_pure)
     (D.test_membership_ids membership_projection) andalso
   not (List.exists (fn (p,_) => p=membership_pure)
     (D.premise_counts membership_projection)))
val membership_multi = membership_multi_decode ()
val membership_multi_stats = D.test_membership_stats ()
val membership_multi_reference = D.test_persistent_membership_restore
  membership_multi_decode
val _ = check "codec premise membership: descriptor aliases share exact IDs"
  (same_inner membership_multi membership_multi_reference andalso
   D.test_membership_ids (#1 membership_multi)=
     D.test_membership_ids (#1 membership_multi_reference) andalso
   membership_multi_stats=(42,3))
val _ = check "codec premise membership: inactive selections match legacy"
  (List.all (fn facts => let
    val context = count_cache_context "membership-partial" facts
    val actual = membership_decode_context context
    val expected = D.test_persistent_membership_restore
      (fn () => membership_decode_context context)
  in membership_same actual expected end)
    [List.filter (fn (n,_) => n<>"alias") membership_facts,
     List.filter (fn (n,_) => n<>"pure") membership_facts,
     []])
val membership_class_target = classification_context "class-target"
  membership_facts
val membership_class_missing = classification_context "class-no-pure"
  (List.filter (fn (n,_) => n<>"pure") membership_facts)
fun membership_class_decode context = D.decode_snapshot
  {context=context,authority=second} classification_wire
val membership_class_projection = D.snapshot_projection
  (membership_class_decode membership_class_target)
val membership_inactive = membership_class_decode membership_class_missing
fun membership_refresh_decode () = D.stored_refresh
  {context=membership_class_target,authority=second} membership_inactive
val membership_refresh = membership_refresh_decode ()
val membership_refresh_reference = D.test_persistent_membership_restore
  membership_refresh_decode
val _ = check "codec premise membership: reactivation retains full state"
  (membership_same membership_refresh membership_refresh_reference andalso
   same_projection (D.snapshot_projection membership_refresh)
     membership_class_projection)
datatype membership_result = MembershipLoaded of D.stored
  | MembershipError of D.codec_error
fun membership_result ordinary maximum =
  (MembershipLoaded (D.test_membership_limit maximum (fn () =>
    if ordinary then D.test_persistent_membership_restore
      (membership_decode)
    else membership_decode ()))
   handle D.CodecFailure error => MembershipError error)
fun membership_quota maximum accepted =
  case (membership_result false maximum,membership_result true maximum) of
      (MembershipLoaded actual,MembershipLoaded expected) =>
        accepted andalso membership_same actual expected
    | (MembershipError (D.Resource "semantic state"),
       MembershipError (D.Resource "semantic state")) => not accepted
    | _ => false
val membership_bytes = #payload_bytes (D.usage membership_projection)
val _ = check "codec premise membership: payload quota boundary stays exact"
  (membership_quota 0 false andalso
   membership_quota (membership_bytes-1) false andalso
   membership_quota membership_bytes true andalso
   membership_quota (membership_bytes+1) true andalso
   membership_same (membership_decode ())
     membership_reference)
fun membership_abort interrupt = let
  val calls = ref 0
  val _ = D.test_set_membership_probe (fn () =>
    (calls := !calls+1;
     if !calls=5 then if interrupt then raise Interrupt
       else raise Fail "membership probe" else ()))
  val outcome = Exn.capture (membership_decode) ()
  val _ = D.test_set_membership_probe (fn () => ())
  val rejected = case outcome of
      Exn.Exn Interrupt => interrupt
    | Exn.Exn (D.CodecFailure (D.Malformed "membership probe")) =>
        not interrupt
    | _ => false
in rejected andalso !calls=5 andalso
   membership_same (membership_decode ())
     membership_reference end
val _ = check "codec premise membership: partial aborts remain private"
  (membership_abort false andalso membership_abort true)
val (membership_traced,membership_trace) = D.test_trace_df_restore
  (membership_decode)
val (membership_traced_reference,membership_reference_trace) =
  D.test_trace_df_restore (fn () => D.test_persistent_membership_restore
    (membership_decode))
val _ = check "codec premise membership: explicit restore debits stay exact"
  (membership_same membership_traced membership_traced_reference andalso
   membership_trace=membership_reference_trace)
(* The allowance is private bookkeeping fuel. Exercise the old boundary
   directly without manufacturing a large goal corpus, and separately
   compare complete mandatory public ledgers on real validated goals. *)
val live_budget_edge = D.test_live_past_fixed 524288
val live_budget_scaled = D.test_live_past_fixed 524289
val _ = check "codec live budget: bounded input scales past old fixed cap"
  (live_budget_edge=(4194304,false,false,true) andalso
   live_budget_scaled=(4194312,true,true,true))
val live_budget_forced = D.test_live_budget 4194304
  (fn () => D.test_live_past_fixed 524289)
val live_budget_zero = D.test_live_budget 0
  (fn () => live_run true live_texts)
val _ = check "codec live budget: explicit old and zero caps still fall back"
  (live_budget_forced=(4194304,false,false,true) andalso
   #types live_budget_zero=3 andalso #constants live_budget_zero=3 andalso
   live_checks(live_budget_zero,live_plain))
val live_budget_plain = live_run false live_texts
val live_budget_plain_debits = D.test_live_debits ()
val live_budget_shared = live_run true live_texts
val live_budget_shared_debits = D.test_live_debits ()
val _ = check "codec live budget: all mandatory public debits stay exact"
  (live_budget_plain_debits=live_budget_shared_debits andalso
   #types live_budget_shared=1 andalso #constants live_budget_shared=1 andalso
   live_checks(live_budget_shared,live_budget_plain))
val (live_budget_index,live_budget_expansion,_,_,_) =
  live_budget_shared_debits
fun live_budget_limit_result budget index expansion =
  ((D.test_live_budget budget (fn () => D.test_live_limits (index,expansion)
      (fn () => live_run true live_texts)); NONE)
    handle D.CodecFailure error => SOME error)
val _ = check "codec live budget: exact public index bound is unchanged"
  (live_budget_index>0 andalso List.all (fn budget =>
    live_budget_limit_result budget live_budget_index 4000000=NONE andalso
    live_budget_limit_result budget (live_budget_index-1) 4000000=
      SOME (D.Resource "index work")) [0,8388608])
val _ = check "codec live budget: exact public expansion bound is unchanged"
  (live_budget_expansion>0 andalso List.all (fn budget =>
    live_budget_limit_result budget 8000000 live_budget_expansion=NONE andalso
    live_budget_limit_result budget 8000000 (live_budget_expansion-1)=
      SOME (D.Resource "expansion work")) [0,8388608])
val live_budget_steps = ref 0
val _ = D.test_live_step_probe (fn () =>
  (live_budget_steps := !live_budget_steps+1;
   if !live_budget_steps=5 then raise Interrupt else ()))
val live_budget_interrupted = Exn.capture (fn () =>
  D.test_live_budget 8388608 (fn () => live_run true live_texts)) ()
val _ = D.test_live_step_probe (fn () => ())
val live_budget_recovered = live_run true live_texts
val _ = check "codec live budget: private-step Interrupt aborts and recovers"
  ((case live_budget_interrupted of Exn.Exn Interrupt => true | _ => false)
   andalso !live_budget_steps=5 andalso #types live_budget_recovered=1 andalso
   #constants live_budget_recovered=1 andalso
   live_checks(live_budget_recovered,live_budget_plain) andalso
   D.test_live_debits ()=live_budget_plain_debits)
val _ = check "codec live budget: scaled memo still permanently fences drift"
  (D.test_live_fence () andalso live_drift ())

(* Append inside the focused selftest structure after its legacy fixture
   prefix. Requires the fixture-only test_v2_encoder export above. *)
fun v2_context compatibility schema = D.context
  {environment=Context.snapshot (),compatibility=compatibility,schema=schema,
   facts=[("a",TRUTH),("alias",TRUTH)]}
val v2_old = v2_context "v2-old" "v2-schema"
val v2_other_schema = v2_context "v2-old" "v2-other-schema"
val v2_inactive = v2_context "v2-inactive" "v2-schema"
fun v2_observation ctx subject features dependencies provenance =
  case D.human ctx {subject=subject,theorem=TRUTH,features=features,
    dependencies=SOME dependencies,original_count=length dependencies,
    definition=false,provenance=provenance} of D.Verified value => value
  | _ => raise Fail "v2 encoder observation"
fun v2_add observation state = #state
  (D.add {epoch=D.epoch state,observation=observation} state)
val v2_anonymous = v2_observation v2_old D.Anonymous ["f","g"]
  ["a","alias"] "first"
val v2_saved = v2_observation v2_old (D.Saved "a") ["f","g"]
  ["a","alias"] "saved"
val v2_schema_saved = v2_observation v2_other_schema (D.Saved "a") ["f","g"]
  ["a","alias"] "other schema"
val v2_old_row = v2_observation v2_inactive D.Anonymous ["f","g"]
  ["a","alias"] "inactive"
val v2_duplicate = v2_observation v2_old D.Anonymous ["f","g"]
  ["a","alias"] "second"
val v2_state = foldl (fn (observation,state) => v2_add observation state)
  (D.empty v2_old)
  [v2_anonymous,v2_saved,v2_schema_saved,v2_old_row,v2_duplicate]
val v2_witness_calls = ref ([]:(string * string) list)
fun v2_witness {compatibility,schema} =
  (v2_witness_calls := (compatibility,schema):: !v2_witness_calls;
   if compatibility="v2-inactive" then NONE
   else SOME (old_sequence "witness" [compatibility,schema]))
val v2_result = D.test_v2_encoder v2_witness v2_state
val _ = check "codec v2 encoder: exact keys, aliases and provenance"
  (#exact v2_result andalso #rows v2_result=4 andalso
   #documents v2_result=4 andalso #bindings v2_result=4)
val _ = check "codec v2 encoder: globally shared symbolic goal and nodes"
  (#goals v2_result=1 andalso #types v2_result=1 andalso
   #terms v2_result=1)
val _ = check "codec v2 encoder: witness once per descriptor, exact values"
  (length (!v2_witness_calls)=3 andalso
   List.all (fn (compatibility,schema,witness) =>
     length (List.filter (fn pair => pair=(compatibility,schema))
       (!v2_witness_calls))=1 andalso
     witness=(if compatibility="v2-inactive" then NONE else
       SOME (old_sequence "witness" [compatibility,schema])))
     (#descriptors v2_result))
val v2_again = D.test_v2_encoder (fn {compatibility,schema} =>
  if compatibility="v2-inactive" then NONE else
    SOME (old_sequence "witness" [compatibility,schema])) v2_state
val _ = check "codec v2 encoder: deterministic complete owner envelope"
  (#wire v2_again= #wire v2_result andalso
   String.substring(#wire v2_result,0,8)="HHDLTA02")
val v2_empty_calls = ref 0
val v2_empty = D.test_v2_encoder
  (fn _ => (v2_empty_calls := !v2_empty_calls+1; SOME "private"))
  (D.empty v2_old)
val _ = check "codec v2 encoder: empty private owner has no unused tables"
  (#exact v2_empty andalso #atoms v2_empty=0 andalso
   #types v2_empty=0 andalso #terms v2_empty=0 andalso
   #goals v2_empty=0 andalso #bindings v2_empty=0 andalso
   #documents v2_empty=0 andalso #rows v2_empty=0 andalso
   null (#descriptors v2_empty) andalso !v2_empty_calls=0)

val v2_collision = String.implode (map Char.chr
  (if hash_modulo=1002487 then [14,129,194]
   else [2,103,239,128,99,20,144]))
val v2_collision_state = v2_add
  (v2_observation v2_old D.Anonymous ["",v2_collision] [] "collision")
  (D.empty v2_old)
val v2_collision_result = D.test_v2_encoder (fn _ => NONE) v2_collision_state
val _ = check "codec v2 encoder: colliding raw features stay distinct"
  (v2_collision<>"" andalso hash_string v2_collision=hash_string "" andalso
   #exact v2_collision_result andalso #raw_features v2_collision_result=2
   andalso #numeric_features v2_collision_result=1)

fun v2_theorem_observation theorem provenance = case D.human v2_old
  {subject=D.Anonymous,theorem=theorem,features=["constructors"],
   dependencies=SOME [],original_count=0,definition=false,
   provenance=provenance} of D.Verified value => value
  | _ => raise Fail "v2 encoder constructor observation"
val v2_variable = mk_var("v2_x",mk_vartype "'v2")
val v2_lambda = mk_abs(v2_variable,v2_variable)
val v2_p = mk_var("v2_p",bool)
val v2_q = mk_var("v2_q",bool)
val v2_constructor_state = foldl
  (fn (observation,state) => v2_add observation state) (D.empty v2_old)
  [v2_theorem_observation (REFL v2_variable) "free",
   v2_theorem_observation (REFL v2_lambda) "bound abstraction",
   v2_theorem_observation (CONJ (ASSUME v2_p) (ASSUME v2_q)) "hypotheses"]
val v2_constructor_result = D.test_v2_encoder (fn _ => NONE)
  v2_constructor_state
val _ = check "codec v2 encoder: all term forms and hypothesis roots roundtrip"
  (#exact v2_constructor_result andalso
   #term_forms v2_constructor_result=[0,1,2,3,4] andalso
   #goals v2_constructor_result=3)

(* Append inside the focused selftest structure after all legacy195 checks.
   Every context below is captured after the prefix's Context.restore calls. *)
val v2c_truth = DB.fetch "bool" "TRUTH"
val v2c_add_thm = DB.fetch "arithmetic" "ADD_CLAUSES"
val v2c_mult_thm = DB.fetch "arithmetic" "MULT_CLAUSES"
val v2c_schema = "v2-compat-schema"
val v2c_facts = [("a",v2c_add_thm),("alias",v2c_add_thm),
  ("b",v2c_mult_thm),("pure",v2c_truth)]
fun v2c_context label = D.context {environment=Context.snapshot (),
  compatibility=label,schema=v2c_schema,facts=v2c_facts}
val v2c_source = v2c_context "v2-compat-source"
val v2c_other = v2c_context "v2-compat-other"
val v2c_target = v2c_context "v2-compat-target"
val v2c_schema_source = D.context {environment=Context.snapshot (),
  compatibility="v2-compat-source",schema="v2-compat-other-schema",
  facts=v2c_facts}
fun v2c_obs ctx subject theorem features dependencies provenance =
  case D.human ctx {subject=subject,theorem=theorem,features=features,
    dependencies=SOME dependencies,original_count=length dependencies,
    definition=false,provenance=provenance} of D.Verified value => value
  | _ => raise Fail "v2 compatibility observation"
fun v2c_add observation state = #state
  (D.add {epoch=D.epoch state,observation=observation} state)
fun v2c_observations ctx =
  [v2c_obs ctx D.Anonymous v2c_truth ["x","y"] ["a","alias"] "z",
   v2c_obs ctx D.Anonymous v2c_truth ["x","y"] ["a","alias"] "a",
   v2c_obs ctx (D.Saved "a") v2c_add_thm ["x"] ["a","alias"] "saved",
   v2c_obs ctx D.Anonymous v2c_truth ["pure"] ["pure"] "pure",
   v2c_obs ctx D.Anonymous v2c_truth ["x"] ["b"] "b"]
fun v2c_fold ctx observations = foldl
  (fn (observation,state) => v2c_add observation state)
  (D.empty ctx) observations
val v2c_state = v2c_fold v2c_source
  (v2c_observations v2c_source @
   [v2c_obs v2c_other D.Anonymous v2c_truth ["other"] ["b"] "other",
    v2c_obs v2c_schema_source (D.Saved "a") v2c_add_thm ["x"]
      ["a","alias"] "other schema"])
val v2c_first = SOME (hhAuthority.fixture "first")
val v2c_second = SOME (hhAuthority.fixture "second")
val v2c_deny = SOME (hhAuthority.fixture "deny")
val v2c_wire1 = D.encode_snapshot v2c_first v2c_state
val v2c_wire2 = D.test_encode_snapshot_v2 v2c_first v2c_state
fun v2c_decode context authority bytes =
  D.decode_snapshot {context=context,authority=authority} bytes
val v2c_load1 = v2c_decode v2c_target v2c_second v2c_wire1
val v2c_load2 = v2c_decode v2c_target v2c_second v2c_wire2
fun v2c_same_state left right = D.usage left=D.usage right andalso
  D.premise_counts left=D.premise_counts right andalso
  D.document_counts left=D.document_counts right andalso
  D.document_entries left=D.document_entries right andalso
  D.observation_entries left=D.observation_entries right andalso
  D.inactive_reasons left=D.inactive_reasons right
fun v2c_same_stored left right =
  v2c_same_state (D.snapshot_projection left) (D.snapshot_projection right)
  andalso D.snapshot_retained_usage left=D.snapshot_retained_usage right
  andalso D.snapshot_inactive_count left=D.snapshot_inactive_count right
  andalso D.test_v2_retained_rows left=D.test_v2_retained_rows right
  andalso D.test_v2_projection_rows left=D.test_v2_projection_rows right
  andalso D.test_v2_stamps left=D.test_v2_stamps right
val _ = check "codec v2: full V1/V2 identity, counts, DF and provenance parity"
  (v2c_same_stored v2c_load1 v2c_load2 andalso
   #active (D.usage (D.snapshot_projection v2c_load2))>0 andalso
   D.snapshot_inactive_count v2c_load2>0)
val _ = check "codec v2: default V1 and retained per-owner bytes stay stable"
  (String.substring(v2c_wire1,0,8)="HHDLTA01" andalso
   String.substring(v2c_wire2,0,8)="HHDLTA02" andalso
   D.encode_retained v2c_load1=v2c_wire1 andalso
   D.encode_retained v2c_load2=v2c_wire2)

val v2c_ax = valOf (D.fact_identity v2c_target "a")
val v2c_bx = valOf (D.fact_identity v2c_target "b")
val v2c_aliasx = valOf (D.fact_identity v2c_target "alias")
val v2c_purex = valOf (D.fact_identity v2c_target "pure")
val v2c_baseline = hhNB.compile
  {documents=[{identity="v2-base-a",features=[]},
              {identity="v2-base-b",features=[]},
              {identity="v2-base-pure",features=[]}],
   candidates=[{name="a",identity=v2c_ax,document="v2-base-a",pure=false},
               {name="b",identity=v2c_bx,document="v2-base-b",pure=false},
               {name="alias",identity=v2c_aliasx,document="v2-base-a",
                pure=false},
               {name="pure",identity=v2c_purex,document="v2-base-pure",
                pure=true}],
   observations=[]}
fun v2c_rank stored = let
  val state=D.snapshot_projection stored
  val model=hhNB.attach_count_rows v2c_baseline
    {documents=D.document_entries state,
     observations=D.observation_entries state,counts=D.count_rows state}
in hhNB.rank model {pool=["a","b"],goal_features=[(hash_string "y",1.0)],
  n=2} end
val _ = check "codec v2: NB rank consumes equivalent fresh exact identities"
  (v2c_rank v2c_load1=v2c_rank v2c_load2 andalso
   v2c_rank v2c_load2=["a","b"])
val v2c_simple = v2c_fold v2c_source (v2c_observations v2c_source)
val v2c_expected = v2c_fold v2c_target (v2c_observations v2c_target)
val v2c_simple_wire = D.test_encode_snapshot_v2 v2c_first v2c_simple
val _ = check "codec v2: active public strings match fresh observation keys"
  (v2c_same_state v2c_expected (D.snapshot_projection
    (v2c_decode v2c_target v2c_second v2c_simple_wire)))

val v2c_denied1 = v2c_decode v2c_target v2c_deny v2c_wire1
val v2c_denied2 = v2c_decode v2c_target v2c_deny v2c_wire2
val v2c_none = v2c_decode v2c_target NONE v2c_wire2
val _ = check "codec v2: authority denial keeps exact inactive evidence"
  (v2c_same_stored v2c_denied1 v2c_denied2 andalso
   #active (D.usage (D.snapshot_projection v2c_denied2))=0 andalso
   #active (D.usage (D.snapshot_projection v2c_none))=0 andalso
   D.encode_retained v2c_denied2=v2c_wire2)
val v2c_reactivated = D.stored_refresh
  {context=v2c_target,authority=v2c_second} v2c_denied2
val v2c_reactivated1 = D.stored_refresh
  {context=v2c_target,authority=v2c_second} v2c_denied1
val _ = check "codec v2: fresh certification reactivates retained owners"
  (v2c_same_stored v2c_reactivated1 v2c_reactivated andalso
   v2c_same_stored v2c_load2 v2c_reactivated andalso
   D.encode_retained v2c_reactivated=v2c_wire2)
val v2c_source_document = #identity (hd (D.document_entries v2c_simple))
val v2c_source_binding = valOf (D.fact_identity v2c_source "a")
val v2c_schema_equals_binding = D.context
  {environment=Context.snapshot (),compatibility="v2-compat-source",
   schema=v2c_source_binding,facts=v2c_facts}
val v2c_cross_category = v2c_fold v2c_schema_equals_binding
  [v2c_obs v2c_schema_equals_binding D.Anonymous v2c_truth ["x"] ["a"]
    "schema equals saved identity"]
val _ = check "codec v2: logical owner size equals exact V1 gather size"
  (D.test_v2_size_parity (fn _ => SOME "first") v2c_state andalso
   D.test_v2_size_parity (fn _ => NONE) v2c_simple)
val _ = check "codec v2: logical size deduplicates cross-category equality"
  (D.test_v2_size_parity (fn _ => SOME v2c_source_document) v2c_simple
   andalso D.test_v2_size_parity (fn _ => SOME v2c_source_binding) v2c_simple
   andalso D.test_v2_size_parity (fn _ => SOME "first") v2c_cross_category)

val v2c_new_origin = v2c_obs v2c_target D.Anonymous v2c_truth ["x","y"]
  ["a","alias"] "newest sorts after a"
fun v2c_update stored = #stored (D.stored_add
  {epoch=D.epoch (D.snapshot_projection stored),observation=v2c_new_origin,
   authority=v2c_second} stored)
val v2c_updated1 = v2c_update v2c_load1
val v2c_updated2 = v2c_update v2c_load2
val v2c_updated_wire = D.test_encode_retained_v2 v2c_updated2
val v2c_updated_round = v2c_decode v2c_target v2c_second v2c_updated_wire
val _ = check "codec v2: stamps retain order and newest representative"
  (not (null (D.test_v2_stamps v2c_updated2)) andalso
   v2c_same_stored v2c_updated1 v2c_updated2 andalso
   v2c_same_stored v2c_updated2 v2c_updated_round andalso
   D.encode_retained v2c_updated_round=v2c_updated_wire)

(* Independent binary packing. No structured encoder or validator creates
   these owners, including the positive raw grammar control below. *)
fun v2c_u n = String.implode (map (fn k => Char.chr ((n div k) mod 256))
  [16777216,65536,256,1])
fun v2c_text s = v2c_u (size s) ^ s
fun v2c_vec f xs = v2c_u (length xs) ^ String.concat (map f xs)
fun v2c_envelope magic body = let
  val prefix=magic ^ v2c_text body
in prefix ^ checksum prefix end
fun v2c_outer owners stamps = v2c_envelope "HHDLTA02"
  (v2c_u 1 ^ v2c_vec v2c_text owners ^
   v2c_vec (fn (owner,row,origin,time) =>
     String.concat (map v2c_u [owner,row,origin,time])) stamps)
fun v2c_unpack wire = let
  fun owners 0 at acc = (rev acc,at)
    | owners n at acc = let val bytes=u32 wire at
      in owners (n-1) (at+4+bytes)
        (String.substring(wire,at+4,bytes)::acc) end
  val (values,at)=owners (u32 wire 16) 20 []
  fun stamps 0 _ acc = rev acc
    | stamps n at acc = stamps (n-1) (at+16)
      ((u32 wire at,u32 wire (at+4),u32 wire (at+8),u32 wire (at+12))::acc)
in (values,stamps (u32 wire at) (at+4) []) end
val (v2c_owners1,v2c_stamps1)=v2c_unpack v2c_wire1
val (v2c_owners2,v2c_stamps2)=v2c_unpack v2c_wire2
fun v2c_mix _ ([],[]) = []
  | v2c_mix i (a::aa,b::bb) = (if i mod 2=0 then a else b)::
      v2c_mix (i+1) (aa,bb)
  | v2c_mix _ _ = raise Fail "v2 owner cardinality mismatch"
val v2c_empty_wire = v2c_outer [] []
val _ = check "codec v2: empty outer retains its explicit envelope version"
  (D.encode_retained (v2c_decode v2c_target NONE v2c_empty_wire)=
   v2c_empty_wire)
val v2c_legacy_inner_wire = v2c_outer v2c_owners1 v2c_stamps1
val _ = check "codec v2: all-legacy inner owners retain outer02 bytes"
  (D.encode_retained
     (v2c_decode v2c_target v2c_second v2c_legacy_inner_wire)=
   v2c_legacy_inner_wire)
val v2c_mixed_wire = v2c_outer
  (v2c_mix 0 (v2c_owners1,v2c_owners2)) v2c_stamps2
val v2c_mixed = v2c_decode v2c_target v2c_second v2c_mixed_wire
val _ = check "codec v2: grouped outer accepts mixed V1/V2 owner payloads"
  (length v2c_owners1>=2 andalso v2c_stamps1=v2c_stamps2 andalso
   v2c_same_stored v2c_load1 v2c_mixed andalso
   D.encode_retained v2c_mixed=v2c_mixed_wire)

datatype v2c_type = V2CVar of string
  | V2COper of string * string * int list
datatype v2c_term = V2CFree of string * int | V2CBound of int * int
  | V2CConst of string * string * int | V2CApply of int * int
  | V2CAbs of int * int
datatype v2c_subject = V2CAnonymous of int | V2CSaved of int
type v2c_recipe =
  {descriptors:(string * string * string option) list,
   types:v2c_type list,terms:v2c_term list,goals:(int list * int) list,
   bindings:(int * string * int) list,
   documents:(int * v2c_subject * string list * int list) list,
   rows:(int * int list * string list * string * int * int) list}
fun v2c_insert x [] = [x]
  | v2c_insert x (y::ys) = case String.compare(x,y) of EQUAL => y::ys
      | LESS => x::y::ys | GREATER => y::v2c_insert x ys
fun v2c_sorted xs = foldl (fn (s,acc) => v2c_insert s acc) [] xs
fun v2c_atoms ({descriptors,types,terms,bindings,documents,rows,...}
    :v2c_recipe) = v2c_sorted
  (List.concat (map (fn (c,s,w) => c::s::
    (case w of NONE => [] | SOME value => [value])) descriptors) @
   List.concat (map (fn V2CVar n => [n]
     | V2COper(thy,name,_) => [thy,name]) types) @
   List.concat (map (fn V2CFree(n,_) => [n] | V2CConst(thy,n,_) => [thy,n]
     | _ => []) terms) @ map #2 bindings @
   List.concat (map #3 documents) @
   List.concat (map (fn (_,_,origins,representative,_,_) =>
     representative::origins) rows))
fun v2c_pack_numbers number atoms
    ({descriptors,types,terms,goals,bindings,documents,rows}:v2c_recipe) = let
  fun atom s = let
    fun find _ [] = raise Fail "v2 raw atom missing"
      | find i (x::xs) = if x=s then v2c_u i else find (i+1) xs
  in find 0 atoms end
  fun refs values = v2c_vec v2c_u values
  fun descriptor (c,s,w) = atom c ^ atom s ^
    (case w of NONE => v2c_u 0 | SOME value => v2c_u 1 ^ atom value)
  fun typ (V2CVar n) = v2c_u 0 ^ atom n
    | typ (V2COper(thy,name,args)) =
        v2c_u 1 ^ atom thy ^ atom name ^ refs args
  fun term (V2CFree(n,t)) = v2c_u 0 ^ atom n ^ v2c_u t
    | term (V2CBound(n,t)) = v2c_u 1 ^ v2c_u n ^ v2c_u t
    | term (V2CConst(thy,n,t)) = v2c_u 2 ^ atom thy ^ atom n ^ v2c_u t
    | term (V2CApply(f,x)) = v2c_u 3 ^ v2c_u f ^ v2c_u x
    | term (V2CAbs(t,b)) = v2c_u 4 ^ v2c_u t ^ v2c_u b
  fun document (d,subject,raw,features) = v2c_u d ^
    (case subject of V2CAnonymous g => v2c_u 0 ^ v2c_u g
      | V2CSaved b => v2c_u 1 ^ v2c_u b) ^ v2c_vec atom raw ^
    v2c_vec number features
  fun row (d,ps,origins,representative,bytes,incidences) =
    v2c_u d ^ refs ps ^ v2c_vec atom origins ^ atom representative ^
    v2c_u bytes ^ v2c_u incidences
in v2c_envelope "HHDLTA02" (String.concat
  [v2c_vec v2c_text atoms,v2c_vec descriptor descriptors,
   v2c_vec typ types,v2c_vec term terms,
   v2c_vec (fn (hs,c) => refs hs ^ v2c_u c) goals,
   v2c_vec (fn (d,n,g) => v2c_u d ^ atom n ^ v2c_u g) bindings,
   v2c_vec document documents,v2c_vec row rows]) end
fun v2c_pack atoms recipe =
  v2c_pack_numbers (v2c_text o Int.toString) atoms recipe
fun v2c_owner recipe = v2c_pack (v2c_atoms recipe) recipe
val v2c_origin = old_sequence "human" ["v2 raw"]
val v2c_raw : v2c_recipe =
  {descriptors=[("v2-compat-source",v2c_schema,SOME "first")],
   types=[V2COper("min","bool",[])],
   terms=[V2CConst("bool","T",0)],goals=[([],0)],bindings=[],
   documents=[(0,V2CAnonymous 0,["f"],[hash_string "f"])],
   rows=[(0,[],[v2c_origin],v2c_origin,8,0)]}
fun v2c_change_types (r:v2c_recipe) types : v2c_recipe =
  {descriptors= #descriptors r,types=types,terms= #terms r,goals= #goals r,
   bindings= #bindings r,documents= #documents r,rows= #rows r}
fun v2c_change_terms (r:v2c_recipe) terms goals : v2c_recipe =
  {descriptors= #descriptors r,types= #types r,terms=terms,goals=goals,
   bindings= #bindings r,documents= #documents r,rows= #rows r}
fun v2c_change_docs (r:v2c_recipe) documents rows : v2c_recipe =
  {descriptors= #descriptors r,types= #types r,terms= #terms r,
   goals= #goals r,bindings= #bindings r,documents=documents,rows=rows}
fun v2c_raw_wire recipe = v2c_outer [v2c_owner recipe] []
val v2c_raw_good = v2c_raw_wire v2c_raw
val v2c_raw_loaded = v2c_decode v2c_target v2c_second v2c_raw_good
val v2c_raw_expected = v2c_fold v2c_target
  [v2c_obs v2c_target D.Anonymous v2c_truth ["f"] [] "v2 raw"]
val _ = check "codec v2: independently packed positive owner reaches load"
  (v2c_same_state v2c_raw_expected (D.snapshot_projection v2c_raw_loaded))

fun v2c_is_malformed bytes = case Exn.capture
    (v2c_decode v2c_target v2c_second) bytes of
    Exn.Exn (D.CodecFailure (D.Malformed _)) => true
  | Exn.Exn Interrupt => raise Interrupt | _ => false
fun v2c_is_resource bytes = case Exn.capture
    (v2c_decode v2c_target v2c_second) bytes of
    Exn.Exn (D.CodecFailure (D.Resource _)) => true
  | Exn.Exn Interrupt => raise Interrupt | _ => false
fun v2c_resource_reason reason bytes = case Exn.capture
    (v2c_decode v2c_target v2c_second) bytes of
    Exn.Exn (D.CodecFailure (D.Resource actual)) => actual=reason
  | Exn.Exn Interrupt => raise Interrupt | _ => false
fun v2c_bad label recipe = check ("codec v2 malformed: " ^ label)
  (v2c_is_malformed (v2c_raw_wire recipe))
val _ = check "codec v2 malformed: duplicate and unordered atom tables"
  (v2c_is_malformed (v2c_outer [v2c_pack
     (hd (v2c_atoms v2c_raw)::v2c_atoms v2c_raw) v2c_raw] []) andalso
   v2c_is_malformed (v2c_outer
     [v2c_pack (rev (v2c_atoms v2c_raw)) v2c_raw] []))
val _ = check "codec v2 malformed: unused atom is rejected"
  (v2c_is_malformed (v2c_outer [v2c_pack
    (v2c_sorted ("unused-atom"::v2c_atoms v2c_raw)) v2c_raw] []))
val _ = v2c_bad "out-of-range type reference"
  (v2c_change_terms v2c_raw [V2CConst("bool","T",1)] [([],0)])
val _ = v2c_bad "forward and cyclic type reference"
  (v2c_change_types v2c_raw [V2COper("min","fun",[0,0])])
val _ = v2c_bad "forward term reference"
  (v2c_change_terms v2c_raw
    [V2CApply(1,1),V2CConst("bool","T",0)] [([],0)])
val _ = v2c_bad "cyclic term reference"
  (v2c_change_terms v2c_raw [V2CApply(0,0)] [([],0)])
val _ = v2c_bad "non-boolean root"
  (v2c_change_terms
    (v2c_change_types v2c_raw [V2CVar "'v2_nonbool"])
    [V2CFree("x",0)] [([],0)])
val _ = v2c_bad "application of a boolean as a function"
  (v2c_change_terms v2c_raw
    [V2CConst("bool","T",0),V2CApply(0,0)] [([],1)])
val _ = v2c_bad "application domain mismatch"
  (v2c_change_terms (v2c_change_types v2c_raw
    [V2COper("min","bool",[]),V2COper("min","fun",[0,0]),
     V2CVar "'v2_wrong_domain"])
    [V2CFree("f",1),V2CFree("x",2),V2CApply(0,1)] [([],2)])
val _ = v2c_bad "out-of-scope bound variable"
  (v2c_change_terms v2c_raw [V2CBound(0,0)] [([],0)])
val _ = v2c_bad "bound variable type differs from binder environment"
  (v2c_change_terms (v2c_change_types v2c_raw
    [V2CVar "'v2_binder",V2COper("min","bool",[])])
    [V2CBound(0,1),V2CAbs(0,0),V2CFree("x",0),V2CApply(1,2)] [([],3)])
val _ = v2c_bad "hypothesis order follows term ordering"
  (v2c_change_terms v2c_raw [V2CFree("q",0),V2CFree("p",0),
    V2CConst("bool","T",0)] [([0,1],2)])
val _ = v2c_bad "duplicate hypothesis roots"
  (v2c_change_terms v2c_raw
    [V2CFree("p",0),V2CConst("bool","T",0)] [([0,0],1)])
val v2c_scoped_control = v2c_change_terms v2c_raw
  [V2CBound(0,0),V2CAbs(0,0),V2CConst("bool","T",0),V2CApply(1,2)]
  [([],3)]
val _ = check "codec v2: bound recipe is valid in its original environment"
  (#active (D.usage (D.snapshot_projection (v2c_decode v2c_target v2c_second
    (v2c_raw_wire v2c_scoped_control))))=1)
val v2c_shared_bound = v2c_change_terms
  (v2c_change_types v2c_raw
    [V2COper("min","bool",[]),V2COper("min","fun",[0,0])])
  [V2CBound(0,0),V2CAbs(0,0),V2CConst("bool","T",0),V2CApply(1,2),
   V2CAbs(1,0),V2CFree("f",1),V2CApply(4,5)] [([],3),([],6)]
val _ = v2c_bad "shared bound is checked in each goal environment"
  (v2c_change_docs v2c_shared_bound
    [(0,V2CAnonymous 0,["f"],[hash_string "f"]),
     (0,V2CAnonymous 1,["f"],[hash_string "f"])]
    [(0,[],[v2c_origin],v2c_origin,8,0),
     (1,[],[v2c_origin],v2c_origin,8,0)])
val _ = v2c_bad "unused recipe"
  (v2c_change_terms v2c_raw
    [V2CConst("bool","T",0),V2CConst("bool","F",0)] [([],0)])
val _ = v2c_bad "duplicate exact type recipe"
  (v2c_change_types v2c_raw
    [V2COper("min","bool",[]),V2COper("min","bool",[])])
val _ = v2c_bad "duplicate exact term recipe"
  (v2c_change_terms v2c_raw
    [V2CConst("bool","T",0),V2CConst("bool","T",0)] [([],1)])
val _ = v2c_bad "duplicate exact goal recipe"
  (v2c_change_terms v2c_raw (#terms v2c_raw) [([],0),([],0)])
val _ = v2c_bad "duplicate document ignores derived numeric features"
  (v2c_change_docs v2c_raw
    [(0,V2CAnonymous 0,["f"],[hash_string "f"]),
     (0,V2CAnonymous 0,["f"],[hash_string "g"])]
    [(0,[],[v2c_origin],v2c_origin,8,0),
     (1,[],[v2c_origin],v2c_origin,8,0)])
val _ = v2c_bad "duplicate observation row"
  (v2c_change_docs v2c_raw (#documents v2c_raw)
    [hd (#rows v2c_raw),hd (#rows v2c_raw)])
val _ = v2c_bad "legacy semantic row order"
  (v2c_change_docs v2c_raw
    [(0,V2CAnonymous 0,["g"],[hash_string "g"]),
     (0,V2CAnonymous 0,["f"],[hash_string "f"])]
    [(0,[],[v2c_origin],v2c_origin,8,0),
     (1,[],[v2c_origin],v2c_origin,8,0)])
val _ = v2c_bad "unordered raw features"
  (v2c_change_docs v2c_raw
    [(0,V2CAnonymous 0,["g","f"],
      if hash_string "f"<hash_string "g" then
        [hash_string "f",hash_string "g"]
      else [hash_string "g",hash_string "f"])] (#rows v2c_raw))
val _ = v2c_bad "numeric feature set must match exact raw hashes"
  (v2c_change_docs v2c_raw [(0,V2CAnonymous 0,["f"],[])] (#rows v2c_raw))
val _ = v2c_bad "numeric feature duplicates"
  (v2c_change_docs v2c_raw
    [(0,V2CAnonymous 0,["f"],[hash_string "f",hash_string "f"])]
    (#rows v2c_raw))
val _ = check "codec v2 malformed: signed feature text is canonical"
  (List.all (fn text => v2c_is_malformed (v2c_outer
    [v2c_pack_numbers (fn _ => v2c_text text) (v2c_atoms v2c_raw) v2c_raw]
    [])) ["00","~0","+0","-1"," 0","0x0"])
val _ = v2c_bad "representative must belong to origin set"
  (v2c_change_docs v2c_raw (#documents v2c_raw)
    [(0,[],[v2c_origin],old_sequence "human" ["absent"],8,0)])
val _ = v2c_bad "duplicate provenance"
  (v2c_change_docs v2c_raw (#documents v2c_raw)
    [(0,[],[v2c_origin,v2c_origin],v2c_origin,8,0)])
val _ = v2c_bad "base bytes"
  (v2c_change_docs v2c_raw (#documents v2c_raw)
    [(0,[],[v2c_origin],v2c_origin,16,0)])
val _ = v2c_bad "exact raw incidences"
  (v2c_change_docs v2c_raw (#documents v2c_raw)
    [(0,[],[v2c_origin],v2c_origin,8,1)])

val v2c_cross_schema : v2c_recipe =
  {descriptors=[("v2-compat-source",v2c_schema,SOME "first"),
    ("v2-compat-source","v2-compat-other-schema",SOME "first")],
   types= #types v2c_raw,terms= #terms v2c_raw,goals= #goals v2c_raw,
   bindings=[(0,"pure",0)],
   documents=[(0,V2CSaved 0,["f"],[hash_string "f"]),
              (1,V2CSaved 0,["f"],[hash_string "f"])],
   rows=[(0,[],[v2c_origin],v2c_origin,8,0),
         (1,[],[v2c_origin],v2c_origin,8,0)]}
val v2c_cross_layout = D.test_v2_layout (v2c_owner v2c_cross_schema)
val _ = check "codec v2: binding identity shares across schema descriptors"
  (#1 v2c_cross_layout=[valOf (D.fact_identity v2c_source "pure")] andalso
   length (#2 v2c_cross_layout)=2 andalso
   hd (#2 v2c_cross_layout)<>hd (tl (#2 v2c_cross_layout)))
fun v2c_schema_owner descriptor : v2c_recipe =
  {descriptors=[descriptor],types= #types v2c_cross_schema,
   terms= #terms v2c_cross_schema,goals= #goals v2c_cross_schema,
   bindings=[(0,"pure",0)],
   documents=[(0,V2CSaved 0,["f"],[hash_string "f"])],
   rows=[(0,[],[v2c_origin],v2c_origin,8,0)]}
val v2c_cross_wire = v2c_outer (map
  (v2c_owner o v2c_schema_owner) (#descriptors v2c_cross_schema)) []
val v2c_cross_loaded = v2c_decode v2c_target v2c_second v2c_cross_wire
val _ = check "codec v2: public schema owners retain independent authority"
  (#observations (D.snapshot_retained_usage v2c_cross_loaded)=2 andalso
   D.snapshot_inactive_count v2c_cross_loaded=1 andalso
   #active (D.usage (D.snapshot_projection v2c_cross_loaded))=1)
val _ = check "codec v2 malformed: public mixed-descriptor owner rejects"
  (v2c_is_malformed (v2c_raw_wire v2c_cross_schema))
fun v2c_cross_bindings bindings : v2c_recipe =
  {descriptors= #descriptors v2c_cross_schema,
   types= #types v2c_cross_schema,terms= #terms v2c_cross_schema,
   goals= #goals v2c_cross_schema,bindings=bindings,
   documents= #documents v2c_cross_schema,rows= #rows v2c_cross_schema}
fun v2c_layout_bad label recipe = check ("codec v2 malformed: " ^ label)
  ((D.test_v2_layout (v2c_owner recipe); false)
   handle D.CodecFailure (D.Malformed _) => true)
val _ = v2c_layout_bad
  "binding representative descriptor is first-use document"
  (v2c_cross_bindings [(1,"pure",0)])
val _ = v2c_layout_bad "binding duplicate key excludes schema"
  (v2c_change_docs (v2c_cross_bindings [(0,"pure",0),(1,"pure",0)])
    [(0,V2CSaved 0,["f"],[hash_string "f"]),
     (1,V2CSaved 1,["f"],[hash_string "f"])] (#rows v2c_cross_schema))

val v2c_collision = String.implode (map Char.chr
  (if hash_modulo=1002487 then [14,129,194]
   else [2,103,239,128,99,20,144]))
val v2c_collision_recipe = v2c_change_docs v2c_raw
  [(0,V2CAnonymous 0,["",v2c_collision],[0])] (#rows v2c_raw)
val v2c_collision_load = v2c_decode v2c_target v2c_second
  (v2c_raw_wire v2c_collision_recipe)
val v2c_collision_expected = v2c_fold v2c_target
  [v2c_obs v2c_target D.Anonymous v2c_truth ["",v2c_collision] [] "v2 raw"]
val _ = check "codec v2: raw collisions preserve exact document identity"
  (v2c_collision<>"" andalso hash_string v2c_collision=hash_string ""
   andalso v2c_same_state v2c_collision_expected
     (D.snapshot_projection v2c_collision_load))

val (v2c_updated_owners,v2c_updated_stamps)=v2c_unpack v2c_updated_wire
val _ = check "codec v2 malformed: stamp owner, row, origin and time"
  (not (null v2c_updated_stamps) andalso
   List.all (fn stamp => v2c_is_malformed
     (v2c_outer v2c_updated_owners [stamp]))
     [(length v2c_updated_owners,0,0,1),(0,4294967295,0,1),
      (0,0,4294967295,1),(0,0,0,0)] andalso
   v2c_is_malformed (v2c_outer v2c_updated_owners
     [hd v2c_updated_stamps,hd v2c_updated_stamps]))

(* These complete, well-typed recipes share symbolic DAGs. Their unfolded
   type work or logical legacy document bytes exceed the independent caps. *)
fun v2c_type_growth n = let
  val chain=V2CVar "'v2_expansion" :: List.tabulate(n,
    fn i => V2COper("min","fun",[i,i]))
  val types=chain @ [V2COper("min","bool",[]),
    V2COper("min","fun",[n,n+1]),V2COper("min","fun",[n,n+2])]
in v2c_change_terms (v2c_change_types v2c_raw types)
  [V2CConst("min","=",n+3),V2CFree("x",n),
   V2CApply(0,1),V2CApply(2,1)] [([],3)] end
fun v2c_formula depth count = let
  fun build 0 _ last acc = (last,rev acc)
    | build n next last acc = build (n-1) (next+2) (next+1)
        (V2CApply(next,1)::V2CApply(0,last)::acc)
  val (last,terms)=build depth 2 1
    [V2CConst("bool","T",0),V2CConst("bool","/\\",2)]
  val recipe=v2c_change_terms (v2c_change_types v2c_raw
    [V2COper("min","bool",[]),V2COper("min","fun",[0,0]),
     V2COper("min","fun",[0,1])]) terms [([],last)]
  fun feature i = "feature" ^ StringCvt.padLeft #"0" 4 (Int.toString i)
in v2c_change_docs recipe
  (List.tabulate(count,fn i => (0,V2CAnonymous 0,[feature i],
    [hash_string (feature i)])))
  (List.tabulate(count,fn i => (i,[],[v2c_origin],v2c_origin,8,0))) end
val v2c_formula_control = v2c_decode v2c_target v2c_second
  (v2c_raw_wire (v2c_formula 3 4))
val _ = check "codec v2 resources: shared symbolic formula control loads"
  (#observations (D.snapshot_retained_usage v2c_formula_control)=4 andalso
   #active (D.usage (D.snapshot_projection v2c_formula_control))=4)
val v2c_expansion_wire = v2c_raw_wire (v2c_type_growth 28)
val _ = check "codec v2 resources: unfolded type work exceeds compressed size"
  (size v2c_expansion_wire<65536 andalso v2c_is_resource v2c_expansion_wire)
val v2c_depth_wire = v2c_raw_wire (v2c_type_growth 4096)
val _ = check "codec v2 resources: deep backward recipes retain depth cap"
  (size v2c_depth_wire<1048576 andalso
   v2c_resource_reason "type depth" v2c_depth_wire)
fun v2c_wide_type arity = v2c_change_terms
  (v2c_change_types v2c_raw
    [V2COper("min","bool",[]),
     V2COper("v2_foreign","wide",List.tabulate(arity,fn _ => 0)),
     V2COper("min","fun",[1,0])])
  [V2CFree("predicate",2),V2CFree("argument",1),V2CApply(0,1)] [([],2)]
val v2c_wide_control = v2c_decode v2c_target NONE
  (v2c_raw_wire (v2c_wide_type 2))
val _ = check "codec v2 resources: neutral wide-type control loads"
  (#observations (D.snapshot_retained_usage v2c_wide_control)=1 andalso
   D.snapshot_inactive_count v2c_wide_control=1)
val v2c_wide_wire = v2c_raw_wire (v2c_wide_type 360000)
val _ = check "codec v2 resources: wide parent metadata is bounded"
  (size v2c_wide_wire<2097152 andalso
   v2c_resource_reason "v2 scratch" v2c_wide_wire)
val v2c_logical_wire = v2c_raw_wire (v2c_formula 1800 8192)
val _ = check "codec v2 resources: expanded semantic bytes precede allocation"
  (size v2c_logical_wire<1048576 andalso
   v2c_resource_reason "semantic state" v2c_logical_wire)
val v2c_count_control = v2c_decode v2c_target v2c_second
  (v2c_raw_wire (v2c_formula 1 (#observations D.limits)))
val _ = check "codec v2 resources: exact observation/document count cap loads"
  (#observations (D.snapshot_retained_usage v2c_count_control)=
     #observations D.limits andalso
   #documents (D.snapshot_retained_usage v2c_count_control)=
     #documents D.limits)
val v2c_mixed_overflow = v2c_outer
  [hd v2c_owners1,v2c_owner (v2c_formula 1 (#observations D.limits))] []
val _ = check "codec v2 resources: mixed overflow publishes no partial owner"
  (v2c_resource_reason "aggregate owner quota" v2c_mixed_overflow andalso
   D.encode_retained v2c_load2=v2c_wire2 andalso
   v2c_same_stored v2c_raw_loaded
     (v2c_decode v2c_target v2c_second v2c_raw_good))
val _ = check "codec v2 resources: count cap plus one rejects early"
  (v2c_is_resource (v2c_raw_wire
     (v2c_formula 1 (#observations D.limits+1))) andalso
   v2c_is_resource (v2c_outer [v2c_envelope "HHDLTA02"
     (v2c_u 4294967295 ^ String.concat
       (List.tabulate(7,fn _ => v2c_u 0)))] []))
val _ = check "codec v2 resources: raw feature count is independently bounded"
  (v2c_is_resource (v2c_raw_wire (v2c_change_docs v2c_raw
    [(0,V2CAnonymous 0,List.tabulate(#features D.limits+1,
      fn i => "f" ^ StringCvt.padLeft #"0" 4 (Int.toString i)),[])]
    (#rows v2c_raw))))
val v2c_premise_limit : v2c_recipe =
  {descriptors= #descriptors v2c_raw,types= #types v2c_raw,
   terms= #terms v2c_raw,goals= #goals v2c_raw,
   bindings=List.tabulate(21,fn i => (0,"p" ^ Int.toString i,0)),
   documents= #documents v2c_raw,
   rows=[(0,List.tabulate(21,fn i => i),[v2c_origin],v2c_origin,176,21)]}
val _ = check "codec v2 resources: premise vector keeps exact per-row cap"
  (v2c_is_resource (v2c_raw_wire v2c_premise_limit))
val _ = check "codec v2 resources: failed preflights publish no partial owner"
  (D.encode_retained v2c_load2=v2c_wire2 andalso
   v2c_same_stored v2c_load2
     (v2c_decode v2c_target v2c_second v2c_wire2))

val _ = check "codec v2 resources: source bound accumulates across owners"
  (D.test_v2_aggregate_limits true)
val _ = check "codec v2 resources: payload bound accumulates across owners"
  (D.test_v2_aggregate_limits false)

val v2c_probe_tags = ["preflight","neutral-before","neutral-after",
  "live-before","live-after","certificate-hit",
  "admission-before","admission-after"]
fun v2c_abort_at interrupt tag = let
  val calls=ref 0
  val before=D.encode_retained v2c_load2
  val _ = D.test_set_v2_probe (fn stage => if stage=tag then
    (calls := !calls+1;
     if interrupt then raise Interrupt else raise Fail "v2 injected failure")
    else ())
  val outcome=Exn.capture (v2c_decode v2c_target v2c_second) v2c_wire2
  val _ = D.test_set_v2_probe (fn _ => ())
  val rejected=case outcome of
      Exn.Exn Interrupt => interrupt
    | Exn.Exn (D.CodecFailure (D.Malformed "v2 injected failure")) =>
        not interrupt
    | _ => false
in !calls=1 andalso rejected andalso before=D.encode_retained v2c_load2
  andalso v2c_same_stored v2c_load2
    (v2c_decode v2c_target v2c_second v2c_wire2) end
val _ = List.app (fn tag => check ("codec v2 Interrupt cleanup: " ^ tag)
  (v2c_abort_at true tag)) v2c_probe_tags
val _ = List.app (fn tag => check ("codec v2 Fail cleanup: " ^ tag)
  (v2c_abort_at false tag)) v2c_probe_tags

(* Every restore advances the mutation serial, even if the environment
   pointer agrees. Capture new contexts on every iteration and recovery. *)
fun v2c_restore_at tag = let
  val target=v2c_context "v2-compat-target"
  val snapshot=Context.snapshot ()
  val calls=ref 0
  val _ = D.test_set_v2_probe (fn stage => if stage=tag andalso !calls=0 then
    (calls := 1; Context.restore snapshot) else ())
  val outcome=Exn.capture (v2c_decode target v2c_second) v2c_wire2
  val _ = D.test_set_v2_probe (fn _ => ())
  val rejected=case outcome of
      Exn.Exn (D.CodecFailure (D.Unauthorized _)) => true
    | Exn.Exn Interrupt => raise Interrupt | _ => false
  val fresh=v2c_context "v2-compat-target"
in !calls=1 andalso rejected andalso
  v2c_same_stored (v2c_decode fresh v2c_second v2c_wire1)
    (v2c_decode fresh v2c_second v2c_wire2) end
val _ = List.app (fn tag => check ("codec v2 Context.restore fence: " ^ tag)
  (v2c_restore_at tag)) v2c_probe_tags

(* An actual namespace write leaves Context's pointer and serial unchanged.
   Fixture generation records both legs of the observed ABA transition. *)
val _ = if smlExecute.quse_string
  "val task18_v2_compat_namespace = boolTheory.TRUTH" then ()
  else raise Fail "v2 namespace setup"
val _ = if smlExecute.quse_string
  "val task18_v2_compat_other = arithmeticTheory.ADD_CLAUSES" then ()
  else raise Fail "v2 namespace alternate setup"
val v2c_namespace_original = valOf (#lookupVal PolyML.globalNameSpace
  "task18_v2_compat_namespace")
val v2c_namespace_other = valOf (#lookupVal PolyML.globalNameSpace
  "task18_v2_compat_other")
fun v2c_persistence_context () = D.persistence_context
  {environment=Context.snapshot (),compatibility="v2-compat-target",
   schema=v2c_schema,facts=v2c_facts}
fun v2c_namespace_at tag = let
  val target=v2c_persistence_context ()
  val snapshot=Context.snapshot ()
  val generation=Context.mutation_serial ()
  val calls=ref 0
  val initially_current=Option.isSome
    (D.capture_authority (hhAuthority.fixture_recorder ()) target)
  val _ = D.test_set_v2_probe (fn stage => if stage=tag andalso !calls=0 then
    (calls := 1;
     hhAuthority.fixture_enter
       ("task18_v2_compat_namespace",v2c_namespace_other);
     hhAuthority.fixture_enter
       ("task18_v2_compat_namespace",v2c_namespace_original)) else ())
  val outcome=Exn.capture (v2c_decode target v2c_second) v2c_wire2
  val _ = D.test_set_v2_probe (fn _ => ())
  val rejected=case outcome of
      Exn.Exn (D.CodecFailure (D.Unauthorized _)) => true
    | Exn.Exn Interrupt => raise Interrupt | _ => false
  val fresh=v2c_persistence_context ()
in initially_current andalso !calls=1 andalso rejected andalso
  PolyML.pointerEq(snapshot,Context.snapshot ()) andalso
  generation=Context.mutation_serial () andalso
  not (Option.isSome
    (D.capture_authority (hhAuthority.fixture_recorder ()) target)) andalso
  v2c_same_stored (v2c_decode fresh v2c_second v2c_wire1)
    (v2c_decode fresh v2c_second v2c_wire2) end
val _ = List.app (fn tag => check ("codec v2 namespace ABA fence: " ^ tag)
  (v2c_namespace_at tag))
  ["live-before","live-after","certificate-hit","admission-after"]

(* Fresh captures after every preceding restore/namespace fence probe. *)
val default_v2_source = v2c_context "default-v2-source"
val default_v2_target = v2c_context "default-v2-target"
fun default_v2_original ctx = v2c_obs ctx D.Anonymous v2c_truth
  ["default-old"] ["a","alias"] "default original"
val default_v2_state = v2c_fold default_v2_source
  [default_v2_original default_v2_source]
val default_v2_expected = v2c_fold default_v2_target
  [default_v2_original default_v2_target]
val default_v2_wire = PublicD.encode_snapshot v2c_first default_v2_state
fun default_v2_decode bytes = PublicD.decode_snapshot
  {context=default_v2_target,authority=v2c_second} bytes
val default_v2_loaded = default_v2_decode default_v2_wire
fun default_v2_versions bytes = let
  val (owners,_) = v2c_unpack bytes
in (String.substring(bytes,0,8),
    map (fn owner => String.substring(owner,0,8)) owners) end
val default_v2_empty = PublicD.encode_snapshot NONE
  (PublicD.empty default_v2_source)
val _ = check "codec default v2: public writer and exact roundtrip"
  (default_v2_versions default_v2_wire=("HHDLTA02",["HHDLTA02"]) andalso
   default_v2_wire=D.test_encode_snapshot_v2 v2c_first default_v2_state
   andalso v2c_same_state default_v2_expected
     (PublicD.snapshot_projection default_v2_loaded) andalso
   String.substring(default_v2_empty,0,8)="HHDLTA02" andalso
   PublicD.encode_retained (default_v2_decode default_v2_empty)=
     default_v2_empty)
val default_v2_new = v2c_obs default_v2_target D.Anonymous v2c_truth
  ["default-new"] ["b"] "default learned"
fun default_v2_learn observation stored = PublicD.stored_add
  {epoch=PublicD.epoch (PublicD.snapshot_projection stored),
   observation=observation,authority=v2c_second} stored
val default_v2_change = default_v2_learn default_v2_new default_v2_loaded
val default_v2_updated = #stored default_v2_change
val default_v2_saved = PublicD.encode_retained default_v2_updated
val default_v2_round = default_v2_decode default_v2_saved
val default_v2_expected2 = v2c_add default_v2_new default_v2_expected
val _ = check "codec default v2: load learn new owner save stays v2"
  ((case #outcome default_v2_change of PublicD.Accepted => true | _ => false)
   andalso default_v2_versions default_v2_saved=
     ("HHDLTA02",["HHDLTA02","HHDLTA02"]) andalso
   #observations (PublicD.snapshot_retained_usage default_v2_updated)=2
   andalso v2c_same_state default_v2_expected2
     (PublicD.snapshot_projection default_v2_updated) andalso
   v2c_same_stored default_v2_updated default_v2_round andalso
   PublicD.encode_retained default_v2_round=default_v2_saved)
val default_v1_wire = D.encode_snapshot v2c_first default_v2_state
val default_v1_loaded = default_v2_decode default_v1_wire
val default_v1_change = default_v2_learn default_v2_new default_v1_loaded
val default_v1_updated = #stored default_v1_change
val default_v1_saved = PublicD.encode_retained default_v1_updated
val _ = check "codec default v2: retained v1 new owners keep v1"
  (PublicD.encode_retained default_v1_loaded=default_v1_wire andalso
   default_v2_versions default_v1_saved=
     ("HHDLTA01",["HHDLTA01","HHDLTA01"]) andalso
   v2c_same_state default_v2_expected2
     (PublicD.snapshot_projection default_v1_updated) andalso
   v2c_same_stored default_v1_updated (default_v2_decode default_v1_saved))
val default_v2_reset = PublicD.stored_reset default_v2_loaded
val default_v2_relearned = #stored
  (default_v2_learn default_v2_new default_v2_reset)
val default_v2_reset_saved = PublicD.encode_retained default_v2_relearned
val _ = check "codec default v2: reset and learn inherit v2"
  (default_v2_versions (PublicD.encode_retained default_v2_reset)=
     ("HHDLTA02",[]) andalso
   default_v2_versions default_v2_reset_saved=("HHDLTA02",["HHDLTA02"])
   andalso v2c_same_state (v2c_fold default_v2_target [default_v2_new])
     (PublicD.snapshot_projection default_v2_relearned) andalso
   v2c_same_stored default_v2_relearned
     (default_v2_decode default_v2_reset_saved))

(* Append inside the existing selftest; preserve all original assertions. *)
val _ = check "exact index: collisions preserve exact equality and work"
  (D.test_exact_index_collision ())
val _ = check "exact index: zero capacity and registration failure scan all"
  (D.test_exact_index_zero ())
val _ = check "exact index: cap1 preserves first unindexed suffix duplicate"
  (D.test_exact_index_suffix ())
val _ = check "exact index: mandatory reserve evicts and enforces its limit"
  (D.test_exact_index_eviction ())
val _ = check "exact index: indexed and suffix Interrupt recover safely"
  (D.test_exact_index_interrupt ())

val _ = check "V2 serializer: signed limits, atom remap and CRC roundtrip"
  (D.test_serialize_v2_numbers ())

val _ = check "exact index: full hashes filter hints, collisions stay exact"
  (D.test_exact_index_hints ())
val _ = check "exact index: growth, bounded failure and Interrupt recovery"
  (D.test_exact_index_growth ())


val _ = check "compact terms: checked view bounds, exact reads and work"
  (D.test_compact_terms (#wire v2_constructor_result)
    (v2c_owner (v2c_change_terms v2c_raw [V2CApply(0,0)] [([],0)])))
val _ = check "compact caches: validate/render, lengths and Interrupt recovery"
  (D.test_compact_materializer (#wire v2_collision_result))
val compact_evicted = D.test_compact_symbol_eviction
  (fn () => default_v2_decode default_v2_wire)
val _ = check "compact memo: mandatory scratch evicts and preserves restore"
  (#2 compact_evicted>0 andalso
   v2c_same_stored default_v2_loaded (#1 compact_evicted))

val raw_refs_recipe = v2c_change_docs v2c_raw
  [(0,V2CAnonymous 0,["f","g"],
    mk_fast_set Int.compare [hash_string "f",hash_string "g"])]
  (#rows v2c_raw)
val raw_refs_wire = v2c_owner raw_refs_recipe
val _ = check "V2 raw references: owned/wire hash, text and wire agree"
  (D.test_raw_refs_equivalence raw_refs_wire)
val _ = check "V2 raw references: checked view and owned bounds agree"
  (D.test_raw_refs_bounds raw_refs_wire)
val _ = check "V2 raw references: malformed IDs/count/order fail upfront"
  (D.test_raw_refs_prevalidation raw_refs_wire)


val _ = check "atom hash memo: exact hits and full numeric collisions"
  (D.test_atom_hash_hits ())
val _ = check "atom hash memo: disabled, registration and exact capacity"
  (D.test_atom_hash_capacity ())
val _ = check "atom hash memo: mandatory eviction during computation"
  (D.test_atom_hash_eviction ())
val _ = check "atom hash memo: interrupted miss never publishes a hit"
  (D.test_atom_hash_interrupt ())
val _ = check "atom hash memo: hits and misses preserve all logical debits"
  (D.test_atom_hash_debits ())
val atom_hash_context=v2c_context "atom-hash-target"
val atom_hash_observations=
  [v2c_obs atom_hash_context D.Anonymous v2c_truth
     ["shared","first"] ["a"] "atom first",
   v2c_obs atom_hash_context D.Anonymous v2c_truth
     ["shared","second"] ["b"] "atom second"]
val atom_hash_state=v2c_fold atom_hash_context atom_hash_observations
val atom_hash_wire=PublicD.encode_snapshot v2c_first atom_hash_state
fun atom_hash_decode ()=PublicD.decode_snapshot
  {context=atom_hash_context,authority=v2c_second} atom_hash_wire
val atom_hash_cached=D.test_atom_hash_mode false atom_hash_decode
val atom_hash_plain=D.test_atom_hash_mode true atom_hash_decode
val atom_hash_recovery=D.test_atom_hash_abort atom_hash_decode
val _ = check "atom hash memo: full restore parity and Interrupt recovery"
  (#2 atom_hash_cached=3 andalso #2 atom_hash_plain=4 andalso
   v2c_same_stored (#1 atom_hash_cached) (#1 atom_hash_plain) andalso
   #1 atom_hash_recovery andalso
   v2c_same_stored (#1 atom_hash_cached) (#2 atom_hash_recovery) andalso
   v2c_same_state atom_hash_state
     (PublicD.snapshot_projection (#1 atom_hash_cached)) andalso
   PublicD.encode_retained (#1 atom_hash_cached)=atom_hash_wire)

val _ = check "V2 goal length: old true bytes and unsigned digit boundaries"
  (D.test_length_equivalence ())
val _ = check "V2 goal length: exact ledger, cache epochs and real eviction"
  (D.test_length_trace ())
val _ = check "V2 goal length: work/output and wide metadata guards agree"
  (D.test_length_limits ())
val _ = check "V2 goal length: every event Interrupt and retry match old"
  (D.test_length_interrupts ())


val _ = check "V2 goal writer: old bytes, bulk atoms and decimal frames"
  (D.test_render_framing ())
val _ = check "V2 goal writer: checked capacity rejects without publication"
  (D.test_render_bounds ())
val _ = check "V2 goal writer: copied partial buffer Interrupt retries"
  (D.test_render_interrupt ())

(* Reuse is local to one admission and keeps the ordinary add as oracle. *)
val lookup_context = df_context "lookup-admission" classification_facts
val lookup_missing = df_context "lookup-admission"
  (List.filter (fn (name,_) => name<>"a") classification_facts)
fun lookup_observation dependencies provenance =
  count_cache_obs lookup_context D.Anonymous count_goal dependencies
    ["lookup-shared","lookup-extra"] provenance
val lookup_inactive = lookup_observation ["a"] "inactive"
val lookup_active = lookup_observation ["b"] "active"
val lookup_origin = lookup_observation ["b"] "another-origin"
fun lookup_same (left:D.transition) (right:D.transition) =
  #outcome left= #outcome right andalso
  #work left= #work right andalso
  v2c_same_state (#state left) (#state right)
fun lookup_transition cached observation state =
  D.test_lookup_mode false (fn () =>
    D.test_trace_df_restore (fn () =>
      if cached then D.test_lookup_add true
        {epoch=D.epoch state,observation=observation} state
      else D.add {epoch=D.epoch state,observation=observation} state))
val lookup_empty = D.empty lookup_missing
val lookup_first = #state (D.add
  {epoch=0,observation=lookup_inactive} lookup_empty)
val lookup_second = #state (D.add
  {epoch=0,observation=lookup_active} lookup_first)
val lookup_third = #state (D.add
  {epoch=0,observation=lookup_origin} lookup_second)
val lookup_cases = [(lookup_empty,lookup_inactive,1,3),
  (lookup_first,lookup_active,1,4),(lookup_second,lookup_origin,0,0),
  (lookup_third,lookup_origin,0,0)]
val _ = check "admission lookup: new, inactive, duplicate and work parity"
  (List.all (fn (state,observation,expected,ordinary) => let
    val ((actual,trace),reads) = lookup_transition true observation state
    val ((reference,old_trace),old_reads) =
      lookup_transition false observation state
  in lookup_same actual reference andalso trace=old_trace andalso
    reads=expected andalso old_reads=ordinary end) lookup_cases andalso
   D.test_lookup_order lookup_inactive lookup_empty andalso
   D.test_lookup_order lookup_active lookup_first)
fun lookup_quota cached payload documents observation state =
  D.test_lookup_limits payload documents (fn () =>
    #1 (lookup_transition cached observation state))
val lookup_payload = #payload_bytes (D.usage lookup_first)
val lookup_active_payload = #payload_bytes (D.usage lookup_second)
fun lookup_boundary payload documents observation state accepted = let
  val (actual,trace) = lookup_quota true payload documents observation state
  val (reference,old_trace) =
    lookup_quota false payload documents observation state
  val rejected = case #outcome actual of D.Rejected (D.Limit _) => true
    | _ => false
in lookup_same actual reference andalso trace=old_trace andalso
   rejected=not accepted andalso
   (accepted orelse PolyML.pointerEq (#state actual,state)) end
val lookup_stale = D.test_lookup_mode false (fn () =>
  D.test_lookup_add true {epoch=1,observation=lookup_active} lookup_empty)
val _ = check "admission lookup: payload/document boundaries and stale epoch"
  (lookup_boundary (lookup_payload-1) (#documents D.limits)
     lookup_inactive lookup_empty false andalso
   lookup_boundary lookup_payload (#documents D.limits)
     lookup_inactive lookup_empty true andalso
   lookup_boundary (#payload_bytes D.limits) 0
     lookup_inactive lookup_empty false andalso
   lookup_boundary lookup_active_payload 0
     lookup_active lookup_first true andalso
   lookup_boundary lookup_active_payload 0
     lookup_active lookup_second true andalso
   #2 lookup_stale=0 andalso
   (case #outcome (#1 lookup_stale) of D.Rejected D.StaleEpoch => true
      | _ => false))
val _ = check "admission lookup: failed membership retries and IRQ propagates"
  (D.test_lookup_failures ())
val lookup_source_context = v2c_context "lookup-source-current"
val lookup_target_context = v2c_context "lookup-target-current"
val lookup_source = v2c_fold lookup_source_context
  (v2c_observations lookup_source_context)
val lookup_wire = PublicD.encode_snapshot v2c_first lookup_source
fun lookup_decode () = PublicD.decode_snapshot
  {context=lookup_target_context,authority=v2c_second} lookup_wire
val ((lookup_loaded,lookup_restore_trace),lookup_reads) =
  D.test_lookup_mode false (fn () => D.test_trace_df_restore lookup_decode)
val ((lookup_plain,lookup_plain_trace),lookup_plain_reads) =
  D.test_lookup_mode true (fn () => D.test_trace_df_restore lookup_decode)
val _ = check "admission lookup: fewer decoder searches, exact restore debits"
  (v2c_same_stored lookup_loaded lookup_plain andalso
   lookup_restore_trace=lookup_plain_trace andalso
   lookup_plain_reads-lookup_reads=
     3 * #observations (D.usage (D.snapshot_projection lookup_loaded)) andalso
   lookup_plain_reads>lookup_reads andalso
   v2c_same_state (D.snapshot_projection lookup_loaded)
     (v2c_fold lookup_target_context
       (v2c_observations lookup_target_context)))
val lookup_inactive_target = v2c_context "lookup-inactive-target"
fun lookup_inactive_decode () = PublicD.decode_snapshot
  {context=lookup_inactive_target,authority=NONE} lookup_wire
val (lookup_all_inactive,lookup_inactive_reads) =
  D.test_lookup_mode false lookup_inactive_decode
val (lookup_all_inactive_plain,lookup_inactive_plain_reads) =
  D.test_lookup_mode true lookup_inactive_decode
fun lookup_interrupted plain = let
  val calls = ref 0
  val _ = D.test_lookup_set_probe (fn () =>
    (calls := !calls+1; if !calls=2 then raise Interrupt else ()))
  val result = Exn.capture (fn () => D.test_lookup_mode plain lookup_decode) ()
  val _ = D.test_lookup_set_probe (fn () => ())
  val interrupted = case result of Exn.Exn Interrupt => true | _ => false
  val (recovered,_) = D.test_lookup_mode plain lookup_decode
in interrupted andalso v2c_same_stored recovered lookup_loaded end
fun lookup_decode_quota plain maximum =
  Exn.capture (fn () => D.test_lookup_mode plain (fn () =>
    D.test_membership_limit maximum lookup_decode)) ()
fun lookup_decode_boundary maximum accepted =
  case (lookup_decode_quota false maximum,
        lookup_decode_quota true maximum) of
      (Exn.Res (actual,_),Exn.Res (reference,_)) =>
        accepted andalso v2c_same_stored actual reference
    | (Exn.Exn (D.CodecFailure left),Exn.Exn (D.CodecFailure right)) =>
        not accepted andalso left=right
    | _ => false
val lookup_restore_payload = #payload_bytes
  (D.usage (D.snapshot_projection lookup_loaded))
val _ = check "admission lookup: inactive restore and partial IRQ recovery"
  (v2c_same_stored lookup_all_inactive lookup_all_inactive_plain andalso
   lookup_inactive_reads=lookup_inactive_plain_reads andalso
   #active (D.usage (D.snapshot_projection lookup_all_inactive))=0 andalso
   lookup_interrupted false andalso lookup_interrupted true andalso
   lookup_decode_boundary (lookup_restore_payload-1) false andalso
   lookup_decode_boundary lookup_restore_payload true)


val symbol_inner=v2c_owner v2c_raw
val _ = check "symbol certificates: exact64 fill and ordinary miss debits"
  (D.test_symbol_capacity (v2c_context "symbol capacity") symbol_inner)
val _ = check "symbol certificates: fee eviction never double releases"
  (D.test_symbol_eviction (v2c_context "symbol eviction") symbol_inner)
val _ = check "symbol certificates: unpublished Fail and Interrupt roll back"
  (D.test_symbol_rollback (v2c_context "symbol rollback") symbol_inner)
val _ = check "symbol certificates: deferred IRQ keeps published fee"
  (D.test_symbol_async (v2c_context "symbol async") symbol_inner)
val symbol_current=D.test_symbol_fence
  (v2c_context "symbol fence") symbol_inner
val symbol_context=v2c_context "symbol full restore"
val symbol_state=v2c_fold symbol_context
  [v2c_obs symbol_context D.Anonymous v2c_truth ["first"] ["a"] "first",
   v2c_obs symbol_context D.Anonymous v2c_truth ["second"] ["b"] "second"]
val symbol_wire=PublicD.encode_snapshot v2c_first symbol_state
fun symbol_decode ()=PublicD.decode_snapshot
  {context=symbol_context,authority=v2c_second} symbol_wire
val symbol_cached=D.test_symbol_mode false symbol_decode
val symbol_ordinary=D.test_symbol_mode true symbol_decode
val _ = check "symbol certificates: fresh fence and full restore stay exact"
  (symbol_current andalso #2 symbol_cached< #2 symbol_ordinary andalso
   v2c_same_stored (#1 symbol_cached) (#1 symbol_ordinary) andalso
   v2c_same_state symbol_state
     (PublicD.snapshot_projection (#1 symbol_cached)) andalso
   PublicD.encode_retained (#1 symbol_cached)=symbol_wire)

val _ = check "typed recipe refs: shared graph, canonical walk and work parity"
  (D.test_refs_equivalence ())
val _ = check "typed recipe refs: bounds, sorts, ownership and wire guards"
  (D.test_refs_errors ())
val _ = check "typed recipe refs: each demand Interrupt and fresh retry agree"
  (D.test_refs_interrupts ())
val _ = check "decimal widths: signs, powers and native integer extremes"
  (D.test_width_boundaries ())
val refs_source_context = v2c_context "refs-source-current"
val refs_target_context = v2c_context "refs-target-current"
val refs_source = v2c_fold refs_source_context
  (v2c_observations refs_source_context)
val refs_wire = PublicD.encode_snapshot v2c_first refs_source
fun refs_decode () = PublicD.decode_snapshot
  {context=refs_target_context,authority=v2c_second} refs_wire
val ((refs_indexed,refs_trace),refs_index_formats) =
  D.test_refs_mode false (fn () => D.test_trace_df_restore refs_decode)
val ((refs_textual,refs_text_trace),refs_text_formats) =
  D.test_refs_mode true (fn () => D.test_trace_df_restore refs_decode)
val _ = check "typed recipe refs: public restore avoids numeric text exactly"
  (refs_index_formats=0 andalso refs_text_formats>0 andalso
   refs_trace=refs_text_trace andalso
   v2c_same_stored refs_indexed refs_textual andalso
   v2c_same_state (D.snapshot_projection refs_indexed)
     (v2c_fold refs_target_context (v2c_observations refs_target_context))
   andalso PublicD.encode_retained refs_indexed=refs_wire)


val _ = check "numeric counters: exact collisions, signed keys and heap order"
  (D.test_counter_collisions ())
val _ = check "numeric counters: shared cap, latched fallback and cleanup"
  (D.test_counter_capacity ())
val _ = check "numeric counters: synchronous and asynchronous resize IRQ"
  (D.test_counter_interrupt ())
val counter_source=v2c_context "counter-source-current"
val counter_target=v2c_context "counter-target-current"
val counter_other=D.context {environment=Context.snapshot (),
  compatibility="counter-other-current",schema="counter-other-schema",
  facts=v2c_facts}
val counter_features=List.tabulate(24,fn i => "counter-"^Int.toString i)
fun counter_observations ctx =
  [v2c_obs ctx D.Anonymous v2c_truth counter_features ["a","alias"] "z",
   v2c_obs ctx D.Anonymous v2c_truth counter_features ["a","alias"] "a",
   v2c_obs ctx (D.Saved "a") v2c_add_thm counter_features
     ["a","alias","pure"] "saved",
   v2c_obs ctx D.Anonymous v2c_truth ["pure"] ["pure"] "pure"]
val counter_source_state=v2c_fold counter_source
  (counter_observations counter_source @
   [v2c_obs counter_other D.Anonymous v2c_truth ["other"] ["b"] "other"])
val counter_wire=PublicD.encode_snapshot v2c_first counter_source_state
fun counter_decode ()=PublicD.decode_snapshot
  {context=counter_target,authority=v2c_second} counter_wire
val ((counter_loaded,counter_trace),counter_growth,counter_closed)=
  D.test_counter_mode false (fn () => D.test_trace_df_restore counter_decode)
val ((counter_plain,counter_plain_trace),counter_plain_growth,
     counter_plain_closed)=D.test_counter_mode true
  (fn () => D.test_trace_df_restore counter_decode)
val _ = check "numeric counters: full state/alias/inactive/debit parity"
  (counter_growth>0 andalso counter_plain_growth=0 andalso
   counter_closed andalso counter_plain_closed andalso
   counter_trace=counter_plain_trace andalso
   v2c_same_stored counter_loaded counter_plain andalso
   PublicD.encode_retained counter_loaded=counter_wire andalso
   v2c_same_state (PublicD.snapshot_projection counter_loaded)
     (v2c_fold counter_target (counter_observations counter_target)))
val (counter_aborted,counter_after_fail,counter_after_irq,
     counter_after_late_fail,counter_after_late_irq)=
  D.test_counter_abort counter_decode
val _ = check "numeric counters: failed replay closes every alias and retries"
  (counter_aborted andalso v2c_same_stored counter_loaded counter_after_fail
   andalso v2c_same_stored counter_loaded counter_after_irq
   andalso v2c_same_stored counter_loaded counter_after_late_fail
   andalso v2c_same_stored counter_loaded counter_after_late_irq)


val workspace_source=v2c_context "workspace-source-current"
val workspace_target=v2c_context "workspace-target-current"
val workspace_other=D.context {environment=Context.snapshot (),
  compatibility="workspace-other",schema="workspace-other-schema",
  facts=v2c_facts}
val workspace_state=v2c_fold workspace_source
  (counter_observations workspace_source @
   [v2c_obs workspace_other D.Anonymous v2c_truth ["other"] ["b"] "other"])
val workspace_wire=PublicD.encode_snapshot v2c_first workspace_state
fun workspace_decode ()=PublicD.decode_snapshot
  {context=workspace_target,authority=v2c_second} workspace_wire
val ((workspace_loaded,workspace_trace),workspace_drops)=
  D.test_workspace_mode false
    (fn () => D.test_trace_df_restore workspace_decode)
val ((workspace_kept,workspace_kept_trace),workspace_kept_drops)=
  D.test_workspace_mode true
    (fn () => D.test_trace_df_restore workspace_decode)
fun workspace_fees keep values = not(null values) andalso List.all
  (fn (nb,nd,atoms,descriptors,fee,before_bytes,after_bytes) =>
    fee=8*(4*nb+5*nd)+8*atoms+32+8*descriptors+32 andalso
    before_bytes>=fee andalso
    before_bytes-after_bytes=(if keep then 0 else fee)) values
val _ = check "row workspace: exact array fees and escaped state stay valid"
  (workspace_fees false workspace_drops andalso
   workspace_fees true workspace_kept_drops andalso
   workspace_trace=workspace_kept_trace andalso
   v2c_same_stored workspace_loaded workspace_kept andalso
   PublicD.encode_retained workspace_loaded=workspace_wire andalso
   v2c_same_state (PublicD.snapshot_projection workspace_loaded)
     (v2c_fold workspace_target (counter_observations workspace_target)))
fun workspace_failure (interrupt,tag,completed) = let
  val calls=ref 0
  val _=D.test_set_v2_probe (fn phase => if phase<>tag then () else
    (calls := !calls+1;
     if interrupt then raise Interrupt else raise Fail "workspace probe"))
  val (outcome,drops)=D.test_workspace_mode false
    (fn () => Exn.capture workspace_decode ())
  val _=D.test_set_v2_probe (fn _ => ())
  val expected=case outcome of Exn.Exn Interrupt => interrupt
    | Exn.Exn (D.CodecFailure (D.Malformed "workspace probe")) =>
        not interrupt
    | _ => false
in !calls=1 andalso expected andalso not(null drops)=completed andalso
  (null drops orelse workspace_fees false drops) andalso
  v2c_same_stored workspace_loaded (workspace_decode ()) end
val _ = check "row workspace: failed rows retain fees and drop IRQ retries"
  (List.all workspace_failure
    [(false,"neutral-after",false),(true,"neutral-after",false),
     (false,"workspace-after",true),(true,"workspace-after",true)])
val _ = check "row workspace: post-drop context and namespace fences hold"
  (v2c_restore_at "workspace-after" andalso
   v2c_namespace_at "workspace-after")

(* All formatting controls are injected into the isolated fixture only. *)
val decimal_storage = D.test_decimal_storage ()
val _ = print ("DECIMAL_TABLE entries=" ^ Int.toString (#1 decimal_storage) ^
  " payload_bytes=" ^ Int.toString (#2 decimal_storage) ^
  " reachable_words=" ^ Int.toString (#3 decimal_storage) ^ "\n")
val decimal_outside = [~1001,~256,~255,~10,~1,256,257,999,1000,1001] @
  (case Int.minInt of NONE => [] | SOME n => [n]) @
  (case Int.maxInt of NONE => [] | SOME n => [n])
val _ = check "decimal text: immutable byte table and all other-int fallbacks"
  (#1 decimal_storage=256 andalso #2 decimal_storage=658 andalso
   #3 decimal_storage>0 andalso
   List.all (fn n => D.test_decimal_text n=Int.toString n)
     (List.tabulate(256,I) @ decimal_outside) andalso
   D.test_width_boundaries ())
fun decimal_old_frame s = Int.toString(size s) ^ ":" ^ s
fun decimal_old_sequence tag fields =
  String.concat (map decimal_old_frame (tag::fields))
fun decimal_emission plain n = #1 (D.test_decimal_mode plain (fn () => let
  val text = String.implode (List.tabulate(n,fn _ => #"x"))
  val frame = D.test_decimal_frame text
  val sequence = D.test_sequence 0 "tag" [text,"0","\000\255"]
in (frame,sequence) end))
fun decimal_bytes n = let
  val text = String.implode (List.tabulate(n,fn _ => #"x"))
  val expected = (decimal_old_frame text,
    decimal_old_sequence "tag" [text,"0","\000\255"])
in decimal_emission false n=expected andalso
   decimal_emission true n=expected end
fun decimal_pairs plain n = #1 (D.test_decimal_mode plain (fn () => let
  fun text () = String.implode (List.tabulate(n,fn _ => #"x"))
  val a = D.test_decimal_frame (text ())
  val b = D.test_decimal_frame (text ())
  val c = D.test_decimal_frame (text () ^ "y")
  fun sequence payload = D.test_sequence 0 "key" [payload,"0","17","255"]
  val x = sequence (text ())
  val y = sequence (text ())
  val z = sequence (text () ^ "y")
in [(a,b),(a,c),(c,a),(x,y),(x,z),(z,x)] end))
datatype decimal_compare_result = DecimalCompared of order * int list
  | DecimalCompareError of D.codec_error | DecimalCompareInterrupt
fun decimal_compare maximum stop pair =
  (DecimalCompared (D.test_compare true maximum stop pair)
   handle D.CodecFailure error => DecimalCompareError error
        | Interrupt => DecimalCompareInterrupt)
fun decimal_pointer_budget n = let
  val actual = decimal_pairs false n
  val expected = decimal_pairs true n
  fun pair (left,right) =
    PolyML.pointerEq left=PolyML.pointerEq right andalso
    decimal_compare 1000000 0 left=decimal_compare 1000000 0 right
  val quota = if n<4095 then true else List.all (fn (left,right) => let
    val used = case decimal_compare 1000000 0 left of
        DecimalCompared (_,amounts) => foldl op+ 0 amounts
      | _ => raise Fail "decimal comparison control"
  in used>0 andalso
    decimal_compare used 0 left=decimal_compare used 0 right andalso
    decimal_compare (used-1) 0 left=decimal_compare (used-1) 0 right andalso
    decimal_compare used 1 left=DecimalCompareInterrupt andalso
    decimal_compare used 1 right=DecimalCompareInterrupt end)
      (ListPair.zip(actual,expected))
in ListPair.allEq pair (actual,expected) andalso quota end
val _ = check "decimal text: exact emissions and pointer-sensitive scan guards"
  (List.all decimal_bytes
     (List.tabulate(258,I) @ [999,1000,2047,2048,4095,4096,8193]) andalso
   List.all decimal_pointer_budget [0,1,9,10,255,256,4095,4096,8193])
fun decimal_context label = D.context {environment=Context.snapshot (),
  compatibility=label,schema="decimal-schema",facts=[("truth",TRUTH)]}
val decimal_source = decimal_context "decimal-source"
val decimal_observation = case D.human decimal_source
  {subject=D.Saved "truth",theorem=TRUTH,features=["decimal-a","decimal-b"],
   dependencies=SOME ["truth"],original_count=1,definition=false,
   provenance="decimal emission"} of D.Verified obs => obs
  | _ => raise Fail "decimal observation"
val decimal_source_state = #state (D.add
  {epoch=0,observation=decimal_observation} (D.empty decimal_source))
val decimal_wire = PublicD.encode_snapshot v2c_first decimal_source_state
fun decimal_attempt plain stop fail = let
  val context = decimal_context "decimal-target"
  val events = ref ([] : int list)
  val position = ref 0
  val _ = D.test_decimal_set_probe (fn n =>
    (events := n:: !events; position := !position+1;
     if stop=SOME (!position) then
       if fail then raise Fail "decimal emission probe" else raise Interrupt
     else ()))
  val result = Exn.capture (fn () => D.test_decimal_mode plain (fn () =>
    D.test_trace_df_restore (fn () => PublicD.decode_snapshot
      {context=context,authority=v2c_second} decimal_wire))) ()
  val _ = D.test_decimal_set_probe (fn _ => ())
in (result,rev (!events)) end
val (decimal_cached,decimal_events) = decimal_attempt false NONE false
val (decimal_plain,decimal_plain_events) = decimal_attempt true NONE false
fun decimal_equal (Exn.Res ((left,trace),_),
                   Exn.Res ((right,old_trace),_)) =
      v2c_same_stored left right andalso trace=old_trace
  | decimal_equal (Exn.Exn Interrupt,Exn.Exn Interrupt) = true
  | decimal_equal (Exn.Exn (D.CodecFailure left),
                   Exn.Exn (D.CodecFailure right)) = left=right
  | decimal_equal _ = false
val _ = check "decimal text: actual saved restore preserves bytes and ledger"
  (decimal_equal(decimal_cached,decimal_plain) andalso
   decimal_events=decimal_plain_events andalso length decimal_events>10
   andalso (case (decimal_cached,decimal_plain) of
       (Exn.Res ((loaded,_),(hits,_)),Exn.Res ((_,_),(old_hits,formats))) =>
         hits>0 andalso old_hits=0 andalso formats>0 andalso
         PublicD.encode_retained loaded=decimal_wire
     | _ => false))
fun decimal_abort position fail = let
  val (actual,trace) = decimal_attempt false (SOME position) fail
  val (expected,old_trace) = decimal_attempt true (SOME position) fail
  val cause = case actual of Exn.Exn Interrupt => not fail
    | Exn.Exn (D.CodecFailure (D.Malformed why)) => fail andalso
        String.isSubstring "decimal emission probe" why
    | _ => false
  val (retry,_) = decimal_attempt false NONE false
in cause andalso trace=old_trace andalso decimal_equal(actual,expected)
   andalso decimal_equal(retry,decimal_cached) end
val _ = check "decimal text: each emission IRQ/first cause and retry agree"
  (List.all (fn i => decimal_abort (i+1) false)
     (List.tabulate(length decimal_events,I)) andalso
   decimal_abort 1 true andalso
   decimal_abort (length decimal_events) true)

(* Retained memo controls live only in the isolated codec harness. *)
val _ = check "retained registry: shared source IDs remove real lookups"
  (D.test_retained_equivalence ())
val _ = check "retained registry: zero, below and exact optional capacity"
  (D.test_retained_capacity ())
val _ = check "retained registry: first failure and IRQ remain retryable"
  (D.test_retained_failure ())
val retained_source = v2c_context "retained-source-current"
val retained_target = v2c_context "retained-target-current"
val retained_other = D.context {environment=Context.snapshot (),
  compatibility="retained-other",schema="retained-other-schema",
  facts=v2c_facts}
val retained_state = v2c_fold retained_source
  (v2c_observations retained_source @
   [v2c_obs retained_other D.Anonymous v2c_truth ["other"] ["b"] "other"])
val retained_wire = PublicD.encode_snapshot v2c_first retained_state
val retained_legacy = D.encode_snapshot v2c_first retained_state
fun retained_decode wire authority () = PublicD.decode_snapshot
  {context=retained_target,authority=authority} wire
fun retained_run plain wire authority = D.test_retained_mode plain
  (fn () => D.test_trace_df_restore (retained_decode wire authority))
val ((retained_loaded,retained_trace),retained_calls,retained_closed,
     retained_ids) = retained_run false retained_wire v2c_second
val retained_scopes = D.test_retained_scopes ()
val ((retained_plain,retained_old_trace),retained_old_calls,_,_) =
  retained_run true retained_wire v2c_second
val ((retained_v1,retained_v1_trace),retained_v1_calls,
     retained_v1_closed,_) = retained_run false retained_legacy v2c_second
val ((retained_v1_plain,retained_v1_old_trace),retained_v1_old_calls,_,_) =
  retained_run true retained_legacy v2c_second
val ((retained_inactive,inactive_trace),inactive_calls,inactive_closed,
     inactive_ids) = retained_run false retained_wire NONE
val inactive_scopes = D.test_retained_scopes ()
val ((retained_inactive_plain,inactive_old_trace),inactive_old_calls,_,_) =
  retained_run true retained_wire NONE
val retained_pure = valOf (D.fact_identity retained_source "pure")
fun retained_clean closed = not(null closed) andalso
  List.all (fn (prior,after) => prior=after) closed
val _ = check "retained registry: V1/V2 aliases, pure, inactive and debits"
  (v2c_same_stored retained_loaded retained_plain andalso
   v2c_same_stored retained_v1 retained_v1_plain andalso
   v2c_same_stored retained_loaded retained_v1 andalso
   v2c_same_stored retained_inactive retained_inactive_plain andalso
   retained_trace=retained_old_trace andalso
   retained_v1_trace=retained_v1_old_trace andalso
   inactive_trace=inactive_old_trace andalso
   length retained_calls<length retained_old_calls andalso
   retained_v1_calls=retained_v1_old_calls andalso null retained_v1_closed
   andalso length inactive_calls<length inactive_old_calls andalso
   retained_ids andalso inactive_ids andalso
   retained_scopes>=2 andalso inactive_scopes>=2 andalso
   retained_clean retained_closed andalso retained_clean inactive_closed
   andalso List.exists (fn p => p=retained_pure) retained_calls andalso
   #active (D.usage (D.snapshot_projection retained_loaded))>0 andalso
   #active (D.usage (D.snapshot_projection retained_inactive))=0 andalso
   D.snapshot_inactive_count retained_loaded>0 andalso
   PublicD.encode_retained retained_loaded=retained_wire andalso
   PublicD.encode_retained retained_v1=retained_legacy)
val retained_quota_wire = PublicD.encode_snapshot v2c_first
  (v2c_fold retained_source (v2c_observations retained_source))
val retained_quota_loaded = retained_decode retained_quota_wire v2c_second ()
fun retained_quota plain bytes = Exn.capture (fn () =>
  D.test_lookup_limits bytes (#documents D.limits) (fn () =>
    #1 (retained_run plain retained_quota_wire v2c_second))) ()
fun retained_quota_pair bytes passes =
  case (retained_quota false bytes,retained_quota true bytes) of
      (Exn.Res (left,trace),Exn.Res (right,old_trace)) => passes andalso
        trace=old_trace andalso v2c_same_stored left right
    | (Exn.Exn (D.CodecFailure (D.Resource "semantic state")),
       Exn.Exn (D.CodecFailure (D.Resource "semantic state"))) => not passes
    | _ => false
val retained_bytes = #payload_bytes
  (D.snapshot_retained_usage retained_quota_loaded)
fun retained_abort interrupt = let
  val first = ref true
  val _ = D.test_retained_set_probe (fn _ =>
    if !first then (first := false;
      if interrupt then raise Interrupt else raise Fail "retained public")
    else ())
  val actual = Exn.capture
    (retained_decode retained_wire v2c_second) ()
  val _ = D.test_retained_set_probe (fn _ => ())
  val cause = case actual of Exn.Exn Interrupt => interrupt
    | Exn.Exn (D.CodecFailure (D.Malformed why)) =>
        not interrupt andalso String.isSubstring "retained public" why
    | _ => false
  val ((retry,trace),_,closed,ids) =
    retained_run false retained_wire v2c_second
in cause andalso v2c_same_stored retry retained_loaded andalso
   trace=retained_trace andalso retained_clean closed andalso ids end
val _ = check "retained registry: payload boundary, first cause and retry"
  (retained_quota_pair retained_bytes true andalso
   retained_quota_pair (retained_bytes-1) false andalso
   retained_abort false andalso retained_abort true)


(* The retained bulk adapter uses checked row ordering, never target IDs. *)
val bulk_cap = 33554432
val bulk_facts = [("a",v2c_add_thm),("alias",v2c_add_thm),
  ("b",v2c_mult_thm),("pure",TRUTH)]
fun bulk_context compatibility schema = D.context
  {environment=Context.snapshot (),compatibility=compatibility,
   schema=schema,facts=bulk_facts}
val bulk_source = bulk_context "bulk-source" "bulk-schema"
val bulk_other = bulk_context "bulk-other" "bulk-other-schema"
val bulk_inert = bulk_context "bulk-inert" "bulk-schema"
fun bulk_observation context dependencies features provenance =
  case D.human context {subject=D.Anonymous,theorem=v2c_add_thm,
    features=features,dependencies=SOME dependencies,original_count=3,
    definition=false,provenance=provenance} of
      D.Verified obs => obs | _ => raise Fail "bulk fixture observation"
val bulk_a = bulk_observation bulk_source ["a","alias","pure"]
  ["shared","bulk"] "a-first"
val bulk_a_last = bulk_observation bulk_source ["a","alias","pure"]
  ["shared","bulk"] "a-representative"
val bulk_b = bulk_observation bulk_source ["b"]
  ["shared","bulk"] "b"
val bulk_c = bulk_observation bulk_other ["a"] ["other"] "c"
val bulk_groups = [[bulk_a,bulk_a_last],[bulk_b],[bulk_c]]
fun bulk_direct room plain =
  D.test_bulk_direct room plain bulk_inert bulk_groups
fun bulk_same (SOME left,SOME right) = v2c_same_state left right andalso
      D.test_bulk_wire left=D.test_bulk_wire right
  | bulk_same (NONE,NONE) = true | bulk_same _ = false
val (bulk_reference,bulk_debits) = bulk_direct bulk_cap true
val (bulk_result,bulk_actual_debits) = bulk_direct bulk_cap false
val _ = check "retained bulk: shared policy preserves maps and provenance"
  (bulk_same(bulk_result,bulk_reference) andalso
   bulk_actual_debits=bulk_debits andalso length bulk_debits=4 andalso
   D.test_bulk_balance () andalso
   (let val (left,ld)=D.test_bulk_direct bulk_cap true bulk_inert []
        val (right,rd)=D.test_bulk_direct bulk_cap false bulk_inert []
    in bulk_same(left,right) andalso ld=rd andalso null ld end))
val bulk_fee = D.test_bulk_charge (length bulk_groups)
val (bulk_tight,bulk_tight_debits) = bulk_direct (bulk_fee-1) false
val bulk_tight_balanced = D.test_bulk_balance ()
val (bulk_exact,bulk_exact_debits) = bulk_direct bulk_fee false
val _ = check "retained bulk: exact optional cap falls back before work"
  (not (Option.isSome bulk_tight) andalso null bulk_tight_debits andalso
   bulk_tight_balanced andalso D.test_bulk_balance () andalso
   bulk_same(bulk_exact,bulk_reference) andalso
   bulk_exact_debits=bulk_debits)
val bulk_usage = D.usage (valOf bulk_reference)
val bulk_limits = {observations= #observations D.limits,
  documents= #documents D.limits,payload= #payload_bytes D.limits,
  incidences= #total_incidences D.limits}
fun bulk_quota limits = let
  fun run plain = Exn.capture (fn () => D.test_bulk_limits limits
    (fn () => bulk_direct bulk_cap plain)) ()
  val expected = run true
  val actual = run false
  val equal = case (actual,expected) of
      (Exn.Res (a,ad),Exn.Res (b,bd)) => bulk_same(a,b) andalso ad=bd
    | (Exn.Exn (D.CodecFailure (D.Resource "semantic state")),
       Exn.Exn (D.CodecFailure (D.Resource "semantic state"))) => true
    | _ => false
  val balanced = D.test_bulk_balance ()
  val (retry,debits) = bulk_direct bulk_cap false
  val prior = valOf bulk_reference
  val used = D.add {epoch=D.epoch prior,observation=bulk_a} prior
  val usable = case #outcome used of D.Duplicate =>
      v2c_same_state (#state used) prior andalso
      D.test_bulk_wire (#state used)=D.test_bulk_wire prior
    | _ => false
in equal andalso balanced andalso bulk_same(retry,bulk_reference)
   andalso debits=bulk_debits andalso usable end
val _ = check "retained bulk: quota error family and retry match generic add"
  (bulk_quota bulk_limits andalso
   List.all (fn n => bulk_quota {observations=n,documents=8192,
      payload=134217728,incidences=16777216}) [0,1,2,3] andalso
   List.all (fn n => bulk_quota {observations=8192,documents=n,
      payload=134217728,incidences=16777216}) [0,1,2] andalso
   List.all (fn n => bulk_quota {observations=8192,documents=8192,
      payload=n,incidences=16777216})
     [0,1,#payload_bytes bulk_usage-1,#payload_bytes bulk_usage] andalso
   List.all (fn n => bulk_quota {observations=8192,documents=8192,
      payload=134217728,incidences=n}) [0,#incidences bulk_usage-1,
                                     #incidences bulk_usage])
val bulk_source_state = foldl (fn (obs,state) =>
  #state (D.add {epoch=D.epoch state,observation=obs} state))
  (D.empty bulk_source) (List.concat bulk_groups)
val bulk_wire = PublicD.encode_snapshot v2c_first bulk_source_state
val bulk_wire1 = D.test_encode_snapshot_v1 v2c_first bulk_source_state
fun bulk_public plain authority wire = let
  val target = bulk_context "bulk-target" "bulk-schema"
in D.test_bulk_mode plain (fn () => D.test_trace_df_restore (fn () =>
     D.decode_snapshot {context=target,authority=authority} wire)) end
val ((bulk_loaded,bulk_ledger),bulk_used) =
  bulk_public false v2c_second bulk_wire
val ((bulk_old_loaded,bulk_old_ledger),bulk_old_used) =
  bulk_public true v2c_second bulk_wire
val ((bulk_v1,bulk_v1_ledger),bulk_v1_used) =
  bulk_public false v2c_second bulk_wire1
val ((bulk_inactive,_),bulk_inactive_used) =
  bulk_public false v2c_deny bulk_wire
val ((bulk_inactive_old,_),_) = bulk_public true v2c_deny bulk_wire
val _ = check "retained bulk: public owners active and inactive parity hold"
  (String.substring(bulk_wire,0,8)="HHDLTA02" andalso
   String.substring(bulk_wire1,0,8)="HHDLTA01" andalso
   bulk_used=2 andalso bulk_old_used=0 andalso bulk_v1_used=0 andalso
   bulk_inactive_used=2 andalso
   bulk_ledger=bulk_old_ledger andalso bulk_ledger=bulk_v1_ledger andalso
   v2c_same_stored bulk_loaded bulk_old_loaded andalso
   v2c_same_stored bulk_loaded bulk_v1 andalso
   v2c_same_stored bulk_inactive bulk_inactive_old andalso
   D.encode_retained bulk_loaded=bulk_wire andalso
   #active (D.usage (D.snapshot_projection bulk_loaded))=2 andalso
   D.snapshot_inactive_count bulk_loaded=1)
val bulk_events = ref ([] : string list)
val _ = D.test_bulk_set_probe
  (fn event => bulk_events := event:: !bulk_events)
val _ = bulk_direct bulk_cap false
val _ = D.test_bulk_set_probe (fn _ => ())
val bulk_events = rev (!bulk_events)
fun bulk_abort at asynchronous fail = let
  val position = ref 0
  val fired = ref false
  val _ = D.test_bulk_set_probe (fn _ =>
    (position := !position+1;
     if !position=at then
       (fired := true;
        if fail then raise Fail "retained bulk probe"
        else if asynchronous then
          Thread.interrupt (Thread.self ())
        else raise Interrupt)
     else ()))
  val result = Exn.capture (fn () => bulk_direct bulk_cap false) ()
  val _ = D.test_bulk_set_probe (fn _ => ())
  val cause = case result of Exn.Exn Interrupt => not fail
    | Exn.Exn (Fail "retained bulk probe") => fail | _ => false
  val balanced = D.test_bulk_balance ()
  val (retry,debits) = bulk_direct bulk_cap false
in !fired andalso cause andalso balanced andalso
   bulk_same(retry,bulk_reference) andalso debits=bulk_debits end
fun bulk_current_fence () = let
  val fired = ref false
  val _ = D.test_bulk_set_probe (fn event =>
    if event="frozen" andalso not (!fired) then
      (fired := true; Context.restore (Context.snapshot ())) else ())
  val result = Exn.capture (fn () =>
    bulk_public false v2c_second bulk_wire) ()
  val _ = D.test_bulk_set_probe (fn _ => ())
  val stopped = case result of
      Exn.Exn (D.CodecFailure (D.Unauthorized _)) => true | _ => false
  val ((retry,_),uses) = bulk_public false v2c_second bulk_wire
in !fired andalso stopped andalso uses=2 andalso
   v2c_same_stored retry bulk_loaded end
val _ = check "retained bulk: each owned fault releases and fences stay live"
  (bulk_events=["begin","entry","entry","entry","entry","frozen"] andalso
   List.all (fn i => bulk_abort (i+1) false false andalso
     bulk_abort (i+1) false true)
     (List.tabulate(length bulk_events,I)) andalso
   bulk_abort 2 true false andalso bulk_current_fence ())

(* Typed captured interning uses the frozen original writer as its oracle. *)
val typed_limits = {visits=4194304,scan=1073741824:IntInf.int,
  output=134217728,scratch=268435456:IntInf.int,depth=4096}
val typed_a = mk_var ("a",bool)
val typed_b = mk_var ("b",bool)
val typed_x = mk_var ("x",bool)
val typed_y = mk_var ("y",bool)
val typed_abs = mk_abs (typed_x,mk_abs (typed_y,typed_x))
val typed_shadow = mk_abs (typed_x,mk_abs (typed_x,typed_x))
val typed_shared = boolSyntax.mk_conj
  (boolSyntax.mk_eq(typed_a,typed_b),boolSyntax.mk_eq(typed_a,typed_b))
val typed_long = mk_var (String.implode (List.tabulate(8193,fn _ => #"x")),
  (bool --> bool))
val typed_alpha = mk_vartype "'typed_a"
val typed_u = mk_var ("u",typed_alpha)
val typed_poly = mk_abs (typed_u,mk_abs (typed_y,typed_u))
val typed_cases =
  [([],boolSyntax.T),([],typed_a),([],typed_abs),([],typed_shadow),
   ([],typed_poly),([],mk_eq(typed_u,typed_u)),
   ([typed_a,typed_b,typed_a],typed_shared),
   ([typed_b,typed_a],typed_shared),([],mk_comb(typed_long,typed_a)),
   dest_thm boolTheory.TRUTH,dest_thm boolTheory.AND_CLAUSES]
fun typed_equal goal =
  D.test_typed_writer false typed_limits goal =
  D.test_typed_writer true typed_limits goal
val _ = check "captured typed keys: exact bytes, alpha, sharing and frames"
  (List.all typed_equal typed_cases andalso
   #1 (D.test_typed_writer false typed_limits
     ([],mk_abs(typed_x,typed_x))) =
   #1 (D.test_typed_writer false typed_limits
     ([],mk_abs(typed_y,typed_y))) andalso
   #1 (D.test_typed_writer false typed_limits
     ([typed_a,typed_b,typed_a],typed_shared)) =
   #1 (D.test_typed_writer false typed_limits
     ([typed_b,typed_a],typed_shared)))
val _ = check "captured typed keys: epochs and final wire fields stay exact"
  (D.test_typed_keys ())
fun typed_error old limits goal =
  case Exn.capture (fn () => D.test_typed_writer old limits goal) () of
      Exn.Exn (D.CodecFailure (D.Resource text)) => SOME text
    | Exn.Exn error => SOME (General.exnMessage error)
    | Exn.Res _ => NONE
val typed_simple = ([],typed_a)
fun typed_budget visits (scan:IntInf.int) output
    (scratch:IntInf.int) depth =
  {visits=visits,scan=scan,output=output,scratch=scratch,depth=depth}
val typed_output = size (#1 (D.test_typed_writer true typed_limits
  typed_simple))
val typed_small_budgets =
  [typed_budget 0 1073741824 134217728 268435456 4096,
   typed_budget 1 1073741824 134217728 268435456 4096,
   typed_budget 4194304 0 134217728 268435456 4096,
   typed_budget 4194304 1073741824 (typed_output-1) 268435456 4096]
fun typed_boundary limits = let
  val old = typed_error true limits typed_simple
in Option.isSome old andalso old=typed_error false limits typed_simple end
val typed_old_low = typed_budget 0 1073741824 134217728 2047 4096
val typed_new_low = typed_budget 0 1073741824 134217728 4607 4096
val typed_old_exact = typed_budget 0 1073741824 134217728 2048 4096
val typed_new_exact = typed_budget 0 1073741824 134217728 4608 4096
val _ = check "captured typed keys: virtual guards and fixed fee stay bounded"
  (List.all typed_boundary typed_small_budgets andalso
   typed_error true
     (typed_budget 4194304 1073741824 134217728 268435456 0)
     ([],typed_abs) = SOME "captured identity term depth" andalso
   typed_error false
     (typed_budget 4194304 1073741824 134217728 268435456 0)
     ([],typed_abs) = SOME "captured identity term depth" andalso
   typed_error true typed_old_low typed_simple =
     SOME "captured identity scratch" andalso
   typed_error false typed_new_low typed_simple =
     SOME "captured identity scratch" andalso
   typed_error true typed_old_exact typed_simple =
     SOME "captured identity visits" andalso
   typed_error false typed_new_exact typed_simple =
     SOME "captured identity visits" andalso
   typed_equal typed_simple)
val typed_context = D.context {environment=Context.snapshot (),
  compatibility="typed-captured-alias",schema="typed-captured-schema",
  facts=[("a",boolTheory.AND_CLAUSES),("alias",boolTheory.AND_CLAUSES)]}
val typed_statement = #1 (D.test_typed_writer true typed_limits
  (dest_thm boolTheory.AND_CLAUSES))
val typed_identity_a = old_sequence "saved-premise"
  ["typed-captured-alias","a",typed_statement]
val typed_identity_alias = old_sequence "saved-premise"
  ["typed-captured-alias","alias",typed_statement]
val _ = check "captured typed keys: aliases and failed or IRQ reads retry"
  (D.fact_identity typed_context "a"=SOME typed_identity_a andalso
   D.fact_identity typed_context "alias"=SOME typed_identity_alias andalso
   typed_identity_a<>typed_identity_alias andalso
   D.test_typed_interrupts (dest_thm boolTheory.AND_CLAUSES))

(* Append these helpers inside the existing selftest structure after 366. *)
type cmf_case =
  {wire:string,source:D.context,target:D.context,
   expected:(string * string) list}

fun cmf_make sourceFacts targetFacts : cmf_case = let
  fun context facts = D.context {environment=Context.snapshot (),
    compatibility="captured-match-fixture",schema="captured-match-schema",
    facts=facts}
  val source = context sourceFacts
  val names = map #1 sourceFacts
  val observation = v2c_obs source D.Anonymous TRUTH ["match-fixture"]
    names "captured-match-fixture"
  val state = v2c_fold source [observation]
  val wire = PublicD.encode_snapshot v2c_first state
  val expected = map (fn name =>
    (name,valOf (D.fact_identity source name))) names
  (* Construct the target only after the source identities were rendered. *)
  val target = context targetFacts
in {wire=wire,source=source,target=target,expected=expected} end

fun cmf_decode (data:cmf_case) authority () =
  PublicD.decode_snapshot {context= #target data,authority=authority}
    (#wire data)

fun cmf_simple () = cmf_make [("p",TRUTH)] [("p",TRUTH)]

fun cmf_active stored = #active (D.usage (D.snapshot_projection stored))

fun cmf_same_bytes left right =
  v2c_same_stored left right andalso
  PublicD.encode_retained left=PublicD.encode_retained right

fun cmf_warm (data:cmf_case) = List.all (fn (name,identity) => let
  val theorem = valOf (D.captured_theorem (#target data) name)
  val source = D.test_match_memos (#source data) name
  val target = D.test_match_memos (#target data) name
  val captured = D.captured_input (#target data) {name=name,theorem=theorem}
in case (source,target,captured) of
    (SOME (saved,statement),SOME (actual,rendered),SOME input) =>
      saved=identity andalso actual=identity andalso statement=rendered
      andalso (#identity input) ()=identity
      andalso (#identity input) ()=identity
      andalso (#document input) ["z","a","z"] ()=
        (#document input) ["a","z"] ()
  | _ => false
end) (#expected data)

fun cmf_no_render (stats:D.match_stats) =
  #reads stats=0 andalso #emits stats=0 andalso #adopted stats=0 andalso
  #attempts stats=0 andalso #balanced stats

(* All theorem values are kernel constructions; no context mutation occurs. *)
fun cmf_valid_facts renamed = let
  val b = bool
  val n = numSyntax.num
  val x = mk_var (if renamed then "left" else "x",b)
  val y = mk_var (if renamed then "right" else "y",b)
  val z = mk_var (if renamed then "natural" else "z",n)
  val p = mk_var ("free_predicate",b)
  val q = mk_var ("other_predicate",b)
  val f = mk_var ("free_function",(n --> n))
  val a = mk_var ("free_number",n)
  val poly = mk_var ("polymorphic",mk_vartype "'match")
  val nested = mk_abs (x,mk_abs (y,x))
  val mixed = mk_abs (x,mk_abs (z,x))
  (* The unrenamed source shadows the very same bound-variable spelling. *)
  val shadow = if renamed then mk_abs (x,mk_abs (y,y))
    else mk_abs (x,mk_abs (x,x))
  fun equality tm = ASSUME (mk_eq (tm,tm))
  val hypotheses = if renamed then
      ADD_ASSUM p (ADD_ASSUM q TRUTH)
    else ADD_ASSUM q (ADD_ASSUM p TRUTH)
in [("truth",TRUTH),("alias",TRUTH),("free",ASSUME p),
    ("application",equality (mk_comb (f,a))),
    ("nested",equality nested),("mixed-binders",equality mixed),
    ("shadow",equality shadow),("polymorphic",equality poly),
    ("hypothesis-set",hypotheses),
    ("tag-variable",ASSUME (mk_var ("T",b))),
    ("tag-constant",ASSUME (concl TRUTH))] end

val _ = check
  "captured match: typed goals adopt exact memos and reuse captured input"
  (let
    fun make () = cmf_make (cmf_valid_facts false) (cmf_valid_facts true)
    val matched = make ()
    val ordinary = make ()
    val cold = List.all (fn (name,_) =>
      D.test_match_state (#target matched) name="available")
      (#expected matched)
    val (actual,stats) = D.test_match_mode true NONE
      (cmf_decode matched v2c_second)
    val (baseline,old) = D.test_match_mode false NONE
      (cmf_decode ordinary v2c_second)
    val count = length (#expected matched)
    val adopted = List.all (fn (name,_) =>
      D.test_match_state (#target matched) name="adopted")
      (#expected matched)
    val (memo_parity,warm) = D.test_match_mode true NONE
      (fn () => cmf_warm matched)
  in cold andalso adopted andalso count=11 andalso
    cmf_active actual=1 andalso cmf_same_bytes actual baseline andalso
    #reads stats=count andalso #adopted stats=count andalso
    #attempts stats=count andalso #emits stats=0 andalso
    #steps stats>0 andalso #normalized_steps stats>0 andalso
    #balanced stats andalso #reads old=count andalso #emits old=count
    andalso #adopted old=0 andalso #attempts old=0 andalso
    #balanced old andalso memo_parity andalso cmf_no_render warm
  end)

fun cmf_mismatch_goals () = let
  val p = mk_var ("match_p",bool)
  val q = mk_var ("match_q",bool)
  val x = mk_var ("x",bool)
  val y = mk_var ("y",bool)
  val number = mk_var ("same_free_name",numSyntax.num)
  val boolean = mk_var ("same_free_name",bool)
  fun equality tm = ASSUME (mk_eq (tm,tm))
in [(ASSUME p,ADD_ASSUM q (ASSUME p)),
    (ASSUME p,ASSUME q),
    (equality number,equality boolean),
    (equality (mk_abs (x,mk_abs (y,x))),
     equality (mk_abs (x,mk_abs (y,y)))),
    (ASSUME (mk_var ("T",bool)),ASSUME (concl TRUTH))] end

val _ = check
  "captured match: mismatches emit once and missing targets stay untouched"
  (let
    fun mismatch (source,target) = let
      fun make () = cmf_make [("p",source)] [("p",target)]
      val matched = make ()
      val ordinary = make ()
      val (actual,stats) = D.test_match_mode true NONE
        (cmf_decode matched v2c_second)
      val (baseline,old) = D.test_match_mode false NONE
        (cmf_decode ordinary v2c_second)
      val (memo,warm) = D.test_match_mode true NONE
        (fn () => D.test_match_memos (#target matched) "p")
    in cmf_active actual=0 andalso D.snapshot_inactive_count actual=1
      andalso cmf_same_bytes actual baseline andalso
      #attempts stats=1 andalso #reads stats=1 andalso #emits stats=1
      andalso #adopted stats=0 andalso #steps stats>0 andalso
      #normalized_steps stats>0 andalso #balanced stats andalso
      #reads old=1 andalso #emits old=1 andalso #adopted old=0
      andalso #attempts old=0 andalso #balanced old andalso
      Option.isSome memo andalso cmf_no_render warm
    end
    fun missing () = let
      fun make () = cmf_make [("p",TRUTH)] []
      val matched = make ()
      val ordinary = make ()
      val (actual,stats) = D.test_match_mode true NONE
        (cmf_decode matched v2c_second)
      val (baseline,old) = D.test_match_mode false NONE
        (cmf_decode ordinary v2c_second)
    in cmf_active actual=0 andalso D.snapshot_inactive_count actual=1
      andalso cmf_same_bytes actual baseline andalso
      D.test_match_state (#target matched) "p"="missing" andalso
      D.test_match_memos (#target matched) "p"=NONE andalso
      cmf_no_render stats andalso cmf_no_render old
    end
  in List.all mismatch (cmf_mismatch_goals ()) andalso missing () end)

(* These controls run after the two shared exact-graph fixture assertions. *)
fun cmf_reference () = let
  val data = cmf_simple ()
  val (stored,_) = D.test_match_mode false NONE
    (cmf_decode data v2c_second)
in stored end
fun cmf_pair (data:cmf_case) =
  D.test_match_memos (#source data) "p"
fun cmf_retry (data:cmf_case) expected = let
  val state = D.test_match_state (#target data) "p"
  val (pair,stats) = D.test_match_mode true NONE
    (fn () => D.test_match_memos (#target data) "p")
in state="demanded" andalso pair=expected andalso
   #reads stats=1 andalso #emits stats=1 andalso
   #adopted stats=0 andalso #attempts stats=0 andalso #balanced stats end
val cmf_reference_stored = cmf_reference ()
val cmf_capacity_data = cmf_simple ()
val (cmf_capacity_stored,cmf_capacity_stats) =
  D.test_match_mode true NONE (cmf_decode cmf_capacity_data v2c_second)
val cmf_need = #need cmf_capacity_stats
fun cmf_capacity room adopted = let
  val data = cmf_simple ()
  val (stored,stats) = D.test_match_mode true (SOME room)
    (cmf_decode data v2c_second)
in v2c_same_stored stored cmf_reference_stored andalso
   #reads stats=1 andalso #adopted stats=adopted andalso
   #emits stats=(if adopted=0 then 1 else 0) andalso #balanced stats end
fun cmf_resource () = let
  val data = cmf_simple ()
  val expected = cmf_pair data
  val limit = #normalized_steps cmf_capacity_stats
  val _ = D.test_match_set_limit (SOME limit)
  val result = Exn.capture (fn () => D.test_match_mode true NONE
    (cmf_decode data v2c_second)) ()
  val stats = D.test_match_last ()
  val _ = D.test_match_set_limit NONE
  val stopped = case result of
      Exn.Exn (D.CodecFailure (D.Resource "captured identity visits")) => true
    | _ => false
in stopped andalso #normalized_steps stats=limit andalso
   #adopted stats=0 andalso #emits stats=0 andalso #balanced stats andalso
   cmf_retry data expected end
val _ = check
  "captured match: optional space falls back and Resource propagates"
  (cmf_need>0 andalso #adopted cmf_capacity_stats=1 andalso
   #steps cmf_capacity_stats>0 andalso
   v2c_same_stored cmf_capacity_stored cmf_reference_stored andalso
   List.all (fn room => cmf_capacity room 0)
     [0,1023,1024,1024+cmf_need-1] andalso
   cmf_capacity (1024+cmf_need) 1 andalso cmf_resource ())

fun cmf_corrupt mode = let
  val data = cmf_simple ()
  val expected = cmf_pair data
  val _ = D.test_match_set_corruption mode
  val result = Exn.capture (fn () => D.test_match_mode true NONE
    (cmf_decode data v2c_second)) ()
  val stats = D.test_match_last ()
  val _ = D.test_match_set_corruption 0
  val stopped = case result of
      Exn.Exn (D.CodecFailure (D.Internal _)) => true | _ => false
in stopped andalso #adopted stats=0 andalso #balanced stats andalso
   cmf_retry data expected end
fun cmf_fence namespace = let
  val data = cmf_simple ()
  val expected = cmf_pair data
  val saved = Context.snapshot ()
  val fired = ref false
  val _ = D.test_match_set_probe (fn event =>
    if event="before-publish" andalso not (!fired) then
      (fired := true;
       if namespace then hhAuthority.fixture_begin ()
       else Context.restore saved) else ())
  val result = Exn.capture (fn () => D.test_match_mode true NONE
    (cmf_decode data v2c_second)) ()
  val stats = D.test_match_last ()
  val _ = D.test_match_set_probe (fn _ => ())
  val _ = if namespace then hhAuthority.fixture_commit ()
    else Context.restore saved
  val stopped = case result of
      Exn.Exn (D.CodecFailure (D.Unauthorized _)) => true | _ => false
in !fired andalso stopped andalso #adopted stats=0 andalso
   #balanced stats andalso cmf_retry data expected end
fun cmf_denied () = let
  val data = cmf_simple ()
  val old = cmf_simple ()
  val (stored,stats) = D.test_match_mode true NONE
    (cmf_decode data v2c_deny)
  val (reference,_) = D.test_match_mode false NONE
    (cmf_decode old v2c_deny)
in #adopted stats=0 andalso #attempts stats=0 andalso
   v2c_same_stored stored reference end
fun cmf_namespace_aba () = let
  val data = cmf_simple ()
  val expected = cmf_pair data
  val saved = Context.snapshot ()
  val generation = Context.mutation_serial ()
  val fired = ref false
  val _ = D.test_match_set_probe (fn event =>
    if event="before-publish" andalso not (!fired) then
      (fired := true;
       hhAuthority.fixture_enter
         ("task18_v2_compat_namespace",v2c_namespace_other);
       hhAuthority.fixture_enter
         ("task18_v2_compat_namespace",v2c_namespace_original)) else ())
  val result = Exn.capture (fn () => D.test_match_mode true NONE
    (cmf_decode data v2c_second)) ()
  val stats = D.test_match_last ()
  val _ = D.test_match_set_probe (fn _ => ())
  val stopped = case result of
      Exn.Exn (D.CodecFailure (D.Unauthorized _)) => true | _ => false
in !fired andalso stopped andalso
   PolyML.pointerEq(saved,Context.snapshot ()) andalso
   generation=Context.mutation_serial () andalso #adopted stats=0
   andalso #balanced stats andalso cmf_retry data expected end
val _ = check
  "captured match: authority, scoped witness and current fences hold"
  (cmf_denied () andalso List.all cmf_corrupt [1,2,3,4,5,6,7,8]
   andalso cmf_fence false andalso cmf_fence true andalso
   cmf_namespace_aba ())

fun cmf_diagnostic label result (stats:D.match_stats) details ok =
  if ok then true else let
    val cause = case result of Exn.Res _ => "returned"
      | Exn.Exn error => General.exnMessage error
    val message = "captured-match subcase " ^ label ^ ": " ^ cause ^
      "; reads=" ^ Int.toString (#reads stats) ^
      "; emits=" ^ Int.toString (#emits stats) ^
      "; adopted=" ^ Int.toString (#adopted stats) ^
      "; attempts=" ^ Int.toString (#attempts stats) ^
      "; steps=" ^ Int.toString (#steps stats) ^
      "; balanced=" ^ Bool.toString (#balanced stats) ^ "; " ^ details
    val _ = print (message ^ "\n")
  in false end
fun cmf_abort event at fail = let
  val data = cmf_simple ()
  val expected = cmf_pair data
  val saved = Context.snapshot ()
  val seen = ref 0
  val fired = ref false
  val _ = D.test_match_set_probe (fn actual =>
    if actual=event then
      (seen := !seen+1;
       if !seen=at then (fired := true;
         if fail then raise Fail "captured match prepublication"
         else raise Interrupt) else ()) else ())
  val result = Exn.capture (fn () => D.test_match_mode true NONE
    (cmf_decode data v2c_second)) ()
  val stats = D.test_match_last ()
  val _ = D.test_match_set_probe (fn _ => ())
  val _ = Context.restore saved
  val stopped = case result of
      Exn.Exn (D.CodecFailure
        (D.Malformed "captured match prepublication")) => fail
    | Exn.Exn Interrupt => not fail | _ => false
  val ready = if event="adapter-setup" then let
      val state = D.test_match_state (#target data) "p"
      val (pair,retry) = D.test_match_mode true NONE
        (fn () => D.test_match_memos (#target data) "p")
    in state="available" andalso pair=expected andalso
       #reads retry=1 andalso #emits retry=1 andalso
       #adopted retry=0 andalso #balanced retry end
    else cmf_retry data expected
in cmf_diagnostic
   (event ^ "/" ^ Int.toString at ^ "/fail=" ^ Bool.toString fail)
   result stats ("fired=" ^ Bool.toString (!fired) ^
     "; stopped=" ^ Bool.toString stopped ^
     "; retry=" ^ Bool.toString ready)
   (!fired andalso stopped andalso #adopted stats=0 andalso
    #balanced stats andalso ready) end
fun cmf_async_prepublication () = let
  val data = cmf_simple ()
  val expected = cmf_pair data
  val saved = Context.snapshot ()
  val fired = ref false
  val _ = D.test_match_set_probe (fn event =>
    if event="normalized" andalso not (!fired) then
      (fired := true; Thread.interrupt (Thread.self ())) else ())
  val result = Exn.capture (fn () =>
    Thread_Attributes.with_attributes Thread_Attributes.private_interrupts
      (fn _ => D.test_match_mode true NONE
        (cmf_decode data v2c_second))) ()
  val stats = D.test_match_last ()
  val _ = D.test_match_set_probe (fn _ => ())
  val _ = Context.restore saved
  val stopped = case result of Exn.Exn Interrupt => true | _ => false
in cmf_diagnostic "normalized/async" result stats
   ("fired=" ^ Bool.toString (!fired) ^
    "; stopped=" ^ Bool.toString stopped)
   (!fired andalso stopped andalso #reads stats=1 andalso
    #emits stats=0 andalso #adopted stats=0 andalso #attempts stats=1
    andalso #balanced stats andalso cmf_retry data expected) end
val _ = check "captured match: same facts retry every prepublication failure"
  (List.all (fn event => cmf_abort event 1 true andalso
     cmf_abort event 1 false) ["adapter-setup","normalized","before-publish"]
   andalso List.all (fn n => cmf_abort "match-step" (n+1) true andalso
     cmf_abort "match-step" (n+1) false)
     (List.tabulate (#steps cmf_capacity_stats,I)) andalso
   cmf_async_prepublication ())

fun cmf_published asynchronous = let
  val data = cmf_simple ()
  val expected = cmf_pair data
  val fired = ref false
  val _ = D.test_match_set_probe (fn event =>
    if event="published" andalso not (!fired) then
      (fired := true;
       if asynchronous then Thread.interrupt (Thread.self ())
       else raise Interrupt) else ())
  val result = Exn.capture (fn () => D.test_match_mode true NONE
    (cmf_decode data v2c_second)) ()
  val stats = D.test_match_last ()
  val _ = D.test_match_set_probe (fn _ => ())
  val state = D.test_match_state (#target data) "p"
  val (pair,retry) = D.test_match_mode true NONE
    (fn () => D.test_match_memos (#target data) "p")
  val stopped = case result of Exn.Exn Interrupt => true | _ => false
  val fresh = cmf_simple ()
  val (loaded,fresh_stats) = D.test_match_mode true NONE
    (cmf_decode fresh v2c_second)
in cmf_diagnostic ("published/async=" ^ Bool.toString asynchronous)
   result stats ("fired=" ^ Bool.toString (!fired) ^ "; state=" ^ state ^
     "; stopped=" ^ Bool.toString stopped ^
     "; retry-reads=" ^ Int.toString (#reads retry) ^
     "; retry-emits=" ^ Int.toString (#emits retry))
   (!fired andalso stopped andalso state="adopted" andalso
    #adopted stats=1 andalso #balanced stats andalso pair=expected andalso
    #reads retry=0 andalso #emits retry=0 andalso #attempts retry=0 andalso
    #balanced retry andalso #adopted fresh_stats=1 andalso
    v2c_same_stored loaded cmf_reference_stored) end
val _ = check
  "captured match: published pairs survive IRQ without deferred work"
  (cmf_published false andalso cmf_published true)

(* Storage representation changes preserve the original reader's ordinals. *)
val _ = check "captured stores: rings wrap in exact newest-first probe order"
  (D.test_captured_ring ())
val _ = check
  "captured stores: dense growth bounds and interrupted copies hold"
  (D.test_captured_dense () andalso D.test_captured_store_faults ())
val dense_variables = List.tabulate(70,fn i =>
  mk_var("dense_free_" ^ Int.toString i,
    mk_vartype ("'dense_" ^ Int.toString i)))
val dense_equalities = map (fn term => mk_eq(term,term)) dense_variables
val dense_body = foldr (fn (term,rest) => boolSyntax.mk_conj(term,rest))
  boolSyntax.T dense_equalities
val dense_theorem = ADD_ASSUM (hd dense_equalities)
  (ADD_ASSUM (List.last dense_equalities) (ASSUME dense_body))
val dense_goal = dest_thm dense_theorem
val dense_original = D.test_typed_writer true typed_limits dense_goal
val dense_actual = D.test_typed_writer false typed_limits dense_goal
val dense_statement = #1 dense_original
fun dense_budget output scan depth =
  typed_budget 4194304 scan output 268435456 depth
fun dense_resource budget expected =
  typed_error true budget dense_goal=SOME expected andalso
  typed_error false budget dense_goal=SOME expected
val dense_public = cmf_make [("dense",dense_theorem)] [("dense",dense_theorem)]
val (dense_loaded,dense_adoption) = D.test_match_mode true NONE
  (cmf_decode dense_public v2c_second)
val _ = check
  "captured stores: large typed goals retain bytes, quotas and adoption"
  (dense_actual=dense_original andalso size dense_statement>4096 andalso
   dense_resource (dense_budget (size dense_statement-1) 1073741824 4096)
     "captured identity output" andalso
   dense_resource (dense_budget 134217728 0 4096)
     "captured identity scan" andalso
   dense_resource (dense_budget 134217728 1073741824 0)
     "captured identity term depth" andalso
   #adopted dense_adoption=1 andalso #reads dense_adoption=1 andalso
   #emits dense_adoption=0 andalso #balanced dense_adoption andalso
   cmf_active dense_loaded=1)
val dense_events = ref ([]:string list)
val _ = D.test_set_captured_store_probe
  (fn event => dense_events := event:: !dense_events)
val _ = D.test_typed_writer false typed_limits dense_goal
val _ = D.test_set_captured_store_probe (fn _ => ())
fun dense_event_count event = length (List.filter (fn x => x=event)
  (!dense_events))
fun dense_same_fact event at failure asynchronous = let
  val ctx = D.context {environment=Context.snapshot (),
    compatibility="dense-storage",schema="dense-storage-schema",
    facts=[("dense",dense_theorem)]}
  val expected_statement = #1 (D.test_typed_writer true typed_limits
    (dest_thm dense_theorem))
  val expected_identity = old_sequence "saved-premise"
    ["dense-storage","dense",expected_statement]
  val saved = Context.snapshot ()
  val calls = ref 0
  val fired = ref false
  val _ = D.test_set_captured_store_probe (fn actual =>
    if actual=event then (calls := !calls+1;
      if !calls=at then (fired := true;
        if failure then raise Fail "captured storage fault"
        else if asynchronous then Thread.interrupt (Thread.self ())
        else raise Interrupt) else ()) else ())
  val result = Exn.capture (fn () =>
    Thread_Attributes.with_attributes Thread_Attributes.private_interrupts
      (fn _ => D.test_match_mode true NONE
        (fn () => D.fact_identity ctx "dense"))) ()
  val stats = D.test_match_last ()
  val _ = D.test_set_captured_store_probe (fn _ => ())
  val _ = Context.restore saved
  val stopped = case result of Exn.Exn Interrupt => not failure
    | Exn.Exn (Fail "captured storage fault") => failure | _ => false
  val state = D.test_match_state ctx "dense"
  val (pair,retry) = D.test_match_mode true NONE
    (fn () => D.test_match_memos ctx "dense")
in cmf_diagnostic (event ^ "/" ^ Int.toString at ^
   "/fail=" ^ Bool.toString failure ^
   "/async=" ^ Bool.toString asynchronous) result stats
   ("fired=" ^ Bool.toString (!fired) ^ "; state=" ^ state)
   (!fired andalso stopped andalso state="demanded" andalso
    #adopted stats=0 andalso #balanced stats andalso
    pair=SOME(expected_identity,expected_statement) andalso
    #reads retry=1 andalso #emits retry=1 andalso
    #attempts retry=0 andalso #adopted retry=0 andalso #balanced retry) end
val dense_fault_tags = ["dense-allocated","dense-copied","dense-swapped",
  "ring-initialized"]
val _ = check
  "captured stores: same facts retry every allocation frontier fault"
  (List.all (fn event => dense_event_count event>0 andalso
     List.all (fn n => dense_same_fact event (n+1) true false andalso
       dense_same_fact event (n+1) false false)
       (List.tabulate(dense_event_count event,I)) andalso
     dense_same_fact event 1 false true) dense_fault_tags)

val _ = check
  "optional CRC: IEEE vectors, checked slices and chunk edges agree"
  (D.test_crc_vectors ())
val _ = check "optional CRC: typed absence and exact loader classifiers hold"
  (D.test_crc_classifiers ())

val _ = check "optional CRC: lazy reload preserves first causes"
  (D.test_crc_lifecycle ())
val _ = check "optional CRC: shared guards and public bytes agree"
  (let
    val data = cmf_simple ()
    val wire = #wire data
    fun load () = cmf_decode data v2c_second ()
    val (actual,fast) = D.test_crc_mode false load
    val (baseline,slow) = D.test_crc_mode true load
    val n = size wire
    val bad = String.substring(wire,0,n-1) ^
      (if String.sub(wire,n-1)= #"0" then "1" else "0")
    fun corrupt disabled = case Exn.capture (fn () =>
      D.test_crc_mode disabled
        (fn () => PublicD.decode_snapshot
          {context= #target data,authority=v2c_second} bad)) () of
        Exn.Exn (D.CodecFailure(D.Malformed "CRC")) => true | _ => false
  in D.test_crc_room () andalso v2c_same_stored actual baseline andalso
     #calls slow=0 andalso #sml slow>0 andalso
     (not (D.test_crc_available ()) orelse #calls fast>0) andalso
     #live fast=0 andalso #allocs fast= #frees fast andalso
     corrupt false andalso corrupt true end)
val _ = check "optional CRC: scoped buffers unwind on faults and IRQ"
  (D.test_crc_faults ())

(* The direct oracle uses synthetic checked rows; public controls separately
   prove the real frontend witness and optional branch were exercised. *)
fun ab_case compatibility = let
  val source = D.context {environment=Context.snapshot (),
    compatibility="active-builder",schema="active-schema",
    facts=bulk_facts @ [("missing",v2c_mult_thm)]}
  val target = D.context {environment=Context.snapshot (),
    compatibility=compatibility,schema="active-schema",facts=bulk_facts}
  fun obs ps fs origin = bulk_observation source ps fs origin
  val a = obs ["a","alias","pure"] ["shared","bulk"] "a-first"
  val last = obs ["a","alias","pure"] ["shared","bulk"] "a-last"
  val b = obs ["b"] ["shared","bulk"] "b"
  val c = obs ["a"] ["other"] "c"
  val missing = obs ["missing"] ["missing"] "missing"
  val groups = [[a,a,last],[b],[c],[missing]]
  val state = foldl (fn (obs,state) =>
    #state(D.add {epoch=D.epoch state,observation=obs} state))
    (D.empty source) (List.concat groups)
  val wire = PublicD.encode_snapshot v2c_first state
  val wire1 = D.test_encode_snapshot_v1 v2c_first state
in {source=source,target=target,groups=groups,state=state,
    wire=wire,wire1=wire1,a=a} end
val ab_cap = 33554432
fun ab_direct plain room ctx groups = D.test_active_mode true
  (fn () => D.test_active_direct room plain ctx groups)
fun ab_same (SOME left,SOME right) = v2c_same_state left right andalso
      D.test_bulk_wire left=D.test_bulk_wire right
  | ab_same (NONE,NONE) = true | ab_same _ = false
val ab_data = ab_case "active-builder"
val ((ab_reference,ab_reference_trace),_) =
  ab_direct true ab_cap (#target ab_data) (#groups ab_data)
val ((ab_actual,ab_actual_trace),ab_stats) =
  ab_direct false ab_cap (#target ab_data) (#groups ab_data)
val _ = check "uniform counts: exact lists, promotion and empty transitions"
  (List.all D.test_uniform_sequence
    [[],[[]],[[],[],[]],[[1,3]],[[1,3],[1,3],[1,3]],
     [[1,3],[1,3],[3,9],[1,3]],[[1,3],[]],
     [[],[1,3],[],[3]],[[1,3],[1],[1,3,8]],
     List.tabulate(32,fn _=>List.tabulate(128,fn i=>i*17)) @ [[1,9]]])
val _ = check "uniform counts: independent rows and scalar/closed guards"
  (D.test_uniform_ownership ())
val _ = check "uniform counts: work caps, interrupts and retry match numeric"
  (D.test_uniform_faults ())
val _ = check "uniform counts: metered seed, growth and exact refund"
  (D.test_uniform_metered false)
val _ = check "uniform counts: denied seeded growth keeps exact authority"
  (D.test_uniform_metered true)
val _ = check "uniform counts: seeded work and rebuild faults refund and retry"
  (D.test_uniform_metered_faults ())
val _ = check "active builder: ordered maps, provenance and callbacks agree"
  (ab_same(ab_actual,ab_reference) andalso
   ab_actual_trace=ab_reference_trace andalso length ab_actual_trace>10
   andalso #attempts ab_stats=1 andalso #admitted ab_stats=1
   andalso #balanced ab_stats andalso
   (let val s=valOf ab_actual
    in #active(D.usage s)=3 andalso #documents(D.usage s)=2 end) andalso
   (let val ((left,ld),_)=ab_direct true ab_cap (#target ab_data) []
        val ((right,rd),stats)=ab_direct false ab_cap (#target ab_data) []
    in ab_same(left,right) andalso null ld andalso ld=rd andalso
       #admitted stats=1 andalso #balanced stats end))
val ab_fee = D.test_active_charge (2*length (#groups ab_data))
val ((ab_denied,ab_no_work),ab_denied_stats) =
  ab_direct false (ab_fee-1) (#target ab_data) (#groups ab_data)
val ((ab_exact,ab_exact_trace),ab_exact_stats) =
  ab_direct false ab_fee (#target ab_data) (#groups ab_data)
val ab_usage = D.usage(valOf ab_reference)
fun ab_quota limits = let
  fun attempt plain = let
    val result=Exn.capture (fn () => D.test_bulk_limits limits
      (fn () => ab_direct plain ab_cap (#target ab_data)
        (#groups ab_data))) ()
  in (result,D.test_active_trace (),D.test_active_last ()) end
  val (expected,old_trace,_) = attempt true
  val (actual,trace,stats) = attempt false
  val equal=case (actual,expected) of
      (Exn.Res((left,_),_),Exn.Res((right,_),_)) => ab_same(left,right)
    | (Exn.Exn(D.CodecFailure(D.Resource "semantic state")),
       Exn.Exn(D.CodecFailure(D.Resource "semantic state"))) => true
    | _ => false
  val ((retry,retry_trace),_) =
    ab_direct false ab_cap (#target ab_data) (#groups ab_data)
  val prior=valOf ab_reference
  val next=D.add {epoch=D.epoch prior,observation= #a ab_data} prior
in equal andalso trace=old_trace andalso #balanced stats andalso
   ab_same(retry,ab_reference) andalso retry_trace=ab_reference_trace andalso
   (case #outcome next of D.Duplicate =>
     v2c_same_state (#state next) prior andalso
     D.test_bulk_wire (#state next)=D.test_bulk_wire prior | _ => false) end
val _ = check "active builder: room, quota first causes and retry agree"
  (not(Option.isSome ab_denied) andalso null ab_no_work andalso
   #attempts ab_denied_stats=1 andalso #admitted ab_denied_stats=0 andalso
   #balanced ab_denied_stats andalso #admitted ab_exact_stats=1 andalso
   #balanced ab_exact_stats andalso ab_same(ab_exact,ab_reference) andalso
   ab_exact_trace=ab_reference_trace andalso
   List.all (fn n => ab_quota {observations=n,documents=8192,
     payload=134217728,incidences=16777216}) [0,1,2,3] andalso
   List.all (fn n => ab_quota {observations=8192,documents=n,
     payload=134217728,incidences=16777216}) [0,1,2] andalso
   List.all (fn n => ab_quota {observations=8192,documents=8192,
     payload=n,incidences=16777216})
     [0,#payload_bytes ab_usage-1,#payload_bytes ab_usage] andalso
   List.all (fn n => ab_quota {observations=8192,documents=8192,
     payload=134217728,incidences=n})
     [0,#incidences ab_usage-1,#incidences ab_usage])
fun ab_public enabled compatibility legacy authority = let
  val data=ab_case compatibility
  val wire=if legacy then #wire1 data else #wire data
  val ((loaded,trace),stats)=D.test_active_mode enabled
    (fn () => D.test_trace_df_restore (fn () =>
      PublicD.decode_snapshot {context= #target data,authority=authority} wire))
in (loaded,trace,stats) end
fun ab_public_pair compatibility legacy authority uses = let
  val (actual,trace,stats)=ab_public true compatibility legacy authority
  val (expected,old_trace,old_stats)=
    ab_public false compatibility legacy authority
in v2c_same_stored actual expected andalso trace=old_trace andalso
   #admitted stats=uses andalso #attempts stats=uses andalso
   #balanced stats andalso #attempts old_stats=0 andalso
   #active(D.usage(D.snapshot_projection actual))=
     (if Option.isSome authority then 3 else 0) end
val _ = check "active builder: public witness and generic fallbacks hold"
  (ab_public_pair "active-builder" false v2c_second 1 andalso
   ab_public_pair "active-builder" false NONE 1 andalso
   ab_public_pair "active-target-other" false v2c_second 0 andalso
   ab_public_pair "active-builder" true v2c_second 0)
val ab_events_ref=ref ([]:string list)
val _ = D.test_active_set_probe
  (fn event => ab_events_ref := event:: !ab_events_ref)
val _ = ab_direct false ab_cap (#target ab_data) (#groups ab_data)
val _ = D.test_active_set_probe (fn _ => ())
val ab_events=rev(!ab_events_ref)
fun ab_abort position kind = let
  val counter=ref 0
  val fired=ref false
  val _ = D.test_active_set_probe (fn _ =>
    (counter := !counter+1;
     if !counter=position then (fired := true;
       if kind=0 then raise Fail "active publication fault"
       else if kind=1 then raise Interrupt
       else Thread.interrupt(Thread.self ())) else ()))
  val result=Exn.capture (fn () =>
    Thread_Attributes.with_attributes Thread_Attributes.private_interrupts
      (fn _ => ab_direct false ab_cap (#target ab_data)
        (#groups ab_data))) ()
  val stats=D.test_active_last ()
  val _ = D.test_active_set_probe (fn _ => ())
  val stopped=case result of
      Exn.Exn(Fail "active publication fault") => kind=0
    | Exn.Exn Interrupt => kind<>0 | _ => false
  val ((retry,trace),_) =
    ab_direct false ab_cap (#target ab_data) (#groups ab_data)
in !fired andalso stopped andalso #admitted stats=1 andalso
   #balanced stats andalso ab_same(retry,ab_reference) andalso
   trace=ab_reference_trace end
fun ab_fence () = let
  val fired=ref false
  val _ = D.test_active_set_probe (fn event =>
    if event="frozen" andalso not(!fired) then
      (fired := true; Context.restore(Context.snapshot ())) else ())
  val result=Exn.capture (fn () =>
    ab_public true "active-builder" false v2c_second) ()
  val stats=D.test_active_last ()
  val _ = D.test_active_set_probe (fn _ => ())
  val stopped=case result of
      Exn.Exn(D.CodecFailure(D.Unauthorized _)) => true | _ => false
  val (retry,_,used)=ab_public true "active-builder" false v2c_second
in !fired andalso stopped andalso #admitted stats=1 andalso
   #balanced stats andalso #admitted used=1 andalso #balanced used andalso
   #active(D.usage(D.snapshot_projection retry))=3 end
fun ab_numeric_failures () = let
  fun context () = D.context {environment=Context.snapshot (),
    compatibility="active-numeric",schema="active-schema",facts=bulk_facts}
  val source=context ()
  val target=context ()
  val state=v2c_fold source
    [v2c_obs source D.Anonymous v2c_truth counter_features
      ["a","alias"] "active-numeric"]
  val wire=PublicD.encode_snapshot v2c_first state
  fun load ()=PublicD.decode_snapshot
    {context=target,authority=v2c_second} wire
  fun active ()= #1(D.test_active_mode true load)
  val (expected,_)=D.test_active_mode false load
  val (actual,promotions,closed)=D.test_counter_mode false active
  val stats=D.test_active_last ()
  fun attempt threshold kind = let
    val (valid,retry)=D.test_active_counter_abort threshold kind active
  in valid andalso v2c_same_stored retry expected end
in promotions>5 andalso closed andalso #admitted stats=1 andalso
   #balanced stats andalso v2c_same_stored actual expected andalso
   List.all (fn threshold => List.all (attempt threshold) [0,1,2]) [1,5]
end
val _ = check "active builder: owned faults unwind and final fences stay live"
  (ab_events=["begin","entry","entry","entry","entry","entry","frozen"]
   andalso List.all (fn i => ab_abort (i+1) 0 andalso ab_abort (i+1) 1)
     (List.tabulate(length ab_events,I)) andalso ab_abort 2 2 andalso
   ab_numeric_failures () andalso ab_fence ())

(* Compact checks explicitly enable the actual optional one-owner path. The
   preceding 385 checks keep their ordinary Text/adoption-oracle scope. *)
fun ci_load enabled room (data:cmf_case) authority =
  D.test_checked_identity_mode enabled room (fn()=>
    #1(D.test_active_mode true (cmf_decode data authority)))
fun ci_valid () = cmf_make
  (cmf_valid_facts false @ [("add-one",arithmeticTheory.ADD1)])
  (cmf_valid_facts true @ [("add-one",arithmeticTheory.ADD1)])
fun ci_uniform mixed : cmf_case = let
  fun context ()=v2c_context "uniform-compact"
  val source=context()
  fun obs fs ps origin=v2c_obs source D.Anonymous v2c_truth fs ps origin
  val same=obs ["x","y"] ["a"] "first"
  val observations=[same,obs ["x","y"] ["a","alias"] "second",
    obs ["x","y"] ["a"] "duplicate",
    obs ["pure"] ["pure"] "pure"] @
    (if mixed then [obs ["z"] ["a"] "different",
      obs [] ["a"] "empty"] else [])
  val state=v2c_fold source observations
  val wire=PublicD.encode_snapshot v2c_first state
  val expected=map(fn(name,_)=>
    (name,valOf(D.fact_identity source name))) v2c_facts
in {source=source,target=context(),wire=wire,expected=expected} end
fun ci_uniform_pair mixed = let
  val data=ci_uniform mixed
  fun load compact authority ()=ci_load compact NONE data authority
  val ((actual,_),stats)=D.test_uniform_mode true (load true v2c_second)
  val ((expected,_),old)=D.test_uniform_mode false (load true v2c_second)
  val ((generic,_),fallback)=D.test_uniform_mode true (load false v2c_second)
  val ((inactive,_),excluded)=D.test_uniform_mode true (load true NONE)
  fun update stored = let
    val state=D.snapshot_projection stored
    val observation=v2c_obs (#target data) D.Anonymous v2c_truth
      ["after-return"] ["a","alias"] "after-return"
  in D.add {epoch=D.epoch state,observation=observation} state end
  val next=update actual
  val previous=update expected
  val repeated=v2c_obs (#target data) D.Anonymous v2c_truth
    ["x","y"] ["a"] "first"
  val duplicate=D.add {epoch=D.epoch(#state next),observation=repeated}
    (#state next)
in #created stats>0 andalso
  (if mixed then #promoted stats>0 else #promoted stats=0) andalso
  #created old=0 andalso #created fallback=0 andalso #created excluded=0
  andalso #active(D.usage(D.snapshot_projection inactive))=0
  andalso cmf_same_bytes actual expected andalso cmf_same_bytes actual generic
  andalso v2c_same_state (#state next) (#state previous) andalso
  (case #outcome duplicate of D.Duplicate=>
    v2c_same_state (#state duplicate) (#state next) | _=>false)
end
val _=check "uniform counts: compact-only publication and later updates agree"
  (ci_uniform_pair false andalso ci_uniform_pair true)
fun ci_cold (data:cmf_case) = List.all (fn(name,_)=>
  D.test_match_state (#target data) name="available") (#expected data)
fun ci_keys view = map #identity (D.view_documents view) @
  List.concat(map (fn{document,premises,effective,...}=>
    document::(premises @ effective)) (D.view_observations view))
fun ci_clean (stats:D.checked_identity_stats) =
  not(null(#cleanups stats)) andalso
  List.all (fn(a,n,b)=>n>8192 andalso a-n=b) (#cleanups stats)
fun ci_resource reason result = case result of
    Exn.Exn(D.CodecFailure(D.Resource text))=>text=reason
  | Exn.Exn Interrupt=>raise Interrupt | _=>false
val _=check
  "compact identity: checked state matches Text without warming facts"
  (let
    val data=ci_valid()
    val ordinary=ci_valid()
    val (actual,stats)=ci_load true NONE data v2c_second
    val (expected,old)=ci_load false NONE ordinary v2c_second
    val view=valOf(D.projection_view (#target data)
      (D.snapshot_projection actual))
    val keys=ci_keys view
    val _=D.view_current view
  in #chosen stats=1 andalso #chosen old=0 andalso ci_cold data andalso
    not(null keys) andalso
    List.all (fn key=>not(Option.isSome(D.identity_literal key))) keys andalso
    length(D.view_counts view)=1 andalso
    cmf_same_bytes actual expected andalso ci_cold data
  end)
fun ci_saved () : cmf_case = let
  val facts=[("p",arithmeticTheory.ADD1),("alias",arithmeticTheory.ADD1)]
  fun context ()=D.context {environment=Context.snapshot(),
    compatibility="compact-identity",schema="compact-features",facts=facts}
  val source=context()
  val raw=["",v2c_collision,"a\000","long-feature"]
  fun observation origin=v2c_obs source (D.Saved "p") arithmeticTheory.ADD1
    raw ["p","alias"] origin
  val state=v2c_fold source [observation "z",observation "a"]
  val wire=PublicD.encode_snapshot v2c_first state
  val expected=map(fn(name,_)=>
    (name,valOf(D.fact_identity source name))) facts
in {source=source,target=context(),wire=wire,expected=expected} end
(* The failing cursor probe makes reflexivity a work regression, rather
   than only an equality check. Unequal keys must still use byte order. *)
fun ci_reflexivity keys peers = let
  val entered=ref 0
  val _=D.test_checked_identity_probe (fn event=>
    if event="compare" then raise Fail "self comparison entered cursor"
    else ())
  val self=Exn.capture (fn()=>List.all (fn key=>
    D.identity_compare(key,key)=EQUAL) keys) ()
  val _=D.test_checked_identity_probe (fn event=>
    if event="compare" then entered:= !entered+1 else ())
  val ordered=Exn.capture (fn()=>List.all (fn a=>List.all (fn b=>
    D.identity_compare(a,b)=String.compare
      (D.identity_text a,D.identity_text b)) keys) keys) ()
  val _=D.test_checked_identity_probe (fn _=>())
  val cross=length keys=length peers andalso
    List.all (fn(a,b)=>D.identity_compare(a,b)=EQUAL andalso
      D.identity_compare(b,a)=EQUAL) (ListPair.zip(keys,peers))
  val text=List.all (fn key=>let
    val plain=D.test_checked_identity_key(D.identity_text key)
  in D.identity_compare(key,plain)=EQUAL andalso
    D.identity_compare(plain,key)=EQUAL end) keys
in not(null keys) andalso (case self of Exn.Res true=>true | _=>false)
  andalso (case ordered of Exn.Res true=>true | _=>false)
  andalso !entered>0 andalso cross andalso text end
val _=check
  "compact identity: reflexivity skips comparison and keeps exact byte order"
  (let
    val data=ci_saved()
    val (left,_)=ci_load true NONE data v2c_second
    val (right,_)=ci_load true NONE data v2c_second
    fun keys stored=ci_keys(valOf(D.projection_view (#target data)
      (D.snapshot_projection stored)))
  in ci_reflexivity (keys left) (keys right) end)
val _=check
  "compact identity: saved metadata and mixed exact key order stay pure"
  (let
    val data=ci_saved()
    val (stored,stats)=ci_load true NONE data v2c_second
    val state=D.snapshot_projection stored
    val view=valOf(D.projection_view (#target data) state)
    val keys=ci_keys view
    val texts=map D.identity_text keys
    val probes=""::"0"::"\000\255"::texts
    fun pair (key,text)=
      D.identity_compare(key,D.test_checked_identity_key text)=
        String.compare(D.identity_text key,text) andalso
      D.identity_compare(D.test_checked_identity_key text,key)=
        String.compare(text,D.identity_text key) andalso
      D.identity_size key=size(D.identity_text key)
    val metadata=case D.view_saved_document view
        (#identity(hd(D.view_documents view))) of NONE=>false
      | SOME{subject,raw_features}=>
          raw_features=v2c_sorted["",v2c_collision,"a\000","long-feature"]
          andalso (case D.view_binding view subject of NONE=>false
            | SOME{name,theorem,pure}=>name="p" andalso not pure andalso
                PolyML.pointerEq(theorem,arithmeticTheory.ADD1))
    val extra=v2c_obs (#target data) (D.Saved "p") arithmeticTheory.ADD1
      ["new-text"] ["p"] "mixed"
    val mixed= #state(D.add {epoch=D.epoch state,observation=extra} state)
    val mixed_view=valOf(D.projection_view (#target data) mixed)
    val literals=map D.identity_literal (ci_keys mixed_view)
  in #chosen stats=1 andalso metadata andalso
    List.all pair (List.concat(map(fn key=>map(fn text=>(key,text)) probes)
      keys)) andalso List.exists Option.isSome literals andalso
    List.exists (fn value=>not(Option.isSome value)) literals
  end)
fun ci_raw_context ()=D.context {environment=Context.snapshot(),
  compatibility="v2-compat-source",schema=v2c_schema,facts=[]}
fun ci_raw_load enabled recipe = let
  val target=ci_raw_context()
in D.test_checked_identity_mode enabled NONE (fn()=>
  PublicD.decode_snapshot {context=target,authority=v2c_second}
    (v2c_raw_wire recipe)) end
fun ci_bad recipe = let
  val actual=Exn.capture (fn()=>ci_raw_load true recipe) ()
  val chosen= #chosen(D.test_checked_identity_last())
  val expected=Exn.capture (fn()=>ci_raw_load false recipe) ()
in chosen=1 andalso (case(actual,expected) of
    (Exn.Exn(D.CodecFailure(D.Malformed a)),
     Exn.Exn(D.CodecFailure(D.Malformed b)))=>a=b
  | _=>false) end
val _=check
  "compact identity: eager canonical row and premise checks match Text"
  (let
    val (_,good)=ci_raw_load true v2c_raw
    val unordered=v2c_change_docs v2c_raw
      [(0,V2CAnonymous 0,["g"],[hash_string "g"]),
       (0,V2CAnonymous 0,["f"],[hash_string "f"])]
      [(0,[],[v2c_origin],v2c_origin,8,0),
       (1,[],[v2c_origin],v2c_origin,8,0)]
    val premises:v2c_recipe={descriptors= #descriptors v2c_raw,
      types= #types v2c_raw,terms= #terms v2c_raw,goals= #goals v2c_raw,
      bindings=[(0,"z",0),(0,"a",0)],documents= #documents v2c_raw,
      rows=[(0,[0,1],[v2c_origin],v2c_origin,24,2)]}
  in #chosen good=1 andalso ci_bad unordered andalso ci_bad premises end)
val _=check
  "compact identity: optional denial and initial resource guards stay eager"
  (let
    val data=ci_saved()
    val (stored,stats)=ci_load true NONE data v2c_second
    val view=valOf(D.projection_view (#target data)
      (D.snapshot_projection stored))
    val maximum=foldl (fn(key,n)=>Int.max(D.identity_size key,n)) 0
      (ci_keys view)
    val denied=ci_saved()
    val (fallback,used)=ci_load true (SOME 0) denied v2c_second
    val ordinary= #1(ci_load false NONE (ci_saved()) v2c_second)
    (* Build valid fixed inputs before narrowing DECODER-only guards. *)
    val below_data=ci_saved()
    val exact_data=ci_saved()
    val low_data=ci_saved()
    val quota_data=ci_saved()
    val below=Exn.capture (fn()=>D.test_checked_identity_output
      (SOME(maximum-1)) (fn()=>ci_load true NONE below_data v2c_second)) ()
    val exact= #1(D.test_checked_identity_output (SOME maximum)
      (fn()=>ci_load true NONE exact_data v2c_second))
    val low=Exn.capture (fn()=>D.test_checked_identity_budget (SOME 0)
      (fn()=>ci_load true NONE low_data v2c_second)) ()
    val quota=Exn.capture (fn()=>D.test_bulk_limits
      {observations=8192,documents=8192,payload=0,incidences=16777216}
      (fn()=>ci_load true NONE quota_data v2c_second)) ()
    val cleaned=ci_clean(D.test_checked_identity_last())
    val retry= #1(ci_load true NONE quota_data v2c_second)
    val valid= #chosen stats=1 andalso #chosen used=0 andalso
      cmf_same_bytes fallback ordinary andalso
      ci_resource "v2 canonical output" below andalso
      cmf_same_bytes exact stored andalso ci_resource "index work" low andalso
      ci_resource "semantic state" quota andalso cleaned andalso
      cmf_same_bytes retry ordinary
    fun cause (Exn.Exn error)=General.exnMessage error
      | cause (Exn.Res _)="returned"
  in if valid then true else
    (print ("identity resource: below=" ^ cause below ^ "; low=" ^
      cause low ^ "; quota=" ^ cause quota ^ "; cleaned=" ^
      Bool.toString cleaned ^ "\n");false)
  end)
fun ci_fault event kind = let
  val data=cmf_simple()
  val baseline=cmf_reference()
  val fired=ref false
  val _=D.test_checked_identity_probe (fn at=>
    if at=event andalso not(!fired) then (fired:=true;
      if kind=0 then raise Fail "compact identity fault"
      else if kind=1 then raise Interrupt
      else Thread.interrupt(Thread.self())) else ())
  val result=Exn.capture (fn()=>Thread_Attributes.with_attributes
    Thread_Attributes.private_interrupts (fn _=>ci_load true NONE data
      v2c_second)) ()
  val stats=D.test_checked_identity_last()
  val _=D.test_checked_identity_probe (fn _=>())
  val cause=case result of
      Exn.Exn(D.CodecFailure(D.Malformed "compact identity fault"))=>kind=0
    | Exn.Exn Interrupt=>kind<>0 | _=>false
  val cold=ci_cold data
  val (retry,_)=ci_load true NONE data v2c_second
in !fired andalso cause andalso #chosen stats=1 andalso ci_clean stats
  andalso cold andalso cmf_same_bytes retry baseline end
val _=check
  "compact identity: owned failures and queued install IRQ unwind and retry"
  (List.all (fn event=>ci_fault event 0 andalso ci_fault event 1)
     ["installed","emit","emitted","ranks-before","rank-step",
      "ranks-derived","ranks-refunded","owner","matched","rows",
      "materializer-closed","released","replayed"]
   andalso ci_fault "installed" 2 andalso ci_fault "emit" 2
   andalso ci_fault "emitted" 2 andalso ci_fault "owner" 2
   andalso ci_fault "rank-step" 2 andalso ci_fault "ranks-derived" 2
   andalso ci_fault "ranks-refunded" 2
   andalso ci_fault "materializer-closed" 2)
fun ci_fence namespace = let
  val data=cmf_simple()
  val saved=Context.snapshot()
  val serial=Context.mutation_serial()
  val fired=ref false
  val _=D.test_checked_identity_probe (fn event=>
    if event="replayed" andalso not(!fired) then (fired:=true;
      if namespace then
        (hhAuthority.fixture_enter
           ("task18_v2_compat_namespace",v2c_namespace_other);
         hhAuthority.fixture_enter
           ("task18_v2_compat_namespace",v2c_namespace_original))
      else Context.restore saved) else ())
  val result=Exn.capture(fn()=>ci_load true NONE data v2c_second)()
  val stats=D.test_checked_identity_last()
  val _=D.test_checked_identity_probe (fn _=>())
  val stopped=case result of
      Exn.Exn(D.CodecFailure(D.Unauthorized _))=>true | _=>false
  val same=not namespace orelse (PolyML.pointerEq(saved,Context.snapshot())
    andalso serial=Context.mutation_serial())
  val pure=D.fact_identity (#target data) "p"=
    SOME(#2(hd(#expected data)))
in !fired andalso stopped andalso same andalso ci_clean stats andalso pure end
val _=check
  "compact identity: final context and namespace fences reject before publish"
  (ci_fence false andalso ci_fence true)
val _=check
  "compact identity: stamped public transfer and pure save survive restore"
  (let
    val data=ci_saved()
    val source= #source data
    val state=v2c_fold source
      [v2c_obs source (D.Saved "p") arithmeticTheory.ADD1 ["first"]
         ["p","alias"] "first-origin",
       v2c_obs source (D.Saved "p") arithmeticTheory.ADD1 ["second"]
         ["p","alias"] "second-origin"]
    val wire=PublicD.encode_snapshot v2c_first state
    val (owners,_)=v2c_unpack wire
    (* Distinct documents require a real inverse-map key comparison before
       stamp provenance lookup, even with reflexive identity comparisons. *)
    val stamped=v2c_outer owners [(0,0,0,1),(0,1,0,2)]
    val input:cmf_case={wire=stamped,source= #source data,
      target= #target data,expected= #expected data}
    val (stored,stats)=ci_load true NONE input v2c_second
    val state=D.snapshot_projection stored
    val view=valOf(D.projection_view (#target data) state)
    val key= #identity(hd(D.view_documents view))
    val bytes=D.identity_text key
    val encoded=PublicD.encode_retained stored
    val cut=Exn.capture(fn()=>D.test_checked_identity_stamp_budget
      (fn()=>ci_load true NONE input v2c_second))()
    val validation=Exn.capture(fn()=>D.test_checked_identity_owner_budget
      (fn()=>ci_load true NONE input v2c_second))()
    fun repeat 0=true | repeat n=D.identity_text key=bytes andalso
      D.identity_size key=size bytes andalso
      D.identity_compare(key,D.test_checked_identity_key bytes)=EQUAL andalso
      PublicD.encode_retained stored=encoded andalso repeat(n-1)
    val _=Context.restore(Context.snapshot())
    val valid= #chosen stats=1 andalso
      not(null(D.test_v2_stamps stored)) andalso
      ci_resource "comparison work" cut andalso
      ci_resource "index work" validation andalso repeat 8 andalso
      not(Option.isSome(D.projection_view (#target data) state))
    fun cause (Exn.Exn error)=General.exnMessage error
      | cause (Exn.Res _)="returned"
  in if valid then true else
    (print("identity transfer: stamp=" ^ cause cut ^ "; validation=" ^
      cause validation ^ "; repeated=" ^ Bool.toString(repeat 8) ^ "\n");
     false)
  end)

(* Binding/document grammar tags cannot be origin tags. Use exact schema and
   witness controls, without changing the fixture authority's policy. *)
val _=check
  "compact identity: exact structured control collisions deduplicate eagerly"
  (let
    val facts=[("p",TRUTH)]
    fun context schema=D.context {environment=Context.snapshot(),
      compatibility="identity-control",schema=schema,facts=facts}
    val temporary=context "temporary"
    val binding=valOf(D.fact_identity temporary "p")
    val source=context binding
    val state=v2c_fold source
      [v2c_obs source (D.Saved "p") TRUTH ["f"] ["p"] "control-key"]
    val wire=PublicD.encode_snapshot v2c_first state
    fun data () : cmf_case={wire=wire,source=source,target=context binding,
      expected=[("p",binding)]}
    val checked=data()
    val (actual,stats)=ci_load true NONE checked v2c_second
    val (ordinary,_)=ci_load false NONE (data()) v2c_second
    val saved_collision= #chosen stats=1 andalso ci_cold checked andalso
      cmf_same_bytes actual ordinary andalso
      PublicD.encode_retained actual=wire andalso
      D.test_checked_identity_size_parity (fn _=>SOME "first") state
    val raw_source=ci_raw_context()
    val document=D.document_identity raw_source {subject=D.Anonymous,
      goal=dest_thm TRUTH,features=["f"]}
    val recipe:v2c_recipe={descriptors=[("v2-compat-source",v2c_schema,
        SOME document)],types= #types v2c_raw,terms= #terms v2c_raw,
      goals= #goals v2c_raw,bindings= #bindings v2c_raw,
      documents= #documents v2c_raw,rows= #rows v2c_raw}
    val raw_wire=v2c_raw_wire recipe
    fun raw_data () : cmf_case={wire=raw_wire,source=raw_source,
      target=ci_raw_context(),expected=[]}
    val (raw,used)=ci_load true NONE (raw_data()) v2c_second
    val (raw_old,_)=ci_load false NONE (raw_data()) v2c_second
    val raw_state=v2c_fold raw_source
      [v2c_obs raw_source D.Anonymous TRUTH ["f"] [] "v2 raw"]
  in saved_collision andalso #chosen used=1 andalso cmf_active raw=0 andalso
    cmf_same_bytes raw raw_old andalso PublicD.encode_retained raw=raw_wire
    andalso D.test_checked_identity_size_parity (fn _=>SOME document) raw_state
  end)
val _=check
  "text identity: keys emit once, expanded admission and closed views stay pure"
  (let
    val data=ci_saved()
    val count=ref 0
    val closed=ref false
    val _=D.test_checked_identity_probe(fn event=>
      if event="emitted" then count:= !count+1
      else if event="materializer-closed" then closed:=true else ())
    val (stored,_)=ci_load true NONE data v2c_second
    val emitted= !count
    val state=D.snapshot_projection stored
    val view=valOf(D.projection_view (#target data) state)
    val keys=ci_keys view
    val wire=PublicD.encode_retained stored
    fun pure ()=List.all(fn key=>
      D.identity_compare(key,D.test_checked_identity_key
        (D.identity_text key))=EQUAL) keys andalso
      PublicD.encode_retained stored=wire
    val clean=pure() andalso pure() andalso !count=emitted
    val _=D.test_checked_identity_probe(fn _=>())
    val denied=ci_saved()
    val result=Exn.capture(fn()=>D.test_checked_identity_fill_output
      (fn()=>ci_load true NONE denied v2c_second))()
    val balanced=ci_clean(D.test_checked_identity_last())
    val retry= #1(ci_load true NONE denied v2c_second)
  in emitted=3 andalso !closed andalso clean andalso balanced andalso
    ci_resource "expanded bytes" result andalso
    cmf_same_bytes retry stored
  end)

val _=check "compact close: queued clear IRQ refunds once and public retry is clean"
  (let
    val data=ci_saved()
    val baseline= #1(ci_load true NONE (ci_saved()) v2c_second)
    val queued=ref false
    val _=D.test_checked_identity_probe(fn event=>
      if event="materializer-cleared" andalso not(!queued) then
        (queued:=true;Thread.interrupt(Thread.self())) else ())
    val stopped=Exn.capture(fn()=>
      Thread_Attributes.with_attributes Thread_Attributes.private_interrupts
        (fn _=>ci_load true NONE data v2c_second))()
    val stats=D.test_checked_identity_last()
    val _=D.test_checked_identity_probe(fn _=>())
    val interrupted=case stopped of Exn.Exn Interrupt=>true
      | Exn.Exn error=>Exn.reraise error | Exn.Res _=>false
    val cold=List.all(fn(name,_)=>
      D.test_match_state (#target data) name="available") (#expected data)
    val retry= #1(ci_load true NONE data v2c_second)
  in !queued andalso interrupted andalso ci_clean stats andalso cold
    andalso cmf_same_bytes retry baseline end)


(* The private flag selects the production helper, while the disabled mode
   uses the unchanged ordinary fold on the same checked identities. *)
fun si_load enabled room data authority = D.test_source_index_mode enabled room
  (fn()=> #1(ci_load true NONE data authority))
fun si_clean (stats:D.source_index_stats) =
  not(null(#cleanups stats)) andalso
  List.all (fn(a,b)=>a=b) (#cleanups stats)
fun si_data () : cmf_case = let
  val facts=[("p",arithmeticTheory.ADD1),("alias",arithmeticTheory.ADD1),
             ("q",arithmeticTheory.ADD1)]
  fun context ()=D.context {environment=Context.snapshot(),
    compatibility="source-index",schema="source-index",facts=facts}
  val source=context()
  fun observation subject features dependencies origin =
    v2c_obs source (D.Saved subject) arithmeticTheory.ADD1 features
      dependencies origin
  val state=v2c_fold source
    [observation "p" ["first"] ["p","alias"] "a",
     observation "p" ["first"] ["p","alias"] "z",
     observation "p" ["first"] ["p"] "other-premises",
     observation "q" ["second"] ["q","p"] "other-document"]
  val wire=PublicD.encode_snapshot v2c_first state
  val (owners,_)=v2c_unpack wire
  val stamped=v2c_outer owners [(0,0,0,1),(0,1,0,2),(0,2,0,3)]
in {wire=stamped,source=source,target=context(),expected=[]} end
val _=check
  "source index: checked ordered rows preserve exact maps and public stamps"
  (let
    val data=si_data()
    val (actual,used)=si_load true NONE data v2c_second
    val (ordinary,old)=si_load false NONE data v2c_second
    val keys=D.test_source_index_values actual
    val expected=D.test_source_index_values ordinary
    val (_,folded)=ci_load false NONE data v2c_second
  in #attempts used=1 andalso #admitted used=1 andalso si_clean used
    andalso #attempts old=0 andalso keys=expected andalso
    length(hd keys)=3 andalso cmf_same_bytes actual ordinary andalso
    length(D.test_v2_stamps actual)=3 andalso
    #chosen folded=0
  end)
val _=check
  "source index: initial scratch denial falls back before pair effects"
  (let
    val data=si_data()
    val events=ref 0
    val _=D.test_source_index_probe(fn _=>events:= !events+1)
    val (actual,denied)=si_load true (SOME 0) data v2c_second
    val _=D.test_source_index_probe(fn _=>())
    val (ordinary,_)=si_load false NONE data v2c_second
  in #attempts denied=1 andalso #admitted denied=0 andalso si_clean denied
    andalso !events=0 andalso cmf_same_bytes actual ordinary andalso
    D.test_source_index_values actual=D.test_source_index_values ordinary
  end)
val _=check
  "source index: filtered rows and generic alias owners keep exact semantics"
  (let
    val data=si_data()
    val (inactive,used)=si_load true NONE data NONE
    val (ordinary,_)=si_load false NONE data NONE
    val partial_target=D.context {environment=Context.snapshot(),
      compatibility="source-index",schema="source-index",
      facts=[("p",arithmeticTheory.ADD1),("q",arithmeticTheory.ADD1)]}
    val partial_data:cmf_case={source= #source data,target=partial_target,
      wire= #wire data,expected=[]}
    val (partial,partial_stats)=si_load true NONE partial_data v2c_second
    val (partial_old,_)=si_load false NONE partial_data v2c_second
    val (generic,old)=D.test_source_index_mode true NONE
      (fn()=> #1(ci_load false NONE data v2c_second))
    val alias_target=D.context {environment=Context.snapshot(),
      compatibility="source-index-other",schema="source-index",
      facts=[("p",arithmeticTheory.ADD1),("alias",arithmeticTheory.ADD1),
             ("q",arithmeticTheory.ADD1)]}
    val alias_data:cmf_case={source= #source data,target=alias_target,
      wire= #wire data,expected=[]}
    val (aliases,alias_stats)=si_load true NONE alias_data v2c_second
    val (alias_old,_)=si_load false NONE alias_data v2c_second
  in #attempts used=1 andalso #admitted used=1 andalso si_clean used
    andalso D.test_source_index_values inactive=[[]] andalso
    D.snapshot_inactive_count inactive=3 andalso
    cmf_same_bytes inactive ordinary andalso #attempts old=0 andalso
    #admitted partial_stats=1 andalso si_clean partial_stats andalso
    length(hd(D.test_source_index_values partial))=2 andalso
    D.snapshot_inactive_count partial=1 andalso
    cmf_same_bytes partial partial_old andalso
    D.test_source_index_values partial=D.test_source_index_values partial_old
    andalso
    #attempts alias_stats=0 andalso cmf_same_bytes aliases alias_old andalso
    D.test_source_index_values aliases=D.test_source_index_values alias_old
    andalso cmf_same_bytes generic
      (#1(si_load false NONE data v2c_second))
  end)
fun si_fault event kind = let
  val data=si_data()
  val (ordinary,_)=si_load false NONE data v2c_second
  val fired=ref false
  val _=D.test_source_index_probe(fn at=>
    if at=event andalso not(!fired) then (fired:=true;
      if kind=0 then raise Fail "source index fault"
      else if kind=1 then raise Interrupt
      else Thread.interrupt(Thread.self())) else ())
  val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
    Thread_Attributes.private_interrupts
    (fn _=>si_load true NONE data v2c_second))()
  val stats=D.test_source_index_last()
  val _=D.test_source_index_probe(fn _=>())
  val stopped=case result of
      Exn.Exn(D.CodecFailure(D.Malformed "source index fault"))=>kind=0
    | Exn.Exn Interrupt=>kind<>0 | _=>false
  val (retry,used)=si_load true NONE data v2c_second
in !fired andalso stopped andalso #attempts stats=1 andalso
  #admitted stats=1 andalso si_clean stats andalso #admitted used=1 andalso
  si_clean used andalso cmf_same_bytes retry ordinary andalso
  D.test_source_index_values retry=D.test_source_index_values ordinary end
val _=check
  "source index: owned faults and queued IRQs unwind once and retry cleanly"
  (List.all (fn event=>List.all(si_fault event) [0,1,2])
    ["begin","pair","pairs","frozen"])

val _=check "neutral type collection preserves walk, order, fees and IRQ retry"
  (D.test_neutral_type_nodes (#wire v2_collision_result))
val _=check "checked factory refund is exact and idempotent across queued IRQ"
  (D.test_checked_factory_refund())

val _=check "checked ranks: exact bytes include ties, prefixes and controls"
  (let
    val prefix=String.implode(List.tabulate(8193,fn _=> #"a"))
    val values=["","a","a\000","a","ab","abc","\255","\000",
      prefix^"b",prefix,prefix^"a",prefix^"b","Aa","BB",v2c_collision]
  in List.all D.test_checked_rank_order
    [[],["same"],["same","same"],values,rev values] end)
val _=check "checked ranks: strict derivation cap unwinds without fallback"
  (let
    val data=ci_saved()
    val baseline= #1(ci_load false NONE (ci_saved()) v2c_second)
    val stopped=Exn.capture(fn()=>D.test_checked_rank_budget
      (fn()=>ci_load true NONE data v2c_second))()
    val stats=D.test_checked_identity_last()
    val retry= #1(ci_load true NONE data v2c_second)
  in ci_resource "index work" stopped andalso #chosen stats=1 andalso
    ci_clean stats andalso cmf_same_bytes retry baseline end)
val _=check "checked ranks: optional denial precedes all derivation effects"
  (let
    val entered=ref false
    val _=D.test_checked_identity_probe(fn event=>
      if event="ranks-before" then entered:=true else ())
    val (actual,stats)=ci_load true (SOME 0) (ci_saved()) v2c_second
    val _=D.test_checked_identity_probe(fn _=>())
    val expected= #1(ci_load false NONE (ci_saved()) v2c_second)
  in not(!entered) andalso #chosen stats=0 andalso
    cmf_same_bytes actual expected end)

val _=check "checked ranks: same-owner exact order charges steps without rescans"
  (let
    val data=ci_saved()
    val (stored,_)=ci_load true NONE data v2c_second
    val keys=ci_keys(valOf(D.projection_view (#target data)
      (D.snapshot_projection stored)))
    val (exact,steps,bytes)=D.test_checked_rank_debit(fn()=>
      List.all(fn a=>List.all(fn b=>D.identity_compare(a,b)=
        String.compare(D.identity_text a,D.identity_text b)) keys) keys)
    val key=hd keys
    val text=String.implode(String.explode(D.identity_text key))
    val (mixed,mixed_steps,mixed_bytes)=D.test_checked_rank_debit(fn()=>
      D.identity_compare(key,D.test_checked_identity_key text))
  in exact andalso steps>0 andalso bytes=0 andalso mixed=EQUAL andalso
    mixed_steps=1 andalso mixed_bytes=size text end)

fun ci_rank_guard cut reason = let
  val data=ci_saved()
  val baseline= #1(ci_load false NONE (ci_saved()) v2c_second)
  val stopped=Exn.capture(fn()=>D.test_checked_rank_guard cut
    (fn()=>ci_load true NONE data v2c_second))()
  val stats=D.test_checked_identity_last()
  val cold=ci_cold data
  val retry= #1(ci_load true NONE data v2c_second)
in ci_resource reason stopped andalso #chosen stats=1 andalso
  ci_clean stats andalso cold andalso cmf_same_bytes retry baseline end
val _=check "checked ranks: comparison work abort refunds and retries exactly"
  (ci_rank_guard 2 "comparison work")
val _=check "checked ranks: comparison scan abort refunds and retries exactly"
  (ci_rank_guard 3 "comparison scan")

val _=check
  "prechecked recipes preserve semantics and fuel; canonical replay fails closed"
  (D.test_prechecked_layout())

fun world_case mode = let
  val data=ci_saved()
  val other=ci_saved()
in D.test_world_guard (#target data) (#target other) mode end
val _=check "world fence: shared entry obtains context only from capability"
  (D.test_world_guard (v2c_context "world owner")
    (v2c_context "other owner") 0)
val _=check "world fence: restoring identical snapshot invalidates serial"
  (world_case 1)
val _=check "world fence: dirty namespace rejects without publication"
  (world_case 2)
val _=check "world fence: namespace write invalidates captured generation"
  (world_case 3)
val _=check "world fence: pending command rejects; committed fence is usable"
  (world_case 4)
val _=check "world fence: authority requires live capture independently"
  (world_case 5)
val _=check "world fence: unavailable capture retains independent fallback"
  (world_case 6)
val _=check "world fence: namespace check propagates Interrupt"
  (world_case 7)
val _=check "world fence: shared checks deduplicate; standalone guards remain"
  (D.test_world_certificates (v2c_context "world certificates") symbol_inner)

val _=check "world fence: pending extension rejects dirty or unavailable"
  (Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val saved=valOf(hhAuthority.capture_namespace_fence ())
      val _=hhAuthority.fixture_begin ()
      val outcome=Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => let
          val pending=valOf(hhAuthority.capture_namespace_fence ())
          val fences=[saved,pending]
          fun accepted ()=List.all hhAuthority.namespace_fence_extendable
            fences
          fun rejected ()=List.all
            (not o hhAuthority.namespace_fence_extendable) fences
          val clean=accepted ()
          val _=hhAuthority.fixture_dirty true
          val dirty=rejected ()
          val _=hhAuthority.fixture_dirty false
          val _=hhAuthority.fixture_available false
          val unavailable=rejected ()
          val _=hhAuthority.fixture_available true
        in clean andalso dirty andalso unavailable andalso accepted ()
        end)) ()
      val _=hhAuthority.fixture_available true
      val _=hhAuthority.fixture_dirty false
      val _=hhAuthority.fixture_commit ()
    in Exn.release outcome end))

val _=check "goal planner: exact75ae owned and wire callback traces"
  (D.test_planner_trace (#wire v2_collision_result))
val _=check "goal planner: canonical byte and work caps keep exact failure order"
  (D.test_planner_limits ())
val _=check "goal planner: callback IRQ cuts preserve wire retry and ownership"
  (D.test_planner_interrupts (#wire v2_collision_result))
val _=check "goal planner: fixed prefix edges preserve canonical control bytes"
  (D.test_planner_prefixes ())

val _=check "goal allocation: exact ecb length/plan traces and format edges"
  (D.test_ecb_planner_trace (#wire v2_collision_result))
val _=check "goal allocation: exact ecb output/work/scratch/eviction failures"
  (D.test_ecb_planner_limits ())
val _=check "goal allocation: exact ecb IRQ cleanup and retry in both modes"
  (D.test_ecb_planner_interrupts (#wire v2_collision_result))

val _=check "cell hints: heterogeneous positional overlap matches old values/debits"
  (D.test_cell_hint_sequences ())
val _=check "cell hints: aliases, growth and exact room denial keep authority"
  (D.test_cell_hint_growth ())
val _=check "cell hints: uniform promotion, no hit writes and Closed hooks"
  (D.test_cell_hint_guards ())
val _=check "cell hints: quota and IRQ cuts unwind cleanly and retry exactly"
  (D.test_cell_hint_faults ())
val _=check "cell hints: partial key/cell publication remains an exact hint"
  (D.test_cell_hint_atomic ())


(* Three aliases amortize the required fixed owner metadata. The two-alias
   fixture legitimately fails retained-size dominance and remains eager. *)
fun pi_saved () : cmf_case = let
  val facts=map(fn name=>(name,arithmeticTheory.ADD1)) ["p","alias","other"]
  fun context ()=D.context {environment=Context.snapshot(),
    compatibility="compact-identity",schema="compact-features",facts=facts}
  val source=context()
  fun observation origin=v2c_obs source (D.Saved "p") arithmeticTheory.ADD1
    ["",v2c_collision,"a\000","long-feature"] ["p","alias","other"] origin
  val state=v2c_fold source [observation "z",observation "a"]
  val wire=PublicD.encode_snapshot v2c_first state
  val expected=map(fn(name,_)=>
    (name,valOf(D.fact_identity source name))) facts
in {source=source,target=context(),wire=wire,expected=expected} end
val _=check "packed programs: every constructor, exact bytes/ranks/logical size"
  (D.test_packed_programs (#wire v2_constructor_result))
val _=check "packed programs: framed controls and duplicate raw features"
  (D.test_packed_programs (#wire v2_collision_result))

val _=check "packed owner: admission, eager denial and closed pure keys agree"
  (let
    val data=pi_saved()
    val events=ref ([]:string list)
    val _=D.test_checked_identity_probe(fn event=>events:=event:: !events)
    val actual= #1(ci_load true NONE data v2c_second)
    val _=D.test_checked_identity_probe(fn _=>())
    val packed=List.exists(fn event=>event="packed-enabled") (!events)
    val eager= #1(D.test_packed_mode false
      (fn()=>ci_load true NONE (pi_saved()) v2c_second))
    val tiny_events=ref ([]:string list)
    val _=D.test_checked_identity_probe
      (fn event=>tiny_events:=event:: !tiny_events)
    val tiny=ci_load true NONE (cmf_simple()) v2c_second
    val _=D.test_checked_identity_probe(fn _=>())
    val denied=not(List.exists(fn event=>event="packed-enabled")
      (!tiny_events))
    val same=cmf_same_bytes actual eager
    val cold=ci_cold data
    val good=packed andalso denied andalso #chosen(#2 tiny)=1 andalso
      same andalso cold
  in if good then true else
    (print("packed admission: selected="^Bool.toString packed^
      " tiny-denied="^Bool.toString denied^" tiny-chosen="^
      Int.toString(#chosen(#2 tiny))^" parity="^Bool.toString same^
      " cold="^Bool.toString cold^"\n");false) end)
fun pi_fault event kind = let
  val data=pi_saved()
  val baseline= #1(D.test_packed_mode false
    (fn()=>ci_load true NONE (pi_saved()) v2c_second))
  val fired=ref false
  val _=D.test_checked_identity_probe(fn at=>
    if at=event andalso not(!fired) then (fired:=true;
      if kind=0 then raise Fail "packed fault"
      else if kind=1 then raise Interrupt
      else Thread.interrupt(Thread.self())) else ())
  val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
    Thread_Attributes.private_interrupts
    (fn _=>ci_load true NONE data v2c_second))()
  val stats=D.test_checked_identity_last()
  val _=D.test_checked_identity_probe(fn _=>())
  val cause=case result of
      Exn.Exn(D.CodecFailure(D.Malformed "packed fault"))=>kind=0
    | Exn.Exn Interrupt=>kind<>0 | _=>false
  val cold=ci_cold data
  val retry= #1(ci_load true NONE data v2c_second)
  val good= !fired andalso cause andalso cold andalso
    #chosen stats=1 andalso ci_clean stats andalso
    cmf_same_bytes retry baseline
in if good then true else
  (print("packed fault: "^event^" kind="^Int.toString kind^
    " fired="^Bool.toString(!fired)^" cause="^Bool.toString cause^
    " clean="^Bool.toString(ci_clean stats)^"\n");false) end
val _=check "packed owner: compiler/seal faults and IRQs refund and retry"
  (List.all(fn event=>List.all(pi_fault event) [0,1,2])
    ["packed-word","packed-copy-before","packed-copy-after",
     "packed-directory-before","packed-directory-after",
     "packed-facts-before","packed-facts-after",
     "packed-quota-before","packed-quota-after"])
val _=check "packed owner: independent sealed workspace keeps exact capacity"
  (D.test_packed_workspace())

val _=check "packed attachment: public indexed counts/ranks avoid text rendering"
  (let
    val data=pi_saved()
    val packed=ref false
    val _=D.test_checked_identity_probe(fn event=>
      if event="packed-enabled" then packed:=true else ())
    val actual=D.snapshot_projection(#1(ci_load true NONE data v2c_second))
    val _=D.test_checked_identity_probe(fn _=>())
    val facts=map(fn name=>(name,arithmeticTheory.ADD1))
      ["p","alias","other"]
    val fs=Lib.mk_set(map aiLib.hash_string
      (mlFeature.sfea_of_goal true (dest_thm arithmeticTheory.ADD1)))
    val rows=[("p",Listsort.sort Int.compare fs)]
    val library=hhNBData.make {context= #target data,rows=rows,
      facts=facts,definitions=map #1 facts}
    fun observation origin=v2c_obs (#target data) (D.Saved "p")
      arithmeticTheory.ADD1 ["",v2c_collision,"a\000","long-feature"]
      ["p","alias","other"] origin
    val ordinary=v2c_fold (#target data) [observation "z",observation "a"]
    val oracle=hhNBData.attach library ordinary
    val replay=hhNB.attach (hhNBData.baseline library)
      {documents=D.document_entries ordinary,
       observations=D.observation_entries ordinary}
    val forced=ref 0
    val _=D.test_checked_identity_probe(fn event=>
      if event="packed-text" then
        (forced:= !forced+1;raise Fail "indexed attachment rendered") else ())
    val result=Exn.capture (hhNBData.attach library) actual
    val _=D.test_checked_identity_probe(fn _=>())
    val model=Exn.release result
    val names=hhNB.names(hhNBData.baseline library)
    val all=Lib.mk_set(fs @ map aiLib.hash_string
      ["",v2c_collision,"a\000","long-feature"])
    fun counts other=hhNB.population model=hhNB.population other andalso
      List.all(fn name=>hhNB.counts model name=hhNB.counts other name) names andalso
      List.all(fn f=>hhNB.document_frequency model f=
        hhNB.document_frequency other f) all
    val queries=[[],map(fn f=>(f,1.0)) all,[(987654,1.0)]]
    fun rank other q=hhNB.rank other
      {pool=names,goal_features=q,n=length names}
  in !packed andalso !forced=0 andalso counts oracle andalso counts replay
    andalso List.all(fn q=>rank model q=rank oracle q andalso
      rank model q=rank replay q) queries end)
val _=check "packed controller: exact early bound and fault/IRQ unwind"
  (D.test_packed_controller())

fun np_case mode = D.test_neutral_sharing
  (v2c_context ("neutral sharing "^Int.toString mode)) symbol_inner mode
val _=check "neutral proofs: repeated exact goal shares completed certificate"
  (np_case 0)
val _=check "neutral proofs: descriptor replacement and property stay exact"
  (np_case 1)
val _=check "neutral proofs: real optional denial keeps old kernel admissible"
  (np_case 2)
val _=check "neutral proofs: required pressure clears/refunds both arrays"
  (np_case 3)
val _=check "neutral proofs: admission eviction never revives released storage"
  (np_case 4)
val _=check "neutral proofs: cached goal retains mutation/restore fence"
  (np_case 5)
val _=check "neutral proofs: allocation IRQ refunds and retries"
  (np_case 6)
val _=check "neutral proofs: allocation exception refunds and retries"
  (np_case 7)
val _=check "neutral proofs: absent parent cache retains ordinary kernel"
  (np_case 8)
val _=check "neutral proofs: hit equality retains scan/step budgets and IRQ"
  (np_case 9)
val _=check "neutral proofs: public alias restore matches unshared counts/bytes"
  (let
    fun load ()= #1(ci_load true NONE (pi_saved()) v2c_second)
    val (shared,hits,_)=D.test_neutral_mode true load
    val (ordinary,_,_)=D.test_neutral_mode false load
  in hits>0 andalso cmf_same_bytes shared ordinary andalso
    PublicD.encode_retained shared=PublicD.encode_retained ordinary end)
val _=check "scalar goal: old constructor bytes and full debit traces agree"
  (D.test_scalar_goal_traces())
val _=check "scalar goal: validation omits decimal fields and preserves caches"
  (D.test_scalar_goal_fields())
val _=check "scalar goal: no-render and renderer record identical packed words"
  (D.test_scalar_goal_programs())
val _=check "scalar goal: exact output/work/scratch guards and optional denial"
  (D.test_scalar_goal_limits())
val _=check "scalar goal: IRQ cuts preserve trace, ownership and exact retry"
  (D.test_scalar_goal_interrupts())
val _ = check "Native goal framing saturates only at original output check"
  (D.test_scalar_goal_saturation())
val _ = check "Native goal framing preserves later child error and every IRQ"
  (D.test_scalar_goal_later_error())


val _=check "stream goal: exact old packed bytes and semantic debit trace"
  (D.test_stream_goal_parity())
val _=check "stream goal: real pressure evicts headers and keeps old planner"
  (D.test_stream_goal_fallback())
val _=check "stream goal: work/IRQ cuts keep old exception and debit order"
  (D.test_stream_goal_limits())
val _=check "stream goal: exact retired header fee preserves tight row admission"
  (D.test_stream_goal_room())
val _=check "stream goal: optional fixed controller denial preserves old planner"
  (D.test_stream_goal_fixed())
val _=check "stream goal: registry retirement is O(1), checked and retryable"
  (D.test_stream_goal_registry())
val _=check "stream goal: early preflight faults and IRQs release optional fees"
  (D.test_stream_goal_early (#wire v2_constructor_result))
val _=check "stream goal: filled/validated faults and IRQs refund then retry"
  (List.all(fn event=>List.all(pi_fault event) [0,1,2])
    ["stream-before","stream-filled","stream-validated"])


val _=check "type IDs: canonical, synthetic and invalid outcomes match"
  (D.test_type_ids_semantics())
val _=check "type IDs: proof lookup charges actual work with strict limits"
  (D.test_type_ids_work())
val _=check "type IDs: custom hooks retain exact trace, IRQ and retry"
  (D.test_type_ids_hooks())
val _=check "type IDs: unfolded scope node/depth limits remain strict"
  (D.test_type_ids_limits())


val _=check "arity proofs: exact descriptor/type reuse charges lookup"
  (D.test_arity_proof_reuse())
val _=check "arity proofs: foreign same-name arity mismatches stay rejected"
  (D.test_arity_proof_foreign())
val _=check "arity proofs: denial, eviction, close and retry own exact refunds"
  (D.test_arity_proof_lifecycle())
val _=check "arity proofs: custom hooks keep old misses and IRQ retry"
  (D.test_arity_proof_hooks())


val _=check "scope proofs: closed sharing, environments and open Bound checks"
  (D.test_scope_proofs_semantics())
val _=check "scope proofs: exact slot collisions and denial use old semantics"
  (D.test_scope_proofs_collision())
val _=check "scope proofs: successful reuse lowers actual expansion work"
  (D.test_scope_proofs_work())
val _=check "scope proofs: custom hooks keep old trace and IRQ retry"
  (D.test_scope_proofs_hooks())
val _=check "scope proofs: expanded-node and depth failure frontiers remain"
  (D.test_scope_proofs_limits())
val _=check "scope proofs: exact admission, faults and queued IRQ refund"
  (D.test_scope_proofs_allocation())
val _=check "scope proofs: existing owner evicts, disables and closes hints"
  (D.test_scope_proofs_owner (v2c_context "scope owner") symbol_inner)
val _=check "scope proofs: larger collisions replace, ties retain and reuse"
  (D.test_scope_proofs_replacement())
val _=check "scope proofs: interrupted publication is atomic and retryable"
  (D.test_scope_proofs_publication())


val _=check "dense scopes: exact global IDs, sharing and work match"
  (D.test_dense_scope_semantics())
val _=check "dense scopes: exact fee, denial fallback and allocation unwind"
  (D.test_dense_scope_admission())
val _=check "dense scopes: custom hooks and logical cap frontiers remain"
  (D.test_dense_scope_guards())
val _=check "dense scopes: height/count publication faults and IRQ are atomic"
  (D.test_dense_scope_publication())
val _=check "dense scopes: existing owner evicts and permanently disables"
  (D.test_dense_scope_owner (v2c_context "dense owner") symbol_inner)


val _=check "compact scopes: unchanged fee buys native fourfold capacity"
  (D.test_compact_scope_capacity())
val _=check "compact scopes: exact colliding IDs preserve proofs and work"
  (D.test_compact_scope_work())
val _=check "compact scopes: partial and queued commits stay atomic"
  (D.test_compact_scope_publication())
val _=check "compact scopes: detached storage refunds and literal retry"
  (D.test_compact_scope_lifecycle())


val _=check "count rows: structural freeze guard and exact values"
  (D.test_count_frequency_shapes())
val _=check "count rows: sparse updates, zero tombstones and negatives"
  (D.test_count_frequency_updates())
val _=check "count rows: ordered reentrant folds retry after interruption"
  (D.test_count_frequency_folds())
val _=check "count rows: every update debit IRQ preserves old snapshots"
  (D.test_count_frequency_interrupts())
val _=check "count rows: exact update work boundary matches ordinary trees"
  (D.test_count_frequency_quota())
val cf_ctx=v2c_context "v2-compat-target"
val cf_features=List.tabulate(80,fn i=>"count-frequency-"^Int.toString i)
val cf_first=v2c_obs cf_ctx D.Anonymous v2c_truth cf_features ["a"] "first"
val cf_second=v2c_obs cf_ctx D.Anonymous v2c_truth
  ("count-frequency-new"::tl cf_features) ["a"] "second"
val cf_tree=v2c_add cf_first (D.empty cf_ctx)
val cf_wire=PublicD.encode_snapshot v2c_first cf_tree
val cf_flat=PublicD.snapshot_projection(PublicD.decode_snapshot
  {context=cf_ctx,authority=v2c_second}cf_wire)
val cf_tree_next=v2c_add cf_second cf_tree
val cf_flat_next=v2c_add cf_second cf_flat
val cf_foreign=v2c_context "count-frequency-foreign"
val cf_tree_inactive= #state(D.recontext cf_foreign cf_tree_next)
val cf_flat_inactive= #state(D.recontext cf_foreign cf_flat_next)
val cf_tree_again= #state(D.recontext cf_ctx cf_tree_inactive)
val cf_flat_again= #state(D.recontext cf_ctx cf_flat_inactive)
val cf_round=PublicD.snapshot_projection(PublicD.decode_snapshot
  {context=cf_ctx,authority=v2c_second}
  (PublicD.encode_snapshot v2c_first cf_flat_next))
fun cf_rank state=let
  val model=hhNB.attach_count_rows v2c_baseline
    {documents=D.document_entries state,
     observations=D.observation_entries state,counts=D.count_rows state}
in hhNB.rank model {pool=["a","b"],
  goal_features=[(hash_string "count-frequency-1",1.0)],n=2}end
val _=check "count rows: public update, recontext, snapshot and NB parity"
  (D.test_count_frequency_state_shapes cf_tree=(1,0) andalso
   D.test_count_frequency_state_shapes cf_flat=(0,1) andalso
   D.test_count_frequency_state_shapes cf_flat_next=(0,1) andalso
   v2c_same_state cf_flat cf_tree andalso
   v2c_same_state cf_flat_next cf_tree_next andalso
   v2c_same_state cf_flat (D.snapshot_projection
     (PublicD.decode_snapshot {context=cf_ctx,authority=v2c_second}cf_wire))
   andalso v2c_same_state cf_flat_inactive cf_tree_inactive andalso
   #active(D.usage cf_flat_inactive)=0 andalso
   v2c_same_state cf_flat_again cf_tree_again andalso
   v2c_same_state cf_round cf_tree_next andalso
   v2c_same_state (v2c_add cf_second cf_flat_next) cf_tree_next andalso
   cf_rank cf_flat_next=cf_rank cf_tree_next)


val _=check "no-hint: ordinary values/refunds and no empty publication"
  (D.test_nohint_ordinary())
val _=check "no-hint: callback current ownership and growth reclamation"
  (D.test_nohint_callbacks())
val _=check "no-hint: every work/IRQ cut matches literal old loop and retries"
  (D.test_nohint_faults())
val _=check "no-hint: queued IRQ completes masked updates and refunds"
  (D.test_nohint_queued())

(* The legacy Uniform helper intentionally selects that implementation;
   explicitly select Batch inside it for the identical checked inputs. *)
fun cb_uniform_parity mixed = let
  val data=ci_uniform mixed
  fun load ()= #1(ci_load true NONE data v2c_second)
  val(expected,oldstats)=D.test_uniform_mode true load
  val((answer,_,admitted,clean),stats)=D.test_uniform_mode true
    (fn()=>D.test_count_batches_mode true ~1 load)
  val actual=Exn.release answer
  fun update stored=let
    val state=D.snapshot_projection stored
    val observation=v2c_obs (#target data) D.Anonymous v2c_truth
      ["after-return"] ["a","alias"] "after-return"
  in D.add {epoch=D.epoch state,observation=observation}state end
  val next=update actual val prior=update expected
  val repeated=v2c_obs (#target data) D.Anonymous v2c_truth
    ["x","y"] ["a"] "first"
  val duplicate=D.add {epoch=D.epoch(#state next),observation=repeated}
    (#state next)
  val same=cmf_same_bytes actual expected
  val updates=v2c_same_state (#state next)(#state prior)
  val duplicates=case #outcome duplicate of D.Duplicate=>
      v2c_same_state (#state duplicate)(#state next) | _=>false
  val oldroute= #created oldstats>0 andalso
    (if mixed then #promoted oldstats>0 else #promoted oldstats=0)
  val newroute=admitted>0 andalso #created stats=0 andalso #promoted stats=0
  val _=print("BATCH_UNIFORM mixed="^Bool.toString mixed^
    " admitted="^Int.toString admitted^" created="^
    Int.toString(#created stats)^" promoted="^Int.toString(#promoted stats)^
    " old_created="^Int.toString(#created oldstats)^" old_promoted="^
    Int.toString(#promoted oldstats)^" state="^Bool.toString same^
    " updates="^Bool.toString updates^" duplicate="^Bool.toString duplicates^
    " clean="^Bool.toString clean^"\n")
in oldroute andalso newroute andalso clean andalso same andalso
  updates andalso duplicates end
val cb_ctx=v2c_context "count-batch-current"
val cb_fs=List.tabulate(48,fn i=>"count-batch-"^Int.toString i)
val cb_first=v2c_obs cb_ctx D.Anonymous v2c_truth cb_fs ["a"] "first"
val cb_origin=v2c_obs cb_ctx D.Anonymous v2c_truth cb_fs ["a"] "origin"
val cb_more=v2c_obs cb_ctx D.Anonymous v2c_truth cb_fs ["a","b"] "more"
val cb_alias=v2c_obs cb_ctx D.Anonymous v2c_truth cb_fs ["alias","b"] "alias"
val cb_empty=v2c_obs cb_ctx D.Anonymous v2c_truth [] ["a"] "empty"
val cb_state=foldl(fn(o1,s)=>v2c_add o1 s)(D.empty cb_ctx)
  [cb_first,cb_origin,cb_more,cb_alias,cb_empty]
val cb_pure=v2c_obs cb_ctx D.Anonymous v2c_truth [] [] "pure"
val cb_wire=PublicD.encode_snapshot v2c_first cb_state
fun cb_load ()= #1(D.test_checked_identity_mode true NONE (fn()=>
  PublicD.decode_snapshot {context=cb_ctx,authority=v2c_second}cb_wire))
val _=check "count batches: signed k-way merge, borrowed lists and repeat"
  (D.test_count_batches_merge cb_first)
val _=check "count batches: exact fee/denial, empty/no-DF and close/refund"
  (D.test_count_batches_admission cb_ctx cb_pure)
val _=check "count batches: allocation IRQ and queued cleanup retry"
  (D.test_count_batches_faults cb_first)
val(cb_new,cb_trace,cb_admitted,cb_clean)=
  D.test_count_batches_mode true ~1 cb_load
val(cb_old,cb_old_trace,_,cb_old_clean)=
  D.test_count_batches_mode false ~1 cb_load
val cb_new=Exn.release cb_new
val cb_old=Exn.release cb_old
val cb_new_state=PublicD.snapshot_projection cb_new
val cb_old_state=PublicD.snapshot_projection cb_old
val(cb_generic,cb_generic_trace,cb_generic_admit,cb_generic_clean)=
  D.test_count_batches_mode true ~1
    (fn()=> #1(D.test_active_mode false cb_load))
val cb_generic=Exn.release cb_generic
fun cb_rank state=let
  val model=hhNB.attach_count_rows v2c_baseline
    {documents=D.document_entries state,
     observations=D.observation_entries state,counts=D.count_rows state}
in hhNB.rank model {pool=["a","alias","b"],
  goal_features=[(hash_string "count-batch-1",1.0)],n=3}end
val _=check "count batches: old public state/origins/empty/DF/generic/NB"
  (cb_uniform_parity false andalso cb_uniform_parity true andalso
   cb_admitted>0 andalso cb_clean andalso cb_old_clean andalso
   cb_generic_admit=0 andalso cb_generic_clean andalso
   cb_trace=cb_old_trace andalso cb_trace=cb_generic_trace andalso
   v2c_same_state cb_new_state cb_state andalso
   v2c_same_state cb_new_state cb_old_state andalso
   v2c_same_state cb_new_state(PublicD.snapshot_projection cb_generic) andalso
   D.encode_retained cb_new=D.encode_retained cb_old andalso
   cb_rank cb_new_state=cb_rank cb_old_state)
val cb_work=foldl op+ 0 cb_trace
fun cb_attempt enabled stop budget=let
  val _=D.test_set_restore_limit budget
  val answer=D.test_count_batches_mode enabled stop cb_load
  val _=D.test_set_restore_limit 1000000000
in answer end
fun cb_cut stop budget accepted = let
  val(left,trace,_,clean)=cb_attempt true stop budget
  val(right,old_trace,_,old_clean)=cb_attempt false stop budget
  val parity=case(left,right)of
      (Exn.Res a,Exn.Res b)=>accepted andalso
        v2c_same_state(PublicD.snapshot_projection a)
          (PublicD.snapshot_projection b)
    | (Exn.Exn Interrupt,Exn.Exn Interrupt)=>not accepted
    | (Exn.Exn(D.CodecFailure(D.Resource "restore work")),
       Exn.Exn(D.CodecFailure(D.Resource "restore work")))=>not accepted
    | _=>false
  val tag=" stop="^Int.toString stop^" budget="^Int.toString budget^"\n"
  val _=if parity then () else print("count batches: result mismatch"^tag)
  val _=if trace=old_trace then ()
    else print("count batches: debit trace mismatch"^tag)
  val _=if clean andalso old_clean then ()
    else print("count batches: cleanup mismatch"^tag)
in parity andalso trace=old_trace andalso clean andalso old_clean end
val _=check "count batches: exact work boundary and every debit IRQ/retry"
  (cb_work>0 andalso cb_cut ~1 cb_work true andalso
   cb_cut ~1 (cb_work-1) false andalso
   List.all(fn i=>cb_cut i 1000000000 false)
     (List.tabulate(length cb_trace,fn i=>i+1)) andalso
   cb_cut ~1 1000000000 true)


val _=check "graph nodes: shared DAG postorder, traces and work match"
  (D.test_graph_nodes_semantics())
val _=check "graph nodes: scratch, fuel, references and depth frontier match"
  (D.test_graph_nodes_failures())
val _=check "graph nodes: interruption cleanup and retry match old walker"
  (D.test_graph_nodes_interrupts())

end
