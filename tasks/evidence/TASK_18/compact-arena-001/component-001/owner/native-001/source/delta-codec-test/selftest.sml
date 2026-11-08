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
val _ = check "compact caches: node epochs, lengths and Interrupt recovery"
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

end
