structure hhLearnDelta :> hhLearnDelta =
struct
open HolKernel aiLib

val ERR = mk_HOL_ERR "hhLearnDelta"
datatype codec_error = Malformed of string | Unsupported of string
  | Resource of string | Io of string | Unauthorized of string
  | Internal of string
exception CodecFailure of codec_error
val codec_compare_bytes_noop = (fn (_ : int) => ())
val codec_compare_steps_noop = (fn () => ())
val codec_compare_bytes = ref codec_compare_bytes_noop
val codec_compare_steps = ref codec_compare_steps_noop
datatype codec_comparison_key = CodecTextKey of string
  | CodecPackedKey of unit ref * int
fun codec_same_key (CodecTextKey a,CodecTextKey b) = PolyML.pointerEq(a,b)
  | codec_same_key (CodecPackedKey(a,i),CodecPackedKey(b,j)) =
      i=j andalso PolyML.pointerEq(a,b)
  | codec_same_key _ = false
val codec_compare_cache = ref
  (NONE : (codec_comparison_key * codec_comparison_key * order)
    list ref option)
val codec_compare_stats = ref (0,0)
(* The same prefix debit schedule for owned strings and checked views.
   Callers establish bounds and account for comparison steps/cache policy. *)
fun codec_compare_ranges (a,astart,alen,b,bstart,blen) = let
  val limit = Int.min (alen,blen)
  fun mismatch start i = let
    val x = String.sub (a,astart+i) and y = String.sub (b,bstart+i)
  in if x=y then mismatch start (i+1)
     else ((!codec_compare_bytes) (i-start+1); Char.compare (x,y)) end
  fun scan i = if i=limit then Int.compare (alen,blen) else let
    val amount = Int.min (2048,limit-i)
    val order = if i=0 andalso alen=blen andalso alen<=2048 andalso
        astart=0 andalso bstart=0 andalso alen=size a andalso blen=size b then
        String.compare (a,b)
      else Substring.compare
        (Substring.substring (a,astart+i,amount),
         Substring.substring (b,bstart+i,amount))
  in if order=EQUAL then
       ((!codec_compare_bytes) amount; scan (i+amount))
     else mismatch i i end
in scan 0 end
fun codec_key_compare (a,alen,b,blen) compare = let
  val unmetered =
    PolyML.pointerEq (!codec_compare_bytes,codec_compare_bytes_noop) andalso
    PolyML.pointerEq (!codec_compare_steps,codec_compare_steps_noop)
in if unmetered then compare () else let
  val _ = (!codec_compare_steps) ()
  fun reverse LESS = GREATER | reverse GREATER = LESS | reverse EQUAL = EQUAL
  fun find [] = NONE
    | find ((x,y,r)::rest) =
        if codec_same_key (a,x) andalso codec_same_key (b,y) then SOME r
        else if codec_same_key (a,y) andalso codec_same_key (b,x) then
          SOME (reverse r) else find rest
  fun trim 0 _ = [] | trim _ [] = []
    | trim n (x::xs) = x :: trim (n-1) xs
  fun hit () = case !codec_compare_cache of NONE => () | SOME _ =>
    let val (h,m) = !codec_compare_stats
    in codec_compare_stats := (h+1,m) end
  fun miss () = case !codec_compare_cache of NONE => () | SOME _ =>
    let val (h,m) = !codec_compare_stats
    in codec_compare_stats := (h,m+1) end
  (* Native comparison skips equal chunks; locate a mismatch only within its
     chunk, preserving the exact prefix charge. Including that second scan,
     at most 4096 bytes are inspected before the corresponding charge.
     Substring views do not copy a chunk that may differ at its first byte. *)
in if codec_same_key (a,b) then EQUAL else
  if Int.min (alen,blen) < 4096 then (miss (); compare ()) else
  case !codec_compare_cache of
    SOME cache => (case find (!cache) of SOME r => (hit (); r) | NONE => let
      val r = compare ()
      val _ = miss ()
      val _ = cache := trim 64 ((a,b,r):: !cache)
    in r end)
  | NONE => (miss (); compare ())
end end
fun codec_string_compare (a,b) =
  codec_key_compare (CodecTextKey a,size a,CodecTextKey b,size b)
    (fn()=>if PolyML.pointerEq (!codec_compare_bytes,codec_compare_bytes_noop)
        andalso PolyML.pointerEq (!codec_compare_steps,codec_compare_steps_noop)
      then String.compare(a,b)
      else codec_compare_ranges(a,0,size a,b,0,size b))

(* Count Int.toString's digits without constructing discarded text.
   Quotient moves negative values toward zero, including Int.minInt. *)
fun decimal_width n = let
  fun digits n width = if n > ~10 andalso n < 10 then width
    else digits (Int.quot(n,10)) (width+1)
in digits n (if n < 0 then 2 else 1) end
(* Fixed formatting constants contain no input or owner data. The fallback
   below retains the old arithmetic, including negative unsigned widths. *)
val unsigned_width_table = Vector.tabulate (4097,fn n => let
  fun digits n = if n<10 then 1 else 1+digits(n div 10)
  in digits n end)
val unsigned_frame_size_table = Vector.tabulate (4097,fn n =>
  IntInf.fromInt n+IntInf.fromInt(Vector.sub(unsigned_width_table,n)+1))
(* Small canonical strings retain the same guards and per-call charges. *)
val test_decimal_plain = ref false
val test_decimal_probe = ref (fn (_ : int) => ())
val test_decimal_hits = ref 0
val test_decimal_formats = ref 0
val decimal_text_table = Vector.tabulate (256,Int.toString)
val decimal_frame_table = Vector.map (fn text=>text ^ ":") decimal_text_table
fun decimal_text n = let
  val _ = (!test_decimal_probe) n
in if not (!test_decimal_plain) andalso
    n >= 0 andalso n < Vector.length decimal_text_table then
    (test_decimal_hits := !test_decimal_hits+1;
     Vector.sub(decimal_text_table,n))
  else (test_decimal_formats := !test_decimal_formats+1;
    Int.toString n) end
fun frame s = decimal_text (size s) ^ ":" ^ s
fun sequence tag fields = frame tag ^ String.concat (map frame fields)
fun unique cmp xs =
  let fun ordered [] = true
        | ordered [_] = true
        | ordered (a :: (rest as b :: _)) =
            cmp (a, b) = LESS andalso ordered rest
  in if ordered xs then xs else mk_fast_set cmp xs end

(* Hash normalization compares only integers. Sort once and discard adjacent
   duplicates instead of constructing a persistent tree for each document.
   Callers finish hashing before entry; generic observed comparisons above
   retain their existing order and debit schedule. *)
fun unique_feature_hashes values = let
  fun ordered [] = true
    | ordered [_] = true
    | ordered (x::(rest as y::_)) = x<y andalso ordered rest
  fun collect [] result = rev result
    | collect (x::rest) result =
        (case result of prior::_ =>
           if x=prior then collect rest result else collect rest (x::result)
         | [] => collect rest [x])
in if ordered values then values
   else collect (Listsort.sort Int.compare values) [] end

val test_hash_set_old = ref false
val test_hash_set_calls = Array.array(3,0)
fun test_hash_set_at site values =
  (Array.update(test_hash_set_calls,site,
     Array.sub(test_hash_set_calls,site)+1);
   if !test_hash_set_old then unique Int.compare values
   else unique_feature_hashes values)

fun pure tm =
  if is_const tm then
    let val {Thy, ...} = dest_thy_const tm
    in Thy = "min" orelse Thy = "bool" end
  else if is_comb tm then pure (rator tm) andalso pure (rand tm)
  else if is_abs tm then pure (body tm)
  else true

(* Canonical IDs retain the original goal-dag grammar. Deferred rendering must
   not expose unbounded kernel traversals merely because an input names a
   captured binding. All scratch, including pointer shortcuts, is call-local. *)
val captured_identity_limits =
  {visits=4194304,scan=(1073741824 : IntInf.int),output=134217728}
fun identity_resource reason =
  raise CodecFailure (Resource ("captured identity " ^ reason))
fun identity_sequence_size limit tag fields = let
  fun add (s,n) = let val prefix = decimal_width (size s) + 1 in
    if n > limit orelse size s > limit-n orelse
       prefix > limit-n-size s then identity_resource "output"
    else n+size s+prefix
  end
in foldl add 0 (tag::fields) end
fun identity_sequence limit tag fields =
  (ignore (identity_sequence_size limit tag fields); sequence tag fields)

type match_stats =
  {reads:int,emits:int,adopted:int,attempts:int,steps:int,need:int,
   normalized_steps:int,balanced:bool}
val test_match_enabled = ref true
val test_match_room = ref (NONE : int option)
val test_match_visit_limit = ref (NONE : int option)
val test_match_corruption = ref 0
val test_match_reads = ref 0 and test_match_emits = ref 0
val test_match_adopted = ref 0 and test_match_attempts = ref 0
val test_match_steps = ref 0 and test_match_need = ref 0
val test_match_captured_steps = ref 0 and test_match_normalized_steps = ref 0
val test_match_balanced = ref true
val test_match_probe = ref (fn (_ : string) => ())
fun test_match_snapshot () : match_stats =
  {reads= !test_match_reads,emits= !test_match_emits,
   adopted= !test_match_adopted,attempts= !test_match_attempts,
   steps= !test_match_steps,need= !test_match_need,
   normalized_steps= !test_match_normalized_steps,
   balanced= !test_match_balanced}
val test_match_report = ref (test_match_snapshot ())
val test_captured_store_probe = ref (fn (_ : string) => ())
structure CapturedGraph = struct
  datatype tyshape = TV of string | TO of KernelSig.kernelid * int list
  datatype tmshape = Free of string * int | Bound of int
    | Const of KernelSig.kernelid * int | Apply of int * int | Abs of int * int
end
type captured_reader =
  {hypotheses:int list,conclusion:int,type_count:int,term_count:int,
   term_depth:int,
   type_depth:int,type_shape:int -> CapturedGraph.tyshape,
   term_shape:int -> CapturedGraph.tmshape,step:unit -> unit,
   cells:int -> unit,room:int -> bool,bytes:int -> unit,
   text_compare:string * string -> order,
   emit:unit -> string}
val test_typed_frame_enabled = ref false
val test_typed_frames = ref ([] : (string*int) list)
val test_typed_step = ref (fn () => ())
val test_typed_keys_enabled = ref false
val test_typed_keys_result = ref (NONE : bool option)
fun test_typed_frame tag length =
  if !test_typed_frame_enabled then
    test_typed_frames := (tag,length):: !test_typed_frames else ()
fun test_original_captured_goal_text_budgeted_with
      ({visits,scan,output,scratch,depth} :
       {visits:int,scan:IntInf.int,output:int,scratch:IntInf.int,depth:int})
      (hs,c) = let
  val _ = if visits >= 0 andalso visits <= #visits captured_identity_limits
      andalso output >= 0 andalso output <= #output captured_identity_limits
      andalso scan >= 0 andalso scan <= #scan captured_identity_limits
      andalso scratch >= 0 andalso scratch <= 268435456
      andalso depth >= 0 andalso depth <= 4096 then ()
    else identity_resource "limits"
  val used = ref 0
  val scanned = ref (0 : IntInf.int)
  (* Monotone allocation reservations bound total scratch allocation, rather
     than claiming an exact live-heap size. Include traversal tasks, graph and
     map cells, and framing temporaries before the corresponding allocation. *)
  val allocated = ref (0 : IntInf.int)
  fun reserve amount =
    if amount < 0 orelse amount > scratch - !allocated then
      identity_resource "scratch"
    else allocated := !allocated+amount
  fun step () =
    if !used < visits then (reserve 64; used := !used+1;
  test_match_captured_steps := !test_match_captured_steps+1;
  (!test_typed_step) ())
    else identity_resource "visits"
  fun bytes n = let val amount = IntInf.fromInt n in
    step ();
    if n < 0 orelse amount > scan - !scanned then identity_resource "scan"
    else scanned := !scanned+amount
  end
  fun cells n = reserve (64 * IntInf.fromInt n)
  fun table n = let
    fun levels 0 k = k | levels n k = levels (n div 2) (k+1)
  in cells (3+2*levels n 0) end
  fun owned_map _ [] = []
    | owned_map f (x::xs) =
        (step (); cells 1; f x :: owned_map f xs)
  val _ = cells 32
  fun text_compare (a,b) = let
    val n = Int.min(size a,size b)
    fun loop i = if i=n then Int.compare(size a,size b) else let
      val amount = Int.min(2048,n-i)
      val _ = bytes amount
      val _ = bytes amount
      val order = Substring.compare
        (Substring.substring(a,i,amount),Substring.substring(b,i,amount))
    in if order=EQUAL then loop (i+amount) else order end
  in if PolyML.pointerEq(a,b) then EQUAL else loop 0 end
  fun framed_length (length,total) = let
    val _ = step ()
    val prefix = decimal_width length+1
  in if total > output orelse length > output-total orelse
        prefix > output-total-length then identity_resource "output"
     else total+length+prefix end
  fun sequence_length tag lengths =
    foldl framed_length (framed_length(size tag,0)) lengths
  fun text_length tag fields =
    foldl (fn (s,total) => framed_length(size s,total))
      (framed_length(size tag,0)) fields
  fun bseq tag fields = let
    val _ = step ()
    val length = text_length tag fields
    val _ = bytes length
    fun count [] n = n | count (_::xs) n = (step (); count xs (n+1))
    val _ = reserve (3 * IntInf.fromInt length)
    val _ = cells (count fields 4)
  in test_typed_frame tag length; sequence tag fields end
  fun number i = (cells 1; decimal_text i)
  fun chain EQUAL next = next () | chain order _ = order
  fun lists compare ([],[]) = EQUAL
    | lists _ ([],_) = LESS | lists _ (_,[]) = GREATER
    | lists compare (a::aa,b::bb) =
        (step (); chain (compare(a,b)) (fn () => lists compare (aa,bb)))
  (* KernelSig orders immutable names before theories, then epochs. No
     recursive kernel Type.compare or Term.compare participates here. *)
  fun symbol_compare (a,b) =
    chain (text_compare(KernelSig.name_of a,KernelSig.name_of b)) (fn () =>
      chain (text_compare(KernelSig.seg_of a,KernelSig.seg_of b)) (fn () =>
        Int.compare(KernelSig.epoch_of a,KernelSig.epoch_of b)))
  datatype tyshape = TV of string | TO of KernelSig.kernelid * int list
  datatype tmshape = Free of string * int | Bound of int
    | Const of KernelSig.kernelid * int | Apply of int * int | Abs of int * int
  val types = ref (dempty Int.compare : (int,tyshape) Redblackmap.dict)
  val terms = ref (dempty Int.compare : (int,tmshape) Redblackmap.dict)
  val type_keys = ref (dempty text_compare)
  val term_keys = ref (dempty text_compare)
  val next_type = ref 0 and next_term = ref 0
  val type_depths = ref (dempty Int.compare)
  val type_pointers = ref ([] : (hol_type * int) list)
  val atom_pointers = ref ([] : (term * int) list)
  val large_names = ref false
  fun trim 0 _ = [] | trim _ [] = []
    | trim n (x::xs) = x :: trim (n-1) xs
  fun pointer _ [] = NONE
    | pointer t ((old,id)::rest) =
        (step (); if PolyML.pointerEq(t,old) then SOME id else pointer t rest)
  fun add_type key shape = case Redblackmap.peek(!type_keys,key) of
      SOME id => id
    | NONE => let val id = !next_type
        val height = case shape of TV _ => 1 | TO(_,args) =>
          1 + foldl (fn (i,n) => Int.max(n,dfind i (!type_depths))) 0 args
        val _ = if height <= 4096 then () else identity_resource "type depth"
        val _ = (table id; table id; table id; cells 2)
      in next_type := id+1; type_keys := dadd key id (!type_keys);
         types := dadd id shape (!types);
         type_depths := dadd id height (!type_depths); id end
  fun ty depth t = let val _ = step () in
    if depth >= 4096 then identity_resource "type depth" else
    case pointer t (!type_pointers) of SOME id =>
      if dfind id (!type_depths) <= 4096-depth then id
      else identity_resource "type depth"
    | NONE => let
      val id = if Type.is_vartype t then let val name = Type.dest_vartype t
          in cells 1; add_type (bseq "v" [name]) (TV name) end
        else let
          val {Tyop,Args,...} = Type.dest_thy_typeid t
          val args = owned_map (ty (depth+1)) Args
          val key = bseq "t" (KernelSig.seg_of Tyop :: KernelSig.name_of Tyop ::
            number (KernelSig.epoch_of Tyop) :: owned_map number args)
        in cells 1; add_type key (TO(Tyop,args)) end
      val _ = cells 65
      val _ = type_pointers := (t,id) :: trim 63 (!type_pointers)
    in id end
  end
  fun type_shape id = (step (); dfind id (!types))
  fun term_shape id = (step (); dfind id (!terms))
  fun intern key shape = case Redblackmap.peek(!term_keys,key) of SOME id => id
    | NONE => let val id = !next_term
        val _ = (table id; table id; cells 2)
      in next_term := id+1; term_keys := dadd key id (!term_keys);
         terms := dadd id shape (!terms); id end
  (* Atoms get temporary ordinals, with a bounded pointer-only shortcut.
     No native term/type equality or ordering runs in the writer callback. *)
  fun atom term = let val _ = step () in
    case pointer term (!atom_pointers) of SOME id => id | NONE => let
      val _ = cells 1
      val shape = if is_var term then let val (name,typ) = dest_var term
            val _ = if size name > output then large_names := true else ()
          in Free(name,ty 0 typ) end
        else let val {Name,Ty,...} = Term.dest_thy_constid term
          in Const(Name,ty 0 Ty) end
      val id = !next_term
      val _ = next_term := id+1
      val _ = (table id; cells 67)
      val _ = terms := dadd id shape (!terms)
      val _ = atom_pointers := (term,id) :: trim 63 (!atom_pointers)
    in id end
  end
  fun bound n = (cells 1; intern (bseq "B" [number n]) (Bound n))
  fun apply f x =
    (cells 1; intern (bseq "A" [number f,number x]) (Apply(f,x)))
  fun tycompare (a,b) = (step ();
    if a=b then EQUAL else case (type_shape a,type_shape b) of
        (TV x,TV y) => text_compare(x,y)
      | (TV _,_) => LESS | (_,TV _) => GREATER
      | (TO(x,xs),TO(y,ys)) => chain (symbol_compare(x,y))
          (fn () => lists tycompare (xs,ys)))
  fun abstraction (typ,body) =
    (cells 1; intern (bseq "L" [number typ,number body]) (Abs(typ,body)))
  fun same_var (left,right) = let
    val _ = step ()
    val (name,typ) = dest_var left
    val (other,other_typ) = dest_var right
  in text_compare(name,other)=EQUAL andalso
     tycompare(ty 0 typ,ty 0 other_typ)=EQUAL end
  fun checkpoint logical_depth =
    (step (); if logical_depth <= depth then ()
              else identity_resource "term depth")
  fun read term = Term.fold_raw_using checkpoint
    {var=atom,const=atom,bvar=bound,comb=fn (f,x) => apply f x,
     abs=fn (typ,body) => abstraction (ty 0 typ,body),same_var=same_var} term
  val hypotheses = owned_map read hs
  val conclusion = read c
  (* A binder's spelling is not part of the canonical identity. Only names
     reachable as FREE variables need the output bound, before comparison. *)
  val checked_names = ref (dempty Int.compare)
  fun check_names id = (step ();
    if dmem id (!checked_names) then () else
    (table (!next_term);
     checked_names := dadd id () (!checked_names);
     case term_shape id of Free(name,_) =>
         if size name <= output then () else identity_resource "output"
       | Apply(f,x) => (check_names f; check_names x)
       | Abs(_,body) => check_names body | _ => ()))
  val _ = if !large_names then List.app check_names (conclusion::hypotheses)
          else ()
  fun rank (Free _) = 0 | rank (Bound _) = 1 | rank (Const _) = 2
    | rank (Apply _) = 3 | rank (Abs _) = 4
  fun term_compare (a,b) = (step ();
    if a=b then EQUAL else let val x = term_shape a and y = term_shape b in
      if rank x <> rank y then Int.compare(rank x,rank y) else
      case (x,y) of
          (Free(n,t),Free(m,u)) => chain (text_compare(n,m))
            (fn () => tycompare(t,u))
        | (Bound i,Bound j) => Int.compare(i,j)
        | (Const(n,t),Const(m,u)) => chain (symbol_compare(n,m))
            (fn () => tycompare(t,u))
        | (Apply(f,x),Apply(g,y)) => chain (term_compare(f,g))
            (fn () => term_compare(x,y))
        | (Abs(t,x),Abs(u,y)) => chain (tycompare(t,u))
            (fn () => term_compare(x,y))
        | _ => raise CodecFailure (Internal "captured term comparator") end)
  fun dedup [] = [] | dedup [x] = [x]
    | dedup (x::(rest as y::_)) =
        (step (); if term_compare(x,y)=EQUAL then dedup rest else x::dedup rest)
  val _ = cells (4 * length hypotheses)
  val hypotheses = dedup (Listsort.sort term_compare hypotheses)
  val output_keys = ref (dempty text_compare)
  val definitions = ref []
  val next_output = ref 0 and output_bytes = ref 0
  val emitted_types = ref (dempty Int.compare)
  val emitted_terms = ref ([] : (int * int list * int) list)
  fun emit_node tag fields = let val text = bseq tag fields in
    case Redblackmap.peek(!output_keys,text) of SOME id => id
    | NONE => let
        val amount = decimal_width (size text) + 1 + size text
        val _ = if amount <= output - !output_bytes then ()
          else identity_resource "output"
        val id = !next_output
        val _ = (table id; cells 3)
      in next_output := id+1; output_bytes := !output_bytes+amount;
         output_keys := dadd text id (!output_keys);
         definitions := text :: !definitions; id end
  end
  fun emit_type t = (step (); cells 8;
    case Redblackmap.peek(!emitted_types,t) of SOME id => id | NONE => let
      val id = case type_shape t of TV name => emit_node "v" [name]
        | TO(id,args) => emit_node "t"
            (KernelSig.seg_of id :: KernelSig.name_of id ::
             owned_map (number o emit_type) args)
      val _ = table (!next_type)
    in emitted_types := dadd t id (!emitted_types); id end)
  fun env_type 0 (t::_) = t
    | env_type n (_::rest) = (step (); env_type (n-1) rest)
    | env_type _ [] = raise CodecFailure (Internal "captured bound scope")
  fun prior _ _ [] = NONE
    | prior t env ((old,saved,id)::rest) =
        (step (); if old=t andalso PolyML.pointerEq(env,saved) then SOME id
          else prior t env rest)
  fun emit env t = (step (); cells 8;
    case prior t env (!emitted_terms) of SOME id => id | NONE => let
      val id = case term_shape t of
          Free(name,typ) => emit_node "F" [name,number(emit_type typ)]
        | Bound n => emit_node "B" [number n,number(emit_type(env_type n env))]
        | Const(id,typ) => emit_node "C" [KernelSig.seg_of id,
            KernelSig.name_of id,number(emit_type typ)]
        | Apply(f,x) => emit_node "A" [number(emit env f),number(emit env x)]
        | Abs(typ,body) => let val typ' = emit_type typ
              val _ = cells 1
              val body' = emit (typ::env) body
            in emit_node "L" [number typ',number body'] end
      (* Only fully emitted nodes may shortcut later canonical traversal. *)
      val _ = cells 66
      val _ = emitted_terms := (t,env,id) :: trim 63 (!emitted_terms)
    in id end)
  val hypotheses = owned_map (number o emit []) hypotheses
  val conclusion = number (emit [] conclusion)
  val _ = cells (length (!definitions))
  val definitions = rev (!definitions)
  val nodes_length = text_length "nodes" definitions
  val hyp_length = text_length "hyp" hypotheses
  val _ = sequence_length "goal-dag"
    [nodes_length,hyp_length,size conclusion]
  (* Each bseq reserves all framed strings and concatenation buffers before
     construction; cumulative reservations include overlapping temporaries. *)
in bseq "goal-dag" [bseq "nodes" definitions,
     bseq "hyp" hypotheses,conclusion] end

fun captured_goal_with (backend:(captured_reader -> string) option)
      ({visits,scan,output,scratch,depth} :
       {visits:int,scan:IntInf.int,output:int,scratch:IntInf.int,depth:int})
      (hs,c) = let
  open CapturedGraph
  val _ = test_match_reads := !test_match_reads+1
  val _ = (!test_match_probe) "read"
  val _ = if visits >= 0 andalso visits <= #visits captured_identity_limits
      andalso output >= 0 andalso output <= #output captured_identity_limits
      andalso scan >= 0 andalso scan <= #scan captured_identity_limits
      andalso scratch >= 0 andalso scratch <= 268435456
      andalso depth >= 0 andalso depth <= 4096 then ()
    else identity_resource "limits"
  val used = ref 0
  val scanned = ref (0 : IntInf.int)
  (* Monotone allocation reservations bound total scratch allocation, rather
     than claiming an exact live-heap size. Include traversal tasks, graph and
     map cells, and framing temporaries before the corresponding allocation. *)
  val allocated = ref (0 : IntInf.int)
  fun reserve amount =
    if amount < 0 orelse amount > scratch - !allocated then
      identity_resource "scratch"
    else allocated := !allocated+amount
  fun step () =
    if !used < visits then (reserve 64; used := !used+1;
  test_match_captured_steps := !test_match_captured_steps+1;
  (!test_typed_step) ())
    else identity_resource "visits"
  fun bytes n = let val amount = IntInf.fromInt n in
    step ();
    if n < 0 orelse amount > scan - !scanned then identity_resource "scan"
    else scanned := !scanned+amount
  end
  fun cells n = reserve (64 * IntInf.fromInt n)
  fun room n = n>=0 andalso
    64 * IntInf.fromInt n<=scratch- !allocated
  fun optional_cells n = if room n then (cells n; true) else false
  fun table n = let
    fun levels 0 k = k | levels n k = levels (n div 2) (k+1)
  in cells (3+2*levels n 0) end
  fun owned_map _ [] = []
    | owned_map f (x::xs) =
        (step (); cells 1; f x :: owned_map f xs)
  (* Keep the typed-key/reader allowances. Another 1024 bytes prepay the
     dense-store/ring descriptors, empty arrays and shared helper fronts. *)
  val _ = cells 72
  val deepest_term = ref 0 and deepest_type = ref 0
  fun text_compare (a,b) = let
    val n = Int.min(size a,size b)
    fun loop i = if i=n then Int.compare(size a,size b) else let
      val amount = Int.min(2048,n-i)
      val _ = bytes amount
      val _ = bytes amount
      val order = Substring.compare
        (Substring.substring(a,i,amount),Substring.substring(b,i,amount))
    in if order=EQUAL then loop (i+amount) else order end
  in if PolyML.pointerEq(a,b) then EQUAL else loop 0 end
  fun framed_length (length,total) = let
    val _ = step ()
    val prefix = decimal_width length+1
  in if total > output orelse length > output-total orelse
        prefix > output-total-length then identity_resource "output"
     else total+length+prefix end
  fun sequence_length tag lengths =
    foldl framed_length (framed_length(size tag,0)) lengths
  fun text_length tag fields =
    foldl (fn (s,total) => framed_length(size s,total))
      (framed_length(size tag,0)) fields
  fun bseq_guard tag fields = let
    val _ = step ()
    val length = text_length tag fields
    val _ = bytes length
    fun count [] n = n | count (_::xs) n = (step (); count xs (n+1))
    val _ = reserve (3 * IntInf.fromInt length)
    val _ = cells (count fields 4)
  in test_typed_frame tag length; length end
  fun bseq tag fields =
    (ignore (bseq_guard tag fields); sequence tag fields)
  fun number i = (cells 1; decimal_text i)
  fun chain EQUAL next = next () | chain order _ = order
  fun lists compare ([],[]) = EQUAL
    | lists _ ([],_) = LESS | lists _ (_,[]) = GREATER
    | lists compare (a::aa,b::bb) =
        (step (); chain (compare(a,b)) (fn () => lists compare (aa,bb)))
  (* KernelSig orders immutable names before theories, then epochs. No
     recursive kernel Type.compare or Term.compare participates here. *)
  fun symbol_compare (a,b) =
    chain (text_compare(KernelSig.name_of a,KernelSig.name_of b)) (fn () =>
      chain (text_compare(KernelSig.seg_of a,KernelSig.seg_of b)) (fn () =>
        Int.compare(KernelSig.epoch_of a,KernelSig.epoch_of b)))
  (* These maps only intern exact shapes; their private order does not
     determine discovery or output IDs. No recursive kernel comparator runs.
     Existing candidate traversal/field guards bound numeric list work;
     actual atom comparisons retain the captured scan limit. *)
  fun ids_compare ([],[]) = EQUAL
    | ids_compare ([],_) = LESS | ids_compare (_,[]) = GREATER
    | ids_compare (x::xs,y::ys) =
        (case Int.compare(x,y) of EQUAL => ids_compare(xs,ys)
         | order => order)
  fun key_symbol_compare (a,b) =
    case text_compare(KernelSig.name_of a,KernelSig.name_of b) of
        EQUAL =>
          (case text_compare(KernelSig.seg_of a,KernelSig.seg_of b) of
               EQUAL => Int.compare(KernelSig.epoch_of a,KernelSig.epoch_of b)
             | order => order)
      | order => order
  fun type_key_compare (TV a,TV b) = text_compare(a,b)
    | type_key_compare (TV _,_) = LESS
    | type_key_compare (_,TV _) = GREATER
    | type_key_compare (TO(a,xs),TO(b,ys)) =
        (case key_symbol_compare(a,b) of EQUAL => ids_compare(xs,ys)
         | order => order)
  fun shape_rank (Free _) = 0 | shape_rank (Bound _) = 1
    | shape_rank (Const _) = 2 | shape_rank (Apply _) = 3
    | shape_rank (Abs _) = 4
  fun term_key_compare (a,b) =
    if shape_rank a<>shape_rank b then
      Int.compare(shape_rank a,shape_rank b)
    else case (a,b) of
        (Free(n,t),Free(m,u)) =>
          (case text_compare(n,m) of EQUAL => Int.compare(t,u)
           | order => order)
      | (Bound i,Bound j) => Int.compare(i,j)
      | (Const(n,t),Const(m,u)) =>
          (case key_symbol_compare(n,m) of EQUAL => Int.compare(t,u)
           | order => order)
      | (Apply(f,x),Apply(g,y)) =>
          (case Int.compare(f,g) of EQUAL => Int.compare(x,y)
           | order => order)
      | (Abs(t,x),Abs(u,y)) =>
          (case Int.compare(t,u) of EQUAL => Int.compare(x,y)
           | order => order)
      | _ => raise CodecFailure (Internal "captured shape comparator")
  (* Final identity fields omit epochs, exactly as the wire grammar does.
     References here are emitted IDs; Bound includes its emitted type ID. *)
  datatype output_key = OutputVar of string
    | OutputType of string * string * int list
    | OutputFree of string * int | OutputBound of int * int
    | OutputConst of string * string * int
    | OutputApply of int * int | OutputAbs of int * int
  fun output_rank (OutputVar _) = 0 | output_rank (OutputType _) = 1
    | output_rank (OutputFree _) = 2 | output_rank (OutputBound _) = 3
    | output_rank (OutputConst _) = 4 | output_rank (OutputApply _) = 5
    | output_rank (OutputAbs _) = 6
  fun names_compare (a,b,c,d) =
    case text_compare(a,c) of EQUAL => text_compare(b,d) | order => order
  fun output_key_compare (a,b) =
    if output_rank a<>output_rank b then
      Int.compare(output_rank a,output_rank b)
    else case (a,b) of
        (OutputVar x,OutputVar y) => text_compare(x,y)
      | (OutputType(a,b,xs),OutputType(c,d,ys)) =>
          (case names_compare(a,b,c,d) of EQUAL => ids_compare(xs,ys)
           | order => order)
      | (OutputFree(n,t),OutputFree(m,u)) =>
          (case text_compare(n,m) of EQUAL => Int.compare(t,u)
           | order => order)
      | (OutputBound(n,t),OutputBound(m,u)) =>
          (case Int.compare(n,m) of EQUAL => Int.compare(t,u)
           | order => order)
      | (OutputConst(a,b,t),OutputConst(c,d,u)) =>
          (case names_compare(a,b,c,d) of EQUAL => Int.compare(t,u)
           | order => order)
      | (OutputApply(f,x),OutputApply(g,y)) =>
          (case Int.compare(f,g) of EQUAL => Int.compare(x,y)
           | order => order)
      | (OutputAbs(t,x),OutputAbs(u,y)) =>
          (case Int.compare(t,u) of EQUAL => Int.compare(x,y)
           | order => order)
      | _ => raise CodecFailure (Internal "captured output comparator")
  (* Private ordinal stores keep the original discovery IDs. Every append
     follows the unchanged table/cell reservations; growth publishes only
     after the new checked array has been initialized and copied. *)
  type 'a dense_store = {values:'a option Array.array ref,used:int ref}
  fun dense_store () = {values=ref (Array.array(0,NONE)),used=ref 0}
  fun dense_sub ({values,used}:'a dense_store,i) =
    if i<0 orelse i>= !used then
      raise CodecFailure (Internal "captured dense ordinal")
    else case Array.sub(!values,i) of SOME value => value
      | NONE => raise CodecFailure (Internal "captured dense hole")
  fun dense_append ({values,used}:'a dense_store,i,value) = let
    val old = !values
    val capacity = Array.length old
    val _ = if i= !used andalso i>=0 andalso i<visits then () else
      raise CodecFailure (Internal "captured dense append")
    val _ = if i<capacity then () else let
      val next_capacity = if capacity=0 then Int.min(16,visits)
        else if capacity>visits div 2 then visits else 2*capacity
      val _ = if next_capacity>capacity then () else
        raise CodecFailure (Internal "captured dense capacity")
      val next = Array.array(next_capacity,NONE)
      val _ = (!test_captured_store_probe) "dense-allocated"
      val _ = Array.copy {src=old,dst=next,di=0}
      val _ = (!test_captured_store_probe) "dense-copied"
    in values := next;
       (!test_captured_store_probe) "dense-swapped" end
    val _ = Array.update(!values,i,SOME value)
  in used := i+1 end
  (* Allocation of each ring's 64 slots is delayed until its first miss,
     after that insertion's original 65/67-cell reservation. Hits never
     change the head; probes visit exactly the old newest-first order. *)
  type 'a pointer_ring =
    {values:('a * int) option Array.array ref,head:int ref,used:int ref}
  fun pointer_ring () =
    {values=ref (Array.array(0,NONE)),head=ref 0,used=ref 0}
  fun pointer (t,(ring as {values,head,used}:'a pointer_ring),n) =
    if n= !used then NONE else let
      val _ = step ()
      val index = (!head+63-n) mod 64
    in case Array.sub(!values,index) of
        SOME(old,id) => if PolyML.pointerEq(t,old) then SOME id
          else pointer(t,ring,n+1)
      | NONE => raise CodecFailure (Internal "captured pointer hole") end
  fun remember_pointer ({values,head,used}:'a pointer_ring,t,id) = let
    val _ = if Array.length (!values)=0 then
      (values := Array.array(64,NONE);
       (!test_captured_store_probe) "ring-initialized") else ()
    val _ = Array.update(!values,!head,SOME(t,id))
    val _ = head := (!head+1) mod 64
  in used := Int.min(64,!used+1) end
  val _ = if not (!test_typed_keys_enabled) then () else let
    val name = {Thy="task18_private_intern_keys",Name="same"}
    val (table,first) = KernelSig.insert (name,()) KernelSig.empty_table
    val (table,_) = KernelSig.retire_name name table
    val (_,second) = KernelSig.insert (name,()) table
    fun wire id = OutputConst
      (KernelSig.seg_of id,KernelSig.name_of id,3)
    val result = KernelSig.epoch_of first<>KernelSig.epoch_of second
      andalso type_key_compare(TO(first,[1,2]),TO(second,[1,2]))<>EQUAL
      andalso term_key_compare(Const(first,3),Const(second,3))<>EQUAL
      andalso output_key_compare(wire first,wire second)=EQUAL
      andalso output_key_compare(OutputBound(0,1),OutputBound(0,2))<>EQUAL
      andalso output_key_compare(OutputType("s","n",[1,2]),
        OutputType("s","n",[2,1]))<>EQUAL
      andalso output_key_compare(OutputVar "0",OutputFree("0",0))<>EQUAL
      andalso output_key_compare(OutputApply(1,2),OutputAbs(1,2))<>EQUAL
  in test_typed_keys_result := SOME result end
  val types = dense_store ()
  val terms = dense_store ()
  val type_keys = ref (dempty type_key_compare)
  val term_keys = ref (dempty term_key_compare)
  val next_type = ref 0 and next_term = ref 0
  val type_depths = dense_store ()
  val type_pointers = pointer_ring ()
  val atom_pointers = pointer_ring ()
  val large_names = ref false
  fun trim 0 _ = [] | trim _ [] = []
    | trim n (x::xs) = x :: trim (n-1) xs
  fun add_type shape = case Redblackmap.peek(!type_keys,shape) of
      SOME id => id
    | NONE => let val id = !next_type
        val height = case shape of TV _ => 1 | TO(_,args) =>
          1 + foldl (fn (i,n) => Int.max(n,dense_sub(type_depths,i))) 0 args
        val _ = if height <= 4096 then () else identity_resource "type depth"
        val _ = deepest_type := Int.max(!deepest_type,height)
        val _ = (table id; table id; table id; cells 2)
      in next_type := id+1; type_keys := dadd shape id (!type_keys);
         dense_append(types,id,shape);
         dense_append(type_depths,id,height); id end
  fun ty depth t = let val _ = step () in
    if depth >= 4096 then identity_resource "type depth" else
    case pointer(t,type_pointers,0) of SOME id =>
      if dense_sub(type_depths,id) <= 4096-depth then id
      else identity_resource "type depth"
    | NONE => let
      val id = if Type.is_vartype t then let val name = Type.dest_vartype t
          in cells 1; ignore (bseq_guard "v" [name]);
             add_type (TV name) end
        else let
          val {Tyop,Args,...} = Type.dest_thy_typeid t
          val args = owned_map (ty (depth+1)) Args
          val _ = bseq_guard "t"
            (KernelSig.seg_of Tyop :: KernelSig.name_of Tyop ::
             number (KernelSig.epoch_of Tyop) :: owned_map number args)
        in cells 1; add_type (TO(Tyop,args)) end
      val _ = cells 65
      val _ = remember_pointer(type_pointers,t,id)
    in id end
  end
  fun type_shape id = (step (); dense_sub(types,id))
  fun term_shape id = (step (); dense_sub(terms,id))
  fun intern shape = case Redblackmap.peek(!term_keys,shape) of SOME id => id
    | NONE => let val id = !next_term
        val _ = (table id; table id; cells 2)
      in next_term := id+1; term_keys := dadd shape id (!term_keys);
         dense_append(terms,id,shape); id end
  (* Atoms get temporary ordinals, with a bounded pointer-only shortcut.
     No native term/type equality or ordering runs in the writer callback. *)
  fun atom term = let val _ = step () in
    case pointer(term,atom_pointers,0) of SOME id => id | NONE => let
      val _ = cells 1
      val shape = if is_var term then let val (name,typ) = dest_var term
            val _ = if size name > output then large_names := true else ()
          in Free(name,ty 0 typ) end
        else let val {Name,Ty,...} = Term.dest_thy_constid term
          in Const(Name,ty 0 Ty) end
      val id = !next_term
      val _ = next_term := id+1
      val _ = (table id; cells 67)
      val _ = dense_append(terms,id,shape)
      val _ = remember_pointer(atom_pointers,term,id)
    in id end
  end
  fun bound n =
    (cells 1; ignore (bseq_guard "B" [number n]); intern (Bound n))
  fun apply f x =
    (cells 1; ignore (bseq_guard "A" [number f,number x]);
     intern (Apply(f,x)))
  fun tycompare (a,b) = (step ();
    if a=b then EQUAL else case (type_shape a,type_shape b) of
        (TV x,TV y) => text_compare(x,y)
      | (TV _,_) => LESS | (_,TV _) => GREATER
      | (TO(x,xs),TO(y,ys)) => chain (symbol_compare(x,y))
          (fn () => lists tycompare (xs,ys)))
  fun abstraction (typ,body) =
    (cells 1; ignore (bseq_guard "L" [number typ,number body]);
     intern (Abs(typ,body)))
  fun same_var (left,right) = let
    val _ = step ()
    val (name,typ) = dest_var left
    val (other,other_typ) = dest_var right
  in text_compare(name,other)=EQUAL andalso
     tycompare(ty 0 typ,ty 0 other_typ)=EQUAL end
  fun checkpoint logical_depth =
    (step (); if logical_depth <= depth then
       deepest_term := Int.max(!deepest_term,logical_depth)
     else identity_resource "term depth")
  fun read term = Term.fold_raw_using checkpoint
    {var=atom,const=atom,bvar=bound,comb=fn (f,x) => apply f x,
     abs=fn (typ,body) => abstraction (ty 0 typ,body),same_var=same_var} term
  val hypotheses = owned_map read hs
  val conclusion = read c
  (* A binder's spelling is not part of the canonical identity. Only names
     reachable as FREE variables need the output bound, before comparison. *)
  val checked_names = ref (dempty Int.compare)
  fun check_names id = (step ();
    if dmem id (!checked_names) then () else
    (table (!next_term);
     checked_names := dadd id () (!checked_names);
     case term_shape id of Free(name,_) =>
         if size name <= output then () else identity_resource "output"
       | Apply(f,x) => (check_names f; check_names x)
       | Abs(_,body) => check_names body | _ => ()))
  val _ = if !large_names then List.app check_names (conclusion::hypotheses)
          else ()
  fun rank (Free _) = 0 | rank (Bound _) = 1 | rank (Const _) = 2
    | rank (Apply _) = 3 | rank (Abs _) = 4
  fun term_compare (a,b) = (step ();
    if a=b then EQUAL else let val x = term_shape a and y = term_shape b in
      if rank x <> rank y then Int.compare(rank x,rank y) else
      case (x,y) of
          (Free(n,t),Free(m,u)) => chain (text_compare(n,m))
            (fn () => tycompare(t,u))
        | (Bound i,Bound j) => Int.compare(i,j)
        | (Const(n,t),Const(m,u)) => chain (symbol_compare(n,m))
            (fn () => tycompare(t,u))
        | (Apply(f,x),Apply(g,y)) => chain (term_compare(f,g))
            (fn () => term_compare(x,y))
        | (Abs(t,x),Abs(u,y)) => chain (tycompare(t,u))
            (fn () => term_compare(x,y))
        | _ => raise CodecFailure (Internal "captured term comparator") end)
  fun dedup [] = [] | dedup [x] = [x]
    | dedup (x::(rest as y::_)) =
        (step (); if term_compare(x,y)=EQUAL then dedup rest else x::dedup rest)
  val _ = cells (4 * length hypotheses)
  val hypotheses = dedup (Listsort.sort term_compare hypotheses)
  fun emit_text () = let
  val _ = test_match_emits := !test_match_emits+1
  val _ = (!test_match_probe) "emit"
  val output_keys = ref (dempty output_key_compare)
  val definitions = ref []
  val next_output = ref 0 and output_bytes = ref 0
  val emitted_types = ref (dempty Int.compare)
  val emitted_terms = ref ([] : (int * int list * int) list)
  fun emit_node make_key tag fields = let
    (* The unchanged guard prepays the output envelope/field metadata before
       constructing a typed key. Duplicate attempts retain its virtual fees. *)
    val length = bseq_guard tag fields
    val key = make_key ()
  in case Redblackmap.peek(!output_keys,key) of SOME id => id
    | NONE => let
        val text = sequence tag fields
        val amount = decimal_width length + 1 + length
        val _ = if amount <= output - !output_bytes then ()
          else identity_resource "output"
        val id = !next_output
        val _ = (table id; cells 3)
      in next_output := id+1; output_bytes := !output_bytes+amount;
         output_keys := dadd key id (!output_keys);
         definitions := text :: !definitions; id end
  end
  fun emit_type t = (step (); cells 8;
    case Redblackmap.peek(!emitted_types,t) of SOME id => id | NONE => let
      val id = case type_shape t of TV name =>
          emit_node (fn () => OutputVar name) "v" [name]
        | TO(id,args) => let
            (* Keep each old number reservation immediately after its child.
               IDs and decimal fields use at most 128 bytes per argument,
               prepaid by the original owned_map/number pair. No duplicate
               pair list or uncharged conversion frontier is retained. *)
            val ids = owned_map (fn arg => let
              val id = emit_type arg
              val _ = cells 1
            in id end) args
            val fields = KernelSig.seg_of id :: KernelSig.name_of id ::
              map decimal_text ids
          in emit_node (fn () => OutputType
               (KernelSig.seg_of id,KernelSig.name_of id,ids)) "t" fields
          end
      val _ = table (!next_type)
    in emitted_types := dadd t id (!emitted_types); id end)
  fun env_type 0 (t::_) = t
    | env_type n (_::rest) = (step (); env_type (n-1) rest)
    | env_type _ [] = raise CodecFailure (Internal "captured bound scope")
  fun prior _ _ [] = NONE
    | prior t env ((old,saved,id)::rest) =
        (step (); if old=t andalso PolyML.pointerEq(env,saved) then SOME id
          else prior t env rest)
  fun emit env t = (step (); cells 8;
    case prior t env (!emitted_terms) of SOME id => id | NONE => let
      val id = case term_shape t of
          Free(name,typ) => let
            val id = emit_type typ
            val text = number id
          in emit_node (fn () => OutputFree(name,id)) "F" [name,text] end
        | Bound n => let
            val index = number n
            val id = emit_type(env_type n env)
            val typ = number id
          in emit_node (fn () => OutputBound(n,id)) "B" [index,typ] end
        | Const(id,typ) => let
            val t = emit_type typ
            val text = number t
            val thy = KernelSig.seg_of id and name = KernelSig.name_of id
          in emit_node (fn () => OutputConst(thy,name,t)) "C"
               [thy,name,text] end
        | Apply(f,x) => let
            val f = emit env f
            val ft = number f
            val x = emit env x
            val xt = number x
          in emit_node (fn () => OutputApply(f,x)) "A" [ft,xt] end
        | Abs(typ,body) => let val typ' = emit_type typ
              val _ = cells 1
              val body' = emit (typ::env) body
              val tt = number typ' and bt = number body'
            in emit_node (fn () => OutputAbs(typ',body')) "L" [tt,bt] end
      (* Only fully emitted nodes may shortcut later canonical traversal. *)
      val _ = cells 66
      val _ = emitted_terms := (t,env,id) :: trim 63 (!emitted_terms)
    in id end)
  val hypotheses = owned_map (number o emit []) hypotheses
  val conclusion = number (emit [] conclusion)
  val _ = cells (length (!definitions))
  val definitions = rev (!definitions)
  val nodes_length = text_length "nodes" definitions
  val hyp_length = text_length "hyp" hypotheses
  val _ = sequence_length "goal-dag"
    [nodes_length,hyp_length,size conclusion]
  (* Each bseq reserves all framed strings and concatenation buffers before
     construction; cumulative reservations include overlapping temporaries. *)
  in bseq "goal-dag" [bseq "nodes" definitions,
       bseq "hyp" hypotheses,conclusion] end
in case backend of NONE => emit_text () | SOME finish =>
     (* Optional backend record: a denial uses this same reader's emitter.
        No work/scratch counters are reset when matching is unavailable. *)
     if not (optional_cells 8) then emit_text () else
       finish {hypotheses=hypotheses,conclusion=conclusion,
         type_count= !next_type,term_count= !next_term,
         term_depth= !deepest_term,
         type_depth= !deepest_type,type_shape=type_shape,term_shape=term_shape,
         step=step,cells=cells,room=room,bytes=bytes,text_compare=text_compare,
         emit=emit_text}
end
fun captured_goal_text_budgeted_with limits goal =
  captured_goal_with NONE limits goal
fun captured_goal_text_with
      ({visits,scan,output} :
       {visits:int,scan:IntInf.int,output:int}) goal =
  captured_goal_text_budgeted_with
    {visits=visits,scan=scan,output=output,depth=4096,
     scratch=IntInf.min (268435456,4096+1024*IntInf.fromInt output)} goal
fun captured_goal_text goal =
  captured_goal_text_with captured_identity_limits goal
fun goal_text goal = captured_goal_text goal

(* Successful identity memoization belongs to the serialized context.
   Resolver callbacks are observationally pure over original immutable data;
   they force only complete retryable memo values, before numeric shards. *)
datatype captured_fact_state =
    Available of (unit ref * (term list * term -> string)) option
  | Demanded of unit ref option
  | Adopted of {statement:string,identity:string}
type fact = {identity:string Susp.susp,statement:string Susp.susp,
             emit_identity:unit -> string,
             theorem:thm,pure:bool,memo:captured_fact_state ref}
fun force_identity (fact : fact) = Susp.force (#identity fact)
fun force_statement (fact : fact) = Susp.force (#statement fact)

(* Install a backend only on a previously untouched fact. The original
   suspensions still own success/retry behavior. On mismatch that backend
   must use its same normalized reader's original emitter. An interrupted
   request never leaves an installed backend for a later ordinary demand. *)
fun with_captured_match_request (fact:fact) render =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => case !(#memo fact) of Available NONE => let
      val cookie = ref ()
      val _ = #memo fact := Available (SOME(cookie,render cookie))
      val outcome = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original
          (fn _ => force_identity fact)) ()
      val _ = case !(#memo fact) of Adopted _ => ()
        | _ => #memo fact := Demanded NONE
    in Exn.release outcome end
    | _ => Thread_Attributes.with_attributes original
        (fn _ => force_identity fact))

(* Routing hints only: full exact identity equality remains authoritative.
   Views avoid copying a large statement merely to find its captured name. *)
fun identity_frames expected text = let
  exception Bad
  val size = Substring.size text
  fun field start = let
    fun digits i n =
      if i >= size then raise Bad else
      case Substring.sub (text,i) of
          #":" => if i=start then raise Bad else (i+1,n)
        | c => if c < #"0" orelse c > #"9" then raise Bad else let
            val d = Char.ord c - Char.ord #"0"
            val _ = if (i>start andalso Substring.sub(text,start)= #"0") orelse
              n > (size-d) div 10 then raise Bad else ()
          in digits (i+1) (10*n+d) end
    val (body,n) = digits start 0
    val _ = if n <= size-body then () else raise Bad
  in (Substring.slice(text,body,SOME n),body+n) end
  fun fields 0 at values = if at=size then SOME (rev values) else NONE
    | fields n at values = let val (value,next) = field at
      in fields (n-1) next (value::values) end
in fields expected 0 [] handle Bad => NONE end
fun saved_name_view text = case identity_frames 4 text of
    SOME [tag,_,name,_] =>
      if Substring.compare(tag,Substring.full "saved-premise")=EQUAL then
        SOME (Substring.string name) else NONE
  | _ => NONE
fun captured_identity_name text = saved_name_view (Substring.full text)
fun captured_document_name text =
  case identity_frames 5 (Substring.full text) of
    SOME [tag,_,_,subject,_] =>
      if Substring.compare(tag,Substring.full "document")<>EQUAL then NONE else
      (case identity_frames 2 subject of SOME [saved,fact] =>
         if Substring.compare(saved,Substring.full "saved")=EQUAL then
           saved_name_view fact else NONE
       | _ => NONE)
  | _ => NONE

datatype context = Context of
  {environment : Context.t, generation : IntInf.int,
   namespace : (string * PolyML.NameSpace.Values.value) list option,
   namespace_generation : hhAuthority.namespace_fence option,
   compatibility : string, schema : string,
   names : (string, fact) Redblackmap.dict,
   identities : string -> bool option,
   background_oracles : string list}
datatype captured_binding_authority = CapturedBindingAuthority of
  {scope:unit ref,descriptor:int,context:context}
datatype captured_binding_match = CapturedBindingMatch of
  {scope:unit ref,authority:captured_binding_authority,
   context:context,environment:Context.t,generation:IntInf.int,
   theorem:thm,memo:captured_fact_state ref,cookie:unit ref,
   name:string,descriptor:int,goal:int,statement:string,identity:string}

fun test_match_rewrite
    (CapturedBindingMatch {scope,authority,context,environment,generation,
      theorem,memo,cookie,name,descriptor,goal,statement,identity}) =
  let val mode = !test_match_corruption in CapturedBindingMatch
    {scope=if mode=1 then ref () else scope,
     authority=if mode=7 then CapturedBindingAuthority
       {scope=ref (),descriptor=descriptor,context=context} else authority,
     context=context,environment=environment,
     generation=if mode=8 then generation+1 else generation,
     theorem=if mode=3 then REFL boolSyntax.T else theorem,
     memo=memo,cookie=if mode=2 then ref () else cookie,
     name=if mode=4 then name^"!" else name,
     descriptor=if mode=5 then descriptor+1 else descriptor,
     goal=if mode=6 then goal+1 else goal,
     statement=statement,identity=identity} end
(* A namespace value object is the exact runtime binding, not its printed
   value. Capturing all values is deliberately stricter than theorem-only
   comparison. Unsupported or oversized namespace snapshots disable the
   authority seam without disabling in-memory learning. *)
fun namespace_snapshot () = let
  val entries = List.filter (fn (name,_) => name <> "it")
    (#allVal PolyML.globalNameSpace ())
  fun charge ((name,_),(count,bytes)) =
    if count >= 65536 orelse size name > 16777216-bytes-64 then
      raise Size else (count+1,bytes+size name+64)
  val _ = foldl charge (0,0) entries
in SOME entries end
handle Interrupt => raise Interrupt | _ => NONE
fun same_namespace ([],[]) = true
  | same_namespace ((name,value)::xs,(other,other_value)::ys) =
      name=other andalso PolyML.pointerEq (value,other_value) andalso
      same_namespace (xs,ys)
  | same_namespace _ = false
fun namespace_matches (SOME saved) =
      (case namespace_snapshot () of SOME now => same_namespace(saved,now)
       | NONE => false)
  | namespace_matches NONE = false
fun namespace_generation_matches NONE = false
  | namespace_generation_matches (SOME saved) =
      hhAuthority.namespace_fence_current saved
fun namespace_generation_extendable NONE = false
  | namespace_generation_extendable (SOME fence) =
      hhAuthority.namespace_fence_extendable fence
fun current_context (Context {environment,...}) =
  PolyML.pointerEq (environment,Context.snapshot ())
fun live_context (ctx as Context {generation,...}) =
  current_context ctx andalso generation = Context.mutation_serial ()
(* Only the private exact matcher may issue this witness. It is tied to
   the original fact, its one pending request and the certified owner. The
   single publication fills both original suspensions through their thunks;
   no borrowed wire view or recipe ID is stored in the fact. *)
fun adopt_captured_binding argument =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn _ => let
      val {current,expected_scope,context=ctx,name,descriptor,goal,
        fact=(fact:fact),cookie,
        proof=CapturedBindingMatch {scope,authority,context,environment,
          generation,theorem,memo,cookie=saved_cookie,name=saved_name,
          descriptor=saved_descriptor,goal=saved_goal,statement,identity}} =
        argument
      val _ = current ()
      val CapturedBindingAuthority
        {scope=authority_scope,descriptor=authorized,context=owner} = authority
      val Context {environment=expected_environment,
                   generation=expected_generation,...} = ctx
      val pending = case !(#memo fact) of Demanded (SOME active) =>
          PolyML.pointerEq(active,cookie)
        | _ => false
      val valid = pending andalso
        PolyML.pointerEq(scope,expected_scope) andalso
        PolyML.pointerEq(authority_scope,expected_scope) andalso
        PolyML.pointerEq(context,ctx) andalso PolyML.pointerEq(owner,ctx)
        andalso PolyML.pointerEq(environment,expected_environment) andalso
        generation=expected_generation andalso
        PolyML.pointerEq(theorem,#theorem fact) andalso
        PolyML.pointerEq(memo,#memo fact) andalso
        PolyML.pointerEq(saved_cookie,cookie) andalso
        codec_string_compare(name,saved_name)=EQUAL andalso
        descriptor=saved_descriptor andalso descriptor=authorized andalso
        goal=saved_goal andalso live_context ctx
      val _ = if valid then () else
        raise CodecFailure (Internal "captured binding match scope")
      val _ = (!test_match_probe) "before-publish"
      val _ = current ()
      val _ = #memo fact := Adopted {statement=statement,identity=identity}
      val _ = test_match_adopted := !test_match_adopted+1
      val _ = (!test_match_probe) "published"
    in () end)

fun captured_theorem (Context {names, ...}) name =
  Option.map #theorem (Redblackmap.peek (names, name))
fun context {environment, compatibility, schema, facts} =
  let
    val generation = Context.mutation_serial ()
    val namespace_generation = hhAuthority.capture_namespace_fence ()
    val _ = if compatibility <> "" andalso schema <> "" then () else
      raise ERR "context" "empty exact compatibility descriptor or schema"
    val _ = if PolyML.pointerEq (environment, Context.snapshot ()) then ()
      else raise ERR "context" "capture environment is not current"
    fun insert ((name, theorem), names) =
      let
        val _ = if name <> "" andalso not (dmem name names) andalso
          uptodate_thm theorem then () else
          raise ERR "context" "duplicate/empty name or stale theorem"
        (* A saved binding is not identified by its statement alone.  The
           caller's exact descriptor binds its revision and closure. *)
        val goal = dest_thm theorem
        val memo = ref (Available NONE)
        fun emit_statement () = case !memo of
            Adopted {statement,...} => statement
          | Available (SOME(cookie,render)) =>
              (memo := Demanded (SOME cookie); render goal)
          | _ => (memo := Demanded NONE; captured_goal_text goal)
        val statement = Susp.delay emit_statement
        fun emit_identity () = let
          val _ = case !memo of Available NONE => memo := Demanded NONE
            | _ => ()
          val text = Susp.force statement
        in case !memo of Adopted {identity,...} => identity
          | _ => identity_sequence (#output captured_identity_limits)
              "saved-premise" [compatibility,name,text] end
        val identity = Susp.delay emit_identity
        val is_pure = pure (concl theorem)
      in dadd name {identity=identity,statement=statement,
           emit_identity=fn () => Susp.force identity,
           theorem=theorem,pure=is_pure,memo=memo} names end
    val names = foldl insert (dempty codec_string_compare) facts
    fun identities external = case captured_identity_name external of
        NONE => NONE
      | SOME name => case Redblackmap.peek (names,name) of NONE => NONE
        | SOME fact => if codec_string_compare
            (external,force_identity fact)=EQUAL then SOME (#pure fact)
          else NONE
    val background_oracles = unique codec_string_compare
      (List.concat (map (fn (_, theorem) =>
        #1 (Tag.dest_tag (tag theorem))) facts))
    val _ = if PolyML.pointerEq (environment,Context.snapshot ()) andalso
      generation = Context.mutation_serial () then ()
      else raise ERR "context" "capture changed during construction"
  in Context {environment = environment, generation = generation,
       namespace = NONE,
       namespace_generation = namespace_generation,
       compatibility = compatibility, schema = schema,
       names = names,
       identities = identities, background_oracles = background_oracles} end
(* Persistence-capable capture is explicit: ordinary contexts and ranking
   never scan or retain the ML namespace. *)
fun persistence_context args = let
  val namespace_generation = hhAuthority.capture_namespace_fence ()
  val namespace = namespace_snapshot ()
  val ctx as Context {environment,generation,compatibility,schema,names,
                      identities,background_oracles,...} = context args
  val valid = namespace_matches namespace andalso
    namespace_generation_matches namespace_generation andalso live_context ctx
  val namespace = if valid then namespace else NONE
  val namespace_generation = if valid then namespace_generation else NONE
in Context {environment=environment,generation=generation,namespace=namespace,
     namespace_generation=namespace_generation,compatibility=compatibility,
     schema=schema,names=names,identities=identities,
     background_oracles=background_oracles} end

(* Promote only the exact context that was built under the same observed
   namespace generation. The namespace scan occurs only at promotion. *)
fun persistence_context_of
    (ctx as Context {environment,generation,namespace_generation,
                     compatibility,schema,names,identities,
                     background_oracles,...}) =
  if not (live_context ctx) orelse
     not (namespace_generation_matches namespace_generation) then NONE
  else let
    val namespace = namespace_snapshot ()
    val valid = namespace_matches namespace andalso
      namespace_generation_matches namespace_generation andalso live_context ctx
  in if valid then SOME (Context {environment=environment,
       generation=generation,namespace=namespace,
       namespace_generation=namespace_generation,compatibility=compatibility,
       schema=schema,names=names,identities=identities,
       background_oracles=background_oracles}) else NONE end

fun capture_authority recorder
    (ctx as Context {compatibility,schema,namespace,namespace_generation,...}) =
  if not (live_context ctx) orelse
     not (namespace_generation_matches namespace_generation) orelse
     not (namespace_matches namespace) orelse
     not (namespace_generation_matches namespace_generation) orelse
     not (live_context ctx) then NONE else let
    val result = hhAuthority.capture recorder
      {compatibility=compatibility,schema=schema}
    val fresh = case result of NONE => false
      | SOME token => Option.isSome (hhAuthority.descriptor token)
  in if fresh andalso live_context ctx andalso
        namespace_generation_matches namespace_generation andalso
        namespace_matches namespace andalso
        namespace_generation_matches namespace_generation andalso
        live_context ctx then result else NONE end
fun rebase_context
    (Context {environment = old, compatibility, schema, names, identities,
              background_oracles,namespace,namespace_generation,...})
    {environment, equivalent} =
  let val generation = Context.mutation_serial ()
  in if PolyML.pointerEq (environment, Context.snapshot ()) andalso
        equivalent old environment andalso
        PolyML.pointerEq (environment, Context.snapshot ()) andalso
        generation = Context.mutation_serial () then
       Context {environment = environment, generation = generation,
                namespace = namespace,
                namespace_generation = namespace_generation,
                compatibility = compatibility, schema = schema, names = names,
                identities = identities,
                background_oracles = background_oracles}
     else raise ERR "rebase_context" "captured environment changed" end

fun extend_context
    (ctx as Context {environment, compatibility, schema, names, namespace,
                     namespace_generation, ...}) extra =
  let
    val generation_at_start = Context.mutation_serial ()
    val _ = if current_context ctx then ()
      else raise ERR "extend_context" "capture environment is not current"
    val existing = map (fn (name, fact : fact) => (name, #theorem fact))
      (dlist names)
    fun addition ((name, theorem), (seen, added)) =
      if dmem name seen then
        raise ERR "extend_context" "duplicate added name"
      else case Redblackmap.peek (names, name) of
          NONE => (dadd name () seen, (name, theorem) :: added)
        | SOME fact =>
            if PolyML.pointerEq (#theorem fact, theorem) andalso
               uptodate_thm theorem then (dadd name () seen, added)
            else raise ERR "extend_context" "changed captured binding"
    val (_, added) = foldl addition (dempty codec_string_compare, []) extra
    val generation_ok = live_context ctx andalso
      namespace_generation_extendable namespace_generation
    val namespace_ok = generation_ok andalso namespace_matches namespace
      andalso namespace_generation_extendable namespace_generation
    val extended = context {environment = environment,
      compatibility = compatibility, schema = schema,
      facts = existing @ rev added}
    val _ = if current_context ctx andalso
      generation_at_start = Context.mutation_serial () then ()
      else raise ERR "extend_context" "capture changed during extension"
    val Context {environment,generation,compatibility,schema,names,identities,
                 background_oracles,...} = extended
    val namespace_ok = namespace_ok andalso live_context ctx andalso
      namespace_generation_extendable namespace_generation andalso
      namespace_matches namespace andalso
      namespace_generation_extendable namespace_generation
    val generation_ok = generation_ok andalso live_context ctx andalso
      namespace_generation_extendable namespace_generation andalso
      (case namespace of NONE => true | SOME _ => namespace_ok)
    val namespace = if namespace_ok then namespace else NONE
    val namespace_generation =
      if generation_ok then namespace_generation else NONE
  in Context {environment=environment,generation=generation,
       namespace=namespace,namespace_generation=namespace_generation,
       compatibility=compatibility,schema=schema,names=names,
       identities=identities,background_oracles=background_oracles} end

fun fact_identity (Context {names, ...}) name =
  Option.map force_identity (Redblackmap.peek (names, name))

val limits = {observations = 8192, documents = 8192, features = 512,
  premises = 128, incidences = 4096, total_incidences = 16777216,
  payload_bytes = 134217728, increment = 8192}
datatype rejection = Invalid of string | Limit of string | StaleEpoch
exception Reject of rejection
fun require b why = if b then () else raise Reject (Invalid why)
fun bound b why = if b then () else raise Reject (Limit why)
fun feature_set features =
  let
    fun insert (s, (table, bytes)) =
      if dmem s table then (table, bytes) else
        (bound (Redblackmap.numItems table < #features limits)
           "distinct features per observation";
         bound (bytes + size s <= #payload_bytes limits)
           "feature payload bytes";
         (dadd s () table, bytes + size s))
    val (table, _) = foldl insert (dempty codec_string_compare, 0) features
  in map #1 (dlist table) end
datatype subject = Anonymous | Saved of string

fun subject_identity (Context {names, ...}) subject goal =
  case subject of
    Anonymous => (sequence "anonymous" [goal_text goal], NONE)
  | Saved name =>
      (case Redblackmap.peek (names, name) of
        NONE => raise Reject (Invalid ("unknown saved subject: " ^ name))
      | SOME fact =>
          if goal_text goal = force_statement fact then
            (sequence "saved" [force_identity fact], SOME (force_identity fact))
          else raise Reject (Invalid "saved subject statement differs"))

fun document_identity (ctx as Context {compatibility, schema, ...})
    {subject, goal, features} =
  (let val (identity, _) = subject_identity ctx subject goal
   in sequence "document"
     [compatibility, schema, identity,
      sequence "features" (unique codec_string_compare features)] end)
  handle Reject (Invalid why) => raise ERR "document_identity" why
       | Reject _ => raise ERR "document_identity" "invalid subject"

(* Both entry points validate before returning context-owned metadata.
   Supplied callers retain eager feature normalization; captured inputs may
   defer that pure normalization until the original document is requested. *)
fun captured_binding_info deferred
    (ctx as Context {compatibility,schema,...}) lookup theorem = let
  val generation_at_start = Context.mutation_serial ()
  val _ = if current_context ctx then () else
    raise ERR "captured_binding" "capture environment is not current"
  fun same_goal (fact : fact) theorem =
    codec_string_compare (force_statement fact,
      captured_goal_text (dest_thm theorem))=EQUAL
  val result = case lookup () of
      SOME (fact : fact) => if uptodate_thm theorem andalso
        (PolyML.pointerEq (#theorem fact,theorem) orelse
         same_goal fact theorem) then let
        val identity = #emit_identity fact
        fun document features = let
          val normalized = if deferred then let
              val fs = Susp.delay (fn () => unique String.compare features)
            in fn () => Susp.force fs end
            else let val fs = unique String.compare features
            in fn () => fs end
          in fn () => let
            val limit = #output captured_identity_limits
          in identity_sequence limit "document" [compatibility,schema,
            identity_sequence limit "saved" [identity ()],
            identity_sequence limit "features" (normalized ())] end end
      in SOME {theorem= #theorem fact,pure= #pure fact,
               identity=identity,document=document} end else NONE
    | NONE => NONE
  val _ = if current_context ctx andalso
    generation_at_start=Context.mutation_serial () then () else
    raise ERR "captured_binding" "capture changed during lookup"
in result end

(* Preserve the public binding seam, including its original eager sorting. *)
fun captured_binding (ctx as Context {names,...}) {name,theorem} =
  Option.map (fn {identity,document,...} =>
    {identity=identity,document=document})
    (captured_binding_info false ctx
      (fn () => Redblackmap.peek (names,name)) theorem)

(* Missing names retain the captured preparation's original skip behavior.
   A present name receives the same currentness and fallback goal checks as
   captured_binding. Its winning theorem pointer governs metadata reuse. *)
fun captured_input (ctx as Context {names,...}) {name,theorem} =
  case Redblackmap.peek (names,name) of NONE => NONE
  | found => captured_binding_info true ctx (fn () => found) theorem

fun captured_saved_document
    (ctx as Context {compatibility, schema, names, ...})
    {name, theorem, features} = let
  val generation_at_start = Context.mutation_serial ()
  val _ = if current_context ctx then () else
    raise ERR "captured_saved_document" "capture environment is not current"
  val result = case Redblackmap.peek (names, name) of
      SOME fact => if PolyML.pointerEq (#theorem fact, theorem) andalso
        uptodate_thm theorem then SOME (sequence "document"
          [compatibility, schema, sequence "saved" [force_identity fact],
           sequence "features" (unique codec_string_compare features)])
        else NONE
    | NONE => NONE
  val _ = if current_context ctx andalso
    generation_at_start = Context.mutation_serial () then () else
    raise ERR "captured_saved_document" "capture changed during lookup"
in result end

(* Canonical identities have one representation-independent exact boundary.
   The Text instance preserves ordinary construction and public byte APIs. *)
datatype identity = TextIdentity of string
  | CheckedIdentity of identity_owner * int
and identity_owner = IdentityOwner of
  {context:context,token:unit ref,length:int -> int,text:int -> string,
   compare:int * int -> order,compare_text:int * string -> order,
   binding:int -> {name:string,theorem:Thm.thm,pure:bool} option,
   saved:int -> {subject:identity,raw_features:string list} option,
   current:unit -> unit,
   reserve:int -> bool,release:int -> unit}
fun identity_from_text value = TextIdentity value
fun identity_text (TextIdentity value) = value
  | identity_text (CheckedIdentity(IdentityOwner {text,...},i)) = text i
fun identity_literal (TextIdentity value) = SOME value
  | identity_literal (CheckedIdentity _) = NONE
fun identity_length (TextIdentity value) = size value
  | identity_length (CheckedIdentity(IdentityOwner {length,...},i)) = length i
val identity_size = identity_length
fun same_identity_owner (IdentityOwner {token=a,...},
                         IdentityOwner {token=b,...}) = PolyML.pointerEq(a,b)
fun identity_compare (TextIdentity a,TextIdentity b) =
      codec_string_compare(a,b)
  | identity_compare (CheckedIdentity(a as IdentityOwner {compare,...},i),
                      CheckedIdentity(b,j)) =
      if same_identity_owner(a,b) then
        if i=j then EQUAL else compare(i,j)
      else let
        (* Release the first cursor before entering the second owner's lock.
           Ordinary cross-owner operations may render prevalidated bytes. *)
        val text=identity_text(CheckedIdentity(a,i))
        val IdentityOwner {compare_text,...}=b
      in case compare_text(j,text) of LESS=>GREATER | GREATER=>LESS
        | EQUAL=>EQUAL end
  | identity_compare (CheckedIdentity(IdentityOwner {compare_text,...},i),
                      TextIdentity text) = compare_text(i,text)
  | identity_compare (TextIdentity text,
                      CheckedIdentity(IdentityOwner {compare_text,...},i)) =
      (case compare_text(i,text) of LESS=>GREATER | GREATER=>LESS
        | EQUAL=>EQUAL)
fun identity_framed_length value = let val n=identity_length value
  in decimal_width n+1+n end
fun identity_key_from_text (document,premises) =
  (identity_from_text document,map identity_from_text premises)
fun identity_key_text (document,premises) =
  (identity_text document,map identity_text premises)
fun identity_lookup (ctx as Context {identities,...}) value = case value of
    TextIdentity text => identities text
  | CheckedIdentity(IdentityOwner {context,binding,...},i) =>
      if PolyML.pointerEq(ctx,context) then Option.map #pure (binding i)
      else identities (identity_text value)

type document = {key : identity, compatibility : string, schema : string,
                 subject_fact : identity option, features : int list}
type observation_key = identity * identity list
fun observation_compare ((d, ps), (e, qs)) =
  case identity_compare (d, e) of
      EQUAL => list_compare identity_compare (ps, qs)
    | order => order
datatype observation = Observation of
  {key : observation_key, document : document, premises : identity list,
   provenance : string, bytes : int, incidences : int}
datatype verified = Verified of observation | Unverified of rejection

fun make (ctx as Context {compatibility, schema, names, ...})
    {subject, goal, theorem, features, dependencies, original_count,
     definition, provenance} =
  let
    val generation_at_start = Context.mutation_serial ()
    val _ = require (not definition) "definition source"
    val _ = require (original_count >= 0 andalso original_count <= 20)
      "original dependency count outside 0..20"
    val _ = require (current_context ctx andalso uptodate_thm theorem)
      "proof capture context changed or stale theorem"
    val (hs, c) = goal
    val _ = require (List.all uptodate_term (c :: hs)) "stale goal term"
    val _ = require (aconv c (concl theorem) andalso
      List.all (fn h => List.exists (aconv h) hs) (hyp theorem))
      "proof does not establish the goal"
    val deps = case dependencies of SOME ds => ds
      | NONE => raise Reject (Invalid "broken dependency evidence")
    val _ = require (length deps <= original_count)
      "dependency evidence exceeds original count"
    val fs = feature_set features
    fun resolve name = case Redblackmap.peek (names, name) of
        SOME fact => force_identity fact
      | NONE => raise Reject (Invalid ("unresolved premise: " ^ name))
    val ps = unique codec_string_compare (map resolve deps)
    val ints = test_hash_set_at 0 (map hash_string fs)
    (* Charge exact feature occurrences, before hash collisions. *)
    val incidences = length fs * length ps
    val _ = bound (incidences <= #incidences limits)
      "incidences per observation"
    val (subject_key, subject_fact) = subject_identity ctx subject goal
    val doc_key = sequence "document"
      [compatibility, schema, subject_key, sequence "features" fs]
    val key = identity_key_from_text (doc_key,ps)
    (* Exact keys are structured/shared, not flattened copies of all premise
       statements. Charge each document/premise identity once in add. *)
    val bytes = 8 * (1 + length ps) + size (frame provenance)
    val _ = bound (bytes + size doc_key +
      foldl (fn (p, n) => size p + n) 0 ps <= #payload_bytes limits)
      "semantic payload bytes"
    val _ = require (current_context ctx andalso
      generation_at_start = Context.mutation_serial ())
      "proof capture context changed"
  in Verified (Observation {key = key,
       document = {key = identity_from_text doc_key,
                   compatibility = compatibility,
                   schema = schema,
                   subject_fact = Option.map identity_from_text subject_fact,
                   features = ints},
       premises = map identity_from_text ps, provenance = provenance,
       bytes = bytes,
       incidences = incidences}) end
  handle Reject r => Unverified r

fun human (ctx as Context {background_oracles, ...})
    {subject, theorem, features, dependencies, original_count,
               definition, provenance} =
  if size provenance > #payload_bytes limits then
    Unverified (Limit "provenance payload bytes")
  else if not (List.all (fn name => name = "DISK_THM" orelse
      List.exists (equal name) background_oracles)
      (#1 (Tag.dest_tag (tag theorem)))) then
    Unverified (Invalid "human theorem introduced an oracle tag")
  else make ctx
    {subject = subject, goal = dest_thm theorem, theorem = theorem,
     features = features,
     dependencies = dependencies, original_count = original_count,
     definition = definition, provenance = sequence "human" [provenance]}
  handle CodecFailure (Resource why) => Unverified (Limit why)
fun checked (ctx as Context {environment, names, ...})
    {subject, result, features, provenance} =
  let
    val _ = bound (size provenance <= #payload_bytes limits)
      "provenance payload bytes"
    val _ = require (PolyML.pointerEq
      (environment, hhReconstruct.checked_result_context result))
      "checked replay belongs to another capture context"
    val background = hhReconstruct.checked_result_background_oracles result
    val oracles = #1 (Tag.dest_tag
      (tag (hhReconstruct.checked_result_theorem result)))
    val _ = require (List.all (fn name => name = "DISK_THM" orelse
      List.exists (equal name) background) oracles)
      "checked replay introduced an oracle tag"
    val pairs = hhReconstruct.checked_result_premises result
    fun same (name, theorem) = case Redblackmap.peek (names, name) of
        NONE => false
      | SOME fact =>
          goal_text (dest_thm theorem) = force_statement fact
          andalso
          Tag.dest_tag (tag theorem) = Tag.dest_tag (tag (#theorem fact))
    val _ = require (List.all same pairs) "checked premise changed"
  in make ctx
    {subject = subject, goal = hhReconstruct.checked_result_goal result,
     theorem = hhReconstruct.checked_result_theorem result,
     features = features, dependencies = SOME (map #1 pairs),
     original_count = length pairs, definition = false,
     provenance = sequence "checked-minimized" [provenance]} end
  handle Reject r => Unverified r
       | CodecFailure (Resource why) => Unverified (Limit why)

(* Ordinary rows retain persistent trees. Restored rows may publish compact
   immutable bases; their sparse patch stores absolute values, including
   zero tombstones. Updates never copy or convert the complete base. *)
datatype count_frequencies = CountTree of (int,int) Redblackmap.dict
  | CountFlat of {keys:int vector,values:int vector,
                  patch:(int,int) Redblackmap.dict}
type counts = {total : int, frequencies : count_frequencies}
fun fold_count_frequencies visit initial frequencies = case frequencies of
    CountTree table=>Redblackmap.foldl visit initial table
  | CountFlat {keys,values,patch}=>let
      val position=ref 0
      val size=Vector.length keys
      fun emit i acc=visit(Vector.sub(keys,i),Vector.sub(values,i),acc)
      fun emit_before key acc=if !position<size andalso
          Vector.sub(keys,!position)<key then let
          val i= !position
          val _=position:=i+1
        in emit_before key (emit i acc) end else acc
      fun overlay(key,value,acc)=let
        val acc=emit_before key acc
        val _=if !position<size andalso
            Vector.sub(keys,!position)=key then position:= !position+1
          else ()
      in if value=0 then acc else visit(key,value,acc) end
      val merged=Redblackmap.foldl overlay initial patch
      fun rest acc=if !position=size then acc else let
          val i= !position
          val _=position:=i+1
        in rest(emit i acc) end
    in rest merged end
fun list_count_frequencies (CountTree table)=dlist table
  | list_count_frequencies frequencies =
      rev(fold_count_frequencies
        (fn(key,value,xs)=>(key,value)::xs) [] frequencies)
fun base_count keys values key = let
  fun seek first last=if first=last then 0 else let
    val middle=first+(last-first) div 2
  in case Int.compare(key,Vector.sub(keys,middle)) of
      EQUAL=>Vector.sub(values,middle)
    | LESS=>seek first middle | GREATER=>seek(middle+1)last end
in seek 0 (Vector.length keys) end
type entry = {observation : observation, provenance : (string, unit)
  Redblackmap.dict, reason : string option, effective : identity list}
type doc_state = {document : document, active : int}
type lineage = unit ref
datatype state = State of
  {context : context, lineage : lineage, epoch : IntInf.int,
   observations : (observation_key, entry) Redblackmap.dict,
   documents : (identity, doc_state) Redblackmap.dict,
   premise_ids : (identity, unit) Redblackmap.dict,
   counts : (identity, counts) Redblackmap.dict,
   df : (int, int) Redblackmap.dict, ndocs : int, active : int,
   bytes : int, incidences : int}
type work = {observations : int, premises : int, cells : int,
             features : int, library : int}
datatype outcome = Accepted | Duplicate | Rejected of rejection
  | Incompatible of string | Reset
  | Recontextualized of {activated : int, deactivated : int, inactive : int}
type transition = {state : state, outcome : outcome, work : work}
val no_work : work =
  {observations = 0, premises = 0, cells = 0, features = 0, library = 0}
fun empty ctx = State {context = ctx, lineage = ref (), epoch = 0,
  observations = dempty observation_compare,
  documents = dempty identity_compare,
  premise_ids = dempty identity_compare,
  counts = dempty identity_compare, df = dempty Int.compare,
  ndocs = 0, active = 0, bytes = 0, incidences = 0}
fun epoch (State {epoch, ...}) = epoch
fun lineage (State {lineage, ...}) = lineage
type weak_lineage = lineage option ref
fun weak_lineage owner = Weak.weak (SOME owner)
fun get_lineage weak = !weak
fun touch_lineage owner = Weak.touch owner
fun usage (State {observations, documents, active, bytes, incidences, ...}) =
  {observations = Redblackmap.numItems observations,
   documents = Redblackmap.numItems documents, active = active,
   payload_bytes = bytes, incidences = incidences}
fun status (ctx as Context {compatibility, schema, identities, ...})
    (Observation {document, premises, ...}) =
  if codec_string_compare (#schema document,schema) <> EQUAL then
    SOME "feature schema changed"
  else if codec_string_compare (#compatibility document,compatibility) <> EQUAL
    then
    SOME "theory revision/closure or extraction context changed"
  else if (case #subject_fact document of NONE => false
      | SOME identity =>
          not (Option.isSome (identity_lookup ctx identity))) then
    SOME "saved subject unavailable or changed"
  else if not (List.all (Option.isSome o identity_lookup ctx) premises) then
    SOME "complete premise set unavailable"
  else NONE
fun effective ctx ps =
  List.filter (fn p => not (valOf (identity_lookup ctx p))) ps

(* Persistent maps path-copy only changed keys. Zero cells are removed.
   There are no vectors to copy and no eager IDF-weight rebuild. *)
val test_compact_enabled = ref false
val test_identity_room = ref (NONE : int option)
val test_identity_work_limit = ref (NONE : int option)
val test_identity_rank_cut = ref 0
val test_identity_seal_on_publish = ref false
val test_identity_stamp_cut = ref false
val test_identity_owner_cut = ref false
val test_identity_probe = ref (fn (_ : string) => ())
val test_identity_fill_output = ref false
val test_identity_view_refunded = ref false
val test_identity_chosen = ref 0
val test_identity_cleanups = ref ([] : (int * int * int) list)
val test_identity_report = ref
  {chosen=0,cleanups=[] : (int * int * int) list}
val test_packed_enabled = ref true
val codec_restore_noop = (fn (_ : int) => ())
val codec_restore_step = ref codec_restore_noop
val codec_probe_noop = (fn () => ())
val codec_restore_probe = ref codec_probe_noop
fun adjust amount key table =
  let val _ = (!codec_restore_step) 50
      val n = (case Redblackmap.peek (table, key) of
                  NONE => 0 | SOME n => n) + amount
  in if n = 0 then #1 (Redblackmap.remove (table, key))
     else dadd key n table end
fun adjust_count_frequencies amount features frequencies =
  case frequencies of CountTree table=>
      CountTree(foldl(fn(f,t)=>adjust amount f t) table features)
    | CountFlat {keys,values,patch}=>let
        fun one(key,patch)=let
          val _=(!codec_restore_step) 50
          val base=base_count keys values key
          val prior=Redblackmap.peek(patch,key)
          val value=(case prior of NONE=>base | SOME n=>n)+amount
        in if value=base then
            (case prior of NONE=>patch
             | SOME _=> #1(Redblackmap.remove(patch,key)))
          else dadd key value patch end
      in CountFlat{keys=keys,values=values,
           patch=foldl one patch features} end
fun update_counts amount ps fs counts = foldl (fn (p, table) =>
  let
    val old = case Redblackmap.peek (table, p) of
        NONE => {total = 0, frequencies = CountTree(dempty Int.compare)}
      | SOME c => c
    val total = #total old + amount
    val frequencies = adjust_count_frequencies amount fs (#frequencies old)
  in if total = 0 then #1 (Redblackmap.remove (table, p))
     else dadd p {total = total, frequencies = frequencies} table end)
  counts ps
(* Admission determines whether this document update is demanded. Share
   its activity/DF policy with the unpublished ordered publication builder. *)
fun update_document_state update_df (old : doc_state option) amount
    (doc : document) (df, ndocs) =
  let
    val old = case old of NONE => 0 | SOME d => #active d
    val next = old + amount
    val change = if old = 0 andalso next > 0 then 1
      else if old > 0 andalso next = 0 then ~1 else 0
    val df' = if change = 0 then df else update_df change (#features doc) df
  in ({document = doc, active = next}, df', ndocs + change) end
val test_lookup_plain = ref false
val test_lookup_reads = ref 0
val test_lookup_probe = ref (fn () => ())
val test_document_limit = ref (#documents limits)
fun test_lookup_read action =
  (test_lookup_reads := !test_lookup_reads+1;
   (!test_lookup_probe) (); action ())
fun update_document_with_old update_df (old : doc_state option) amount
    (doc : document) (documents, df, ndocs) = let
  val (next,df',ndocs') = update_document_state update_df old amount doc
    (df,ndocs)
in (dadd (#key doc) next documents,df',ndocs') end
fun update_document_with_df update_df amount (doc : document)
    (state as (documents, _, _)) =
  update_document_with_old update_df
    (test_lookup_read (fn () =>
      Redblackmap.peek (documents, #key doc))) amount doc state
fun update_document amount doc state = update_document_with_df
  (fn change => fn fs => fn df => foldl
    (fn (f,t) => adjust change f t) df fs) amount doc state

val test_retained_probe = ref (fn (_ : string) => ())
fun register_premises premises premise_ids = foldl
  (fn (p, (ids, n)) => if ((!test_retained_probe) (identity_text p); dmem p ids) then (ids, n)
    else (dadd p () ids, n + identity_framed_length p))
  (premise_ids, 0) premises

(* Keep admission policy shared; only unpublished decode supplies a staged
   premise registry. Ordinary updates retain the persistent registration. *)
fun document_lookup (documents, key) =
  {member = fn () => test_lookup_read (fn () => dmem key documents),
   entry = fn () => test_lookup_read
     (fn () => Redblackmap.peek (documents, key))}
fun cached_document_lookup (documents, key) = let
  (* The outer option distinguishes an unread entry from a missing one.
     Failed membership probes stay retryable, as with ordinary dmem. *)
  val old = ref NONE
  fun entry () = case !old of SOME result => result | NONE => let
    val result = test_lookup_read
      (fn () => Redblackmap.peek (documents, key))
    val _ = old := SOME result
  in result end
  fun member () = Option.isSome (entry ())
    handle Interrupt => raise Interrupt | _ => false
in {member = member, entry = entry} end
(* Admission policy is shared by ordinary persistent updates and the private
   monotone retained builder. Lookups stay lazy at their original positions;
   alternative storage never copies or reorders quota/classification policy. *)
val test_observation_limit = ref (#observations limits)
val test_payload_limit = ref (#payload_bytes limits)
val test_incidence_limit = ref (#total_incidences limits)
type admission_view =
  {context:context, epoch:IntInf.int, bytes:int, incidences:int,
   old_observation:unit -> entry option,
   observation_count:unit -> int, document_count:unit -> int,
   lookup_document:unit ->
     {member:unit -> bool, entry:unit -> doc_state option}}
type admission =
  {old:entry option, duplicate:bool, new_provenance:bool,
   premise_ids:(identity,unit) Redblackmap.dict, extra:int,
   reason:string option, ps:identity list,
   old_document:unit -> doc_state option}
fun decide_admission register classify
    {epoch=token,observation=obs as Observation
      {document,premises,provenance,bytes=obsbytes,incidences=obsinc,...}}
    ({context,epoch,bytes,incidences,old_observation,observation_count,
      document_count,lookup_document}:admission_view) : admission =
  let
    val _ = if token = epoch then () else raise Reject StaleEpoch
    val _ = (!codec_restore_step)
      (1 + 50 * length premises + 50 * length (#features document))
    val old = old_observation ()
    val duplicate = Option.isSome old
    val new_provenance = case old of NONE => true
      | SOME e => not (dmem provenance (#provenance e))
    val (premise_ids', premise_bytes) = register (duplicate,premises)
    val {member=document_member,entry=old_document} = lookup_document ()
    val extra = if not new_provenance then 0
      else if duplicate then size (frame provenance)
      else obsbytes + premise_bytes +
        (if document_member () then 0 else identity_length (#key document))
    val _ = bound (bytes + extra <= !test_payload_limit)
      "semantic payload bytes (including provenance)"
    val _ = if duplicate then () else
      (bound (observation_count () < !test_observation_limit) "observations";
       bound (document_member () orelse
         document_count () < !test_document_limit) "documents";
       bound (incidences + obsinc <= !test_incidence_limit)
         "total feature-premise incidences")
    val (reason,ps) = classify context obs
  in {old=old,duplicate=duplicate,new_provenance=new_provenance,
      premise_ids=premise_ids',extra=extra,reason=reason,ps=ps,
      old_document=old_document} end
fun admitted_entry (obs as Observation {provenance,...})
    ({old,duplicate,new_provenance,reason,ps,...}:admission) : entry = let
  val provenance' = case old of NONE => dadd provenance ()
        (dempty codec_string_compare)
    | SOME e => dadd provenance () (#provenance e)
in if duplicate andalso not new_provenance then valOf old
   else {observation=obs,provenance=provenance',reason=reason,effective=ps} end
fun add_with_document_lookup lookup register update update_doc classify
    {epoch = token, observation = obs as Observation
      {key, document, premises, provenance, bytes = obsbytes,
       incidences = obsinc}} (prior as State
      {context, lineage, epoch, observations, documents, premise_ids, counts,
       df, ndocs, active, bytes, incidences}) =
  let
    fun register_one (duplicate,ps) = if duplicate then (premise_ids,0)
      else register ps premise_ids
    val decision as
      {old,duplicate,new_provenance,premise_ids=premise_ids',extra,
         reason,ps,old_document} = decide_admission register_one classify
      {epoch=token,observation=obs}
      {context=context,epoch=epoch,bytes=bytes,incidences=incidences,
       old_observation=fn () => Redblackmap.peek(observations,key),
       observation_count=fn () => Redblackmap.numItems observations,
       document_count=fn () => Redblackmap.numItems documents,
       lookup_document=fn () => lookup(documents,#key document)}
    val next_entry = admitted_entry obs decision
    val observations' = if duplicate andalso not new_provenance then
        observations else dadd key next_entry observations
    val amount = if duplicate orelse Option.isSome reason then 0 else 1
    val (documents', df', ndocs') = if duplicate then (documents, df, ndocs)
      else update_doc old_document amount document (documents, df, ndocs)
    val counts' = if amount = 0 then counts else
      update 1 ps (#features document) counts
    val result = State {context = context, lineage = lineage, epoch = epoch,
      observations = observations', documents = documents',
      premise_ids = premise_ids', counts = counts',
      df = df', ndocs = ndocs', active = active + amount,
      bytes = bytes + extra,
      incidences = incidences + (if duplicate then 0 else obsinc)}
    val outcome = if duplicate then Duplicate else
      case reason of NONE => Accepted | SOME why => Incompatible why
  in {state = result, outcome = outcome,
      work = {observations = 1, premises = amount * length ps,
        cells = amount * length ps * length (#features document),
        features = if not duplicate andalso amount = 1 andalso
          (case old_document () of
             NONE => true | SOME d => #active d = 0)
          then length (#features document) else 0, library = 0}} end
  handle Reject why =>
    {state = prior, outcome = Rejected why, work = no_work}

(* Preserve the ordinary updater callback and its independent lookup. *)
fun add_with_registration register update update_doc classify request state =
  add_with_document_lookup document_lookup register update
    (fn _ => update_doc) classify request state

fun add_with_updates update update_doc classify request state =
  add_with_registration register_premises update update_doc classify
    request state

fun add_with_count_classified update classify request state =
  add_with_updates update update_document classify request state

(* Ordinary updates always classify against their state's exact context.
   The decoder alone can reuse classification of its validated active rows. *)
fun classify_observation context (obs as Observation {premises,...}) = let
  val reason = status context obs
in (reason,if Option.isSome reason then [] else effective context premises) end
fun add_with_count_registration register update request state =
  add_with_registration register update update_document
    classify_observation request state
val test_v2_probe = ref (fn (_ : string) => ())
val test_symbol_probe = ref (fn (_ : string) => ())
val test_symbol_no_fill = ref false
val test_live_symbol_old=ref false
val test_live_symbol_calls=ref 0
val test_symbol_byte_disabled=ref false
val test_symbol_byte_admitted=ref 0
val test_symbol_byte_probe=ref(fn(_ : string * int)=>())
val test_neutral_disabled = ref false
val test_neutral_force_deny = ref false
val test_neutral_hits = ref 0
val test_neutral_misses = ref 0
val test_neutral_probe = ref (fn (_ : string) => ())
val test_symbol_activations = ref 0
val test_disable_atom_hash = ref false
val test_v2_evict_symbols = ref false
val test_v2_evictions = ref 0
val test_feature_hash_calls = ref 0
val test_feature_hash_probe = ref (fn () => ())
val test_plain_feature_hash = ref false
val test_premise_proofs = ref true
val test_active_probe = ref (fn () => ())
val test_combined_probe = ref (fn () => ())
val test_sequence_probe = ref (fn () => ())
val test_classification_probe = ref (fn () => ())
val test_ordinary_classification = ref false
val test_ordinary_counts = ref false
val test_persistent_membership = ref false
val test_membership_probe = ref (fn () => ())
val test_membership_visits = ref 0
val test_membership_new = ref 0
val test_active_payload_limit = ref (#payload_bytes limits)
val test_count_cache_hits = ref 0
val test_count_cache_misses = ref 0
val test_rebound_cache = ref true
val test_rebound_hits = ref 0
val test_rebound_misses = ref 0
val test_rebound_exact_calls = ref 0
val test_rebound_limit = ref (#observations limits * 21)
val test_rebound_probe = ref (fn (_ : string) => ())
val test_persistent_df = ref false
val test_df_probe = ref (fn (_ : int) => ())
val test_df_trace = ref
  (NONE : (string * int) list ref option)
fun test_record_df item = case !test_df_trace of NONE => ()
  | SOME events => events := item :: !events
val test_legacy_rows = ref false
val test_row_known = ref false
val test_row_probe = ref (fn (_ : string * bool) => ())
fun test_row_event stage = (!test_row_probe) (stage,!test_row_known)
fun test_original_update_document amount
    (doc : document) (documents, df, ndocs) =
  let
    val old = case Redblackmap.peek (documents, #key doc) of
        NONE => 0 | SOME d => #active d
    val next = old + amount
    val change = if old = 0 andalso next > 0 then 1
      else if old > 0 andalso next = 0 then ~1 else 0
    val df' = if change = 0 then df else foldl
      (fn (f,t) => (test_record_df ("feature",f);
        (!test_df_probe) f; adjust change f t)) df (#features doc)
  in (dadd (#key doc) {document = doc, active = next} documents,
      df', ndocs + change) end
fun add_with_count update request state =
  add_with_count_registration register_premises update request state

(* Ordinary incremental updates retain the persistent count path. *)
fun add request state = add_with_count update_counts request state

fun reset (State {context, lineage, epoch, ...}) =
  let val State {observations, documents, premise_ids, counts, df, ...} =
        empty context
  in {state = State {context = context, lineage = lineage, epoch = epoch + 1,
       observations = observations, documents = documents,
       premise_ids = premise_ids, counts = counts,
       df = df, ndocs = 0, active = 0, bytes = 0, incidences = 0},
      outcome = Reset, work = no_work} end

fun recontext_with forced ctx
    (state as State {context = old, lineage, epoch, observations,
                         documents, premise_ids, counts, df, ndocs, active,
                         bytes, incidences, ...}) =
  if not (Option.isSome forced) andalso PolyML.pointerEq (ctx, old) then
    {state = state,
     outcome = Recontextualized {activated = 0, deactivated = 0,
       inactive = Redblackmap.numItems observations - active},
     work = no_work}
  else let
    fun visit (key, e : entry, (os, ds, cs, df, nd, a, on, off, np, nc, nf)) =
      let
        val obs as Observation {document, premises, ...} = #observation e
        val reason = case forced of NONE => status ctx obs | SOME _ => forced
        val was = not (Option.isSome (#reason e))
        val now = not (Option.isSome reason)
        val ps = if now then effective ctx premises else []
        val amount = if was = now then 0 else if now then 1 else ~1
        val affected = if amount = 1 then ps else #effective e
        val (ds', df', nd') = if amount = 0 then (ds, df, nd) else
          update_document amount document (ds, df, nd)
        val cs' = if amount = 0 then cs else
          update_counts amount affected (#features document) cs
      in (dadd key {observation = obs, provenance = #provenance e,
            reason = reason, effective = ps} os, ds', cs', df', nd',
          a + amount, on + (if amount = 1 then 1 else 0),
          off + (if amount = ~1 then 1 else 0),
          np + (if amount = 0 then 0 else length affected),
          nc + (if amount = 0 then 0
                else length affected * length (#features document)),
          nf + (if nd = nd' then 0 else length (#features document))) end
    val (os, ds, cs, df', nd, a, on, off, np, nc, nf) = Redblackmap.foldl
      visit (dempty observation_compare, documents, counts, df, ndocs,
             active, 0, 0, 0, 0, 0) observations
  in {state = State {context = ctx, lineage = lineage, epoch = epoch,
        observations = os,
        documents = ds, premise_ids = premise_ids,
        counts = cs, df = df', ndocs = nd, active = a,
        bytes = bytes, incidences = incidences},
      outcome = Recontextualized {activated = on, deactivated = off,
        inactive = Redblackmap.numItems os - a},
      work = {observations = Redblackmap.numItems os, premises = np,
              cells = nc, features = nf, library = 0}} end

fun recontext ctx state = recontext_with NONE ctx state

fun premise_counts (State {counts, ...}) = map (fn (p, c) =>
  (identity_text p, {total = #total c,
    frequencies = list_count_frequencies (#frequencies c)}))
  (dlist counts)
fun count_rows (State {counts, ...}) = map (fn (p, c) =>
  (identity_text p, {total = #total c, frequencies = fn visit =>
    fold_count_frequencies (fn (feature, count, ()) => visit (feature, count))
      () (#frequencies c)})) (dlist counts)
fun document_counts (State {ndocs, df, ...}) =
  {total = ndocs, frequencies = dlist df}
fun document_entries (State {documents, ...}) = List.mapPartial
  (fn (key, d) => if #active d = 0 then NONE else
    SOME {identity = identity_text key, features = #features (#document d)})
  (dlist documents)
fun observation_entries (State {observations, ...}) = map
  (fn ((doc, ps), e) =>
    {document = identity_text doc, premises = map identity_text ps,
     effective = map identity_text (#effective e),
     active = not (Option.isSome (#reason e))})
  (dlist observations)
fun inactive_reasons (State {observations, ...}) = List.mapPartial
  (fn ((doc, ps), e) => Option.map
    (fn why => (sequence "observation" (map identity_text (doc :: ps)), why))
    (#reason e))
  (dlist observations)
(* Evidence-only: trusted fixed compatibility authority; not production. *)
(* A view carries only this immutable State and its one checked owner. Text
   additions do not force old keys or replace the checked representation. *)
datatype projection_view = ProjectionView of
  {state:state,owner:identity_owner}
fun projection_view ctx (state as State
    {context,observations,documents,premise_ids,counts,...}) = let
  fun key (TextIdentity _,owner) = owner
    | key (CheckedIdentity(next,_),NONE) = SOME next
    | key (CheckedIdentity(next,_),SOME prior) =
        if same_identity_owner(next,prior) then SOME prior else
          raise Match
  fun observation (_,entry,owner) = let
    val Observation {document,premises,...} = #observation entry
    val owner = key(#key document,owner)
  in foldl key owner premises end
  val owner = Redblackmap.foldl observation NONE observations
  fun map_key (k,_,owner)=key(k,owner)
  val owner = Redblackmap.foldl map_key owner documents
  val owner = Redblackmap.foldl map_key owner premise_ids
  val owner = Redblackmap.foldl map_key owner counts
in case owner of NONE => NONE
  | SOME (owner as IdentityOwner {context=original,current,...}) =>
      if PolyML.pointerEq(ctx,context) andalso PolyML.pointerEq(ctx,original)
      then ((current();SOME(ProjectionView {state=state,owner=owner}))
        handle CodecFailure(Unauthorized "stale v2 capture")=>NONE
          | CodecFailure(Unauthorized "v2 validation capture changed")=>NONE)
      else NONE
end handle Match => NONE
fun view_sizes (ProjectionView {state=State
    {documents,observations,premise_ids,...},...}) =
  {documents=Redblackmap.numItems documents,
   observations=Redblackmap.numItems observations,
   premises=Redblackmap.numItems premise_ids}
fun view_current (ProjectionView {owner=IdentityOwner {current,...},...}) =
  current ()
fun with_view_workspace
    (ProjectionView {owner=IdentityOwner {reserve,release,...},...}) amount
    action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => if amount<0 orelse not(reserve amount) then NONE
      else let
        val result=Exn.capture (fn()=>
          Thread_Attributes.with_attributes original (fn _=>action())) ()
        val _=release amount
      in SOME(Exn.release result) end)
fun view_documents (ProjectionView {state=State {documents,...},...}) =
  List.mapPartial (fn(key,d)=>if #active d<=0 then NONE else
    SOME {identity=key,features= #features(#document d)}) (dlist documents)
fun view_observations
    (ProjectionView {state=State {observations,...},...}) =
  map (fn ((doc,ps),e)=>{document=doc,premises=ps,effective= #effective e,
    active=not(Option.isSome(#reason e))}) (dlist observations)
fun view_counts (ProjectionView {state=State {counts,...},...}) =
  map (fn(p,c)=>(p,{total= #total c,frequencies=fn visit=>
    fold_count_frequencies (fn(f,n,())=>visit(f,n)) () (#frequencies c)}))
    (dlist counts)
fun view_binding (ProjectionView {owner,...}) value = case value of
    TextIdentity _=>NONE
  | CheckedIdentity(next,i)=>if same_identity_owner(owner,next) then
      let val IdentityOwner {binding,...}=owner in binding i end else NONE
fun view_saved_document (ProjectionView {owner,...}) value = case value of
    TextIdentity _=>NONE
  | CheckedIdentity(next,i)=>if same_identity_owner(owner,next) then
      let val IdentityOwner {saved,...}=owner in saved i end else NONE


(* One private transaction owns these immutable capture fields. This is not
   a cached successful answer: every use checks the live world again. *)
structure V2World :>
sig
  type t
  val capture : {context:context,environment:Context.t,
    generation:IntInf.int,namespace:hhAuthority.namespace_fence option,
    live:bool} -> t option
  val check : t -> unit
  val context : t -> context
  val fields : t -> {environment:Context.t,generation:IntInf.int,
    namespace:hhAuthority.namespace_fence option}
end =
struct
  datatype t = World of {context:context,environment:Context.t,
    generation:IntInf.int,namespace:hhAuthority.namespace_fence}
  fun check (World {environment,generation,namespace,...}) =
    if PolyML.pointerEq(environment,Context.snapshot ()) andalso
      generation=Context.mutation_serial () andalso
      hhAuthority.namespace_fence_current namespace andalso
      PolyML.pointerEq(environment,Context.snapshot ()) andalso
      generation=Context.mutation_serial () then ()
    else raise CodecFailure (Unauthorized "stale v2 capture")
  fun capture {context=ctx as Context {environment=captured,
        generation=captured_generation,...},environment,generation,
        namespace,live} =
    case namespace of NONE => NONE | SOME fence => let
      (* These fields cannot change after this opaque constructor. The key
         is an immutable projection of environment, not another live fence. *)
      val _ = if PolyML.pointerEq(captured,environment) andalso
        (not live orelse captured_generation=generation) then ()
        else raise CodecFailure (Unauthorized "stale v2 capture")
      val world = World {context=ctx,environment=environment,
        generation=generation,namespace=fence}
      val _ = check world
    in SOME world end
  fun context (World {context,...}) = context
  fun fields (World {environment,generation,namespace,...}) =
    {environment=environment,generation=generation,namespace=SOME namespace}
end

structure Codec =
struct
  val limit = 285212672
  fun word n = if n < 0 orelse n > 4294967295 then raise Fail "word"
    else String.implode (map (fn k => Char.chr ((n div k) mod 256))
      [16777216, 65536, 256, 1])
  fun text s = word (size s) ^ s
  fun bounded_concat xs = let
    val _ = foldl (fn (s,n) => if size s <= limit-n then n+size s
                                  else raise CodecFailure (Resource "wire"))
      0 xs
  in String.concat xs end
  fun seq f xs = let
    val total = ref 4
    fun make x = let val piece = f x in
      if size piece <= limit - !total then
        (total := !total + size piece; piece)
      else raise CodecFailure (Resource "wire") end
  in bounded_concat (word (length xs) :: map make xs) end
  fun checksum bytes = let
    val table = Vector.tabulate (256, fn n => let
      fun step 0 w = w
        | step k w = step (k-1) (Word32.xorb (Word32.>> (w,0w1),
            if Word32.andb (w,0w1)=0w0 then 0w0 else 0wxedb88320))
      in step 8 (Word32.fromInt n) end)
    fun loop i w = if i = size bytes then Word32.notb w else
      let val k = Word32.toInt (Word32.andb (Word32.xorb (w,
            Word32.fromInt (Char.ord (String.sub (bytes,i)))),0wxff))
      in loop (i+1) (Word32.xorb (Word32.>> (w,0w8),
           Vector.sub (table,k))) end
  in StringCvt.padLeft #"0" 8
       (String.map Char.toLower (Word32.toString (loop 0 0wxffffffff))) end
  val byte_budget = ref (NONE : int ref option)
  type scan = {used:IntInf.int ref, limit:IntInf.int ref,
               wire:int, incidences:int ref}
  val scan_budget = ref (NONE : scan option)
  fun ceil_log2 n = let
    fun loop power exponent = if power >= n then exponent
      else loop (power*2) (exponent+1)
  in loop 1 0 end
  val scan_tree_height = 2 * ceil_log2 (#observations limits + 1)
  fun new_scan bytes = if bytes < 0 orelse bytes > limit then
        raise CodecFailure (Resource "scan input size")
    else {used=ref 0,limit=ref (IntInf.max (IntInf.fromInt 2147483647,
      IntInf.fromInt (2*scan_tree_height) * IntInf.fromInt bytes)),
      wire=bytes,incidences=ref 0} : scan
  fun charge_scan ({used,limit,...}:scan) amount =
    let val n=IntInf.fromInt amount
    in if amount < 0 orelse n > !limit - !used then
         raise CodecFailure (Resource "comparison scan")
       else used := !used+n end
  (* Credit only complete, validated proofs. Across all owners, the credit is
     at most 256 bytes per incidence and 256 bytes per outer wire byte. *)
  fun grant_incidence count = case !scan_budget of NONE => ()
    | SOME ({limit,wire,incidences,...}:scan) => let
        val _ = if count >= 0 andalso
          count <= #total_incidences limits - !incidences then ()
          else raise CodecFailure (Resource "total incidences")
        fun credit n = IntInf.fromInt 256 * IntInf.min
          (IntInf.fromInt n,IntInf.fromInt wire)
        val old = credit (!incidences)
        val _ = incidences := !incidences + count
        val _ = limit := !limit + credit (!incidences) - old
      in () end
  fun spend_scan n = case !scan_budget of NONE => ()
    | SOME budget => charge_scan budget n
  fun scan_used () = case !scan_budget of NONE => 0
    | SOME {used,...} => !used
  val comparison_budget = ref (NONE : int ref option)
  fun spend_comparison () = case !comparison_budget of NONE => () | SOME used =>
    if !used >= 200000000 then
      raise CodecFailure (Resource "comparison work")
    else used := !used+1
  fun spend_bytes n = case !byte_budget of NONE => () | SOME used =>
    if n < 0 orelse n > 2147483647 - !used then
      raise CodecFailure (Resource "expanded bytes")
    else used := !used + n
  fun bounded_sequence tag xs = let
    fun bf s = let val prefix = decimal_text (size s) ^ ":"
      val _ = (!test_sequence_probe) ()
      val _ = spend_bytes (size prefix)
      val _ = spend_bytes (size s)
    in [prefix,s] end
  in String.concat (List.concat (map bf (tag::xs))) end
  (* Fast canonical nonnegative decimal slices. Preserve the original
     scanner for other spellings, including its overflow/error ordering. *)
  fun canonical_decimal maximum original s a b = let
    fun parse maximum i n = if i=b then n else let
      val c = String.sub (s,i)
    in if c < #"0" orelse c > #"9" then original () else let
      val digit = Char.ord c - Char.ord #"0"
      val _ = if n > (maximum-digit) div 10 then raise Overflow else ()
    in parse maximum (i+1) (n*10+digit) end end
  in case maximum of NONE => original () | SOME limit =>
    if a=b orelse (b-a>1 andalso String.sub(s,a) = #"0") then original ()
    else parse limit a 0 end
  (* A checked view into one immutable wire string. Compound frames can
     borrow their payloads; callers needing atoms retain the owned API. *)
  type frame_span = {owner:string, start:int, len:int}
  fun span_text ({owner,start,len}:frame_span) =
    String.substring (owner,start,len)
  fun scan_frames emit ({owner,start,len}:frame_span) = let
    val _ = if start >= 0 andalso start <= size owner andalso len >= 0
      andalso len <= size owner-start then () else raise Fail "frame bounds"
    val _ = spend_bytes len
    val stop = start+len
    val pos = ref start
    fun decimal a b = let
      fun original () = let
        val digits = String.substring (owner,a,b-a)
      in case Int.fromString digits of SOME n =>
          if n >= 0 andalso Int.toString n = digits then n
          else raise Fail "noncanonical frame length"
        | NONE => raise Fail "frame length" end
    in canonical_decimal Int.maxInt original owner a b end
    fun one () = let
      val a = !pos
      fun colon i = if i >= stop then raise Fail "frame colon"
        else if String.sub (owner,i) = #":" then i else colon (i+1)
      val b = colon a
      val n = decimal a b
      val _ = if n <= stop-b-1 then () else raise Fail "frame bounds"
      val _ = pos := b+1+n
    in emit (owner,b+1,n) end
    fun loop xs = if !pos=stop then rev xs else loop (one ()::xs)
  in loop [] end
  fun frames s = scan_frames String.substring {owner=s,start=0,len=size s}
  fun span_frames span = scan_frames
    (fn (owner,start,len) => {owner=owner,start=start,len=len}) span
  fun same (a,b) = codec_string_compare (a,b)=EQUAL
  fun same_opt (NONE,NONE) = true
    | same_opt (SOME a,SOME b) = same (a,b)
    | same_opt _ = false
  fun fields tag s = case frames s of t::xs =>
        if same (t,tag) then xs else raise Fail "frame tag"
      | [] => raise Fail "empty frame"
  fun span_fields tag span = case span_frames span of t::xs =>
        if same (span_text t,tag) then xs else raise Fail "frame tag"
      | [] => raise Fail "empty frame"
  (* Differing lengths exclude pointer equality. Short pairs cannot use
     the owned comparator's pointer cache; all other cases retain it. *)
  fun span_compare (a : frame_span,b : frame_span) = let
    val unmetered =
      PolyML.pointerEq (!codec_compare_bytes,codec_compare_bytes_noop) andalso
      PolyML.pointerEq (!codec_compare_steps,codec_compare_steps_noop)
  in if unmetered then Substring.compare
       (Substring.substring (#owner a,#start a,#len a),
        Substring.substring (#owner b,#start b,#len b))
     else if #len a = #len b orelse Int.min (#len a,#len b) >= 4096 then
       codec_string_compare (span_text a,span_text b)
     else let
       val _ = (!codec_compare_steps) ()
       val _ = case !codec_compare_cache of NONE => () | SOME _ =>
         let val (hits,misses) = !codec_compare_stats
         in codec_compare_stats := (hits,misses+1) end
     in codec_compare_ranges
       (#owner a,#start a,#len a,#owner b,#start b,#len b) end
  end
  fun span_hash ({owner,start,len}:frame_span) = let
    val _ = test_feature_hash_calls := !test_feature_hash_calls + 1
    val _ = (!test_feature_hash_probe) ()
    fun loop i value = if i=len then value else
      loop (i+1) ((value*263 + Char.ord (String.sub (owner,start+i)))
        mod hash_modulo)
  in loop 0 0 end
  (* Decoder-local exact hash results. Only owned atom strings are retained;
     comparison work has a private bound and never consumes codec debits. *)
  fun new_feature_hash max_count max_bytes budget = let
    exception Budget
    val remaining = ref (IntInf.max (0,budget))
    val enabled = ref true
    fun compare (a,b) = let
      val cost = IntInf.fromInt (1 + Int.min (size a,size b))
      val _ = if cost <= !remaining then remaining := !remaining-cost
              else raise Budget
    in String.compare (a,b) end
    val cache = ref (dempty compare : (string,int) Redblackmap.dict)
    val count = ref 0 and bytes = ref 0
    fun disable () = (enabled := false; cache := dempty compare)
    fun hash (span as {len,...}:frame_span) =
      if len>4096 orelse not (!enabled) orelse max_count<=0 orelse
         max_bytes<64 then span_hash span else let
        val key = span_text span
        val found = Redblackmap.peek (!cache,key)
          handle Budget => (disable (); NONE)
      in case found of SOME value => value
        | NONE => let
            val value = span_hash span
            val amount = size key + 64
            val _ = if !enabled andalso !count<max_count andalso
                amount<=max_bytes- !bytes then
              ((cache := dadd key value (!cache);
                count := !count+1; bytes := !bytes+amount)
               handle Budget => disable ())
              else ()
          in value end
      end
  in hash end
  fun nat s = let
    fun original () = case Int.fromString s of SOME n =>
        if n >= 0 andalso Int.toString n = s then n else raise Fail "integer"
      | NONE => raise Fail "integer"
  in canonical_decimal Int.maxInt original s 0 (size s) end
  fun ordered _ [] = true | ordered _ [_] = true
    | ordered cmp (a::(rest as b::_)) = cmp(a,b)=LESS andalso ordered cmp rest
  fun input_hol where_ action = action ()
    handle Feedback.HOL_ERR detail => raise CodecFailure
      (Malformed (where_ ^ ": " ^ Feedback.message_of detail))
  (* Test counters cover long type-name comparisons, not all parser work. *)
  val long_type_stats = ref (0,0)
  val long_type_cache_hits = ref 0
  val canonical_scan = ref (0 : IntInf.int)
  fun same_type_name (a,b) = let
    val before_bytes = scan_used ()
    val (hits_before,_) = !codec_compare_stats
    val equal = codec_string_compare (a,b)=EQUAL
    val (hits_after,_) = !codec_compare_stats
    val _ = if Int.min (size a,size b) >= 4096 then
      long_type_cache_hits := !long_type_cache_hits + hits_after-hits_before
      else ()
    val after_bytes = scan_used ()
    val _ = if Int.min (size a,size b) < 4096 then () else let
      val (count,bytes) = !long_type_stats
      in long_type_stats :=
           (count+1,bytes+IntInf.toInt (after_bytes-before_bytes)) end
  in equal end
  val binder_source = ref Term.genvar
  (* Fixed bucket arrays: native-word hashes only narrow lookup; exact keys
     decide identity. Hash width is not part of any persisted identity. *)
  datatype atom_bucket = SmallAtoms of (Word.word * string * int) list
    | TreeAtoms of ((Word.word * string),int) Redblackmap.dict
  datatype 'a key_bucket = SmallKeys of (Word.word * int list * 'a) list
    | TreeKeys of ((Word.word * int list),'a) Redblackmap.dict
  fun atom_hash text = let
    val n = size text
    fun chunk i h = if i = n then h else let
      val amount = Int.min (4096,n-i)
      val _ = spend_bytes amount
      val stop = i+amount
      fun scan j acc = if j = stop then acc else
        scan (j+1) (Word.* (Word.xorb (acc,
          Word.fromInt (Char.ord (String.sub (text,j)))),0w16777619))
    in chunk stop (scan i h) end
  in chunk 0 (Word.fromLargeInt 2166136261) end
  fun slot h = Word.toInt (Word.andb (h,0w255))
  fun new_atom_index charge hash max_count max_bytes = let
    fun cmp ((h,a),(k,b)) = (charge (); case Word.compare (h,k) of
        EQUAL => codec_string_compare (a,b) | order => order)
    val buckets = Array.array (256,SmallAtoms [])
    val count = ref 0 and bytes = ref 0 and promotions = ref 0
    fun find _ [] = NONE
      | find key ((h,s,id)::rest) =
          if cmp (key,(h,s))=EQUAL then SOME id else find key rest
    fun id text = let
      val h = hash text
      val _ = charge ()
      val pos = slot h
      val bucket = Array.sub (buckets,pos)
      val key = (h,text)
      val found = case bucket of SmallAtoms pairs => find key pairs
        | TreeAtoms tree => Redblackmap.peek (tree,key)
    in case found of SOME i => i | NONE => let
      val next = !count
      val _ = if next < max_count andalso size text <= max_bytes - !bytes
              then () else raise CodecFailure (Resource "goal atoms")
      fun add_tree pairs = foldl (fn ((h,s,i),t) => dadd (h,s) i t)
        (dempty cmp) pairs
      val newbucket = case bucket of SmallAtoms pairs =>
            if length pairs < 8 then SmallAtoms ((h,text,next)::pairs)
            else (promotions := !promotions+1;
                  TreeAtoms (dadd key next (add_tree pairs)))
        | TreeAtoms tree => TreeAtoms (dadd key next tree)
      val _ = Array.update (buckets,pos,newbucket)
      val _ = count := next+1
      val _ = bytes := !bytes + size text
    in next end end
  in (id,fn () => (!count,!bytes,!promotions)) end
  fun numeric_key_hash charge key = let
    fun loop [] h = h
      | loop (i::is) h = (charge (); loop is
          (Word.* (Word.xorb (h,Word.fromInt i),0w16777619)))
  in loop key (Word.fromLargeInt 2166136261) end
  fun new_key_index charge hash max_entries max_units = let
    fun cmp ((h,a),(k,b)) = (charge (); case Word.compare (h,k) of
      EQUAL => list_compare (fn (x,y) => (charge (); Int.compare (x,y))) (a,b)
      | order => order)
    val buckets = Array.array (256,SmallKeys [])
    val count = ref 0 and units = ref 0 and promotions = ref 0
    fun find _ [] = NONE
      | find key ((h,k,v)::rest) =
          if cmp (key,(h,k))=EQUAL then SOME v else find key rest
    fun intern key make = let
      val h = hash key
      val _ = charge ()
      val pos = slot h
      val bucket = Array.sub (buckets,pos)
      val hkey = (h,key)
      val found = case bucket of SmallKeys pairs => find hkey pairs
        | TreeKeys tree => Redblackmap.peek (tree,hkey)
    in case found of SOME v => (v,false) | NONE => let
      val amount = length key
      val _ = if !count < max_entries andalso amount <= max_units - !units
              then () else raise CodecFailure (Resource "goal keys")
      val value = make ()
      fun add_tree pairs = foldl (fn ((h,k,v),t) => dadd (h,k) v t)
        (dempty cmp) pairs
      val newbucket = case bucket of SmallKeys pairs =>
          if length pairs < 8 then SmallKeys ((h,key,value)::pairs)
          else (promotions := !promotions+1;
                TreeKeys (dadd hkey value (add_tree pairs)))
        | TreeKeys tree => TreeKeys (dadd hkey value tree)
      val _ = Array.update (buckets,pos,newbucket)
      val _ = count := !count+1
      val _ = units := !units+amount
    in (value,true) end end
  in (intern,fn () => (!count,!units,!promotions)) end
  (* Resource policy, separate from semantic/wire quotas. Each encoded byte
     buys eight indexed-work units (the inline-bucket width) and four
     expansion-work units for actual parsing and native construction. A
     combined validation charges one shared parse and its native pass. This is
     a finite proportional policy, not a proof all admissible DAGs fit it. *)
  datatype work = Work of {index:IntInf.int ref, expansion:IntInf.int ref,
    index_limit:IntInf.int, expansion_limit:IntInf.int}
  fun new_work bytes = if bytes < 0 orelse bytes > limit then
        raise CodecFailure (Resource "work input size")
    else let val n = IntInf.fromInt bytes in
      Work {index=ref 0,expansion=ref 0,index_limit=8*n,
            expansion_limit=4*n} end
  fun spend_index (Work {index,index_limit,...}) amount = let
    val n = IntInf.fromInt amount
  in if amount < 0 orelse n > index_limit - !index then
       raise CodecFailure (Resource "index work")
     else index := !index+n end
  fun spend_expansion (Work {expansion,expansion_limit,...}) amount = let
    val n = IntInf.fromInt amount
  in if amount < 0 orelse n > expansion_limit - !expansion then
       raise CodecFailure (Resource "expansion work")
     else expansion := !expansion+n end
  fun spend_reference bytes used =
    if !used < bytes div 4 then used := !used+1
    else raise CodecFailure (Resource "reference work")
  datatype live_type_key = LiveVar of string
    | LiveType of string * string * int list
  type live_constant_key = string * string * int
  type live_validation =
    {type_entry : IntInf.int ->
       ((unit -> unit) -> live_type_key option) ->
       (live_type_key * (int * hol_type) option) option,
     constant_entry : IntInf.int ->
       ((unit -> unit) -> live_constant_key option) ->
       (live_constant_key * term option) option,
     remember_type : live_type_key -> IntInf.int -> hol_type -> int option,
     remember_constant : live_constant_key -> IntInf.int -> term -> unit}
  (* Optional, decoder-owned constructor results. These budgets cover cache
     bookkeeping only; parser/validation debits still run in their original
     places. Exhaustion or context drift permanently bypasses this cache. *)
  val test_live_limit = ref (NONE : IntInf.int option)
  val test_live_selected = ref (0 : IntInf.int)
  val test_live_step_probe = ref (fn () => ())
  val test_live_instance = ref (NONE : live_validation option)
  fun new_live_validation current private_limit max_count max_bytes
      : live_validation = let
    exception Bypass
    val enabled = ref true
    val private_limit = case !test_live_limit of
        NONE => private_limit | SOME limit => limit
    val _ = test_live_selected := private_limit
    val steps = ref (IntInf.max (0,private_limit))
    val scan = ref (Int.max (0,max_bytes))
    val entries = ref 0 and bytes = ref 0
    fun step () = ((!test_live_step_probe) ();
      if !steps > 0 then steps := !steps-1 else raise Bypass)
    fun text (a,b) = let
      val _ = step ()
      val n = Int.min (size a,size b)
      fun chunks i = if i=n then Int.compare (size a,size b) else let
        val amount = Int.min (2048,n-i)
        val _ = if amount <= !scan then scan := !scan-amount
                else raise Bypass
        val order = Substring.compare
          (Substring.substring(a,i,amount),Substring.substring(b,i,amount))
      in if order=EQUAL then chunks (i+amount) else order end
    in if PolyML.pointerEq(a,b) then EQUAL else chunks 0 end
    fun numbers ([],[]) = EQUAL
      | numbers ([],_) = LESS | numbers (_,[]) = GREATER
      | numbers (a::aa,b::bb) =
          (step (); case Int.compare(a,b) of EQUAL => numbers(aa,bb)
             | order => order)
    fun types (LiveVar a,LiveVar b) = text(a,b)
      | types (LiveVar _,_) = (step (); LESS)
      | types (_,LiveVar _) = (step (); GREATER)
      | types (LiveType(a,b,x),LiveType(c,d,y)) =
          (case text(a,c) of EQUAL =>
             (case text(b,d) of EQUAL => numbers(x,y) | order => order)
           | order => order)
    fun constants ((a,b,i),(c,d,j)) =
      case text(a,c) of EQUAL =>
        (case text(b,d) of EQUAL => (step (); Int.compare(i,j))
           | order => order)
      | order => order
    val type_results = ref (dempty types)
    val constant_results = ref (dempty constants)
    fun disable () = (enabled := false; type_results := dempty types;
                      constant_results := dempty constants)
    fun guard () = if !enabled then
      if current () then true else (disable (); false) else false
    fun optional otherwise action = if guard () then let
      val result = action () handle Bypass => (disable (); otherwise)
    in if guard () then result else otherwise end else otherwise
    fun fits amount = amount >= 0 andalso
      amount <= IntInf.fromInt (Int.max(0,max_bytes))
    fun room amount = !entries < max_count andalso amount >= 0 andalso
      amount <= IntInf.fromInt (max_bytes - !bytes)
    fun account amount = (entries := !entries+1;
                          bytes := !bytes + IntInf.toInt amount)
    fun type_entry amount make = optional NONE (fn () =>
      if not (fits amount) then NONE else case make step of NONE => NONE
      | SOME key => let val found = Redblackmap.peek(!type_results,key)
          in if guard () then SOME(key,found) else NONE end)
    fun constant_entry amount make = optional NONE (fn () =>
      if not (fits amount) then NONE else case make step of NONE => NONE
      | SOME key => let val found = Redblackmap.peek(!constant_results,key)
          in if guard () then SOME(key,found) else NONE end)
    fun remember_type key amount native = optional NONE (fn () =>
      if room amount then let
        val id = !entries
        val next = dadd key (id,native) (!type_results)
        val _ = type_results := next
        val _ = account amount
      in SOME id end else NONE)
    fun remember_constant key amount native = optional () (fn () =>
      if room amount then let
        val next = dadd key native (!constant_results)
        val _ = constant_results := next
      in account amount end else ())
  in {type_entry=type_entry,constant_entry=constant_entry,
      remember_type=remember_type,remember_constant=remember_constant} end
  (* Text references retain the wire parser's original demand points.
     Only the scoped structured issuer supplies already numeric fields. *)
  val test_refs_event = ref (fn (_ : string * int) => ())
  val test_refs_text = ref false
  val test_refs_formats = ref 0
  datatype graph_field = Text of string | Index of int
  datatype checked_definition = CheckedDefinition of
    unit ref * int * graph_field list
  datatype closed_scope_storage =
      SparseScopes of int array * int array * int array
    | DenseScopes of int array * int array
    | PackedDenseScopes of int array
    | PackedSparseScopes of int array * int array
  val packed_scope_radix=4097
  (* A successful walk has at most4194304 nodes and height4096. Failed
     saturated results never publish. The maximum packed proof is
     4194304*4097+4096=17184067584; test its native fit using IntInf. *)
  val test_scope_hits = ref 0
  val test_scope_publish_probe = ref
    (fn (_ : string * int) => ())
  type closed_scope_data =
    {storage:closed_scope_storage,loose:int ref,nodes:int ref,
     height:int ref,charge:int}
  (* Return only a scalar receipt, after the last data borrower unwinds. *)
  fun detach_closed_scopes slot = case !slot of NONE=>0
    | SOME ({charge,...}:closed_scope_data)=>(slot:=NONE;charge)
  datatype recipe_layout = RetainCanonical of unit ref option
                         | PrecheckedLayout of unit ref
                         | ScopedPrecheckedLayout of
                             unit ref * closed_scope_data option ref
  val test_use_legacy_goal = ref false
  val test_native_probe = ref (fn (_ : string) => ())
  val test_type_builds = ref 0 and test_const_builds = ref 0
  val test_type_hits = ref 0 and test_const_hits = ref 0
  val test_type_stores = ref 0 and test_const_stores = ref 0
  val test_type_debits = ref ([] : IntInf.int list)
  val test_type_ids_disabled = ref false
  fun new_recipe_graph live arities fuel descriptors
      active eager count reserve_native layout = let
    val expected_scope = case layout of RetainCanonical scope => scope
      | PrecheckedLayout scope => SOME scope
      | ScopedPrecheckedLayout (scope,_) => SOME scope
    val live : live_validation option = live
    datatype rty = V of int * string
                 | T of int * string * string * rty list * IntInf.int
    (* Scalar IDs add no wrapper object. The largest term is now40 bytes,
       still below the existing type constructor's48-byte node bound. *)
    datatype rtm = Free of int * string * rty | Bound of int * int * rty
                 | Const of int * string * string * rty
                 | Apply of int * rtm * rtm * rty
                 | Abs of int * rty * rtm * rty
    datatype recipe = Ty of rty * int | Tm of rtm
    fun charge () = ((!test_refs_event) ("expansion",1);
      spend_expansion fuel 1)
    fun index_charge () = ((!test_refs_event) ("index",1);
      spend_index fuel 1)
    val Work {expansion=type_fuel,expansion_limit=type_limit,...} = fuel
    val type_cap = type_limit + 1
    fun type_work (V _) = 1 : IntInf.int
      | type_work (T (_,_,_,_,work)) = work
    (* Count the old unfolded holty traversal, including repeated DAG edges.
       Saturation bounds summary arithmetic before any kernel construction. *)
    fun type_recipe id thy name args = T (id,thy,name,args,
      foldl (fn (t,n) => IntInf.min (type_cap,n + type_work t)) 1 args)
    fun charge_type t = let val amount = type_work t
      val _ = test_type_debits := amount :: !test_type_debits in
      if amount > type_limit - !type_fuel then
        raise CodecFailure (Resource "expansion work")
      else type_fuel := !type_fuel + amount
    end
    (* Only the private V2 issuer follows unique canonical type layout.
       Its nonnegative IDs are exact identities within this graph. Synthetic
       types and canonical replay retain structural comparison. A proof lookup
       spends one expansion unit, reducing actual string/recursive work; the
       independent scope node/depth limits below still count unfolded visits.
       Custom comparison observers retain their original calls and order. *)
    val canonical_types = case layout of RetainCanonical _ => false
      | PrecheckedLayout _ => true | ScopedPrecheckedLayout _ => true
    fun standard_type_hooks () =
      (PolyML.pointerEq (!codec_compare_bytes,spend_scan) andalso
       PolyML.pointerEq (!codec_compare_steps,spend_comparison)) orelse
      (PolyML.pointerEq (!codec_compare_bytes,codec_compare_bytes_noop) andalso
       PolyML.pointerEq (!codec_compare_steps,codec_compare_steps_noop))
    fun type_id (V (i,_)) = i | type_id (T (i,_,_,_,_)) = i
    fun tysame (a,b) = (charge ();
      if canonical_types andalso not(!test_type_ids_disabled)
          andalso standard_type_hooks () andalso
          type_id a >= 0 andalso type_id b >= 0 then type_id a=type_id b
      else case (a,b) of
        (V (_,x),V (_,y)) => same_type_name (x,y)
      | (T (_,a,b,x,_),T (_,c,d,y,_)) => same_type_name (a,c) andalso
          same_type_name (b,d) andalso
          length x=length y andalso ListPair.allEq tysame (x,y)
      | _ => false)
    val recipes = Array.array (count, NONE : recipe option)
    (* Only canonical replay consumes this bookkeeping. A prepared V2 arena
       has already passed layout validation; its typed graph still performs
       every semantic construction and scope/live check below. *)
    val references = case layout of RetainCanonical _ => SOME (Array.array
          (count, NONE : (int * graph_field list) option))
      | PrecheckedLayout _ => NONE | ScopedPrecheckedLayout _ => NONE
    (* Frame decoding is canonical and injective, so a sequence of exact
       atom IDs is an exact identity for its framed recipe. *)
    val (atom,_) = new_atom_index index_charge atom_hash 200000000 limit
    fun atom_key fields = map atom fields
    val (recipe_key,_) = new_key_index index_charge
      (numeric_key_hash index_charge) count 200000000
    (* Live types are built in recipe order from validated child types.
       Constant instances are checked once; no native goal is assembled. *)
    val native_types = Array.array
      (if active then count else 0, NONE : hol_type option)
    val live_type_ids = Array.array
      (if active andalso Option.isSome live then count else 0,
       NONE : int option)
    fun field_index field = let
      val _ = (!test_refs_event) ("reference",0)
    in case field of Text value => nat value
      | Index n => if n >= 0 then n else raise Fail "integer" end
    fun get i = let val n = field_index i in
      if n < count then case Array.sub(recipes,n) of SOME v => v
        | NONE => raise Fail "forward" else raise Fail "node index" end
    fun ty i = case get i of Ty (t,_) => t | _ => raise Fail "type sort"
    fun tydepth i = case get i of Ty (_,d) => d | _ => raise Fail "type sort"
    fun tm i = case get i of Tm t => t | _ => raise Fail "term sort"
    fun typ (Free (_,_,t)) = t | typ (Bound (_,_,t)) = t
      | typ (Const (_,_,_,t)) = t
      | typ (Apply (_,_,_,t)) = t | typ (Abs (_,_,_,t)) = t
    fun native_type t = let
      val _ = charge ()
      val _ = test_type_hits := !test_type_hits+1
      val id = case t of V (i,_) => i | T (i,_,_,_,_) => i
    in if active andalso id >= 0 andalso id < count then
      case Array.sub (native_types,id) of SOME result => result
        | NONE => raise Fail "missing native type"
      else raise Fail "native type index" end
    (* Exact constructor readback, with no unmetered kernel type equality.
       Distinct but equal shared types consume fuel at every unfolded visit. *)
    fun same_native (a,b) = (charge ();
      if PolyML.pointerEq (a,b) then true else
      if Type.is_vartype a then Type.is_vartype b andalso
        same (Type.dest_vartype a,Type.dest_vartype b)
      else if Type.is_vartype b then false else let
        val {Thy=x,Tyop=y,Args=xs} = Type.dest_thy_type a
        val {Thy=u,Tyop=v,Args=ys} = Type.dest_thy_type b
      in same (x,u) andalso same (y,v) andalso same_args (xs,ys) end)
    and same_args (xs,ys) = (charge ();
      if PolyML.pointerEq (xs,ys) then true else case (xs,ys) of
          ([],[]) => true
        | (x::xx,y::yy) => same_native (x,y) andalso same_args (xx,yy)
        | _ => false)
    (* An unfolded-node upper bound also covers key child cells and the
       native value retained by the optional memo. Do not unfold its DAG. *)
    fun retained_cost t names =
      foldl (fn (s,n) => n + IntInf.fromInt (size s))
        (64 + 64 * type_work t) names
    fun memo_id t = let
      val i = case t of V (i,_) => i | T (i,_,_,_,_) => i
    in if i >= 0 andalso i < Array.length live_type_ids then
         Array.sub(live_type_ids,i) else NONE end
    fun memo_type t step = case t of
        V (_,name) => (step (); SOME (LiveVar name))
      | T (_,thy,name,args,_) => let
          fun ids [] acc = SOME (LiveType(thy,name,rev acc))
            | ids (t::ts) acc = (step (); case memo_id t of
                NONE => NONE | SOME i => ids ts (i::acc))
        in step (); ids args [] end
    fun validate_type_hint hint id t = let
      val _ = charge ()
      val args' = case t of V _ => []
        | T (_,_,_,args,_) => map native_type args
      val amount = retained_cost t (case t of V (_,n) => [n]
        | T (_,thy,name,_,_) => [thy,name])
      val _ = reserve_native amount
      val entry = case live of NONE => NONE | SOME memo =>
        #type_entry memo amount (memo_type t)
      val found = case hint of SOME native => SOME (~1,native)
        | NONE => (case entry of SOME (_,SOME result) => SOME result
          | _ => NONE)
      val result = case found of SOME (_,native) => native | NONE =>
        (case t of
          V (_,n) => input_hol "type variable" (fn () => ((!test_native_probe) "type";
              Type.mk_vartype n before test_type_builds := !test_type_builds+1))
        | T (_,thy,name,_,_) => input_hol "type constructor" (fn () =>
            ((!test_native_probe) "type";
              Type.mk_thy_type {Thy=thy, Tyop=name, Args=args'}
              before test_type_builds := !test_type_builds+1)))
      (* Keep the original readback and its scan/expansion debits on hits.
         Only the already successful kernel constructor is omitted. *)
      val _ = case t of
          V (_,n) => if Type.is_vartype result andalso
              same (Type.dest_vartype result,n) then ()
              else raise Fail "type variable readback"
        | T (_,thy,name,_,_) => let
            val _ = if Type.is_vartype result then
                raise Fail "type constructor readback" else ()
            val {Thy,Tyop,Args} = Type.dest_thy_type result
            val _ = if same (Thy,thy) andalso same (Tyop,name) andalso
              same_args (Args,args') then ()
              else raise Fail "type constructor readback"
          in () end
      val shared = case found of SOME (i,_) => SOME i | NONE =>
        (case (live,entry) of (SOME memo,SOME (key,_)) =>
           #remember_type memo key amount result | _ => NONE)
      val _ = (!test_native_probe) "type-store"
      val _ = Array.update (native_types,id,SOME result)
      val _ = test_type_stores := !test_type_stores+1
      val _ = if Array.length live_type_ids=0 then () else
        Array.update(live_type_ids,id,shared)
    in () end
    fun validate_type id t = validate_type_hint NONE id t
    fun validate_constant_hint hint thy name typ = let
      (* Kernel ground/type matching can unfold even a cached compact type.
         Retain the corrected saturating precharge before every such call. *)
      val _ = charge_type typ
      val hty = native_type typ
      val amount = retained_cost typ [thy,name]
      val _ = reserve_native amount
      val entry = case live of NONE => NONE | SOME memo =>
        #constant_entry memo amount (fn step =>
          (step (); Option.map (fn i => (thy,name,i)) (memo_id typ)))
      val native = case hint of SOME native => native | NONE =>
        (case entry of SOME (_,SOME native) => native | _ =>
          input_hol "constant" (fn () =>
            ((!test_native_probe) "constant";
        Term.mk_thy_const {Thy=thy,Name=name,Ty=hty}
        before test_const_builds := !test_const_builds+1)))
      val {Thy=live_thy,Name=live_name,Ty=live_type} =
        Term.dest_thy_const native
      val _ = if same (live_thy,thy) andalso same (live_name,name) andalso
        same_native (live_type,hty) then () else raise Fail "constant readback"
      val _ = case (live,entry) of (SOME memo,SOME (key,NONE)) =>
        #remember_constant memo key amount native | _ => ()
    in native end
    fun validate_constant thy name typ = let
      val _ = validate_constant_hint NONE thy name typ
      val _ = (!test_native_probe) "constant-check"
      val _ = test_const_stores := !test_const_stores+1
      val _ = test_const_hits := !test_const_hits+1
    in () end
    fun node (wire, i) =
      define (map span_text (span_frames wire),#len wire,i)
    and define (parts,wire_bytes,i) = let
      val key = atom_key parts
      val (_,added) = recipe_key key (fn () => ())
      val _ = if added then () else raise Fail "duplicate recipe"
    in define_body (map Text parts,wire_bytes,i) end
    and define_body (parts,wire_bytes,i) = let
      val recipe = case parts of
          [Text "v",Text name] => let val typ = V (i,name)
            val _ = if eager then validate_type i typ else ()
          in Ty (typ,1) end
        | Text "t"::Text thy::Text name::args => let
            val ts = map ty args
            val depth = 1 + foldl Int.max 0 (map tydepth args)
            val _ = if depth <= 4096 then ()
                    else raise CodecFailure (Resource "type depth")
            fun register descriptor = let
              val arity_key = sequence "qualified-type" [descriptor,thy,name]
              in case Redblackmap.peek (!arities,arity_key) of
                  NONE => arities := dadd arity_key (length ts) (!arities)
                | SOME n => if n=length ts then ()
                            else raise Fail "foreign arity" end
            val _ = app register descriptors
            val _ = if eager then
              (case Type.op_arity {Thy=thy,Tyop=name} of
                 SOME n => if n=length ts then () else raise Fail "type arity"
               | NONE => raise Fail "missing type") else ()
            val typ = type_recipe i thy name ts
            val _ = if eager then validate_type i typ else ()
          in Ty (typ,depth) end
        | [Text "F",Text name,t] => Tm (Free (i,name,ty t))
        | [Text "B",n,t] => Tm (Bound (i,field_index n,ty t))
        | [Text "C",Text thy,Text name,t] => let val typ = ty t
            val _ = if eager then validate_constant thy name typ else ()
          in Tm (Const (i,thy,name,typ)) end
        | [Text "A",f,x] => let val f' = tm f and x' = tm x
            val result = case typ f' of T (_,"min","fun",[d,r],_) =>
                 if tysame (d,typ x') then r
                 else raise Fail "application domain"
              | _ => raise Fail "application function"
          in Tm (Apply (i,f',x',result)) end
        | [Text "L",t,b] => let val arg = ty t and body = tm b
          in Tm (Abs (i,arg,body,type_recipe ~1 "min" "fun" [arg,typ body])) end
        | _ => raise Fail "node shape"
      val _ = Array.update(recipes,i,SOME recipe)
      (* Keep the validated references for the canonical-order walk.  The
         walk still accounts for the original frame read at its usual point. *)
      val _ = case references of NONE => () | SOME references => let
      val refs = case parts of
          [Text "v",_] => [] | Text "t"::_::_::args => args
        | [Text "F",_,t] => [t] | [Text "B",_,t] => [t]
        | [Text "C",_,_,t] => [t] | [Text "A",x,y] => [x,y]
        | [Text "L",t,b] => [t,b] | _ => raise Fail "node shape"
      val _ = Array.update(references,i,SOME (wire_bytes,refs))
      in () end
    in i+1 end
    fun verified (CheckedDefinition (scope,i,parts)) =
      case expected_scope of NONE =>
          raise CodecFailure (Internal "unexpected recipe certificate")
        | SOME expected =>
            if PolyML.pointerEq(scope,expected) andalso i >= 0 andalso i<count
            then define_body (parts,0,i)
            else raise CodecFailure (Internal "recipe certificate scope")
    fun integer_recipe i =
      if i >= 0 andalso i < count then case Array.sub(recipes,i) of
          SOME value => value | NONE => raise Fail "forward"
      else raise Fail "node index"
    fun arities_for descriptors ids =
      app (fn i => case integer_recipe i of
          Ty (T (_,thy,name,args,_),_) => app (fn descriptor => let
            val key = sequence "qualified-type" [descriptor,thy,name]
          in case Redblackmap.peek (!arities,key) of
              NONE => arities := dadd key (length args) (!arities)
            | SOME n => if n=length args then ()
                else raise Fail "foreign arity" end) descriptors
        | _ => ()) ids
    fun activate i = case integer_recipe i of
        Ty (t as V _,_) => validate_type_hint (Array.sub(native_types,i)) i t
      | Ty (t as T (_,thy,name,args,_),_) =>
          ((case Type.op_arity {Thy=thy,Tyop=name} of
              SOME n => if n=length args then () else raise Fail "type arity"
            | NONE => raise Fail "missing type");
           validate_type_hint (Array.sub(native_types,i)) i t)
      | Tm (Const (_,thy,name,t)) => validate_constant thy name t
      | Tm _ => ()
    fun scope_roots (hyps,result) = let
    val work = ref 0
    fun scope depth env t = let
      val _ = work := !work + 1
      val _ = charge ()
      val _ = if depth <= 4096 then spend_expansion fuel depth
        else raise CodecFailure (Resource "scope depth/work")
      val _ = if !work <= 4194304 andalso depth <= 4096 then ()
              else raise CodecFailure (Resource "scope depth/work")
    in case t of
        Bound (_,i,typ) =>
          if i < length env andalso tysame (List.nth(env,i),typ)
          then () else raise Fail "unbound or mistyped"
      | Apply (_,f,x,_) => (scope (depth+1) env f; scope (depth+1) env x)
      | Abs (_,typ,b,_) => scope (depth+1) (typ::env) b
      | _ => () end
    (* Admission creates all summary storage before a walk. Standard scope
       calls only local fuel and standard comparator primitives: no reserve
       or arbitrary callback can evict a borrowed data block mid-walk. *)
    (* Return scalar result refs only. No storage record or array alias
       survives this callee into a callback, recursion or failure frontier. *)
    fun scope_results (slot:closed_scope_data option ref) =
      case !slot of NONE => NONE
      | SOME {loose,nodes,height,...} => SOME(slot,loose,nodes,height)
    val summarized = case layout of ScopedPrecheckedLayout (_,slot) =>
        if standard_type_hooks () then scope_results slot else NONE
      | _ => NONE
    fun root id = let val t = tm id
      val _ = if tysame (typ t,type_recipe ~1 "min" "bool" []) then ()
              else raise Fail "non-boolean goal"
    in case summarized of NONE=>scope 0 [] t
      | SOME (slot,loose,nodes,height)=>let
        fun node_id (Free(i,_,_))=i | node_id(Bound(i,_,_))=i
          | node_id(Const(i,_,_,_))=i | node_id(Apply(i,_,_,_))=i
          | node_id(Abs(i,_,_,_))=i
        fun add a b=if a>=4194305-b then 4194305 else a+b
        fun above n=Int.min(4097,n+1)
        (* Three prepaid result refs avoid a tuple allocation at every
           unfolded visit. Certificates occupy prepaid slots. *)
        fun leaf n=(loose:=n;nodes:=1;height:=0)
        (* Unusable proofs retain the literal failure frontier. Entry
           debits have already happened exactly once at this node. *)
        fun frontier depth env t=case t of
            Bound(_,i,typ)=>if i<length env andalso
                tysame(List.nth(env,i),typ) then ()
              else raise Fail "unbound or mistyped"
          | Apply(_,f,x,_)=>(scope(depth+1)env f;scope(depth+1)env x)
          | Abs(_,typ,b,_)=>scope(depth+1)(typ::env)b
          | _=>()
        (* Return only a scalar status. No prior slot record survives this
           callee into a recursive miss or literal failure frontier. *)
        fun lookup id = case !slot of NONE=>0
          | SOME {storage,...} => (case storage of
              SparseScopes(keys,counts,heights) => let
                val at=id mod Array.length counts
                val n=Array.sub(counts,at)
              in if n=0 then 0 else if Array.sub(keys,at)<>id then 2
                 else (nodes:=n;height:=Array.sub(heights,at);1) end
            | DenseScopes(counts,heights) =>
                if id<0 orelse id>=Array.length counts then 0 else let
                  val n=Array.sub(counts,id)
                in if n=0 then 0 else
                    (nodes:=n;height:=Array.sub(heights,id);1) end
            | PackedDenseScopes values =>
                if id<0 orelse id>=Array.length values then 0 else let
                  val code=Array.sub(values,id)
                in if code=0 then 0 else
                  (nodes:=code div packed_scope_radix;
                   height:=code mod packed_scope_radix;1) end
            | PackedSparseScopes(keys,values) => let
                val at=id mod Array.length values
                val code=Array.sub(values,at)
              in if code=0 then 0 else if Array.sub(keys,at)<>id then 2
                 else (nodes:=code div packed_scope_radix;
                   height:=code mod packed_scope_radix;1) end)
        (* Reacquire the current owner after child publications. Both
           representations publish only scalar array cells; no old slot
           record, array borrower or per-entry object crosses recursion. *)
        fun dense_storage () = case !slot of
            SOME {storage=DenseScopes _,...}=>true
          | SOME {storage=PackedDenseScopes _,...}=>true | _=>false
        fun publish_dense id = Thread_Attributes.with_attributes
          Thread_Attributes.no_interrupts (fn _=>case !slot of
            SOME {storage=DenseScopes(counts,heights),...}=>
              if id<0 orelse id>=Array.length counts orelse
                  Array.sub(counts,id)>0 then () else
                (* Zero is unset. A fault before commit leaves no usable
                   partial proof; queued IRQs see both writes. No callback
                   or allocation occurs between these writes. *)
                ((!test_scope_publish_probe)("dense-before",id);
                 Array.update(heights,id,!height);
                 (!test_scope_publish_probe)("dense-height",id);
                 Array.update(counts,id,!nodes);
                 (!test_scope_publish_probe)("dense-after",id))
          | SOME {storage=PackedDenseScopes values,...}=>
              if id<0 orelse id>=Array.length values orelse
                  Array.sub(values,id)>0 then () else
                ((!test_scope_publish_probe)("dense-before",id);
                 (!test_scope_publish_probe)("dense-height",id);
                 Array.update(values,id,!nodes*packed_scope_radix+ !height);
                 (!test_scope_publish_probe)("dense-after",id))
          | _=>())
        fun publish_sparse id = Thread_Attributes.with_attributes
          Thread_Attributes.no_interrupts (fn _=>case !slot of
            SOME {storage=SparseScopes(keys,counts,heights),...}=>let
              val at=id mod Array.length counts
              val old=Array.sub(counts,at)
            in if !nodes<=old then () else
                (* Invalidate before changing either proof field. The final
                   positive count commits this exact key/height together. *)
                ((!test_scope_publish_probe)("before",id);
                 Array.update(counts,at,0);
                 (!test_scope_publish_probe)("invalidated",id);
                 Array.update(keys,at,id);
                 (!test_scope_publish_probe)("key",id);
                 Array.update(heights,at,!height);
                 (!test_scope_publish_probe)("height",id);
                 Array.update(counts,at,!nodes);
                 (!test_scope_publish_probe)("after",id)) end
          | SOME {storage=PackedSparseScopes(keys,values),...}=>let
              val at=id mod Array.length values
              val old=Array.sub(values,at) div packed_scope_radix
            in if !nodes<=old then () else
                (* Zero invalidates; the last native store commits both
                   proof fields for the exact key, under the same mask. *)
                ((!test_scope_publish_probe)("before",id);
                 Array.update(values,at,0);
                 (!test_scope_publish_probe)("invalidated",id);
                 Array.update(keys,at,id);
                 (!test_scope_publish_probe)("key",id);
                 (!test_scope_publish_probe)("height",id);
                 Array.update(values,at,!nodes*packed_scope_radix+ !height);
                 (!test_scope_publish_probe)("after",id))
            end
          | _=>())
        fun publish id = if !loose<>0 orelse !nodes<=1 then ()
          else if dense_storage () then publish_dense id
          else publish_sparse id
        fun walk depth env t = let
          val _=work:= !work+1
          val _=charge()
          val _=if depth<=4096 then spend_expansion fuel depth
            else raise CodecFailure(Resource "scope depth/work")
          val _=if !work<=4194304 then ()
            else raise CodecFailure(Resource "scope depth/work")
          val id=node_id t
          val status=lookup id
        in if status=1 then let val n= !nodes and h= !height
          in if n<=4194304-(!work-1) andalso h<=4096-depth then
              (test_scope_hits:= !test_scope_hits+1;
                 work:= !work+n-1;loose:=0)
            (* This cannot return: a proved positive closed subtree which
               does not fit must hit its literal node/depth/fuel frontier.
               No stale result refs are consumed after that failure. *)
            else frontier depth env t
          end
          else miss depth env t
        end
        and miss depth env t=let
          val _=body depth env t
        in publish(node_id t) end
        and body depth env t=case t of
            Bound(_,i,typ)=>
              (if i<length env andalso tysame(List.nth(env,i),typ)
               then () else raise Fail "unbound or mistyped";
               leaf(if i>=4096 then 4097 else i+1))
          | Apply(_,f,x,_)=>let
              val _=walk(depth+1)env f
              val left_loose= !loose and left_nodes= !nodes
              val left_height= !height
              val _=walk(depth+1)env x
            in loose:=Int.max(left_loose,!loose);
               nodes:=add 1 (add left_nodes (!nodes));
               height:=above(Int.max(left_height,!height)) end
          | Abs(_,typ,b,_)=>
              (walk(depth+1)(typ::env)b;
               loose:=Int.max(0,!loose-1);nodes:=add 1 (!nodes);
               height:=above(!height))
          | _=>leaf 0
      in walk 0 [] t end end
    in app root hyps; root result end
    fun chain EQUAL f = f () | chain x _ = x
    fun namecmp ((a,b),(c,d)) =
      chain (codec_string_compare (b,d)) (fn () => codec_string_compare (a,c))
    fun cmp_list cmp ([],[]) = EQUAL
      | cmp_list _ ([],_) = LESS | cmp_list _ (_,[]) = GREATER
      | cmp_list cmp (a::aa,b::bb) =
          chain (cmp (a,b)) (fn () => cmp_list cmp (aa,bb))
    fun tycmp pair = (charge (); case pair of
        (V (_,a),V (_,b)) => codec_string_compare (a,b)
      | (V _,_) => LESS | (_,V _) => GREATER
      | (T (_,a,b,x,_),T (_,c,d,y,_)) =>
          chain (namecmp ((a,b),(c,d))) (fn () => cmp_list tycmp (x,y)))
    fun rank (Free _) = 0 | rank (Bound _) = 1 | rank (Const _) = 2
      | rank (Apply _) = 3 | rank (Abs _) = 4
    fun termcmp (a,b) = (charge ();
      if rank a <> rank b then Int.compare (rank a,rank b) else
      case (a,b) of
          (Free (_,x,t),Free (_,y,u)) =>
            chain (codec_string_compare (x,y)) (fn () => tycmp (t,u))
        | (Bound (_,i,_),Bound (_,j,_)) => Int.compare (i,j)
        | (Const (_,a,b,t),Const (_,c,d,u)) =>
            chain (namecmp ((a,b),(c,d))) (fn () => tycmp (t,u))
        | (Apply (_,f,x,_),Apply (_,g,y,_)) =>
            chain (termcmp (f,g)) (fn () => termcmp (x,y))
        | (Abs (_,t,x,_),Abs (_,u,y,_)) =>
            chain (tycmp (t,u)) (fn () => termcmp (x,y))
        | _ => raise Fail "term comparator")
    fun ordered_roots hyps = if ordered termcmp (map tm hyps) then ()
            else raise Fail "noncanonical hypothesis order"
    fun canonical_roots (hyps,result) = let
    val references = case references of SOME values => values
      | NONE => raise CodecFailure
          (Internal "canonical replay of prechecked layout")
    val seen = Array.array (count,false)
    val next = ref 0
    fun visit depth id = let val _ = charge ()
      val _ = if depth <= 4096 then ()
              else raise CodecFailure (Resource "recipe depth")
      val n = field_index id in
      if n >= count then raise Fail "node index" else
      if Array.sub(seen,n) then () else let
        val (bytes,refs) = case Array.sub(references,n) of
            SOME value => value | NONE => raise Fail "node shape"
        val _ = spend_bytes bytes
        val _ = app (visit (depth+1)) refs
        val _ = if n = !next then () else raise Fail "noncanonical node order"
        val _ = next := !next + 1
        val _ = Array.update(seen,n,true)
      in () end end
    val _ = app (visit 0) (hyps @ [result])
    val _ = if !next=count then () else raise Fail "unreachable recipes"
    in () end
  in {node=node,define=define,verified=verified,
      activate=activate,scope=scope_roots,
      ordered=ordered_roots,canonical=canonical_roots,
      arities=arities_for} end
  val test_active_goals = ref 0
  fun oracle_nat s = case Int.fromString s of SOME n =>
      if n >= 0 andalso Int.toString n = s then n else raise Fail "integer"
    | NONE => raise Fail "integer"
  fun oracle_frames s = let
    val _ = spend_bytes (size s)
    val pos = ref 0
    fun decimal a b = let val digits = String.substring (s,a,b-a) in
      case Int.fromString digits of SOME n =>
        if n >= 0 andalso Int.toString n = digits then n
        else raise Fail "noncanonical frame length"
      | NONE => raise Fail "frame length" end
    fun one () = let
      val a = !pos
      fun colon i = if i >= size s then raise Fail "frame colon"
        else if String.sub (s,i) = #":" then i else colon (i+1)
      val b = colon a
      val n = decimal a b
      val _ = if n <= size s-b-1 then () else raise Fail "frame bounds"
      val _ = pos := b+1+n
    in String.substring (s,b+1,n) end
    fun loop xs = if !pos = size s then rev xs else loop (one ()::xs)
  in loop [] end
  fun oracle_fields tag s = case oracle_frames s of t::xs =>
        if same (t,tag) then xs else raise Fail "frame tag"
      | [] => raise Fail "empty frame"
(* Fixture-only oracle from reviewed 2647f4c8e4, with its resource fix. *)
  fun legacy_goal arities fuel descriptors active s = let
    val nat = oracle_nat and frames = oracle_frames
    val fields = oracle_fields
    val binder_source = ref Term.genvar
    val canonical_scan = ref (0 : IntInf.int)
    datatype rty = V of int * string
                 | T of int * string * string * rty list * IntInf.int
    datatype rtm = Free of string * rty | Bound of int * rty
                 | Const of int * string * string * rty
                 | Apply of rtm * rtm * rty | Abs of rty * rtm * rty
    datatype recipe = Ty of rty * int | Tm of rtm
    fun charge () = spend_expansion fuel 1
    fun index_charge () = spend_index fuel 1
    val Work {expansion=type_fuel,expansion_limit=type_limit,...} = fuel
    val type_cap = type_limit + 1
    fun type_work (V _) = 1 : IntInf.int
      | type_work (T (_,_,_,_,work)) = work
    (* Count the old unfolded holty traversal, including repeated DAG edges.
       Saturation bounds summary arithmetic before any kernel construction. *)
    fun type_recipe id thy name args = T (id,thy,name,args,
      foldl (fn (t,n) => IntInf.min (type_cap,n + type_work t)) 1 args)
    fun charge_type t = let val amount = type_work t in
      if amount > type_limit - !type_fuel then
        raise CodecFailure (Resource "expansion work")
      else type_fuel := !type_fuel + amount
    end
    fun tysame (a,b) = (charge (); case (a,b) of
        (V (_,x),V (_,y)) => same_type_name (x,y)
      | (T (_,a,b,x,_),T (_,c,d,y,_)) => same_type_name (a,c) andalso
          same_type_name (b,d) andalso
          length x=length y andalso ListPair.allEq tysame (x,y)
      | _ => false)
    val (nodes, hyps, result) = case fields "goal-dag" s of [a,b,c] =>
      (fields "nodes" a, fields "hyp" b, c) | _ => raise Fail "goal"
    val count = length nodes
    val _ = if count <= 4194304 then () else raise Fail "recipe limit"
    val recipes = Array.array (count, NONE : recipe option)
    val references = Array.array (count, NONE : (int * string list) option)
    (* Frame decoding is canonical and injective, so a sequence of exact
       atom IDs is an exact identity for its framed recipe. *)
    val (atom,_) = new_atom_index index_charge atom_hash 200000000 limit
    fun atom_key fields = map atom fields
    val (recipe_key,_) = new_key_index index_charge
      (numeric_key_hash index_charge) count 200000000
    (* Parsed recipe IDs are local exact identities. Cache only native types
       and validated constants; terms involving binders remain per visit. *)
    datatype native_recipe = NativeType of hol_type | NativeConst of term
    val native_recipes = Array.array
      (if active then count else 0, NONE : native_recipe option)
    fun get i = let val n = nat i in
      if n < count then case Array.sub(recipes,n) of SOME v => v
        | NONE => raise Fail "forward" else raise Fail "node index" end
    fun ty i = case get i of Ty (t,_) => t | _ => raise Fail "type sort"
    fun tydepth i = case get i of Ty (_,d) => d | _ => raise Fail "type sort"
    fun tm i = case get i of Tm t => t | _ => raise Fail "term sort"
    fun typ (Free (_,t)) = t | typ (Bound (_,t)) = t
      | typ (Const (_,_,_,t)) = t
      | typ (Apply (_,_,t)) = t | typ (Abs (_,_,t)) = t
    fun native_slot i =
      if active andalso i >= 0 andalso i < count then
        Array.sub (native_recipes,i)
      else raise Fail "native recipe index"
    fun native_type t = let
      val id = case t of V (i,_) => i | T (i,_,_,_,_) => i
      fun construct () = case t of
          V (_,n) => input_hol "type variable" (fn () => Type.mk_vartype n)
        | T (_,thy,name,args,_) => let val args' = map native_type args in
            input_hol "type constructor" (fn () => Type.mk_thy_type
              {Thy=thy, Tyop=name, Args=args'}) end
    in if id = ~1 then construct () else
      case native_slot id of
          SOME (NativeType result) => result
        | NONE => let val result = construct () in
            Array.update (native_recipes,id,SOME (NativeType result));
            result
          end
        | _ => raise Fail "native type sort"
    end
    (* Precharge before cache access as well as kernel calls: a compact type
       DAG can trigger an unfolded traversal inside kernel constant matching.
       Internal cache construction consumes this prepaid work only once. *)
    fun holty t = (charge_type t; native_type t)
    fun node (wire, i) = let
      val parts = frames wire
      val key = atom_key parts
      val (_,added) = recipe_key key (fn () => ())
      val _ = if added then () else raise Fail "duplicate recipe"
      val recipe = case parts of
          ["v",name] => Ty (V (i,name),1)
        | "t"::thy::name::args => let
            val ts = map ty args
            val depth = 1 + foldl Int.max 0 (map tydepth args)
            val _ = if depth <= 4096 then ()
                    else raise CodecFailure (Resource "type depth")
            fun register descriptor = let
              val arity_key = sequence "qualified-type" [descriptor,thy,name]
              in case Redblackmap.peek (!arities,arity_key) of
                  NONE => arities := dadd arity_key (length ts) (!arities)
                | SOME n => if n=length ts then ()
                            else raise Fail "foreign arity" end
            val _ = app register descriptors
            val _ = if active then
              (case Type.op_arity {Thy=thy,Tyop=name} of
                 SOME n => if n=length ts then () else raise Fail "type arity"
               | NONE => raise Fail "missing type") else ()
          in Ty (type_recipe i thy name ts,depth) end
        | ["F",name,t] => Tm (Free (name,ty t))
        | ["B",n,t] => Tm (Bound (nat n,ty t))
        | ["C",thy,name,t] => let val typ = ty t
            val _ = if active then
              let val hty = holty typ
                  val native = input_hol "constant" (fn () =>
                    Term.mk_thy_const {Thy=thy,Name=name,Ty=hty})
              in Array.update (native_recipes,i,SOME (NativeConst native)) end
              else ()
          in Tm (Const (i,thy,name,typ)) end
        | ["A",f,x] => let val f' = tm f and x' = tm x
            val result = case typ f' of T (_,"min","fun",[d,r],_) =>
                 if tysame (d,typ x') then r
                 else raise Fail "application domain"
              | _ => raise Fail "application function"
          in Tm (Apply (f',x',result)) end
        | ["L",t,b] => let val arg = ty t and body = tm b
          in Tm (Abs (arg,body,type_recipe ~1 "min" "fun" [arg,typ body])) end
        | _ => raise Fail "node shape"
      val _ = Array.update(recipes,i,SOME recipe)
      (* Keep the validated references for the canonical-order walk.  The
         walk still accounts for the original frame read at its usual point. *)
      val refs = case parts of
          ["v",_] => [] | "t"::_::_::args => args
        | ["F",_,t] => [t] | ["B",_,t] => [t]
        | ["C",_,_,t] => [t] | ["A",x,y] => [x,y]
        | ["L",t,b] => [t,b] | _ => raise Fail "node shape"
      val _ = Array.update(references,i,SOME (size wire,refs))
    in i+1 end
    val _ = foldl node 0 nodes
    val work = ref 0
    fun scope depth env t = let
      val _ = work := !work + 1
      val _ = charge ()
      val _ = if depth <= 4096 then spend_expansion fuel depth
        else raise CodecFailure (Resource "scope depth/work")
      val _ = if !work <= 4194304 andalso depth <= 4096 then ()
              else raise CodecFailure (Resource "scope depth/work")
    in case t of
        Bound (i,typ) => if i < length env andalso tysame (List.nth(env,i),typ)
                         then () else raise Fail "unbound or mistyped"
      | Apply (f,x,_) => (scope (depth+1) env f; scope (depth+1) env x)
      | Abs (typ,b,_) => scope (depth+1) (typ::env) b
      | _ => () end
    fun root id = let val t = tm id
      val _ = if tysame (typ t,type_recipe ~1 "min" "bool" []) then ()
              else raise Fail "non-boolean goal"
    in scope 0 [] t end
    val _ = app root hyps
    val _ = root result
    fun chain EQUAL f = f () | chain x _ = x
    fun namecmp ((a,b),(c,d)) =
      chain (codec_string_compare (b,d)) (fn () => codec_string_compare (a,c))
    fun cmp_list cmp ([],[]) = EQUAL
      | cmp_list _ ([],_) = LESS | cmp_list _ (_,[]) = GREATER
      | cmp_list cmp (a::aa,b::bb) =
          chain (cmp (a,b)) (fn () => cmp_list cmp (aa,bb))
    fun tycmp pair = (charge (); case pair of
        (V (_,a),V (_,b)) => codec_string_compare (a,b)
      | (V _,_) => LESS | (_,V _) => GREATER
      | (T (_,a,b,x,_),T (_,c,d,y,_)) =>
          chain (namecmp ((a,b),(c,d))) (fn () => cmp_list tycmp (x,y)))
    fun rank (Free _) = 0 | rank (Bound _) = 1 | rank (Const _) = 2
      | rank (Apply _) = 3 | rank (Abs _) = 4
    fun termcmp (a,b) = (charge ();
      if rank a <> rank b then Int.compare (rank a,rank b) else
      case (a,b) of
          (Free (x,t),Free (y,u)) =>
            chain (codec_string_compare (x,y)) (fn () => tycmp (t,u))
        | (Bound (i,_),Bound (j,_)) => Int.compare (i,j)
        | (Const (_,a,b,t),Const (_,c,d,u)) =>
            chain (namecmp ((a,b),(c,d))) (fn () => tycmp (t,u))
        | (Apply (f,x,_),Apply (g,y,_)) =>
            chain (termcmp (f,g)) (fn () => termcmp (x,y))
        | (Abs (t,x,_),Abs (u,y,_)) =>
            chain (tycmp (t,u)) (fn () => termcmp (x,y))
        | _ => raise Fail "term comparator")
    val _ = if ordered termcmp (map tm hyps) then ()
            else raise Fail "noncanonical hypothesis order"
    val seen = Array.array (count,false)
    val next = ref 0
    fun visit depth id = let val _ = charge ()
      val _ = if depth <= 4096 then ()
              else raise CodecFailure (Resource "recipe depth")
      val n = nat id in
      if n >= count then raise Fail "node index" else
      if Array.sub(seen,n) then () else let
        val (bytes,refs) = case Array.sub(references,n) of
            SOME value => value | NONE => raise Fail "node shape"
        val _ = spend_bytes bytes
        val _ = app (visit (depth+1)) refs
        val _ = if n = !next then () else raise Fail "noncanonical node order"
        val _ = next := !next + 1
        val _ = Array.update(seen,n,true)
      in () end end
    val _ = app (visit 0) (hyps @ [result])
    val _ = if !next=count then () else raise Fail "unreachable recipes"
    val free_names = if active then Array.foldr (fn (r, acc) => case r of
        SOME (Tm (Free (name,_))) => dadd name () acc | _ => acc)
        (dempty codec_string_compare) recipes else dempty codec_string_compare
    fun native env names t = (charge (); case t of
        Free (name,typ) => let val hty = holty typ in
          input_hol "free variable" (fn () => Term.mk_var (name,hty)) end
      | Bound (n,_) => List.nth (env,n)
      | Const (i,_,_,typ) =>
          (charge_type typ;
           case native_slot i of
              SOME (NativeConst result) => result
            | _ => raise Fail "missing validated constant")
      | Apply (f,x,_) => let
          val f' = native env names f
          val x' = native env names x
        in input_hol "application" (fn () => Term.mk_comb (f',x')) end
      | Abs (typ,b,_) => let
          val hty = holty typ
          val proposed = #1 (Term.dest_var ((!binder_source) hty))
          fun fresh name = (charge (); spend_bytes (size name);
            if dmem name names then fresh (name ^ "'") else name)
          val chosen = fresh proposed
          val v = Term.mk_var (chosen,hty)
        val body = native (v::env) (dadd chosen () names) b
        in input_hol "abstraction" (fn () => Term.mk_abs (v,body)) end)
    (* A metered counterpart of goal_text, for already ordered hypotheses. *)
    fun bounded_goal_text (hs,c) = let
      val (node_key,_) = new_key_index index_charge
        (numeric_key_hash index_charge) count 200000000
      val definitions = ref []
      val next = ref 0
      val bseq = bounded_sequence
      fun node tag fields = let
        val key = atom_key (tag::fields)
        fun make () = let val id = Int.toString (!next)
              val text = bseq tag fields
          in next := !next+1; definitions := text :: !definitions; id end
      in #1 (node_key key make) end
      fun ty t = (charge ();
        if Type.is_vartype t then node "v" [Type.dest_vartype t]
        else let val {Thy,Tyop,Args} = Type.dest_thy_type t
          in node "t" (Thy::Tyop::map ty Args) end)
      fun eq_hol_type (a,b) = (charge ();
        if Type.is_vartype a then
          if Type.is_vartype b then let
            val x = Type.dest_vartype a and y = Type.dest_vartype b
            val _ = spend_bytes (size x)
            val _ = spend_bytes (size y)
          in x=y end else false
        else if Type.is_vartype b then false else let
          val {Tyop=x,Args=xs,...} = Type.dest_thy_typeid a
          val {Tyop=y,Args=ys,...} = Type.dest_thy_typeid b
          val {Thy=xt,Name=xn} = KernelSig.name_of_id x
          val {Thy=yt,Name=yn} = KernelSig.name_of_id y
          val _ = app (spend_bytes o size) [xt,xn,yt,yn]
        in KernelSig.id_compare (x,y)=EQUAL andalso
           length xs=length ys andalso ListPair.allEq eq_hol_type (xs,ys) end)
      fun eqvar (a,b) = let
        val (x,xt) = dest_var a and (y,yt) = dest_var b
        val _ = spend_bytes (size x)
        val _ = spend_bytes (size y)
      in x=y andalso eq_hol_type (xt,yt) end
      fun index _ [] = NONE
        | index v (b::bs) = (charge ();
            if eqvar (v,b) then SOME 0
            else Option.map (fn n => n+1) (index v bs))
      fun walk bound t = (charge ();
        if is_var t then let val (name,typ) = dest_var t in
          case index t bound of
              NONE => node "F" [name,ty typ]
            | SOME n => node "B" [Int.toString n,ty typ] end
        else if is_const t then let val {Thy,Name,Ty=typ} = dest_thy_const t
          in node "C" [Thy,Name,ty typ] end
        else if is_comb t then node "A"
          [walk bound (rator t),walk bound (rand t)]
        else let val (v,b) = dest_abs t
          in node "L" [ty (type_of v),walk (v::bound) b] end)
      (* The neutral comparator already checked order. Active symbols were
         resolved in this one fresh context, so same qualified names have
         the same kernel ID; its order is exactly the live Term.compare. *)
      val hypotheses = map (walk []) hs
      val conclusion = walk [] c
    in bseq "goal-dag" [bseq "nodes" (rev (!definitions)),
         bseq "hyp" hypotheses, conclusion] end
    val _ = if active then let
       val hs = map (native [] free_names o tm) hyps
       val c = native [] free_names (tm result)
       val generated = bounded_goal_text (hs,c)
       val prior_scan = scan_used ()
       val equal = codec_string_compare (generated,s)=EQUAL
       val _ = canonical_scan := !canonical_scan + (scan_used () - prior_scan)
       in if equal then () else raise Fail "noncanonical goal" end else ()
  in () end
  fun goal_with_live live arities fuel descriptors active s = if !test_use_legacy_goal then
    legacy_goal arities fuel descriptors active s else let
    val _ = if active then test_active_goals := !test_active_goals + 1
            else ()
    val root_wire = {owner=s,start=0,len=size s}
    val (nodes, hyps, result) =
      case span_fields "goal-dag" root_wire of [a,b,c] =>
        (span_fields "nodes" a,map span_text (span_fields "hyp" b),
         span_text c) | _ => raise Fail "goal"
    val count = length nodes
    val _ = if count <= 4194304 then () else raise Fail "recipe limit"
    val graph = new_recipe_graph live arities fuel descriptors
      active active count (fn _ => ()) (RetainCanonical NONE)
    val _ = foldl (#node graph) 0 nodes
    val roots = (map Text hyps,Text result)
    val _ = (#scope graph) roots
    val _ = (#ordered graph) (#1 roots)
    val _ = (#canonical graph) roots
  in () end
  fun goal arities fuel descriptors active s =
    goal_with_live NONE arities fuel descriptors active s
  val goal_stats = ref (0,0,0)
  fun new_goal_cache current arities
      (fuel as Work {index_limit,...}) max_count max_bytes = let
    (* Independent optimization fuel; never spend or enlarge public work.
       Keep the old floor while scaling with the bounded encoded input. *)
    val private_limit = IntInf.max
      (IntInf.fromInt (Int.max (0,max_bytes div 8)),index_limit)
    val live = SOME
      (new_live_validation current private_limit max_count max_bytes)
    val _ = test_live_instance := live
    fun cmp ((a,b,c),(x,y,z)) =
      case (if a=x then EQUAL else if a then GREATER else LESS) of EQUAL =>
      (case codec_string_compare (b,y) of EQUAL =>
         codec_string_compare (c,z) | ord => ord) | ord => ord
    val cache = ref (dempty cmp)
    val count = ref 0 and bytes = ref 0
    fun bump_hit () = let val (h,m,f) = !goal_stats
      in goal_stats := (h+1,m,f) end
    fun bump_miss () = let val (h,m,f) = !goal_stats
      in goal_stats := (h,m+1,f) end
    fun bump_full () = let val (h,m,f) = !goal_stats
      in goal_stats := (h,m,f+1) end
    fun contains key = Option.isSome (Redblackmap.peek (!cache,key))
    fun remember (key as (_,descriptor,s)) =
      if contains key then () else let
        val amount = size descriptor + size s
      in if !count < max_count andalso amount <= max_bytes - !bytes then
           (cache := dadd key () (!cache); count := !count+1;
            bytes := !bytes+amount)
         else bump_full () end
    fun run descriptor active s = let val key = (active,descriptor,s)
      in if contains key then bump_hit () else
        (bump_miss ();
         goal_with_live live arities fuel [descriptor] active s; remember key)
      end
    (* One active validation also proves the neutral property for the same
       exact goal. The shared bounded cache retains both ordinary keys; if a
       key is already present, execute only its still-missing counterpart. *)
    fun combined source target s =
      if contains (false,source,s) then run target true s
      else if contains (true,target,s) then run source false s
      else (bump_miss ();
            goal_with_live live arities fuel [source,target] true s;
            remember (false,source,s); remember (true,target,s))
  in {run=run,combined=combined} end
  fun saved goal_for active compatibility s = case fields "saved-premise" s of
      [c,name,statement] =>
        if same (c,compatibility) andalso name<>""
        then goal_for compatibility active statement
        else raise Fail "saved compatibility/name"
    | _ => raise Fail "saved shape"
  fun document_with_hash feature_hash goal_for active key
      compatibility schema subject features = let
    val wire = {owner=key,start=0,len=size key}
    val (subj, fs) = case span_fields "document" wire of [c,s,u,f] =>
      if same (span_text c,compatibility) andalso same (span_text s,schema)
      then (u, span_fields "features" f)
      else raise Fail "document context" | _ => raise Fail "document shape"
    val _ = if ordered span_compare fs andalso length fs <= #features limits
            then () else raise Fail "features"
    val actual = test_hash_set_at 1 (map feature_hash fs)
    val _ = if actual = features then () else raise Fail "feature hashes"
    val _ = case (span_frames subj,subject) of
        ([tag,g],NONE) => if span_text tag="anonymous" then
            goal_for compatibility active (span_text g)
          else raise Fail "subject"
      | ([tag,s],SOME expected) => if span_text tag="saved" then
          let val text = span_text s in
            if same (text,expected) then
              saved goal_for active compatibility text
            else raise Fail "saved subject"
          end else raise Fail "subject"
      | _ => raise Fail "subject"
  in length fs end
  fun oracle_document goal_for active key compatibility schema subject features = let
    val (subj, fs) = case fields "document" key of [c,s,u,f] =>
      if same (c,compatibility) andalso same (s,schema)
      then (u, fields "features" f)
      else raise Fail "document context" | _ => raise Fail "document shape"
    val _ = if ordered codec_string_compare fs andalso
               length fs <= #features limits
            then () else raise Fail "features"
    val actual = unique Int.compare (map hash_string fs)
    val _ = if actual = features then () else raise Fail "feature hashes"
    val _ = case (frames subj,subject) of
        (["anonymous",g],NONE) => goal_for compatibility active g
      | (["saved",s],SOME expected) =>
          if same (s,expected) then saved goal_for active compatibility s
          else raise Fail "saved subject"
      | _ => raise Fail "subject"
  in length fs end
  fun document goal_for active key compatibility schema subject features =
    document_with_hash span_hash goal_for active key compatibility schema
      subject features
  fun canonical_int s = let
    fun original () = case Int.fromString s of SOME n =>
          if Int.toString n = s then n else raise Fail "noncanonical integer"
        | NONE => raise Fail "integer"
  in canonical_decimal Int.maxInt original s 0 (size s) end
  fun origin s = case frames s of ["human",_] => ()
      | ["checked-minimized",_] => () | _ => raise Fail "provenance format"
  fun descriptor_version n = if n=1 then ()
    else raise CodecFailure (Unsupported "descriptor")
  exception UnavailableBinding
  fun control_checker () = let
    val seen = ref (dempty codec_string_compare)
    val bytes = ref 0
    val count = ref 0
  in fn (compatibility,schema) => let
    val key = sequence "control" [compatibility,schema]
  in if dmem key (!seen) then () else
    let val size' = !bytes + size key and count' = !count + 1
        val _ = if size' <= 16777216 andalso count' <= 8192 then ()
                else raise CodecFailure (Resource "control")
    in bytes := size'; count := count'; seen := dadd key () (!seen) end
  end end
  val restore_limit = ref 1000000000
  val shared_restore = ref (NONE : int ref option)
  datatype loaded = Loaded of
    {projection:state, retained:state, inactive:int,
     witnesses:(string, string option) Redblackmap.dict,
     source_keys:(observation_key, observation_key) Redblackmap.dict}
  fun phase name f = f ()
    handle CodecFailure (Resource reason) =>
      raise CodecFailure (Resource ("encode " ^ name ^ ": " ^ reason))
         | Overflow => raise CodecFailure
             (Resource ("encode " ^ name ^ ": arithmetic overflow"))
         | Size => raise CodecFailure
             (Resource ("encode " ^ name ^ ": allocation size"))
  fun envelope prefix digest = phase "envelope" (fn () =>
    bounded_concat [prefix,digest])
  fun encode witness (State {observations, ...}) = let
    (* Assign bounded temporary IDs once, then map them to sorted wire IDs. *)
    val all_strings = ref (dempty codec_string_compare)
    val all_descriptors = ref (dempty codec_string_compare)
    val witnesses = ref (dempty codec_string_compare)
    val nstrings = ref 0 and ndescriptors = ref 0 and nrefs = ref 0
    val check_control = control_checker ()
    fun intern table count s = case Redblackmap.peek (!table,s) of SOME id => id
      | NONE => let val id = !count
          val _ = if id < 200000000 then count := id+1
                  else raise CodecFailure (Resource "intern entries")
          val _ = table := dadd s id (!table)
        in id end
    fun collect s = let
      val _ = if !nrefs < 200000000 then nrefs := !nrefs+1
              else raise CodecFailure (Resource "reference work")
    in intern all_strings nstrings s end
    fun descriptor_key (compatibility,schema) =
      sequence "descriptor-v1" [compatibility,schema]
    fun gather (_, e : entry) = let
      val Observation {document,premises,provenance,incidences,...} =
        #observation e
      val {key,compatibility,schema,subject_fact,features} = document
      val key = identity_text key
      val subject_fact = Option.map identity_text subject_fact
      val premises = map identity_text premises
      val descriptor = descriptor_key (compatibility,schema)
      val _ = check_control (compatibility,schema)
      val did = intern all_descriptors ndescriptors descriptor
      val kid = collect key
      val _ = collect compatibility
      val _ = collect schema
      val _ = if dmem descriptor (!witnesses) then () else let
        val w = witness {compatibility=compatibility,schema=schema}
        val _ = case w of NONE => () | SOME value =>
          (check_control (value, ""); ignore (collect value))
      in witnesses := dadd descriptor w (!witnesses) end
      val sid = Option.map collect subject_fact
      val pids = map collect premises
      val oids = map (collect o #1) (dlist (#provenance e))
      val _ = if dmem provenance (#provenance e) then ()
        else raise CodecFailure (Internal "representative provenance")
      val representative = collect provenance
    in (kid,did,sid,features,pids,oids,representative,incidences) end
    val entries = phase "entries" (fn () => dlist observations)
    val rows = phase "gather" (fn () => map gather entries)
    val (strings,descriptors) = phase "index" (fn () =>
      (dlist (!all_strings),dlist (!all_descriptors)))
    fun mapping xs count = let
      val a = Array.array (count,0)
      val _ = foldl (fn ((_,old),i) => (Array.update (a,old,i); i+1)) 0 xs
    in a end
    val (string_ids,descriptor_ids) = phase "index" (fn () =>
      (mapping strings (!nstrings),mapping descriptors (!ndescriptors)))
    fun refstr i = word (Array.sub (string_ids,i))
    fun opt NONE = word 0 | opt (SOME i) = word 1 ^ refstr i
    fun descwire (d,_) = case fields "descriptor-v1" d of [c,s] =>
      (* These strings were interned by gather. *)
      word 1 ^ refstr (dfind c (!all_strings)) ^
      refstr (dfind s (!all_strings)) ^
      (case dfind d (!witnesses) of NONE => word 0
       | SOME w => word 1 ^ refstr (dfind w (!all_strings)))
      | _ => raise Fail "descriptor shape"
    fun row (kid,did,sid,features,pids,oids,representative,incidences) =
      refstr kid ^ word (Array.sub (descriptor_ids,did)) ^ opt sid ^
      seq (fn i => text (Int.toString i)) features ^ seq refstr pids ^
      seq refstr oids ^ refstr representative ^
      word (8 * (1 + length pids)) ^ word incidences
    val body = phase "serialize" (fn () => bounded_concat
      [seq (text o #1) strings, seq descwire descriptors, seq row rows])
    val prefix = phase "prefix" (fn () =>
      bounded_concat ["HHDLTA01", text body])
    val digest = phase "checksum" (fn () => checksum prefix)
    val wire = envelope prefix digest
  in wire end
  fun index_compare ((d,ps),(e,qs)) =
    case Int.compare (d,e) of EQUAL => list_compare Int.compare (ps,qs)
      | order => order
  fun track_collision rebound final_key indexed_key =
    case Redblackmap.peek (!rebound,final_key) of
        NONE => rebound := dadd final_key indexed_key (!rebound)
      | SOME earlier => if index_compare (earlier,indexed_key)=EQUAL then ()
                        else raise Fail "rebind collision"
  (* The cursor is bounded by this owner's CRC boundary. Advance before
     arithmetic, as take/explode/fold did even when a narrow int overflows. *)
  fun oracle_row_take wire stop position stage n =
    if n < 0 orelse n > stop - !position then raise Fail "truncated"
    else let val s = String.substring (wire,!position,n)
      val _ = test_row_event (stage ^ "-before")
      val _ = position := !position+n
      val _ = test_row_event (stage ^ "-after")
    in s end
  fun oracle_row_word wire stop position () =
    foldl (fn (c,n) => n*256+Char.ord c) 0
      (String.explode (oracle_row_take wire stop position "word" 4))
  fun oracle_row_number wire stop position u () =
    canonical_int (oracle_row_take wire stop position "number" (u ()))
  fun row_word wire stop position () = let
    val i = !position
    val _ = if 4 > stop-i then raise Fail "truncated" else ()
    val _ = test_row_event "word-before"
    val _ = position := i+4
    val _ = test_row_event "word-after"
    val a = Char.ord (String.sub (wire,i))
    val b = Char.ord (String.sub (wire,i+1))
    val c = Char.ord (String.sub (wire,i+2))
    val d = Char.ord (String.sub (wire,i+3))
  in ((a*256+b)*256+c)*256+d end
  fun row_number wire stop position u () = let
    val n = u ()
    val start = !position
    val _ = if n < 0 orelse n > stop-start then raise Fail "truncated" else ()
    val _ = test_row_event "number-before"
    val _ = position := start+n
    val _ = test_row_event "number-after"
    (* Parse the exact checked payload slice. Other spellings retain the
       ordinary signed/canonical error and overflow fallback. *)
    fun original () = canonical_int (String.substring (wire,start,n))
  in canonical_decimal Int.maxInt original wire start (start+n) end
  (* This frontend produces syntax only. It cannot manufacture a checked row
     or a neutral/live certificate, and is not an admission entry point. *)
  structure V2Syntax = struct
    datatype typ = Var of int | Oper of int * int * int vector
    datatype term = Free of int * int | Bound of int * int
      | Const of int * int * int | Apply of int * int | Abs of int * int
    type 'a table_view =
      {length:int,sub:int -> 'a,cursor_sub:int -> 'a}
    fun table_length ({length,...}:'a table_view) = length
    fun table_sub ({sub,...}:'a table_view,i) = sub i
    fun table_cursor_sub ({cursor_sub,...}:'a table_view,i) = cursor_sub i
    fun owned_table values = let fun get i = Vector.sub(values,i)
    in {length=Vector.length values,sub=get,cursor_sub=get} end
    fun table_appi f (values:'a table_view) = let
      fun loop i = if i=table_length values then () else
        (f (i,table_sub(values,i)); loop (i+1))
    in loop 0 end
    type descriptor = {compatibility:int,schema:int,witness:int option}
    type goal = {hypotheses:int vector,conclusion:int}
    type binding = {descriptor:int,name:int,goal:int}
    datatype subject = Anonymous of int | Saved of int
    datatype refs = OwnedRefs of int vector
      | WireRefs of {owner:string,start:int,count:int}
    type document = {descriptor:int,subject:subject,raw:refs,
                     features:int vector}
    type row = {document:int,premises:int vector,origins:int vector,
                representative:int,bytes:int,incidences:int}
    type arena = {atoms:string vector,descriptors:descriptor vector,
                  types:typ vector,terms:term table_view,goals:goal vector,
                  bindings:binding vector,documents:document vector,
                  rows:row vector}
    datatype meter = Meter of
      {scratch:int ref,peak:int ref,output:int ref,
       work:work ref,aggregate:work ref,
       payload:int ref,source:int ref,
       evictions:((unit -> unit) option ref) list ref}
    val test_render_capacity = ref (NONE : int option)
    val test_render_copy_probe = ref
      (fn (_ : string * string) => ())
    val test_length_event = ref
      (fn (_ : string * IntInf.int) => ())
    val test_length_output_limit = ref (NONE : int option)
    val scratch_limit = 33554432
    fun test_identity_seal (Meter {work,...}) = let
      val Work {index,expansion,expansion_limit,...}= !work
    in work:=Work {index=index,expansion=expansion,
      index_limit= !index,expansion_limit=expansion_limit} end
    fun test_identity_bound_work
        (Work {index,expansion,index_limit,expansion_limit}) =
      Work {index=index,expansion=expansion,expansion_limit=expansion_limit,
        index_limit=case !test_identity_work_limit of NONE=>index_limit
          | SOME n=>IntInf.min(index_limit,IntInf.fromInt n)}
    fun new_meter () = let val work =
      ref (test_identity_bound_work (new_work limit)) in Meter
      {scratch=ref 0,peak=ref 0,output=ref 0,work=work,aggregate=work,
       payload=ref 0,source=ref 0,
       evictions=ref []} end
    fun owner_meter
        (Meter {scratch,peak,output,aggregate,payload,source,evictions,...}) =
      Meter
      {scratch=scratch,peak=peak,output=output,payload=payload,source=source,
       work=ref (test_identity_bound_work (new_work limit)),
       aggregate=aggregate,
       evictions=evictions}
    val test_exact_index_step_remaining = ref 0
    fun step (Meter {work,aggregate,...}) () = let
      val Work {index,index_limit,...} = !work
      val Work {index=total,index_limit=total_limit,...} = !aggregate
      val _ = if 1 > index_limit- !index then
        raise CodecFailure (Resource "index work")
        else index := !index+1
      val _ = if PolyML.pointerEq(index,total) then ()
       else if 1 > total_limit- !total then
         raise CodecFailure (Resource "index work")
       else total := !total+1
      val _ = (!test_length_event) ("step",1)
    in if !test_exact_index_step_remaining=1 then
         (test_exact_index_step_remaining := 0; raise Interrupt)
       else if !test_exact_index_step_remaining>1 then
         test_exact_index_step_remaining :=
           !test_exact_index_step_remaining-1
       else () end
    fun test_original_unit_step (Meter {work,aggregate,...}) () = let
      val Work {index,...} = !work
      val Work {index=total,...} = !aggregate
      val _ = spend_index (!work) 1
      val _ = if PolyML.pointerEq(index,total) then ()
       else spend_index (!aggregate) 1
      val _ = (!test_length_event) ("step",1)
    in if !test_exact_index_step_remaining=1 then
         (test_exact_index_step_remaining := 0; raise Interrupt)
       else if !test_exact_index_step_remaining>1 then
         test_exact_index_step_remaining :=
           !test_exact_index_step_remaining-1
       else () end
    fun reconcile_work
        (Work {index,expansion,...}) bytes = let
      val Work {index_limit,expansion_limit,...} = new_work bytes
      val _ = if !index <= index_limit then () else
        raise CodecFailure (Resource "index work")
      val _ = if !expansion <= expansion_limit then () else
        raise CodecFailure (Resource "expansion work")
    in Work {index=index,expansion=expansion,
      index_limit=index_limit,expansion_limit=expansion_limit} end
    fun owner_work (Meter {work,...}) bytes = let
      val bounded = reconcile_work (!work) bytes
      val _ = work := bounded
    in bounded end
    fun reconcile_total (Meter {aggregate,...}) bytes =
      aggregate := reconcile_work (!aggregate) bytes
    fun reserve (Meter {scratch,peak,evictions,...}) amount = let
      val _ = (!test_length_event)
        ("reserve",IntInf.fromInt amount)
      val _ = if amount<0 orelse amount>scratch_limit then
        raise CodecFailure (Resource "v2 scratch") else ()
      val _ = if amount<=scratch_limit- !scratch then () else
        app (fn cell => case !cell of NONE => () | SOME clear => clear ())
          (!evictions)
    in if amount>scratch_limit- !scratch then
         raise CodecFailure (Resource "v2 scratch")
       else (scratch := !scratch+amount;
             peak := Int.max(!peak,!scratch)) end
    fun optional_cells (meter as Meter {scratch,...}) count bytes = let
      val amount = IntInf.fromInt count*IntInf.fromInt bytes+32
    in if count<0 orelse amount>IntInf.fromInt(scratch_limit- !scratch)
       then false else (reserve meter (IntInf.toInt amount); true) end
    fun output (Meter {output,...}) amount = let
      val _ = (!test_length_event) ("output",IntInf.fromInt amount)
    in if amount < 0 orelse amount > 2147483647 - !output then
        raise CodecFailure (Resource "expanded bytes")
      else (output := !output+amount; spend_bytes amount) end
    fun claim_source (Meter {source,...}) amount =
      if amount<0 orelse amount>IntInf.fromInt(limit- !source) then
        raise CodecFailure (Resource "wire")
      else source := !source+IntInf.toInt amount
    fun claim_payload (Meter {payload,...}) amount =
      if amount<0 orelse amount> #payload_bytes limits- !payload then
        raise CodecFailure (Resource "semantic state")
      else payload := !payload+amount
    fun release (Meter {scratch,...}) amount = let
      val _ = (!test_length_event) ("release",IntInf.fromInt amount)
    in if amount >= 0 andalso amount <= !scratch then
        scratch := !scratch-amount
      else raise CodecFailure (Internal "v2 scratch release") end
    fun clear_closed_scopes meter slot =
      Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
        (fn _=>let val amount=detach_closed_scopes slot
         in release meter amount end)
    (* Both representations share the existing symbol owner's lifetime.
       Dense uses one packed native-int array when the full proof fits,
       otherwise two arrays. The fixed2080 covers
       headers, holder/result refs and all allocation/publication frontiers;
       no record or SOME is allocated per dense node. Sparse denial fallback
       retains its original total96-byte-per-old-slot allowance, with six
       packed16-byte or four native24-byte slots, never alongside dense. *)
    val test_scope_enabled = ref true
    val test_scope_dense = ref true
    val test_scope_packed = ref false
    val test_scope_fixture_dense = ref false
    val test_scope_capacity = ref (NONE : int option)
    val test_scope_override = ref
      (NONE : closed_scope_data option ref option)
    val test_scope_probe = ref (fn (_ : string) => ())
    fun allocate_closed_scopes_with_credit meter count credit slot =
      if not(!test_scope_enabled) orelse Option.isSome(!slot) then ()
      else let
        fun allocate amount make = let
          val paid=ref false
          val outcome=Exn.capture(fn()=>Thread_Attributes.with_attributes
            Thread_Attributes.no_interrupts (fn _=>
              if not(optional_cells meter (amount-32) 1) then false
              else (paid:=true;(!test_scope_probe) "paid";slot:=SOME
                {storage=make(),loose=ref 0,nodes=ref 0,
                 height=ref 0,charge=amount};
                 (!test_scope_probe) "installed";true)))()
          fun close ()=Thread_Attributes.with_attributes
            Thread_Attributes.no_interrupts (fn _=>if not(!paid) then () else
              (paid:=false;slot:=NONE;release meter amount;
             (!test_scope_probe) "refunded"))
        in case outcome of Exn.Res value=>value
          | Exn.Exn error=>(ignore(Exn.capture close());Exn.reraise error) end
        val dense_hooks =
          (PolyML.pointerEq(!codec_compare_bytes,spend_scan) andalso
           PolyML.pointerEq(!codec_compare_steps,spend_comparison)) orelse
          (PolyML.pointerEq(!codec_compare_bytes,codec_compare_bytes_noop)
           andalso PolyML.pointerEq(!codec_compare_steps,
             codec_compare_steps_noop))
        val packed_dense= !test_scope_packed andalso
          (case Int.maxInt of NONE=>false
          | SOME maximum=>IntInf.fromInt maximum>=17184067584)
        val dense_width=if packed_dense then 8 else 16
        val dense_capacity=Int.min(count,#observations limits)
        val credit=Int.max(0,Int.min(credit,scratch_limit))
        (* Credit is a paid same-owner saving, not a quota or refund. Both
           products and their at-most2*scratch_limit sum are native-safe. *)
        val dense_fits= !test_scope_dense andalso dense_hooks andalso
          count>0 andalso
          count<Array.maxLen andalso
          count<=(scratch_limit-2080) div dense_width andalso
          dense_capacity>0 andalso
          dense_capacity<=(scratch_limit-2080) div 96 andalso
          dense_width*count<=96*dense_capacity+credit
        val dense=if not dense_fits then false else
          allocate (2080+dense_width*count) (fn()=>
            if packed_dense then PackedDenseScopes(Array.array(count,0))
            else DenseScopes(Array.array(count,0),Array.array(count,0)))
        val capacity=case !test_scope_capacity of SOME n=>n
          | NONE=>Int.min(count,#observations limits)
        (* The SAME old96-byte budget buys six packed16-byte slots or
           four native24-byte slots. Cap at the actual global ID universe
           and runtime array bound; exact modulo needs no rounding. *)
        val sparse_fits=capacity>0 andalso
          capacity<=(scratch_limit-2080) div 96
        val fanout=if packed_dense then 6 else 4
        val slots=if not sparse_fits then 0 else
          (case !test_scope_capacity of SOME n=>n
           | NONE=>Int.min(count,Int.min(fanout*capacity,Array.maxLen-1)))
      in if dense orelse slots<=0 then () else
          ignore(allocate (2080+96*capacity) (fn()=>
            if packed_dense then
              PackedSparseScopes(Array.array(slots,0),Array.array(slots,0))
            else SparseScopes(Array.array(slots,0),Array.array(slots,0),
              Array.array(slots,0)))) end
    fun allocate_closed_scopes meter count slot =
      allocate_closed_scopes_with_credit meter count 0 slot
    fun cells meter count bytes = let
      val n = IntInf.fromInt count * IntInf.fromInt bytes + 32
    in if count < 0 orelse n > IntInf.fromInt scratch_limit then
         raise CodecFailure (Resource "v2 scratch")
       else reserve meter (IntInf.toInt n) end
    (* A parser-created wire view is retained only after every reference and
       ordering check. Fixed-width reads need no per-reference allocation. *)
    fun refs_length (OwnedRefs values) = Vector.length values
      | refs_length (WireRefs {count,...}) = count
    fun refs_sub meter values i = let
      val _ = step meter ()
    in case values of OwnedRefs owned => Vector.sub(owned,i)
      | WireRefs {owner,start,count} =>
          if i<0 orelse i>=count then raise Subscript else let
            val offset=start+4*i
            fun byte j = Char.ord(String.sub(owner,offset+j))
          in ((byte 0*256+byte 1)*256+byte 2)*256+byte 3 end
    end
    fun refs_foldl meter f initial values = let
      val count=refs_length values
      fun loop i result = if i=count then result else
        loop (i+1) (f (refs_sub meter values i,result))
    in loop 0 initial end
    fun refs_app meter f values =
      refs_foldl meter (fn (value,()) => f value) () values
    fun refs_list meter values = let
      fun loop i result = if i<0 then result else
        loop (i-1) (refs_sub meter values i::result)
    in loop (refs_length values-1) [] end
    (* Full hashes are hints: matching hints still require exact equality.
       ID coverage is the complete prefix [0,indexed). Misses scan its suffix;
       absent/evicted buckets scan every authoritative value. *)
    fun new_exact_index meter hash equal get length = let
      val prefix = ref 0
      val buckets = ref (NONE : (Word.word * int) list array option)
      val charged = ref 0
      val registration = ref (NONE : (unit -> unit) option ref option)
      val closed = ref false
      fun clear () =
        (buckets := NONE; prefix := 0;
         release meter (!charged); charged := 0)
      val _ = if optional_cells meter 256 8 then let
          val _ = charged := 2080
        in if optional_cells meter 1 64 then let
            val values = Array.array(256,[] : (Word.word * int) list)
            val cell = ref (SOME clear)
            val Meter {evictions,...} = meter
            val _ = buckets := SOME values
            val _ = registration := SOME cell
          in evictions := cell:: !evictions end
          else clear () end else ()
      fun position width h =
        Word.toInt(Word.andb(h,Word.fromInt(width-1)))
      fun room amount = let val Meter {scratch,peak,...} = meter in
        if amount<0 orelse amount>scratch_limit- !scratch then false else
          (scratch := !scratch+amount; peak := Int.max(!peak,!scratch); true)
      end
      fun work_room amount = let
        val Meter {work,aggregate,...} = meter
        val Work {index,index_limit,...} = !work
        val Work {index=total,index_limit=total_limit,...} = !aggregate
        val needed = IntInf.fromInt amount
      in needed<=index_limit- !index andalso
         (PolyML.pointerEq(index,total) orelse needed<=total_limit- !total)
      end
      (* No old bucket escapes this helper. Reuse hash/ID pairs but copy each
         list cell, accounting for OLD+NEW arrays and cells before allocation.
         Optional failure leaves the original index/prefix completely valid. *)
      fun replacement () = case !buckets of NONE => NONE | SOME old => let
        val width = Array.length old
        val n = !prefix
      in if n<2*width orelse width>scratch_limit div 16 then NONE else let
        val next = 2*width
        val amount = 32+8*next+24*n
        val visits = next+width+n
      in if not(work_room visits) orelse not(room amount) then NONE else let
        val built = Exn.capture (fn () => let
          val values = Array.tabulate(next,fn _ => (step meter (); []))
          fun migrate [] = ()
            | migrate ((entry as (h,_))::rest) =
                (step meter ();
                 Array.update(values,position next h,
                   entry::Array.sub(values,position next h));
                 migrate rest)
          fun bucket i = if i=width then () else
            (step meter (); migrate (Array.sub(old,i)); bucket (i+1))
          val _ = bucket 0
        in values end) ()
      in case built of
          Exn.Res values => SOME (values,amount,32+8*width+24*n)
        | Exn.Exn error => (release meter amount; Exn.reraise error)
      end end end
      fun grow () = case replacement () of NONE => ()
        | SOME (values,added,obsolete) =>
            (buckets := SOME values;
             charged := !charged+added-obsolete;
             release meter obsolete)
      fun scan value i = if i=length () then NONE else
        (step meter ();
         if equal(value,get i) then SOME i else scan value (i+1))
      fun find value =
        if !closed then raise CodecFailure (Internal "closed exact index")
        else case !buckets of NONE => scan value 0 | SOME values => let
          val _ = step meter ()
          val h = hash value
          fun seek [] = scan value (!prefix)
            | seek ((saved,i)::rest) = (step meter ();
                if saved=h andalso equal(value,get i) then SOME i
                else seek rest)
        in seek (Array.sub(values,position (Array.length values) h)) end
      fun remember i =
        if !closed then raise CodecFailure (Internal "closed exact index")
        else if i<> !prefix then () else
          (grow ();
           (* Borrow the current buckets only after replacement has returned,
              swapped, and released the now-unreachable old bucket storage. *)
           case !buckets of NONE => () | SOME values => let
             val _ = step meter ()
             val h = hash (get i)
           in if not(room 48) then () else
             (charged := !charged+48;
              Array.update(values,position (Array.length values) h,
                (h,i)::Array.sub(values,position (Array.length values) h));
              prefix := i+1) end)
      fun close () = if !closed then () else
        (clear (); closed := true;
         case !registration of NONE => () | SOME cell => cell := NONE)
      fun capacity () = case !buckets of NONE => 0
        | SOME values => Array.length values
    in {find=find,remember=remember,close=close,indexed=fn () => !prefix,
        capacity=capacity} end

    (* Fixed chunks avoid copying a growing authoritative arena. Unoccupied
       pointer slots are scratch; occupying one transfers its storage to the
       guarded required value. Directory metadata remains charged scratch. *)
    fun new_store meter maximum = let
      val width = 1024
      val count = ref 0
      val directories = (maximum+width-1) div width
      val _ = cells meter directories 8
      val blocks = Array.array(directories,NONE)
      val spare = ref 0
      val closed = ref false
      fun sub i = if i<0 orelse i>= !count orelse !closed then
          raise CodecFailure (Internal "arena store index")
        else case Array.sub(blocks,i div width) of NONE =>
          raise CodecFailure (Internal "arena store chunk")
        | SOME values => valOf (Array.sub(values,i mod width))
      fun update (i,value) = if i<0 orelse i>= !count orelse !closed then
          raise CodecFailure (Internal "arena store update")
        else case Array.sub(blocks,i div width) of NONE =>
          raise CodecFailure (Internal "arena store chunk")
        | SOME values => Array.update(values,i mod width,SOME value)
      fun push value = let
        val i = !count
        val _ = if not (!closed) andalso i<maximum then () else
          raise CodecFailure (Resource "v2 arena count")
        val block = i div width
        val offset = i mod width
        val values = case Array.sub(blocks,block) of SOME values => values
          | NONE => let
              val capacity = Int.min(width,maximum-i)
              val amount = 32+8*capacity
              val _ = reserve meter amount
              val values = Array.array(capacity,NONE)
              val _ = spare := !spare+amount
              val _ = Array.update(blocks,block,SOME values)
            in values end
        val _ = Array.update(values,offset,SOME value)
        val transfer = if offset=0 then 40 else 8
        val _ = release meter transfer
        val _ = spare := !spare-transfer
        val _ = count := i+1
      in i end
      fun discard () = if !closed then () else
        (Array.modify (fn _ => NONE) blocks; closed := true;
         release meter (!spare); spare := 0)
      fun view () = {length= !count,sub=sub}
    in {length=fn () => !count,sub=sub,update=update,push=push,
        discard=discard,view=view} end

    (* Source lookups are hints only. Clearing them cannot change identity;
       a miss reparses source bytes and uses authoritative interning. *)
    fun new_source_cache meter compare = let
      val table = ref (dempty compare)
      val count = ref 0
      val charged = ref 0
      val enabled = ref false
      fun clear () =
        (table := dempty compare; count := 0;
         release meter (!charged); charged := 0)
      val registration = if optional_cells meter 1 64 then let
          val cell = ref (SOME clear)
          val Meter {evictions,...} = meter
          val _ = enabled := true
          val _ = evictions := cell:: !evictions
        in SOME cell end else NONE
      fun find key = if !enabled then Redblackmap.peek(!table,key) else NONE
      fun remember (key,value) = if not (!enabled) then () else
        case find key of SOME _ => () | NONE => let
          val transient = 128*(2*ceil_log2(!count+1)+2)
          (* Reserve before borrowing the old tree. This may clear caches. *)
          val _ = reserve meter transient
          val Meter {scratch,peak,...} = meter
          val _ = if 192>scratch_limit- !scratch then () else
            (scratch := !scratch+192; peak := Int.max(!peak,!scratch);
             charged := !charged+192;
             table := dadd key value (!table); count := !count+1)
          val _ = release meter transient
        in () end
      fun close () =
        (clear (); enabled := false;
         case registration of NONE => () | SOME cell => cell := NONE)
    in {find=find,remember=remember,close=close} end
    (* Exact schema projections are shared by writer and layout indexes. *)
    fun arena_keys meter (descriptor_get:int -> descriptor) = let
      fun charge () = step meter ()
      fun compare_int (a,b) = (charge (); Int.compare(a,b))
      fun equal_vector (left,right) = let
        val n = Vector.length left
        fun loop i = i=n orelse
          (compare_int(Vector.sub(left,i),Vector.sub(right,i))=EQUAL andalso
           loop (i+1))
      in n=Vector.length right andalso loop 0 end
      val seed = Word.fromLargeInt 2166136261
      fun mix (h,n) = (charge ();
        Word.*(Word.xorb(h,Word.fromInt n),0w16777619))
      fun fixed tag values = foldl (fn (n,h) => mix(h,n))
        (mix(seed,tag)) values
      fun numbers h values = Vector.foldl (fn (n,h) => mix(h,n)) h values
    fun descriptor_hash ({compatibility,schema,...}:descriptor) =
      fixed 0 [compatibility,schema]
    fun descriptor_equal (a:descriptor,b:descriptor) =
      compare_int(#compatibility a,#compatibility b)=EQUAL andalso
      compare_int(#schema a,#schema b)=EQUAL
    fun type_hash (Var n) = fixed 0 [n]
      | type_hash (Oper(thy,name,args)) =
          numbers (fixed 1 [thy,name]) args
    fun type_equal (Var a,Var b) = compare_int(a,b)=EQUAL
      | type_equal (Oper(a,b,x),Oper(c,d,y)) =
          compare_int(a,c)=EQUAL andalso compare_int(b,d)=EQUAL andalso
          equal_vector(x,y)
      | type_equal _ = false
    fun term_hash value = case value of
        Free(n,t) => fixed 0 [n,t]
      | Bound(n,t) => fixed 1 [n,t]
      | Const(thy,n,t) => fixed 2 [thy,n,t]
      | Apply(f,x) => fixed 3 [f,x]
      | Abs(t,b) => fixed 4 [t,b]
    fun term_equal pair = case pair of
        (Free(a,b),Free(c,d)) =>
          compare_int(a,c)=EQUAL andalso compare_int(b,d)=EQUAL
      | (Bound(a,b),Bound(c,d)) =>
          compare_int(a,c)=EQUAL andalso compare_int(b,d)=EQUAL
      | (Const(a,b,t),Const(c,d,u)) =>
          compare_int(a,c)=EQUAL andalso compare_int(b,d)=EQUAL andalso
          compare_int(t,u)=EQUAL
      | (Apply(a,b),Apply(c,d)) =>
          compare_int(a,c)=EQUAL andalso compare_int(b,d)=EQUAL
      | (Abs(a,b),Abs(c,d)) =>
          compare_int(a,c)=EQUAL andalso compare_int(b,d)=EQUAL
      | _ => false
    fun goal_hash ({hypotheses,conclusion}:goal) =
      numbers (fixed 0 [conclusion]) hypotheses
    fun goal_equal (a:goal,b:goal) =
      compare_int(#conclusion a,#conclusion b)=EQUAL andalso
      equal_vector(#hypotheses a,#hypotheses b)
    fun binding_compatibility d = #compatibility (descriptor_get d)
    fun binding_hash ({descriptor,name,goal}:binding) =
      fixed 0 [binding_compatibility descriptor,name,goal]
    fun binding_equal (a:binding,b:binding) =
      compare_int(binding_compatibility (#descriptor a),
        binding_compatibility (#descriptor b))=EQUAL andalso
      compare_int(#name a,#name b)=EQUAL andalso
      compare_int(#goal a,#goal b)=EQUAL
    fun subject_hash (Anonymous g) = fixed 0 [g]
      | subject_hash (Saved b) = fixed 1 [b]
    fun subject_equal (Anonymous g,Anonymous h) =
          compare_int(g,h)=EQUAL
      | subject_equal (Saved b,Saved c) =
          compare_int(b,c)=EQUAL
      | subject_equal _ = false
    fun document_hash ({descriptor,subject,raw,...}:document) =
      refs_foldl meter (fn (n,h) => mix(h,n))
        (mix(subject_hash subject,descriptor)) raw
    fun document_equal (a:document,b:document) =
      compare_int(#descriptor a,#descriptor b)=EQUAL andalso
      subject_equal(#subject a,#subject b) andalso
      let
        val left= #raw a and right= #raw b
        val n=refs_length left
        fun loop i = i=n orelse
          (compare_int(refs_sub meter left i,refs_sub meter right i)=EQUAL
           andalso loop (i+1))
      in n=refs_length right andalso loop 0 end
    in {descriptors=(descriptor_hash,descriptor_equal),
        types=(type_hash,type_equal),terms=(term_hash,term_equal),
        goals=(goal_hash,goal_equal),bindings=(binding_hash,binding_equal),
        documents=(document_hash,document_equal)} end
    fun reference bound i = if i >= 0 andalso i < bound then i
      else raise Fail "v2 reference"
    fun ordered_vector compare values = let
      fun loop i = i >= Vector.length values orelse
        (compare (Vector.sub(values,i-1),Vector.sub(values,i))=LESS andalso
         loop (i+1))
    in Vector.length values < 2 orelse loop 1 end
(* Optional standard-zlib provider. No library is opened at module load.
   All identities/handles are process-local hints; absence selects pure SML. *)
val crc_test_disabled = ref false
val crc_test_paths = ref (NONE : string list option)
val crc_test_probe = ref (fn (_ : string * int) => ())
val crc_test_session = ref
  (NONE : Foreign.Memory.volatileRef option)
val crc_test_allocs = ref 0 and crc_test_frees = ref 0
val crc_test_live = ref 0 and crc_test_peak = ref 0
val crc_test_calls = ref 0 and crc_test_sml = ref 0
val crc_test_denied = ref 0 and crc_test_gets = ref 0
fun crc_test_alloca (amount,action) = let
  val entered = ref false
  val outcome = Exn.capture (fn () =>
    Foreign.Memory.alloca(amount,fn buffer =>
      (entered := true;
       crc_test_allocs := !crc_test_allocs+1;
       crc_test_live := !crc_test_live+1;
       crc_test_peak := Int.max(!crc_test_peak,!crc_test_live);
       (!crc_test_probe)("allocated",Word.toInt amount);
       action buffer))) ()
  (* Underlying alloca has completed its real free before this observation. *)
  val _ = if !entered then
    (crc_test_frees := !crc_test_frees+1;
     crc_test_live := !crc_test_live-1) else ()
in Exn.release outcome end

type native_crc32_backend =
  {identity:{path:string,version:string},
   update:LargeInt.int * Foreign.Memory.voidStar * int -> LargeInt.int}
val native_crc32_chunk = 65536
val native_crc32_frontier = 4096
fun native_crc32_fee n = Int.min(native_crc32_chunk,n)+native_crc32_frontier

fun native_crc32_missing_path (OS.SysErr (_,SOME code)) =
      code=Posix.Error.noent orelse code=Posix.Error.notdir
  | native_crc32_missing_path _ = false
fun native_crc32_missing_library path message = let
  val prefix = "Loading <" ^ path ^ "> failed: "
in if not (String.isPrefix prefix message) then false else let
    val reason = String.extract(message,size prefix,NONE)
  in List.exists (fn fragment => String.isSubstring fragment reason)
      ["No such file or directory","(no such file)","image not found",
       "wrong ELF class:","invalid ELF header","incompatible architecture"]
  end end
fun native_crc32_missing_symbol name message =
  String.isPrefix ("load_sym <" ^ name ^ "> : ") message andalso
  (String.isSuffix ("undefined symbol: " ^ name) message orelse
   String.isSuffix ": symbol not found" message)

fun native_crc32_paths_actual () = let
  val info = Posix.ProcEnv.uname ()
  fun field name = case List.find (fn (key,_) => key=name) info of
      SOME (_,value) => value | NONE => ""
  val triplet = case field "machine" of
      "aarch64" => SOME "aarch64-linux-gnu"
    | "x86_64" => SOME "x86_64-linux-gnu"
    | "i386" => SOME "i386-linux-gnu"
    | "i686" => SOME "i386-linux-gnu"
    | "armv7l" => SOME "arm-linux-gnueabihf"
    | "ppc64le" => SOME "powerpc64le-linux-gnu"
    | "riscv64" => SOME "riscv64-linux-gnu"
    | "s390x" => SOME "s390x-linux-gnu" | _ => NONE
in case field "sysname" of
    "Linux" => (case triplet of NONE => [] | SOME target =>
      ["/lib/" ^ target ^ "/libz.so.1",
       "/usr/lib/" ^ target ^ "/libz.so.1"]) @
      ["/lib64/libz.so.1","/usr/lib64/libz.so.1",
       "/lib/libz.so.1","/usr/lib/libz.so.1"]
  | "Darwin" => ["/usr/lib/libz.1.dylib"] | _ => []
end handle error as OS.SysErr _ =>
  if native_crc32_missing_path error then [] else Exn.reraise error

fun native_crc32_paths () = case !crc_test_paths of
    NONE => native_crc32_paths_actual () | SOME paths => paths
fun native_crc32_resolve () = let
  fun canonical path = SOME(OS.FileSys.realPath path)
    handle error as OS.SysErr _ =>
      if native_crc32_missing_path error then NONE else Exn.reraise error
  fun load path = case canonical path of NONE => NONE | SOME path => let
    val _ = if OS.Path.isAbsolute path then ()
      else raise Foreign.Foreign "nonabsolute zlib path"
    val library = Foreign.loadLibrary path
    (* These operations only resolve symbols, including the lazy library
       open. Classify known missing/unsupported messages at this boundary;
       every ambiguous Foreign error retains its original first cause. *)
    fun symbol name = let
      val result = Foreign.getSymbol library name
      val _ = Foreign.symbolAsAddress result
    in SOME result end
      handle error as Foreign.Foreign message =>
        if native_crc32_missing_library path message orelse
           native_crc32_missing_symbol name message then NONE
        else Exn.reraise error
  in case symbol "crc32" of NONE => NONE | SOME crc =>
    (case symbol "zlibVersion" of NONE => NONE | SOME version_symbol =>
    (case symbol "get_crc_table" of NONE => NONE | SOME table_symbol => let
      (* No availability handler encloses building, invoking or converting
         any function call. Memory/Interrupt/Resource and faults propagate. *)
      val update = Foreign.buildCall3 (crc,
        (Foreign.cUlongLarge,Foreign.cPointer,Foreign.cUint),
        Foreign.cUlongLarge)
      val version = Foreign.buildCall0
        (version_symbol,(),Foreign.cString) ()
      (* Initialize the optional dynamic table before sharing the backend. *)
      val _ = Foreign.buildCall0 (table_symbol,(),Foreign.cPointer) ()
    in SOME {identity={path=path,version=version},update=update}
        : native_crc32_backend option end)) end
  fun first [] = NONE
    | first (path::rest) = case load path of NONE => first rest
      | found => found
in first (native_crc32_paths ()) end

(* One immutable result per process. The resolver parameter is private and
   also permits fixtures to simulate absence/reload without moving system
   libraries. Its result cannot supply authority or alter wire semantics. *)
fun new_native_crc32_provider resolve = let
  val lock = Lock.new "hhLearnDelta.optional-crc32"
  val session = Foreign.Memory.volatileRef 0w0
  val _ = crc_test_session := SOME session
  val cached = ref (NONE : native_crc32_backend option option)
  fun get () = Thread_Attributes.with_attributes
    Thread_Attributes.no_interrupts (fn _ => Lock.synchronized lock (fn () =>
      let
        val _ = if Foreign.Memory.getVolatileRef session=0w0 then
          cached := NONE else ()
      in case !cached of SOME answer => answer | NONE => let
          val answer = resolve ()
          val _ = cached := SOME answer
          val _ = Foreign.Memory.setVolatileRef(session,0w1)
        in answer end end))
  fun reset () = Thread_Attributes.with_attributes
    Thread_Attributes.no_interrupts (fn _ => Lock.synchronized lock (fn () =>
      (cached := NONE; Foreign.Memory.setVolatileRef(session,0w0))))
in {get=get,reset=reset} end
val native_crc32_provider = new_native_crc32_provider native_crc32_resolve
val crc_test_default_session = valOf (!crc_test_session)
fun crc_test_choose () =
  (crc_test_gets := !crc_test_gets+1;
   if !crc_test_disabled then NONE else #get native_crc32_provider ())


(* Called only after the checksum's original4096 guard and optional fee.
   Foreign.allocation and argument conversion use no input-sized ML copy.
   Entire byte-copy/C-call/C-stack-free scope is masked; restoration occurs
   after alloca returns, permitting pending IRQ delivery between chunks. *)
fun native_crc32_checksum (backend:native_crc32_backend)
    {owner,start,len} = let
  val _ = if start>=0 andalso start<=size owner andalso len>=0 andalso
    len<=size owner-start then () else raise Subscript
  fun loop offset crc = if offset=len then crc else let
    val amount = Int.min(native_crc32_chunk,len-offset)
    val value = Thread_Attributes.with_attributes
      Thread_Attributes.no_interrupts (fn _ =>
        crc_test_alloca (Word.fromInt amount,fn buffer => let
          fun copy i = if i=amount then () else
            ((!crc_test_probe)("copy",i);
             Foreign.Memory.set8(buffer,Word.fromInt i,
               Word8.fromInt(Char.ord(String.sub(owner,start+offset+i))));
             copy (i+1))
          val _ = copy 0
          val _ = (!crc_test_probe)("call",amount)
          val result = #update backend (Word32.toLargeInt crc,buffer,amount)
          val _ = crc_test_calls := !crc_test_calls+1
          val _ = (!crc_test_probe)("called",amount)
        in Word32.fromLargeInt result end))
  in loop (offset+amount) value end
in loop 0 (0w0:Word32.word) end

fun native_crc32_try meter (span as {len,...}) =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val fee = native_crc32_fee len
    in if not (optional_cells meter (fee-32) 1) then
        (crc_test_denied := !crc_test_denied+1; NONE) else let
        val outcome = Exn.capture (fn () =>
          Thread_Attributes.with_attributes original (fn _ =>
            case crc_test_choose () of NONE => NONE
              | SOME backend => SOME(native_crc32_checksum backend span))) ()
        (* The complete fast callee and every scoped C buffer have unwound.
           Reclaim only this optional fee before rethrowing/restoring IRQs. *)
        val _ = release meter fee
      in Exn.release outcome end end)

    (* Keep the old table reservation first even on the optional path.
       Optional absence/room denial runs the original checked-slice loop. *)
    fun checksum_view meter (span as {owner,start,len}) = let
      val _ = reserve meter 4096
      fun sml_value () = let
      val _ = crc_test_sml := !crc_test_sml+1
      val table = Vector.tabulate (256,fn n => let
        fun bits 0 w = w
          | bits k w = bits (k-1) (Word32.xorb (Word32.>> (w,0w1),
              if Word32.andb(w,0w1)=0w0 then 0w0 else 0wxedb88320))
      in bits 8 (Word32.fromInt n) end)
      fun loop i w = if i=len then Word32.notb w else let
        val c = Char.ord (String.sub(owner,start+i))
        val k = Word32.toInt (Word32.andb
          (Word32.xorb(w,Word32.fromInt c),0wxff))
      in loop (i+1) (Word32.xorb(Word32.>> (w,0w8),Vector.sub(table,k))) end
      in loop 0 0wxffffffff end
      val value = case native_crc32_try meter span of
          SOME crc => crc | NONE => sml_value ()
      val _ = release meter 4096
    in StringCvt.padLeft #"0" 8
      (String.map Char.toLower (Word32.toString value)) end
    (* Static scalar helpers retain no parser/owner environment. Layout has
       three six-bit widths and fits one immediate word even on31-bit hosts.
       A packed getter replaces the wire getter's owner pointer with layout;
       its other captures are the same count/vector/tick, with no extra cell. *)
    fun term_width count = let
      fun loop n bits = if n<=0 then bits else loop (n div 2) (bits+1)
    in loop (count-1) 0 end
    fun term_layout aw tw mw = Word.orb(Word.fromInt aw,
      Word.orb(Word.<<(Word.fromInt tw,0w6),
        Word.<<(Word.fromInt mw,0w12)))
    fun term_width_at layout shift =
      Word.toInt(Word.andb(Word.>>(layout,shift),0w63))
    fun term_field value shift bits = Word.toInt(Word.andb(
      Word.>>(value,Word.fromInt shift),
      Word.>>(Word.notb 0w0,Word.fromInt(Word.wordSize-bits))))
    fun term_two tag bits a b = Word.orb(Word.fromInt tag,
      Word.orb(Word.<<(Word.fromInt a,0w3),
        Word.<<(Word.fromInt b,Word.fromInt(3+bits))))
    fun term_three bits a b c = Word.orb(term_two 2 bits a b,
      Word.<<(Word.fromInt c,Word.fromInt(3+2*bits)))
    fun wire_term_at owner count offsets tick i = let
      val _ = reference count i
      val offset = Word.toInt(Vector.sub(offsets,i))
      fun word delta = let
        val _ = tick ()
        val at = offset+delta
        val a = Char.ord (String.sub(owner,at))
        val b = Char.ord (String.sub(owner,at+1))
        val c = Char.ord (String.sub(owner,at+2))
        val d = Char.ord (String.sub(owner,at+3))
      in ((a*256+b)*256+c)*256+d end
    in case word 0 of
        0 => Free(word 4,word 8)
      | 1 => Bound(word 4,word 8)
      | 2 => Const(word 4,word 8,word 12)
      | 3 => Apply(word 4,word 8)
      | 4 => Abs(word 4,word 8)
      | _ => raise CodecFailure (Internal "v2 checked term tag") end
    fun packed_term_at layout count codes tick i = let
      val _ = reference count i
      val value = Vector.sub(codes,i)
      val _ = tick ()
      val aw=term_width_at layout 0w0
      val tw=term_width_at layout 0w6
      val mw=term_width_at layout 0w12
    in case Word.toInt(Word.andb(value,0w7)) of
        0 => Free(term_field value 3 aw,term_field value (3+aw) tw)
      | 1 => Bound(term_field value 3 32,term_field value 35 tw)
      | 2 => Const(term_field value 3 aw,term_field value (3+aw) aw,
          term_field value (3+2*aw) tw)
      | 3 => Apply(term_field value 3 mw,term_field value (3+mw) mw)
      | 4 => Abs(term_field value 3 tw,term_field value (3+tw) mw)
      | _ => raise CodecFailure (Internal "v2 checked term tag") end
    (* Arbitrary observers keep their exact logical tag/field demand points,
       including replacement and exceptions after an earlier callback. Each
       field helper unwinds before the borrowed constructor is allocated. *)
    fun observed_term_at layout count codes tick i = let
      val _ = reference count i
      val value = Vector.sub(codes,i)
      val _ = tick ()
      val aw=term_width_at layout 0w0
      val tw=term_width_at layout 0w6
      val mw=term_width_at layout 0w12
    in case Word.toInt(Word.andb(value,0w7)) of
        0 => let val _=tick () val a=term_field value 3 aw
                 val _=tick () val b=term_field value (3+aw) tw
             in Free(a,b) end
      | 1 => let val _=tick () val a=term_field value 3 32
                 val _=tick () val b=term_field value 35 tw
             in Bound(a,b) end
      | 2 => let val _=tick () val a=term_field value 3 aw
                 val _=tick () val b=term_field value (3+aw) aw
                 val _=tick () val c=term_field value (3+2*aw) tw
             in Const(a,b,c) end
      | 3 => let val _=tick () val a=term_field value 3 mw
                 val _=tick () val b=term_field value (3+mw) mw
             in Apply(a,b) end
      | 4 => let val _=tick () val a=term_field value 3 tw
                 val _=tick () val b=term_field value (3+tw) mw
             in Abs(a,b) end
      | _ => raise CodecFailure (Internal "v2 checked term tag") end
    fun term_comparison_tick () = (!codec_compare_steps) ()
    fun packed_cursor_term layout count codes i = let
      (* Exact owned functions cannot replace either hook. Check at getter
         invocation before any callback, never when the owner is parsed. *)
      val standard =
        (PolyML.pointerEq(!codec_compare_bytes,spend_scan) andalso
         PolyML.pointerEq(!codec_compare_steps,spend_comparison)) orelse
        (PolyML.pointerEq(!codec_compare_bytes,codec_compare_bytes_noop)
         andalso PolyML.pointerEq(!codec_compare_steps,
           codec_compare_steps_noop))
    in if standard then
         packed_term_at layout count codes term_comparison_tick i
       else observed_term_at layout count codes term_comparison_tick i end
    val test_pack_old = ref false
    val test_pack_bits = ref Word.wordSize
    val test_pack_adopted = ref false
    val test_pack_tick = ref (fn () => ())
    fun test_original_parse meter {owner,start,len} : arena = let
      val _ = if start >= 0 andalso start <= size owner andalso len >= 16
        andalso len <= size owner-start andalso len <= limit then ()
        else raise Fail "v2 owner bounds"
      val stop = start+len-8
      val position = ref start
      fun u () = let
        val _ = (!test_pack_tick) ()
        val _ = step meter ()
        val i = !position
        val _ = if 4 <= stop-i then () else raise Fail "v2 truncated"
        val _ = position := i + 4
        val a = Char.ord (String.sub(owner,i))
        val b = Char.ord (String.sub(owner,i+1))
        val c = Char.ord (String.sub(owner,i+2))
        val d = Char.ord (String.sub(owner,i+3))
      in ((a*256+b)*256+c)*256+d end
      fun text () = let
        val n = u ()
        val _ = if n <= stop- !position then ()
          else raise Fail "v2 text bounds"
        val _ = if n <= scratch_limit-64 then reserve meter (n+64)
          else raise CodecFailure (Resource "v2 scratch")
        val value = String.substring(owner,!position,n)
        val _ = position := !position+n
      in value end
      fun many maximum read = let
        val n = u ()
        val _ = if n <= maximum andalso n <= (stop- !position) div 4 then ()
          else raise CodecFailure (Resource "v2 count")
        (* Reserve the accumulator, reversal and vector before building any
           list; parsed element payloads have separate reservations. *)
        val _ = cells meter n 56
        fun loop 0 acc = Vector.fromList (rev acc)
          | loop k acc = loop (k-1) (read ()::acc)
        val values = loop n []
        val _ = release meter (48*n)
      in values end
      fun ref_to n () = reference n (u ())
      fun option read = case u () of 0 => NONE | 1 => SOME (read ())
        | _ => raise Fail "v2 option"
      fun signed () = let
        val value = text ()
        val number = canonical_int value
        val _ = release meter (size value+64)
      in number end
      val _ = if String.substring(owner,start,8)="HHDLTA02" then ()
        else raise CodecFailure (Unsupported "v2 owner version")
      val _ = position := start+8
      val _ = if checksum_view meter {owner=owner,start=start,len=len-8}=
        String.substring(owner,stop,8) then () else raise Fail "CRC"
      val _ = if u ()=stop- !position then () else raise Fail "body length"
      val atoms = many 4194304 text
      val _ = if ordered_vector codec_string_compare atoms then ()
        else raise Fail "v2 atoms"
      val atom = ref_to (Vector.length atoms)
      fun descriptor () = let
        val _ = reserve meter 64
        val c = atom ()
        val s = atom ()
        val witness = option atom
      in {compatibility=c,schema=s,witness=witness}:descriptor end
      val descriptors = many 8192 descriptor
      val descriptor_id = ref_to (Vector.length descriptors)
      val type_next = ref 0
      fun typ () = let
        val _ = reserve meter 64
        val tag = u ()
        val result = case tag of 0 => Var (atom ())
          | 1 => let val thy = atom ()
              val name = atom ()
              val args = many 4194304 (ref_to (!type_next))
            in Oper (thy,name,args) end
          | _ => raise Fail "v2 type tag"
        val _ = type_next := !type_next+1
      in result end
      val types = many 4194304 typ
      val type_id = ref_to (Vector.length types)
      val term_count = u ()
      val _ = if term_count <= 4194304-Vector.length types andalso
        term_count <= (stop- !position) div 4 then ()
        else raise CodecFailure (Resource "v2 count")
      (* Offsets replace retained term records. Validate every field now;
         checked access reconstructs only a fixed-size borrowed value. *)
      val _ = cells meter term_count 8
      val offsets = Vector.tabulate (term_count,fn next => let
        val offset = !position
        val tag = u ()
        val _ = case tag of
            0 => (ignore (atom ()); ignore (type_id ()))
          | 1 => (ignore (u ()); ignore (type_id ()))
          | 2 => (ignore (atom ()); ignore (atom ()); ignore (type_id ()))
          | 3 => (ignore (ref_to next ()); ignore (ref_to next ()))
          | 4 => (ignore (type_id ()); ignore (ref_to next ()))
          | _ => raise Fail "v2 term tag"
      in offset end)
      (* At most one borrowed record per bounded recursive node plus the
         two operands of an exact index comparison can remain live. This
         reservation lasts as long as the wire-backed view; getters cannot
         evict an index whose bucket the comparison is borrowing. *)
      val _ = reserve meter (64*(Int.min(term_count,4096)+2))
      fun term_at_using tick i = let
        val _ = reference term_count i
        val offset = Vector.sub(offsets,i)
        fun word delta = let
          val _ = tick ()
          val at = offset+delta
          val a = Char.ord (String.sub(owner,at))
          val b = Char.ord (String.sub(owner,at+1))
          val c = Char.ord (String.sub(owner,at+2))
          val d = Char.ord (String.sub(owner,at+3))
        in ((a*256+b)*256+c)*256+d end
      in case word 0 of
          0 => Free(word 4,word 8)
        | 1 => Bound(word 4,word 8)
        | 2 => Const(word 4,word 8,word 12)
        | 3 => Apply(word 4,word 8)
        | 4 => Abs(word 4,word 8)
        | _ => raise CodecFailure (Internal "v2 checked term tag") end
      (* Semantic reads retain the owner budget. Exact byte cursors always
         use the current comparison guard, including during public load. *)
      val terms = {length=term_count,sub=term_at_using (step meter),
        cursor_sub=term_at_using (fn()=> (!codec_compare_steps) ())}
        :term table_view
      val term_id = ref_to term_count
      fun goal () = let
        val _ = reserve meter 48
        val hypotheses = many 4194304 term_id
        val conclusion = term_id ()
      in {hypotheses=hypotheses,conclusion=conclusion}:goal end
      val goals = many (#observations limits*21) goal
      val goal_id = ref_to (Vector.length goals)
      fun binding () = let
        val _ = reserve meter 48
        val d=descriptor_id ()
        val n=atom ()
        val g=goal_id ()
      in {descriptor=d,name=n,goal=g}:binding end
      val bindings = many (#observations limits*21) binding
      val binding_id = ref_to (Vector.length bindings)
      fun document () = let
        val _ = reserve meter 80
        val d = descriptor_id ()
        val subject = case u () of 0 => Anonymous (goal_id ())
          | 1 => Saved (binding_id ()) | _ => raise Fail "v2 subject tag"
        val count = u ()
        val _ = if count<= #features limits andalso
          count<=(stop- !position) div 4 then ()
          else raise CodecFailure (Resource "v2 count")
        val first = !position
        val _ = reserve meter 64
        fun references i previous ordered = if i=count then ordered else let
          val value=atom ()
        in references (i+1) value
          (ordered andalso (i=0 orelse previous<value)) end
        val raw_ordered = references 0 0 true
        val features = many (#features limits) signed
        val _ = if raw_ordered andalso ordered_vector Int.compare features
          then () else raise Fail "v2 features"
        (* count was checked against stop before reading every ID; first and
           4*count remain inside this immutable owner's checked body. *)
        val raw = WireRefs {owner=owner,start=first,count=count}
      in {descriptor=d,subject=subject,raw=raw,features=features}:document end
      val documents = many (#documents limits) document
      val document_id = ref_to (Vector.length documents)
      fun row () = let
        val _ = reserve meter 80
        val d = document_id ()
        val premises = many 20 binding_id
        val origins = many 4194304 atom
        val representative = atom ()
        val bytes = u ()
        val incidences = u ()
        val _ = if ordered_vector Int.compare origins andalso
          Vector.exists (fn i => i=representative) origins then ()
          else raise Fail "v2 provenance set"
        val _ = if bytes=8*(1+Vector.length premises) then ()
          else raise Fail "v2 base bytes"
      in {document=d,premises=premises,origins=origins,
          representative=representative,bytes=bytes,incidences=incidences}:row
      end
      val rows = many (#observations limits) row
      val _ = if !position=stop then () else raise Fail "v2 trailing"
    in {atoms=atoms,descriptors=descriptors,types=types,terms=terms,
        goals=goals,bindings=bindings,documents=documents,rows=rows} end
    fun parse meter {owner,start,len} : arena = let
      val _ = if start >= 0 andalso start <= size owner andalso len >= 16
        andalso len <= size owner-start andalso len <= limit then ()
        else raise Fail "v2 owner bounds"
      val stop = start+len-8
      val position = ref start
      fun u () = let
        val _ = (!test_pack_tick) ()
        val _ = step meter ()
        val i = !position
        val _ = if 4 <= stop-i then () else raise Fail "v2 truncated"
        val _ = position := i + 4
        val a = Char.ord (String.sub(owner,i))
        val b = Char.ord (String.sub(owner,i+1))
        val c = Char.ord (String.sub(owner,i+2))
        val d = Char.ord (String.sub(owner,i+3))
      in ((a*256+b)*256+c)*256+d end
      fun text () = let
        val n = u ()
        val _ = if n <= stop- !position then ()
          else raise Fail "v2 text bounds"
        val _ = if n <= scratch_limit-64 then reserve meter (n+64)
          else raise CodecFailure (Resource "v2 scratch")
        val value = String.substring(owner,!position,n)
        val _ = position := !position+n
      in value end
      fun many maximum read = let
        val n = u ()
        val _ = if n <= maximum andalso n <= (stop- !position) div 4 then ()
          else raise CodecFailure (Resource "v2 count")
        (* Reserve the accumulator, reversal and vector before building any
           list; parsed element payloads have separate reservations. *)
        val _ = cells meter n 56
        fun loop 0 acc = Vector.fromList (rev acc)
          | loop k acc = loop (k-1) (read ()::acc)
        val values = loop n []
        val _ = release meter (48*n)
      in values end
      fun ref_to n () = reference n (u ())
      fun option read = case u () of 0 => NONE | 1 => SOME (read ())
        | _ => raise Fail "v2 option"
      fun signed () = let
        val value = text ()
        val number = canonical_int value
        val _ = release meter (size value+64)
      in number end
      val _ = if String.substring(owner,start,8)="HHDLTA02" then ()
        else raise CodecFailure (Unsupported "v2 owner version")
      val _ = position := start+8
      val _ = if checksum_view meter {owner=owner,start=start,len=len-8}=
        String.substring(owner,stop,8) then () else raise Fail "CRC"
      val _ = if u ()=stop- !position then () else raise Fail "body length"
      val atoms = many 4194304 text
      val _ = if ordered_vector codec_string_compare atoms then ()
        else raise Fail "v2 atoms"
      val atom = ref_to (Vector.length atoms)
      fun descriptor () = let
        val _ = reserve meter 64
        val c = atom ()
        val s = atom ()
        val witness = option atom
      in {compatibility=c,schema=s,witness=witness}:descriptor end
      val descriptors = many 8192 descriptor
      val descriptor_id = ref_to (Vector.length descriptors)
      val type_next = ref 0
      fun typ () = let
        val _ = reserve meter 64
        val tag = u ()
        val result = case tag of 0 => Var (atom ())
          | 1 => let val thy = atom ()
              val name = atom ()
              val args = many 4194304 (ref_to (!type_next))
            in Oper (thy,name,args) end
          | _ => raise Fail "v2 type tag"
        val _ = type_next := !type_next+1
      in result end
      val types = many 4194304 typ
      val type_id = ref_to (Vector.length types)
      val term_count = u ()
      val _ = if term_count <= 4194304-Vector.length types andalso
        term_count <= (stop- !position) div 4 then ()
        else raise CodecFailure (Resource "v2 count")
      (* Same eight-byte cells and borrowed-record allowance as offsets.
         All fields are read/validated in the old order before packing. The
         global fit proof includes raw Bound u32 even when no Bound occurs;
         no wide field is converted/encoded on the whole-table fallback. *)
      val aw = term_width (Vector.length atoms)
      val tw = term_width (Vector.length types)
      val mw = term_width term_count
      val packed = Int.max(3+aw+tw,Int.max(3+32+tw,
        Int.max(3+2*aw+tw,Int.max(3+2*mw,3+tw+mw))))<=Int.min(Word.wordSize,!test_pack_bits)
      val _ = test_pack_adopted := packed
      val _ = cells meter term_count 8
      val offsets = Vector.tabulate (term_count,fn next => let
        val offset = !position
        val tag = u ()
      in case tag of
          0 => let val a=atom () val b=type_id ()
            in if packed then term_two tag aw a b
               else Word.fromInt offset end
        | 1 => let val a=u () val b=type_id ()
            in if packed then term_two tag 32 a b
               else Word.fromInt offset end
        | 2 => let val a=atom () val b=atom () val c=type_id ()
            in if packed then term_three aw a b c
               else Word.fromInt offset end
        | 3 => let val a=ref_to next () val b=ref_to next ()
            in if packed then term_two tag mw a b
               else Word.fromInt offset end
        | 4 => let val a=type_id () val b=ref_to next ()
            in if packed then term_two tag tw a b
               else Word.fromInt offset end
        | _ => raise Fail "v2 term tag" end)
      (* One borrowed record per bounded recursive node plus two operands.
         Static getter helpers add no per-owner masks/arrays/cache: packed
         closures substitute one immediate layout for the old owner pointer. *)
      val _ = reserve meter (64*(Int.min(term_count,4096)+2))
      val terms = if packed then let val layout=term_layout aw tw mw
        in {length=term_count,
          sub=packed_term_at layout term_count offsets (step meter),
          cursor_sub=packed_cursor_term layout term_count offsets} end
        else {length=term_count,
          sub=wire_term_at owner term_count offsets (step meter),
          cursor_sub=wire_term_at owner term_count offsets term_comparison_tick}
        :term table_view
      val term_id = ref_to term_count
      fun goal () = let
        val _ = reserve meter 48
        val hypotheses = many 4194304 term_id
        val conclusion = term_id ()
      in {hypotheses=hypotheses,conclusion=conclusion}:goal end
      val goals = many (#observations limits*21) goal
      val goal_id = ref_to (Vector.length goals)
      fun binding () = let
        val _ = reserve meter 48
        val d=descriptor_id ()
        val n=atom ()
        val g=goal_id ()
      in {descriptor=d,name=n,goal=g}:binding end
      val bindings = many (#observations limits*21) binding
      val binding_id = ref_to (Vector.length bindings)
      fun document () = let
        val _ = reserve meter 80
        val d = descriptor_id ()
        val subject = case u () of 0 => Anonymous (goal_id ())
          | 1 => Saved (binding_id ()) | _ => raise Fail "v2 subject tag"
        val count = u ()
        val _ = if count<= #features limits andalso
          count<=(stop- !position) div 4 then ()
          else raise CodecFailure (Resource "v2 count")
        val first = !position
        val _ = reserve meter 64
        fun references i previous ordered = if i=count then ordered else let
          val value=atom ()
        in references (i+1) value
          (ordered andalso (i=0 orelse previous<value)) end
        val raw_ordered = references 0 0 true
        val features = many (#features limits) signed
        val _ = if raw_ordered andalso ordered_vector Int.compare features
          then () else raise Fail "v2 features"
        (* count was checked against stop before reading every ID; first and
           4*count remain inside this immutable owner's checked body. *)
        val raw = WireRefs {owner=owner,start=first,count=count}
      in {descriptor=d,subject=subject,raw=raw,features=features}:document end
      val documents = many (#documents limits) document
      val document_id = ref_to (Vector.length documents)
      fun row () = let
        val _ = reserve meter 80
        val d = document_id ()
        val premises = many 20 binding_id
        val origins = many 4194304 atom
        val representative = atom ()
        val bytes = u ()
        val incidences = u ()
        val _ = if ordered_vector Int.compare origins andalso
          Vector.exists (fn i => i=representative) origins then ()
          else raise Fail "v2 provenance set"
        val _ = if bytes=8*(1+Vector.length premises) then ()
          else raise Fail "v2 base bytes"
      in {document=d,premises=premises,origins=origins,
          representative=representative,bytes=bytes,incidences=incidences}:row
      end
      val rows = many (#observations limits) row
      val _ = if !position=stop then () else raise Fail "v2 trailing"
    in {atoms=atoms,descriptors=descriptors,types=types,terms=terms,
        goals=goals,bindings=bindings,documents=documents,rows=rows} end
    val test_packed_parse = parse
    fun parse meter owner = if !test_pack_old then
      test_original_parse meter owner else test_packed_parse meter owner
    (* Output strings use the existing cumulative expanded-byte/output limits.
       The 32MiB scratch ceiling instead covers graph/index metadata and
       transient lists, so final compatibility values are not charged twice. *)
    datatype planned_node = PlannedType of typ | PlannedTerm of term
    type materialized =
      {goal:int -> string,binding:int -> string,document:int -> string,
       goal_size:int -> int,binding_size:int -> int,document_size:int -> int,
       collect_nodes:bool -> bool -> int -> int list * int,
       validate_goal:int -> unit,validate_binding:int -> unit,
       validate_document:int -> unit,close:unit -> unit,
       storage_fee:int,planning_peak:unit -> int,node_peak:unit -> int}
    (* Static adapters retain no additional materializer environment. *)
    fun materialized_nodes (view:materialized) all i =
      #1(#collect_nodes view false all i)
    fun materialized_symbols (view:materialized) i =
      #collect_nodes view true true i
    fun release_nodes meter nodes = release meter (64*length nodes)
    type goal_summary =
      {metadata:int,node_count:int,hypotheses:int}
    type program_header =
      {length:int,nodes_size:int,hyp_size:int,hypotheses:int,
       conclusion:int,node_count:int,metadata:int}
    type program_writer =
      {word:int -> unit,complete:unit -> unit,abort:unit -> unit}
    type program_capture =
      {summary:goal_summary -> unit,
       begin_program:int -> program_header -> program_writer option}
    (* Covers early writer/header/list frontiers before any goal node fees.
       Keep one value for required prepay, refund and prepare admission. *)
    val stream_transient_charge = 1024
    type program_stream =
      {word:int -> unit,hypothesis:int -> int -> unit,
       begin_nodes:unit -> unit,
       filled:program_header -> (int -> int),complete:unit -> unit}
    type stream_capture =
      {remember:int -> program_header -> unit,
       run:int -> (program_header * program_stream -> unit) -> int option}
    val no_stream_capture : stream_capture =
      {remember=fn _=>fn _=>(),run=fn _=>fn _=>NONE}
    val no_program_capture : program_capture =
      {summary=fn _=>(),begin_program=fn _=>fn _=>NONE}
    fun packed_words ({metadata,node_count,hypotheses}:goal_summary) =
      let val fields=(metadata-192*node_count-32-96*hypotheses) div 96
      in 6+hypotheses+3*node_count+fields end
    fun packed_bytes summary = let
      val bytes=4*IntInf.fromInt(packed_words summary)
    in 32+8*((bytes+7) div 8) end
    (* Only complete, validated programs become required identity values.
       Candidate array and immutable-copy peaks stay charged until adoption.
       The directory is separately prepaid by the compact factory. *)
    (* Private prepare scope: layout registrations precede this owner;
       payload/source/logical/canonical passes register no further caches.
       Row/certificate registrations start only after this owner retires.
       Check that contract instead of scanning/copying a registry prefix. *)
    fun remove_stream_registration cell values = case values of
        saved::rest=>if PolyML.pointerEq(saved,cell) then rest else
          raise CodecFailure (Internal "stream registration order")
      | []=>raise CodecFailure (Internal "missing stream registration")
    type stream_header_owner =
      {remember:int -> program_header -> unit,
       copy:int -> program_header option,retire:unit -> int,charge:int}
    (* The fixed optional receipt precedes every helper ref/closure. Slots
       separately own their array, SOME and complete scalar header record.
       No helper method calls a required allocation or semantic callback. *)
    val test_stream_enabled = ref true
    val test_stream_calls = ref 0
    fun allocate_stream_headers meter count drop = let
      val paid=ref false
      val registration=ref(NONE : (unit -> unit) option ref option)
      val fits=count>0 andalso count<=(scratch_limit-2080) div 160
      val amount=if fits then 2080+160*count else 0
      val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
        Thread_Attributes.no_interrupts (fn _=>
          if not(!test_stream_enabled) orelse not fits orelse
             not(optional_cells meter (amount-32) 1)
          then NONE else let
            val _=paid:=true
            val values=ref(SOME(Array.array(count,NONE :
              program_header option)))
            val cell=ref(SOME drop)
            val _=registration:=SOME cell
            val Meter {evictions,...}=meter
            val _=evictions:=cell:: !evictions
            fun remember i header=case !values of NONE=>()
              | SOME array=>Array.update(array,i,SOME header)
            fun copy i=case !values of NONE=>NONE | SOME array=>
              (case Array.sub(array,i) of NONE=>NONE | SOME h=>SOME
                {length= #length h,nodes_size= #nodes_size h,
                 hyp_size= #hyp_size h,hypotheses= #hypotheses h,
                 conclusion= #conclusion h,node_count= #node_count h,
                 metadata= #metadata h})
            fun retire () = let
              val rest=remove_stream_registration cell (!evictions)
            in values:=NONE;cell:=NONE;evictions:=rest;amount end
          in SOME {remember=remember,copy=copy,retire=retire,charge=amount}
            :stream_header_owner option end)) ()
      fun close ()=Thread_Attributes.with_attributes
        Thread_Attributes.no_interrupts (fn _=>if not(!paid) then () else
          let val Meter {evictions,...}=meter
              val _=Option.app(fn cell=>
                (cell:=NONE;evictions:=
                  remove_stream_registration cell (!evictions)))
                (!registration)
          in paid:=false;release meter amount end)
    in case result of Exn.Res owner=>owner
      | Exn.Exn error=>(ignore(Exn.capture close());Exn.reraise error) end
    (* Retirement is a separate callee. After it unwinds the slot no longer
       points at any helper; only its scalar receipt amount reaches release.
       Stream execution copies a header under its own1024-byte receipt and
       leaves this callee before any required allocation or goal traversal. *)
    fun stream_header_fee (slot:stream_header_owner option ref) =
      case !slot of NONE=>0 | SOME owner=> #charge owner
    fun copy_stream_header (slot:stream_header_owner option ref) i =
      case !slot of NONE=>NONE | SOME owner=> #copy owner i
    fun detach_stream_headers (slot:stream_header_owner option ref) =
      case !slot of NONE=>0 | SOME owner=>let
        val amount= #retire owner ()
        val _=slot:=NONE
      in amount end
    fun retire_stream_headers meter slot =
      Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
        (fn _=>let val amount=detach_stream_headers slot
        in release meter amount end)
    fun new_program_builder meter count = let
      val total=ref (0:IntInf.int)
      val maximum=ref (0:IntInf.int)
      val summaries=ref 0
      val adopted=ref (0:IntInf.int)
      val storage=ref (NONE : Word8Vector.vector array option)
      val active=ref (NONE : (unit -> unit) option)
      val hint=ref(NONE : stream_header_owner option)
      fun drop_headers ()=retire_stream_headers meter hint
      fun remember i header = let
        val _=if !summaries>0 orelse Option.isSome(!hint) then () else
          hint:=allocate_stream_headers meter count drop_headers
      in case !hint of NONE=>() | SOME owner=> #remember owner i header end
      fun summary info = let val amount=packed_bytes info in
        total:= !total+amount;
        maximum:=IntInf.max(!maximum,amount);
        summaries:= !summaries+1
      end
      fun enable () =
        if Option.isSome(!storage) orelse !summaries<>count then
          raise CodecFailure (Internal "packed program admission")
        else storage:=SOME(Array.array(count,Word8Vector.fromList []))
      fun begin_program_with opened i (header:program_header) =
        case !storage of
          NONE=>NONE
        | SOME values=>if Word8Vector.length(Array.sub(values,i))>0 then NONE
          else let
            val info={metadata= #metadata header,node_count= #node_count header,
              hypotheses= #hypotheses header}:goal_summary
            val words=packed_words info
            val charge=IntInf.toInt(packed_bytes info)
            val amount=2*charge
            val buffer=ref (NONE : Word8Array.array option)
            val position=ref 0
            val held=ref false
            fun abort ()=Thread_Attributes.with_attributes
              Thread_Attributes.no_interrupts (fn _=>if not(!held) then ()
                else (buffer:=NONE;held:=false;active:=NONE;
                      release meter amount))
            val _=Thread_Attributes.with_attributes
              Thread_Attributes.no_interrupts (fn original=>let
                val _=reserve meter amount
                val _=held:=true
                val _=active:=SOME abort
                val result=Exn.capture(fn()=>
                  Thread_Attributes.with_attributes original (fn _=>
                    Word8Array.array(4*words,0w0))) ()
              in case result of Exn.Res array=>buffer:=SOME array
                | Exn.Exn error=>(abort();Exn.reraise error) end)
            fun word n = let
              val _=(!test_identity_probe) "packed-word"
              val _=if n>=0 andalso IntInf.fromInt n<=4294967295 then () else
                raise CodecFailure (Internal "packed word range")
              val at= !position
              val array=case !buffer of SOME array=>array | NONE=>
                raise CodecFailure (Internal "closed packed writer")
              val _=if at<=Word8Array.length array-4 then () else
                raise CodecFailure (Internal "packed word bounds")
              val _=PackWord32Big.update(array,at div 4,
                Word32.toLarge(Word32.fromInt n))
            in position:=at+4 end
            fun copy ()=case !buffer of SOME array=>Word8Array.vector array
              | NONE=>raise CodecFailure (Internal "closed packed writer")
            fun complete ()=let
              val _=if !position=4*words then () else
                raise CodecFailure (Internal "packed program size")
              val _=(!test_identity_probe) "packed-copy-before"
              val value=copy ()
              val _=(!test_identity_probe) "packed-copy-after"
            in Thread_Attributes.with_attributes
              Thread_Attributes.no_interrupts (fn _=>
                (buffer:=NONE;Array.update(values,i,value);
                 adopted:= !adopted+IntInf.fromInt charge;
                 held:=false;active:=NONE;release meter amount)) end
            val _=List.app word
              [#length header,#nodes_size header,#hyp_size header,
               #hypotheses header,#conclusion header,#node_count header]
            val _=case opened of NONE=>() | SOME receive=>let
              fun begin_nodes ()=position:=4*(6+ #hypotheses header)
              fun hypothesis at value = let
                val saved= !position
                val _=if at>=0 andalso at< #hypotheses header then () else
                  raise CodecFailure (Internal "stream hypothesis bounds")
                val _=position:=4*(6+at)
                val _=word value
              in position:=saved end
              (* A reader is issued only for this writer's completely
                 filled buffer after exact header and epoch checks. It is
                 never the published directory or arbitrary input wire. *)
              fun filled (actual:program_header) = let
                val _=if actual=header andalso !position=4*words then () else
                  raise CodecFailure (Internal "stream program header")
                fun read at = let
                  val array=case !buffer of SOME array=>array | NONE=>
                    raise CodecFailure (Internal "closed stream program")
                  val _=if at>=0 andalso at<words then () else
                    raise CodecFailure (Internal "stream read bounds")
                  val offset=4*at
                  fun byte n=Word8.toInt(Word8Array.sub(array,offset+n))
                in ((byte 0*256+byte 1)*256+byte 2)*256+byte 3 end
              in read end
            in receive {word=word,hypothesis=hypothesis,
                 begin_nodes=begin_nodes,filled=filled,complete=complete}
            end
          in SOME {word=word,complete=complete,abort=abort}
              :program_writer option
          end
      fun begin_program i header=begin_program_with NONE i header
      (* The temporary 1024-byte receipt owns the private scalar copy and
         stream frontiers even if a later callback evicts all header slots.
         No array/slot escapes the copying callee. Required packed admission
         includes this receipt together with planning and both byte buffers. *)
      fun stream i action =
        if not(Option.isSome(!hint)) orelse
           not(Option.isSome(!storage)) then NONE
        else let
          val paid=ref false
          (* Explicit carrier bounds the two pre-reservation closures;
             neither implicitly captures the complete builder environment. *)
          val request={meter=meter,hint=hint,index=i,action=action,
            begin_program=begin_program_with}
          val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
            Thread_Attributes.no_interrupts (fn original=>
              (reserve (#meter request) stream_transient_charge;
               paid:=true;
               Thread_Attributes.with_attributes original (fn _=>let
                 val {meter,hint,index,action,begin_program}=request
               in case copy_stream_header hint index of
                   NONE=>NONE | SOME header=>let
                   val opened=ref(NONE : program_stream option)
                   val writer=begin_program
                     (SOME(fn value=>opened:=SOME value)) index header
                   val value=case (writer,!opened) of
                       (SOME _,SOME value)=>value
                     | _=>raise CodecFailure
                         (Internal "stream writer unavailable")
                   val _= #begin_nodes value ()
                   val _=test_stream_calls:= !test_stream_calls+1
                   val _=(!test_identity_probe) "stream-before"
                   val _=action(header,value)
                 in SOME(#length header) end end)))) ()
          fun close ()=Thread_Attributes.with_attributes
            Thread_Attributes.no_interrupts (fn _=>
              (Option.app(fn abort=>abort()) (!active);
               if !paid then
                 (paid:=false;release meter stream_transient_charge)
               else ()))
          val cleanup=Exn.capture close ()
        in case result of Exn.Exn error=>Exn.reraise error
          | Exn.Res value=>(Exn.release cleanup;value) end
      fun lookup i=case !storage of NONE=>
          raise CodecFailure (Internal "closed packed directory")
        | SOME values=>let val value=Array.sub(values,i)
          in if Word8Vector.length value>0 then value else
            raise CodecFailure (Internal "unvalidated packed goal") end
      fun freeze () = let
        val _=if Option.isSome(!active) orelse !adopted<> !total then
            raise CodecFailure (Internal "incomplete packed owner") else ()
        fun copied ()=case !storage of NONE=>
              raise CodecFailure (Internal "unpublished packed programs")
          | SOME values=>Vector.tabulate(count,fn i=>let
              val value=Array.sub(values,i)
            in if Word8Vector.length value>0 then value else
              raise CodecFailure (Internal "missing packed goal") end)
        val _=(!test_identity_probe) "packed-directory-before"
        val values=copied ()
        val _=(!test_identity_probe) "packed-directory-after"
        val _=storage:=NONE
        val _=drop_headers()
      in values end
      fun close ()=Thread_Attributes.with_attributes
        Thread_Attributes.no_interrupts (fn _=>
          (Option.app (fn abort=>abort()) (!active);storage:=NONE;
           drop_headers()))
    in {capture={summary=summary,begin_program=begin_program}:program_capture,
        stream={remember=remember,run=stream}:stream_capture,
        header_owner=hint,drop_headers=drop_headers,
        total=total,maximum=maximum,
        enable=enable,lookup=lookup,freeze=freeze,close=close} end
    (* Packed programs and recipes are immutable, already checked values.
       Only these borrowed tables and an opaque identity token escape. *)
    type packed_keys =
      {programs:Word8Vector.vector vector,atoms:string vector,
       descriptors:descriptor vector,bindings:binding vector,
       documents:document vector,lengths:int vector,token:unit ref}

    fun packed_length ({lengths,...}:packed_keys) i = Vector.sub(lengths,i)
    fun packed_word (program,at) = let
      val offset = 4*at
      fun byte n = Word8.toInt(Word8Vector.sub(program,offset+n))
    in ((byte 0*256+byte 1)*256+byte 2)*256+byte 3 end
    fun packed_frame_length n = decimal_width n+1+n
    fun packed_unframe_length total = let
      fun find width = if width>10 then
          raise CodecFailure (Internal "v2 packed feature length")
        else let val n=total-width-1
        in if n>=0 andalso decimal_width n=width then n
           else find (width+1) end
    in find 1 end

    (* Iterator tasks retain one next index, never a list of node fields,
       hypotheses or features. Recipe nesting is fixed, independent of DAG
       depth and table sizes; atom strings are yielded as borrowed spans. *)
    datatype packed_cursor_task =
        PackedLiteral of string
      | PackedFramed of string
      | PackedPrefix of int
      | PackedDecimal of int
      | PackedGoal of int
      | PackedBinding of int
      | PackedDocument of int
      | PackedNodes of Word8Vector.vector * int * int
      | PackedFields of Word8Vector.vector * int * int * int * int
      | PackedHypotheses of Word8Vector.vector * int * int
      | PackedRaw of refs * int * int

    fun packed_cursor_start lookup (keys:packed_keys) initial = let
      val {atoms,descriptors,bindings,documents,...}=keys
      val document_count=Vector.length documents
      val pending=ref [initial]
      fun atom n = Vector.sub(atoms,n)
      fun program g = lookup g
      fun goal_length g = packed_word(program g,0)
      fun binding_length b = packed_length keys (document_count+b)
      fun raw_length (OwnedRefs values) = Vector.length values
        | raw_length (WireRefs {count,...}) = count
      fun raw_atom (OwnedRefs values,j) = Vector.sub(values,j)
        | raw_atom (WireRefs {owner,start,...},j) = let
            val at=start+4*j
            fun byte n = Char.ord(String.sub(owner,at+n))
          in ((byte 0*256+byte 1)*256+byte 2)*256+byte 3 end
      fun tag 0 = "v" | tag 1 = "t" | tag 2 = "F"
        | tag 3 = "B" | tag 4 = "C" | tag 5 = "A" | tag 6 = "L"
        | tag _ = raise CodecFailure (Internal "v2 packed opcode")
      fun atom_field (opcode,j) = case opcode of
          0 => true | 1 => j<2 | 2 => j=0 | 4 => j<2 | _ => false
      fun next () = case !pending of [] => NONE | task::rest => let
        val _=pending:=rest
        fun tasks values = (pending:=values; next ())
      in case task of
          PackedLiteral text => if size text=0 then next ()
            else SOME(text,0,size text)
        | PackedFramed text =>
            tasks(PackedPrefix(size text)::PackedLiteral text::rest)
        | PackedPrefix n => let val text=Int.toString n ^ ":"
            in SOME(text,0,size text) end
        | PackedDecimal n => let val text=Int.toString n
            in tasks(PackedFramed text::rest) end
        | PackedGoal g => let
            val p=program g
            val nodes_size=packed_word(p,1)
            val hyp_size=packed_word(p,2)
            val h=packed_word(p,3)
            val conclusion=packed_word(p,4)
            val nodes=packed_word(p,5)
          in tasks(PackedFramed "goal-dag"::PackedPrefix nodes_size::
            PackedFramed "nodes"::PackedNodes(p,6+h,nodes)::
            PackedPrefix hyp_size::PackedFramed "hyp"::
            PackedHypotheses(p,6,h)::PackedDecimal conclusion::rest) end
        | PackedBinding b => let
            val {descriptor=d,name,goal}=Vector.sub(bindings,b)
            val {compatibility,...}=Vector.sub(descriptors,d)
          in tasks(PackedFramed "saved-premise"::
            PackedFramed(atom compatibility)::PackedFramed(atom name)::
            PackedPrefix(goal_length goal)::PackedGoal goal::rest) end
        | PackedDocument d => let
            val {descriptor,subject,raw,...}=Vector.sub(documents,d)
            val {compatibility,schema,...}=
              Vector.sub(descriptors,descriptor)
            val (subject_tag,body_length,body)=case subject of
                Anonymous g => ("anonymous",goal_length g,PackedGoal g)
              | Saved b => ("saved",binding_length b,PackedBinding b)
            val subject_length=packed_frame_length(size subject_tag)+
              packed_frame_length body_length
            val feature_frame_length=packed_length keys d-
              packed_frame_length(size "document")-
              packed_frame_length(size(atom compatibility))-
              packed_frame_length(size(atom schema))-
              packed_frame_length subject_length
            val feature_length=packed_unframe_length feature_frame_length
          in tasks(PackedFramed "document"::
            PackedFramed(atom compatibility)::PackedFramed(atom schema)::
            PackedPrefix subject_length::PackedFramed subject_tag::
            PackedPrefix body_length::body::PackedPrefix feature_length::
            PackedFramed "features"::PackedRaw(raw,0,raw_length raw)::rest)
          end
        | PackedNodes(p,at,count) => if count=0 then next () else let
            val opcode=packed_word(p,at)
            val length=packed_word(p,at+1)
            val fields=packed_word(p,at+2)
          in tasks(PackedPrefix length::PackedFramed(tag opcode)::
            PackedFields(p,opcode,at+3,0,fields)::
            PackedNodes(p,at+3+fields,count-1)::rest) end
        | PackedFields(p,opcode,at,j,count) =>
            if j=count then next () else let
              val value=packed_word(p,at+j)
              val field=if atom_field(opcode,j) then
                  PackedFramed(atom value) else PackedDecimal value
            in tasks(field::PackedFields(p,opcode,at,j+1,count)::rest) end
        | PackedHypotheses(p,at,count) => if count=0 then next () else
            tasks(PackedDecimal(packed_word(p,at))::
              PackedHypotheses(p,at+1,count-1)::rest)
        | PackedRaw(raw,j,count) => if j=count then next () else
            tasks(PackedFramed(atom(raw_atom(raw,j)))::
              PackedRaw(raw,j+1,count)::rest)
      end
    in next end

    fun packed_cursor_from lookup (keys:packed_keys) i = let
      val document_count=Vector.length(#documents keys)
      val initial=if i<document_count then PackedDocument i
        else PackedBinding(i-document_count)
    in packed_cursor_start lookup keys initial end

    fun packed_cursor (keys:packed_keys) i =
      packed_cursor_from (fn g=>Vector.sub(#programs keys,g)) keys i

    fun packed_render length next = let
      val buffer=CharArray.array(length,#"\000")
      fun fill position = case next () of NONE =>
          if position=length then CharArray.vector buffer else
            raise CodecFailure (Internal "v2 packed write size")
        | SOME(text,start,count) => let
            val _=if start=0 andalso count=size text andalso
              count<=length-position then () else
                raise CodecFailure (Internal "v2 packed write bounds")
            val _=CharArray.copyVec {src=text,dst=buffer,di=position}
          in fill(position+count) end
    in fill 0 end

    fun packed_text (keys:packed_keys) i =
      ((!test_identity_probe) "packed-text";
       packed_render (packed_length keys i) (packed_cursor keys i))

    fun packed_goal_text (keys:packed_keys) g = let
      fun lookup goal = Vector.sub(#programs keys,goal)
      val length=packed_word(lookup g,0)
    in packed_render length
      (packed_cursor_start lookup keys (PackedGoal g)) end

    (* Compare spans in 2048-byte logical chunks, independent of span
       boundaries. Equal chunks incur one debit; a mismatch incurs exactly
       its inclusive prefix within that chunk, matching range comparison. *)
    fun packed_compare_streams (left,left_length,right,right_length) = let
      val left_span=ref("",0,0)
      val right_span=ref("",0,0)
      val limit=Int.min(left_length,right_length)
      fun peek current next = let val (_,_,count)= !current
        in if count>0 then !current else case next () of
            NONE => raise CodecFailure (Internal "v2 packed compare size")
          | SOME span => (current:=span; peek current next)
        end
      fun advance current amount = let val (text,start,count)= !current
        in current:=(text,start+amount,count-amount) end
      fun chunk amount consumed = if consumed=amount then
          ((!codec_compare_bytes) amount; NONE)
        else let
          val (a,astart,acount)=peek left_span left
          val (b,bstart,bcount)=peek right_span right
          val count=Int.min(amount-consumed,Int.min(acount,bcount))
          val order=Substring.compare
            (Substring.substring(a,astart,count),
             Substring.substring(b,bstart,count))
          fun mismatch j = let
            val x=String.sub(a,astart+j)
            val y=String.sub(b,bstart+j)
          in if x=y then mismatch(j+1) else
            ((!codec_compare_bytes) (consumed+j+1);
             SOME(Char.compare(x,y))) end
        in if order=EQUAL then
            (advance left_span count; advance right_span count;
             chunk amount (consumed+count))
           else mismatch 0 end
      fun scan position = if position=limit then
          Int.compare(left_length,right_length)
        else let val amount=Int.min(2048,limit-position)
        in case chunk amount 0 of SOME result => result
          | NONE => scan(position+amount) end
    in scan 0 end

    fun packed_compare (keys:packed_keys) (i,j) = let
      val left_length=packed_length keys i
      val right_length=packed_length keys j
      val token= #token keys
    in codec_key_compare
      (CodecPackedKey(token,i),left_length,
       CodecPackedKey(token,j),right_length)
      (fn()=>packed_compare_streams
        (packed_cursor keys i,left_length,
         packed_cursor keys j,right_length)) end

    fun packed_compare_text_from lookup (keys:packed_keys) (i,text) = let
      val left_length=packed_length keys i
    in codec_key_compare
      (CodecPackedKey(#token keys,i),left_length,CodecTextKey text,size text)
      (fn()=>let val pending=ref true
        fun right () = if !pending then
            (pending:=false; SOME(text,0,size text)) else NONE
      in packed_compare_streams
        (packed_cursor_from lookup keys i,left_length,right,size text)
      end) end

    fun packed_compare_text (keys:packed_keys) pair =
      packed_compare_text_from (fn g=>Vector.sub(#programs keys,g)) keys pair
    val test_scalar_text_calls = ref 0
    val test_scalar_width_calls = ref 0
    val test_graph_nodes_old = ref false
    fun materializer_with_stream (capture:program_capture)
        (stream:stream_capture) meter
        ({atoms,types,terms,goals,bindings,documents,descriptors,...}:arena) =
    let
      val output_limit = case !test_length_output_limit of
          NONE => #output captured_identity_limits
        | SOME n => n
      val type_count = Vector.length types
      val term_count = table_length terms
      val node_count = type_count+term_count
      (* Scalar arrays share disjoint type/term slots. Publish a local ID
         before its epoch; interrupted writes cannot expose a fresh mark. *)
      val goal_count = Vector.length goals
      val binding_offset = goal_count
      val document_offset = binding_offset+Vector.length bindings
      val cache_count = document_offset+Vector.length documents
      (* The only retained pointer to these mutable work arrays is storage.
         Closing after row validation drops them before returning the fee. *)
      val storage = let
        val _ = cells meter node_count 8
        val marks = Array.array(node_count,0)
        val _ = cells meter node_count 8
        val ids = Array.array(node_count,0)
        val _ = cells meter cache_count 8
        val texts = Array.array(cache_count,"")
        val _ = cells meter cache_count 8
        val lengths = Array.array(cache_count,~1)
      in ref(SOME(marks,ids,texts,lengths)) end
      fun arrays () = case !storage of SOME values=>values | NONE=>
        raise CodecFailure (Internal "closed v2 materializer")
      fun marks () = #1(arrays())
      fun local_ids () = #2(arrays())
      fun texts () = #3(arrays())
      fun lengths () = #4(arrays())
      fun close () = Thread_Attributes.with_attributes
        Thread_Attributes.no_interrupts (fn _=>
          case !storage of NONE=>() | SOME _=>
            (storage:=NONE;
             (!test_identity_probe) "materializer-cleared";
             release meter (128+16*node_count+16*cache_count);
             test_identity_view_refunded:=true))
      val epoch = ref 0
      val planning_peak=ref 0
      val node_peak=ref 0
      fun atom i = Vector.sub (atoms,reference (Vector.length atoms) i)
      fun output_size amount = let
        val _ = (!test_length_event) ("size",IntInf.min(amount,
          IntInf.fromInt output_limit+1))
      in if amount >= 0 andalso amount <= IntInf.fromInt output_limit then
          IntInf.toInt amount
        else raise CodecFailure (Resource "v2 canonical output") end
      fun decimal n =
        ((!test_length_event) ("decimal",IntInf.fromInt n);
         test_scalar_text_calls := !test_scalar_text_calls+1;
         step meter (); decimal_text n)
      fun frame_size n = IntInf.fromInt (decimal_width n+1) +
        IntInf.fromInt n
      fun sequence_size tag lengths = output_size
        (foldl (fn (n,total) => total+frame_size n)
          (frame_size (size tag)) lengths)
      fun sequence_checked tag fields = let
        val n = sequence_size tag (map size fields)
        val _ = output meter n
      in sequence tag fields end
      fun vector_map f values = let
        fun loop i acc = if i=Vector.length values then rev acc else
          let val value = f (Vector.sub(values,i))
          in loop (i+1) (value::acc) end
      in loop 0 [] end
      fun memo_length offset bound i make = let
        val j = offset+reference bound i
        val prior = Array.sub(lengths(),j)
      in if prior >= 0 then prior else let
        val value = make ()
        val _ = Array.update(lengths(),j,value)
      in value end end
      val virtual_marker = "\001"
      fun memo_text offset bound i make = let
        val j = offset+reference bound i
        val prior = Array.sub(texts(),j)
      in if size prior > 0 andalso prior<>virtual_marker then prior else let
        val value = make ()
        val _ = Array.update(texts(),j,value)
      in value end end
      (* Length-only traversal shares the renderer's local IDs and epochs.
         Keep its virtual metadata charges and decimal step positions, even
         though no definition, field, reversal or decimal string is built. *)
      fun unsigned_digits n =
        if n>=0 andalso n<Vector.length unsigned_width_table then
          Vector.sub(unsigned_width_table,n)
        else if n<10 then 1 else 1+unsigned_digits (n div 10)
      (* Admitted atom lengths are at most the wire limit. Successful
         field reservations cap arity; even two maximal atom frames plus
         all local-ID fields stay below 574 million on 31-bit integers. *)
      fun length_frame n = n+unsigned_digits n+1
      fun goal_output_size amount = let
        val _ = (!test_length_event) ("size",IntInf.min(
          IntInf.fromInt amount,IntInf.fromInt output_limit+1))
      in if amount>=0 andalso amount<=output_limit then amount
        else raise CodecFailure (Resource "v2 canonical output") end
      (* Preserve the length walk's exact callback order. A render plan
         retains already-read immutable scalar fields, never another wire
         getter. Wire constructors are rebuilt only after their node fee,
         so they cannot extend an uncharged lifetime through child walks.
         At most128 bytes cover the largest scalar constructor,
         wrapper, ID pair and both list spines, below the fixed192-byte fee.
         Argument vectors stay owned by the arena. Header decimal strings
         retain their original hypothesis fee and callback positions. *)
      fun goal_walk collect sink i = let
        val _ = epoch := !epoch+1
        val generation = !epoch
        val _ = (!test_length_event)
          ("epoch",IntInf.fromInt generation)
        val next = ref 0
        val nodes = ref (length_frame (size "nodes"))
        val metadata = ref 0
        val last_size = ref 0
        val pending = if collect then
          SOME(ref([] : (int * planned_node) list)) else NONE
        val hyp_texts = if collect then SOME(ref([] : string list))
          else NONE
        fun number n =
          ((!test_length_event) ("decimal",IntInf.fromInt n);
           step meter (); unsigned_digits n)
        fun atom_frame n = length_frame (size (atom n))
        fun number_frame n = length_frame (number n)
        fun hypothesis_frame n = let
          val width = number n
          val _ = case hyp_texts of NONE=>() | SOME values=>
            values := decimal_text n :: !values
        in length_frame width end
        fun reserve_fields count = let
          val amount = 192+96*count
          val _ = reserve meter amount
        in metadata := !metadata+amount end
        fun emit_reserved tag fields = let
          val size = goal_output_size (length_frame (size tag)+fields)
          val id = !next
          val _ = if id < 4194304 then ()
            else raise CodecFailure (Resource "v2 local recipes")
          val _ = next := id+1
          val _ = last_size:=size
          (* Keep traversing and charging after the aggregate exceeds the
             output bound. Only the original nodes_size check may fail. *)
          val framed = length_frame size
          val _ = nodes := if !nodes>output_limit-framed then
              output_limit+1 else !nodes+framed
        in id end
        fun assigned offset bound j =
          Array.sub(local_ids(),offset+reference bound j)
        fun stream_node (writer:program_stream) at code fields = let
              val _=if Array.sub(marks(),at)=generation andalso
                Array.sub(local_ids(),at)= !next-1 then () else
                raise CodecFailure (Internal "stream goal epoch")
              val word= #word writer
              val _=word code
              val _=word(!last_size)
              val _=word fields
            in () end
        fun publish at id=(Array.update(local_ids(),at,id);
          Array.update(marks(),at,generation))
        fun stream_arguments writer args j =
          if j=Vector.length args then () else
            (#word writer (assigned 0 type_count (Vector.sub(args,j)));
             stream_arguments writer args (j+1))
        fun depth d = if d <= 4096 then () else
          raise CodecFailure (Resource "v2 recipe depth")
        (* Inline membership avoids a make closure on every repeated node.
           ID publication still precedes its mark, after the complete body. *)
        fun typ d j = let
          val _ = depth d
          val _ = step meter ()
          val at = reference type_count j
          val old = Array.sub(marks(),at)
        in if old=generation then Array.sub(local_ids(),at) else let
          val node = Vector.sub(types,j)
          val id = case node of Var n => let
              val _ = reserve_fields 1
              val fields = atom_frame n
            in emit_reserved "v" fields end
          | Oper (thy,name,args) => let
              val _ = reserve_fields (Vector.length args+2)
              val _ = Vector.app (fn child => ignore (typ (d+1) child)) args
              val thy_size = atom_frame thy
              val name_size = atom_frame name
              (* Every child has completed before any parent decimal step.
                 Borrow args again; do not revisit typ or build an ID list. *)
              val fields = Vector.foldl (fn (child,total) =>
                total+number_frame (assigned 0 type_count child))
                (thy_size+name_size) args
            in emit_reserved "t" fields end
          val _ = case pending of NONE => () | SOME values =>
            values := (j,PlannedType node) :: !values
          val _ = Array.update(local_ids(),at,id)
          val _ = Array.update(marks(),at,generation)
          val _ = case sink of NONE=>() | SOME writer=>(case node of
              Var n=>(stream_node writer at 0 1; #word writer n)
            | Oper(thy,name,args)=>
                (stream_node writer at 1 (Vector.length args+2);
                 #word writer thy; #word writer name;
                 stream_arguments writer args 0))
        in id end end
        fun term d j = let
          val _ = depth d
          val _ = step meter ()
          val at = type_count+reference term_count j
          val old = Array.sub(marks(),at)
        in if old=generation then Array.sub(local_ids(),at) else let
          val id = case table_sub(terms,j) of
              Free (name,t) => let
                val local_t = typ 0 t
                val _ = reserve_fields 2
                val name_size = atom_frame name
                val type_size = number_frame local_t
                val id = emit_reserved "F" (name_size+type_size)
                val _ = case pending of NONE => () | SOME values =>
                  values := (type_count+j,PlannedTerm(Free(name,t))) ::
                    !values
                val _=publish at id
                val _=case sink of NONE=>() | SOME writer=>
                  (stream_node writer at 2 2;
                   #word writer name; #word writer local_t)
              in id end
            | Bound (n,t) => let
                val local_t = typ 0 t
                val _ = reserve_fields 2
                val index_size = number_frame n
                val type_size = number_frame local_t
                val id = emit_reserved "B" (index_size+type_size)
                val _ = case pending of NONE => () | SOME values =>
                  values := (type_count+j,PlannedTerm(Bound(n,t))) ::
                    !values
                val _=publish at id
                val _=case sink of NONE=>() | SOME writer=>
                  (stream_node writer at 3 2;
                   #word writer n; #word writer local_t)
              in id end
            | Const (thy,name,t) => let
                val local_t = typ 0 t
                val _ = reserve_fields 3
                val thy_size = atom_frame thy
                val name_size = atom_frame name
                val type_size = number_frame local_t
                val id = emit_reserved "C" (thy_size+name_size+type_size)
                val _ = case pending of NONE => () | SOME values =>
                  values := (type_count+j,PlannedTerm(Const(thy,name,t))) ::
                    !values
                val _=publish at id
                val _=case sink of NONE=>() | SOME writer=>
                  (stream_node writer at 4 3; #word writer thy;
                   #word writer name; #word writer local_t)
              in id end
            | Apply (f,x) => let
                val local_f = term (d+1) f
                val local_x = term (d+1) x
                val _ = reserve_fields 2
                val fun_size = number_frame local_f
                val arg_size = number_frame local_x
                val id = emit_reserved "A" (fun_size+arg_size)
                val _ = case pending of NONE => () | SOME values =>
                  values := (type_count+j,PlannedTerm(Apply(f,x))) ::
                    !values
                val _=publish at id
                val _=case sink of NONE=>() | SOME writer=>
                  (stream_node writer at 5 2;
                   #word writer local_f; #word writer local_x)
              in id end
            | Abs (t,b) => let
                val local_t = typ 0 t
                val local_b = term (d+1) b
                val _ = reserve_fields 2
                val type_size = number_frame local_t
                val body_size = number_frame local_b
                val id = emit_reserved "L" (type_size+body_size)
                val _ = case pending of NONE => () | SOME values =>
                  values := (type_count+j,PlannedTerm(Abs(t,b))) :: !values
                val _=publish at id
                val _=case sink of NONE=>() | SOME writer=>
                  (stream_node writer at 6 2;
                   #word writer local_t; #word writer local_b)
              in id end
        in id end end
        val {hypotheses,conclusion} = Vector.sub(goals,i)
        val hyp_count = Vector.length hypotheses
        val _ = cells meter hyp_count 96
        val _ = Vector.app (fn goal => ignore (term 0 goal)) hypotheses
        val conclusion = term 0 conclusion
        val _=case sink of NONE=>() | SOME writer=>
          Vector.appi (fn (at,goal)=> #hypothesis writer at
            (assigned type_count term_count goal)) hypotheses
        val ordered = case pending of NONE=>[] | SOME values=>rev(!values)
        val nodes_size = goal_output_size (!nodes)
        val hyp_total = Vector.foldl (fn (goal,total) =>
          total+hypothesis_frame (assigned type_count term_count goal))
          (length_frame (size "hyp")) hypotheses
        val hypothesis_texts = case hyp_texts of NONE=>[]
          | SOME values=>rev(!values)
        val hyp_size = goal_output_size hyp_total
        val conclusion_size = number conclusion
        val conclusion_text = if collect then decimal_text conclusion else ""
        val goal_length = goal_output_size (length_frame (size "goal-dag")+
          length_frame nodes_size+length_frame hyp_size+
          length_frame conclusion_size)
      in {length=goal_length,ordered=ordered,nodes_size=nodes_size,
          hyp_size=hyp_size,hypothesis_texts=hypothesis_texts,
          conclusion_text=conclusion_text,conclusion_id=conclusion,
          generation=generation,
          metadata= !metadata+32+96*hyp_count,node_count= !next} end
      fun finish_goal metadata count =
        (planning_peak := Int.max(!planning_peak,metadata);
         node_peak := Int.max(!node_peak,count);
         release meter metadata)
      fun goal_length i = let
        val {length,metadata,node_count,nodes_size,hyp_size,
             conclusion_id,...} = goal_walk false NONE i
        val _ = #remember stream i
          {length=length,metadata=metadata,node_count=node_count,
           nodes_size=nodes_size,hyp_size=hyp_size,conclusion=conclusion_id,
           hypotheses=Vector.length(#hypotheses(Vector.sub(goals,i)))}
        val _ = #summary capture
          {metadata=metadata,node_count=node_count,
           hypotheses=Vector.length(#hypotheses(Vector.sub(goals,i)))}
        val _ = finish_goal metadata node_count
      in length end
      fun goal_plan_original render i = let
        val {length=goal_length,ordered,nodes_size,hyp_size,
             hypothesis_texts,conclusion_text=conclusion,generation,
             metadata,node_count,conclusion_id} = goal_walk true NONE i
        val writer = #begin_program capture i
          {length=goal_length,nodes_size=nodes_size,hyp_size=hyp_size,
           hypotheses=Vector.length(#hypotheses(Vector.sub(goals,i))),
           conclusion=valOf(Int.fromString conclusion),
           node_count=node_count,metadata=metadata}
        fun assigned offset bound j =
          Array.sub(local_ids(),offset+reference bound j)
        fun type_id j = assigned 0 type_count j
        fun term_id j = assigned type_count term_count j
        fun number_size n = frame_size (decimal_width n)
        fun atom_size n = frame_size (size(atom n))
        fun planned tag fields = IntInf.toInt(frame_size(size tag)+fields)
        val _ = Option.app (fn {word,...}:program_writer=>
          Vector.app (fn j=>word(term_id j))
            (#hypotheses(Vector.sub(goals,i)))) writer
        fun record expected payload = Option.app
          (fn {word,...}:program_writer=>let
            fun header code fields=(word code;word expected;word fields)
          in case payload of
              PlannedType(Var n)=>(header 0 1;word n)
            | PlannedType(Oper(thy,name,args))=>
                (header 1 (Vector.length args+2);word thy;word name;
                 Vector.app (word o type_id) args)
            | PlannedTerm(Free(name,t))=>
                (header 2 2;word name;word(type_id t))
            | PlannedTerm(Bound(n,t))=>
                (header 3 2;word n;word(type_id t))
            | PlannedTerm(Const(thy,name,t))=>
                (header 4 3;word thy;word name;word(type_id t))
            | PlannedTerm(Apply(f,x))=>
                (header 5 2;word(term_id f);word(term_id x))
            | PlannedTerm(Abs(t,b))=>
                (header 6 2;word(type_id t);word(term_id b))
          end) writer
        val node_bytes = ref(frame_size(size "nodes"))
        val emitted = ref 0
        (* Scalar payloads are private to this one walk. The local-ID map
           remains live and no later traversal starts before emission ends. *)
        fun begin_node at =
          (if Array.sub(marks(),at)=generation andalso
            Array.sub(local_ids(),at)= !emitted then () else
              raise CodecFailure (Internal "v2 goal plan epoch");
           emitted := !emitted+1)
        fun with_node use (at,payload) = let
          val _ = begin_node at
          fun emit tag expected values =
            let val result=use tag expected values
                val _=record expected payload
            in result end
        in case payload of
            PlannedType (Var n) =>
              emit "v" (planned "v" (atom_size n)) [atom n]
          | PlannedType (Oper(thy,name,args)) => let
              val expected = Vector.foldl (fn(child,total)=>
                total+number_size(type_id child))
                (atom_size thy+atom_size name) args
              val thy_text = atom thy
              val name_text = atom name
              val values = vector_map (decimal o type_id) args
            in emit "t" (planned "t" expected)
              (thy_text::name_text::values) end
          | PlannedTerm (Free(name,t)) => let
              val t = type_id t
              val expected = planned "F" (atom_size name+number_size t)
              val name_text = atom name
              val type_text = decimal t
            in emit "F" expected [name_text,type_text] end
          | PlannedTerm (Bound(n,t)) => let
              val t = type_id t
              val expected = planned "B" (number_size n+number_size t)
              val index_text = decimal n
              val type_text = decimal t
            in emit "B" expected [index_text,type_text] end
          | PlannedTerm (Const(thy,name,t)) => let
              val t = type_id t
              val expected = planned "C"
                (atom_size thy+atom_size name+number_size t)
              val thy_text = atom thy
              val name_text = atom name
              val type_text = decimal t
            in emit "C" expected [thy_text,name_text,type_text] end
          | PlannedTerm (Apply(f,x)) => let
              val f = term_id f
              val x = term_id x
              val expected = planned "A" (number_size f+number_size x)
              val fun_text = decimal f
              val arg_text = decimal x
            in emit "A" expected [fun_text,arg_text] end
          | PlannedTerm (Abs(t,b)) => let
              val t = type_id t
              val b = term_id b
              val expected = planned "L" (number_size t+number_size b)
              val type_text = decimal t
              val body_text = decimal b
            in emit "L" expected [type_text,body_text] end
        end
        fun checked_size actual expected = let
          val _ = output meter actual
          val _ = if actual=expected then () else
            raise CodecFailure (Internal "v2 goal node size")
          val _ = node_bytes := !node_bytes+frame_size actual
        in actual end
        fun checked_node tag values expected =
          checked_size (sequence_size tag (map size values)) expected
        (* Validation needs field widths, not their discarded decimal text
           or list spines. Keep every virtual decimal step in the original
           field order, then apply the same framed-size and output checks.
           The immutable payload and this walk's local IDs are the only
           authority; the rendering path below still emits exact bytes. *)
        fun scalar_decimal n =
          ((!test_length_event) ("decimal",IntInf.fromInt n);
           test_scalar_width_calls := !test_scalar_width_calls+1;
           step meter (); decimal_width n)
        fun scalar_node (at,payload) = let
          val _ = begin_node at
          fun emit tag expected fields =
            (ignore(checked_size
               (output_size(frame_size(size tag)+fields)) expected);
             record expected payload)
        in case payload of
            PlannedType(Var n) =>
              emit "v" (planned "v" (atom_size n))
                (frame_size(size(atom n)))
          | PlannedType(Oper(thy,name,args)) => let
              val expected = Vector.foldl (fn(child,total)=>
                total+number_size(type_id child))
                (atom_size thy+atom_size name) args
              val thy_size = size(atom thy)
              val name_size = size(atom name)
              val fields = Vector.foldl (fn(child,total)=>
                total+frame_size(scalar_decimal(type_id child)))
                (frame_size thy_size+frame_size name_size) args
            in emit "t" (planned "t" expected) fields end
          | PlannedTerm(Free(name,t)) => let
              val t = type_id t
              val expected = planned "F" (atom_size name+number_size t)
              val name_size = size(atom name)
              val type_size = scalar_decimal t
            in emit "F" expected
              (frame_size name_size+frame_size type_size) end
          | PlannedTerm(Bound(n,t)) => let
              val t = type_id t
              val expected = planned "B" (number_size n+number_size t)
              val index_size = scalar_decimal n
              val type_size = scalar_decimal t
            in emit "B" expected
              (frame_size index_size+frame_size type_size) end
          | PlannedTerm(Const(thy,name,t)) => let
              val t = type_id t
              val expected = planned "C"
                (atom_size thy+atom_size name+number_size t)
              val thy_size = size(atom thy)
              val name_size = size(atom name)
              val type_size = scalar_decimal t
            in emit "C" expected (frame_size thy_size+
              frame_size name_size+frame_size type_size) end
          | PlannedTerm(Apply(f,x)) => let
              val f = term_id f
              val x = term_id x
              val expected = planned "A" (number_size f+number_size x)
              val fun_size = scalar_decimal f
              val arg_size = scalar_decimal x
            in emit "A" expected
              (frame_size fun_size+frame_size arg_size) end
          | PlannedTerm(Abs(t,b)) => let
              val t = type_id t
              val b = term_id b
              val expected = planned "L" (number_size t+number_size b)
              val type_size = scalar_decimal t
              val body_size = scalar_decimal b
            in emit "L" expected
              (frame_size type_size+frame_size body_size) end
        end
        fun validate () = let
          val _ = List.app scalar_node ordered
          val actual_nodes = output_size (!node_bytes)
          val _ = output meter actual_nodes
          val _ = if actual_nodes=nodes_size then () else
            raise CodecFailure (Internal "v2 goal nodes size")
          val actual_hyp = sequence_size "hyp" (map size hypothesis_texts)
          val _ = output meter actual_hyp
          val _ = if actual_hyp=hyp_size then () else
            raise CodecFailure (Internal "v2 goal hyp size")
          val actual_goal = sequence_size "goal-dag"
            [actual_nodes,actual_hyp,size conclusion]
          val _ = output meter actual_goal
        in if actual_goal=goal_length then () else
          raise CodecFailure (Internal "v2 goal total size") end
        val value = if not render then (validate();NONE) else SOME (let
          val goal_length = case !test_render_capacity of
              NONE => goal_length | SOME count => count
          val buffer = CharArray.array(goal_length,#"\000")
          val position = ref 0
          fun literal text = let
            val count = size text
            val _ = if count <= goal_length- !position then () else
              raise CodecFailure (Internal "v2 goal write bounds")
            val _ = (!test_render_copy_probe) ("before",text)
            val _ = CharArray.copyVec
              {src=text,dst=buffer,di= !position}
            val _ = (!test_render_copy_probe) ("after",text)
          in position := !position+count end
          fun prefix count = if count>=0 andalso count<256 then
              literal(Vector.sub(decimal_frame_table,count))
            else (literal (decimal_text count); literal ":")
          fun framed text = (prefix (size text); literal text)
          fun at expected = if !position=expected then () else
            raise CodecFailure (Internal "v2 goal write size")
          val _ = framed "goal-dag"
          val _ = prefix nodes_size
          val nodes_end = !position+nodes_size
          val _ = framed "nodes"
          fun node tag expected values = let
            val actual = checked_node tag values expected
            val _ = prefix actual
            val finish = !position+actual
            val _ = framed tag
            val _ = List.app framed values
          in at finish end
          val _ = List.app (with_node node) ordered
          val actual_nodes = output_size (!node_bytes)
          val _ = output meter actual_nodes
          val _ = if actual_nodes=nodes_size then at nodes_end else
            raise CodecFailure (Internal "v2 goal nodes size")
          val actual_hyp = sequence_size "hyp" (map size hypothesis_texts)
          val _ = output meter actual_hyp
          val _ = if actual_hyp=hyp_size then () else
            raise CodecFailure (Internal "v2 goal hyp size")
          val _ = prefix actual_hyp
          val hyp_end = !position+actual_hyp
          val _ = framed "hyp"
          val _ = List.app framed hypothesis_texts
          val _ = at hyp_end
          val actual_goal = sequence_size "goal-dag"
            [actual_nodes,actual_hyp,size conclusion]
          val _ = output meter actual_goal
          val _ = if actual_goal=goal_length then () else
            raise CodecFailure (Internal "v2 goal total size")
          val _ = framed conclusion
          val _ = at goal_length
        in CharArray.vector buffer end)
        val _ = Option.app (fn {complete,...}:program_writer=>complete()) writer
        val _ = finish_goal metadata node_count
      in {length=goal_length,text=value} end
      fun stream_goal i (header:program_header,writer:program_stream) = let
        val {length,nodes_size,hyp_size,metadata,node_count,conclusion_id,...}=
          goal_walk false (SOME writer) i
        val actual={length=length,nodes_size=nodes_size,hyp_size=hyp_size,
          metadata=metadata,node_count=node_count,conclusion=conclusion_id,
          hypotheses=Vector.length(#hypotheses(Vector.sub(goals,i)))}
        val read= #filled writer actual
        val _=(!test_identity_probe) "stream-filled"
        val position=ref(6+ #hypotheses header)
        val node_bytes=ref(length_frame(size "nodes"))
        fun decimal_width_step n=
          ((!test_length_event) ("decimal",IntInf.fromInt n);
           step meter();decimal_width n)
        fun number at n=length_frame(decimal_width_step(read(at+3+n)))
        fun atom_field at n=length_frame(size(atom(read(at+3+n))))
        fun numbers at fields n total=if n=fields then total else
          numbers at fields (n+1) (total+number at n)
        fun one ()=let
          val at= !position
          val code=read at
          val expected=read(at+1)
          val fields=read(at+2)
          val _=position:=at+3+fields
          val (tag,payload)=case code of
              0=>("v",atom_field at 0)
            | 1=>let val thy=atom_field at 0 val name=atom_field at 1
                 in ("t",numbers at fields 2 (thy+name)) end
            | 2=>let val name=atom_field at 0 val ty=number at 1
                 in ("F",name+ty) end
            | 3=>let val index=number at 0 val ty=number at 1
                 in ("B",index+ty) end
            | 4=>let val thy=atom_field at 0 val name=atom_field at 1
                     val ty=number at 2 in ("C",thy+name+ty) end
            | 5=>let val f=number at 0 val x=number at 1 in ("A",f+x) end
            | 6=>let val ty=number at 0 val body=number at 1
                 in ("L",ty+body) end
            | _=>raise CodecFailure (Internal "stream node constructor")
          val amount=goal_output_size(length_frame(size tag)+payload)
          val _=output meter amount
          val _=if amount=expected then () else
            raise CodecFailure (Internal "v2 goal node size")
          val framed=length_frame amount
        in node_bytes:=if !node_bytes>output_limit-framed then
             output_limit+1 else !node_bytes+framed end
        fun nodes n=if n=0 then () else (one();nodes(n-1))
        val _=nodes node_count
        val actual_nodes=goal_output_size(!node_bytes)
        val _=output meter actual_nodes
        val _=if actual_nodes=nodes_size then () else
          raise CodecFailure (Internal "v2 goal nodes size")
        val actual_hyp=sequence_size "hyp"
          (List.tabulate(#hypotheses header,
            fn at=>decimal_width(read(6+at))))
        val _=output meter actual_hyp
        val _=if actual_hyp=hyp_size then () else
          raise CodecFailure (Internal "v2 goal hyp size")
        val actual_goal=sequence_size "goal-dag"
          [actual_nodes,actual_hyp,decimal_width conclusion_id]
        val _=output meter actual_goal
        val _=if actual_goal=length then () else
          raise CodecFailure (Internal "v2 goal total size")
        (* No directory publication until every old scalar debit and size
           check succeeds. Abort owns the buffer on every earlier failure. *)
        val _=(!test_identity_probe) "stream-validated"
        val _= #complete writer ()
        val _=finish_goal metadata node_count
      in () end
      fun goal_plan render i =
        case if render then NONE else #run stream i (stream_goal i) of
            SOME length=>{length=length,text=NONE}
          | NONE=>goal_plan_original render i
      fun goal_size i = memo_length 0 goal_count i
        (fn () => goal_length i)
      fun goal_text i = memo_text 0 goal_count i (fn () => let
        val expected = goal_size i
        val {length,text} = goal_plan true i
        val _ = if expected=length then () else
          raise CodecFailure (Internal "v2 goal size")
      in valOf text end)
      fun memo_validation offset bound i make = let
        val j=offset+reference bound i
      in if size(Array.sub(texts(),j))>0 then () else
        (make();Array.update(texts(),j,virtual_marker)) end
      fun validate_goal i = memo_validation 0 goal_count i (fn()=>let
        val expected=goal_size i
        val {length,...}=goal_plan false i
      in if expected=length then () else
        raise CodecFailure (Internal "v2 goal size") end)
      (* Borrow the materializer's epoch marks instead of retaining another
         global visited array or a list of nodes for every goal. *)
      (* Modes share every traversal/debit/frontier. Symbol mode filters
         only returned list cells, retaining the original scratch charge. *)
      fun graph_nodes_old all_nodes i = let
        val _ = reference (Vector.length goals) i
        val _ = epoch := !epoch+1
        val generation = !epoch
        val _ = (!test_length_event)
          ("epoch",IntInf.fromInt generation)
        val pending = ref ([]:int list)
        val charged = ref 0
        fun visit offset bound d j children = let
          val _ = step meter ()
          val _ = if d <= 4096 then () else
            raise CodecFailure (Resource "recipe depth")
          val at = offset+reference bound j
          val old = Array.sub(marks(),at)
        in if old=generation then () else
          (children ();
           if all_nodes orelse at<type_count then
             (reserve meter 64; charged := !charged+64;
              pending := (offset+j):: !pending) else ();
           Array.update(local_ids(),at,0);
           Array.update(marks(),at,generation)) end
        fun typ d j = visit 0 type_count d j (fn () =>
          case Vector.sub(types,j) of Var _ => ()
          | Oper (_,_,args) => Vector.app (typ (d+1)) args)
        fun term d j = visit type_count term_count d j (fn () =>
          case table_sub(terms,j) of Free (_,t) => typ (d+1) t
          | Bound (_,t) => typ (d+1) t | Const (_,_,t) => typ (d+1) t
          | Apply (f,x) => (term (d+1) f; term (d+1) x)
          | Abs (t,b) => (typ (d+1) t; term (d+1) b))
        val result = Exn.capture (fn () => let
          val {hypotheses,conclusion} = Vector.sub(goals,i)
          val _ = Vector.app (term 0) hypotheses
          val _ = term 0 conclusion
        in rev (!pending) end) ()
      in case result of Exn.Res value => value | Exn.Exn error =>
        (release meter (!charged); Exn.reraise error) end
      fun graph_node_collection symbols_only all_nodes i = let
        val _ = reference (Vector.length goals) i
        val _ = epoch := !epoch+1
        val generation = !epoch
        val _ = (!test_length_event)
          ("epoch",IntInf.fromInt generation)
        val pending = ref ([]:int list)
        val charged = ref 0
        fun begin_node offset bound d j = let
          val _ = step meter ()
          val _ = if d <= 4096 then () else
            raise CodecFailure (Resource "recipe depth")
          val at = offset+reference bound j
          val old = Array.sub(marks(),at)
        in if old=generation then ~1 else at end
        fun finish_node selected at =
          (if all_nodes orelse at<type_count then
             (reserve meter 64; charged := !charged+64;
              if not symbols_only orelse selected then
                pending := at:: !pending else ()) else ();
           Array.update(local_ids(),at,0);
           Array.update(marks(),at,generation))
        fun typ d j = let val at = begin_node 0 type_count d j
        in if at<0 then () else
          ((case Vector.sub(types,j) of Var _ => ()
            | Oper (_,_,args) => Vector.app (typ (d+1)) args);
           finish_node true at) end
        fun term d j = let val at = begin_node type_count term_count d j
        in if at<0 then () else
          (let val selected=case table_sub(terms,j) of
                Free (_,t) => (typ (d+1) t;false)
              | Bound (_,t) => (typ (d+1) t;false)
              | Const (_,_,t) => (typ (d+1) t;true)
              | Apply (f,x) => (term (d+1) f;term (d+1) x;false)
              | Abs (t,b) => (typ (d+1) t;term (d+1) b;false)
           in finish_node selected at end) end
        val result = Exn.capture (fn () => let
          val {hypotheses,conclusion} = Vector.sub(goals,i)
          val _ = Vector.app (term 0) hypotheses
          val _ = term 0 conclusion
        in (rev (!pending),!charged) end) ()
      in case result of Exn.Res value => value | Exn.Exn error =>
        (release meter (!charged); Exn.reraise error) end
      fun graph_nodes_current all i =
        #1(graph_node_collection false all i)
      fun graph_nodes all_nodes i =
        if !test_graph_nodes_old then graph_nodes_old all_nodes i
        else graph_nodes_current all_nodes i
      fun test_collection selected all i = if selected then
        graph_node_collection true all i else let
          val ids=graph_nodes all i
        in(ids,64*length ids)end
      fun descriptor i = Vector.sub
        (descriptors,reference (Vector.length descriptors) i)
      fun binding_size i =
        memo_length binding_offset (Vector.length bindings) i (fn () => let
        val {descriptor=d,name,goal} = Vector.sub(bindings,i)
        val {compatibility,...} = descriptor d
      in sequence_size "saved-premise"
        [size (atom compatibility),size (atom name),goal_size goal] end)
      fun refs_map f values = rev
        (refs_foldl meter (fn (value,acc) => f value::acc) [] values)
      fun document_size i =
        memo_length document_offset (Vector.length documents) i (fn () => let
        val {descriptor=d,subject,raw,...} = Vector.sub(documents,i)
        val {compatibility,schema,...} = descriptor d
        val subject_size = case subject of
            Anonymous g => sequence_size "anonymous" [goal_size g]
          | Saved b => sequence_size "saved" [binding_size b]
        val features_size = sequence_size "features"
          (refs_map (size o atom) raw)
      in sequence_size "document" [size (atom compatibility),
        size (atom schema),subject_size,features_size] end)
      fun binding_text i =
        memo_text binding_offset (Vector.length bindings) i (fn () => let
        val {descriptor=d,name,goal} = Vector.sub(bindings,i)
        val {compatibility,...} = descriptor d
        val statement = goal_text goal
      in sequence_checked "saved-premise"
        [atom compatibility,atom name,statement] end)
      fun document_text i =
        memo_text document_offset (Vector.length documents) i (fn () => let
        val {descriptor=d,subject,raw,...} = Vector.sub(documents,i)
        val {compatibility,schema,...} = descriptor d
        val subject = case subject of
            Anonymous g => sequence_checked "anonymous" [goal_text g]
          | Saved b => sequence_checked "saved" [binding_text b]
        val features = sequence_checked "features" (refs_map atom raw)
      in sequence_checked "document"
        [atom compatibility,atom schema,subject,features] end)
      fun validate_binding i = memo_validation binding_offset
        (Vector.length bindings) i (fn()=>let
          val {descriptor=d,name,goal}=Vector.sub(bindings,i)
          val {compatibility,...}=descriptor d
          val _=validate_goal goal
          val n=sequence_size "saved-premise"
            [size(atom compatibility),size(atom name),goal_size goal]
        in output meter n end)
      fun validate_document i = memo_validation document_offset
        (Vector.length documents) i (fn()=>let
          val {descriptor=d,subject,raw,...}=Vector.sub(documents,i)
          val {compatibility,schema,...}=descriptor d
          val subject_size=case subject of Anonymous g=>
              (validate_goal g;sequence_size "anonymous" [goal_size g])
            | Saved b=>
              (validate_binding b;sequence_size "saved" [binding_size b])
          val _=output meter subject_size
          val feature_size=sequence_size "features" (refs_map (size o atom) raw)
          val _=output meter feature_size
          val n=sequence_size "document" [size(atom compatibility),
            size(atom schema),subject_size,feature_size]
        in output meter n end)
    in {goal=goal_text,binding=binding_text,document=document_text,
        goal_size=goal_size,binding_size=binding_size,
        document_size=document_size,collect_nodes=test_collection,
        validate_goal=validate_goal,
        validate_binding=validate_binding,validate_document=validate_document,
        close=close,storage_fee=128+16*node_count+16*cache_count,
        planning_peak=fn()=> !planning_peak,
        node_peak=fn()=> !node_peak}:materialized end
    fun materializer_with_capture capture meter arena =
      materializer_with_stream capture no_stream_capture meter arena
    fun materializer meter arena =
      materializer_with_capture no_program_capture meter arena
    datatype field = Atom of int | Number of int
    fun test_original_materializer meter
        ({atoms,types,terms,goals,bindings,documents,descriptors,...}:arena) =
    let
      val output_limit = case !test_length_output_limit of
          NONE => #output captured_identity_limits
        | SOME n => n
      val type_count = Vector.length types
      val term_count = table_length terms
      val node_count = type_count+term_count
      (* Scalar arrays share disjoint type/term slots. Publish a local ID
         before its epoch; interrupted writes cannot expose a fresh mark. *)
      val _ = cells meter node_count 8
      val marks = Array.array (node_count,0)
      val _ = cells meter node_count 8
      val local_ids = Array.array (node_count,0)
      val goal_count = Vector.length goals
      val binding_offset = goal_count
      val document_offset = binding_offset+Vector.length bindings
      val cache_count = document_offset+Vector.length documents
      (* These whole canonical frames are always nonempty; lengths are
         nonnegative. Empty raw atoms never enter either sentinel cache. *)
      val _ = cells meter cache_count 8
      val texts = Array.array (cache_count,"")
      val _ = cells meter cache_count 8
      val lengths = Array.array (cache_count,~1)
      val epoch = ref 0
      fun atom i = Vector.sub (atoms,reference (Vector.length atoms) i)
      fun output_size amount = let
        val _ = (!test_length_event) ("size",IntInf.min(amount,
          IntInf.fromInt output_limit+1))
      in if amount >= 0 andalso amount <= IntInf.fromInt output_limit then
          IntInf.toInt amount
        else raise CodecFailure (Resource "v2 canonical output") end
      fun decimal n =
        ((!test_length_event) ("decimal",IntInf.fromInt n);
         step meter (); Int.toString n)
      fun frame_size n = IntInf.fromInt (size (Int.toString n)+1) +
        IntInf.fromInt n
      fun sequence_size tag lengths = output_size
        (foldl (fn (n,total) => total+frame_size n)
          (frame_size (size tag)) lengths)
      fun sequence_checked tag fields = let
        val n = sequence_size tag (map size fields)
        val _ = output meter n
      in sequence tag fields end
      fun vector_map f values = let
        fun loop i acc = if i=Vector.length values then rev acc else
          let val value = f (Vector.sub(values,i))
          in loop (i+1) (value::acc) end
      in loop 0 [] end
      fun memo_length offset bound i make = let
        val j = offset+reference bound i
        val prior = Array.sub(lengths,j)
      in if prior >= 0 then prior else let
        val value = make ()
        val _ = Array.update(lengths,j,value)
      in value end end
      fun memo_text offset bound i make = let
        val j = offset+reference bound i
        val prior = Array.sub(texts,j)
      in if size prior > 0 then prior else let
        val value = make ()
        val _ = Array.update(texts,j,value)
      in value end end
      fun goal_plan materialize i = let
        val _ = epoch := !epoch+1
        val generation = !epoch
        val _ = (!test_length_event)
          ("epoch",IntInf.fromInt generation)
        val next = ref 0
        val definitions = ref ([] : (string * field list * int) list)
        val metadata = ref 0
        fun field_size (Atom a) = size (atom a)
          | field_size (Number n) = size (decimal n)
        fun reserve_fields count = let
          val amount = 192+96*count
          val _ = reserve meter amount
        in metadata := !metadata+amount end
        fun emit_reserved tag fields = let
          val size = sequence_size tag (map field_size fields)
          val id = !next
          val _ = if id < 4194304 then ()
            else raise CodecFailure (Resource "v2 local recipes")
          val _ = next := id+1
          val _ = definitions := (tag,fields,size):: !definitions
        in id end
        fun emit tag fields =
          (reserve_fields (length fields); emit_reserved tag fields)
        fun marked offset bound j make = let
          val _ = step meter ()
          val at = offset+reference bound j
          val old = Array.sub(marks,at)
        in if old=generation then Array.sub(local_ids,at) else let
          val id = make ()
          val _ = Array.update(local_ids,at,id)
          val _ = Array.update(marks,at,generation)
        in id end end
        fun depth d = if d <= 4096 then () else
          raise CodecFailure (Resource "v2 recipe depth")
        fun typ d j = (depth d; marked 0 type_count j (fn () =>
          case Vector.sub(types,j) of Var n => emit "v" [Atom n]
          | Oper (thy,name,args) => let
              (* Parent fields and vector_map's lists exist while children
                 render. Reserve them before traversal, not after the list. *)
              val _ = reserve_fields (Vector.length args+2)
              val ids = vector_map (fn child => Number (typ (d+1) child)) args
            in emit_reserved "t" (Atom thy::Atom name::ids) end))
        fun term d j = (depth d; marked type_count term_count j (fn () =>
          case table_sub(terms,j) of
              Free (name,t) => let val t = typ 0 t
                in emit "F" [Atom name,Number t] end
            | Bound (n,t) => let val t = typ 0 t
                in emit "B" [Number n,Number t] end
            | Const (thy,name,t) => let val t = typ 0 t
                in emit "C" [Atom thy,Atom name,Number t] end
            | Apply (f,x) => let
                val f = term (d+1) f
                val x = term (d+1) x
              in emit "A" [Number f,Number x] end
            | Abs (t,b) => let
                val t = typ 0 t
                val b = term (d+1) b
              in emit "L" [Number t,Number b] end))
        val {hypotheses,conclusion} = Vector.sub(goals,i)
        val hyp_count = Vector.length hypotheses
        val _ = cells meter hyp_count 96
        val hypotheses = vector_map (term 0) hypotheses
        val conclusion = term 0 conclusion
        val ordered = rev (!definitions)
        val nodes_size = sequence_size "nodes" (map #3 ordered)
        val hypothesis_texts = map decimal hypotheses
        val hyp_size = sequence_size "hyp" (map size hypothesis_texts)
        val conclusion = decimal conclusion
        val goal_length = sequence_size "goal-dag"
          [nodes_size,hyp_size,size conclusion]
        fun field (Atom n) = atom n | field (Number n) = decimal n
        val value = if materialize then SOME (let
          val nodes = map (fn (tag,fields,_) =>
            sequence_checked tag (map field fields)) ordered
        in sequence_checked "goal-dag"
          [sequence_checked "nodes" nodes,
           sequence_checked "hyp" hypothesis_texts,conclusion] end) else NONE
        val _ = release meter (!metadata+32+96*hyp_count)
      in {length=goal_length,text=value} end
      fun goal_size i = memo_length 0 goal_count i
        (fn () => #length (goal_plan false i))
      fun goal_text i = memo_text 0 goal_count i (fn () => let
        val expected = goal_size i
        val {length,text} = goal_plan true i
        val _ = if expected=length then () else
          raise CodecFailure (Internal "v2 goal size")
      in valOf text end)
      (* Borrow the materializer's epoch marks instead of retaining another
         global visited array or a list of nodes for every goal. *)
      fun graph_nodes i = let
        val _ = reference (Vector.length goals) i
        val _ = epoch := !epoch+1
        val generation = !epoch
        val _ = (!test_length_event)
          ("epoch",IntInf.fromInt generation)
        val pending = ref ([]:int list)
        val charged = ref 0
        fun visit offset bound d j children = let
          val _ = step meter ()
          val _ = if d <= 4096 then () else
            raise CodecFailure (Resource "recipe depth")
          val at = offset+reference bound j
          val old = Array.sub(marks,at)
        in if old=generation then () else
          (children ();
           reserve meter 64; charged := !charged+64;
           pending := (offset+j):: !pending;
           Array.update(local_ids,at,0);
           Array.update(marks,at,generation)) end
        fun typ d j = visit 0 type_count d j (fn () =>
          case Vector.sub(types,j) of Var _ => ()
          | Oper (_,_,args) => Vector.app (typ (d+1)) args)
        fun term d j = visit type_count term_count d j (fn () =>
          case table_sub(terms,j) of Free (_,t) => typ (d+1) t
          | Bound (_,t) => typ (d+1) t | Const (_,_,t) => typ (d+1) t
          | Apply (f,x) => (term (d+1) f; term (d+1) x)
          | Abs (t,b) => (typ (d+1) t; term (d+1) b))
        val result = Exn.capture (fn () => let
          val {hypotheses,conclusion} = Vector.sub(goals,i)
          val _ = Vector.app (term 0) hypotheses
          val _ = term 0 conclusion
        in rev (!pending) end) ()
      in case result of Exn.Res value => value | Exn.Exn error =>
        (release meter (!charged); Exn.reraise error) end
      fun release_nodes nodes = release meter (64*length nodes)
      fun descriptor i = Vector.sub
        (descriptors,reference (Vector.length descriptors) i)
      fun binding_size i =
        memo_length binding_offset (Vector.length bindings) i (fn () => let
        val {descriptor=d,name,goal} = Vector.sub(bindings,i)
        val {compatibility,...} = descriptor d
      in sequence_size "saved-premise"
        [size (atom compatibility),size (atom name),goal_size goal] end)
      fun refs_map f values = rev
        (refs_foldl meter (fn (value,acc) => f value::acc) [] values)
      fun document_size i =
        memo_length document_offset (Vector.length documents) i (fn () => let
        val {descriptor=d,subject,raw,...} = Vector.sub(documents,i)
        val {compatibility,schema,...} = descriptor d
        val subject_size = case subject of
            Anonymous g => sequence_size "anonymous" [goal_size g]
          | Saved b => sequence_size "saved" [binding_size b]
        val features_size = sequence_size "features"
          (refs_map (size o atom) raw)
      in sequence_size "document" [size (atom compatibility),
        size (atom schema),subject_size,features_size] end)
      fun binding_text i =
        memo_text binding_offset (Vector.length bindings) i (fn () => let
        val {descriptor=d,name,goal} = Vector.sub(bindings,i)
        val {compatibility,...} = descriptor d
        val statement = goal_text goal
      in sequence_checked "saved-premise"
        [atom compatibility,atom name,statement] end)
      fun document_text i =
        memo_text document_offset (Vector.length documents) i (fn () => let
        val {descriptor=d,subject,raw,...} = Vector.sub(documents,i)
        val {compatibility,schema,...} = descriptor d
        val subject = case subject of
            Anonymous g => sequence_checked "anonymous" [goal_text g]
          | Saved b => sequence_checked "saved" [binding_text b]
        val features = sequence_checked "features" (refs_map atom raw)
      in sequence_checked "document"
        [atom compatibility,atom schema,subject,features] end)
    in {goal=goal_text,binding=binding_text,document=document_text,
        goal_size=goal_size,binding_size=binding_size,
        document_size=document_size,collect_nodes=fn selected=>fn all=>fn i=>if selected then raise Fail "oracle live symbols" else let val get=(fn all=>if all then graph_nodes else raise Fail "oracle types") val ids=get all i in(ids,64*length ids)end,validate_goal=fn _=>raise Fail "oracle",validate_binding=fn _=>raise Fail "oracle",validate_document=fn _=>raise Fail "oracle",close=fn()=>(),storage_fee=0,planning_peak=fn()=>0,node_peak=fn()=>0}:materialized end
    fun test_planned_materializer meter
        ({atoms,types,terms,goals,bindings,documents,descriptors,...}:arena) =
    let
      val output_limit = case !test_length_output_limit of
          NONE => #output captured_identity_limits
        | SOME n => n
      val type_count = Vector.length types
      val term_count = table_length terms
      val node_count = type_count+term_count
      (* Scalar arrays share disjoint type/term slots. Publish a local ID
         before its epoch; interrupted writes cannot expose a fresh mark. *)
      val goal_count = Vector.length goals
      val binding_offset = goal_count
      val document_offset = binding_offset+Vector.length bindings
      val cache_count = document_offset+Vector.length documents
      (* The only retained pointer to these mutable work arrays is storage.
         Closing after row validation drops them before returning the fee. *)
      val storage = let
        val _ = cells meter node_count 8
        val marks = Array.array(node_count,0)
        val _ = cells meter node_count 8
        val ids = Array.array(node_count,0)
        val _ = cells meter cache_count 8
        val texts = Array.array(cache_count,"")
        val _ = cells meter cache_count 8
        val lengths = Array.array(cache_count,~1)
      in ref(SOME(marks,ids,texts,lengths)) end
      fun arrays () = case !storage of SOME values=>values | NONE=>
        raise CodecFailure (Internal "closed v2 materializer")
      fun marks () = #1(arrays())
      fun local_ids () = #2(arrays())
      fun texts () = #3(arrays())
      fun lengths () = #4(arrays())
      fun close () = Thread_Attributes.with_attributes
        Thread_Attributes.no_interrupts (fn _=>
          case !storage of NONE=>() | SOME _=>
            (storage:=NONE;release meter (128+16*node_count+16*cache_count)))
      val epoch = ref 0
      val planning_peak=ref 0
      val node_peak=ref 0
      fun atom i = Vector.sub (atoms,reference (Vector.length atoms) i)
      fun output_size amount = let
        val _ = (!test_length_event) ("size",IntInf.min(amount,
          IntInf.fromInt output_limit+1))
      in if amount >= 0 andalso amount <= IntInf.fromInt output_limit then
          IntInf.toInt amount
        else raise CodecFailure (Resource "v2 canonical output") end
      fun decimal n =
        ((!test_length_event) ("decimal",IntInf.fromInt n);
         step meter (); decimal_text n)
      fun frame_size n = IntInf.fromInt (decimal_width n+1) +
        IntInf.fromInt n
      fun sequence_size tag lengths = output_size
        (foldl (fn (n,total) => total+frame_size n)
          (frame_size (size tag)) lengths)
      fun sequence_checked tag fields = let
        val n = sequence_size tag (map size fields)
        val _ = output meter n
      in sequence tag fields end
      fun vector_map f values = let
        fun loop i acc = if i=Vector.length values then rev acc else
          let val value = f (Vector.sub(values,i))
          in loop (i+1) (value::acc) end
      in loop 0 [] end
      fun memo_length offset bound i make = let
        val j = offset+reference bound i
        val prior = Array.sub(lengths(),j)
      in if prior >= 0 then prior else let
        val value = make ()
        val _ = Array.update(lengths(),j,value)
      in value end end
      val virtual_marker = "\001"
      fun memo_text offset bound i make = let
        val j = offset+reference bound i
        val prior = Array.sub(texts(),j)
      in if size prior > 0 andalso prior<>virtual_marker then prior else let
        val value = make ()
        val _ = Array.update(texts(),j,value)
      in value end end
      (* Length-only traversal shares the renderer's local IDs and epochs.
         Keep its virtual metadata charges and decimal step positions, even
         though no definition, field, reversal or decimal string is built. *)
      fun unsigned_digits n = if n<10 then 1 else
        1+unsigned_digits (n div 10)
      fun length_frame n = IntInf.fromInt n+
        IntInf.fromInt(unsigned_digits n+1)
      fun goal_length i = let
        val _ = epoch := !epoch+1
        val generation = !epoch
        val _ = (!test_length_event)
          ("epoch",IntInf.fromInt generation)
        val next = ref 0
        val nodes = ref (length_frame (size "nodes"))
        val metadata = ref 0
        fun number n =
          ((!test_length_event) ("decimal",IntInf.fromInt n);
           step meter (); unsigned_digits n)
        fun atom_frame n = length_frame (size (atom n))
        fun number_frame n = length_frame (number n)
        fun reserve_fields count = let
          val amount = 192+96*count
          val _ = reserve meter amount
        in metadata := !metadata+amount end
        fun emit_reserved tag fields = let
          val size = output_size (length_frame (size tag)+fields)
          val id = !next
          val _ = if id < 4194304 then ()
            else raise CodecFailure (Resource "v2 local recipes")
          val _ = next := id+1
          val _ = nodes := !nodes+length_frame size
        in id end
        fun emit count tag fields =
          (reserve_fields count; emit_reserved tag (fields ()))
        fun marked offset bound j make = let
          val _ = step meter ()
          val at = offset+reference bound j
          val old = Array.sub(marks(),at)
        in if old=generation then Array.sub(local_ids(),at) else let
          val id = make ()
          val _ = Array.update(local_ids(),at,id)
          val _ = Array.update(marks(),at,generation)
        in id end end
        fun assigned offset bound j =
          Array.sub(local_ids(),offset+reference bound j)
        fun depth d = if d <= 4096 then () else
          raise CodecFailure (Resource "v2 recipe depth")
        fun typ d j = (depth d; marked 0 type_count j (fn () =>
          case Vector.sub(types,j) of Var n =>
              emit 1 "v" (fn () => atom_frame n)
          | Oper (thy,name,args) => let
              val _ = reserve_fields (Vector.length args+2)
              val _ = Vector.app (fn child => ignore (typ (d+1) child)) args
              val thy_size = atom_frame thy
              val name_size = atom_frame name
              (* Every child has completed before any parent decimal step.
                 Borrow args again; do not revisit typ or build an ID list. *)
              val fields = Vector.foldl (fn (child,total) =>
                total+number_frame (assigned 0 type_count child))
                (thy_size+name_size) args
            in emit_reserved "t" fields end))
        fun term d j = (depth d; marked type_count term_count j (fn () =>
          case table_sub(terms,j) of
              Free (name,t) => let val t = typ 0 t
                in emit 2 "F" (fn () => let
                  val name_size = atom_frame name
                  val type_size = number_frame t
                in name_size+type_size end) end
            | Bound (n,t) => let val t = typ 0 t
                in emit 2 "B" (fn () => let
                  val index_size = number_frame n
                  val type_size = number_frame t
                in index_size+type_size end) end
            | Const (thy,name,t) => let val t = typ 0 t
                in emit 3 "C" (fn () => let
                  val thy_size = atom_frame thy
                  val name_size = atom_frame name
                  val type_size = number_frame t
                in thy_size+name_size+type_size end) end
            | Apply (f,x) => let
                val f = term (d+1) f
                val x = term (d+1) x
              in emit 2 "A" (fn () => let
                val fun_size = number_frame f
                val arg_size = number_frame x
              in fun_size+arg_size end) end
            | Abs (t,b) => let
                val t = typ 0 t
                val b = term (d+1) b
              in emit 2 "L" (fn () => let
                val type_size = number_frame t
                val body_size = number_frame b
              in type_size+body_size end) end))
        val {hypotheses,conclusion} = Vector.sub(goals,i)
        val hyp_count = Vector.length hypotheses
        val _ = cells meter hyp_count 96
        val _ = Vector.app (fn goal => ignore (term 0 goal)) hypotheses
        val conclusion = term 0 conclusion
        val nodes_size = output_size (!nodes)
        val hyp_total = Vector.foldl (fn (goal,total) =>
          total+number_frame (assigned type_count term_count goal))
          (length_frame (size "hyp")) hypotheses
        val hyp_size = output_size hyp_total
        val conclusion_size = number conclusion
        val goal_length = output_size (length_frame (size "goal-dag")+
          length_frame nodes_size+length_frame hyp_size+
          length_frame conclusion_size)
        val _ = planning_peak := Int.max(!planning_peak,
          !metadata+32+96*hyp_count)
        val _ = node_peak := Int.max(!node_peak,!next)
        val _ = release meter (!metadata+32+96*hyp_count)
      in goal_length end
      fun goal_plan render i = let
        val _ = epoch := !epoch+1
        val generation = !epoch
        val _ = (!test_length_event)
          ("epoch",IntInf.fromInt generation)
        val next = ref 0
        val definitions = ref ([] : (string * field list * int) list)
        val metadata = ref 0
        fun field_size (Atom a) = size (atom a)
          | field_size (Number n) =
              ((!test_length_event) ("decimal",IntInf.fromInt n);
               step meter (); decimal_width n)
        fun reserve_fields count = let
          val amount = 192+96*count
          val _ = reserve meter amount
        in metadata := !metadata+amount end
        fun emit_reserved tag fields = let
          val size = sequence_size tag (map field_size fields)
          val id = !next
          val _ = if id < 4194304 then ()
            else raise CodecFailure (Resource "v2 local recipes")
          val _ = next := id+1
          val _ = definitions := (tag,fields,size):: !definitions
        in id end
        fun emit tag fields =
          (reserve_fields (length fields); emit_reserved tag fields)
        fun marked offset bound j make = let
          val _ = step meter ()
          val at = offset+reference bound j
          val old = Array.sub(marks(),at)
        in if old=generation then Array.sub(local_ids(),at) else let
          val id = make ()
          val _ = Array.update(local_ids(),at,id)
          val _ = Array.update(marks(),at,generation)
        in id end end
        fun depth d = if d <= 4096 then () else
          raise CodecFailure (Resource "v2 recipe depth")
        fun typ d j = (depth d; marked 0 type_count j (fn () =>
          case Vector.sub(types,j) of Var n => emit "v" [Atom n]
          | Oper (thy,name,args) => let
              (* Parent fields and vector_map's lists exist while children
                 render. Reserve them before traversal, not after the list. *)
              val _ = reserve_fields (Vector.length args+2)
              val ids = vector_map (fn child => Number (typ (d+1) child)) args
            in emit_reserved "t" (Atom thy::Atom name::ids) end))
        fun term d j = (depth d; marked type_count term_count j (fn () =>
          case table_sub(terms,j) of
              Free (name,t) => let val t = typ 0 t
                in emit "F" [Atom name,Number t] end
            | Bound (n,t) => let val t = typ 0 t
                in emit "B" [Number n,Number t] end
            | Const (thy,name,t) => let val t = typ 0 t
                in emit "C" [Atom thy,Atom name,Number t] end
            | Apply (f,x) => let
                val f = term (d+1) f
                val x = term (d+1) x
              in emit "A" [Number f,Number x] end
            | Abs (t,b) => let
                val t = typ 0 t
                val b = term (d+1) b
              in emit "L" [Number t,Number b] end))
        val {hypotheses,conclusion} = Vector.sub(goals,i)
        val hyp_count = Vector.length hypotheses
        val _ = cells meter hyp_count 96
        val hypotheses = vector_map (term 0) hypotheses
        val conclusion = term 0 conclusion
        val ordered = rev (!definitions)
        val nodes_size = sequence_size "nodes" (map #3 ordered)
        val hypothesis_texts = map decimal hypotheses
        val hyp_size = sequence_size "hyp" (map size hypothesis_texts)
        val conclusion = decimal conclusion
        val goal_length = sequence_size "goal-dag"
          [nodes_size,hyp_size,size conclusion]
        fun field (Atom n) = atom n | field (Number n) = decimal n
        fun virtual_node (tag,fields,planned) = let
          val values = map field fields
          val actual = sequence_size tag (map size values)
          val _ = output meter actual
        in if actual=planned then () else
          raise CodecFailure (Internal "v2 goal node size") end
        fun validate () = let
          val _ = List.app virtual_node ordered
          val actual_nodes = sequence_size "nodes" (map #3 ordered)
          val _ = output meter actual_nodes
          val _ = if actual_nodes=nodes_size then () else
            raise CodecFailure (Internal "v2 goal nodes size")
          val actual_hyp = sequence_size "hyp" (map size hypothesis_texts)
          val _ = output meter actual_hyp
          val _ = if actual_hyp=hyp_size then () else
            raise CodecFailure (Internal "v2 goal hyp size")
          val actual_goal = sequence_size "goal-dag"
            [actual_nodes,actual_hyp,size conclusion]
          val _ = output meter actual_goal
        in if actual_goal=goal_length then () else
          raise CodecFailure (Internal "v2 goal total size") end
        val value = if not render then (validate();NONE) else SOME (let
          (* The complete length was checked above. Keep every original
             decimal, size check and output debit in its original order;
             only the unpublished construction buffer is shared. *)
          val buffer = CharArray.array(goal_length,#"\000")
          val position = ref 0
          fun literal text = let
            val count = size text
            val _ = if count <= goal_length- !position then () else
              raise CodecFailure (Internal "v2 goal write bounds")
            val _ = CharArray.copyVec
              {src=text,dst=buffer,di= !position}
          in position := !position+count end
          fun prefix count = (literal (decimal_text count); literal ":")
          fun framed text = (prefix (size text); literal text)
          fun at expected = if !position=expected then () else
            raise CodecFailure (Internal "v2 goal write size")
          val _ = framed "goal-dag"
          val _ = prefix nodes_size
          val nodes_end = !position+nodes_size
          val _ = framed "nodes"
          fun node (tag,fields,planned) = let
            val values = map field fields
            val actual = sequence_size tag (map size values)
            val _ = output meter actual
            val _ = if actual=planned then () else
              raise CodecFailure (Internal "v2 goal node size")
            val _ = prefix actual
            val finish = !position+actual
            val _ = framed tag
            val _ = List.app framed values
          in at finish end
          val _ = List.app node ordered
          val actual_nodes = sequence_size "nodes" (map #3 ordered)
          val _ = output meter actual_nodes
          val _ = if actual_nodes=nodes_size then at nodes_end else
            raise CodecFailure (Internal "v2 goal nodes size")
          val actual_hyp = sequence_size "hyp" (map size hypothesis_texts)
          val _ = output meter actual_hyp
          val _ = if actual_hyp=hyp_size then () else
            raise CodecFailure (Internal "v2 goal hyp size")
          val _ = prefix actual_hyp
          val hyp_end = !position+actual_hyp
          val _ = framed "hyp"
          val _ = List.app framed hypothesis_texts
          val _ = at hyp_end
          val actual_goal = sequence_size "goal-dag"
            [actual_nodes,actual_hyp,size conclusion]
          val _ = output meter actual_goal
          val _ = if actual_goal=goal_length then () else
            raise CodecFailure (Internal "v2 goal total size")
          val _ = framed conclusion
          val _ = at goal_length
        in CharArray.vector buffer end)
        val _ = planning_peak := Int.max(!planning_peak,
          !metadata+32+96*hyp_count)
        val _ = node_peak := Int.max(!node_peak,!next)
        val _ = release meter (!metadata+32+96*hyp_count)
      in {length=goal_length,text=value} end
      fun goal_size i = memo_length 0 goal_count i
        (fn () => goal_length i)
      fun goal_text i = memo_text 0 goal_count i (fn () => let
        val expected = goal_size i
        val {length,text} = goal_plan true i
        val _ = if expected=length then () else
          raise CodecFailure (Internal "v2 goal size")
      in valOf text end)
      fun memo_validation offset bound i make = let
        val j=offset+reference bound i
      in if size(Array.sub(texts(),j))>0 then () else
        (make();Array.update(texts(),j,virtual_marker)) end
      fun validate_goal i = memo_validation 0 goal_count i (fn()=>let
        val expected=goal_size i
        val {length,...}=goal_plan false i
      in if expected=length then () else
        raise CodecFailure (Internal "v2 goal size") end)
      (* Borrow the materializer's epoch marks instead of retaining another
         global visited array or a list of nodes for every goal. *)
      fun graph_nodes all_nodes i = let
        val _ = reference (Vector.length goals) i
        val _ = epoch := !epoch+1
        val generation = !epoch
        val _ = (!test_length_event)
          ("epoch",IntInf.fromInt generation)
        val pending = ref ([]:int list)
        val charged = ref 0
        fun visit offset bound d j children = let
          val _ = step meter ()
          val _ = if d <= 4096 then () else
            raise CodecFailure (Resource "recipe depth")
          val at = offset+reference bound j
          val old = Array.sub(marks(),at)
        in if old=generation then () else
          (children ();
           if all_nodes orelse at<type_count then
             (reserve meter 64; charged := !charged+64;
              pending := (offset+j):: !pending) else ();
           Array.update(local_ids(),at,0);
           Array.update(marks(),at,generation)) end
        fun typ d j = visit 0 type_count d j (fn () =>
          case Vector.sub(types,j) of Var _ => ()
          | Oper (_,_,args) => Vector.app (typ (d+1)) args)
        fun term d j = visit type_count term_count d j (fn () =>
          case table_sub(terms,j) of Free (_,t) => typ (d+1) t
          | Bound (_,t) => typ (d+1) t | Const (_,_,t) => typ (d+1) t
          | Apply (f,x) => (term (d+1) f; term (d+1) x)
          | Abs (t,b) => (typ (d+1) t; term (d+1) b))
        val result = Exn.capture (fn () => let
          val {hypotheses,conclusion} = Vector.sub(goals,i)
          val _ = Vector.app (term 0) hypotheses
          val _ = term 0 conclusion
        in rev (!pending) end) ()
      in case result of Exn.Res value => value | Exn.Exn error =>
        (release meter (!charged); Exn.reraise error) end
      fun release_nodes nodes = release meter (64*length nodes)
      fun descriptor i = Vector.sub
        (descriptors,reference (Vector.length descriptors) i)
      fun binding_size i =
        memo_length binding_offset (Vector.length bindings) i (fn () => let
        val {descriptor=d,name,goal} = Vector.sub(bindings,i)
        val {compatibility,...} = descriptor d
      in sequence_size "saved-premise"
        [size (atom compatibility),size (atom name),goal_size goal] end)
      fun refs_map f values = rev
        (refs_foldl meter (fn (value,acc) => f value::acc) [] values)
      fun document_size i =
        memo_length document_offset (Vector.length documents) i (fn () => let
        val {descriptor=d,subject,raw,...} = Vector.sub(documents,i)
        val {compatibility,schema,...} = descriptor d
        val subject_size = case subject of
            Anonymous g => sequence_size "anonymous" [goal_size g]
          | Saved b => sequence_size "saved" [binding_size b]
        val features_size = sequence_size "features"
          (refs_map (size o atom) raw)
      in sequence_size "document" [size (atom compatibility),
        size (atom schema),subject_size,features_size] end)
      fun binding_text i =
        memo_text binding_offset (Vector.length bindings) i (fn () => let
        val {descriptor=d,name,goal} = Vector.sub(bindings,i)
        val {compatibility,...} = descriptor d
        val statement = goal_text goal
      in sequence_checked "saved-premise"
        [atom compatibility,atom name,statement] end)
      fun document_text i =
        memo_text document_offset (Vector.length documents) i (fn () => let
        val {descriptor=d,subject,raw,...} = Vector.sub(documents,i)
        val {compatibility,schema,...} = descriptor d
        val subject = case subject of
            Anonymous g => sequence_checked "anonymous" [goal_text g]
          | Saved b => sequence_checked "saved" [binding_text b]
        val features = sequence_checked "features" (refs_map atom raw)
      in sequence_checked "document"
        [atom compatibility,atom schema,subject,features] end)
      fun validate_binding i = memo_validation binding_offset
        (Vector.length bindings) i (fn()=>let
          val {descriptor=d,name,goal}=Vector.sub(bindings,i)
          val {compatibility,...}=descriptor d
          val _=validate_goal goal
          val n=sequence_size "saved-premise"
            [size(atom compatibility),size(atom name),goal_size goal]
        in output meter n end)
      fun validate_document i = memo_validation document_offset
        (Vector.length documents) i (fn()=>let
          val {descriptor=d,subject,raw,...}=Vector.sub(documents,i)
          val {compatibility,schema,...}=descriptor d
          val subject_size=case subject of Anonymous g=>
              (validate_goal g;sequence_size "anonymous" [goal_size g])
            | Saved b=>
              (validate_binding b;sequence_size "saved" [binding_size b])
          val _=output meter subject_size
          val feature_size=sequence_size "features" (refs_map (size o atom) raw)
          val _=output meter feature_size
          val n=sequence_size "document" [size(atom compatibility),
            size(atom schema),subject_size,feature_size]
        in output meter n end)
    in {goal=goal_text,binding=binding_text,document=document_text,
        goal_size=goal_size,binding_size=binding_size,
        document_size=document_size,collect_nodes=fn selected=>fn all=>fn i=>if selected then raise Fail "oracle live symbols" else let val get=(graph_nodes) val ids=get all i in(ids,64*length ids)end,validate_goal=validate_goal,
        validate_binding=validate_binding,validate_document=validate_document,
        close=close,storage_fee=128+16*node_count+16*cache_count,
        planning_peak=fn()=> !planning_peak,
        node_peak=fn()=> !node_peak}:materialized end
    fun test_ecb_materializer meter
        ({atoms,types,terms,goals,bindings,documents,descriptors,...}:arena) =
    let
      val output_limit = case !test_length_output_limit of
          NONE => #output captured_identity_limits
        | SOME n => n
      val type_count = Vector.length types
      val term_count = table_length terms
      val node_count = type_count+term_count
      (* Scalar arrays share disjoint type/term slots. Publish a local ID
         before its epoch; interrupted writes cannot expose a fresh mark. *)
      val goal_count = Vector.length goals
      val binding_offset = goal_count
      val document_offset = binding_offset+Vector.length bindings
      val cache_count = document_offset+Vector.length documents
      (* The only retained pointer to these mutable work arrays is storage.
         Closing after row validation drops them before returning the fee. *)
      val storage = let
        val _ = cells meter node_count 8
        val marks = Array.array(node_count,0)
        val _ = cells meter node_count 8
        val ids = Array.array(node_count,0)
        val _ = cells meter cache_count 8
        val texts = Array.array(cache_count,"")
        val _ = cells meter cache_count 8
        val lengths = Array.array(cache_count,~1)
      in ref(SOME(marks,ids,texts,lengths)) end
      fun arrays () = case !storage of SOME values=>values | NONE=>
        raise CodecFailure (Internal "closed v2 materializer")
      fun marks () = #1(arrays())
      fun local_ids () = #2(arrays())
      fun texts () = #3(arrays())
      fun lengths () = #4(arrays())
      fun close () = Thread_Attributes.with_attributes
        Thread_Attributes.no_interrupts (fn _=>
          case !storage of NONE=>() | SOME _=>
            (storage:=NONE;release meter (128+16*node_count+16*cache_count)))
      val epoch = ref 0
      val planning_peak=ref 0
      val node_peak=ref 0
      fun atom i = Vector.sub (atoms,reference (Vector.length atoms) i)
      fun output_size amount = let
        val _ = (!test_length_event) ("size",IntInf.min(amount,
          IntInf.fromInt output_limit+1))
      in if amount >= 0 andalso amount <= IntInf.fromInt output_limit then
          IntInf.toInt amount
        else raise CodecFailure (Resource "v2 canonical output") end
      fun decimal n =
        ((!test_length_event) ("decimal",IntInf.fromInt n);
         step meter (); decimal_text n)
      fun frame_size n = IntInf.fromInt (decimal_width n+1) +
        IntInf.fromInt n
      fun sequence_size tag lengths = output_size
        (foldl (fn (n,total) => total+frame_size n)
          (frame_size (size tag)) lengths)
      fun sequence_checked tag fields = let
        val n = sequence_size tag (map size fields)
        val _ = output meter n
      in sequence tag fields end
      fun vector_map f values = let
        fun loop i acc = if i=Vector.length values then rev acc else
          let val value = f (Vector.sub(values,i))
          in loop (i+1) (value::acc) end
      in loop 0 [] end
      fun memo_length offset bound i make = let
        val j = offset+reference bound i
        val prior = Array.sub(lengths(),j)
      in if prior >= 0 then prior else let
        val value = make ()
        val _ = Array.update(lengths(),j,value)
      in value end end
      val virtual_marker = "\001"
      fun memo_text offset bound i make = let
        val j = offset+reference bound i
        val prior = Array.sub(texts(),j)
      in if size prior > 0 andalso prior<>virtual_marker then prior else let
        val value = make ()
        val _ = Array.update(texts(),j,value)
      in value end end
      (* Length-only traversal shares the renderer's local IDs and epochs.
         Keep its virtual metadata charges and decimal step positions, even
         though no definition, field, reversal or decimal string is built. *)
      fun unsigned_digits n = if n<10 then 1 else
        1+unsigned_digits (n div 10)
      fun length_frame n = IntInf.fromInt n+
        IntInf.fromInt(unsigned_digits n+1)
      (* Preserve the length walk's exact callback order. A render plan
         retains already-read immutable scalar fields, never another wire
         getter. Wire constructors are rebuilt only after their node fee,
         so they cannot extend an uncharged lifetime through child walks.
         At most128 bytes cover the largest scalar constructor,
         wrapper, ID pair and both list spines, below the fixed192-byte fee.
         Argument vectors stay owned by the arena. Header decimal strings
         retain their original hypothesis fee and callback positions. *)
      fun goal_walk collect i = let
        val _ = epoch := !epoch+1
        val generation = !epoch
        val _ = (!test_length_event)
          ("epoch",IntInf.fromInt generation)
        val next = ref 0
        val nodes = ref (length_frame (size "nodes"))
        val metadata = ref 0
        val pending = if collect then
          SOME(ref([] : (int * planned_node) list)) else NONE
        val hyp_texts = if collect then SOME(ref([] : string list))
          else NONE
        fun remember at make = case pending of NONE=>()
          | SOME values=>values := (at,make()) :: !values
        fun number n =
          ((!test_length_event) ("decimal",IntInf.fromInt n);
           step meter (); unsigned_digits n)
        fun atom_frame n = length_frame (size (atom n))
        fun number_frame n = length_frame (number n)
        fun hypothesis_frame n = let
          val width = number n
          val _ = case hyp_texts of NONE=>() | SOME values=>
            values := decimal_text n :: !values
        in length_frame width end
        fun reserve_fields count = let
          val amount = 192+96*count
          val _ = reserve meter amount
        in metadata := !metadata+amount end
        fun emit_reserved tag fields = let
          val size = output_size (length_frame (size tag)+fields)
          val id = !next
          val _ = if id < 4194304 then ()
            else raise CodecFailure (Resource "v2 local recipes")
          val _ = next := id+1
          val _ = nodes := !nodes+length_frame size
        in id end
        fun emit count tag fields =
          (reserve_fields count; emit_reserved tag (fields ()))
        fun marked offset bound j make = let
          val _ = step meter ()
          val at = offset+reference bound j
          val old = Array.sub(marks(),at)
        in if old=generation then Array.sub(local_ids(),at) else let
          val id = make ()
          val _ = Array.update(local_ids(),at,id)
          val _ = Array.update(marks(),at,generation)
        in id end end
        fun assigned offset bound j =
          Array.sub(local_ids(),offset+reference bound j)
        fun depth d = if d <= 4096 then () else
          raise CodecFailure (Resource "v2 recipe depth")
        fun typ d j = (depth d; marked 0 type_count j (fn () => let
          val node = Vector.sub(types,j)
          val id = case node of Var n =>
              emit 1 "v" (fn () => atom_frame n)
          | Oper (thy,name,args) => let
              val _ = reserve_fields (Vector.length args+2)
              val _ = Vector.app (fn child => ignore (typ (d+1) child)) args
              val thy_size = atom_frame thy
              val name_size = atom_frame name
              (* Every child has completed before any parent decimal step.
                 Borrow args again; do not revisit typ or build an ID list. *)
              val fields = Vector.foldl (fn (child,total) =>
                total+number_frame (assigned 0 type_count child))
                (thy_size+name_size) args
            in emit_reserved "t" fields end
          val _ = remember j (fn()=>PlannedType node)
        in id end))
        fun term d j = (depth d; marked type_count term_count j (fn () =>
          case table_sub(terms,j) of
              Free (name,t) => let
                val local_t = typ 0 t
                val id = emit 2 "F" (fn () => let
                  val name_size = atom_frame name
                  val type_size = number_frame local_t
                in name_size+type_size end)
                val _ = remember (type_count+j)
                  (fn()=>PlannedTerm(Free(name,t)))
              in id end
            | Bound (n,t) => let
                val local_t = typ 0 t
                val id = emit 2 "B" (fn () => let
                  val index_size = number_frame n
                  val type_size = number_frame local_t
                in index_size+type_size end)
                val _ = remember (type_count+j)
                  (fn()=>PlannedTerm(Bound(n,t)))
              in id end
            | Const (thy,name,t) => let
                val local_t = typ 0 t
                val id = emit 3 "C" (fn () => let
                  val thy_size = atom_frame thy
                  val name_size = atom_frame name
                  val type_size = number_frame local_t
                in thy_size+name_size+type_size end)
                val _ = remember (type_count+j)
                  (fn()=>PlannedTerm(Const(thy,name,t)))
              in id end
            | Apply (f,x) => let
                val local_f = term (d+1) f
                val local_x = term (d+1) x
                val id = emit 2 "A" (fn () => let
                  val fun_size = number_frame local_f
                  val arg_size = number_frame local_x
                in fun_size+arg_size end)
                val _ = remember (type_count+j)
                  (fn()=>PlannedTerm(Apply(f,x)))
              in id end
            | Abs (t,b) => let
                val local_t = typ 0 t
                val local_b = term (d+1) b
                val id = emit 2 "L" (fn () => let
                  val type_size = number_frame local_t
                  val body_size = number_frame local_b
                in type_size+body_size end)
                val _ = remember (type_count+j)
                  (fn()=>PlannedTerm(Abs(t,b)))
              in id end))
        val {hypotheses,conclusion} = Vector.sub(goals,i)
        val hyp_count = Vector.length hypotheses
        val _ = cells meter hyp_count 96
        val _ = Vector.app (fn goal => ignore (term 0 goal)) hypotheses
        val conclusion = term 0 conclusion
        val ordered = case pending of NONE=>[] | SOME values=>rev(!values)
        val nodes_size = output_size (!nodes)
        val hyp_total = Vector.foldl (fn (goal,total) =>
          total+hypothesis_frame (assigned type_count term_count goal))
          (length_frame (size "hyp")) hypotheses
        val hypothesis_texts = case hyp_texts of NONE=>[]
          | SOME values=>rev(!values)
        val hyp_size = output_size hyp_total
        val conclusion_size = number conclusion
        val conclusion_text = if collect then decimal_text conclusion else ""
        val goal_length = output_size (length_frame (size "goal-dag")+
          length_frame nodes_size+length_frame hyp_size+
          length_frame conclusion_size)
      in {length=goal_length,ordered=ordered,nodes_size=nodes_size,
          hyp_size=hyp_size,hypothesis_texts=hypothesis_texts,
          conclusion_text=conclusion_text,generation=generation,
          metadata= !metadata+32+96*hyp_count,node_count= !next} end
      fun finish_goal metadata count =
        (planning_peak := Int.max(!planning_peak,metadata);
         node_peak := Int.max(!node_peak,count);
         release meter metadata)
      fun goal_length i = let
        val {length,metadata,node_count,...} = goal_walk false i
        val _ = finish_goal metadata node_count
      in length end
      fun goal_plan render i = let
        val {length=goal_length,ordered,nodes_size,hyp_size,
             hypothesis_texts,conclusion_text=conclusion,generation,
             metadata,node_count} = goal_walk true i
        fun assigned offset bound j =
          Array.sub(local_ids(),offset+reference bound j)
        fun type_id j = assigned 0 type_count j
        fun term_id j = assigned type_count term_count j
        fun number_size n = frame_size (decimal_width n)
        fun atom_size n = frame_size (size(atom n))
        fun planned tag fields = IntInf.toInt(frame_size(size tag)+fields)
        val node_bytes = ref(frame_size(size "nodes"))
        val emitted = ref 0
        (* Scalar payloads are private to this one walk. The local-ID map
           remains live and no later traversal starts before emission ends. *)
        fun with_node use (at,payload) = let
          val _ = if Array.sub(marks(),at)=generation andalso
            Array.sub(local_ids(),at)= !emitted then () else
              raise CodecFailure (Internal "v2 goal plan epoch")
          val _ = emitted := !emitted+1
        in case payload of
            PlannedType (Var n) =>
              use "v" (planned "v" (atom_size n)) [atom n]
          | PlannedType (Oper(thy,name,args)) => let
              val expected = Vector.foldl (fn(child,total)=>
                total+number_size(type_id child))
                (atom_size thy+atom_size name) args
              val thy_text = atom thy
              val name_text = atom name
              val values = vector_map (decimal o type_id) args
            in use "t" (planned "t" expected)
              (thy_text::name_text::values) end
          | PlannedTerm (Free(name,t)) => let
              val t = type_id t
              val expected = planned "F" (atom_size name+number_size t)
              val name_text = atom name
              val type_text = decimal t
            in use "F" expected [name_text,type_text] end
          | PlannedTerm (Bound(n,t)) => let
              val t = type_id t
              val expected = planned "B" (number_size n+number_size t)
              val index_text = decimal n
              val type_text = decimal t
            in use "B" expected [index_text,type_text] end
          | PlannedTerm (Const(thy,name,t)) => let
              val t = type_id t
              val expected = planned "C"
                (atom_size thy+atom_size name+number_size t)
              val thy_text = atom thy
              val name_text = atom name
              val type_text = decimal t
            in use "C" expected [thy_text,name_text,type_text] end
          | PlannedTerm (Apply(f,x)) => let
              val f = term_id f
              val x = term_id x
              val expected = planned "A" (number_size f+number_size x)
              val fun_text = decimal f
              val arg_text = decimal x
            in use "A" expected [fun_text,arg_text] end
          | PlannedTerm (Abs(t,b)) => let
              val t = type_id t
              val b = term_id b
              val expected = planned "L" (number_size t+number_size b)
              val type_text = decimal t
              val body_text = decimal b
            in use "L" expected [type_text,body_text] end
        end
        fun checked_node tag values expected = let
          val actual = sequence_size tag (map size values)
          val _ = output meter actual
          val _ = if actual=expected then () else
            raise CodecFailure (Internal "v2 goal node size")
          val _ = node_bytes := !node_bytes+frame_size actual
        in actual end
        fun validate () = let
          fun node tag expected values =
            ignore(checked_node tag values expected)
          val _ = List.app (with_node node) ordered
          val actual_nodes = output_size (!node_bytes)
          val _ = output meter actual_nodes
          val _ = if actual_nodes=nodes_size then () else
            raise CodecFailure (Internal "v2 goal nodes size")
          val actual_hyp = sequence_size "hyp" (map size hypothesis_texts)
          val _ = output meter actual_hyp
          val _ = if actual_hyp=hyp_size then () else
            raise CodecFailure (Internal "v2 goal hyp size")
          val actual_goal = sequence_size "goal-dag"
            [actual_nodes,actual_hyp,size conclusion]
          val _ = output meter actual_goal
        in if actual_goal=goal_length then () else
          raise CodecFailure (Internal "v2 goal total size") end
        val value = if not render then (validate();NONE) else SOME (let
          val buffer = CharArray.array(goal_length,#"\000")
          val position = ref 0
          fun literal text = let
            val count = size text
            val _ = if count <= goal_length- !position then () else
              raise CodecFailure (Internal "v2 goal write bounds")
            val _ = CharArray.copyVec
              {src=text,dst=buffer,di= !position}
          in position := !position+count end
          fun prefix count = if count>=0 andalso count<256 then
              literal(Vector.sub(decimal_frame_table,count))
            else (literal (decimal_text count); literal ":")
          fun framed text = (prefix (size text); literal text)
          fun at expected = if !position=expected then () else
            raise CodecFailure (Internal "v2 goal write size")
          val _ = framed "goal-dag"
          val _ = prefix nodes_size
          val nodes_end = !position+nodes_size
          val _ = framed "nodes"
          fun node tag expected values = let
            val actual = checked_node tag values expected
            val _ = prefix actual
            val finish = !position+actual
            val _ = framed tag
            val _ = List.app framed values
          in at finish end
          val _ = List.app (with_node node) ordered
          val actual_nodes = output_size (!node_bytes)
          val _ = output meter actual_nodes
          val _ = if actual_nodes=nodes_size then at nodes_end else
            raise CodecFailure (Internal "v2 goal nodes size")
          val actual_hyp = sequence_size "hyp" (map size hypothesis_texts)
          val _ = output meter actual_hyp
          val _ = if actual_hyp=hyp_size then () else
            raise CodecFailure (Internal "v2 goal hyp size")
          val _ = prefix actual_hyp
          val hyp_end = !position+actual_hyp
          val _ = framed "hyp"
          val _ = List.app framed hypothesis_texts
          val _ = at hyp_end
          val actual_goal = sequence_size "goal-dag"
            [actual_nodes,actual_hyp,size conclusion]
          val _ = output meter actual_goal
          val _ = if actual_goal=goal_length then () else
            raise CodecFailure (Internal "v2 goal total size")
          val _ = framed conclusion
          val _ = at goal_length
        in CharArray.vector buffer end)
        val _ = finish_goal metadata node_count
      in {length=goal_length,text=value} end
      fun goal_size i = memo_length 0 goal_count i
        (fn () => goal_length i)
      fun goal_text i = memo_text 0 goal_count i (fn () => let
        val expected = goal_size i
        val {length,text} = goal_plan true i
        val _ = if expected=length then () else
          raise CodecFailure (Internal "v2 goal size")
      in valOf text end)
      fun memo_validation offset bound i make = let
        val j=offset+reference bound i
      in if size(Array.sub(texts(),j))>0 then () else
        (make();Array.update(texts(),j,virtual_marker)) end
      fun validate_goal i = memo_validation 0 goal_count i (fn()=>let
        val expected=goal_size i
        val {length,...}=goal_plan false i
      in if expected=length then () else
        raise CodecFailure (Internal "v2 goal size") end)
      (* Borrow the materializer's epoch marks instead of retaining another
         global visited array or a list of nodes for every goal. *)
      fun graph_nodes all_nodes i = let
        val _ = reference (Vector.length goals) i
        val _ = epoch := !epoch+1
        val generation = !epoch
        val _ = (!test_length_event)
          ("epoch",IntInf.fromInt generation)
        val pending = ref ([]:int list)
        val charged = ref 0
        fun visit offset bound d j children = let
          val _ = step meter ()
          val _ = if d <= 4096 then () else
            raise CodecFailure (Resource "recipe depth")
          val at = offset+reference bound j
          val old = Array.sub(marks(),at)
        in if old=generation then () else
          (children ();
           if all_nodes orelse at<type_count then
             (reserve meter 64; charged := !charged+64;
              pending := (offset+j):: !pending) else ();
           Array.update(local_ids(),at,0);
           Array.update(marks(),at,generation)) end
        fun typ d j = visit 0 type_count d j (fn () =>
          case Vector.sub(types,j) of Var _ => ()
          | Oper (_,_,args) => Vector.app (typ (d+1)) args)
        fun term d j = visit type_count term_count d j (fn () =>
          case table_sub(terms,j) of Free (_,t) => typ (d+1) t
          | Bound (_,t) => typ (d+1) t | Const (_,_,t) => typ (d+1) t
          | Apply (f,x) => (term (d+1) f; term (d+1) x)
          | Abs (t,b) => (typ (d+1) t; term (d+1) b))
        val result = Exn.capture (fn () => let
          val {hypotheses,conclusion} = Vector.sub(goals,i)
          val _ = Vector.app (term 0) hypotheses
          val _ = term 0 conclusion
        in rev (!pending) end) ()
      in case result of Exn.Res value => value | Exn.Exn error =>
        (release meter (!charged); Exn.reraise error) end
      fun release_nodes nodes = release meter (64*length nodes)
      fun descriptor i = Vector.sub
        (descriptors,reference (Vector.length descriptors) i)
      fun binding_size i =
        memo_length binding_offset (Vector.length bindings) i (fn () => let
        val {descriptor=d,name,goal} = Vector.sub(bindings,i)
        val {compatibility,...} = descriptor d
      in sequence_size "saved-premise"
        [size (atom compatibility),size (atom name),goal_size goal] end)
      fun refs_map f values = rev
        (refs_foldl meter (fn (value,acc) => f value::acc) [] values)
      fun document_size i =
        memo_length document_offset (Vector.length documents) i (fn () => let
        val {descriptor=d,subject,raw,...} = Vector.sub(documents,i)
        val {compatibility,schema,...} = descriptor d
        val subject_size = case subject of
            Anonymous g => sequence_size "anonymous" [goal_size g]
          | Saved b => sequence_size "saved" [binding_size b]
        val features_size = sequence_size "features"
          (refs_map (size o atom) raw)
      in sequence_size "document" [size (atom compatibility),
        size (atom schema),subject_size,features_size] end)
      fun binding_text i =
        memo_text binding_offset (Vector.length bindings) i (fn () => let
        val {descriptor=d,name,goal} = Vector.sub(bindings,i)
        val {compatibility,...} = descriptor d
        val statement = goal_text goal
      in sequence_checked "saved-premise"
        [atom compatibility,atom name,statement] end)
      fun document_text i =
        memo_text document_offset (Vector.length documents) i (fn () => let
        val {descriptor=d,subject,raw,...} = Vector.sub(documents,i)
        val {compatibility,schema,...} = descriptor d
        val subject = case subject of
            Anonymous g => sequence_checked "anonymous" [goal_text g]
          | Saved b => sequence_checked "saved" [binding_text b]
        val features = sequence_checked "features" (refs_map atom raw)
      in sequence_checked "document"
        [atom compatibility,atom schema,subject,features] end)
      fun validate_binding i = memo_validation binding_offset
        (Vector.length bindings) i (fn()=>let
          val {descriptor=d,name,goal}=Vector.sub(bindings,i)
          val {compatibility,...}=descriptor d
          val _=validate_goal goal
          val n=sequence_size "saved-premise"
            [size(atom compatibility),size(atom name),goal_size goal]
        in output meter n end)
      fun validate_document i = memo_validation document_offset
        (Vector.length documents) i (fn()=>let
          val {descriptor=d,subject,raw,...}=Vector.sub(documents,i)
          val {compatibility,schema,...}=descriptor d
          val subject_size=case subject of Anonymous g=>
              (validate_goal g;sequence_size "anonymous" [goal_size g])
            | Saved b=>
              (validate_binding b;sequence_size "saved" [binding_size b])
          val _=output meter subject_size
          val feature_size=sequence_size "features" (refs_map (size o atom) raw)
          val _=output meter feature_size
          val n=sequence_size "document" [size(atom compatibility),
            size(atom schema),subject_size,feature_size]
        in output meter n end)
    in {goal=goal_text,binding=binding_text,document=document_text,
        goal_size=goal_size,binding_size=binding_size,
        document_size=document_size,collect_nodes=fn selected=>fn all=>fn i=>if selected then raise Fail "oracle live symbols" else let val get=(graph_nodes) val ids=get all i in(ids,64*length ids)end,validate_goal=validate_goal,
        validate_binding=validate_binding,validate_document=validate_document,
        close=close,storage_fee=128+16*node_count+16*cache_count,
        planning_peak=fn()=> !planning_peak,
        node_peak=fn()=> !node_peak}:materialized end
    fun vector_list values = Vector.foldr op:: [] values
    fun vector_list values = Vector.foldr op:: [] values
    val test_layout_use_old=ref false
    val test_layout_old_calls=ref 0
    val test_layout_current_calls=ref 0
    fun test_old_check_layout meter
        ({atoms,types,terms,goals,bindings,documents,descriptors,rows}:arena) =
    let
      val keys = arena_keys meter (fn i => Vector.sub(descriptors,i))
      fun unique_view values (hash,equal) reason = let
        (* Only already-processed entries are authoritative for duplicate
           lookup. A suffix scan must never see this entry or future rows. *)
        val processed = ref 0
        val index = new_exact_index meter hash equal
          (fn i => table_sub(values,i)) (fn () => !processed)
        val _ = table_appi (fn (i,value) =>
          (case #find index value of SOME _ => raise Fail reason
           | NONE => (processed := i+1; #remember index i))) values
        val _ = #close index ()
      in () end
      fun unique values = unique_view (owned_table values)
      val _ = unique descriptors (#descriptors keys)
        "v2 duplicate table value"
      val _ = unique types (#types keys) "v2 duplicate table value"
      val _ = unique_view terms (#terms keys) "v2 duplicate table value"
      val _ = unique goals (#goals keys) "v2 duplicate table value"
      val _ = unique bindings (#bindings keys) "v2 duplicate table value"
      val _ = unique documents (#documents keys) "v2 duplicate document"
      val _ = cells meter (Vector.length types+table_length terms) 8
      val type_heights = Array.array (Vector.length types,0)
      val term_heights = Array.array (table_length terms,0)
      fun maximum values lookup = Vector.foldl
        (fn (i,n) => Int.max(n,lookup i)) 0 values
      val _ = Vector.appi (fn (i,value) => let
        val height = case value of Var _ => 1
          | Oper (_,_,args) => 1+maximum args
              (fn j => Array.sub(type_heights,j))
        val _ = if height <= 4096 then () else
          raise CodecFailure (Resource "type depth")
      in Array.update(type_heights,i,height) end) types
      fun th i = Array.sub(type_heights,i)
      fun mh i = Array.sub(term_heights,i)
      val _ = table_appi (fn (i,value) => let
        val height = 1+(case value of Free (_,t) => th t
          | Bound (_,t) => th t | Const (_,_,t) => th t
          | Apply (f,x) => Int.max(mh f,mh x)
          | Abs (t,b) => Int.max(th t,mh b))
        val _ = if height <= 4097 then () else
          raise CodecFailure (Resource "recipe depth")
      in Array.update(term_heights,i,height) end) terms
      val _ = release meter
        (32+8*(Vector.length types+table_length terms))
      (* Atom order is lexical; every other table is first-use postorder.
         Shared nodes are visited once, with depth bounded above beforehand. *)
      fun flags n = (cells meter n 8; Array.array(n,false))
      val ua=flags (Vector.length atoms)
      val ud=flags (Vector.length descriptors)
      val ut=flags (Vector.length types)
      val um=flags (table_length terms)
      val ug=flags (Vector.length goals)
      val ub=flags (Vector.length bindings)
      val uk=flags (Vector.length documents)
      val nd=ref 0 and nt=ref 0 and nm=ref 0
      val ng=ref 0 and nb=ref 0 and nk=ref 0
      fun atom i = Array.update(ua,i,true)
      fun first seen next i children =
        (test_layout_old_calls:= !test_layout_old_calls+1;
step meter (); if Array.sub(seen,i) then () else
          (children ();
           if i= !next then () else raise Fail "v2 table order";
           next := !next+1; Array.update(seen,i,true)))
      fun descriptor i = first ud nd i (fn () => let
        val {compatibility,schema,witness} = Vector.sub(descriptors,i)
      in atom compatibility; atom schema; Option.app atom witness end)
      fun typ i = first ut nt i (fn () => case Vector.sub(types,i) of
          Var n => atom n
        | Oper (thy,name,args) =>
            (atom thy; atom name; Vector.app typ args))
      fun term i = first um nm i (fn () => case table_sub(terms,i) of
          Free (n,t) => (atom n; typ t) | Bound (_,t) => typ t
        | Const (thy,n,t) => (atom thy; atom n; typ t)
        | Apply (f,x) => (term f; term x) | Abs (t,b) => (typ t; term b))
      fun goal i = first ug ng i (fn () => let
        val {hypotheses,conclusion} = Vector.sub(goals,i)
      in Vector.app term hypotheses; term conclusion end)
      fun binding current i = let
        val {descriptor=d,name,goal=g} = Vector.sub(bindings,i)
        val {compatibility=c,...} = Vector.sub(descriptors,d)
        val {compatibility=expected,...} = Vector.sub(descriptors,current)
        val _ = if c=expected then () else raise Fail "v2 binding context"
      in first ub nb i (fn () =>
        (if d=current then () else raise Fail "v2 binding descriptor";
         atom name; goal g)) end
      fun document i = first uk nk i (fn () => let
        val {descriptor=d,subject,raw,...} = Vector.sub(documents,i)
      in descriptor d;
         (case subject of Anonymous g => goal g | Saved b => binding d b);
         refs_app meter atom raw end)
      val _ = Vector.app (fn {document=d,premises,origins,...}:row => let
        val {descriptor=current,...} = Vector.sub(documents,d)
      in document d; Vector.app (binding current) premises;
         Vector.app atom origins end) rows
      val _ = if List.all (fn used => Array.all (fn x => x) used)
        [ua,ud,ut,um,ug,ub,uk] then () else raise Fail "v2 unused table value"
      val _ = release meter (7*32+8*(Vector.length atoms+
        Vector.length descriptors+Vector.length types+table_length terms+
        Vector.length goals+Vector.length bindings+Vector.length documents))
    in () end
    fun finish_layout_node seen next i =
      (if i= !next then () else raise Fail "v2 table order";
       next := !next+1; Array.update(seen,i,true))
    fun check_layout meter
        ({atoms,types,terms,goals,bindings,documents,descriptors,rows}:arena) =
    let
      val keys = arena_keys meter (fn i => Vector.sub(descriptors,i))
      fun unique_view values (hash,equal) reason = let
        (* Only already-processed entries are authoritative for duplicate
           lookup. A suffix scan must never see this entry or future rows. *)
        val processed = ref 0
        val index = new_exact_index meter hash equal
          (fn i => table_sub(values,i)) (fn () => !processed)
        val _ = table_appi (fn (i,value) =>
          (case #find index value of SOME _ => raise Fail reason
           | NONE => (processed := i+1; #remember index i))) values
        val _ = #close index ()
      in () end
      fun unique values = unique_view (owned_table values)
      val _ = unique descriptors (#descriptors keys)
        "v2 duplicate table value"
      val _ = unique types (#types keys) "v2 duplicate table value"
      val _ = unique_view terms (#terms keys) "v2 duplicate table value"
      val _ = unique goals (#goals keys) "v2 duplicate table value"
      val _ = unique bindings (#bindings keys) "v2 duplicate table value"
      val _ = unique documents (#documents keys) "v2 duplicate document"
      val _ = cells meter (Vector.length types+table_length terms) 8
      val type_heights = Array.array (Vector.length types,0)
      val term_heights = Array.array (table_length terms,0)
      fun maximum values lookup = Vector.foldl
        (fn (i,n) => Int.max(n,lookup i)) 0 values
      val _ = Vector.appi (fn (i,value) => let
        val height = case value of Var _ => 1
          | Oper (_,_,args) => 1+maximum args
              (fn j => Array.sub(type_heights,j))
        val _ = if height <= 4096 then () else
          raise CodecFailure (Resource "type depth")
      in Array.update(type_heights,i,height) end) types
      fun th i = Array.sub(type_heights,i)
      fun mh i = Array.sub(term_heights,i)
      val _ = table_appi (fn (i,value) => let
        val height = 1+(case value of Free (_,t) => th t
          | Bound (_,t) => th t | Const (_,_,t) => th t
          | Apply (f,x) => Int.max(mh f,mh x)
          | Abs (t,b) => Int.max(th t,mh b))
        val _ = if height <= 4097 then () else
          raise CodecFailure (Resource "recipe depth")
      in Array.update(term_heights,i,height) end) terms
      val _ = release meter
        (32+8*(Vector.length types+table_length terms))
      (* Atom order is lexical; every other table is first-use postorder.
         Shared nodes are visited once, with depth bounded above beforehand. *)
      fun flags n = (cells meter n 8; Array.array(n,false))
      val ua=flags (Vector.length atoms)
      val ud=flags (Vector.length descriptors)
      val ut=flags (Vector.length types)
      val um=flags (table_length terms)
      val ug=flags (Vector.length goals)
      val ub=flags (Vector.length bindings)
      val uk=flags (Vector.length documents)
      val nd=ref 0 and nt=ref 0 and nm=ref 0
      val ng=ref 0 and nb=ref 0 and nk=ref 0
      fun atom i = Array.update(ua,i,true)
      fun first seen i =
        (test_layout_current_calls:= !test_layout_current_calls+1;
         step meter (); not(Array.sub(seen,i)))
      fun descriptor i = if not(first ud i) then () else let
        val {compatibility,schema,witness} = Vector.sub(descriptors,i)
      in atom compatibility; atom schema; Option.app atom witness;
         finish_layout_node ud nd i end
      fun typ i = if not(first ut i) then () else
        ((case Vector.sub(types,i) of Var n => atom n
          | Oper (thy,name,args) =>
              (atom thy; atom name; Vector.app typ args));
         finish_layout_node ut nt i)
      fun term i = if not(first um i) then () else
        ((case table_sub(terms,i) of
            Free (n,t) => (atom n; typ t) | Bound (_,t) => typ t
          | Const (thy,n,t) => (atom thy; atom n; typ t)
          | Apply (f,x) => (term f; term x) | Abs (t,b) => (typ t; term b));
         finish_layout_node um nm i)
      fun goal i = if not(first ug i) then () else let
        val {hypotheses,conclusion} = Vector.sub(goals,i)
      in Vector.app term hypotheses; term conclusion;
         finish_layout_node ug ng i end
      fun binding current i = let
        val {descriptor=d,name,goal=g} = Vector.sub(bindings,i)
        val {compatibility=c,...} = Vector.sub(descriptors,d)
        val {compatibility=expected,...} = Vector.sub(descriptors,current)
        val _ = if c=expected then () else raise Fail "v2 binding context"
      in if not(first ub i) then () else
        (if d=current then () else raise Fail "v2 binding descriptor";
         atom name; goal g; finish_layout_node ub nb i) end
      fun document i = if not(first uk i) then () else let
        val {descriptor=d,subject,raw,...} = Vector.sub(documents,i)
      in descriptor d;
         (case subject of Anonymous g => goal g | Saved b => binding d b);
         refs_app meter atom raw; finish_layout_node uk nk i end
      val _ = Vector.app (fn {document=d,premises,origins,...}:row => let
        val {descriptor=current,...} = Vector.sub(documents,d)
      in document d; Vector.app (binding current) premises;
         Vector.app atom origins end) rows
      val _ = if List.all (fn used => Array.all (fn x => x) used)
        [ua,ud,ut,um,ug,ub,uk] then () else raise Fail "v2 unused table value"
      val _ = release meter (7*32+8*(Vector.length atoms+
        Vector.length descriptors+Vector.length types+table_length terms+
        Vector.length goals+Vector.length bindings+Vector.length documents))
    in () end
    val test_current_check_layout=check_layout
    fun check_layout meter arena=if !test_layout_use_old then
      test_old_check_layout meter arena
      else test_current_check_layout meter arena
    (* The legacy string table contains controls/origins, saved identities and
       document keys, not standalone goal strings. Binding/document grammar
       tags are disjoint and their checked structured tables are injective.
       Only arbitrary control atoms can equal a value from another category. *)
    fun test_original_logical_size_by meter
        ({atoms,descriptors,documents,bindings,rows,...}:arena)
        key_length compare_key validate_key = let
      val _ = cells meter (Vector.length atoms) 8
      val controls = Array.array (Vector.length atoms,false)
      fun control i = Array.update(controls,i,true)
      val _ = Vector.app (fn {compatibility,schema,witness}:descriptor =>
        (control compatibility; control schema; Option.app control witness))
        descriptors
      val _ = Vector.app (fn {origins,...}:row =>
        Vector.app control origins) rows
      fun find key = let
        fun search a b = if a=b then NONE else let
          val _ = step meter ()
          val middle = a+(b-a) div 2
        in case compare_key (key,Vector.sub(atoms,middle)) of
            EQUAL => SOME middle | LESS => search a middle
          | GREATER => search (middle+1) b end
      in search 0 (Vector.length atoms) end
      val strings = ref 0 and string_bytes = ref (4:IntInf.int)
      fun add n = (strings := !strings+1;
        string_bytes := !string_bytes+4+IntInf.fromInt n)
      val _ = Vector.appi (fn (i,text) =>
        if Array.sub(controls,i) then add(size text) else ()) atoms
      fun structured key = (validate_key key;case find key of
          SOME i => if Array.sub(controls,i) then () else add(key_length key)
        | NONE => add(key_length key))
      val _ = Vector.appi (fn (i,_) => structured (false,i)) bindings
      val _ = Vector.appi (fn (i,_) => structured (true,i)) documents
      val _ = if !strings <= 4194304 then () else
        raise CodecFailure (Resource "count")
      val descriptor_bytes = Vector.foldl
        (fn ({witness,...}:descriptor,n) => n+16+
          (if Option.isSome witness then 4 else 0)) (4:IntInf.int) descriptors
      fun row_size ({document=d,premises,origins,...}:row,n) = let
        val {subject,features,...} = Vector.sub(documents,d)
        val feature_bytes = Vector.foldl (fn (f,n) =>
          n+4+IntInf.fromInt(decimal_width f)) (0:IntInf.int) features
      in n+36+(case subject of Anonymous _ => 0 | Saved _ => 4)+feature_bytes+
        4*IntInf.fromInt(Vector.length premises+Vector.length origins) end
      val row_bytes = Vector.foldl row_size (4:IntInf.int) rows
      val size = 20+ !string_bytes+descriptor_bytes+row_bytes
      val _ = release meter (32+8*Vector.length atoms)
    in if size <= IntInf.fromInt limit then IntInf.toInt size
       else raise CodecFailure (Resource "wire") end
    val test_logical_controls_old=ref false
    fun logical_size_by_mode compact meter
        ({atoms,descriptors,documents,bindings,rows,...}:arena)
        key_length compare_key validate_key = let
      val _ = cells meter (Vector.length atoms) 8
      val controls = Array.array (Vector.length atoms,0)
      fun control i = Array.update(controls,i,1)
      val _ = Vector.app (fn {compatibility,schema,witness}:descriptor =>
        (control compatibility; control schema; Option.app control witness))
        descriptors
      val _ = Vector.app (fn {origins,...}:row =>
        Vector.app control origins) rows
      fun standard_hooks () =
        (PolyML.pointerEq (!codec_compare_bytes,spend_scan) andalso
         PolyML.pointerEq (!codec_compare_steps,spend_comparison)) orelse
        (PolyML.pointerEq (!codec_compare_bytes,codec_compare_bytes_noop)
         andalso PolyML.pointerEq
           (!codec_compare_steps,codec_compare_steps_noop))
      fun find fast count key = let
        fun search a b = if a=b then NONE else let
          val _ = step meter ()
          val middle = a+(b-a) div 2
        in case compare_key (key,Vector.sub(atoms,
            if fast then Array.sub(controls,middle) else middle)) of
            EQUAL => SOME middle | LESS => search a middle
          | GREATER => search (middle+1) b end
      in search 0 count end
      val strings = ref 0 and string_bytes = ref (4:IntInf.int)
      fun add n = (strings := !strings+1;
        string_bytes := !string_bytes+4+IntInf.fromInt n)
      (* The write prefix never passes the current atom, so unread marks
         survive. Reuse the existing string counter and charged array. *)
      val _ = Vector.appi (fn (i,text) =>
        if Array.sub(controls,i)=1 then
          (if compact then Array.update(controls,!strings,i) else ();
           add(size text)) else ()) atoms
      val control_count= !strings
      fun member i = if not compact then Array.sub(controls,i)=1 else let
        fun search a b = if a=b then false else let
          val middle=a+(b-a) div 2
          val saved=Array.sub(controls,middle)
        in if i=saved then true else if i<saved then search a middle
           else search (middle+1) b end
      in search 0 control_count end
      fun structured key = let
        val _=validate_key key
        (* Validation may change an observer. Decide only after it returns;
           custom comparisons retain the original all-atom search and its
           cache/debit transcript, even after earlier compact searches. *)
        val fast=compact andalso standard_hooks()
        val found=if fast then
            find true control_count key
          else find false (Vector.length atoms) key
      in case found of SOME i=>
          if fast orelse member i then () else add(key_length key)
        | NONE=>add(key_length key) end
      val _ = Vector.appi (fn (i,_) => structured (false,i)) bindings
      val _ = Vector.appi (fn (i,_) => structured (true,i)) documents
      val _ = if !strings <= 4194304 then () else
        raise CodecFailure (Resource "count")
      val descriptor_bytes = Vector.foldl
        (fn ({witness,...}:descriptor,n) => n+16+
          (if Option.isSome witness then 4 else 0)) (4:IntInf.int) descriptors
      fun row_size ({document=d,premises,origins,...}:row,n) = let
        val {subject,features,...} = Vector.sub(documents,d)
        val feature_bytes = Vector.foldl (fn (f,n) =>
          n+4+IntInf.fromInt(decimal_width f)) (0:IntInf.int) features
      in n+36+(case subject of Anonymous _ => 0 | Saved _ => 4)+feature_bytes+
        4*IntInf.fromInt(Vector.length premises+Vector.length origins) end
      val row_bytes = Vector.foldl row_size (4:IntInf.int) rows
      val size = 20+ !string_bytes+descriptor_bytes+row_bytes
      val _ = release meter (32+8*Vector.length atoms)
    in if size <= IntInf.fromInt limit then IntInf.toInt size
       else raise CodecFailure (Resource "wire") end
    (* Generic callers may supply arbitrary comparison functions. Only the
       private packed-key caller opts into the standard-hook specialization. *)
    fun logical_size_by meter arena key_length compare_key validate_key =
      logical_size_by_mode false meter arena key_length compare_key validate_key
    fun logical_size meter arena ({binding,document,...}:materialized) = let
      fun value (false,i)=binding i | value (true,i)=document i
    in logical_size_by meter arena (size o value)
      (fn(key,text)=>((!test_identity_probe) "compare";
        codec_string_compare(value key,text)))
      (fn key=>let
        val _=(!test_identity_probe) "emit"
        val _=if !test_identity_fill_output then
          (case meter of Meter {output,...}=>output:=2147483647) else ()
        val _=ignore(value key)
        val _=(!test_identity_probe) "emitted"
      in () end) end
    (* This pass computes the retained admission bytes from lengths and exact
       structured IDs before constructing any complete compatibility key. *)
    fun payload_preflight meter
        ({atoms,documents,bindings,rows,...}:arena)
        ({binding_size,document_size,...}:materialized) = let
      val _ = cells meter (Vector.length bindings+Vector.length documents) 8
      val seen_bindings = Array.array(Vector.length bindings,false)
      val seen_documents = Array.array(Vector.length documents,false)
      val key_charge = ref 4096
      val _ = reserve meter 4096
      val (proof,_) = new_key_index (step meter)
        (numeric_key_hash (step meter)) (#observations limits) scratch_limit
      fun framed n = IntInf.fromInt(decimal_width n+1)+IntInf.fromInt n
      fun check maximum n = if n <= IntInf.fromInt maximum then () else
        raise CodecFailure (Resource "semantic state")
      val payload = ref (0:IntInf.int)
      val incidences = ref (0:IntInf.int)
      fun row ({document=d,premises,origins,bytes,incidences=n,...}:row) = let
        val amount = 128+32*(Vector.length premises+1)
        val _ = reserve meter amount
        val _ = key_charge := !key_charge+amount
        val (_,added) = proof (d::vector_list premises) (fn () => ())
        val _ = if added then () else raise Fail "v2 duplicate proof"
        val {raw,...} = Vector.sub(documents,d)
        val expected = refs_length raw*Vector.length premises
        val _ = if n=expected then () else raise Fail "incidences"
        val _ = check (#incidences limits) (IntInf.fromInt n)
        val _ = incidences := !incidences+IntInf.fromInt n
        val _ = check (#total_incidences limits) (!incidences)
        val origin_bytes = Vector.foldl (fn (i,total) =>
          total+framed (size (Vector.sub(atoms,i)))) (0:IntInf.int) origins
        fun premise (i,total) = if Array.sub(seen_bindings,i) then total else
          (Array.update(seen_bindings,i,true); total+framed(binding_size i))
        val premise_bytes = Vector.foldl premise (0:IntInf.int) premises
        val doc_bytes = if Array.sub(seen_documents,d) then 0 else
          (Array.update(seen_documents,d,true);
           IntInf.fromInt(document_size d))
        val _ = payload := !payload+IntInf.fromInt bytes+
          origin_bytes+premise_bytes+doc_bytes
        val _ = check (#payload_bytes limits) (!payload)
      in () end
      val _ = Vector.app row rows
      val _ = release meter (!key_charge+32+
        8*(Vector.length bindings+Vector.length documents))
    in IntInf.toInt (!payload) end
    (* Checked layout proves both categories unique, used and disjoint.
       Their framed lengths are a necessary subset of every equivalent V1
       string table, including when arbitrary controls equal these keys.
       Every used goal occurs in a used binding or anonymous document; thus
       the sum of unique goal lengths is also at most this source bound.
       Nested renderer pieces are slices of those goal encodings. They keep
       the existing expanded-byte charges before their actual allocation. *)
    fun source_preflight meter ({bindings,documents,...}:arena)
        ({binding_size,document_size,...}:materialized) = let
      val amount = ref (0:IntInf.int)
      fun add n = amount := !amount+4+IntInf.fromInt n
      val _ = Vector.appi (fn (i,_) => add(binding_size i)) bindings
      val _ = Vector.appi (fn (i,_) => add(document_size i)) documents
      val characters= !amount-4*IntInf.fromInt
        (Vector.length bindings+Vector.length documents)
    in claim_source meter (!amount); characters end
    (* Control identities have their own legacy count/byte bounds. Compute
       exact framing lengths before allocating any concatenated control key. *)
    fun control_preflight meter ({atoms,descriptors,...}:arena) = let
      fun compare ((a,b),(c,d)) = case Int.compare(a,c) of
          EQUAL => Int.compare(b,d) | order => order
      val seen = ref (dempty compare)
      val bytes = ref (0:IntInf.int)
      val count = ref 0
      fun text i = if i= ~1 then "" else Vector.sub(atoms,i)
      fun normalized i = if Vector.sub(atoms,i)="" then ~1 else i
      fun framed s = IntInf.fromInt(size s+decimal_width(size s)+1)
      fun add (a,b) = let
        val key = (if a= ~1 then a else normalized a,
          if b= ~1 then b else normalized b)
        val _ = step meter ()
      in if dmem key (!seen) then () else let
        val amount = framed "control"+framed(text (#1 key))+
          framed(text (#2 key))
        val _ = if !count<8192 andalso amount<=16777216- !bytes then ()
          else raise CodecFailure (Resource "control")
        val _ = reserve meter 128
        val _ = count := !count+1
        val _ = bytes := !bytes+amount
      in seen := dadd key () (!seen) end end
      val _ = reserve meter 32
      val _ = Vector.app (fn {compatibility,schema,witness}:descriptor =>
        (add(compatibility,schema);
         case witness of NONE => () | SOME i => add(i,~1))) descriptors
      val _ = release meter (32+128* !count)
    in () end
    fun checked_text_charge ({bindings,documents,...}:arena) =
      32+8*(Vector.length bindings+Vector.length documents)
    fun checked_rank_charge arena = checked_text_charge arena
    fun checked_sort_charge arena = 2*checked_rank_charge arena
    (* Prepay the immutable text/rank vectors and both sorting arrays before
       any optional rank work. Sorting arrays cannot escape; their fee is
       refunded before checked rows allocate. Failure owns one masked,
       idempotent receipt for every still-live prepaid cell. *)
    datatype checked_mode = CheckedTextMode of
      {charge:int ref,owned:bool ref,ranks:int vector option ref}
    fun close_checked meter (CheckedTextMode {charge,owned,...}) =
      Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
        (fn _=>if not(!owned) then () else
          (release meter (!charge);charge:=0;owned:=false;(!test_identity_probe) "factory-refunded"))
    fun checked_ranks (CheckedTextMode {ranks,...}) = case !ranks of
        SOME values=>values
      | NONE=>raise CodecFailure (Internal "unpublished checked ranks")
    (* Exact byte order is proved once from already-rendered canonical
       strings. Distinct source IDs with equal bytes receive the same rank.
       Bottom-up merge sort retains two integer arrays, then reuses the
       spare as rank workspace. No strings, hash values or owner IDs serve
       as evidence of equality. All derivation comparisons remain metered. *)
    fun canonical_ranks_by meter count order = let
      fun tick ()=((!test_identity_probe) "rank-step";
        step meter ())
      fun compare (i,j)=(tick();order(i,j))
      val first=Array.tabulate(count,fn i=>(tick();i))
      val second=Array.tabulate(count,fn _=>(tick();0))
      fun copy source target lo hi at=if lo=hi then () else
        (tick();Array.update(target,at,Array.sub(source,lo));
         copy source target (lo+1) hi (at+1))
      fun merge source target lo mid hi=let
        fun next left right at=if left=mid then
            copy source target right hi at
          else if right=hi then copy source target left mid at
          else let
            val a=Array.sub(source,left)
            val b=Array.sub(source,right)
            val take_left=compare(a,b)<>GREATER
            val _=tick()
            val _=Array.update(target,at,if take_left then a else b)
          in if take_left then next (left+1) right (at+1)
             else next left (right+1) (at+1) end
      in next lo mid lo end
      fun passes source target width=if width>=count then (source,target)
        else let
          fun blocks lo=if lo>=count then () else
            let val hi=Int.min(count,lo+2*width)
            in merge source target lo (Int.min(count,lo+width)) hi;
               blocks hi end
          val _=blocks 0
        in passes target source (2*width) end
      val (ordered,workspace)=passes first second 1
      fun assign position previous rank=if position=count then () else let
        val i=Array.sub(ordered,position)
        val next=case previous of NONE=>0 | SOME prior=>
          if compare(prior,i)=EQUAL then rank else rank+1
        val _=tick()
        val _=Array.update(workspace,i,next)
      in assign (position+1) (SOME i) next end
      val _=assign 0 NONE 0
    in Vector.tabulate(count,fn i=>(tick();Array.sub(workspace,i))) end
    fun canonical_text_ranks meter count text =
      canonical_ranks_by meter count
        (fn(i,j)=>codec_string_compare(text i,text j))
    fun canonical_ranks meter (arena:arena) (view:materialized) = let
      val {bindings,documents,...}=arena
      val nd=Vector.length documents
      fun text i=if i<nd then #document view i else #binding view (i-nd)
    in canonical_text_ranks meter (nd+Vector.length bindings) text end
    (* All complete values are already virtually output-charged. Fallback
       getters render from immutable programs, never refill old text caches.
       Only validation/nodes/close remain transient materializer operations. *)
    fun packed_materialized (keys:packed_keys) (view:materialized)
        : materialized = let val nd=Vector.length(#documents keys)
    in {goal=packed_goal_text keys,
        binding=fn i=>packed_text keys (nd+i),document=packed_text keys,
        goal_size= #goal_size view,binding_size= #binding_size view,
        document_size= #document_size view,collect_nodes= #collect_nodes view,
        validate_goal= #validate_goal view,
        validate_binding= #validate_binding view,
        validate_document= #validate_document view,close= #close view,
        storage_fee= #storage_fee view,planning_peak= #planning_peak view,
        node_peak= #node_peak view} end
    local
      datatype prepared = Prepared of
        {arena:arena,view:materialized,legacy_size:int,payload:int,meter:meter,
         compact:checked_mode option,packed:packed_keys option,
         packed_transient:int,packed_fact_copy:int}
      (* All size traversals have already happened. These summaries are
         exact maxima from that pass, not a guessed workload cutoff. *)
      fun compact_room_with header_refund meter arena
          (view:materialized) = let
        val {types,terms,goals,bindings,documents,atoms,descriptors,...}
          :arena=arena
        val count=Vector.length bindings+Vector.length documents
        val operators=Vector.foldl (fn(Var _,n)=>n | (Oper _,n)=>n+1) 0 types
        val factory=8192+IntInf.fromInt(checked_text_charge arena)+
          IntInf.fromInt(checked_rank_charge arena)
        val sorting=IntInf.fromInt(checked_sort_charge arena)
        val controls=32+8*IntInf.fromInt(Vector.length atoms)
        val validating=controls+IntInf.fromInt(#planning_peak view ())
        val rows=32+256*IntInf.fromInt count+controls+
          32+8*IntInf.fromInt(Vector.length descriptors)+4096+
          224*IntInf.fromInt operators+224+
          64*IntInf.fromInt(#node_peak view ())+
          32+128*IntInf.fromInt(#observations limits)
        (* The materializer remains live. Derivation holds sorting arrays
           together with the planning bound; rows start only after those
           arrays unwind and their receipt refunds. The immutable rank
           vector stays prepaid in factory through the full row peak. *)
        val preparing=factory+validating+sorting
        val replaying=factory+rows+validating
        val Meter {scratch,...}=meter
        val available=IntInf.fromInt(case !test_identity_room of
            NONE=>scratch_limit- !scratch
          | SOME cap=>Int.min(cap,scratch_limit- !scratch))
      in preparing<=available andalso
        replaying<=available+IntInf.fromInt header_refund end
      fun compact_room meter arena view=compact_room_with 0 meter arena view
      val packed_cursor_charge=16384
      val packed_fixed_charge=1024
      fun packed_index_charge ({goals,...}:arena) =
        32+8*Vector.length goals
      fun packed_fact_charge ({bindings,...}:arena) =
        32+8*Vector.length bindings
      (* Completed byte programs replace the required canonical key values.
         All directories, writer copies, cursors and seal copies keep their
         ordinary metadata/scratch charges. Denial changes no row effects. *)
      fun packed_room meter (arena:arena) (view:materialized)
          streaming header_refund total maximum characters = let
        val {types,terms,goals,bindings,documents,atoms,descriptors,...}=arena
        val count=Vector.length bindings+Vector.length documents
        val index=IntInf.fromInt(packed_index_charge arena)
        val facts=IntInf.fromInt(packed_fact_charge arena)
        val fixed=IntInf.fromInt packed_fixed_charge
        val lengths=IntInf.fromInt(checked_text_charge arena)
        val retained=total+index+lengths+fixed
        val operators=Vector.foldl(fn(Var _,n)=>n | (Oper _,n)=>n+1) 0 types
        val factory=8192+lengths+
          IntInf.fromInt(checked_rank_charge arena)
        val sorting=IntInf.fromInt(checked_sort_charge arena)
        val controls=32+8*IntInf.fromInt(Vector.length atoms)
        val validating=controls+IntInf.fromInt(#planning_peak view ())
        val rows=32+256*IntInf.fromInt count+controls+
          32+8*IntInf.fromInt(Vector.length descriptors)+4096+
          224*IntInf.fromInt operators+224+
          64*IntInf.fromInt(#node_peak view ())+
          32+128*IntInf.fromInt(#observations limits)
        val extra=2*index+facts+fixed+IntInf.fromInt packed_cursor_charge
        (* Headers and the private stream frontier are gone before rows.
           Count their real live prepare peak, then rebate ONLY the exact
           header receipt in the separately checked post-freeze row peak. *)
        val preparing=factory+extra+validating+sorting+2*maximum+
          (if streaming then IntInf.fromInt stream_transient_charge else 0)
        val replaying=factory+extra+rows+validating
        val Meter {scratch,...}=meter
        val available=IntInf.fromInt(scratch_limit- !scratch)
      in retained<=characters andalso preparing<=available andalso
        replaying<=available+IntInf.fromInt header_refund end
      fun packed_key_lengths ({bindings,documents,...}:arena)
          (view:materialized) = let val nd=Vector.length documents
        in Vector.tabulate(nd+Vector.length bindings,fn i=>
          if i<nd then #document_size view i else #binding_size view (i-nd)) end
      fun packed_recipes programs lengths token
          ({atoms,descriptors,bindings,documents,...}:arena) : packed_keys =
        {programs=programs,atoms=atoms,descriptors=descriptors,
         bindings=bindings,documents=documents,lengths=lengths,token=token}
      fun logical_size_packed meter (arena:arena) (view:materialized)
          keys lookup = let
        val nd=Vector.length(#documents arena)
        fun index (true,i)=i | index(false,i)=nd+i
        fun checked action=let
          val _=(!test_identity_probe) "emit"
          val _=if !test_identity_fill_output then
            (case meter of Meter {output,...}=>output:=2147483647) else ()
          val _=action()
          val _=(!test_identity_probe) "emitted"
        in () end
        fun validate (true,i)=checked(fn()=> #validate_document view i)
          | validate(false,i)=checked(fn()=> #validate_binding view i)
      in logical_size_by_mode
        (not(!test_logical_controls_old)) meter arena (packed_length keys o index)
        (fn(key,text)=>((!test_identity_probe) "compare";
          packed_compare_text_from lookup keys(index key,text)))
        validate end
    in
      (* This controller exists during the first length preflight, before
         packed admission. Its fee is separate from the published owner's
         fixed allowance and stays in the successful final decoder baseline.
         A failed callee unwinds every capture before its one refund. *)
      val test_stream_packed_room = packed_room
      fun with_program_controller meter action = let
        val owned=ref false
        val result=Exn.capture (fn()=>Thread_Attributes.with_attributes
          Thread_Attributes.no_interrupts (fn original=>
            (reserve meter 1024;owned:=true;
             Thread_Attributes.with_attributes original
               (fn _=>action())))) ()
        fun close ()=Thread_Attributes.with_attributes
          Thread_Attributes.no_interrupts (fn _=>if not(!owned) then () else
            (owned:=false;release meter 1024;(!test_identity_probe) "controller-refunded"))
      in case result of Exn.Res value=>value
        | Exn.Exn error=>
            (ignore(Exn.capture close ());Exn.reraise error) end
      fun prepare_with compact_allowed meter arena = let
        val _ = check_layout meter arena
        val _ = control_preflight meter arena
      in with_program_controller meter (fn()=>let
        val builder=new_program_builder meter (Vector.length(#goals arena))
        (* This capture also encloses first length preflights and complete
           interrupt-attribute restoration. The builder is closed only after
           every callee borrowing its optional headers has unwound. *)
        val prepared=Exn.capture(fn()=>let
        val view = materializer_with_stream (#capture builder)
          (#stream builder) meter arena
        val payload = payload_preflight meter arena view
        val _=(!test_identity_probe) "stream-preflight"
        val _ = claim_payload meter payload
        val characters = source_preflight meter arena view
      in Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
        (fn original=>let
        fun packed_admitted ()=
          compact_room_with (stream_header_fee (#header_owner builder))
            meter arena view andalso
          packed_room meter arena view
            (stream_header_fee (#header_owner builder)>0)
            (stream_header_fee (#header_owner builder)) (!(#total builder))
            (!(#maximum builder)) characters
        (* Optional lookup metadata must never make the original compact
           factory lose room. Evict it once and retry the old decision. *)
        val first_admission=compact_allowed andalso packed_admitted()
        val _=if not first_admission then #drop_headers builder () else ()
        val use_packed=compact_allowed andalso !test_packed_enabled andalso
          (first_admission orelse packed_admitted())
        val _=if not use_packed then #drop_headers builder () else ()
        val index_charge=if use_packed then packed_index_charge arena else 0
        val fact_charge=if use_packed then packed_fact_charge arena else 0
        val transient=if use_packed then packed_cursor_charge else 0
        val extra=2*index_charge+fact_charge+transient+
          (if use_packed then packed_fixed_charge else 0)
        val sorting_charge=checked_sort_charge arena
        val factory_charge=8192+checked_text_charge arena+
          checked_rank_charge arena+sorting_charge+extra
        val compact = if not compact_allowed orelse
            not(compact_room_with
              (if use_packed then
                 stream_header_fee (#header_owner builder) else 0)
              meter arena view) then NONE
          else if not(optional_cells meter (factory_charge-32) 1) then NONE
          else let
            val result=Exn.capture (fn()=>CheckedTextMode
              {charge=ref factory_charge,owned=ref true,ranks=ref NONE}) ()
          in case result of Exn.Res mode=>SOME mode
            | Exn.Exn error=>
                (release meter factory_charge;Exn.reraise error) end
        val outcome=Exn.capture (fn()=>
          ((case compact of NONE=>() | SOME _=>
             (test_identity_chosen:= !test_identity_chosen+1;
              (!test_identity_probe) "installed"));
           Thread_Attributes.with_attributes original (fn _=>let
          val token=ref ()
          val keys=if use_packed andalso Option.isSome compact then
              (#enable builder ();
               (!test_identity_probe) "packed-enabled";
               SOME(packed_recipes (Vector.fromList [])
                 (packed_key_lengths arena view) token arena))
            else NONE
          val _=case keys of NONE=> #drop_headers builder () | SOME _=>()
          val size = case keys of NONE=>logical_size meter arena view
            | SOME keys=>logical_size_packed meter arena view
                keys (#lookup builder)
          val packed=Option.map(fn keys=>let
              val programs= #freeze builder ()
              val immutable=packed_recipes programs (#lengths keys) token arena
              val _=Thread_Attributes.with_attributes
                Thread_Attributes.no_interrupts (fn _=>
                  (release meter index_charge;
                   case compact of NONE=>()
                   | SOME(CheckedTextMode{charge,...})=>
                     charge:= !charge-index_charge))
            in immutable end) keys
          val _=Option.app (fn CheckedTextMode {charge,ranks,...}=>let
            val _=(!test_identity_probe) "ranks-before"
            val _=case !test_identity_rank_cut of
                1=>test_identity_seal meter
              | 2=>comparison_budget:=SOME(ref 200000000)
              | 3=>(case !scan_budget of NONE=>raise Fail "missing scan"
                  | SOME {used,limit,...}=>limit:= !used)
              | _=>()
            val values=case packed of NONE=>canonical_ranks meter arena view
              | SOME keys=>canonical_ranks_by meter
                  (Vector.length(#lengths keys)) (packed_compare keys)
            val _=(!test_identity_probe) "ranks-derived"
          in Thread_Attributes.with_attributes
            Thread_Attributes.no_interrupts (fn _=>
              (ranks:=SOME values;release meter sorting_charge;
               charge:= !charge-sorting_charge;
               (!test_identity_probe) "ranks-refunded")) end) compact
          val view=case packed of NONE=>view
            | SOME keys=>packed_materialized keys view
        in Prepared {arena=arena,view=view,legacy_size=size,
          payload=payload,meter=meter,compact=compact,packed=packed,
          packed_transient=if Option.isSome packed then transient else 0,
          packed_fact_copy=if Option.isSome packed then fact_charge else 0}
        end))) ()
      in case outcome of Exn.Res value=>value
        | Exn.Exn error=>
            (ignore(Exn.capture (#close builder) ());
             (case compact of NONE=>ignore(Exn.capture (#close view) ())
              | SOME mode=>let
                  val Meter {scratch,...}=meter
                  val held_before= !scratch
                  val CheckedTextMode {charge,...}=mode
                  val owned= !charge+ #storage_fee view
                  val _=ignore(Exn.capture (close_checked meter) mode)
                  val _=ignore(Exn.capture (#close view) ())
                in test_identity_cleanups:=
                  (held_before,owned,!scratch):: !test_identity_cleanups end);
             Exn.reraise error)
      end) end) ()
        val cleanup=Exn.capture (#close builder) ()
      in case prepared of Exn.Exn error=>Exn.reraise error
        | Exn.Res value=>(Exn.release cleanup;value)
      end) end
      fun prepare meter arena=prepare_with false meter arena
      fun with_prepared (Prepared value) f = f value
    end
  end

  fun captured_goal_matches
      {meter,types,terms,atoms,roots,reader=(reader:captured_reader)} = let
    val count = #type_count reader
    fun atom i = Vector.sub(atoms,i)
            val types_seen = Array.array(count,~1)
            fun step () = (#step reader (); V2Syntax.step meter ();
              test_match_steps := !test_match_steps+1;
              (!test_match_probe) "match-step")
            fun text left right = #text_compare reader (left,right)=EQUAL
            fun ty depth captured expected = let
              val _ = step ()
              val _ = if depth<=4096 then ()
                else identity_resource "type depth"
              val prior = Array.sub(types_seen,captured)
            in if prior>=0 then prior=expected else let
              val actual = #type_shape reader captured
              val target = Vector.sub(types,expected)
              fun args ([],i,values) = i=Vector.length values
                | args (a::rest,i,values) = i<Vector.length values andalso
                    ty (depth+1) a (Vector.sub(values,i)) andalso
                    args(rest,i+1,values)
              val equal = case (actual,target) of
                  (CapturedGraph.TV a,V2Syntax.Var b) => text a (atom b)
                | (CapturedGraph.TO(id,children),V2Syntax.Oper(thy,n,args')) =>
                    text (KernelSig.name_of id) (atom n) andalso
                    text (KernelSig.seg_of id) (atom thy) andalso
                    args(children,0,args')
                | _ => false
              val _ = if equal then Array.update(types_seen,captured,expected)
                else ()
            in equal end end
            fun env_type n [] = raise CodecFailure
                  (Internal "captured match binder scope")
              | env_type n (typ::rest) =
                  (#step reader ();
                   if n=0 then typ else env_type (n-1) rest)
            fun tm depth env captured expected = let
              val _ = step ()
              val _ = if depth<=4096 then ()
                else identity_resource "term depth"
              val actual = #term_shape reader captured
              val target = V2Syntax.table_sub(terms,expected)
            in case (actual,target) of
                (CapturedGraph.Free(n,t),V2Syntax.Free(m,u)) =>
                  text n (atom m) andalso ty 0 t u
              | (CapturedGraph.Bound n,V2Syntax.Bound(m,u)) =>
                  n=m andalso ty 0 (env_type n env) u
              | (CapturedGraph.Const(id,t),V2Syntax.Const(thy,n,u)) =>
                  text (KernelSig.name_of id) (atom n) andalso
                  text (KernelSig.seg_of id) (atom thy) andalso ty 0 t u
              | (CapturedGraph.Apply(f,x),V2Syntax.Apply(g,y)) =>
                  tm (depth+1) env f g andalso tm (depth+1) env x y
              | (CapturedGraph.Abs(t,b),V2Syntax.Abs(u,c)) =>
                  ty 0 t u andalso
                  (#cells reader 1; tm (depth+1) (t::env) b c)
              | _ => false end
            val {hypotheses,conclusion} = roots
            fun roots ([],i) = i=Vector.length hypotheses
              | roots (h::rest,i) = i<Vector.length hypotheses andalso
                  tm 0 [] h (Vector.sub(hypotheses,i)) andalso roots(rest,i+1)
          in roots(#hypotheses reader,0) andalso
             tm 0 [] (#conclusion reader) conclusion  end

  (* This immutable receipt is private to one checked owner and winning fact.
     It authorizes no future kernel action and never installs a fact request. *)
  datatype checked_binding_receipt = CheckedBindingReceipt of
    {owner:unit ref,scope:unit ref,descriptor:int,binding:int,goal:int,
     name:string,fact:fact,context:context}
  datatype v2_goal_property = V2Neutral of string | V2Live
  datatype v2_goal_certificate = V2GoalCertificate of
    {scope:unit ref,goal:int,property:v2_goal_property,context:context,
     environment:Context.t,generation:IntInf.int}
  (* The only issuer closes over one privately prepared arena and capture.
     No wire field can supply the fresh scope reference or select a proof. *)
  datatype v2_validation_source =
      Standalone of {current:unit -> unit,context:context}
    | SharedWorld of V2World.t
  fun validation_context (Standalone {context,...}) = context
    | validation_context (SharedWorld world) = V2World.context world
  fun validation_current (Standalone {current,...}) = current
    | validation_current (SharedWorld world) = fn () => V2World.check world
  (* The existing proof owner supplies the thin slot and eviction callback.
     The optional receipt owns every array/helper object. Retirement returns
     only a scalar after clearing the sole array holder; its callee unwinds
     before the caller refunds that receipt. No array borrow crosses reserve. *)
  type arity_proof_owner =
    {peek:int -> int,remember:int -> int -> unit,retire:unit -> unit,
     charge:int}
  fun detach_arity_proofs (slot:arity_proof_owner option ref) =
    case !slot of NONE=>0 | SOME owner=>let
    val amount= #charge owner
    val _= #retire owner ()
    val _=slot:=NONE
  in amount end
  fun retire_arity_proofs meter slot = Thread_Attributes.with_attributes
    Thread_Attributes.no_interrupts (fn _=>let
      val amount=detach_arity_proofs slot
    in V2Syntax.release meter amount end)
  fun allocate_arity_proofs meter count = let
    val fixed=1056
    val fits=count>0 andalso count<=(V2Syntax.scratch_limit-fixed) div 8
    val amount=if fits then fixed+8*count else 0
  in if not fits orelse
      not(V2Syntax.optional_cells meter (amount-32) 1) then NONE
    else ((let
      val values=ref(SOME(Array.array(count,~1)))
      fun peek i=case !values of NONE=> ~1
        | SOME array=>Array.sub(array,i)
      fun remember i descriptor=case !values of NONE=>()
        | SOME array=>Array.update(array,i,descriptor)
      fun retire ()=values:=NONE
    in SOME {peek=peek,remember=remember,retire=retire,charge=amount}
      :arity_proof_owner option
    end) handle error=>(V2Syntax.release meter amount;Exn.reraise error))
  end
  fun cached_arity_proof (slot:arity_proof_owner option ref) i=
    case !slot of NONE=> ~1
    | SOME owner=> #peek owner i
  fun remember_arity_proof (slot:arity_proof_owner option ref) i descriptor=
    case !slot of NONE=>()
    | SOME owner=> #remember owner i descriptor
  fun standard_arity_hooks () =
    (PolyML.pointerEq(!codec_compare_bytes,spend_scan) andalso
     PolyML.pointerEq(!codec_compare_steps,spend_comparison)) orelse
    (PolyML.pointerEq(!codec_compare_bytes,codec_compare_bytes_noop) andalso
     PolyML.pointerEq(!codec_compare_steps,codec_compare_steps_noop))
  val test_joint_pressure=ref false
  val test_joint_reserved=ref 0
  fun new_v2_certificates_source source prepared = let
    val ctx = validation_context source
    val current = validation_current source
    val world = case source of Standalone _ => NONE
      | SharedWorld value => SOME value
  in V2Syntax.with_prepared prepared
      (fn {arena,view,legacy_size,meter,...} => let
      val {atoms,types,terms,goals,bindings,descriptors,...}
        :V2Syntax.arena = arena
      val Context {compatibility=now,schema=now_schema,names,...} = ctx
      val {environment,generation,namespace} = case world of
          SOME fence => V2World.fields fence
        | NONE => let
            val environment = Context.snapshot ()
            val generation = Context.mutation_serial ()
            val namespace = hhAuthority.capture_namespace_fence ()
          in {environment=environment,generation=generation,
              namespace=namespace} end
      val scope = ref ()
      val definition_scope = ref ()
      val fuel = V2Syntax.owner_work meter legacy_size
      val arities = ref (dempty codec_string_compare)
      val count = Vector.length types+V2Syntax.table_length terms
      (* The typed graph is required semantic data with fixed per-node fields
         and charged input edges, after exact logical/payload preflight. Its
         optional indexes stay empty on verified structured definitions. *)
      val _ = V2Syntax.reserve meter 4096
      (* The thin holder is part of the existing4096-byte graph controller;
         all arrays, summary records and three result refs are optional. *)
      val closed_scopes=ref(NONE : closed_scope_data option)
      val graph = new_recipe_graph NONE arities fuel [] true false count
        (fn _ => ()) (ScopedPrecheckedLayout(definition_scope,closed_scopes))
      fun check_current () = case world of
          SOME fence => V2World.check fence
        | NONE => (current ();
         if PolyML.pointerEq(environment,Context.snapshot ()) andalso
           generation=Context.mutation_serial () andalso
           PolyML.pointerEq(environment,Context.snapshot ()) andalso
           (case namespace of NONE => true | SOME _ =>
             namespace_generation_matches namespace) then ()
         else raise CodecFailure
           (Unauthorized "v2 validation capture changed");
         current ())
      fun atom i = Vector.sub(atoms,i)
      fun number i = if !test_refs_text then
        (test_refs_formats := !test_refs_formats+1;
         Text (Int.toString i)) else Index i
      fun values f vector = Vector.foldr (fn (x,xs) => f x::xs) [] vector
      fun define i parts =
        (check_current ();
         ignore (#verified graph
           (CheckedDefinition(definition_scope,i,parts)));
         check_current ())
      val _ = Vector.appi (fn (i,value) => define i
        (case value of V2Syntax.Var n => [Text "v",Text (atom n)]
         | V2Syntax.Oper (thy,name,args) =>
             Text "t"::Text (atom thy)::Text (atom name)::
               values number args)) types
      val offset = Vector.length types
      fun term_id i = number (offset+i)
      val _ = V2Syntax.table_appi (fn (i,value) => define (offset+i)
        (case value of
            V2Syntax.Free (n,t) => [Text "F",Text (atom n),number t]
          | V2Syntax.Bound (n,t) => [Text "B",number n,number t]
          | V2Syntax.Const (thy,n,t) =>
              [Text "C",Text (atom thy),Text (atom n),number t]
          | V2Syntax.Apply (f,x) => [Text "A",term_id f,term_id x]
          | V2Syntax.Abs (t,b) => [Text "L",number t,term_id b])) terms
      (* Register each source/current descriptor's exact symbolic arities
         using atom IDs. This avoids retaining concatenated per-root keys;
         the optional registry's allocation stays in charged scratch. *)
      val registered = ref (dempty (list_compare Int.compare))
      val arity_proofs=ref(NONE : arity_proof_owner option)
      fun close_arities ()=retire_arity_proofs meter arity_proofs
      (* This owner-local array remembers only a successful exact descriptor
         proof for one global canonical type. Misses keep the authoritative
         name/arity registry, including foreign same-name disagreements. *)
      fun atom_id text = let
        fun find a b = if a=b then NONE else let
          val _ = V2Syntax.step meter ()
          val middle = a+(b-a) div 2
        in case codec_string_compare(text,atom middle) of
            EQUAL => SOME middle | LESS => find a middle
          | GREATER => find (middle+1) b end
      in find 0 (Vector.length atoms) end
      val now_id = case atom_id now of SOME i => i
        | NONE => Vector.length atoms
      fun register_arities descriptor ids = let
        val descriptor_id = if same(descriptor,now) then now_id else
          case atom_id descriptor of SOME i => i | NONE =>
            raise CodecFailure (Internal "v2 descriptor atom")
        fun one i = if i>=offset then () else
          case Vector.sub(types,i) of V2Syntax.Var _ => ()
          | V2Syntax.Oper (thy,name,args) => let
              val _ = V2Syntax.step meter ()
              val cached=standard_arity_hooks () andalso
                cached_arity_proof arity_proofs i=descriptor_id
            in if cached then () else let
              (* A peek has returned only an integer before this reserve,
                 which may evict the owner. Reacquire only after success. *)
              val _ = V2Syntax.reserve meter 224
              val key = [descriptor_id,thy,name]
              val _ = case Redblackmap.peek(!registered,key) of
                  NONE => registered := dadd key (Vector.length args)
                    (!registered)
                | SOME n =>
                    (V2Syntax.release meter 224;
                     if n=Vector.length args then () else
                       raise Fail "foreign arity")
            in if standard_arity_hooks () then
                remember_arity_proof arity_proofs i descriptor_id else ()
            end end
      in app one ids end
      datatype symbol_certificate = SymbolCertificate of unit ref * int
      (* One successful live property per exact global node, not a second
         collection of kernel values or per-root copies of semantic graphs. *)
      val proposed = if Option.isSome namespace then count else 0
      (* Only this pure shared-world scope can use implicit local proofs.
         Arbitrary Standalone callbacks retain the original certificates. *)
      val byte_symbols=not(!test_symbol_byte_disabled)
        andalso not(!test_symbol_no_fill) andalso
        Option.isSome world andalso standard_arity_hooks()
        andalso proposed<=Word8Array.maxLen andalso
        proposed<=V2Syntax.scratch_limit-96
      (* Header32, allocation pair24, wrapper16 and at most7 alignment
         bytes fit the fixed96. SharedSymbols reuses this base wrapper;
         its own array and wrapper retain the existing separate charge. *)
      val symbol_width=if byte_symbols then 1 else 8
      val symbol_padding=if byte_symbols then 64 else 4
      datatype symbol_storage = NoSymbols
        | Symbols of symbol_certificate option array
        | ByteSymbols of Word8Array.array
        | SharedSymbols of symbol_storage *
            (string * v2_goal_certificate) option array
      val symbols = ref NoSymbols
      val symbol_charge = ref 0
      (* Storage is allocated once. Clearing permanently ends generation 0;
         a fixed terminal generation avoids allocation or overflow in clear. *)
      val symbol_generation = ref 0
      val symbol_registration = ref
        (NONE : (unit -> unit) option ref option)
      fun clear_closed_scopes () =
        V2Syntax.clear_closed_scopes meter closed_scopes
      fun clear_symbols () =
        (clear_closed_scopes();close_arities();
         symbols := NoSymbols;symbol_generation := 1;
         V2Syntax.release meter (!symbol_charge); symbol_charge := 0)
      val _=if not(!test_joint_pressure) then () else let
        val V2Syntax.Meter{scratch,...}=meter
        val amount=V2Syntax.scratch_limit- !scratch
        val _=V2Syntax.reserve meter amount
      in test_joint_reserved:=amount end
      val symbol_base = if proposed=0 orelse
        not (V2Syntax.optional_cells meter
          (proposed+symbol_padding) symbol_width) then 0 else let
          val paid=32+symbol_padding*symbol_width+symbol_width*proposed
          val _ = symbol_charge := paid
        in if V2Syntax.optional_cells meter 1 64 then let
            val cell = ref (SOME clear_symbols)
            val V2Syntax.Meter {evictions,...} = meter
            val _ = symbols := if byte_symbols then
                ByteSymbols(Word8Array.array(proposed,0w0))
              else Symbols
                (Array.array(proposed,NONE : symbol_certificate option))
            val _=if byte_symbols then
              test_symbol_byte_admitted:= !test_symbol_byte_admitted+1 else()
            val _ = symbol_registration := SOME cell
          in evictions := cell:: !evictions;paid end
          else (clear_symbols ();0) end
      (* Return only a scalar after the Byte holder borrower unwinds. Its
         base fee is the actual successful admission above; promotion fees
         cancel against the identical old shared-neutral representation. *)
      fun scope_credit () = let
        val byte_live=case !symbols of ByteSymbols _=>true
          | SharedSymbols(ByteSymbols _,_)=>true | _=>false
      in if !symbol_generation<>0 orelse not byte_live then 0 else
        Int.max(0,64+8*proposed-symbol_base) end
      (* Reuse the existing optional owner's registration and lifetime. *)
      fun allocate_scopes () =
        if proposed=0 orelse !symbol_generation<>0 orelse
          (case !symbols of NoSymbols=>true | _=>false) then ()
        else V2Syntax.allocate_closed_scopes_with_credit
          meter count (scope_credit ()) closed_scopes
      fun allocate_arities ()=Thread_Attributes.with_attributes
        Thread_Attributes.no_interrupts (fn _=>
          if !symbol_generation<>0 orelse proposed=0 orelse
            (case !symbols of NoSymbols=>true | _=>false) then ()
          else arity_proofs:=allocate_arity_proofs meter offset)
      fun close_symbols () =
        (clear_symbols ();
         Option.app (fn cell => cell := NONE) (!symbol_registration);
         symbol_registration := NONE)
      fun cached_symbol i = case !symbols of
          Symbols values => Array.sub(values,i)
        | SharedSymbols (Symbols values,_) => Array.sub(values,i)
        | _ => NONE
      fun cached_byte i = case !symbols of
          ByteSymbols values => Word8Array.sub(values,i)=0w1
        | SharedSymbols(ByteSymbols values,_) =>
            Word8Array.sub(values,i)=0w1
        | _ => false
      fun is_symbol i = i<offset orelse
        (case V2Syntax.table_sub(terms,i-offset) of V2Syntax.Const _ => true
         | _ => false)
      fun check_certificate expected (SymbolCertificate (saved,i)) =
        if PolyML.pointerEq(saved,scope) andalso i=expected then
          ((!test_v2_probe) "certificate-hit"; check_current ())
        else raise CodecFailure (Internal "v2 symbol certificate scope")
      fun symbols_available () = case !symbols of NoSymbols => false
        | _ => true
      fun remember_certificate i = Thread_Attributes.with_attributes
          Thread_Attributes.no_interrupts (fn _ =>
        if not (symbols_available ()) orelse
          Option.isSome (cached_symbol i) then () else let
          val saved_generation = !symbol_generation
          val admitted = not (!test_symbol_no_fill) andalso
            V2Syntax.optional_cells meter 1 32
        in if not admitted then () else
          (* Optional reservation cannot normally evict, but a callback may
             clear storage before its fee has joined the cache's account. *)
          if saved_generation<> !symbol_generation orelse
            not (symbols_available ()) then V2Syntax.release meter 64
          else let
            val _ = symbol_charge := !symbol_charge+64
            fun rollback () =
              if saved_generation= !symbol_generation andalso
                not (Option.isSome (cached_symbol i)) then
                  (V2Syntax.release meter 64;
                   symbol_charge := !symbol_charge-64)
              else ()
          in (let
              val _ = (!test_symbol_probe) "fee"
              val proof = SymbolCertificate(scope,i)
              val _ = (!test_symbol_probe) "built"
              val _ = check_current ()
              (* Reacquire only after construction and the current fence.
                 No array borrowed before a callback can survive eviction. *)
            in case !symbols of NoSymbols => ()
              | Symbols values => Array.update(values,i,SOME proof)
              | SharedSymbols (Symbols values,_) =>
                  Array.update(values,i,SOME proof)
              | _ => () end)
            handle error => (rollback (); Exn.reraise error)
          end
        end)
      (* Index i is the exact ID and this holder has one fresh scope. No
         certificate value escapes; the same live fence precedes publication.
         Reacquire after it, since even a test callback may clear the owner. *)
      fun remember_byte i = Thread_Attributes.with_attributes
          Thread_Attributes.no_interrupts (fn _=>
        if not(symbols_available()) orelse cached_byte i then () else let
          val generation= !symbol_generation
          val _=(!test_symbol_byte_probe)("before",i)
          val _=check_current()
        in if generation<> !symbol_generation then () else
          case !symbols of ByteSymbols values=>(Word8Array.update(values,i,0w1);(!test_symbol_byte_probe)("after",i))
            | SharedSymbols(ByteSymbols values,_)=>
                (Word8Array.update(values,i,0w1);(!test_symbol_byte_probe)("after",i))
            | _=>() end)
      fun remember_symbol i = if byte_symbols then remember_byte i
        else remember_certificate i
      fun activate_symbol i =
        if cached_byte i then
          ((!test_v2_probe) "certificate-hit"; check_current())
        else case cached_symbol i of
            SOME proof => check_certificate i proof
          | NONE => let
              val _ = check_current ()
              val _ = if !test_v2_evict_symbols andalso
                symbols_available () then let
                  val _ = test_v2_evict_symbols := false
                  val V2Syntax.Meter {scratch,...} = meter
                  val amount = V2Syntax.scratch_limit- !scratch+1
                  val _ = V2Syntax.reserve meter amount
                  val _ = if not (symbols_available ()) andalso
                    !symbol_charge=0 then () else
                    raise Fail "forced symbol eviction did not clear"
                  val _ = test_v2_evictions := !test_v2_evictions+1
                in V2Syntax.release meter amount end else ()
              val _ = test_symbol_activations := !test_symbol_activations+1
              val _ = #activate graph i
              val _ = check_current ()
            in remember_symbol i end
      fun activate i = if is_symbol i then activate_symbol i else ()
      fun issue goal property = V2GoalCertificate
        {scope=scope,goal=goal,property=property,context=ctx,
         environment=environment,generation=generation}
      fun inspect (V2GoalCertificate
          {scope=saved,goal,property,context,environment=prior,
           generation=serial}) =
        (check_current ();
         if PolyML.pointerEq(saved,scope) andalso
           PolyML.pointerEq(context,ctx) andalso
           PolyML.pointerEq(prior,environment) andalso serial=generation
         then (goal,property)
         else raise CodecFailure (Internal "v2 goal certificate scope"))
      fun neutral descriptor goal = let
        val _ = (!test_v2_probe) "neutral-before"
        val _ = check_current ()
        val count = Vector.length goals
        val _ = V2Syntax.reference count goal
        (* Reuse the symbol cache's charged owner and eviction callback.
           No extra controller survives denial. The optional array prepays
           its header, shared-storage wrapper and every possible slot pair;
           pressure clears/refunds both arrays before required work retries.
           Existing binding/document memos still retain their own proofs. *)
        val _ = Thread_Attributes.with_attributes
          Thread_Attributes.no_interrupts (fn _ => case !symbols of
            NoSymbols => () | SharedSymbols _ => ()
          | _ => let
              val saved_generation = !symbol_generation
            in if !test_neutral_disabled orelse
                 count>(V2Syntax.scratch_limit-96) div 64 orelse
                 not(let val V2Syntax.Meter {scratch,...}=meter
                   val held=if !test_neutral_force_deny then
                     V2Syntax.scratch_limit- !scratch else 0
                   val _=V2Syntax.reserve meter held
                   val answer=V2Syntax.optional_cells meter (count+1) 64
                   val _=V2Syntax.release meter held
                 in answer end)
              then () else let
                val charge = 96+64*count
                val outcome = Exn.capture (fn () =>
                  ((!test_neutral_probe) "admit"; Array.array(count,NONE :
                  (string * v2_goal_certificate) option))) ()
                fun refund () = V2Syntax.release meter charge
              in case outcome of Exn.Exn error =>
                  (refund (); Exn.reraise error)
                | Exn.Res shared => case !symbols of
                    NoSymbols => refund () | SharedSymbols _ => refund ()
                  | base => if saved_generation<> !symbol_generation then
                      refund ()
                    else (symbol_charge := !symbol_charge+charge;
                          symbols := SharedSymbols(base,shared))
              end
            end)
        val cached = case !symbols of SharedSymbols(_,shared) =>
            (case Array.sub(shared,goal) of SOME (prior,proof) =>
              if same(prior,descriptor) then SOME proof else NONE
            | NONE => NONE)
          | _ => NONE
        val proof = case cached of SOME proof => let
            val _ = test_neutral_hits := !test_neutral_hits+1
            val (saved,property) = inspect proof
            val _ = case property of V2Neutral prior =>
                if saved=goal andalso same(prior,descriptor) then () else
                  raise CodecFailure (Internal "v2 shared neutral property")
              | _ => raise CodecFailure
                  (Internal "v2 shared neutral certificate")
          in proof end
          | NONE => let
            val _ = test_neutral_misses := !test_neutral_misses+1
            val _ = (!test_neutral_probe) "miss"
            val ids = V2Syntax.materialized_nodes view false goal
            val _ = register_arities descriptor ids
            val {hypotheses,conclusion} = Vector.sub(goals,goal)
            val hs = values term_id hypotheses
            val result = term_id conclusion
            val _ = (#scope graph) (hs,result)
            val _ = (#ordered graph) hs
            val _ = V2Syntax.release_nodes meter ids
            val _ = check_current ()
            val proof = issue goal (V2Neutral descriptor)
            (* Reacquire after traversal and its final fence: required work
               or an interrupted caller may have cleared the shared owner. *)
            val _ = case !symbols of SharedSymbols(_,shared) =>
                Array.update(shared,goal,SOME(descriptor,proof))
              | _ => ()
          in proof end
        val _ = check_current ()
        val _ = (!test_v2_probe) "neutral-after"
        val _ = check_current ()
      in proof end
      fun live proof = let
        val (goal,_) = inspect proof
        val _ = (!test_v2_probe) "live-before"
        val _ = check_current ()
        val _ = if live_context ctx then () else
          raise CodecFailure (Unauthorized "v2 stale live context")
        (* No selected list/receipt survives its consumer's unwind. Keep
           original reservations even for omitted term-list cells, so all
           required failure and eviction frontiers remain unchanged. *)
        fun consume_symbols () = let
          val _=test_live_symbol_calls:= !test_live_symbol_calls+1
          val (ids,paid)= V2Syntax.materialized_symbols view goal
          val _=register_arities now ids
          val _=List.app activate_symbol ids
        in paid end
        val _ = if not(!test_live_symbol_old) andalso byte_symbols andalso standard_arity_hooks() then
            let val paid=consume_symbols()
            in V2Syntax.release meter paid end
          else let
            val ids = V2Syntax.materialized_nodes view true goal
            val _ = register_arities now ids
            val _ = List.app activate ids
          in V2Syntax.release_nodes meter ids end
        val _ = (!test_v2_probe) "live-after"
        val _ = check_current ()
      in issue goal V2Live end
      fun use_neutral descriptor expected proof = let
        val (goal,property) = inspect proof
        val actual = case property of V2Neutral value => value | V2Live => now
      in if goal=expected andalso same (actual,descriptor) then () else
        raise CodecFailure (Internal "v2 neutral certificate property") end
      fun use_live expected proof = let
        val (goal,property) = inspect proof
        val _ = if goal=expected then () else
          raise CodecFailure (Internal "v2 live certificate goal")
      in case property of V2Neutral _ =>
           raise CodecFailure (Internal "v2 live certificate property")
        | V2Live =>
            (case namespace of SOME _ => check_current ()
             | NONE => ignore (live proof)) end
      (* The caller has a cached true authority answer. Pass only its checked
         descriptor; all per-request data is made after adapter admission. *)
      fun captured_binding_owned authorized binding (fact:fact) = let
        val _ = test_match_attempts := !test_match_attempts+1

        val _ = check_current ()
        val _ = V2Syntax.reference (Vector.length bindings) binding
        val {descriptor=d,name=n,goal} = Vector.sub(bindings,binding)
        val {compatibility,schema,...} = Vector.sub(descriptors,d)
        val name = atom n
        val same_fact = case Redblackmap.peek(names,name) of NONE => false
          | SOME original =>
              PolyML.pointerEq(#memo original,#memo fact) andalso
              PolyML.pointerEq(#theorem original,#theorem fact)
        val _ = if authorized=d andalso same_fact then () else
          raise CodecFailure (Internal "captured authority scope")
        val cold = case !(#memo fact) of Available NONE => true | _ => false
      in if not cold orelse atom compatibility<>now orelse
          atom schema<>now_schema then force_identity fact else
        Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
          (fn original =>
            if not (V2Syntax.optional_cells meter 992 1) then
              Thread_Attributes.with_attributes original
                (fn _ => force_identity fact)
            else let
              val outcome = Exn.capture (fn () => let
              val _ = (!test_match_probe) "adapter-setup"
              val authority = CapturedBindingAuthority
                {scope=scope,descriptor=d,context=ctx}
              (* One explicit carrier keeps the backend's environment small
                 without depending on curried-call/closure optimization. *)
              val request = {authority=authority,scope=scope,context=ctx,
                environment=environment,generation=generation,fact=fact,
                name=name,descriptor=d,goal=goal,binding=binding,view=view,
                meter=meter,types=types,terms=terms,atoms=atoms,
                current=check_current}
              fun backend cookie (reader:captured_reader) = let
                val _ = test_match_normalized_steps :=
                  !test_match_captured_steps
                val _ = (!test_match_probe) "normalized"

                val {authority,scope,context,environment,generation,fact,
                  name,descriptor,goal,binding,view,meter,types,terms,atoms,
                  current} = request
                fun levels n height = if n<=1 then height
                  else levels ((n+1) div 2) (height+1)
                val count = #type_count reader
                val height = #term_depth reader + #type_depth reader +
                  2*levels (count+ #term_count reader+1) 0+8
                val needed = 32+8*IntInf.fromInt count+
                  1024*IntInf.fromInt height
                val possible =
                  needed<=IntInf.fromInt V2Syntax.scratch_limit
                val charge = if possible then IntInf.toInt needed else 0
                val cells = (charge+63) div 64
                val _ = test_match_need := charge
                val answer = Thread_Attributes.with_attributes
                  Thread_Attributes.no_interrupts (fn attributes =>
                    if not possible orelse not (#room reader cells) orelse
                      not (V2Syntax.optional_cells meter (charge-32) 1)
                    then NONE else let
                      val outcome = Exn.capture (fn () =>
                        Thread_Attributes.with_attributes attributes
                          (fn _ => (#cells reader cells;
                            captured_goal_matches
                              {meter=meter,types=types,terms=terms,atoms=atoms,
                               roots=Vector.sub(goals,goal),reader=reader})))
                        ()
                      val _ = V2Syntax.release meter charge
                    in SOME(Exn.release outcome) end)
              in case answer of SOME true => let
                  val _ = current ()
                  val statement = #goal view goal
                  val identity = #binding view binding
                  val _ = if size statement<= #output captured_identity_limits
                    then () else identity_resource "output"
                  val length = identity_sequence_size
                    (#output captured_identity_limits) "saved-premise"
                    [now,name,statement]
                  val _ = if length=size identity then () else
                    raise CodecFailure
                      (Internal "captured binding identity size")
                  val proof = CapturedBindingMatch
                    {scope=scope,authority=authority,context=context,
                     environment=environment,generation=generation,
                     theorem= #theorem fact,memo= #memo fact,cookie=cookie,
                     name=name,descriptor=descriptor,goal=goal,
                     statement=statement,identity=identity}
                  val _ = adopt_captured_binding
                    {current=current,expected_scope=scope,context=context,
                     name=name,descriptor=descriptor,goal=goal,fact=fact,
                     cookie=cookie,proof=test_match_rewrite proof}
                in statement end
                | _ => (#memo fact := Demanded NONE; #emit reader ())
              end
              in Thread_Attributes.with_attributes original (fn _ =>
                with_captured_match_request fact (fn cookie =>
                  captured_goal_with (SOME(backend cookie))
                    {visits=(case !test_match_visit_limit of
                       NONE => #visits captured_identity_limits
                     | SOME n => n),
                     scan= #scan captured_identity_limits,
                     output= #output captured_identity_limits,
                     scratch=268435456,depth=4096})) end) ()
              val _ = V2Syntax.release meter 1024
            in Exn.release outcome end)
      end
      fun captured_binding_exact owner authorized binding (fact:fact)
          compare_canonical = let
        val _=check_current()
        val _=V2Syntax.reference (Vector.length bindings) binding
        val {descriptor=d,name=n,goal}=Vector.sub(bindings,binding)
        val {compatibility,schema,...}=Vector.sub(descriptors,d)
        val name=atom n
        val same_fact=case Redblackmap.peek(names,name) of NONE=>false
          | SOME actual=>PolyML.pointerEq(#memo actual,#memo fact) andalso
              PolyML.pointerEq(#theorem actual,#theorem fact)
        val _=if authorized=d andalso same_fact andalso
            atom compatibility=now andalso atom schema=now_schema then ()
          else raise CodecFailure (Internal "checked binding receipt scope")
        fun receipt matched = (check_current();if matched then
          SOME(CheckedBindingReceipt {owner=owner,scope=scope,descriptor=d,
            binding=binding,goal=goal,name=name,fact=fact,context=ctx})
          else NONE)
        val cold=case !(#memo fact) of Available NONE=>true | _=>false
      in if not cold then receipt(compare_canonical(force_identity fact))
        else Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
          (fn original=>
            if not(V2Syntax.optional_cells meter 992 1) then
              Thread_Attributes.with_attributes original
                (fn _=>receipt(compare_canonical(force_identity fact)))
            else let
              val outcome=Exn.capture (fn()=>
                Thread_Attributes.with_attributes original (fn _=>let
                  val matched=ref false
                  fun backend (reader:captured_reader) = let
                    fun levels n h=if n<=1 then h
                      else levels ((n+1) div 2) (h+1)
                    val count= #type_count reader
                    val height= #term_depth reader+ #type_depth reader+
                      2*levels(count+ #term_count reader+1) 0+8
                    val needed=32+8*IntInf.fromInt count+
                      1024*IntInf.fromInt height
                    val possible=needed<=IntInf.fromInt V2Syntax.scratch_limit
                    val charge=if possible then IntInf.toInt needed else 0
                    val cells=(charge+63) div 64
                    val answer=Thread_Attributes.with_attributes
                      Thread_Attributes.no_interrupts (fn attributes=>
                        if not possible orelse not(#room reader cells) orelse
                          not(V2Syntax.optional_cells meter (charge-32) 1)
                        then NONE else let
                          val result=Exn.capture (fn()=>
                            Thread_Attributes.with_attributes attributes
                              (fn _=>(#cells reader cells;
                                captured_goal_matches
                                  {meter=meter,types=types,terms=terms,
                                   atoms=atoms,roots=Vector.sub(goals,goal),
                                   reader=reader}))) ()
                          val _=V2Syntax.release meter charge
                        in SOME(Exn.release result) end)
                  in case answer of SOME true=>
                      (check_current();matched:=true;"")
                    | _=> #emit reader () end
                  val statement=captured_goal_with (SOME backend)
                    {visits= #visits captured_identity_limits,
                     scan= #scan captured_identity_limits,
                     output= #output captured_identity_limits,
                     scratch=268435456,depth=4096} (dest_thm(#theorem fact))
                  val answer=if !matched then true else
                    compare_canonical(identity_sequence
                      (#output captured_identity_limits) "saved-premise"
                      [now,name,statement])
                in receipt answer end)) ()
              val _=V2Syntax.release meter 1024
            in Exn.release outcome end)
      end
      fun captured_binding authorized binding fact =
        Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
          (fn attributes => let
            val V2Syntax.Meter {scratch,...} = meter
            val initial = !scratch
            val held = case !test_match_room of NONE => 0 | SOME room =>
              Int.max(0,V2Syntax.scratch_limit-initial-room)
            val _ = V2Syntax.reserve meter held
            val outcome = Exn.capture (fn () =>
              Thread_Attributes.with_attributes attributes (fn _ =>
                captured_binding_owned authorized binding fact)) ()
            val _ = V2Syntax.release meter held
            val _ = test_match_balanced :=
              (!test_match_balanced andalso !scratch=initial)
          in Exn.release outcome end)
      val outcome=Exn.capture(fn()=>
        (allocate_arities();allocate_scopes();check_current();
         {neutral=neutral,live=live,use_neutral=use_neutral,use_live=use_live,
          captured_binding=captured_binding,
          captured_binding_exact=captured_binding_exact,
          current=check_current,close=close_symbols,view=view,arena=arena,
        test_scope_credit=scope_credit,
        test_charge=fn () => !symbol_charge,
        test_scope_dense_mode=fn()=>case !closed_scopes of
            SOME{storage=DenseScopes _,...}=>true
          | SOME{storage=PackedDenseScopes _,...}=>true | _=>false,
        test_scope_fee=fn()=>case !closed_scopes of NONE=>0
          | SOME {charge,...}=>charge,
        test_total_charge=fn()=> !symbol_charge+
          (case !arity_proofs of NONE=>0
            | SOME owner=> #charge owner)+
          (case !closed_scopes of NONE=>0
            | SOME {charge,...}=>charge),
        test_generation=fn () => !symbol_generation,
        test_cached=fn i => cached_byte i orelse
          Option.isSome(cached_symbol i),
        test_byte_live=fn()=>case !symbols of ByteSymbols _=>true
          | SharedSymbols(ByteSymbols _,_)=>true | _=>false,
        test_mark_count=fn()=>let
          fun count values=Word8Array.foldl
            (fn(w,n)=>if w=0w1 then n+1 else n)0 values
        in case !symbols of ByteSymbols values=>count values
          | SharedSymbols(ByteSymbols values,_)=>count values | _=>0 end,
        test_activate=activate,test_count=proposed,
        test_uncached=fn i => (check_current ();
          test_symbol_activations := !test_symbol_activations+1;
          #activate graph i; check_current ())}))()
    in case outcome of Exn.Res value=>value
      | Exn.Exn error=>(ignore(Exn.capture close_symbols());Exn.reraise error)
      end) end

  (* Standalone callers retain the independent capture and the exact two
     callback invocations around its guard, even for a weak/no-op callback. *)
  fun new_v2_certificates current ctx prepared =
    new_v2_certificates_source
      (Standalone {current=current,context=ctx}) prepared

  (* The published workspace owns scalar accounting only. It is seeded
     after all decoder callees unwind; no meter, eviction callback or scratch
     array escapes through its reserve/release methods. *)
  fun new_identity_workspace () = let
    val lock=Lock.new "hhLearnDelta.checked-workspace"
    val occupancy=ref (NONE : (int * int) option)
    fun seal (used,peak)=Lock.synchronized lock (fn()=>
      if used<0 orelse used>V2Syntax.scratch_limit orelse peak<used orelse
         Option.isSome(!occupancy) then
        raise CodecFailure (Internal "checked workspace seal")
      else occupancy:=SOME(used,peak))
    fun reserve amount=Lock.synchronized lock (fn()=>
      case !occupancy of NONE=>
          raise CodecFailure (Internal "unsealed checked workspace")
        | SOME(used,peak)=>if amount<0 orelse
            amount>V2Syntax.scratch_limit-used then false
          else (occupancy:=SOME(used+amount,Int.max(peak,used+amount));true))
    fun release amount=Lock.synchronized lock (fn()=>
      case !occupancy of NONE=>
          raise CodecFailure (Internal "unsealed checked workspace")
        | SOME(used,peak)=>if amount<0 orelse amount>used then
            raise CodecFailure (Internal "checked workspace release")
          else occupancy:=SOME(used-amount,peak))
  in {seal=seal,reserve=reserve,release=release} end

  (* Packed identity data is immutable and complete before publication.
     Text denial keeps the original eager key values. Neither branch stores
     the materializer, metered arena getter or decoder workspace. *)
  fun checked_identity_owner ctx current ranks
      packed (arena:V2Syntax.arena) (view:V2Syntax.materialized) = let
    val {atoms,bindings,documents,descriptors,...}=arena
    val nd=Vector.length documents
    val nb=Vector.length bindings
    val _=if Vector.length ranks=nd+nb then () else
      raise CodecFailure (Internal "checked rank domain")
    val Context {compatibility=now,schema=now_schema,...}=ctx
    val _=if Vector.length descriptors=1 andalso
        (let val {compatibility,schema,...}=Vector.sub(descriptors,0)
         in Vector.sub(atoms,compatibility)=now andalso
            Vector.sub(atoms,schema)=now_schema end) then () else
      raise CodecFailure (Internal "checked identity descriptor")
    val scope=ref ()
    val keys=ref(NONE : identity vector option)
    val facts=ref(SOME(Array.array(nb,NONE : fact option)))
    val sealed_facts=ref(NONE : fact option vector option)
    val workspace=new_identity_workspace ()
    fun key i=case !keys of SOME values=>Vector.sub(values,i)
      | NONE=>raise CodecFailure (Internal "unpublished checked keys")
    (* The compact factory prepays this pointer vector separately from the
       row peak. Adopt complete cache hits already rendered and admitted
       under the existing cumulative output/expanded-byte policy. Only the
       immutable final strings, not the renderer or its caches, escape. *)
    val (length,text,compare_text)=case packed of
        SOME keys=>(V2Syntax.packed_length keys,V2Syntax.packed_text keys,
          V2Syntax.packed_compare_text keys)
      | NONE=>let
          val texts=Vector.tabulate(nd+nb,fn i=>if i<nd then #document view i
            else #binding view (i-nd))
          fun text i=Vector.sub(texts,i)
        in (size o text,text,fn(i,s)=>codec_string_compare(text i,s)) end
    fun fact_at i=case !sealed_facts of SOME values=>Vector.sub(values,i)
      | NONE=>(case !facts of SOME values=>Array.sub(values,i)
          | NONE=>raise CodecFailure (Internal "closed checked facts"))
    fun seal_bindings ()=case packed of NONE=>() | SOME _=>let
      fun copy ()=case !facts of SOME values=>
          Vector.tabulate(nb,fn i=>Array.sub(values,i))
        | NONE=>raise CodecFailure (Internal "sealed checked facts")
      val _=(!test_identity_probe) "packed-facts-before"
      val values=copy ()
      val _=(!test_identity_probe) "packed-facts-after"
    in Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn _=>(sealed_facts:=SOME values;facts:=NONE)) end
    fun binding i=if i<nd orelse i>=nd+nb then NONE else
      case fact_at(i-nd) of NONE=>NONE | SOME fact=>let
        val {name,...}=Vector.sub(bindings,i-nd)
      in SOME {name=Vector.sub(atoms,name),theorem= #theorem fact,
               pure= #pure fact} end
    fun raw_sub raw i=case raw of V2Syntax.OwnedRefs values=>
          Vector.sub(values,i)
      | V2Syntax.WireRefs {owner,start,...}=>let
          val at=start+4*i
          fun byte j=Char.ord(String.sub(owner,at+j))
        in ((byte 0*256+byte 1)*256+byte 2)*256+byte 3 end
    fun raw_list raw=let
      val count=V2Syntax.refs_length raw
      fun loop i acc=if i=count then rev acc else
        loop (i+1) (Vector.sub(atoms,raw_sub raw i)::acc)
    in loop 0 [] end
    fun saved i=if i<0 orelse i>=nd then NONE else let
      val {subject,raw,...}=Vector.sub(documents,i)
    in case subject of V2Syntax.Anonymous _=>NONE
      | V2Syntax.Saved b=>if Option.isSome(fact_at b) then
          SOME {subject=key(nd+b),raw_features=raw_list raw}
        else NONE end
    val owner=IdentityOwner {context=ctx,token=scope,
      length=length,text=text,
      compare=fn(i,j)=>((!test_identity_probe) "compare";
        (!codec_compare_steps) ();
        Int.compare(Vector.sub(ranks,i),Vector.sub(ranks,j))),
      compare_text=compare_text,
      binding=binding,saved=saved,current=current,
      reserve= #reserve workspace,release= #release workspace}
    val _=keys:=SOME(Vector.tabulate(nd+nb,fn i=>CheckedIdentity(owner,i)))
    fun remember (CheckedBindingReceipt {owner=issued,descriptor,binding=i,
        goal,name,fact,context,...})=let
      val {descriptor=d,goal=g,name=n}=Vector.sub(bindings,i)
      val _=if PolyML.pointerEq(issued,scope) andalso
          PolyML.pointerEq(context,ctx) andalso descriptor=d andalso
          goal=g andalso codec_string_compare(name,Vector.sub(atoms,n))=EQUAL
        then () else raise CodecFailure (Internal "checked receipt owner")
      val values=case !facts of SOME values=>values | NONE=>
        raise CodecFailure (Internal "sealed checked receipt")
    in Array.update(values,i,SOME fact);
       (!test_identity_probe) "matched" end
  in {key=key,remember=remember,scope=scope,owner=owner,
      seal_bindings=seal_bindings,seal_quota= #seal workspace} end

  type 'a encoding_table = {length:int,sub:int -> 'a}
  type encoding_atom = {text:string,original:int}
  datatype v2_encoding = V2Encoding of
    {atoms:encoding_atom encoding_table,
     descriptors:V2Syntax.descriptor encoding_table,
     types:V2Syntax.typ encoding_table,terms:V2Syntax.term encoding_table,
     goals:V2Syntax.goal encoding_table,
     bindings:V2Syntax.binding encoding_table,
     documents:V2Syntax.document encoding_table,
     rows:V2Syntax.row encoding_table,
     atom_id:int -> int,bytes:int,meter:V2Syntax.meter,close:unit -> unit}

  (* Existing state admission bounds the source identities before planning.
     Each required value is count/physical/source bounded before adoption;
     candidate values and all optional indexes retain scratch accounting. *)
  fun build_v2 meter witness
      (State {observations,bytes=state_bytes,
              incidences=state_incidences,...}) =
    let
    fun step () = V2Syntax.step meter ()
    fun reserve n = V2Syntax.reserve meter n
    fun fail why = raise Fail ("v2 encode " ^ why)
    fun resource why = raise CodecFailure (Resource ("v2 encode " ^ why))
    val _ = if state_bytes>=0 andalso state_bytes<= #payload_bytes limits
      andalso state_incidences>=0 andalso
      state_incidences<= #total_incidences limits then ()
      else resource "state quotas"
    val physical = ref 52 (* header/CRC and eight table counts *)
    fun wire_bytes amount = if amount<0 orelse amount>limit- !physical then
        resource "wire" else physical := !physical+amount
    fun source_bytes used maximum amount =
      if amount<0 orelse amount>maximum- !used then
        resource "source logical bytes" else used := !used+amount
    val node_source = ref 0
    val atom_source = ref 0
    val goal_source = ref 0
    val binding_source = ref 0
    val document_source = ref 0
    fun compare_int (a,b) = (step (); Int.compare(a,b))
    fun compare_text pair = (step (); codec_string_compare pair)
    fun compare_span pair = (step (); span_compare pair)
    fun table maximum hash equal encoded used source_limit guard = let
      val store = V2Syntax.new_store meter maximum
      val index = V2Syntax.new_exact_index meter hash equal
        (#sub store) (#length store)
      fun intern source temporary make = let
        val _ = reserve temporary
        val value = make ()
      in case #find index value of SOME id =>
          (V2Syntax.release meter temporary; id)
        | NONE => let
            val _ = if #length store ()<maximum then () else
              resource "table count"
            val _ = guard ()
            val _ = source_bytes used source_limit source
            val _ = wire_bytes (encoded value)
            val id = #push store value
            (* The candidate is now the authoritative required record. *)
            val _ = V2Syntax.release meter temporary
            val _ = #remember index id
          in id end end
    in {intern=intern,find= #find index,sub= #sub store,
        length= #length store,view= #view store,update= #update store,
        close_index= #close index,discard= #discard store} end
    fun atom_equal (a:encoding_atom,b:encoding_atom) =
      compare_text(#text a,#text b)=EQUAL
    val atoms = table 4194304 (atom_hash o #text) atom_equal
      (fn {text,...}:encoding_atom => 4+size text)
      atom_source (state_bytes+16777216) (fn () => ())
    fun atom value = #intern atoms (size value) 64 (fn () =>
      {text=value,original= #length atoms ()}:encoding_atom)
    fun atom_text i = #text (#sub atoms i)
    fun view s = {owner=s,start=0,len=size s}:frame_span
    (* Copy only after reserving its complete temporary string. Interning
       either discards that copy or adopts it as a source/physical-bounded
       required atom; both branches end this temporary ownership. *)
    fun atom_span (wire:frame_span) = let
      val amount = #len wire+64
      val _ = reserve amount
      val value = span_text wire
      val id = atom value
      val _ = V2Syntax.release meter amount
    in id end

    fun with_fields tag maximum wire use = let
      val count = ref 0
      val charged = ref 32
      val _ = reserve 32
      fun one (owner,start,len) = let
        val _ = step ()
        val _ = if !count <= maximum then () else resource "frame count"
        val _ = count := !count+1
        val _ = reserve 128
        val _ = charged := !charged+128
      in {owner=owner,start=start,len=len}:frame_span end
      val values = scan_frames one wire
      val result = case values of t::rest =>
          if span_compare(t,view tag)=EQUAL then use rest else fail "frame tag"
        | [] => fail "empty frame"
      val _ = V2Syntax.release meter (!charged)
    in result end
    fun span_nat wire = let
      val amount = #len wire+64
      val _ = reserve amount
      val value = span_text wire
      val number = nat value
      val _ = V2Syntax.release meter amount
    in number end

    val nodes = ref 0
    fun node_room () = if !nodes<4194304 then nodes := !nodes+1
      else resource "combined recipe count"
    val descriptor_keys = V2Syntax.arena_keys meter (fn _ =>
      raise CodecFailure (Internal "descriptor key access"))
    val (dh,de) = #descriptors descriptor_keys
    val descriptors = table 8192 dh de
      (fn {witness,...}:V2Syntax.descriptor =>
        if Option.isSome witness then 16 else 12)
      (ref 0) 0 (fn () => ())
    val keys = V2Syntax.arena_keys meter (#sub descriptors)
    val (th,te) = #types keys
    val types = table 4194304 th te
      (fn V2Syntax.Var _ => 8 | V2Syntax.Oper(_,_,args) =>
        16+4*Vector.length args) node_source state_bytes node_room
    val (mh,me) = #terms keys
    val terms = table 4194304 mh me
      (fn V2Syntax.Const _ => 16 | _ => 12)
      node_source state_bytes node_room
    val (gh,ge) = #goals keys
    val goals = table (#observations limits*21) gh ge
      (fn {hypotheses,...}:V2Syntax.goal =>
        8+4*Vector.length hypotheses) goal_source state_bytes (fn () => ())
    val (bh,be) = #bindings keys
    val bindings = table (#observations limits*21) bh be
      (fn _ => 12) binding_source state_bytes (fn () => ())
    fun feature_bytes fs = Vector.foldl
      (fn (f,n) => n+4+decimal_width f) 0 fs
    val (kh,ke) = #documents keys
    val documents = table (#documents limits) kh ke
      (fn {raw,features,...}:V2Syntax.document =>
        20+4*V2Syntax.refs_length raw+feature_bytes features)
      document_source state_bytes (fn () => ())
    val rows = V2Syntax.new_store meter (#observations limits)
    fun descriptor_compare ((c,s),(d,t)) = case compare_text(c,d) of
        EQUAL => compare_text(s,t) | order => order
    fun binding_compare ((d,a),(e,b)) = case compare_int(d,e) of
        EQUAL => compare_span(a,b) | order => order
    val descriptor_sources = V2Syntax.new_source_cache meter descriptor_compare
    val goal_sources = V2Syntax.new_source_cache meter compare_span
    val binding_sources = V2Syntax.new_source_cache meter binding_compare
    val document_sources = V2Syntax.new_source_cache meter compare_text
    (* Control quotas need only exact atom IDs and framing lengths, not a
       second copy of every long compatibility/witness sequence. *)
    fun control_compare ((a,b),(c,d)) = case compare_int(a,c) of
        EQUAL => compare_int(b,d) | order => order
    val controls = ref (dempty control_compare)
    val control_bytes = ref (0:IntInf.int)
    val control_count = ref 0
    fun check_control (c,s) = let
      fun normalized i = if i= ~1 orelse atom_text i="" then ~1 else i
      fun text i = if i= ~1 then "" else atom_text i
      val key = (normalized c,normalized s)
    in if dmem key (!controls) then () else let
      fun framed value = IntInf.fromInt(size value+
        decimal_width(size value)+1)
      val amount = framed "control"+framed(text (#1 key))+
        framed(text (#2 key))
      val _ = if !control_count<8192 andalso
        amount<=16777216- !control_bytes then () else
        raise CodecFailure (Resource "control")
      val temporary = 128*(2*ceil_log2(!control_count+1)+2)
      val _ = reserve (192+temporary)
      val _ = controls := dadd key () (!controls)
      val _ = V2Syntax.release meter temporary
      val _ = control_bytes := !control_bytes+amount
      val _ = control_count := !control_count+1
    in () end end
    fun descriptor compatibility schema =
      case #find descriptor_sources (compatibility,schema) of
          SOME id => id
        | NONE => let
            val c = atom compatibility
            val s = atom schema
            val candidate = {compatibility=c,schema=s,witness=NONE}
              :V2Syntax.descriptor
            val id = case #find descriptors candidate of SOME id => id
              | NONE => let
                  val _ = check_control(c,s)
                  val w = witness {compatibility=compatibility,schema=schema}
                  val w = Option.map (fn value => let val id=atom value
                    in check_control(id,~1); id end) w
                in #intern descriptors 0 128 (fn () =>
                  {compatibility=c,schema=s,witness=w}) end
            val _ = #remember descriptor_sources ((compatibility,schema),id)
          in id end

    datatype local_ref = TypeRef of int | TermRef of int
    (* A canonical local goal-dag already lists its nodes in first-use
       postorder. Processing that list in order preserves the global order,
       including when an entire earlier subtree is shared with another goal. *)
    fun goal wire = case #find goal_sources wire of
        SOME id => id
      | NONE => with_fields "goal-dag" 3 wire (fn parts =>
        case parts of [definitions,hypotheses,conclusion] =>
          with_fields "nodes" 4194304 definitions (fn definitions => let
            val count = length definitions
            val _ = V2Syntax.cells meter count 8
            val refs = Array.array(count,~1)
            val next = ref 0
            fun previous wire = let val n=span_nat wire
              in if n < !next then let val value=Array.sub(refs,n)
                   in if value mod 2=0 then TypeRef(value div 2)
                      else TermRef(value div 2) end
                 else fail "forward local reference" end
            fun typ wire = case previous wire of TypeRef id => id
              | TermRef _ => fail "local type reference"
            fun term wire = case previous wire of TermRef id => id
              | TypeRef _ => fail "local term reference"
            fun define wire = let
              val value = let
                  (* Nodes have varying tags; scan once, with the same bounded
                     frame discipline as tagged containers. *)
                  val n = ref 0
                  val _ = reserve 32
                  fun field (owner,start,len) = let
                    val _ = step ()
                    val _ = if !n <= 4194307 then ()
                      else resource "node fields"
                    val _ = n := !n+1
                    val _ = reserve 128
                  in {owner=owner,start=start,len=len}:frame_span end
                  val fields = scan_frames field wire
                  fun tag t = span_text t
                  val value = case fields of
                      [t,name] => if tag t="v" then let
                        val name=atom_span name
                      in TypeRef (#intern types (#len wire) 128
                        (fn () => V2Syntax.Var name)) end
                      else fail "node shape"
                    | t::thy::name::args => if tag t="t" then let
                        val thy=atom_span thy
                        val name=atom_span name
                        val args=map typ args
                      in TypeRef (#intern types (#len wire)
                        (160+8*length args) (fn () =>
                          V2Syntax.Oper(thy,name,Vector.fromList args))) end
                      else (case fields of
                          [t,name,ty] => if tag t="F" then let
                            val name=atom_span name val ty=typ ty
                          in TermRef (#intern terms (#len wire) 128
                            (fn () => V2Syntax.Free(name,ty))) end
                          else if tag t="B" then let
                            val index=span_nat name val ty=typ ty
                          in TermRef (#intern terms (#len wire) 128
                            (fn () => V2Syntax.Bound(index,ty))) end
                          else if tag t="A" then let
                            val f=term name val x=term ty
                          in TermRef (#intern terms (#len wire) 128
                            (fn () => V2Syntax.Apply(f,x))) end
                          else if tag t="L" then let
                            val t=typ name val body=term ty
                          in TermRef (#intern terms (#len wire) 128
                            (fn () => V2Syntax.Abs(t,body))) end
                          else fail "node shape"
                        | [t,thy,name,ty] => if tag t="C" then let
                            val thy=atom_span thy val name=atom_span name
                            val ty=typ ty
                          in TermRef (#intern terms (#len wire) 128
                            (fn () => V2Syntax.Const(thy,name,ty))) end
                          else fail "node shape"
                        | _ => fail "node shape")
                    | _ => fail "node shape"
                  val _ = V2Syntax.release meter (32+128* !n)
                in value end
              val encoded = case value of TypeRef i => 2*i | TermRef i => 2*i+1
              val _ = Array.update(refs,!next,encoded)
            in next := !next+1 end
            val _ = app define definitions
            fun root wire = let val n=span_nat wire
              in if n<count andalso Array.sub(refs,n) mod 2=1 then
                   Array.sub(refs,n) div 2 else fail "goal term" end
            val id = with_fields "hyp" 4194304 hypotheses (fn fields => let
              val hs = map root fields
              val c = root conclusion
            in #intern goals (#len wire) (160+8*length hs) (fn () =>
              {hypotheses=Vector.fromList hs,conclusion=c}:V2Syntax.goal)
            end)
            val _ = #remember goal_sources (wire,id)
            val _ = V2Syntax.release meter (32+8*count)
          in id end)
        | _ => fail "goal shape")

    fun binding did compatibility wire = let
      val cid = atom compatibility
    in case #find binding_sources (cid,wire) of SOME id => id
      | NONE => with_fields "saved-premise" 3 wire (fn parts =>
          case parts of [c,name,statement] => let
            val _ = if span_compare(c,view compatibility)=EQUAL andalso
              #len name>0 then () else fail "saved compatibility/name"
            val name = atom_span name
            val g = goal statement
            val id = #intern bindings (#len wire) 128 (fn () =>
              {descriptor=did,name=name,goal=g}:V2Syntax.binding)
            val _ = #remember binding_sources ((cid,wire),id)
          in id end | _ => fail "saved shape") end
    fun document ({key,compatibility,schema,subject_fact,features}:document) =
      let val key=identity_text key
          val subject_fact=Option.map identity_text subject_fact
      in case #find document_sources key of
          SOME (id,old_features) => if old_features=features then id
            else fail "document feature disagreement"
        | NONE => let
          val did = descriptor compatibility schema
          val id = with_fields "document" 4 (view key) (fn parts =>
            case parts of [c,s,subject,raw] => let
              val _ = if span_compare(c,view compatibility)=EQUAL andalso
                span_compare(s,view schema)=EQUAL then () else
                fail "document descriptor"
              val subject = let
                val tag = case subject_fact of NONE => "anonymous"
                  | SOME _ => "saved"
              in with_fields tag 1 subject (fn parts => case parts of
                  [statement] => (case subject_fact of
                      NONE => V2Syntax.Anonymous(goal statement)
                    | SOME expected =>
                        if span_compare(statement,view expected)=EQUAL then
                          V2Syntax.Saved(binding did compatibility statement)
                        else fail "saved subject")
                | _ => fail "subject shape") end
              val _ = if ordered Int.compare features andalso
                length features<= #features limits then () else
                fail "numeric features"
            in with_fields "features" (#features limits) raw (fn values =>
              if not (ordered span_compare values) then
                fail "raw feature order"
              else let
                val ids = map atom_span values
                val amount = 192+8*(length ids+length features)
                val id = #intern documents (size key) amount (fn () =>
                  {descriptor=did,subject=subject,
                   raw=V2Syntax.OwnedRefs(Vector.fromList ids),
                    features=Vector.fromList features}:V2Syntax.document)
                val prior = #features (#sub documents id)
                fun agrees i [] = i=Vector.length prior
                  | agrees i (f::rest) = i<Vector.length prior andalso
                      compare_int(f,Vector.sub(prior,i))=EQUAL andalso
                      agrees (i+1) rest
                val _ = if agrees 0 features then () else
                  fail "document feature disagreement"
              in id end) end
            | _ => fail "document shape")
          (* Features and source strings are borrowed from the input state. *)
          val _ = #remember document_sources (key,(id,features))
        in id end end
    val total_incidences = ref 0
    val total_bytes = ref 0
    fun row (_,e:entry,()) = let
      val _ = step ()
      val Observation {document=doc,premises,provenance,
                       incidences,...} = #observation e
      val bytes = 8*(1+length premises)
      val _ = if length premises<=20 andalso incidences>=0 andalso
        incidences<= #incidences limits andalso
        incidences<= #total_incidences limits- !total_incidences then ()
        else resource "row bounds"
      val _ = total_incidences := !total_incidences+incidences
      val _ = if bytes<= #payload_bytes limits- !total_bytes then
        total_bytes := !total_bytes+bytes else resource "payload bytes"
      val d = document doc
      val did = descriptor (#compatibility doc) (#schema doc)
      val ps = map (binding did (#compatibility doc) o view o identity_text)
        premises
      val n = Redblackmap.numItems (#provenance e)
      val _ = if n<=4194304 then () else resource "provenance count"
      val _ = V2Syntax.cells meter n 96
      val origins = dlist (#provenance e)
      val _ = if dmem provenance (#provenance e) then () else
        raise CodecFailure (Internal "representative provenance")
      val os = map (atom o #1) origins
      val representative = atom provenance
      val temporary = 192+8*(length ps+length os)
      val _ = reserve temporary
      val value = {document=d,premises=Vector.fromList ps,
        origins=Vector.fromList os,representative=representative,
        bytes=bytes,incidences=incidences}:V2Syntax.row
      val _ = wire_bytes (24+4*(length ps+length os))
      val _ = ignore (#push rows value)
      val _ = V2Syntax.release meter temporary
      val _ = V2Syntax.release meter (32+96*n)
    in () end
    val count = Redblackmap.numItems observations
    val _ = if count<= #observations limits then () else
      resource "observation count"
    val _ = Redblackmap.foldl row () observations
    val _ = app (fn f => f ())
      [#close_index atoms,#close_index descriptors,#close_index types,
       #close_index terms,#close_index goals,#close_index bindings,
       #close_index documents,#close descriptor_sources,#close goal_sources,
       #close binding_sources,#close document_sources]
    val _ = controls := dempty control_compare
    val _ = V2Syntax.release meter (192* !control_count)
    (* Sort authoritative atoms in place. Other records retain original atom
       IDs and are translated only while writing; no second arena is built. *)
    val na = #length atoms ()
    fun swap (i,j) = let
      val _ = step ()
      val a = #sub atoms i and b = #sub atoms j
    in #update atoms (i,b); #update atoms (j,a) end
    fun less (i,j) = compare_text(atom_text i,atom_text j)=LESS
    fun sift root stop = let val child=2*root+1 in
      if child>=stop then () else let
        val greater = if child+1<stop andalso less(child,child+1)
          then child+1 else child
      in if less(root,greater) then
           (swap(root,greater); sift greater stop) else () end end
    fun heap i = if i<0 then () else (sift i na; heap (i-1))
    fun sorted last = if last<=0 then () else
      (swap(0,last); sift 0 last; sorted (last-1))
    val _ = heap (na div 2-1)
    val _ = sorted (na-1)
    (* CRC needs its existing 4096-byte mandatory table after body writing.
       An optional remap must leave that known temporary allocation room. *)
    val V2Syntax.Meter {scratch,...} = meter
    val remap_room = IntInf.fromInt(V2Syntax.scratch_limit- !scratch-4096)
    val remap_bytes = 32+8*IntInf.fromInt na
    val mapping = ref (if remap_bytes<=remap_room andalso
        V2Syntax.optional_cells meter na 8 then
        SOME (Array.array(na,0)) else NONE)
    val mapping_charge = if Option.isSome (!mapping) then 32+8*na else 0
    fun fill i = if i=na then () else
      (step ();
       case !mapping of NONE => () | SOME values =>
         (Array.update(values,#original (#sub atoms i),i); fill (i+1)))
    val _ = fill 0
    fun atom_id original = let
      val _ = V2Syntax.reference na original
      fun find i = if i=na then
          raise CodecFailure (Internal "atom remap")
        else (step ();
          if #original (#sub atoms i)=original then i else find (i+1))
    in case !mapping of SOME values => Array.sub(values,original)
      | NONE => find 0 end
    fun close () =
      (mapping := NONE; V2Syntax.release meter mapping_charge;
       app (fn f => f ())
        [#discard atoms,#discard descriptors,#discard types,#discard terms,
         #discard goals,#discard bindings,#discard documents,#discard rows])
  in V2Encoding {atoms= #view atoms (),descriptors= #view descriptors (),
      types= #view types (),terms= #view terms (),goals= #view goals (),
      bindings= #view bindings (),documents= #view documents (),
      rows= #view rows (),atom_id=atom_id,bytes= !physical,
      meter=meter,close=close} end

  (* One checked output buffer; the tables remain authoritative throughout. *)
  fun serialize_v2 (V2Encoding
      {atoms,descriptors,types,terms,goals,bindings,documents,rows,
       atom_id,bytes,meter,close}) = let
    val _ = if bytes>=52 andalso bytes<=limit then () else
      raise CodecFailure (Resource "wire")
    (* The same fixed CRC table reservation as checksum_view. *)
    val _ = V2Syntax.reserve meter 4096
    val result = Exn.capture (fn () => let
      val _ = spend_bytes bytes
      val buffer = CharArray.array(bytes,#"\000")
      val position = ref 0
      fun room n = if n>=0 andalso n<=bytes- !position then () else
        raise CodecFailure (Internal "v2 serialize bounds")
      fun put c = (room 1; CharArray.update(buffer,!position,c);
                   position := !position+1)
      fun literal text = let
        val n = size text
        val _ = room n
        val _ = CharArray.copyVec {src=text,dst=buffer,di= !position}
      in position := !position+n end
      fun word n =
        if n<0 orelse IntInf.fromInt n>(4294967295 : IntInf.int) then
          raise Fail "word"
        else (room 4;
          put (Char.chr(n div 16777216));
          put (Char.chr((n div 65536) mod 256));
          put (Char.chr((n div 256) mod 256));
          put (Char.chr(n mod 256)))
      fun atom i = word (atom_id i)
      fun text value = (word (size value); literal value)
      fun vector write values =
        (word (Vector.length values); Vector.app write values)
      fun table write ({length,sub} : 'a encoding_table) = let
        val _ = word length
        fun loop i = if i=length then () else
          (write (sub i); loop (i+1))
      in loop 0 end
      (* Word magnitude also represents abs(Int.minInt) without Int overflow.
         Decimal feature text keeps Int.toString's canonical '~' spelling. *)
      fun signed n = let
        val negative = n<0
        val magnitude = if negative then Word.-(0w0,Word.fromInt n)
                        else Word.fromInt n
        fun digits value = if value<0w10 then 1 else
          1+digits (Word.div(value,0w10))
        val count = digits magnitude + (if negative then 1 else 0)
        val _ = word count
        val _ = room count
        val start = !position
        val first = start+(if negative then 1 else 0)
        val _ = if negative then put #"~" else ()
        fun emit i value =
          if i<first orelse i>=bytes then
            raise CodecFailure (Internal "v2 decimal bounds")
          else (CharArray.update(buffer,i,
              Char.chr(48+Word.toInt(Word.mod(value,0w10))));
            if i=first then () else emit (i-1) (Word.div(value,0w10)))
        val _ = emit (start+count-1) magnitude
      in position := start+count end
      fun descriptor ({compatibility,schema,witness}:V2Syntax.descriptor) =
        (atom compatibility; atom schema;
         case witness of NONE => word 0
           | SOME id => (word 1; atom id))
      fun typ (V2Syntax.Var n) = (word 0; atom n)
        | typ (V2Syntax.Oper(thy,name,args)) =
            (word 1; atom thy; atom name; vector word args)
      fun term (V2Syntax.Free(n,t)) = (word 0; atom n; word t)
        | term (V2Syntax.Bound(n,t)) = (word 1; word n; word t)
        | term (V2Syntax.Const(thy,name,t)) =
            (word 2; atom thy; atom name; word t)
        | term (V2Syntax.Apply(f,x)) = (word 3; word f; word x)
        | term (V2Syntax.Abs(t,b)) = (word 4; word t; word b)
      fun goal ({hypotheses,conclusion}:V2Syntax.goal) =
        (vector word hypotheses; word conclusion)
      fun binding ({descriptor,name,goal}:V2Syntax.binding) =
        (word descriptor; atom name; word goal)
      fun document ({descriptor,subject,raw,features}:V2Syntax.document) =
        (word descriptor;
         (case subject of V2Syntax.Anonymous g => (word 0; word g)
           | V2Syntax.Saved b => (word 1; word b));
         word (V2Syntax.refs_length raw);
         V2Syntax.refs_app meter atom raw; vector signed features)
      fun row ({document,premises,origins,representative,bytes,incidences}
          :V2Syntax.row) =
        (word document; vector word premises; vector atom origins;
         atom representative; word bytes; word incidences)
      val _ = literal "HHDLTA02"
      val _ = word (bytes-20)
      val _ = table (fn ({text=value,...}:encoding_atom) => text value) atoms
      val _ = table descriptor descriptors
      val _ = table typ types
      val _ = table term terms
      val _ = table goal goals
      val _ = table binding bindings
      val _ = table document documents
      val _ = table row rows
      val prefix = bytes-8
      val _ = if !position=prefix then () else
        raise CodecFailure (Internal "v2 serialize planned size")
      val crc_table = Vector.tabulate (256,fn n => let
        fun bits 0 w = w
          | bits k w = bits (k-1) (Word32.xorb(Word32.>>(w,0w1),
              if Word32.andb(w,0w1)=0w0 then 0w0 else 0wxedb88320))
      in bits 8 (Word32.fromInt n) end)
      fun crc i w = if i=prefix then Word32.notb w else let
        val c = Char.ord(CharArray.sub(buffer,i))
        val k = Word32.toInt(Word32.andb
          (Word32.xorb(w,Word32.fromInt c),0wxff))
      in crc (i+1) (Word32.xorb(Word32.>>(w,0w8),
           Vector.sub(crc_table,k))) end
      val checksum = crc 0 0wxffffffff
      fun hexadecimal shift = if shift<0 then () else let
        val digit = Word32.toInt(Word32.andb
          (Word32.>>(checksum,Word.fromInt shift),0wxf))
      in put (Char.chr(if digit<10 then 48+digit else 87+digit));
         hexadecimal (shift-4) end
      val _ = hexadecimal 28
      val _ = if !position=bytes then () else
        raise CodecFailure (Internal "v2 serialize final size")
      val _ = spend_bytes bytes
    in CharArray.vector buffer end) ()
    val _ = V2Syntax.release meter 4096
    val wire = Exn.release result
    val _ = close ()
  in wire end

  fun encode_v2 witness state = phase "v2" (fn () =>
    serialize_v2 (build_v2 (V2Syntax.new_meter ()) witness state))

  (* Counter cells are semantic data, exactly as in the single-map builder.
     Optional bucket/merge metadata shares the owner's existing scratch meter.
     It cannot be evicted: buckets are the sole authority after promotion.
     No mandatory reserve occurs between the first increment and close. *)
  (* One borrowed sorted feature list per admitted observation/premise (plus
     first-activated DF document). The existing DF counter ref owns this
     optional, non-evictable plan. Row counters retain only a native ID. *)
  val test_batch_make_probe=ref(fn()=>())
  val test_batch_step_noop=fn()=>()
  val test_batch_step_probe=ref test_batch_step_noop
  val test_owned_step_old=ref false
  val test_owned_step_df=ref 0
  val test_owned_step_counts=ref 0
  val test_batch_trace=ref(NONE:int list ref option)
  val test_batch_admitted=ref 0
  val test_disable_count_batches=ref false
  type numeric_batches =
    {heads:int array,features:int list array,next:int array,used:int ref,
     cursors:int list array,heap:int array,charge:int}
  val test_counter_tree = ref false
  val test_counter_promotions = ref 0
  val test_counter_frequency_owned = ref false
  val test_counter_rebuild_probe = ref (fn () => ())
  val test_counter_cleanup = ref ([] : (int * int) list)
  fun test_counter_scratch NONE = 0
    | test_counter_scratch (SOME (V2Syntax.Meter {scratch,...})) = !scratch
  val test_active_numeric_live = ref 0
  datatype numeric_counter = NumericTree of (int,int ref) Redblackmap.dict
    | NumericUniform of {features:int list,total:int ref}
    | NumericFixed of (int,int ref) Redblackmap.dict
    | NumericBuckets of
        {buckets:(int,int ref) Redblackmap.dict array,
         heads:(int * int ref) list array,heap:int array,
         used:int ref,grow:bool ref,charge:int}
    | NumericDeferred of int
    | NumericBatchPending of int
    | NumericBatchOwner of numeric_batches
    | NumericClosed
    | NumericCellHints of {core:numeric_counter,keys:int array,
        cells:int ref option array,charge:int,live:int ref}
  val test_hint_hits = ref 0
  val test_hint_writes = ref 0
  val test_hint_reclaims = ref 0
  val test_hint_publish = ref (fn () => ())
  type count_hint_pool = {enabled:bool ref,live:int ref}
  fun numeric_core counter = case !counter of
      NumericCellHints {core,...} => core | core => core
  (* Always write the canonical row ref, never a detached inner ref.
     This helper cannot call a callback or return a hint-array alias. *)
  fun set_numeric_core counter core = case !counter of
      NumericCellHints {keys,cells,charge,live,...} =>
        counter := NumericCellHints
          {core=core,keys=keys,cells=cells,charge=charge,live=live}
    | _ => counter := core
  fun take_numeric_hints counter = case !counter of
      NumericCellHints {core,charge,live,...} =>
        (counter := core; live := !live-charge; charge)
    | _ => 0
  fun clear_numeric_hints meter counter =
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn _ => let
        (* The take callee unwinds before its arrays/header fee is reused. *)
        val charge = take_numeric_hints counter
        val _ = if charge=0 then () else case meter of
            SOME meter => V2Syntax.release meter charge
          | NONE =>
              raise CodecFailure (Internal "unmetered cell hints")
      in charge end)
  (* One extra cleanup scan at most: pressure disables admission for this
     publication; normal finish sees zero after such a scan. P is bounded
     by checked binding/row input, not feature products. Like the existing
     counter close pass, this is input-linear ownership cleanup, with no
     semantic step debit or new work-limit failure. *)
  fun finish_numeric_hints (pool:count_hint_pool) meter visit =
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn _=>if !(#live pool)=0 then () else
        (visit (fn counter=>ignore(clear_numeric_hints meter counter));
         if !(#live pool)=0 then () else
           raise CodecFailure (Internal "cell hint account")))
  fun reclaim_numeric_hints (pool:count_hint_pool) meter visit () =
    if not(!(#enabled pool)) then () else
      (test_hint_reclaims:= !test_hint_reclaims+1;
       #enabled pool:=false;finish_numeric_hints pool meter visit)
  fun numeric_hint_capacity counter = case !counter of
      NumericCellHints {keys,...} => Array.length keys | _ => 0
  fun new_numeric_counter () = ref (NumericTree (dempty Int.compare))
  val test_uniform_enabled = ref true
  val test_uniform_created = ref 0
  val test_uniform_promoted = ref 0
  fun new_uniform_counter features total =
    (test_uniform_created := !test_uniform_created+1;
     ref (NumericUniform {features=features,total=total}))
  fun counter_position width key = Word.toInt (Word.andb
    (Word.xorb (Word.fromInt key,Word.>>(Word.fromInt key,0w16)),
     Word.fromInt (width-1)))
  (* Three arrays: 24B+96. Conservative MAP wrappers: 64B. K=1024
     covers the bucket record, count ref, capture/result and heap state.
     Rebuilding additionally holds 96U copied nodes and 512H+64 for
     traversal, insert/rotation frontiers and their MAP wrappers. *)
  fun counter_metadata width = 88 * IntInf.fromInt width + 1120
  fun counter_height count = let
    fun loop power height = if power>=count+1 then 2*height+2
      else loop (2*power) (height+1)
  in loop 1 0 end
  fun counter_replacement reclaim original meter counter = let
    val (width,count,obsolete) = case numeric_core counter of
        NumericTree table => (1,Redblackmap.numItems table,0)
      | NumericBuckets {buckets,used,charge,...} =>
          (Array.length buckets,!used,charge)
      | NumericUniform _ =>
          raise CodecFailure (Internal "uniform counter growth")
      | NumericFixed _ => raise CodecFailure (Internal "fixed counter growth")
      | NumericClosed => raise CodecFailure (Internal "closed counter")
      | NumericBatchPending _ =>
          raise CodecFailure (Internal "pending numeric batch")
      | NumericDeferred _ =>
          raise CodecFailure (Internal "deferred numeric counter")
      | NumericBatchOwner _ =>
          raise CodecFailure (Internal "numeric batch owner")
      | NumericCellHints _ =>
          raise CodecFailure (Internal "nested cell hints")
    val next = 2*width
    val permanent = counter_metadata next
    val temporary = 96*IntInf.fromInt count +
      512*IntInf.fromInt(counter_height count)+64
    val needed = permanent+temporary
  in if count<=2*width orelse count<4 then NONE else let
    val V2Syntax.Meter {scratch,peak,...} = meter
    val _ = if needed>IntInf.fromInt(V2Syntax.scratch_limit- !scratch)
      then reclaim () else ()
  in if needed>IntInf.fromInt(V2Syntax.scratch_limit- !scratch) then NONE
    else let
      val amount = IntInf.toInt needed
      val _ = scratch := !scratch+amount
      val _ = peak := Int.max(!peak,!scratch)
      val built = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => let
        val buckets = Array.tabulate(next,fn _ => dempty Int.compare)
        val heads = Array.array(next,[] : (int * int ref) list)
        val heap = Array.array(next,0)
        fun move (f,n,()) = let
          val _ = (!test_counter_rebuild_probe) ()
          val i = counter_position next f
        in Array.update(buckets,i,dadd f n (Array.sub(buckets,i))) end
        val _ = case numeric_core counter of
            NumericTree table => Redblackmap.foldl move () table
          | NumericBuckets {buckets=old,...} => Array.app
              (fn table => Redblackmap.foldl move () table) old
          | NumericUniform _ =>
              raise CodecFailure (Internal "uniform counter growth")
          | NumericFixed _ =>
              raise CodecFailure (Internal "fixed counter growth")
          | NumericClosed => raise CodecFailure (Internal "closed counter")
          | NumericBatchPending _ =>
          raise CodecFailure (Internal "pending numeric batch")
      | NumericDeferred _ =>
              raise CodecFailure (Internal "deferred numeric counter")
          | NumericBatchOwner _ =>
              raise CodecFailure (Internal "numeric batch owner")
          | NumericCellHints _ =>
              raise CodecFailure (Internal "nested cell hints")
        val charge = IntInf.toInt permanent
      in NumericBuckets {buckets=buckets,heads=heads,heap=heap,
           used=ref count,grow=ref true,charge=charge} end)) ()
    in case built of
        Exn.Exn error => (V2Syntax.release meter amount; Exn.reraise error)
      | Exn.Res replacement => SOME
          (replacement,obsolete+IntInf.toInt temporary)
    end
  end end
  fun counter_growth_due counter = case numeric_core counter of
      NumericTree table => Redblackmap.numItems table>=4
    | NumericBuckets {buckets,used,grow,...} =>
        !grow andalso !used>2*Array.length buckets
    | _ => false
  fun grow_numeric_counter reclaim NONE _ = ()
    | grow_numeric_counter reclaim (SOME meter) counter =
        if not(counter_growth_due counter) then () else
        (* Replacement's borrowed old maps are out of scope before swap. *)
        Thread_Attributes.with_attributes
          Thread_Attributes.no_interrupts (fn original =>
            case counter_replacement reclaim original meter counter of NONE =>
                (* Replay only retains more metadata until freeze. A failed
                   growth cannot fit later; keep its balanced authority. *)
                (case numeric_core counter of NumericTree table =>
                    set_numeric_core counter (NumericFixed table)
                  | NumericBuckets {grow,...} => grow := false
                  | _ => ())
            | SOME (replacement,release) =>
                let val old_charge = case numeric_core counter of
                  NumericBuckets {charge,...} => charge
                | _ => 0
                val new_charge = case replacement of
                  NumericBuckets {charge,...} => charge
                | _ => 0
              in set_numeric_core counter replacement;
                 V2Syntax.release meter release;
                 test_active_numeric_live :=
                   !test_active_numeric_live+
                   new_charge-old_charge;
                 test_counter_promotions :=
                   !test_counter_promotions+1 end)
  fun increment_numeric_cell reclaim meter counter f = let
    fun increment table = case Redblackmap.peek(table,f) of
        SOME n => (n := !n+1; (n,NONE))
      | NONE => let val n=ref 1 in (n,SOME(dadd f n table)) end
    val (cell,added) = case numeric_core counter of
        NumericTree table => (case increment table of (n,NONE)=>(n,false)
          | (n,SOME next) =>
              (set_numeric_core counter (NumericTree next); (n,true)))
      | NumericFixed table => (case increment table of (n,NONE)=>(n,false)
          | (n,SOME next) =>
              (set_numeric_core counter (NumericFixed next); (n,true)))
      | NumericBuckets {buckets,used,...} => let
          val i = counter_position (Array.length buckets) f
        in case increment (Array.sub(buckets,i)) of (n,NONE)=>(n,false)
          | (n,SOME next) => (Array.update(buckets,i,next);
              used := !used+1; (n,true)) end
      | NumericUniform _ =>
          raise CodecFailure (Internal "uniform scalar increment")
      | NumericClosed => raise CodecFailure (Internal "closed counter")
      | NumericBatchPending _ =>
          raise CodecFailure (Internal "pending numeric batch")
      | NumericDeferred _ =>
          raise CodecFailure (Internal "deferred numeric counter")
      | NumericBatchOwner _ =>
          raise CodecFailure (Internal "numeric batch owner")
      | NumericCellHints _ =>
          raise CodecFailure (Internal "nested cell hints")
    val _ = if added then grow_numeric_counter reclaim meter counter else ()
  in cell end
  fun no_counter_reclaim () = ()
  fun increment_numeric_counter meter counter f =
    ignore(increment_numeric_cell no_counter_reclaim meter counter f)
  (* Only admitted compact bulk rows use a uniform counter. Its features
     are borrowed from a checked document and its total is the same semantic
     cell owned by that premise's row. Exact ordered equality, including an
     empty list, is the only value test. A pointer hit merely avoids it.
     Each update still pays the ordinary per-feature restore work in order.
     The first update prepays one deferred seed/publication traversal; later
     equal updates pay their linear comparisons from their own feature work.
     Promotion visits the prior features once, never prior_total times. *)
  fun prepare_count_features prior_total counter incoming =
    case numeric_core counter of NumericUniform {features,...} =>
      if PolyML.pointerEq(features,incoming) orelse features=incoming then true
      else let
        val _ = test_uniform_promoted := !test_uniform_promoted+1
        val table = foldl (fn (f,t) => dadd f (ref prior_total) t)
          (dempty Int.compare) features
        val _ = set_numeric_core counter (NumericTree table)
      in false end
    | _ => false
  fun increment_count_features meter prior_total cells fs = let
    fun feature f = let
      val _ = (!test_active_probe) ()
      val _ = (!codec_restore_step) 50
    in increment_numeric_counter meter cells f;
                    (case numeric_core cells of NumericBuckets _ =>
                       test_counter_frequency_owned := true
                     | _ => ()) end
  in if prepare_count_features prior_total cells fs then
      List.app (fn _ => ((!test_active_probe) (); (!codec_restore_step) 50)) fs
    else List.app feature fs end
  (* Two arrays plus live SOME cells: at most32C bytes. The48C fee
     includes replacement/assignment frontiers;1024 covers both wrapper
     versions, factories and cleanup. Arrays are only positional hints. *)
  fun ensure_numeric_hints reclaim (pool:count_hint_pool)
      meter counter count =
    if not(!(#enabled pool)) then () else
    if (case numeric_core counter of NumericUniform _=>true
      | NumericClosed=>true | NumericCellHints _=>true | _=>false) then ()
    else if count<0 orelse count> #features limits then reclaim ()
    else if count<=numeric_hint_capacity counter then () else let
      val admitted=Thread_Attributes.with_attributes
        Thread_Attributes.no_interrupts (fn original=>let
          val _ = clear_numeric_hints (SOME meter) counter
          val charge=1024+48*count
        in if not(V2Syntax.optional_cells meter (charge-32) 1) then false
          else let
            val built=Exn.capture(fn()=>Thread_Attributes.with_attributes
              original (fn _=>
                NumericCellHints {core=numeric_core counter,
                  keys=Array.array(count,0),cells=Array.array(count,NONE),
                  charge=charge,live= #live pool})) ()
          in case built of Exn.Exn error =>
              (V2Syntax.release meter charge; Exn.reraise error)
            | Exn.Res value => (counter:=value;
                #live pool := !(#live pool)+charge; true) end
        end)
    in if admitted then () else reclaim () end
  fun increment_hint counter i f = case !counter of
      NumericCellHints {core,keys,cells,...} =>
        (case core of NumericUniform _=>false | NumericClosed=>false
          | NumericCellHints _=>false
          | _ => if i<0 orelse i>=Array.length keys then false else
              if Array.sub(keys,i)<>f then false else
                case Array.sub(cells,i) of NONE=>false | SOME n=>
                  (test_hint_hits:= !test_hint_hits+1;n:= !n+1;true))
    | _ => false
  fun publish_hint keys cells i f cell = let
    val _ = test_hint_writes:= !test_hint_writes+1
    val saved=SOME cell
    (* Allocate first, then invalidate before changing the key. Even an
       exceptional interrupted publication cannot pair a new key/old cell. *)
    val _ = Array.update(cells,i,NONE)
    val _ = Array.update(keys,i,f)
    val _ = (!test_hint_publish) ()
  in Array.update(cells,i,saved) end
  val test_nohint_remembers=ref 0
  fun remember_hint counter i f cell =
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn _=>(test_nohint_remembers:= !test_nohint_remembers+1;
        case !counter of
        NumericCellHints {core,keys,cells,...} =>
          (case core of NumericUniform _=>() | NumericClosed=>()
            | NumericCellHints _=>()
            | _ => if i<0 orelse i>=Array.length keys then () else
                case Array.sub(cells,i) of
                    SOME old=>if Array.sub(keys,i)=f andalso
                        PolyML.pointerEq(old,cell) then () else
                      publish_hint keys cells i f cell
                  | NONE=>publish_hint keys cells i f cell)
      | _ => ()))
  fun increment_cached_features reclaim (pool:count_hint_pool)
      meter prior_total counter fs = let
    val invalid=case numeric_core counter of NumericUniform _=>true
      | NumericClosed=>true | _=>false
    val _ = if invalid then
      ignore(clear_numeric_hints (SOME meter) counter) else ()
  in if prepare_count_features prior_total counter fs then
      List.app (fn _=>(!codec_restore_step) 50) fs
    else let
      val _ = ensure_numeric_hints reclaim pool meter counter (length fs)
      fun feature [] _ = () | feature(f::rest) i = let
        val _ = (!codec_restore_step) 50
        (* A callback can clear a hint or close a counter. Check the CURRENT
           authority kind; a hint never bypasses its ordinary error. *)
        val invalid=case numeric_core counter of NumericUniform _=>true
          | NumericClosed=>true | _=>false
        val _ = if invalid then
          ignore(clear_numeric_hints (SOME meter) counter) else ()
        (* Growth may reclaim hints, but never installs them. An ordinary
           counter therefore has nothing to publish after this increment.
           Keep the hinted miss's protected, current-owner reacquisition. *)
        val _ = case !counter of NumericCellHints _ =>
            if increment_hint counter i f then () else let
              val cell=increment_numeric_cell reclaim (SOME meter) counter f
          val _=case numeric_core counter of NumericBuckets _ =>
            test_counter_frequency_owned:=true | _=>()
            in remember_hint counter i f cell end
          | _ => ignore(increment_numeric_cell reclaim
              (SOME meter) counter f)
      in feature rest (i+1) end
    in feature fs 0 end end
  fun ordered_numeric_counter counter = case !counter of
      NumericUniform {features,total} => map (fn f => (f,!total)) features
    | NumericCellHints _ =>
        raise CodecFailure (Internal "unstripped cell hints")
    | NumericTree table => map (fn (f,n) => (f,!n)) (dlist table)
    | NumericFixed table => map (fn (f,n) => (f,!n)) (dlist table)
    | NumericClosed => raise CodecFailure (Internal "closed counter")
    | NumericBatchPending _ =>
          raise CodecFailure (Internal "pending numeric batch")
      | NumericDeferred _ =>
        raise CodecFailure (Internal "deferred numeric counter")
    | NumericBatchOwner _ =>
        raise CodecFailure (Internal "numeric batch owner")
    | NumericBuckets {buckets,heads,heap,...} => let
        val active = ref 0
        fun key i = case Array.sub(heads,i) of (f,_)::_ => f
          | [] => raise CodecFailure (Internal "empty counter head")
        fun less (i,j) = Int.compare(key i,key j)=LESS
        fun up position value = if position=0 then
            Array.update(heap,0,value)
          else let val parent=(position-1) div 2
                   val old=Array.sub(heap,parent)
            in if less(value,old) then
                (Array.update(heap,position,old); up parent value)
               else Array.update(heap,position,value) end
        fun prepare i = if i=Array.length buckets then () else let
          val values = dlist (Array.sub(buckets,i))
          val _ = Array.update(heads,i,values)
          val _ = if null values then () else
            (up (!active) i; active := !active+1)
        in prepare (i+1) end
        fun down position value = let val child=2*position+1 in
          if child>= !active then Array.update(heap,position,value)
          else let
            val right=child+1
            val child=if right< !active andalso
              less(Array.sub(heap,right),Array.sub(heap,child))
              then right else child
            val old=Array.sub(heap,child)
          in if less(old,value) then
              (Array.update(heap,position,old); down child value)
             else Array.update(heap,position,value) end
        end
        fun merge result = if !active=0 then rev result else let
          val i = Array.sub(heap,0)
          val (f,n,rest) = case Array.sub(heads,i) of
              (f,n)::rest => (f,n,rest)
            | [] => raise CodecFailure (Internal "empty counter head")
          val _ = Array.update(heads,i,rest)
          val _ = if null rest then
              (active := !active-1;
               if !active=0 then () else down 0 (Array.sub(heap,!active)))
            else down 0 i
        in merge ((f,!n)::result) end
        val _ = prepare 0
      in merge [] end
  (* The existing ordered pair list is common to both freeze paths. No new
     projection lists are made. In machine words, at most64 fixed words plus
     four per cell cover both vector construction buffers/final vectors;
     old final RB nodes alone require six per cell (header plus five fields).
     Thus64+4F<=6F selects Flat only for F>=32, independent of the workload.
     Cursor closures borrow existing pairs and retain no counter cells. *)
  fun freeze_count_frequencies entries = let
    val size=length entries
  in if size<32 orelse size>=Vector.maxLen then
      CountTree(Redblackmap.fromOrderedList Int.compare entries)
    else let
      val cursor=ref entries
      fun key _=case !cursor of []=>raise Fail "count freeze keys"
        | (key,_)::rest=>(cursor:=rest;key)
      val keys=Vector.tabulate(size,key)
      val _=cursor:=entries
      fun value _=case !cursor of []=>raise Fail "count freeze values"
        | (_,value)::rest=>(cursor:=rest;value)
      val values=Vector.tabulate(size,value)
    in CountFlat{keys=keys,values=values,patch=dempty Int.compare} end
  end
  fun numeric_batch_df counter = case !counter of
      NumericBatchOwner {heads,...}=>Array.length heads-1 | _=> ~1
  (* No callback or payload alias crosses this short protected append. *)
  fun append_numeric_batch counter id fs = if null fs then () else
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn _=>case !counter of NumericBatchOwner
          {heads,features,next,used,...}=>let
        val at= !used
        val _=if id>=0 andalso id<Array.length heads andalso
          at<Array.length features then () else
          raise CodecFailure(Internal "numeric batch capacity")
        val prior=Array.sub(heads,id)
        val _=Array.update(features,at,fs)
        val _=Array.update(next,at,prior)
        val _=Array.update(heads,id,at)
      in used:=at+1 end
    | _=>raise CodecFailure(Internal "closed numeric batch"))
  (* Heap construction is bottom-up O(C); C<=8192, so removal uses at most
     26 native comparisons per feature plus its equality aggregation. The
     original50 debit is still paid at its original update point. Empty
     contributions add no heap entry. Only the old ordered pair-list/reversal
     output frontier is allocated here; cursor tails/indices are prepaid. *)
  fun ordered_numeric_batch counter id = case !counter of
      NumericBatchOwner {heads,features,next,cursors,heap,...}=>let
        val active=ref 0
        fun gather at = if at<0 then () else let
          val fs=Array.sub(features,at)
          val _=if null fs then () else let val i= !active
            val _=if i<Array.length cursors then () else
              raise CodecFailure(Internal "numeric batch width")
            val _=Array.update(cursors,i,fs)
            val _=Array.update(heap,i,i)
          in active:=i+1 end
        in gather(Array.sub(next,at)) end
        val _=gather(Array.sub(heads,id))
        fun key i=case Array.sub(cursors,i) of f::_=>f
          | []=>raise CodecFailure(Internal "empty numeric batch cursor")
        fun less(i,j)=Int.compare(key i,key j)=LESS
        fun down position value = let val left=2*position+1 in
          if left>= !active then Array.update(heap,position,value)
          else let
            val right=left+1
            val child=if right< !active andalso
              less(Array.sub(heap,right),Array.sub(heap,left))
              then right else left
            val old=Array.sub(heap,child)
          in if less(old,value) then
              (Array.update(heap,position,old);down child value)
             else Array.update(heap,position,value) end
        end
        fun build i=if i<0 then ()
          else (down i (Array.sub(heap,i));build(i-1))
        val _=build(!active div 2-1)
        fun pop ()=let
          val i=Array.sub(heap,0)
        in case Array.sub(cursors,i) of
            []=>raise CodecFailure(Internal "numeric batch cursor")
          | f::rest=>let
              val _=Array.update(cursors,i,rest)
              val _=if null rest then
                  (active:= !active-1;
                   if !active=0 then ()
                   else down 0 (Array.sub(heap,!active)))
                else down 0 i
            in f end end
        fun merge prior n result = if !active=0 then
            rev((prior,n)::result)
          else let val f=pop() in
            if prior=f then merge prior (n+1) result
            else merge f 1 ((prior,n)::result) end
      in if !active=0 then [] else merge (pop()) 1 [] end
    | _=>raise CodecFailure(Internal "closed numeric batch")
  (* The take callee retires the sole payload before any fee is reusable. *)
  fun take_numeric_storage counter = let
    val charge=case !counter of NumericBuckets {charge,...}=>charge
      | NumericBatchOwner {charge,...}=>charge | _=>0
    val _=counter:=NumericClosed
  in charge end
  fun close_numeric_counter meter counter = let
    val _ = clear_numeric_hints meter counter
    val charge = take_numeric_storage counter
  in case meter of NONE => ()
    | SOME meter => (V2Syntax.release meter charge;
        test_active_numeric_live :=
          !test_active_numeric_live-charge) end

  (* Source IDs belong to one checked V2 binding table. No rebound ID or
     comparison result enters this memo. Its flags and transient factory
     metadata are optional and confined to the retained fold's lifetime.
     The fixed 1024 bytes conservatively cover the source getter, scoped
     registration/action factories, replay and bulk-build/fallback closures,
     and capture/cleanup cells without relying on compiler closure layout. *)
  val test_retained_plain = ref false
  val test_retained_closed = ref ([] : (int * int) list)
  val test_retained_begin = ref (fn () => ())
  val test_retained_rows = ref (fn (_ : int * int vector * string list) => ())
  fun with_retained_registration meter count source_ids action =
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn original => let
    val enabled = not (!test_retained_plain) andalso count>0 andalso
      count<=(V2Syntax.scratch_limit-1024) div 8 andalso
      V2Syntax.optional_cells meter (count+124) 8
    fun plain _ _ = register_premises
    val V2Syntax.Meter {scratch,...} = meter
    val initial = !scratch-(if enabled then 8*count+1024 else 0)
    val result = Exn.capture (fn () =>
      Thread_Attributes.with_attributes original (fn _ =>
        if not enabled then action plain else let
            val _ = (!test_retained_begin) ()
            val seen = Array.array(count,false)
            fun registration row expected ps prior = let
              val _ = if PolyML.pointerEq(ps,expected) then () else
                raise CodecFailure (Internal "retained premises")
              val ids = source_ids row
              val _ = (!test_retained_rows)
                (row,ids,map identity_text expected)
              val n = Vector.length ids
              fun visit ([],i,table,bytes) =
                    if i=n then (table,bytes) else
                      raise CodecFailure (Internal "retained source arity")
                | visit (p::rest,i,table,bytes) = let
                    val _ = if i<n then () else
                      raise CodecFailure (Internal "retained source arity")
                    val id = Vector.sub(ids,i)
                    val _ = if id>=0 andalso id<count then () else
                      raise CodecFailure (Internal "retained source ID")
                  in if Array.sub(seen,id) then
                      visit(rest,i+1,table,bytes)
                    else let
                      val (next,extra) = register_premises [p] table
                      val total = bytes+extra
                      val _ = Array.update(seen,id,true)
                    in visit(rest,i+1,next,total) end end
            in visit(ps,0,prior,0) end
          in action registration end)) ()
    val _ = if enabled then V2Syntax.release meter (8*count+1024) else ()
    val _ = if enabled then test_retained_closed :=
      (initial,!scratch):: !test_retained_closed else ()
  in Exn.release result end)

  (* Effective count IDs and all-premise IDs are distinct domains.
     Only checked frontends can construct this private owner table. *)
  type checked_row = observation list *
    (observation list * (int * identity) list * (int * identity) list) option
  datatype checked_table = CheckedTable of
    {rows:checked_row list,
     descriptors:(string * string * string option) vector,
     source_id_count:int,rebound_id_count:int,direct_ids:bool,
     rebound_intern:(identity,int) Redblackmap.dict}
  (* Planning reads only already checked projected native fields. Capped
     arithmetic bounds all allocations without overflowing31-bit int. No
     identity materializer, authority callback or admission mark is forced. *)
  fun prepare_numeric_batches meter counter bindings
      (rows:checked_row list) = let
    val maxobs= #observations limits
    val maxpairs=maxobs * #premises limits
    fun add cap a b=if b>=cap-a then cap else a+b
    fun multiply cap a b=if b=0 then 0
      else if a>cap div b then cap else a*b
    val pairs=ref 0 and selected=ref 0
    fun scan []=()
      | scan((_,NONE)::rest)=scan rest
      | scan((_,SOME(os,ps,_))::rest)=let
          val n=length os
          val _=pairs:=add maxpairs (!pairs)
            (multiply maxpairs n (length ps))
          val _=selected:=add maxobs (!selected) n
        in scan rest end
    val _=scan rows
    val width= !selected
    val capacity= !pairs+Int.min(width,#documents limits)
    val amount=8192+8*(IntInf.fromInt bindings+1)+
      16*IntInf.fromInt capacity+16*IntInf.fromInt width
    val fits=bindings>=0 andalso width>0 andalso capacity>0 andalso
      bindings<Array.maxLen-1 andalso capacity<Array.maxLen andalso
      amount<=IntInf.fromInt V2Syntax.scratch_limit
  in if not fits then () else
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn original=>if not(V2Syntax.optional_cells meter
          (IntInf.toInt amount-32) 1) then () else let
        val built=Exn.capture(fn()=>Thread_Attributes.with_attributes original
          (fn _=>((!test_batch_make_probe)();
            NumericBatchOwner
            {heads=Array.array(bindings+1,~1),
             features=Array.array(capacity,[]),next=Array.array(capacity,~1),
             used=ref 0,cursors=Array.array(width,[]),
             heap=Array.array(width,0),charge=IntInf.toInt amount}))) ()
      in case built of Exn.Res value=>(counter:=value;
          test_batch_admitted:= !test_batch_admitted+1;
          test_active_numeric_live:= !test_active_numeric_live+
            IntInf.toInt amount)
        | Exn.Exn error=>(V2Syntax.release meter(IntInf.toInt amount);
            Exn.reraise error) end)
  end

  (* Optional storage for sorted retained entries. Final map nodes/entries
     remain required semantic data; list pairs/reversal, a conservative full
     extra node set and construction frontiers stay in shared scratch. *)
  val test_bulk_plain = ref false
  val test_bulk_uses = ref 0
  val test_bulk_probe = ref (fn (_ : string) => ())
  fun retained_bulk_bytes rows = let
    val count = List.length rows
    val height = ceil_log2 (count+1)
  in 4096+384*count+1024*(height+1) end
  fun retained_bulk meter ctx (rows:checked_row list) registration = let
    val charge = retained_bulk_bytes rows
  in Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original =>
      if !test_bulk_plain orelse
         not (V2Syntax.optional_cells meter (charge-32) 1) then NONE
      else let
        val result = Exn.capture (fn () =>
          Thread_Attributes.with_attributes original (fn _ => let
          val _ = test_bulk_uses := !test_bulk_uses+1
          val _ = (!test_bulk_probe) "begin"
          val State {lineage,epoch,...} = empty ctx
          val observations = ref ([] : (observation_key * entry) list)
          val documents = ref ([] : (identity * doc_state) list)
          val current_observation = ref (NONE : entry option)
          val current_document = ref (NONE : (identity * doc_state) option)
          val observation_count = ref 0 and document_count = ref 0
          val premise_ids = ref (dempty identity_compare)
          val bytes = ref 0 and incidences = ref 0
          fun finish_observation () =
            case !current_observation of NONE => () | SOME entry => let
              val Observation {key,...} = #observation entry
            in observations := (key,entry):: !observations;
               current_observation := NONE end
          fun finish_document () = case !current_document of NONE => ()
            | SOME item => (documents := item:: !documents;
                            current_document := NONE)
          fun row ((original,_),(i,())) = let
            val _ = finish_observation ()
            fun insert (obs as Observation {document,premises,provenance,
                                          incidences=obsinc,...},()) = let
              fun register (duplicate,ps) = if duplicate then
                  (!premise_ids,0)
                else registration i premises ps (!premise_ids)
              (* Both membership demands and the later old-entry demand
                 share one exact adjacent-key comparison. Failed reads stay
                 retryable, as in ordinary document membership. *)
              fun lookup_document () = let
                val prior = !current_document
                val answer = ref (NONE : doc_state option option)
                fun entry () = case !answer of SOME value => value
                  | NONE => let
                      val value = case prior of NONE => NONE
                        | SOME (key,value) =>
                            if identity_compare(key,#key document)=EQUAL
                            then SOME value else NONE
                      val _ = answer := SOME value
                    in value end
                fun member () = Option.isSome (entry ())
                  handle Interrupt => raise Interrupt | _ => false
              in {member=member,entry=entry} end
              val decision as
                {old,duplicate,new_provenance,premise_ids=registered,
                   extra,reason,ps,old_document} = decide_admission register
                classify_observation {epoch=epoch,observation=obs}
                {context=ctx,epoch=epoch,bytes= !bytes,
                 incidences= !incidences,
                 old_observation=fn () => !current_observation,
                 observation_count=fn () => !observation_count,
                 document_count=fn () => !document_count,
                 lookup_document=lookup_document}
              val _ = if Option.isSome reason andalso null ps then () else
                raise CodecFailure (Internal "active bulk retained row")
              val _ = (!test_bulk_probe) "entry"
              val next = admitted_entry obs decision
              val _ = current_observation := SOME next
              val _ = if duplicate then () else let
                (* The ordinary update_document amount is zero: all source
                   descriptors are excluded by the fresh inert context.
                   Preserve its old-entry demand and last document value. *)
                val prior = old_document ()
                val _ = case prior of NONE =>
                    (finish_document ();
                     document_count := !document_count+1)
                  | SOME {active,...} => if active=0 then () else
                      raise CodecFailure (Internal "active retained document")
                val _ = current_document := SOME
                  (#key document,{document=document,active=0})
              in observation_count := !observation_count+1 end
              val _ = premise_ids := registered
              val _ = bytes := !bytes+extra
              val _ = if duplicate then () else
                incidences := !incidences+obsinc
            in () end
            val _ = foldl insert () original
          in (i+1,()) end
          val _ = foldl row (0,()) rows
          val _ = finish_observation ()
          val _ = finish_document ()
          val observations = Redblackmap.fromOrderedList observation_compare
            (rev (!observations))
          val documents = Redblackmap.fromOrderedList identity_compare
            (rev (!documents))
          val _ = (!test_bulk_probe) "frozen"
        in State {context=ctx,lineage=lineage,epoch=epoch,
             observations=observations,documents=documents,
             premise_ids= !premise_ids,counts=dempty identity_compare,
             df=dempty Int.compare,ndocs=0,active=0,
             bytes= !bytes,incidences= !incidences} end
          handle Reject _ =>
            raise CodecFailure (Resource "semantic state"))) ()
        (* All accumulator/frontier references are dead after the callee
           unwinds. A failed attempt aborts; it never replays marked IDs. *)
        val _ = V2Syntax.release meter charge
      in SOME (Exn.release result) end)
  end

  (* Only the checked V2 frontend can supply this order witness. With one
     current descriptor, every bound document and binding keeps its exact
     canonical source identity. Filtering unavailable rows preserves order;
     origins within a row remain adjacent with the representative last. *)
  val test_active_enabled = ref false
  val test_active_attempts = ref 0
  val test_active_admitted = ref 0
  val test_active_balanced = ref true
  val test_active_builder_probe = ref (fn (_ : string) => ())
  fun active_bulk_bytes rows = let
    val count = List.length rows
    val height = ceil_log2 (count+1)
  in 4096+384*count+1024*(height+1) end
  fun test_active_impl meter ctx (rows:checked_row list)
      register update update_df finish_hints = let
    val charge = active_bulk_bytes rows
  in Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original =>
      if not (V2Syntax.optional_cells meter (charge-32) 1) then NONE
      else let
        val result = Exn.capture (fn () =>
          Thread_Attributes.with_attributes original (fn _ => let
          (*256 of the fixed4096 covers this controller/capture/frontier;
             remaining3840 covers scalar builders/map wrappers. No new
             pinned header reduces the pre-existing growth headroom. *)
          val pool:count_hint_pool={enabled=ref true,live=ref 0}
          val outcome=Exn.capture(fn()=>let
          val _ = test_active_admitted := !test_active_admitted+1
          val _ = (!test_active_builder_probe) "begin"
          val State {lineage,epoch,...} = empty ctx
          val observations = ref ([] : (observation_key * entry) list)
          val documents = ref ([] : (identity * doc_state) list)
          val current_observation = ref (NONE : entry option)
          val current_document = ref (NONE : (identity * doc_state) option)
          val observation_count = ref 0 and document_count = ref 0
          val premise_ids = ref (dempty identity_compare)
          val counts = ref (dempty identity_compare)
          val df = ref (dempty Int.compare)
          val ndocs = ref 0 and active = ref 0
          val bytes = ref 0 and incidences = ref 0
          fun finish_observation () =
            case !current_observation of NONE => () | SOME entry => let
              val Observation {key,...} = #observation entry
            in observations := (key,entry):: !observations;
               current_observation := NONE end
          fun finish_document () = case !current_document of NONE => ()
            | SOME item => (documents := item:: !documents;
                            current_document := NONE)
          fun row (_,NONE) = ()
            | row (_,SOME (selected,indexed_ps,all_ps)) = let
              val _ = finish_observation ()
              val ps = map #2 indexed_ps
              fun classified context _ =
                if PolyML.pointerEq(context,ctx) then (NONE,ps)
                else raise CodecFailure (Internal "restore context")
              fun insert (obs as Observation {document,premises,
                                            incidences=obsinc,...}) = let
                fun register_one (duplicate,actual) = if duplicate then
                    (!premise_ids,0)
                  else register all_ps premises actual (!premise_ids)
                fun lookup_document () = let
                  val prior = !current_document
                  val answer = ref (NONE : doc_state option option)
                  fun entry () = case !answer of SOME value => value
                    | NONE => let
                        val value = case prior of NONE => NONE
                          | SOME (key,value) =>
                              if identity_compare
                                  (key,#key document)=EQUAL
                              then SOME value else NONE
                        val _ = answer := SOME value
                      in value end
                  fun member () = Option.isSome (entry ())
                    handle Interrupt => raise Interrupt | _ => false
                in {member=member,entry=entry} end
                val decision as {duplicate,new_provenance,
                    premise_ids=registered,extra,reason,ps=effective,
                    old_document,...} = decide_admission register_one
                  classified {epoch=epoch,observation=obs}
                  {context=ctx,epoch=epoch,bytes= !bytes,
                   incidences= !incidences,
                   old_observation=fn () => !current_observation,
                   observation_count=fn () => !observation_count,
                   document_count=fn () => !document_count,
                   lookup_document=lookup_document}
                val next = admitted_entry obs decision
                val _ = current_observation := SOME next
                val amount = if duplicate orelse Option.isSome reason
                  then 0 else 1
                val _ = if duplicate then () else let
                  (* The old-entry demand, first-activation DF callback and
                     later count callback keep their ordinary sequence. *)
                  val prior = old_document ()
                  val (next,df',ndocs') = update_document_state (update_df pool)
                    prior amount document (!df,!ndocs)
                  val _ = case prior of NONE =>
                      (finish_document ();
                       document_count := !document_count+1)
                    | SOME _ => ()
                  val _ = current_document := SOME (#key document,next)
                  val _ = (df := df'; ndocs := ndocs')
                in observation_count := !observation_count+1 end
                val _ = if amount=0 then () else
                  counts := update pool indexed_ps ps 1 effective
                    (#features document) (!counts)
                val _ = premise_ids := registered
                val _ = active := !active+amount
                val _ = bytes := !bytes+extra
                val _ = if duplicate then () else
                  incidences := !incidences+obsinc
                val _ = (!test_active_builder_probe) "entry"
              in () end
            in List.app insert selected end
          val _ = List.app row rows
          val _ = finish_observation ()
          val _ = finish_document ()
          val observations = Redblackmap.fromOrderedList observation_compare
            (rev (!observations))
          val documents = Redblackmap.fromOrderedList identity_compare
            (rev (!documents))
          val _ = (!test_active_builder_probe) "frozen"
        in State {context=ctx,lineage=lineage,epoch=epoch,
             observations=observations,documents=documents,
             premise_ids= !premise_ids,counts= !counts,df= !df,
             ndocs= !ndocs,active= !active,bytes= !bytes,
             incidences= !incidences} end
          handle Reject _ =>
            raise CodecFailure (Resource "semantic state")) ()
          val cleanup = Exn.capture finish_hints pool
        in case outcome of Exn.Exn error=>Exn.reraise error
          | Exn.Res value=>(Exn.release cleanup;value) end)) ()
        (* No accumulator/frontier alias survives this callee. On failure
           the unpublished attempt aborts; marked callbacks are not replayed. *)
        val _ = V2Syntax.release meter charge
      in SOME (Exn.release result) end)
  end

  (* direct_ids certifies unchanged observation-key bytes in strictly
     increasing row order. Filtering unprojected rows preserves that order;
     multiple origins in one row share its one source/target key pair.
     The retained fee covers one pair list, an extra map-node set and the
     logarithmic construction frontier; identity text is semantic output. *)
  val test_sources_enabled = ref true
  val test_sources_room = ref (NONE : int option)
  val test_sources_attempts = ref 0
  val test_sources_admitted = ref 0
  val test_sources_cleanups = ref ([] : (int * int) list)
  val test_sources_probe = ref (fn (_ : string) => ())
  fun source_keys_bulk_impl meter (rows:checked_row list) = let
    val charge = retained_bulk_bytes rows
  in Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original =>
      if not (V2Syntax.optional_cells meter (charge-32) 1) then NONE
      else let
        val result = Exn.capture (fn () =>
          Thread_Attributes.with_attributes original (fn _ => let
            val _ = test_sources_admitted := !test_sources_admitted+1
            val _ = (!test_sources_probe) "begin"
            fun pair (Observation {key=source,...} :: _,
                      SOME (Observation {key=target,...} :: _,_,_)) =
                  ((!test_sources_probe) "pair"; SOME (target,source))
              | pair _ = NONE
            val pairs = List.mapPartial pair rows
            val _ = (!test_sources_probe) "pairs"
            val table = Redblackmap.fromOrderedList observation_compare pairs
            val _ = (!test_sources_probe) "frozen"
          in SOME table end)) ()
        (* Unwind the list and builder before refunding, including IRQs
           queued while the reservation or cleanup was protected. *)
        val _ = V2Syntax.release meter charge
      in Exn.release result end)
  end

  fun active_bulk meter ctx rows register update update_df finish_hints = let
    val V2Syntax.Meter {scratch,...} = meter
    val initial = !scratch
    val numeric_initial = !test_active_numeric_live
    val _ = test_active_attempts := !test_active_attempts+1
    val result = Exn.capture (fn () => test_active_impl meter ctx rows
      register update update_df finish_hints) ()
    val _ = test_active_balanced :=
      (!test_active_balanced andalso
       !scratch=initial+ !test_active_numeric_live-numeric_initial)
  in Exn.release result end

  fun source_keys_bulk (meter as V2Syntax.Meter {scratch,...}) rows =
    if not (!test_sources_enabled) then NONE else
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn original => let
        val initial = !scratch
        val fill = case !test_sources_room of NONE => 0
          | SOME room => Int.max(0,V2Syntax.scratch_limit-initial-room)
        val _ = V2Syntax.reserve meter fill
        val _ = test_sources_attempts := !test_sources_attempts+1
        val result = Exn.capture (fn () =>
          Thread_Attributes.with_attributes original (fn _ =>
            source_keys_bulk_impl meter rows)) ()
        val _ = test_sources_cleanups :=
          (initial+fill,!scratch):: !test_sources_cleanups
        val _ = V2Syntax.release meter fill
      in Exn.release result end)

  fun restore_checked_with
      (source_rows : {binding_count:int,
                      rows:V2Syntax.row vector} option) meter current ctx
      (CheckedTable {rows,descriptors,source_id_count,rebound_id_count,
                     direct_ids,rebound_intern}) : loaded = let
    val _ = current ()
    val _ = test_counter_frequency_owned := false
    val test_counter_initial = test_counter_scratch meter
    val restore_fuel = case !shared_restore of SOME r => r | NONE => ref 0
    fun restore_charge n = let
      val _=(case !test_batch_trace of NONE=>()
        | SOME events=>events:=n:: !events)
      val _=(!test_batch_step_probe)()
      val _=test_record_df ("debit",n)
      in if n >= 0 andalso n <= !restore_limit - !restore_fuel
      then restore_fuel := !restore_fuel+n
      else raise CodecFailure (Resource "restore work") end
    fun insert_with register (o1,s) = let
      val t = add_with_count_registration register update_counts
        {epoch=epoch s,observation=o1} s
      in case #outcome t of Rejected _ =>
           raise CodecFailure (Resource "semantic state")
         | _ => #state t end
    val Context {environment,generation,namespace,namespace_generation,
                 compatibility,schema,names,identities,background_oracles} = ctx
    fun fresh n = let val candidate = "fixture-inert-" ^ Int.toString n in
      if Vector.exists (fn (c,_,_) => c=candidate) descriptors then fresh (n+1)
      else candidate end
    val inert_context = Context {environment=environment,generation=generation,
      namespace=namespace,namespace_generation=namespace_generation,
      compatibility=fresh 0, schema=schema, names=names, identities=identities,
      background_oracles=background_oracles}
    val loaded = Thread_Attributes.with_attributes
      Thread_Attributes.no_interrupts
      (fn original => let
        val old_hook = !codec_restore_step
        val _ = codec_restore_step := restore_charge
        val result = Exn.capture (fn () =>
          Thread_Attributes.with_attributes original (fn _ => let
            val _ = (!codec_restore_probe) ()
            fun replay registration = let
              fun row ((original,_),(i,state)) = let
                fun insert (obs as Observation {premises,...},state) =
                  insert_with (registration i premises) (obs,state)
              in (i+1,foldl insert state original) end
            in #2 (foldl row (0,empty inert_context) rows) end
            fun plain_registration _ _ = register_premises
            fun build registration = case meter of NONE =>
                foldl (insert_with register_premises)
                  (empty inert_context) (List.concat (map #1 rows))
              | SOME meter => (case retained_bulk meter inert_context rows
                  registration of SOME state => state
                | NONE => replay registration)
            val retained = case (source_rows,meter) of
                (SOME source,SOME meter) =>
                  with_retained_registration meter (#binding_count source)
                    (fn i => #premises (Vector.sub(#rows source,i))) build
              | _ => build plain_registration
            (* The unpublished projection only grows. Keep count cells local
               and mutable during decoding, then publish ordered immutable
               maps once. All quota and duplicate decisions stay in add. *)
            val staged_counts = ref (dempty identity_compare)
            (* A pending scalar replaces the existing empty DF builder;
               it adds no holder/argument before optional admission. The
               first activation calls DF before any premise count. *)
            val batch_eligible =
              not(!test_disable_count_batches) andalso
              not(!test_ordinary_counts) andalso not(!test_persistent_df)
              andalso !test_uniform_enabled andalso not(!test_counter_tree)
              andalso direct_ids andalso
              Option.isSome source_rows andalso Option.isSome meter andalso
              Vector.length descriptors=1 andalso
              (case Vector.sub(descriptors,0) of (c,s,_)=>
                c=compatibility andalso s=schema) andalso
              standard_arity_hooks() andalso
              PolyML.pointerEq(!codec_restore_probe,codec_probe_noop) andalso
              PolyML.pointerEq(!codec_restore_step,restore_charge)
            val staged_df = if batch_eligible then
                ref(NumericBatchPending rebound_id_count)
              else new_numeric_counter ()
            fun visit_counters f = Redblackmap.app
              (fn (_,(_,cells))=>f cells) (!staged_counts)
            fun finish_hints pool =
              finish_numeric_hints pool meter visit_counters
            fun reclaim_hints pool =
              reclaim_numeric_hints pool meter visit_counters
            (* These IDs were interned from exact rebound text while the
               rows were validated. Include pure premises in admission;
               count-row metadata intentionally excludes them. No admission
               reads the provisional premise map except this registry. *)
            val seen_premises = Array.array (rebound_id_count,false)
            val _ = test_membership_visits := 0
            val _ = test_membership_new := 0
            val _ = test_payload_limit := !test_active_payload_limit
            fun batch_premises indexed_ps expected_ps ps unchanged = let
              val _ = if PolyML.pointerEq (ps,expected_ps) orelse
                list_compare identity_compare (ps,expected_ps)=EQUAL
                then () else
                  raise CodecFailure (Internal "restore admission premises")
              fun register ((i,p),bytes) = let
                val _ = test_membership_visits :=
                  !test_membership_visits+1
                val _ = (!test_membership_probe) ()
              in if Array.sub (seen_premises,i) then bytes else
                  (test_membership_new := !test_membership_new+1;
                   Array.update (seen_premises,i,true);
                   bytes + identity_framed_length p) end
              val bytes = foldl register 0 indexed_ps
            in (unchanged,bytes) end
            (* Admission still owns document activity and first activation.
               Only the unpublished numeric DF cells are deferred; no quota
               or duplicate decision reads provisional DF. *)
            fun batch_df pool amount fs unchanged = let
              val reclaim=case pool of NONE=>no_counter_reclaim
                | SOME pool=>reclaim_hints pool
              val _ = if amount = 1 then () else
                raise CodecFailure (Internal "restore document increment")
              (* Every attempt leaves the literal empty tree on denial.
                 Generic replay never adopts a bulk plan; empty first
                 documents still initialize once before premise totals. *)
              val _=case !staged_df of NumericBatchPending bindings=>
                  (staged_df:=NumericTree(dempty Int.compare);
                   case (pool,meter) of (SOME _,SOME meter)=>
                     prepare_numeric_batches meter staged_df bindings rows
                   | _=>())
                | _=>()
              fun document_feature f = let
                val _ = test_record_df ("feature",f)
                val _ = (!test_df_probe) f
                val _ = (!codec_restore_step) 50
              in case pool of NONE=>
                    increment_numeric_counter meter staged_df f
                  | SOME pool=>ignore(increment_numeric_cell
                      reclaim meter staged_df f) end
              val batch=numeric_batch_df staged_df
              val _ = if batch<0 then List.app document_feature fs else
                ((if not(!test_owned_step_old) andalso
                     PolyML.pointerEq(!test_batch_step_probe,
                       test_batch_step_noop) andalso
                     PolyML.pointerEq(!codec_restore_step,
                       restore_charge) then
                   List.app (fn _=>(test_owned_step_df:= !test_owned_step_df+1;restore_charge 50)) fs
                 else List.app (fn _=>(!codec_restore_step) 50) fs);
                 append_numeric_batch staged_df batch fs)
            in unchanged end
            (* A wire ID has one checked target binding throughout this
               decode. Cache its count row only after add admits an active
               observation. Different source IDs still meet in the exact
               canonical identity map, including cross-descriptor aliases. *)
            val staged_by_source = Array.array (source_id_count,NONE)
            val _ = test_count_cache_hits := 0
            val _ = test_count_cache_misses := 0
            fun batch_counts pool uniform indexed_ps expected_ps
                amount ps fs unchanged = let
              val reclaim=case pool of NONE=>no_counter_reclaim
                | SOME pool=>reclaim_hints pool
              val _ = if amount = 1 then () else
                raise CodecFailure (Internal "restore count increment")
              val _ = if PolyML.pointerEq (ps,expected_ps) orelse
                list_compare identity_compare (ps,expected_ps)=EQUAL
                then () else
                  raise CodecFailure (Internal "restore count premises")
              fun premise (i,p) = let
                val (total, cells) =
                  case Array.sub (staged_by_source,i) of
                    SOME row =>
                      (test_count_cache_hits := !test_count_cache_hits+1; row)
                  | NONE => let
                      val _ = test_count_cache_misses := !test_count_cache_misses+1
                      val row = case Redblackmap.peek (!staged_counts,p) of
                          SOME row => row
                        | NONE => let
                            val total = ref 0
                            val cells = if numeric_batch_df staged_df>=0
                              then (case p of CheckedIdentity(_,id)=>
                                  ref(NumericDeferred id)
                                | _=>raise CodecFailure
                                    (Internal "numeric batch identity"))
                              else if uniform andalso !test_uniform_enabled then
                                new_uniform_counter fs total
                              else new_numeric_counter ()
                            val row = (total,cells)
                            val _ = staged_counts :=
                              dadd p row (!staged_counts)
                          in row end
                      val _ = Array.update (staged_by_source,i,SOME row)
                      in row end
                val prior_total = !total
                val _ = total := prior_total + 1
                val _ = case !cells of NumericDeferred id =>
                    ((if not(!test_owned_step_old) andalso
                     PolyML.pointerEq(!test_batch_step_probe,
                       test_batch_step_noop) andalso
                     PolyML.pointerEq(!codec_restore_step,
                       restore_charge) then
                        List.app (fn _=>(test_owned_step_counts:= !test_owned_step_counts+1;restore_charge 50)) fs
                      else List.app (fn _=>(!codec_restore_step) 50) fs);
                     append_numeric_batch staged_df id fs)
                  | _ => (case (pool,meter) of
                      (SOME pool,SOME meter)=>increment_cached_features
                        reclaim pool meter prior_total cells fs
                    | _=>increment_count_features meter prior_total cells fs)
              in () end
              val _ = List.app premise indexed_ps
            in unchanged end
            fun insert_active
                ((o1 as Observation {premises,...},indexed_ps,all_ps),s) = let
              val ps = map #2 indexed_ps
              (* Only these decoder-local, fully rebound rows use this seam.
                 The outer decoder retains its final live-context fence. *)
              fun classified context _ =
                if PolyML.pointerEq (context,ctx) then let
                  val Observation {premises,...} = o1
                  val reason = status context o1
                  val original = (reason,if Option.isSome reason then []
                    else effective context premises)
                  val _ = if not(Option.isSome(#1 original)) andalso
                    list_compare identity_compare (#2 original,ps)=EQUAL
                    then ()
                    else raise Fail "prepared classification differs"
                  val _ = (!test_classification_probe) ()
                in if !test_ordinary_classification then original
                   else (NONE,ps) end
                else raise CodecFailure (Internal "restore context")
              val t = add_with_document_lookup
                (if !test_lookup_plain then document_lookup
                 else cached_document_lookup)
                (if !test_persistent_membership then register_premises
                 else batch_premises all_ps premises)
                (if !test_ordinary_counts then update_counts
                 else batch_counts NONE false indexed_ps ps)
                (if !test_persistent_df then (fn _ => test_original_update_document)
                 else fn old =>
                   update_document_with_old (batch_df NONE) (old ()))
                classified
                {epoch=epoch s,observation=o1} s
              in case #outcome t of Rejected _ =>
                   raise CodecFailure (Resource "semantic state")
                 | _ => #state t end
            (* Registration precedes any optional promotion, so cleanup
               reaches every authoritative builder, including shared rows. *)
            fun close_counters () =
              Thread_Attributes.with_attributes
                Thread_Attributes.no_interrupts (fn _ =>
                  (Redblackmap.app (fn (_,(_,cells)) =>
                     close_numeric_counter meter cells) (!staged_counts);
                   close_numeric_counter meter staged_df))
            val counted = Thread_Attributes.with_attributes
              Thread_Attributes.no_interrupts (fn original => let
            val outcome = Exn.capture (fn () =>
              Thread_Attributes.with_attributes original (fn _ => let
            fun generic_active () = let
              val selected = List.concat (List.mapPartial
                (fn (_,projected) => Option.map (fn (os,ps,all_ps) =>
                  map (fn obs => (obs,ps,all_ps)) os) projected) rows)
            in foldl insert_active (empty ctx) selected end
            (* A singleton checked descriptor owns every V2 document and
               binding reference. Both exact current strings are required;
               this is not a hash/ID/authority approximation. V1 and all
               arbitrary recontext/alias paths keep ordinary insertion. *)
            val provisional = case (source_rows,meter) of
                (SOME _,SOME meter) =>
                  if !test_active_enabled andalso
                    Vector.length descriptors=1 andalso
                    (case Vector.sub(descriptors,0) of (c,s,_) =>
                      c=compatibility andalso s=schema) then
                    (case active_bulk meter ctx rows
                        batch_premises
                        (fn pool=>batch_counts
                          (if direct_ids then SOME pool else NONE) direct_ids)
                        (fn pool=>batch_df(SOME pool)) finish_hints of
                       SOME state => state | NONE => generic_active ())
                  else generic_active ()
              | _ => generic_active ()
            val _ = test_payload_limit := #payload_bytes limits
            val State {context,lineage,epoch,observations,documents,
                       premise_ids,counts=ordinary_counts,df=ordinary_df,
                       ndocs,active,bytes,incidences,...} =
              provisional
            fun ordered cells = case !cells of NumericDeferred id=>
                  ordered_numeric_batch staged_df id
              | NumericBatchOwner _=>
                  if PolyML.pointerEq(cells,staged_df) then
                    ordered_numeric_batch staged_df
                      (numeric_batch_df staged_df)
                  else raise CodecFailure(Internal "foreign numeric owner")
              | NumericBatchPending _=>
                  if PolyML.pointerEq(cells,staged_df) then [] else
                    raise CodecFailure(Internal "pending numeric row")
              | _=>ordered_numeric_counter cells
            fun freeze (p,(total,cells)) = (p,
              {total = !total, frequencies = freeze_count_frequencies
                (ordered cells)})
            val counts = if !test_ordinary_counts then ordinary_counts else
              Redblackmap.fromOrderedList identity_compare
                (map freeze (dlist (!staged_counts)))
            val df = if !test_persistent_df then ordinary_df else
              Redblackmap.fromOrderedList Int.compare
                (ordered staged_df)
            (* Exact interning already provides lexicographic order. Filter
               its document/premise union rather than sorting or interning
               accepted premise text again. Partial marks cannot escape: any
               rejected admission aborts this entire unpublished decode. *)
            val premise_ids = if !test_persistent_membership then premise_ids else
              Redblackmap.fromOrderedList identity_compare
              (if direct_ids then let
                val State {premise_ids,...}=retained
                fun accepted (p,())=case p of CheckedIdentity(_,i)=>
                    if Array.sub(seen_premises,i) then SOME(p,()) else NONE
                  | TextIdentity _=>raise CodecFailure
                      (Internal "checked premise registry")
              in List.mapPartial accepted (dlist premise_ids) end
              else List.mapPartial (fn (p,i) =>
                if Array.sub (seen_premises,i) then SOME (p,()) else NONE)
                (dlist (rebound_intern)))
            val projection = State {context=context,lineage=lineage,
              epoch=epoch,observations=observations,documents=documents,
              premise_ids=premise_ids,counts=counts,df=df,ndocs=ndocs,
              active=active,bytes=bytes,incidences=incidences}
            val _ = if #active (usage projection) =
                       #observations (usage projection)
                    then ()
                    else raise CodecFailure (Internal "inactive projection")
            val inactive = #observations (usage retained) -
                           #observations (usage projection)
          fun source_row ((original,projected), table) =
              case (original,projected) of
                (Observation {key=source,...} :: _,
                 SOME (Observation {key=target,...} :: _,_,_)) =>
                   dadd target source table
              | _ => table
            fun ordinary_sources () = foldl source_row
              (dempty observation_compare) rows
            val source_keys = case (direct_ids,meter) of
                (true,SOME meter) =>
                  (case source_keys_bulk meter rows of
                     SOME table => table | NONE => ordinary_sources ())
              | _ => ordinary_sources ()
            val witnesses = Vector.foldl (fn ((c,s,w), table) =>
              dadd (sequence "descriptor-v1" [c,s]) w table)
              (dempty codec_string_compare) descriptors
          in Loaded {projection=projection,retained=retained,
                     inactive=inactive,witnesses=witnesses,
                     source_keys=source_keys} end)) ()
            val _ = close_counters ()
            val _ = test_counter_cleanup :=
              (test_counter_initial,test_counter_scratch meter)::
              !test_counter_cleanup
          in Exn.release outcome end)
          in counted end)) ()
        val _ = codec_restore_step := old_hook
      in Exn.release result end)
    val _ = current ()
  in loaded end

  fun restore_checked meter current ctx table =
    restore_checked_with NONE meter current ctx table

  (* Atom IDs belong to one checked immutable arena. Cache only numeric
     results; matching IDs already prove exact input bytes, including atoms
     whose polynomial hashes collide. No codec debit occurs in span_hash. *)
  fun new_atom_hash_memo meter (atoms:string vector) = let
    val count = Vector.length atoms
    val storage = ref (NONE : (bool array * int array) option)
    val charged = ref 0
    val registration = ref (NONE : (unit -> unit) option ref option)
    fun clear () =
      (storage := NONE; V2Syntax.release meter (!charged); charged := 0)
    (* Two scalar arrays and their headers. Optional admission never evicts
       other storage or rejects otherwise-fitting input solely for a memo. *)
    val _ = if !test_disable_atom_hash orelse count=0 orelse
      count>(V2Syntax.scratch_limit-64) div 16 orelse
      not (V2Syntax.optional_cells meter (2*count+4) 8) then () else let
        val _ = charged := 16*count+64
      in if V2Syntax.optional_cells meter 1 64 then let
          val cell = ref (SOME clear)
          val V2Syntax.Meter {evictions,...} = meter
          val seen = Array.array(count,false)
          val hashes = Array.array(count,0)
          val _ = storage := SOME(seen,hashes)
          val _ = registration := SOME cell
        in evictions := cell:: !evictions end
        else clear () end
    fun cached i = case !storage of NONE => NONE | SOME(seen,hashes) =>
      if Array.sub(seen,i) then SOME(Array.sub(hashes,i)) else NONE
    fun hash i = let
      val _ = V2Syntax.reference count i
    in case cached i of SOME value => value | NONE => let
        val text = Vector.sub(atoms,i)
        val value = span_hash {owner=text,start=0,len=size text}
        (* Computation can be interrupted or trigger eviction through a
           caller's hook. Never retain a borrowed array across that call. *)
        val _ = case !storage of NONE => () | SOME(seen,hashes) =>
          (Array.update(hashes,i,value); Array.update(seen,i,true))
      in value end end
    fun close () =
      (clear ();
       Option.app (fn cell => cell := NONE) (!registration);
       registration := NONE)
  in {hash=hash,close=close} end

  (* Only the private, completely preflighted arena reaches this adapter.
     Source IDs tag documents and bindings separately; rebound IDs name exact
     canonical strings and have their independent admission-bound domain. *)
  val test_workspace_keep = ref false
  val test_workspace_drops = ref
    ([] : (int * int * int * int * int * int * int) list)
  fun test_workspace_scratch (V2Syntax.Meter {scratch,...}) = !scratch
  val test_compact_observation_old=ref false
  val test_compact_observation_reused=ref 0
  val test_compact_premises_reused=ref 0
  fun decode_v2_owner_source certify source prepared = let
    val ctx = validation_context source
    val current = validation_current source
  in V2Syntax.with_prepared prepared
      (fn {arena,view,meter,legacy_size,compact,packed,
           packed_transient,packed_fact_copy,...} => let
      val row_owned=ref 0
      val test_materializer_closed=ref false
      val _=test_identity_view_refunded:=false
      val owner_seal=ref(NONE :
        {bindings:unit -> unit,quota:int * int -> unit} option)
      fun row_cells count bytes=case compact of NONE=>
          V2Syntax.cells meter count bytes
        | SOME _=>Thread_Attributes.with_attributes
            Thread_Attributes.no_interrupts (fn _=>
              (V2Syntax.cells meter count bytes;
               row_owned:= !row_owned+32+count*bytes))
      fun release_rows amount=case compact of NONE=>
          V2Syntax.release meter amount
        | SOME _=>Thread_Attributes.with_attributes
            Thread_Attributes.no_interrupts (fn _=>
              (V2Syntax.release meter amount;row_owned:= !row_owned-amount))
      val outcome=Exn.capture (fn()=>let
      val {atoms,descriptors,bindings,documents,rows,...}
        :V2Syntax.arena = arena
      val Context {names=target_names,compatibility=now,
        schema=now_schema,...} = ctx
      val _ = current ()
      val nd = Vector.length documents
      val nb = Vector.length bindings
      val is_compact=Option.isSome compact
      (* No workspace array or row helper escapes this call. Returned values
         are immutable semantic data and the independent proof/fence scope. *)
      fun checked_rows () = let
      val _ = row_cells (nd+nb) 256
      val neutral = Array.array(nb,NONE : v2_goal_certificate option)
      val mapped = Array.array(nb,NONE : (identity*bool) option option)
      val active_saved = Array.array(nb,false)
      val checked_docs = Array.array(nd,false)
      val doc_neutral = Array.array(nd,NONE : v2_goal_certificate option)
      val active_docs = Array.array(nd,NONE : v2_goal_certificate option)
      val mapped_docs = Array.array(if is_compact then 0 else nd,
        NONE : (identity*identity option) option)
      val _ = row_cells (Vector.length atoms) 8
      val origins_seen = Array.array(Vector.length atoms,false)
      val _ = row_cells (Vector.length descriptors) 8
      val certified = Array.array(Vector.length descriptors,NONE : bool option)
      val previous = ref (NONE : observation_key option)
      val rebound = ref (dempty index_compare)
      val rebound_intern = ref (dempty identity_compare)
      val rebound_next = ref 0
      val source_rebound = Array.array(if is_compact then 0 else nd+nb,
        NONE : (identity*int) option)
      val proofs = new_v2_certificates_source source prepared
      val feature_hash = new_atom_hash_memo meter atoms
      val compact_owner=Option.map
        (fn mode=>checked_identity_owner ctx (#current proofs)
          (V2Syntax.checked_ranks mode) packed arena view)
        compact
      val _=if is_compact andalso !test_identity_owner_cut then
        V2Syntax.test_identity_seal meter else ()
      val _=if is_compact then (!test_identity_probe) "owner" else ()
      val _=Option.app (fn owner=>owner_seal:=SOME
        {bindings= #seal_bindings owner,quota= #seal_quota owner}) compact_owner
      fun binding_key i=case compact_owner of NONE=>
          identity_from_text(#binding view i)
        | SOME owner=> #key owner (nd+i)
      fun document_key i=case compact_owner of NONE=>
          identity_from_text(#document view i)
        | SOME owner=> #key owner i
      val outcome = Exn.capture (fn () => let
      fun atom i = Vector.sub(atoms,i)
      fun descriptor i = let
        val {compatibility,schema,witness} = Vector.sub(descriptors,i)
      in (atom compatibility,atom schema,Option.map atom witness) end
      fun authorized i = case Array.sub(certified,i) of SOME answer => answer
        | NONE => let
            val (compatibility,schema,witness) = descriptor i
            val answer = case witness of NONE => false | SOME value =>
              same (schema,now_schema) andalso certify
                {compatibility=compatibility,schema=schema,witness=value}
            val _ = #current proofs ()
            val _ = Array.update(certified,i,SOME answer)
          in answer end
      fun binding_goal i = #goal (Vector.sub(bindings,i))
      fun source_binding compatibility i = let
        val {name,goal,...} = Vector.sub(bindings,i)
        val _ = if atom name<>"" then () else raise Fail "saved name"
      in case Array.sub(neutral,i) of
          SOME proof => #use_neutral proofs compatibility goal proof
        | NONE => let val proof = #neutral proofs compatibility goal
          in Array.update(neutral,i,SOME proof) end
      end
      fun target i = case Array.sub(mapped,i) of
          SOME (SOME value) => value
        | SOME NONE => raise UnavailableBinding
        | NONE => let
            val {descriptor=d,name,goal} = Vector.sub(bindings,i)
            val (compatibility,_,_) = descriptor d
            val name = atom name
            val candidate = if compatibility=now then binding_key i else
              identity_from_text(bounded_sequence "saved-premise"
                [now,name,#goal view goal])
            val actual = Redblackmap.peek(target_names,name)
            val answer = case actual of NONE => NONE
              | SOME (fact:fact) => let
                  val untouched = case !(#memo fact) of
                    Available NONE => true | _ => false
                  val pure = #pure fact
                in case compact_owner of SOME owner=>
                    if Array.sub(certified,d)<>SOME true then NONE else
                    (case #captured_binding_exact proofs (#scope owner) d i
                        fact (fn text=>identity_compare(candidate,
                          identity_from_text text)=EQUAL) of
                       NONE=>NONE
                     | SOME receipt=>(#remember owner receipt;
                         SOME(candidate,pure)))
                  | NONE=>let
                      val canonical=identity_from_text
                        (if !test_match_enabled andalso untouched andalso
                            compatibility=now andalso
                            Array.sub(certified,d)=SOME true then
                          #captured_binding proofs d i fact
                         else force_identity fact)
                    in if identity_compare(canonical,candidate)=EQUAL then
                      SOME(canonical,pure) else NONE end end
            val _ = #current proofs ()
            val _ = Array.update(mapped,i,SOME answer)
          in case answer of SOME value => value
            | NONE => raise UnavailableBinding end
      fun rebind i = let
        val value = target i
        val _ = if Array.sub(active_saved,i) then #current proofs () else
          (let
             val {descriptor=d,...} = Vector.sub(bindings,i)
             val (compatibility,_,_) = descriptor d
           in if compatibility=now then source_binding now i
              else ignore (#neutral proofs now (binding_goal i));
              Array.update(active_saved,i,true) end)
      in value end
      fun available [] = true
        | available (i::rest) =
            ((ignore (target i); available rest)
             handle UnavailableBinding => false)
      fun rebound_id (source,text) = if is_compact then
          (case text of CheckedIdentity(_,i)=>if source=i then i else
              raise CodecFailure (Internal "checked direct source ID")
            | _=>raise CodecFailure (Internal "checked direct key"))
        else case Array.sub(source_rebound,source) of
            SOME (canonical,n) =>
              if PolyML.pointerEq(canonical,text) orelse
                identity_compare(canonical,text)=EQUAL then n else
                raise CodecFailure (Internal "v2 rebind cache target")
          | NONE => let
              val n = case Redblackmap.peek(!rebound_intern,text) of
                  SOME n => n
                | NONE => let val n = !rebound_next
                    val _ = if n < #observations limits*21 then () else
                      raise CodecFailure (Resource "rebind intern entries")
                    val _ = rebound_next := n+1
                    val _ = rebound_intern := dadd text n (!rebound_intern)
                  in n end
              val _ = Array.update(source_rebound,source,SOME(text,n))
            in n end
      fun check_origin i = if Array.sub(origins_seen,i) then () else
        (origin (atom i); Array.update(origins_seen,i,true))
      fun source_document d compatibility = let
        val {subject,raw,features,...} = Vector.sub(documents,d)
        fun checked_goal () = case subject of V2Syntax.Anonymous goal =>
            (case Array.sub(doc_neutral,d) of
                SOME proof => #use_neutral proofs compatibility goal proof
              | NONE => let val proof = #neutral proofs compatibility goal
                in Array.update(doc_neutral,d,SOME proof) end)
          | V2Syntax.Saved i => source_binding compatibility i
      in if Array.sub(checked_docs,d) then checked_goal () else let
        val hashes = test_hash_set_at 2
          (map (#hash feature_hash) (V2Syntax.refs_list meter raw))
        val _ = if hashes=V2Syntax.vector_list features then () else
          raise Fail "feature hashes"
        val _ = checked_goal ()
        val _ = Array.update(checked_docs,d,true)
      in () end end
      fun target_document d = if is_compact then let
        val {subject,...}=Vector.sub(documents,d)
        val subject_fact=case subject of V2Syntax.Saved i=>
            SOME(#1(rebind i))
          | V2Syntax.Anonymous goal=>
              (case Array.sub(active_docs,d) of
                  SOME proof=>(#use_live proofs goal proof;NONE)
                | NONE=>let
                    val neutral=case Array.sub(doc_neutral,d) of
                        SOME proof=>proof | NONE=>raise CodecFailure
                          (Internal "v2 neutral document certificate")
                    val proof= #live proofs neutral
                    val _=Array.update(active_docs,d,SOME proof)
                  in NONE end)
        val _= #current proofs ()
      in (document_key d,subject_fact) end
        else case Array.sub(mapped_docs,d) of
          SOME value => let
            val {subject,...} = Vector.sub(documents,d)
            val _ = case subject of V2Syntax.Saved i => ignore (rebind i)
              | V2Syntax.Anonymous goal =>
                  (case Array.sub(active_docs,d) of
                      SOME proof => #use_live proofs goal proof
                    | NONE => raise CodecFailure
                        (Internal "v2 active document certificate"))
          in #current proofs (); value end
        | NONE => let
            val {subject,descriptor=di,...} = Vector.sub(documents,d)
            val (compatibility,_,_) = descriptor di
            val original = document_key d
            val subject_fact = case subject of
                V2Syntax.Anonymous goal => let
                  val _ = case Array.sub(active_docs,d) of
                      SOME proof => #use_live proofs goal proof
                    | NONE => let
                        val neutral = case Array.sub(doc_neutral,d) of
                            SOME proof => proof
                          | NONE => raise CodecFailure
                              (Internal "v2 neutral document certificate")
                        val proof = #live proofs neutral
                      in Array.update(active_docs,d,SOME proof) end
                in NONE end
              | V2Syntax.Saved i => let val (canonical,_) = rebind i
                in SOME canonical end
            val key = if compatibility=now then original else let
              val subj = case (subject,subject_fact) of
                  (V2Syntax.Anonymous goal,NONE) =>
                    sequence "anonymous" [#goal view goal]
                | (V2Syntax.Saved _,SOME canonical) =>
                    sequence "saved" [identity_text canonical]
                | _ => raise CodecFailure (Internal "v2 document subject")
            in case span_fields "document"
                {owner=identity_text original,start=0,
                 len=identity_length original} of
                  [_,schema,_,fs] =>
                    identity_from_text(bounded_sequence "document"
                    [now,span_text schema,subj,span_text fs])
                | _ => raise CodecFailure (Internal "v2 document adapter")
            end
            val result = (key,subject_fact)
            val _ = Array.update(mapped_docs,d,SOME result)
          in result end
      fun row ({document=d,premises,origins,representative,bytes,
                incidences}:V2Syntax.row) = let
        val _ = #current proofs ()
        val {descriptor=di,subject,features,...} = Vector.sub(documents,d)
        val (compatibility,schema,_) = descriptor di
        val ids = V2Syntax.vector_list premises
        val ps = map binding_key ids
        val key = document_key d
        val original_key = (key,ps)
        val _ = if ordered identity_compare ps then () else
          raise Fail "noncanonical proof sets"
        val _ = case !previous of NONE => () | SOME prior =>
          if observation_compare(prior,original_key)=LESS then () else
            raise Fail "duplicate or unordered proof"
        val _ = previous := SOME original_key
        val _ = app (source_binding compatibility) ids
        val _ = Vector.app check_origin origins
        val _ = source_document d compatibility
        val origin_ids = V2Syntax.vector_list origins
        val ordered_origins = List.filter (fn i => i<>representative)
          origin_ids @ [representative]
        val subject_fact = case subject of V2Syntax.Anonymous _ => NONE
          | V2Syntax.Saved i => SOME (binding_key i)
        val fs = V2Syntax.vector_list features
        fun make (key,c,subject,ps) p = Observation
          {key=(key,ps),document={key=key,compatibility=c,schema=schema,
            subject_fact=subject,features=fs},
           premises=ps,provenance=p,
           bytes=bytes+size(frame p),incidences=incidences}
        val original = map (make(key,compatibility,subject_fact,ps) o atom)
          ordered_origins
        val projected = if authorized di andalso available ids then
          ((let
            val (key',subject') = target_document d
            val targets = map rebind ids
            val ps' = if is_compact andalso
                not(!test_compact_observation_old) then ps
              else map #1 targets
            val effective = List.mapPartial (fn (i,(p,pure)) =>
              if pure then NONE else SOME(nd+i,p)) (ListPair.zip(ids,targets))
            val all_ids = ListPair.map (fn (i,(p,_)) =>
              rebound_id(nd+i,p)) (ids,targets)
            val final_key = (rebound_id(d,key'),all_ids)
            val _ = if is_compact then
                if index_compare(final_key,(d,map (fn i=>nd+i) ids))=EQUAL
                then () else raise CodecFailure
                  (Internal "checked identity preservation")
              else track_collision rebound final_key (d,ids)
          (* The compact owner has exact current descriptor strings and
             immutable source keys. All target/proof operations above still
             ran; their resulting keys/subject equal the original values. *)
          in SOME((if is_compact andalso
                not(!test_compact_observation_old) then original else
              map (make(key',now,subject',ps') o atom) ordered_origins),
            effective,ListPair.zip(all_ids,ps')) end)
          handle UnavailableBinding => NONE) else NONE
        val _ = (case projected of NONE=>()
          | SOME(os,_,_)=>
            (if PolyML.pointerEq(original,os) then
              test_compact_observation_reused:=
                !test_compact_observation_reused+1 else ();
             case os of Observation{premises,...}::_=>
               if PolyML.pointerEq(ps,premises) then
                 test_compact_premises_reused:=
                   !test_compact_premises_reused+1 else ()
             | []=>()))
        val _ = #current proofs ()
      in (original,projected) end
      val restored_rows = map row (V2Syntax.vector_list rows)
      val total = Vector.foldl
        (fn ({incidences,...}:V2Syntax.row,n) => n+incidences) 0 rows
      val _ = grant_incidence total
      val table = CheckedTable {rows=restored_rows,
        descriptors=Vector.mapi (fn (i,_) => descriptor i) descriptors,
        source_id_count=nd+nb,
        rebound_id_count=if is_compact then nd+nb else !rebound_next,
        direct_ids=is_compact,
        rebound_intern= !rebound_intern}
      val _ = #current proofs ()
      (* The checked table owns all replay strings/integers. These optional
         validation memos are no longer consulted; current keeps its fences. *)
      val _ = #close feature_hash ()
      val _ = #close proofs ()
    in (table,proofs) end) ()
      val _ = #close feature_hash ()
      val _ = #close proofs ()
    in Exn.release outcome end
      val (table,proofs) = checked_rows ()
      val _=if is_compact then (!test_identity_probe) "rows" else ()
      (* All validation callees have unwound. The owner retains final
         strings and receipt metadata only; current retains its fences.
         Drop helper goal/subject caches before replay and the outer stamp. *)
      val _=Option.app (fn _=>
        (#close view ();test_materializer_closed:=true;
         (!test_identity_probe) "materializer-closed")) compact
      (* Release only dead array slots: three binding arrays, four document
         arrays and source_rebound. Keep the bulk header and all remaining
         256*(nd+nb) fees, including escaped options, keys and intern data.
         origins_seen/certified are wholly private arrays, headers included.
         The callee has unwound before any charge can be reused by replay. *)
      val array_bytes =
        (if is_compact then
          (* The compact table has no escaped mapped/source result tuples or
             rebound intern tree. Key/vector56N and borrowed fact-slot24nb
             metadata escape in the owner. Semantic-key pointers have their
             separate checked_text_charge; headers/factories keep8192.
             Ordinary Observation semantic data is unchanged.
             The row helper callee has fully unwound before this release. *)
          32+256*(nb+nd)-(56*(nb+nd)+24*nb)
        else 8*(4*nb+5*nd))+
        8*Vector.length atoms+32+8*Vector.length descriptors+32
      val test_before = test_workspace_scratch meter
      val _ = if !test_workspace_keep then ()
        else release_rows array_bytes
      val test_after = test_workspace_scratch meter
      val _ = test_workspace_drops :=
        (nb,nd,Vector.length atoms,Vector.length descriptors,
         array_bytes,test_before,test_after):: !test_workspace_drops
      val _ = (!test_v2_probe) "workspace-after"
      val _=if is_compact then (!test_identity_probe) "released" else ()
      val _ = (!test_v2_probe) "admission-before"
      val loaded = restore_checked_with
        (SOME {binding_count=nb,rows=rows})
        (if !test_counter_tree then NONE else SOME meter) (#current proofs) ctx table
      val _ = (!test_v2_probe) "admission-after"
      val _=if is_compact then (!test_identity_probe) "replayed" else ()
      val _ = #current proofs ()
      val _=if is_compact andalso !test_identity_seal_on_publish then
        V2Syntax.test_identity_seal meter else ()
    in loaded end) ()
      (* The entire row/replay callee has unwound. A failed compact owner
         never publishes its keys. Clear optional validation aliases first,
         then discard the materializer/factory and remaining row fees. *)
      fun discard ()=Thread_Attributes.with_attributes
        Thread_Attributes.no_interrupts (fn _=>case compact of NONE=>()
          | SOME mode=>let
              val V2Syntax.Meter {evictions,...}=meter
              val _=List.app (fn cell=>case !cell of NONE=>()
                | SOME clear=>ignore(Exn.capture clear ())) (!evictions)
              val V2Syntax.Meter {scratch,...}=meter
              val held_before= !scratch
              val V2Syntax.CheckedTextMode {charge,...}=mode
              val owned=(if !test_identity_view_refunded then 0 else
                #storage_fee view)+ !charge+ !row_owned
              val _=ignore(Exn.capture (#close view) ())
              val _=ignore(Exn.capture (V2Syntax.close_checked meter) mode)
              val _=ignore(Exn.capture (V2Syntax.release meter) (!row_owned))
              val _=row_owned:=0
              val _=test_identity_cleanups:=
                (held_before,owned,!scratch):: !test_identity_cleanups
            in () end)
      (* No view workspace operation is public until this returns. Seed
         its independent quota from the exact final successful occupancy,
         after validation/replay helpers unwind and only dead fees refund. *)
      fun seal_owner loaded = let
        val _=Option.app (fn {bindings,...}=>bindings()) (!owner_seal)
        val _=Thread_Attributes.with_attributes
          Thread_Attributes.no_interrupts (fn _=>let
            val refund=packed_transient+packed_fact_copy
            val _=if refund=0 then () else
              (V2Syntax.release meter refund;
               case compact of NONE=>raise CodecFailure
                   (Internal "packed owner receipt")
                 | SOME(V2Syntax.CheckedTextMode{charge,...})=>
                     charge:= !charge-refund)
            val V2Syntax.Meter{scratch,peak,...}=meter
            val _=(!test_identity_probe) "packed-quota-before"
            val _=Option.app (fn {quota,...}=>quota(!scratch,!peak))
              (!owner_seal)
          in owner_seal:=NONE;
             (!test_identity_probe) "packed-quota-after" end)
      in loaded end
      val final=case outcome of Exn.Res loaded=>Exn.capture seal_owner loaded
        | Exn.Exn error=>Exn.Exn error
    in case final of Exn.Res loaded=>loaded
      | Exn.Exn error=>(discard();Exn.reraise error) end) end

  fun decode_v2_owner certify current ctx prepared =
    decode_v2_owner_source certify
      (Standalone {current=current,context=ctx}) prepared
  fun decode_v2_owner_world world certify prepared =
    decode_v2_owner_source certify (SharedWorld world) prepared

  fun decode certify ctx wire = let
    val Context {names=target_names,...} = ctx
    val entry_environment = Context.snapshot ()
    val entry_generation = Context.mutation_serial ()
    fun live_current () =
      PolyML.pointerEq(entry_environment,Context.snapshot ()) andalso
      entry_generation=Context.mutation_serial () andalso
      PolyML.pointerEq(entry_environment,Context.snapshot ())
    val _ = if size wire >= 16 andalso size wire <= limit then ()
            else raise Fail "wire length"
    val stop = size wire - 8
    val prefix = String.substring (wire,0,stop)
    val _ = if String.substring (wire,stop,8) = checksum prefix then ()
            else raise Fail "CRC"
    val p = ref 0
    val _ = test_row_known := false
    fun take n = if n < 0 orelse n > stop - !p then raise Fail "truncated"
      else let val s = String.substring (wire,!p,n) in p := !p+n; s end
    val u = if !test_legacy_rows then oracle_row_word wire stop p
      else row_word wire stop p
    fun txt () = take (u ())
    fun list_limit maximum f = let val n = u ()
      fun go 0 acc = rev acc | go k acc = go (k-1) (f ()::acc)
      in if n > maximum orelse n > (stop - !p) div 4 then
           raise CodecFailure (Resource "count") else go n [] end
    fun list f = list_limit 4194304 f
    val _ = if take 8 = "HHDLTA01" then ()
      else raise CodecFailure (Unsupported "wire version")
    val len = u ()
    val _ = if len = stop - !p then () else raise Fail "body length"
    val strings = Vector.fromList (list txt)
    val _ = if ordered codec_string_compare (Vector.foldr op:: [] strings)
      then ()
            else raise Fail "unordered or duplicate string"
    val used_strings = Array.array (Vector.length strings,false)
    type docinfo = {compatibility:string, schema:string, subject:string option,
                    features:int list, raw_count:int}
    type newdoc = {key:string, subject:string option}
    val documents = Array.array (Vector.length strings,NONE : docinfo option)
    val new_documents = Array.array (Vector.length strings,NONE : newdoc option)
    (* True only when the original anonymous goal already passed the complete
       active validator for this captured destination. *)
    val active_documents = Array.array (Vector.length strings,false)
    val checked_premises = Array.array
      (Vector.length strings,NONE : string option)
    val remapped_premises = Array.array
      (Vector.length strings,NONE : (string * bool) option option)
    val active_premises = Array.array (Vector.length strings,false)
    val checked_origins = Array.array (Vector.length strings,false)
    val arities = ref (dempty codec_string_compare)
    val fuel = new_work (size wire)
    val reference_fuel = ref 0
    val _ = goal_stats := (0,0,0)
    val goal_cache = new_goal_cache live_current arities fuel 4096 33554432
    val feature_hash = if !test_plain_feature_hash then
      span_hash else new_feature_hash 65536 16777216
      (64 * IntInf.fromInt (size wire))
    val goal_for = #run goal_cache
    val check_control = control_checker ()
    val previous = ref (NONE : (int * int list) option)
    val rebound = ref (dempty index_compare)
    val rebound_intern = ref (dempty identity_compare)
    val rebound_next = ref 0
    val rebound_source_ids = Array.array
      (Vector.length strings,NONE : (string * int) option)
    val _ = test_rebound_hits := 0
    val _ = test_rebound_misses := 0
    val _ = test_rebound_exact_calls := 0
    fun rebound_id text = let
      val _ = test_rebound_exact_calls := !test_rebound_exact_calls+1
    in case Redblackmap.peek
      (!rebound_intern,identity_from_text text) of
        SOME n => n
      | NONE => let val n = !rebound_next
          val _ = if n < !test_rebound_limit then rebound_next := n+1
                  else raise CodecFailure (Resource "rebind intern entries")
          val _ = rebound_intern :=
            dadd (identity_from_text text) n (!rebound_intern)
        in n end end
    (* Call only after the document/premise caches establish this wire ID's
       exact target. Distinct source IDs still use authoritative exact
       interning; repeated IDs need no further long-key tree search. *)
    fun checked_rebound_id (i,text) =
      if !test_rebound_cache then (case Array.sub (rebound_source_ids,i) of
          SOME (canonical,n) =>
            (test_rebound_hits := !test_rebound_hits+1;
             (!test_rebound_probe) "hit";
             if PolyML.pointerEq (canonical,text) orelse
               codec_string_compare (canonical,text)=EQUAL then n
            else raise CodecFailure (Internal "rebind cache target"))
        | NONE => let
            val _ = test_rebound_misses := !test_rebound_misses+1
            val _ = (!test_rebound_probe) "miss"
            val n = rebound_id text
            val _ = Array.update (rebound_source_ids,i,SOME (text,n))
          in n end) else rebound_id text
    fun str_ref () = let val i = u ()
      val _ = spend_reference (size wire) reference_fuel
      val s = Vector.sub (strings,i)
      val _ = if Array.sub (used_strings,i) then () else spend_bytes (size s)
      val _ = Array.update (used_strings,i,true)
      in (i,s) end
    fun str () = #2 (str_ref ())
    fun descriptor () = let
      val version = u ()
      val _ = descriptor_version version
      val c = str ()
      val s = str ()
      val witness = case u () of 0 => NONE | 1 => SOME (str ())
        | _ => raise Fail "descriptor witness option"
      val _ = check_control (c,s)
      val _ = case witness of NONE => () | SOME w => check_control (w,"")
    in (c,s,witness) end
    val descriptors = Vector.fromList (list_limit 8192 descriptor)
    val descriptor_keys = Vector.foldr (fn ((c,s,_),rest) =>
      sequence "descriptor-v1" [c,s] :: rest) [] descriptors
    val _ = if ordered codec_string_compare descriptor_keys then ()
            else raise Fail "unordered or duplicate descriptor"
    val used_descriptors = Array.array (Vector.length descriptors,false)
    val certified = Array.array (Vector.length descriptors, NONE : bool option)
    fun refdesc () = let val i = u ()
      val d = Vector.sub (descriptors,i)
      val _ = Array.update (used_descriptors,i,true)
    in (i,d) end
    fun authorized i (compatibility,schema,witness) now_schema =
      case Array.sub (certified,i) of SOME answer => answer
      | NONE => let val answer = case witness of NONE => false
            | SOME certificate => same (schema,now_schema) andalso
                certify {compatibility=compatibility, schema=schema,
                         witness=certificate}
          in Array.update (certified,i,SOME answer); answer end
    fun opt_ref () = case u () of 0 => NONE | 1 => SOME (str_ref ())
      | _ => raise Fail "option"
    val number = if !test_legacy_rows then oracle_row_number wire stop p u
      else row_number wire stop p u
    fun record () = let
      val (key_id,key) = str_ref ()
      val (descriptor_id, (compatibility,schema,witness)) = refdesc ()
      val subject_ref = opt_ref ()
      val subject_fact = Option.map #2 subject_ref
      val _ = test_row_known := Option.isSome (Array.sub (documents,key_id))
      val features = list_limit (#features limits) number
      val premise_refs = list_limit 20 str_ref
      val premises = map #2 premise_refs
      val origin_refs = list str_ref
      val (representative_id,representative) = str_ref ()
      val _ = if List.exists (fn (id,_) => id = representative_id)
        origin_refs then () else raise Fail "representative provenance"
      val origins = map #2 (List.filter
        (fn (id,_) => id <> representative_id) origin_refs) @ [representative]
      val original_key = identity_key_from_text (key,premises)
      val indexed_key = (key_id,map #1 premise_refs)
      val _ = case !previous of NONE => () | SOME old =>
        if index_compare (old,indexed_key)=LESS then ()
        else raise Fail "duplicate or unordered proof"
      val _ = previous := SOME indexed_key
      val base_bytes = u ()
      val incidences = u ()
      val _ = if base_bytes = 8 * (1 + length premises) then ()
              else raise Fail "base bytes"
      val _ = if null origins orelse
                 not (ordered Int.compare (map #1 origin_refs))
              orelse not (ordered Int.compare (map #1 premise_refs)) then
                raise Fail "noncanonical proof sets" else ()
      val _ = check_control (compatibility,schema)
      val Context {compatibility=now, schema=now_schema, ...} = ctx
      (* Validate every source premise even when it cannot be projected.
         Mapping is cached separately from live-goal validation, allowing an
         unavailable premise to retain this record as inactive. *)
      fun check_saved (i,name) = case Array.sub (checked_premises,i) of
          SOME c => if same (c,compatibility) then ()
                    else raise Fail "premise context"
        | NONE => (saved goal_for false compatibility name;
                   Array.update (checked_premises,i,SOME compatibility))
      val _ = app check_saved premise_refs
      val _ = if length premises <= 20 andalso
                 incidences <= #incidences limits then ()
              else raise CodecFailure (Resource "proof")
      fun target_saved (i,name) = case Array.sub (remapped_premises,i) of
          SOME (SOME mapped) => mapped
        | SOME NONE => raise UnavailableBinding
        | NONE => (case span_fields "saved-premise"
            {owner=name,start=0,len=size name} of
            [old,n,statement] => let
              val old = span_text old and n = span_text n
              val candidate = if old=now then name else
                sequence "saved-premise" [now,n,span_text statement]
              val actual = Redblackmap.peek (target_names,n)
            in case actual of SOME {identity=lazy_identity,pure,...} =>
              let val canonical = Susp.force lazy_identity in
                if same (old,compatibility) andalso
                   codec_string_compare (canonical,candidate)=EQUAL then
                  let val mapped = (canonical,pure)
                  in Array.update (remapped_premises,i,SOME (SOME mapped));
                     mapped end
                else (Array.update (remapped_premises,i,SOME NONE);
                      raise UnavailableBinding) end
              | NONE => (Array.update (remapped_premises,i,SOME NONE);
                         raise UnavailableBinding) end
          | _ => raise Fail "saved identity")
      fun rebind_saved (item as (i,_)) = let
        val mapped as (canonical,_) = target_saved item
        val _ = if Array.sub (active_premises,i) then () else
          (* target_saved matched the complete captured identity. A neutral
             proof for this wire ID in the same context already checked its
             goal and registered the same descriptor's type arities. Saved
             subjects without that proof and changed contexts still
             validate. *)
          (let val checked_here = !test_premise_proofs andalso
               (case Array.sub (checked_premises,i) of
                  SOME c => c=now | NONE => false)
           in if checked_here then () else saved goal_for false now canonical;
              Array.update (active_premises,i,true) end)
      in mapped end
      fun targets_available [] = true
        | targets_available (item::rest) =
            ((ignore (target_saved item); targets_available rest)
             handle UnavailableBinding => false)
      fun combined_goal _ _ text =
        ((!test_combined_probe) (); #combined goal_cache compatibility now text)
      val _ = app (fn (i,value) => if Array.sub (checked_origins,i) then ()
        else (origin value; Array.update (checked_origins,i,true))) origin_refs
      val raw_count = case Array.sub (documents,key_id) of
          SOME {compatibility=c,schema=sc,subject=sub,features=fs,
                raw_count=n} =>
            if same (c,compatibility) andalso same (sc,schema) andalso
               same_opt (sub,subject_fact) andalso fs=features then n
            else raise Fail "inconsistent document fields"
        | NONE => let
            (* Active validation includes all neutral canonicality checks.
               Only eagerly combine when projection is known to be possible;
               otherwise retain the neutral-only behavior for missing facts. *)
            val combined = not (Option.isSome subject_ref) andalso
              authorized descriptor_id (compatibility,schema,witness)
                now_schema andalso targets_available premise_refs
            val n = document_with_hash feature_hash
              (if combined then combined_goal else goal_for)
              combined key compatibility schema subject_fact features
            val _ = Array.update (documents,key_id,SOME
              {compatibility=compatibility,schema=schema,subject=subject_fact,
               features=features,raw_count=n})
            val _ = if combined then
              Array.update (active_documents,key_id,true) else ()
          in n end
      val _ = if incidences = raw_count * length premises then ()
              else raise Fail "incidences"
      fun make (key,compatibility,subject_fact,premises) provenance = let
        val key=identity_from_text key
        val premises=map identity_from_text premises
        val doc = {key=key, compatibility=compatibility, schema=schema,
                   subject_fact=Option.map identity_from_text subject_fact,
                   features=features}
      in Observation {key=(key,premises), document=doc, premises=premises,
           provenance=provenance, bytes=base_bytes + size (frame provenance),
           incidences=incidences} end
      val original =
        map (make (key,compatibility,subject_fact,premises)) origins
      val projected =
        if authorized descriptor_id (compatibility,schema,witness) now_schema
           andalso targets_available premise_refs
        then (let
          val {key=key',subject} = case Array.sub (new_documents,key_id) of
              SOME info => info
            | NONE => let
                val (subj,fs) = case span_fields "document"
                    {owner=key,start=0,len=size key} of
                    [_,_,u,f] => (u,f) | _ => raise Fail "rebind document"
                val compatible = compatibility=now
                val (subject,changed) = case (span_frames subj,subject_ref) of
                    ([tag,g],NONE) => if span_text tag="anonymous" then
                      (if Array.sub (active_documents,key_id) then ()
                       else goal_for now true (span_text g);
                       (NONE,if compatible then NONE else
                         SOME (sequence "anonymous" [span_text g])))
                      else raise Fail "rebind subject"
                  | ([tag,v],SOME refvalue) => if span_text tag="saved" then
                      let
                        val (v',_) = rebind_saved refvalue
                        val unchanged = compatible andalso
                          Substring.compare (Substring.full v',
                            Substring.substring
                              (#owner v,#start v,#len v))=EQUAL
                      in (SOME v',if unchanged then NONE else
                            SOME (sequence "saved" [v'])) end
                      else raise Fail "rebind subject"
                  | _ => raise Fail "rebind subject"
                val newkey = case changed of NONE => key | SOME subj' =>
                  sequence "document" [now,schema,subj',span_text fs]
                (* Full document validation above checked the descriptor,
                   schema, subject, feature frame and hashes. After the active
                   goal check/rebind, equal components retain their original
                   subject/key representation; changed components rebuild it.
                   Parsing, quota charges and exact binding checks all remain
                   on the same path before either representation is used. *)
                val info = {key=newkey,subject=subject}
                val _ = Array.update (new_documents,key_id,SOME info)
              in info end
          val mapped = map rebind_saved premise_refs
          val ps = map #1 mapped
          (* Every target binding above matched its full captured identity.
             Cache-derived purity excludes only effective count premises;
             all original dependencies remain in the observation and quotas. *)
          val effective_ps = List.mapPartial
            (fn ((i,_),(p,is_pure)) =>
              if is_pure then NONE else SOME (i,p))
            (ListPair.zip (premise_refs,mapped))
          val final_key = (checked_rebound_id (key_id,key'),
            ListPair.map (fn ((i,_),(p,_)) => checked_rebound_id (i,p))
              (premise_refs,mapped))
          val _ = track_collision rebound final_key indexed_key
          val indexed_premises = ListPair.zip (#2 final_key,ps)
        in SOME (map (make (key',now,subject,ps)) origins,
             map (fn (i,p)=>(i,identity_from_text p)) effective_ps,
             map (fn (i,p)=>(i,identity_from_text p)) indexed_premises) end
        handle UnavailableBinding => NONE)
        else NONE
    in (original,projected) end
    val rows = list_limit (#observations limits) record
    fun row_incidences ((original,_),n) = case original of
        Observation {incidences,...} :: _ =>
          if incidences <= #total_incidences limits - n then n+incidences
          else raise CodecFailure (Resource "total incidences")
      | [] => raise Fail "empty provenance"
    val _ = grant_incidence (foldl row_incidences 0 rows)
    val _ = if !p = stop then () else raise Fail "trailing"
    val _ = if Array.all (fn b => b) used_strings then ()
            else raise Fail "unused string"
    val _ = if Array.all (fn b => b) used_descriptors then ()
            else raise Fail "unused descriptor"
  in restore_checked NONE (fn () => ()) ctx (CheckedTable
    {rows=rows,descriptors=descriptors,
     source_id_count=Vector.length strings,rebound_id_count= !rebound_next,
     direct_ids=false,
     rebound_intern= !rebound_intern}) end
  fun projection (Loaded {projection,...}) = projection
  fun retained_usage (Loaded {retained,...}) = usage retained
  fun inactive_count (Loaded {inactive,...}) = inactive
end
fun codec_guard wire_bound action argument =
  let val scan = Codec.new_scan wire_bound in
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val old = !(Codec.byte_budget)
      val old_scan = !(Codec.scan_budget)
      val old_restore = !(Codec.shared_restore)
      val _ = Codec.shared_restore := SOME (ref 0)
      val _ = codec_compare_stats := (0,0)
      val _ = Codec.long_type_stats := (0,0)
      val _ = Codec.long_type_cache_hits := 0
      val _ = Codec.canonical_scan := 0
      val old_comparison = !(Codec.comparison_budget)
      val old_bytes = !codec_compare_bytes
      val old_steps = !codec_compare_steps
      val old_cache = !codec_compare_cache
      val _ = Codec.byte_budget := SOME (ref 0)
      val _ = Codec.scan_budget := SOME scan
      val _ = Codec.comparison_budget := SOME (ref 0)
      val _ = codec_compare_bytes := Codec.spend_scan
      val _ = codec_compare_steps := Codec.spend_comparison
      val _ = codec_compare_cache := SOME (ref [])
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action argument)) ()
      val _ = codec_compare_cache := old_cache
      val _ = codec_compare_steps := old_steps
      val _ = codec_compare_bytes := old_bytes
      val _ = Codec.comparison_budget := old_comparison
      val _ = Codec.byte_budget := old
      val _ = Codec.scan_budget := old_scan
      val _ = Codec.shared_restore := old_restore
    in Exn.release result end)
  end
  handle e as CodecFailure _ => raise e
       | Interrupt => raise Interrupt
       | e as IO.Io _ => raise CodecFailure (Io (General.exnMessage e))
       | e as OS.SysErr _ => raise CodecFailure (Io (General.exnMessage e))
       | Subscript => raise CodecFailure (Malformed "invalid reference")
       | Overflow => raise CodecFailure (Resource "arithmetic overflow")
       | Size => raise CodecFailure (Resource "allocation size")
       | Fail why => raise CodecFailure (Malformed why)
       | e => raise CodecFailure (Internal (General.exnMessage e))
type owner_part = Codec.loaded
fun authority_certificate NONE _ = NONE
  | authority_certificate (SOME authority) {compatibility,schema} =
      (case hhAuthority.descriptor authority of NONE => NONE
       | SOME witness => if hhAuthority.certify authority
           {compatibility=compatibility,schema=schema,witness=witness}
         then SOME witness else NONE)
val part_projection = Codec.projection
val part_retained_usage = Codec.retained_usage
val part_inactive_count = Codec.inactive_count
fun part_add {epoch=token, observation=obs as Observation
      {key,document,provenance,...}, authority} (prior as Codec.Loaded
      {projection,retained,inactive,witnesses,source_keys}) =
  let
    val _ = if token = epoch projection then () else raise Reject StaleEpoch
    val State {observations=originals,...} = retained
    val source = Redblackmap.peek (source_keys,key)
    val original = case source of
      SOME original_key =>
        let val e = dfind original_key originals
            val Observation {key,document,premises,incidences,...} =
              #observation e
        in Observation {key=key,document=document,premises=premises,
             provenance=provenance,
             bytes=8 * (1 + length premises) + size (frame provenance),
             incidences=incidences} end
    | NONE => obs
    val Observation {key=original_key,document=original_doc,...} = original
    val descriptor = sequence "descriptor-v1"
      [#compatibility original_doc,#schema original_doc]
    val existing_witness = Redblackmap.peek (witnesses,descriptor)
    val witness = case source of SOME _ => NONE | NONE =>
      authority_certificate authority
        {compatibility= #compatibility document,schema= #schema document}
    val _ = case source of SOME _ => () | NONE =>
      (if dmem original_key originals then
         raise Reject (Invalid "ambiguous inactive evidence") else ();
       case existing_witness of
         NONE => ()
       | SOME prior_witness => if prior_witness = witness then ()
           else raise Reject (Invalid "conflicting descriptor witness"))
    val projected = add {epoch=token,observation=obs} projection
    val _ = case #outcome projected of Rejected why => raise Reject why
      | _ => ()
    val kept = add {epoch=epoch retained,observation=original} retained
    val _ = case #outcome kept of Rejected why => raise Reject why | _ => ()
    val was_new = not (dmem original_key originals)
    val State {context=projected_context,...} = #state projected
    val is_active = not (Option.isSome (status projected_context obs))
    val witnesses' = case existing_witness of SOME _ => witnesses
      | NONE => dadd descriptor witness witnesses
    val source_keys' = dadd key original_key source_keys
    val inactive' = inactive +
      (if was_new andalso not is_active then 1 else 0)
    val pw = #work projected and kw = #work kept
    val work = {observations= #observations pw + #observations kw,
      premises= #premises pw + #premises kw, cells= #cells pw + #cells kw,
      features= #features pw + #features kw, library= #library pw + #library kw}
  in {stored=Codec.Loaded {projection= #state projected,
        retained= #state kept,inactive=inactive',witnesses=witnesses',
        source_keys=source_keys'}, outcome= #outcome projected,
        work=work} end
  handle Reject why => {stored=prior, outcome=Rejected why, work=no_work}

(* Each owner is an independent evidence namespace. Only certified owners
   contribute to the projection; stamps preserve its latest representative. *)
type owner = {part : owner_part, writable : bool, format : int,
              fence : hhAuthority.namespace_fence option}
fun context_fence (Context {namespace_generation,...}) = namespace_generation
type stamp = {owner : int, source : observation_key,
              origin : string, time : int}
fun stamp_key_compare ((i,key),(j,other)) = case Int.compare (i,j) of
  EQUAL => observation_compare (key,other) | order => order
type stamps = ((int * observation_key),stamp) Redblackmap.dict
datatype stored = Stored of
  {context : context, owners : owner list, projection : state,
   stamps : stamps, next_time : int, format : int}
fun bounded_add limit a b = if b < 0 orelse a > limit-b then
  raise CodecFailure (Resource "aggregate owner quota") else a+b
fun totals owners = let
  fun one ({part,...}:owner, (o1,d,i,b)) = let
    val u = part_retained_usage part
  in (bounded_add (#observations limits) o1 (#observations u),
      bounded_add (#documents limits) d (#documents u),
      bounded_add (#total_incidences limits) i (#incidences u),
      bounded_add (#payload_bytes limits) b (#payload_bytes u)) end
in foldl one (0,0,0,0) owners end
fun snapshot_projection (Stored {projection,...}) = projection
fun snapshot_retained_usage (Stored {owners,projection,...}) = let
  val (o1,d,i,b) = totals owners
in {observations=o1,documents=d,active= #active (usage projection),
    incidences=i,payload_bytes=b} end
fun snapshot_inactive_count (Stored {owners,...}) =
  foldl (fn ({part,...}:owner,n) => n + part_inactive_count part) 0 owners
fun entries_filtered active_only (State {observations,...}) = let
  fun row (_, e:entry) = if active_only andalso Option.isSome (#reason e)
    then [] else let
    val Observation {key,document,premises,provenance,incidences,...} =
      #observation e
    fun make p = Observation {key=key,document=document,premises=premises,
      provenance=p,bytes=8*(1+length premises)+size(frame p),
      incidences=incidences}
    val rest = List.filter (fn (p,_) => p <> provenance) (dlist (#provenance e))
  in map (make o #1) rest @ [make provenance] end
in List.concat (map row (dlist observations)) end
fun entries state = entries_filtered false state
fun active_entries state = entries_filtered true state
fun project_general owners ctx = let
  fun insert (obs, state) = let
    val result = add {epoch=epoch state,observation=obs} state
  in case #outcome result of Rejected _ =>
       raise CodecFailure (Resource "owner projection")
     | Incompatible _ => raise CodecFailure (Internal "owner projection")
     | _ => #state result end
in foldl (fn ({part,...}:owner,s) =>
  foldl insert s (active_entries (part_projection part))) (empty ctx) owners end
(* A decoded owner already contains its validated, fresh active projection.
   Replaying it is only needed to union multiple independent owners. *)
fun project [] ctx = empty ctx
  | project [({part,...}:owner)] _ = part_projection part
  | project owners ctx = project_general owners ctx
fun source_entry ({part=Codec.Loaded {retained,...},...}:owner) source = let
  val State {observations,...} = retained
in case Redblackmap.peek (observations,source) of
  SOME e => e | NONE => raise CodecFailure (Malformed "stamp record") end

fun stamp_projection _ [] projection = projection
  | stamp_projection owners stamps projection = let
  fun inverse ({part=Codec.Loaded {source_keys,...},...}:owner) =
    Redblackmap.foldl (fn (target,source,table) => dadd source target table)
      (dempty observation_compare) source_keys
  val inverse_indexes = Vector.fromList (map inverse owners)
  fun apply ({owner,source,origin,...}:stamp,state) = let
    val group = List.nth (owners,owner)
    val e = source_entry group source
    val _ = if dmem origin (#provenance e) then () else
      raise CodecFailure (Malformed "stamp provenance")
  in case Redblackmap.peek (Vector.sub(inverse_indexes,owner),source) of
    NONE => state | SOME target => let
    val State {context,lineage,epoch,observations,documents,premise_ids,
               counts,df,ndocs,active,bytes,incidences} = state
    val entry = case Redblackmap.peek (observations,target) of SOME e => e
      | NONE => raise CodecFailure (Malformed "stamp projection")
    val _ = if dmem origin (#provenance entry) then () else
      raise CodecFailure (Malformed "stamp projection provenance")
    val Observation {key,document,premises,incidences=obsinc,...} =
      #observation entry
    val obs = Observation {key=key,document=document,premises=premises,
      provenance=origin,bytes=8*(1+length premises)+size(frame origin),
      incidences=obsinc}
    val os = dadd target {observation=obs,provenance= #provenance entry,
      reason= #reason entry,effective= #effective entry} observations
  in State {context=context,lineage=lineage,epoch=epoch,observations=os,
       documents=documents,premise_ids=premise_ids,counts=counts,df=df,
       ndocs=ndocs,active=active,bytes=bytes,incidences=incidences} end end
  fun by_time (a:stamp) (b:stamp) = #time a <= #time b
in foldl apply projection (sort by_time stamps) end
(* Keep original owners and their source maps while changing the session
   projection. Only already-authorized records occur in each owner projection;
   unproved records remain solely in retained storage. *)
fun stored_recontext ctx
    (Stored {owners,projection=old,stamps,next_time,format,...}) = let
  val start = Context.mutation_serial ()
  val _ = if current_context ctx then ()
          else raise CodecFailure (Unauthorized "stale context")
  fun change ({part=Codec.Loaded {projection,retained,witnesses,
                                 source_keys,...},writable,fence,format}
      :owner) = let
    val valid = namespace_generation_matches fence
    val reason = if valid then NONE else SOME "namespace provenance changed"
    val projected = #state (recontext_with reason ctx projection)
    val State {lineage,epoch,observations,documents,premise_ids,counts,df,
               ndocs,active,bytes,incidences,...} = projected
    val projected = State {context=ctx,lineage=lineage,epoch=epoch,
      observations=observations,documents=documents,premise_ids=premise_ids,
      counts=counts,df=df,ndocs=ndocs,active=active,bytes=bytes,
      incidences=incidences}
    val inactive = #observations (usage retained) - #active (usage projected)
  in {part=Codec.Loaded {projection=projected,retained=retained,
        inactive=inactive,witnesses=witnesses,source_keys=source_keys},
      writable=writable,fence=fence,format=format}:owner end
  val updated = map change owners
  val stamp_list = map #2 (dlist stamps)
  fun inverse ({part=Codec.Loaded {source_keys,...},...}:owner) =
    Redblackmap.foldl (fn (target,source,table) => dadd source target table)
      (dempty observation_compare) source_keys
  val indexes = Vector.fromList (map inverse updated)
  fun visible ({owner,source,...}:stamp) =
    case Redblackmap.peek (Vector.sub (indexes,owner),source) of
      NONE => false
    | SOME target => let
        val State {observations,...} = part_projection (#part
          (List.nth (updated,owner)))
      in case Redblackmap.peek (observations,target) of
           SOME e => not (Option.isSome (#reason e)) | NONE => false end
  val projected = stamp_projection updated (List.filter visible stamp_list)
    (project updated ctx)
  val State {lineage,epoch,...} = old
  val State {context,observations,documents,premise_ids,counts,df,ndocs,
             active,bytes,incidences,...} = projected
  val publication = State {context=context,lineage=lineage,epoch=epoch,
    observations=observations,documents=documents,premise_ids=premise_ids,
    counts=counts,df=df,ndocs=ndocs,active=active,bytes=bytes,
    incidences=incidences}
  val _ = if current_context ctx andalso start = Context.mutation_serial ()
          then () else raise CodecFailure (Unauthorized "stale context")
in Stored {context=ctx,owners=updated,projection=publication,stamps=stamps,
           next_time=next_time,format=format} end

fun control owners stamps = let
  val bytes = ref 0 and count = ref 0
  fun charge n = if n < 0 orelse n > 16777216 - !bytes then
      raise CodecFailure (Resource "owner control bytes")
    else bytes := !bytes+n
  fun one ({part=Codec.Loaded {witnesses,...},...}:owner) =
    app (fn (key,w) => (count := !count+1;
      if !count > 8192 then raise CodecFailure (Resource "owner descriptors")
      else (charge (size key);
            case w of NONE => () | SOME s => charge(size s))))
      (dlist witnesses)
  val _ = app one owners
  val stamp_count = Redblackmap.numItems stamps
  val _ = if stamp_count > #observations limits then
      raise CodecFailure (Resource "stamp count") else ()
  val _ = charge (stamp_count * 16)
in () end
fun ordinal cmp value xs = let
  fun find _ [] = raise CodecFailure (Internal "missing owner reference")
    | find i (x::rest) = if cmp (value,x)=EQUAL then i else find (i+1) rest
in find 0 xs end
fun part_rows ({part=Codec.Loaded {retained=State {observations,...},...},...}
               :owner) = dlist observations
fun owner_indexes owners = map (fn owner => let
  fun insert ((key,e),(n,table)) = (n+1,dadd key (n,e) table)
  val (_,table) = foldl insert (0,dempty observation_compare) (part_rows owner)
in table end) owners
fun stamp_wire indexes ({owner,source,origin,time}:stamp) = let
  val table = Vector.sub (indexes,owner)
  val (ri,e) = dfind source table
  val oi = ordinal codec_string_compare origin (map #1 (dlist (#provenance e)))
in Codec.word owner ^ Codec.word ri ^ Codec.word oi ^ Codec.word time end

fun owner_wire_as force
    ({part=Codec.Loaded {retained,witnesses,...},format,...}:owner) =
  (if force orelse format=2 then Codec.encode_v2 else Codec.encode)
    (fn {compatibility,schema} =>
    dfind (sequence "descriptor-v1" [compatibility,schema]) witnesses) retained
fun bounded_pieces make values = let
  fun step (value,(used,pieces)) = let
    val piece = make value
    val n = size piece
    val _ = if n <= Codec.limit-4-used then ()
      else raise CodecFailure (Resource "owner wire")
  in (used+4+n,piece::pieces) end
  val (_,pieces) = foldl step (0,[]) values
in rev pieces end
fun encode_groups_as force version owners stamps = let
  val _ = ignore (totals owners)
  val _ = control owners stamps
  val _ = if length owners <= 64 then () else
    raise CodecFailure (Resource "owner count")
  val stamps = map #2 (dlist stamps)
  val pieces = bounded_pieces (owner_wire_as force) owners
  val indexes = Vector.fromList (owner_indexes owners)
  val body = Codec.bounded_concat [Codec.word 1,Codec.seq Codec.text pieces,
    Codec.seq (stamp_wire indexes) stamps]
  val structured = List.exists (fn (owner:owner) => #format owner=2) owners
  val magic = if force orelse version=2 orelse structured then "HHDLTA02"
    else "HHDLTA01"
  val prefix = Codec.bounded_concat [magic,Codec.text body]
in Codec.envelope prefix (Codec.checksum prefix) end
fun encode_groups owners stamps = encode_groups_as false 1 owners stamps
(* This conservative upper bound covers repeated table framing, feature-hash
   text, proof references, descriptors and group/stamp overhead before the
   exact wire length exists. The final check always uses that exact length. *)
fun encoding_wire_bound payload observations owners = let
  val n = IntInf.fromInt payload * 16 + IntInf.fromInt observations * 4096 +
    IntInf.fromInt owners * 4096 + 16777216 + 1024
in IntInf.toInt (IntInf.min (IntInf.fromInt Codec.limit,n)) end
fun finish_wire wire = let
  val {limit,...} = Codec.new_scan (size wire)
  val _ = if Codec.scan_used () <= !limit then ()
    else raise CodecFailure (Resource "comparison scan")
in wire end
fun encode_retained (Stored {owners,stamps,format,...}) = let
  val (observations,_,_,payload) = totals owners
  val bound = encoding_wire_bound payload observations (length owners)
in codec_guard bound (fn () => finish_wire
    (encode_groups_as false format owners stamps)) () end
(* The general path retains the grouped semantics for mixed descriptors. *)
fun encode_snapshot_format version prefer_single authority
    (state as State {context,observations=source,...}) = let
  val {observations,payload_bytes,...} = usage state
  val bound = encoding_wire_bound payload_bytes observations 64
in codec_guard bound (fn () => let
    val encode_owner = if version=2 then Codec.encode_v2 else Codec.encode
    fun general () = let
    val groups = ref (dempty codec_string_compare)
    fun insert (obs as Observation {document,...}) = let
      val {compatibility,schema,...} = document
      val key = sequence "descriptor-v1" [compatibility,schema]
      val group = case Redblackmap.peek (!groups,key) of
          NONE => let val witness = authority_certificate authority
            {compatibility=compatibility,schema=schema}
          in (witness,empty context) end
        | SOME pair => pair
      val result = add {epoch=0,observation=obs} (#2 group)
      val _ = case #outcome result of Rejected _ =>
          raise CodecFailure (Resource "owner split") | _ => ()
    in groups := dadd key (#1 group,#state result) (!groups) end
    val _ = app insert (entries state)
    val indexed = dlist (!groups)
    val _ = if length indexed <= 64 then ()
      else raise CodecFailure (Resource "owner count")
    fun piece (key,(witness,part)) = encode_owner
      (fn {compatibility,schema} => if sequence "descriptor-v1"
        [compatibility,schema]=key then witness else
        raise CodecFailure (Internal "owner split descriptor")) part
    val _ = foldl (fn ((key,(witness,part)),(o1,d,i,b,c)) => let
      val u = usage part
      val control_bytes = size key +
        (case witness of NONE => 0 | SOME w => size w)
      in (bounded_add (#observations limits) o1 (#observations u),
          bounded_add (#documents limits) d (#documents u),
          bounded_add (#total_incidences limits) i (#incidences u),
          bounded_add (#payload_bytes limits) b (#payload_bytes u),
          bounded_add 16777216 c control_bytes) end) (0,0,0,0,0) indexed
    in bounded_pieces piece indexed end

    datatype descriptor_count = NoDescriptor
      | OneDescriptor of string * string | SeveralDescriptors
    fun detect (_,entry:entry,prior) = case prior of
        SeveralDescriptors => SeveralDescriptors
      | _ => let
          val Observation {document,...} = #observation entry
          val compatibility = #compatibility document
          val schema = #schema document
        in case prior of NoDescriptor => OneDescriptor (compatibility,schema)
          | OneDescriptor (old,old_schema) =>
              if codec_string_compare (old,compatibility) = EQUAL andalso
                 codec_string_compare (old_schema,schema) = EQUAL
              then prior else SeveralDescriptors
          | SeveralDescriptors => SeveralDescriptors end
    fun single compatibility schema = let
      val key = sequence "descriptor-v1" [compatibility,schema]
      val witness = authority_certificate authority
        {compatibility=compatibility,schema=schema}
      val control_bytes = size key +
        (case witness of NONE => 0 | SOME w => size w)
      val u = usage state
      val _ = bounded_add (#observations limits) 0 (#observations u)
      val _ = bounded_add (#documents limits) 0 (#documents u)
      val _ = bounded_add (#total_incidences limits) 0 (#incidences u)
      val _ = bounded_add (#payload_bytes limits) 0 (#payload_bytes u)
      val _ = bounded_add 16777216 0 control_bytes
      fun certificate {compatibility=c,schema=s} =
        if codec_string_compare (c,compatibility) = EQUAL andalso
           codec_string_compare (s,schema) = EQUAL then witness
        else raise CodecFailure (Internal "owner split descriptor")
    in [encode_owner certificate state] end
    val descriptors = if prefer_single then
        Redblackmap.foldl detect NoDescriptor source else SeveralDescriptors
    val wires = case descriptors of OneDescriptor (c,s) => single c s
      | _ => general ()
    val body = Codec.bounded_concat [Codec.word 1,Codec.seq Codec.text wires,
                                     Codec.word 0]
    val magic = if version=2 then "HHDLTA02" else "HHDLTA01"
    val prefix = Codec.bounded_concat [magic,Codec.text body]
  in finish_wire (Codec.envelope prefix (Codec.checksum prefix)) end) () end
fun encode_snapshot_with prefer_single authority state =
  encode_snapshot_format 1 prefer_single authority state
fun encode_snapshot authority state =
  encode_snapshot_format 2 true authority state
fun encode_snapshot_v2 authority state =
  encode_snapshot_format 2 true authority state
fun encode_retained_v2 (Stored {owners,stamps,...}) = let
  val (observations,_,_,payload) = totals owners
  val bound = encoding_wire_bound payload observations (length owners)
in codec_guard bound
  (fn () => finish_wire (encode_groups_as true 2 owners stamps)) () end

fun decode_snapshot_v1 {context = ctx,authority} wire =
  codec_guard (size wire) (fn () => let
    val generation_at_start = Context.mutation_serial ()
    fun current () = if current_context ctx andalso
      generation_at_start = Context.mutation_serial () andalso
      (case authority of NONE => true | SOME _ => live_context ctx) then ()
      else raise CodecFailure (Unauthorized "stale context")
    val _ = current ()
    val _ = if size wire >= 24 andalso size wire <= Codec.limit then ()
      else raise CodecFailure (Resource "wire length")
    val stop = size wire-8
    val prefix = String.substring(wire,0,stop)
    val _ = if String.substring(wire,stop,8)=Codec.checksum prefix then ()
      else raise Fail "CRC"
    val pos = ref 0
    fun take n = if n<0 orelse n>stop- !pos then raise Fail "truncated"
      else let val value=String.substring(wire,!pos,n)
           in pos := !pos+n; value end
    fun u () = foldl (fn (c,n) => n*256+Char.ord c) 0
      (String.explode(take 4))
    fun txt () = take (u ())
    fun many maximum f = let val n=u ()
      fun loop 0 acc = rev acc | loop i acc = loop (i-1) (f ()::acc)
      in if n>maximum orelse n>(stop- !pos) div 4 then
           raise CodecFailure (Resource "count") else loop n [] end
    val _ = if take 8="HHDLTA01" then ()
      else raise CodecFailure (Unsupported "wire version")
    val length = u ()
    val _ = if length=stop- !pos then () else raise Fail "body length"
    val _ = if u ()=1 then () else raise CodecFailure (Unsupported "groups")
    fun certify descriptor = case authority of NONE => false
      | SOME token => hhAuthority.certify token descriptor
    fun read_owner () = let
      val part as Codec.Loaded {retained,witnesses,...} =
        Codec.decode certify ctx (txt ())
      val _ = if #observations (usage retained) > 0 andalso
        Redblackmap.numItems witnesses = 1 then ()
        else raise Fail "empty or mixed-descriptor owner"
    in {part=part,writable=false,fence=context_fence ctx,format=1}
      :owner end
    val owner_count = u ()
    val _ = if owner_count <= 64 andalso owner_count <= (stop- !pos) div 4
      then () else raise CodecFailure (Resource "owner count")
    fun read_owners 0 acc = rev acc
      | read_owners n acc = let
          val owner = read_owner ()
          val next = owner::acc
          val _ = ignore (totals next)
          val _ = control next (dempty stamp_key_compare)
        in read_owners (n-1) next end
    val owners = read_owners owner_count []
    val owner_vector = Vector.fromList owners
    val row_vectors = Vector.map (Vector.fromList o part_rows) owner_vector
    val prior = ref (NONE : (int * int) option)
    val seen_times = ref (dempty Int.compare)
    fun read_stamp () = let
      val id=u ()
      val record=u ()
      val origin=u ()
      val time=u ()
      val _ = case !prior of NONE => () | SOME (a,b) =>
        if a<id orelse (a=id andalso b<record) then ()
        else raise Fail "stamp order"
      val _ = prior := SOME (id,record)
      val _ = if time>0 andalso not(dmem time (!seen_times)) then
        seen_times := dadd time () (!seen_times) else raise Fail "stamp time"
      val (source,e) = Vector.sub(Vector.sub(row_vectors,id),record)
      val origins = Vector.fromList(map #1 (dlist (#provenance e)))
      val origin = Vector.sub(origins,origin)
    in {owner=id,source=source,origin=origin,time=time}:stamp end
    val stamp_list = many (#observations limits) read_stamp
    val _ = if !pos=stop then () else raise Fail "trailing bytes"
    val stamps = foldl (fn (s:stamp,table) =>
      dadd (#owner s,#source s) s table)
      (dempty stamp_key_compare) stamp_list
    val _ = control owners stamps
    val max_time = foldl (fn (s:stamp,n) => Int.max (#time s,n)) 0 stamp_list
    val projection = stamp_projection owners stamp_list (project owners ctx)
    val _ = current ()
  in Stored {context=ctx,owners=owners,projection=projection,
             stamps=stamps,next_time=max_time+1,format=1} end) ()

(* V2 obtains all exact owner lengths before replay. Legacy dispatch below
   enters the original guard and parser without passing this preflight. *)
fun decode_snapshot_v2 {context=ctx,authority} wire =
  codec_guard Codec.limit (fn () => let
    val generation = Context.mutation_serial ()
    val environment = Context.snapshot ()
    val namespace = hhAuthority.capture_namespace_fence ()
    fun current () = if current_context ctx andalso
      PolyML.pointerEq(environment,Context.snapshot ()) andalso
      generation=Context.mutation_serial () andalso
      (case namespace of NONE => true | SOME _ =>
        namespace_generation_matches namespace) andalso
      (case authority of NONE => true | SOME _ => live_context ctx) then ()
      else raise CodecFailure (Unauthorized "stale v2 capture")
    val _ = current ()
    val world = V2World.capture {context=ctx,environment=environment,
      generation=generation,namespace=namespace,
      live=Option.isSome authority}
    val _ = if size wire>=24 andalso size wire<=Codec.limit then () else
      raise CodecFailure (Resource "wire length")
    val meter = Codec.V2Syntax.new_meter ()
    val stop = size wire-8
    val _ = if String.substring(wire,stop,8)=
      Codec.V2Syntax.checksum_view meter {owner=wire,start=0,len=stop}
      then () else raise Fail "CRC"
    val outer_position = ref 8
    val u = Codec.row_word wire stop outer_position
    val body_length = u ()
    val _ = if body_length=stop- !outer_position then () else
      raise Fail "body length"
    val _ = if u ()=1 then () else
      raise CodecFailure (Unsupported "groups")
    val owner_count = u ()
    val _ = if owner_count<=64 andalso
      owner_count<=(stop- !outer_position) div 4
      then () else raise CodecFailure (Resource "owner count")
    fun certify descriptor = case authority of NONE => false
      | SOME token => hhAuthority.certify token descriptor
    (* Boundary before any private validation certificate exists. *)
    val _ = (!test_v2_probe) "preflight"
    val _ = current ()
    fun preflight () = let
      val n = u ()
      val start = !outer_position
      val _ = if n>=16 andalso n<=stop-start then () else
        raise Fail "owner bounds"
      val _ = outer_position := start+n
      val magic = String.substring(wire,start,8)
    in if magic="HHDLTA02" then let
        val owner_meter = Codec.V2Syntax.owner_meter meter
        val arena = Codec.V2Syntax.parse owner_meter
          {owner=wire,start=start,len=n}
        val Context {compatibility,schema,...}=ctx
        val compact_allowed=owner_count=1 andalso
          Vector.length(#descriptors arena)=1 andalso
          (let val {compatibility=c,schema=s,...}=
             Vector.sub(#descriptors arena,0)
           in Vector.sub(#atoms arena,c)=compatibility andalso
              Vector.sub(#atoms arena,s)=schema end)
        val prepared = Codec.V2Syntax.prepare_with
          (compact_allowed andalso !test_compact_enabled)
          owner_meter arena
        val logical = Codec.V2Syntax.with_prepared prepared
          (fn {legacy_size,...} => legacy_size)
      in (logical,fn () =>
        (2,case world of NONE =>
             Codec.decode_v2_owner certify current ctx prepared
           | SOME fence =>
             Codec.decode_v2_owner_world fence certify prepared)) end
      else if magic="HHDLTA01" then
        (Codec.V2Syntax.claim_source meter (IntInf.fromInt n);
         (n,fn () => (1,Codec.decode certify ctx
          (String.substring(wire,start,n)))))
      else raise CodecFailure (Unsupported "wire version") end
    fun owners 0 acc = rev acc
      | owners n acc = let val owner = preflight ()
        in owners (n-1) (owner::acc) end
    val prepared = owners owner_count []
    val stamp_count = u ()
    val _ = if stamp_count<= #observations limits andalso
      stamp_count<=(stop- !outer_position) div 16 then () else
      raise CodecFailure (Resource "stamp count")
    (* Raw tuples, accumulator and reversed list are initial metadata. Keep
       their reservation through publication; no later phase reuses it. *)
    val _ = Codec.V2Syntax.cells meter stamp_count 128
    fun stamp () = let val owner=u () val row=u ()
      val origin=u () val time=u ()
    in (owner,row,origin,time) end
    fun stamps 0 acc = rev acc
      | stamps n acc = let val value=stamp ()
        in stamps (n-1) (value::acc) end
    val raw_stamps = stamps stamp_count []
    val _ = if !outer_position=stop then () else raise Fail "trailing bytes"
    val logical = foldl (fn ((n,_),total) =>
      total+4+IntInf.fromInt n)
      (32+16*IntInf.fromInt stamp_count) prepared
    val _ = if logical<=IntInf.fromInt Codec.limit then () else
      raise CodecFailure (Resource "wire")
    val logical = IntInf.toInt logical
    val _ = Codec.V2Syntax.reconcile_total meter logical
    val _ = case !(Codec.scan_budget) of NONE => ()
      | SOME {used,incidences,...} => let
          val bounded = Codec.new_scan logical
          val _ = if !used<= !(#limit bounded) then () else
            raise CodecFailure (Resource "comparison scan")
        in Codec.scan_budget := SOME {used=used,limit= #limit bounded,
          wire=logical,incidences=incidences} end
    val _ = current ()
    fun restore ((_,decode),prior) = let
      val _ = current ()
      val (format,part as Codec.Loaded {retained,witnesses,...}) = decode ()
      val _ = if #observations (usage retained)>0 andalso
        Redblackmap.numItems witnesses=1 then () else
        raise Fail "empty or mixed-descriptor owner"
      val owner = {part=part,writable=false,format=format,
        fence=context_fence ctx}:owner
      val next = owner::prior
      val _ = ignore (totals next)
      val _ = control next (dempty stamp_key_compare)
      val _ = current ()
    in next end
    val owners = rev (foldl restore [] prepared)
    val rows = Vector.fromList
      (map (Vector.fromList o part_rows) owners)
    val previous = ref (NONE : (int*int) option)
    val times = ref (dempty Int.compare)
    fun checked_stamp (owner,row,origin,time) = let
      val _ = case !previous of NONE => () | SOME (a,b) =>
        if a<owner orelse (a=owner andalso b<row) then () else
          raise Fail "stamp order"
      val _ = previous := SOME(owner,row)
      val _ = if time>0 andalso not(dmem time (!times)) then
        times := dadd time () (!times) else raise Fail "stamp time"
      val (source,e) = Vector.sub(Vector.sub(rows,owner),row)
      val origins = Vector.fromList(map #1 (dlist (#provenance e)))
      val origin = Vector.sub(origins,origin)
    in {owner=owner,source=source,origin=origin,time=time}:stamp end
    val stamp_list = map checked_stamp raw_stamps
    val stamps = foldl (fn (s:stamp,table) =>
      dadd (#owner s,#source s) s table)
      (dempty stamp_key_compare) stamp_list
    val _ = control owners stamps
    val max_time = foldl (fn (s:stamp,n) => Int.max(#time s,n)) 0 stamp_list
    val _=if !test_identity_stamp_cut then
      Codec.comparison_budget:=SOME(ref 200000000)
      else ()
    val projection = stamp_projection owners stamp_list (project owners ctx)
    val _ = current ()
    val result=Stored {context=ctx,owners=owners,projection=projection,
      stamps=stamps,next_time=max_time+1,format=2}
  in result end) ()
fun decode_snapshot request wire =
  if size wire>=8 andalso String.substring(wire,0,8)="HHDLTA02" then
    decode_snapshot_v2 request wire else decode_snapshot_v1 request wire

(* Fresh authority can authorize an owner which was incompatible at load.
   Keep one projection per owner: the freshly decoded projection subsumes its
   earlier projection when it has active records.  Otherwise retain the
   already-authorized session projection, including its namespace fence. *)
fun stored_refresh {context=ctx,authority} original = let
  val old as Stored {owners=prior,projection=old_projection,stamps,
                     next_time,format,...} = stored_recontext ctx original
in case authority of NONE => old
 | SOME _ => let
    val Stored {owners=fresh,...} = decode_snapshot
      {context=ctx,authority=authority} (encode_retained old)
    fun choose ((previous:owner),(decoded:owner)) =
      if #active (usage (part_projection (#part decoded))) = 0 then previous
      else {part= #part decoded,writable= #writable previous,
            fence= #fence decoded,format= #format decoded}:owner
    val owners = ListPair.mapEq choose (prior,fresh)
    fun inverse ({part=Codec.Loaded {source_keys,...},...}:owner) =
      Redblackmap.foldl (fn (target,source,table) => dadd source target table)
        (dempty observation_compare) source_keys
    val indexes = Vector.fromList (map inverse owners)
    fun visible ({owner,source,...}:stamp) = let
      val projection = part_projection (#part (List.nth (owners,owner)))
      val State {observations,...} = projection
      val target = Redblackmap.peek (Vector.sub (indexes,owner),source)
    in case target of NONE => false | SOME key =>
      (case Redblackmap.peek (observations,key) of
         SOME e => not (Option.isSome (#reason e)) | NONE => false) end
    val projected = stamp_projection owners
      (List.filter visible (map #2 (dlist stamps))) (project owners ctx)
    val State {lineage,epoch,...} = old_projection
    val State {context,observations,documents,premise_ids,counts,df,ndocs,
               active,bytes,incidences,...} = projected
    val publication = State {context=context,lineage=lineage,epoch=epoch,
      observations=observations,documents=documents,premise_ids=premise_ids,
      counts=counts,df=df,ndocs=ndocs,active=active,bytes=bytes,
      incidences=incidences}
  in Stored {context=ctx,owners=owners,projection=publication,stamps=stamps,
             next_time=next_time,format=format} end
end
type stored_transition = {stored : stored, outcome : outcome, work : work}
fun new_owner format ctx =
  {part=Codec.Loaded {projection=empty ctx,retained=empty ctx,inactive=0,
      witnesses=dempty codec_string_compare,
      source_keys=dempty observation_compare},writable=true,format=format,
      fence=context_fence ctx}:owner
fun compatible_owner authority witness key document
    ({part=Codec.Loaded {projection,retained,witnesses,source_keys,...},
      writable,...}:owner) = let
  val State {observations=originals,...} = retained
  val State {observations=projected,...} = projection
  fun candidate source = let
    val e = dfind source originals
    val Observation {document=doc,...} = #observation e
    val saved = Redblackmap.peek (witnesses,sequence "descriptor-v1"
      [#compatibility doc,#schema doc])
    val active = case Redblackmap.peek (projected,key) of SOME e =>
      not (Option.isSome (#reason e)) | NONE => false
    val certified = case (saved,witness,authority) of
        (SOME (SOME old),SOME now,SOME token) => old=now andalso
          hhAuthority.certify token {compatibility= #compatibility doc,
            schema= #schema doc,witness=old}
      | (SOME NONE,NONE,_) => writable
      | _ => false
  in active andalso certified end
  val source = Redblackmap.peek(source_keys,key)
  val descriptor = sequence "descriptor-v1"
    [#compatibility document,#schema document]
  val compatible_descriptor = case Redblackmap.peek(witnesses,descriptor) of
      NONE => Redblackmap.numItems witnesses=0 | SOME old => old=witness
in case source of SOME source => candidate source
  | NONE => writable andalso compatible_descriptor andalso
            not(dmem key originals)
end
fun stored_add {epoch=token,observation=obs as Observation
      {key,document,provenance,...},authority}
    (prior as Stored {context,owners,projection,stamps,next_time,format}) = let
  val _ = if token=epoch projection then () else raise Reject StaleEpoch
  val State {observations=previous,...} = projection
  val already = case Redblackmap.peek(previous,key) of NONE => false
    | SOME e => dmem provenance (#provenance e)
  val projected = add {epoch=token,observation=obs} projection
  val _ = case #outcome projected of Rejected r => raise Reject r | _ => ()
  val witness = authority_certificate authority
    {compatibility= #compatibility document,schema= #schema document}
  fun select _ [] = NONE
    | select i (owner::rest) =
        if compatible_owner authority witness key document owner then SOME i
        else select (i+1) rest
  val choice = select 0 owners
  val _ = if Option.isSome choice orelse length owners < 64 then ()
    else raise Reject (Limit "owner count")
  val id = case choice of SOME i => i | NONE => length owners
  val old = case choice of SOME i => List.nth(owners,i)
    | NONE => new_owner format context
  val Codec.Loaded {source_keys=old_sources,retained=old_retained,...} =
    #part old
  val State {observations=old_originals,...} = old_retained
  val present_in_owner = case Redblackmap.peek (old_sources,key) of
      NONE => false
    | SOME source => (case Redblackmap.peek (old_originals,source) of
        NONE => false | SOME e => dmem provenance (#provenance e))
  val change = part_add {epoch=epoch(part_projection (#part old)),
    observation=obs,authority=authority} (#part old)
  val _ = case #outcome change of Rejected r => raise Reject r | _ => ()
  val new = {part= #stored change,writable= #writable old,
    format= #format old,
             fence= #fence old}:owner
  fun replace _ [] = [new]
    | replace 0 (_::tail) = new::tail
    | replace i (head::tail) = head::replace (i-1) tail
  val owners' = replace id owners
  val Codec.Loaded {source_keys,...} = #part new
  val source = dfind key source_keys
  fun find_origin_rep origin = let
    fun find _ [] = raise CodecFailure (Internal "projection representative")
      | find i ((group:owner)::rest) = let
          val Codec.Loaded {source_keys,projection,...} = #part group
          val State {observations,...} = projection
          val active = case Redblackmap.peek(observations,key) of
              NONE => false | SOME e => not (Option.isSome (#reason e))
          val source = Redblackmap.peek(source_keys,key)
        in case source of SOME source =>
            if active andalso
               dmem origin (#provenance (source_entry group source))
            then (i,source,origin) else find (i+1) rest
          | NONE => find (i+1) rest end
  in find 0 owners' end
  val active_update = case #outcome projected of
      Accepted => true | Duplicate => true | _ => false
  val stamp_target = if not active_update orelse present_in_owner then NONE
    else if not already then SOME (id,source,provenance)
    else let
      val old_entry = dfind key previous
      val Observation {provenance=representative,...} = #observation old_entry
    in SOME (find_origin_rep representative) end
  val _ = if not (Option.isSome stamp_target) orelse next_time < 4294967295
    then () else raise Reject (Limit "stamp time")
  val stamps' = case stamp_target of NONE => stamps
    | SOME (stamp_owner,stamp_source,stamp_origin) =>
      dadd (stamp_owner,stamp_source)
        {owner=stamp_owner,source=stamp_source,origin=stamp_origin,
         time=next_time}
        stamps

  val _ = (ignore(totals owners'); control owners' stamps')
    handle CodecFailure (Resource why) => raise Reject (Limit why)
  val a = #work projected and b = #work change
  val work = {observations= #observations a+ #observations b,
    premises= #premises a+ #premises b,cells= #cells a+ #cells b,
    features= #features a+ #features b,library= #library a+ #library b}
in {stored=Stored {context=context,owners=owners',projection= #state projected,
      stamps=stamps',
      next_time=next_time+(if Option.isSome stamp_target then 1 else 0),
      format=format},
    outcome= #outcome projected,work=work} end
handle Reject why => {stored=prior,outcome=Rejected why,work=no_work}
fun stored_reset (Stored {context,projection,format,...}) =
  Stored {context=context,owners=[],projection= #state(reset projection),
          stamps=dempty stamp_key_compare,next_time=1,format=format}

structure CapturedStoresFixture = struct
  val visits = 70
  val probes = ref 0
  fun step () = probes := !probes+1
  type 'a dense_store = {values:'a option Array.array ref,used:int ref}
  fun dense_store () = {values=ref (Array.array(0,NONE)),used=ref 0}
  fun dense_sub ({values,used}:'a dense_store,i) =
    if i<0 orelse i>= !used then
      raise CodecFailure (Internal "captured dense ordinal")
    else case Array.sub(!values,i) of SOME value => value
      | NONE => raise CodecFailure (Internal "captured dense hole")
  fun dense_append ({values,used}:'a dense_store,i,value) = let
    val old = !values
    val capacity = Array.length old
    val _ = if i= !used andalso i>=0 andalso i<visits then () else
      raise CodecFailure (Internal "captured dense append")
    val _ = if i<capacity then () else let
      val next_capacity = if capacity=0 then Int.min(16,visits)
        else if capacity>visits div 2 then visits else 2*capacity
      val _ = if next_capacity>capacity then () else
        raise CodecFailure (Internal "captured dense capacity")
      val next = Array.array(next_capacity,NONE)
      val _ = (!test_captured_store_probe) "dense-allocated"
      val _ = Array.copy {src=old,dst=next,di=0}
      val _ = (!test_captured_store_probe) "dense-copied"
    in values := next;
       (!test_captured_store_probe) "dense-swapped" end
    val _ = Array.update(!values,i,SOME value)
  in used := i+1 end
  (* Allocation of each ring's 64 slots is delayed until its first miss,
     after that insertion's original 65/67-cell reservation. Hits never
     change the head; probes visit exactly the old newest-first order. *)
  type 'a pointer_ring =
    {values:('a * int) option Array.array ref,head:int ref,used:int ref}
  fun pointer_ring () =
    {values=ref (Array.array(0,NONE)),head=ref 0,used=ref 0}
  fun pointer (t,(ring as {values,head,used}:'a pointer_ring),n) =
    if n= !used then NONE else let
      val _ = step ()
      val index = (!head+63-n) mod 64
    in case Array.sub(!values,index) of
        SOME(old,id) => if PolyML.pointerEq(t,old) then SOME id
          else pointer(t,ring,n+1)
      | NONE => raise CodecFailure (Internal "captured pointer hole") end
  fun remember_pointer ({values,head,used}:'a pointer_ring,t,id) = let
    val _ = if Array.length (!values)=0 then
      (values := Array.array(64,NONE);
       (!test_captured_store_probe) "ring-initialized") else ()
    val _ = Array.update(!values,!head,SOME(t,id))
    val _ = head := (!head+1) mod 64
  in used := Int.min(64,!used+1) end

  fun capacity ({values,...}:'a dense_store) = Array.length (!values)
  fun rejected action = case Exn.capture action () of
      Exn.Exn (CodecFailure (Internal _)) => true | _ => false
  fun dense () = let
    val data = dense_store ()
    fun append i = dense_append(data,i,1000+i)
    fun prefix n = List.all (fn i => dense_sub(data,i)=1000+i)
      (List.tabulate(n,fn i => i))
    val initial = capacity data=0
    val _ = List.app append (List.tabulate(16,fn i => i))
    val first = capacity data=16 andalso prefix 16
    val _ = append 16
    val second = capacity data=32 andalso prefix 17
    val _ = List.app append (List.tabulate(16,fn i => i+17))
    val third = capacity data=64 andalso prefix 33
    val _ = List.app append (List.tabulate(32,fn i => i+33))
    val clipped = capacity data=70 andalso prefix 65
    val _ = List.app append (List.tabulate(5,fn i => i+65))
  in initial andalso first andalso second andalso third andalso clipped
    andalso prefix 70 andalso rejected (fn () => dense_sub(data,~1))
    andalso rejected (fn () => dense_sub(data,70))
    andalso rejected (fn () => dense_append(data,69,0))
    andalso rejected (fn () => dense_append(data,70,0)) end
  fun ring () = let
    val tokens = Vector.tabulate(81,fn i => ref i)
    val data = pointer_ring ()
    fun remember i = remember_pointer(data,Vector.sub(tokens,i),i)
    fun query i expected count = let
      val previous = !probes
      val actual = pointer(Vector.sub(tokens,i),data,0)
    in actual=expected andalso !probes-previous=count end
    val empty = query 0 NONE 0
    val _ = List.app remember (List.tabulate(80,fn i => i))
    val order = List.all (fn i => query i (SOME i) (80-i))
      (List.tabulate(64,fn i => i+16))
    val evicted = List.all (fn i => query i NONE 64)
      (List.tabulate(16,fn i => i))
    val unchanged = query 50 (SOME 50) 30 andalso
      query 79 (SOME 79) 1 andalso query 50 (SOME 50) 30
    val _ = remember 80
  in empty andalso order andalso evicted andalso unchanged andalso
    query 80 (SOME 80) 1 andalso query 16 NONE 64 andalso
    query 17 (SOME 17) 64 end
  fun faults () = let
    fun one event interrupt = let
      val data = dense_store ()
      val _ = List.app (fn i => dense_append(data,i,i))
        (List.tabulate(16,fn i => i))
      val fired = ref false
      val _ = test_captured_store_probe := (fn actual =>
        if actual=event andalso not (!fired) then
          (fired := true;
           if interrupt then raise Interrupt else raise Fail "dense probe")
        else ())
      val result = Exn.capture (fn () => dense_append(data,16,16)) ()
      val _ = test_captured_store_probe := (fn _ => ())
      val stopped = case result of Exn.Exn Interrupt => interrupt
        | Exn.Exn (Fail "dense probe") => not interrupt | _ => false
      val retained = List.all (fn i => dense_sub(data,i)=i)
        (List.tabulate(16,fn i => i))
      val _ = dense_append(data,16,16)
    in !fired andalso stopped andalso retained andalso
      capacity data=32 andalso dense_sub(data,16)=16 end
    fun ring_fault () = let
      val data = pointer_ring ()
      val token = ref 1
      val fired = ref false
      val _ = test_captured_store_probe := (fn event =>
        if event="ring-initialized" then
          (fired := true; raise Interrupt) else ())
      val result = Exn.capture (fn () => remember_pointer(data,token,1)) ()
      val _ = test_captured_store_probe := (fn _ => ())
      val empty = pointer(token,data,0)=NONE
      val _ = remember_pointer(data,token,1)
    in !fired andalso (case result of Exn.Exn Interrupt => true | _ => false)
      andalso empty andalso pointer(token,data,0)=SOME 1 end
  in List.all (fn event => one event true andalso one event false)
    ["dense-allocated","dense-copied","dense-swapped"] andalso
    ring_fault () end
end
fun test_captured_dense () = CapturedStoresFixture.dense ()
fun test_captured_ring () = CapturedStoresFixture.ring ()
fun test_captured_store_faults () = CapturedStoresFixture.faults ()
fun test_set_captured_store_probe probe = test_captured_store_probe := probe
fun test_legacy_validation action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !Codec.test_use_legacy_goal
      val _ = Codec.test_use_legacy_goal := true
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = Codec.test_use_legacy_goal := previous
    in Exn.release result end)
fun test_goal_snapshot text = let
  val c = "oracle-source" and schema = "oracle-schema"
  val origin = sequence "human" ["oracle"]
  val key = sequence "document" [c,schema,sequence "anonymous" [text],
    sequence "features" []]
  val strings = unique String.compare [c,schema,origin,key,"first"]
  fun refstr s = Codec.word (ordinal String.compare s strings)
  val descriptor = Codec.word 1 ^ refstr c ^ refstr schema ^
    Codec.word 1 ^ refstr "first"
  val row = refstr key ^ Codec.word 0 ^ Codec.word 0 ^ Codec.word 0 ^
    Codec.word 0 ^ Codec.word 1 ^ refstr origin ^ refstr origin ^
    Codec.word 8 ^ Codec.word 0
  val body = Codec.seq Codec.text strings ^ Codec.seq I [descriptor] ^
    Codec.seq I [row]
  fun envelope body = let val prefix = "HHDLTA01" ^ Codec.text body
    in prefix ^ Codec.checksum prefix end
  val inner = envelope body
in envelope (Codec.word 1 ^ Codec.seq Codec.text [inner] ^ Codec.word 0) end
fun test_goal_text goal = goal_text goal
fun test_validate_goal legacy active text = codec_guard 1000000 (fn () =>
  (if legacy then Codec.legacy_goal else Codec.goal)
    (ref (dempty codec_string_compare)) (Codec.new_work 1000000)
    ["oracle-source","oracle-target"] active text) ()
fun test_scan_limit bytes = !(#limit (Codec.new_scan bytes))
fun test_native_probe action = Codec.test_native_probe := action
fun test_native_stores () = (!Codec.test_type_stores,!Codec.test_const_stores)
fun test_native_debits () = rev (!Codec.test_type_debits)
fun reset_native_stats () =
  (Codec.test_type_builds := 0; Codec.test_const_builds := 0;
   Codec.test_type_hits := 0; Codec.test_const_hits := 0;
   Codec.test_type_stores := 0; Codec.test_const_stores := 0;
   Codec.test_type_debits := [])
val test_live_work_limits = ref (NONE : (IntInf.int * IntInf.int) option)
val test_live_ledger = ref ((0,0,0,0,0) :
  IntInf.int * IntInf.int * int * IntInf.int * int)
fun test_live_budget limit action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !Codec.test_live_limit
      val _ = Codec.test_live_limit := SOME limit
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = Codec.test_live_limit := previous
    in Exn.release result end)
fun test_live_limits limits action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_live_work_limits
      val _ = test_live_work_limits := SOME limits
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_live_work_limits := previous
    in Exn.release result end)
fun test_live_debits () = !test_live_ledger
fun test_live_step_probe action = Codec.test_live_step_probe := action
fun test_live_goals {enabled,entries,bytes,current} texts =
  codec_guard 1000000 (fn () => let
    val _ = reset_native_stats ()
    val fuel = case !test_live_work_limits of NONE => Codec.new_work 1000000
      | SOME (i,e) => Codec.Work {index=ref 0,expansion=ref 0,
          index_limit=i,expansion_limit=e}
    val cache = Codec.new_goal_cache
      (fn () => enabled andalso current ())
      (ref (dempty codec_string_compare)) fuel entries bytes
    val _ = app (#run cache "cache-target" true) texts
    val Codec.Work {index,expansion,...} = fuel
    val _ = test_live_ledger := (!index,!expansion,
      !(valOf (!Codec.byte_budget)),Codec.scan_used (),
      !(valOf (!Codec.comparison_budget)))
  in {types= !Codec.test_type_builds,constants= !Codec.test_const_builds,
      type_checks= !Codec.test_type_stores,
      constant_checks= !Codec.test_const_stores,
      debits=rev (!Codec.test_type_debits)} end) ()
(* Isolate the private-fuel boundary without allocating a large goal corpus.
   Public fuel is observed, never consumed by these bookkeeping probes. *)
fun test_live_past_fixed wire_bytes = codec_guard wire_bytes (fn () => let
  val fuel = Codec.new_work wire_bytes
  val _ = Codec.new_goal_cache (fn () => true)
    (ref (dempty codec_string_compare)) fuel 4096 33554432
  val memo = valOf (!Codec.test_live_instance)
  val key = Codec.LiveVar "budget"
  val native = Type.mk_vartype "budget"
  val _ = #remember_type memo key 134 native
  fun spend 0 _ = ()
    | spend n step = (step (); spend (n-1) step)
  val found = #type_entry memo 134 (fn step =>
    (spend 4194304 step; SOME key))
  val later = #type_entry memo 134 (fn step => (step (); SOME key))
  fun hit (SOME (_,SOME (_,value))) = PolyML.pointerEq (value,native)
    | hit _ = false
  val Codec.Work {index,expansion,...} = fuel
in (!Codec.test_live_selected,hit found,hit later,
    !index=0 andalso !expansion=0) end) ()
fun test_live_fence () = codec_guard 524289 (fn () => let
  val current = ref true
  val _ = Codec.new_goal_cache (fn () => !current)
    (ref (dempty codec_string_compare)) (Codec.new_work 524289)
    4096 33554432
  val memo = valOf (!Codec.test_live_instance)
  val key = Codec.LiveVar "budget"
  val _ = #remember_type memo key 134 (Type.mk_vartype "budget")
  fun lookup () = #type_entry memo 134 (fn step => (step (); SOME key))
  val _ = current := false
  val rejected = not (Option.isSome (lookup ()))
  val _ = current := true
in rejected andalso not (Option.isSome (lookup ())) end) ()
fun test_native_text bytes text = codec_guard bytes (fn () =>
  (reset_native_stats ();
   Codec.goal (ref (dempty codec_string_compare)) (Codec.new_work bytes)
     ["cache-source","cache-target"] true text)) ()
fun test_native_bound maximum text = codec_guard 1000000 (fn () => let
  val _ = reset_native_stats ()
  val used = ref (0 : IntInf.int)
  val fuel = Codec.Work {index=ref 0,expansion=used,
    index_limit=8000000,expansion_limit=maximum}
  val _ = Codec.goal (ref (dempty codec_string_compare)) fuel
    ["cache-source","cache-target"] true text
in !used end) ()
fun test_native_goal active goal = codec_guard 1000000 (fn () => let
  val _ = reset_native_stats ()
  val text = goal_text goal
  val nodes = case Codec.fields "goal-dag" text of [nodes,_,_] =>
      Codec.fields "nodes" nodes | _ => raise Fail "fixture goal"
  fun is_type wire = case Codec.frames wire of
      ["v",_] => true | "t"::_ => true | _ => false
  fun is_const wire = case Codec.frames wire of "C"::_ => true | _ => false
  val expected_types = length (List.filter is_type nodes)
  val expected_consts = length (List.filter is_const nodes)
  val _ = Codec.goal (ref (dempty codec_string_compare))
    (Codec.new_work 1000000) ["cache-source","cache-target"] active text
in (!Codec.test_type_builds,!Codec.test_const_builds,
    !Codec.test_type_hits,!Codec.test_const_hits,expected_types,expected_consts)
end) ()
fun test_scan_credit bytes counts = codec_guard bytes (fn () =>
  (app Codec.grant_incidence counts;
   case !(Codec.scan_budget) of SOME {limit,...} => !limit
     | NONE => raise Fail "missing scan budget")) ()
fun test_scan_guard bytes a b = codec_guard bytes
  (fn () => (Codec.spend_scan a; Codec.spend_scan b)) ()
fun test_scan_finish bytes charge = codec_guard bytes
  (fn () => (Codec.spend_scan charge; ignore (finish_wire ""))) ()
fun test_encode_general authority state =
  encode_snapshot_with false authority state
(* The public owner policy requires one descriptor. Exercise the private
   decoder's exact alias handling directly, and retain the unsupported outer
   envelope so the fixture can verify that the public boundary rejects it. *)
fun test_encode_mixed_owner authority state = let
  val {observations,payload_bytes,...} = usage state
  val bound = encoding_wire_bound payload_bytes observations 1
in codec_guard bound (fn () => let
    val inner = Codec.encode (authority_certificate authority) state
    val body = Codec.bounded_concat
      [Codec.word 1,Codec.seq Codec.text [inner],Codec.word 0]
    val prefix = Codec.bounded_concat ["HHDLTA01",Codec.text body]
  in (inner,finish_wire (Codec.envelope prefix (Codec.checksum prefix)))
  end) () end
fun test_decode_inner {context,authority} wire =
  codec_guard (size wire) (fn () => let
    fun certify descriptor = case authority of NONE => false
      | SOME token => hhAuthority.certify token descriptor
    val Codec.Loaded {projection,retained,inactive,...} =
      Codec.decode certify context wire
  in (projection,retained,inactive) end) ()
fun test_project_general (Stored {context,owners,stamps,...}) =
  stamp_projection owners (map #2 (dlist stamps))
    (project_general owners context)
fun test_set_active_probe action = test_active_probe := action
fun test_set_restore_limit n = Codec.restore_limit := n
fun test_goal_stats () = !Codec.goal_stats
fun test_without_premise_proofs action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_premise_proofs
      val _ = test_premise_proofs := false
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_premise_proofs := previous
    in Exn.release result end)
fun test_dual_arity_rejects bad_source =
  ((codec_guard 1000000 (fn () => let
      val source = "arity-source" and target = "arity-target"
      val bad = if bad_source then source else target
      val key = sequence "qualified-type" [bad,"min","bool"]
      val arities = ref (dadd key 1 (dempty codec_string_compare))
      val text = goal_text ([],boolSyntax.T)
    in Codec.goal arities (Codec.new_work 1000000)
         [source,target] true text end) (); false)
   handle CodecFailure (Malformed "foreign arity") => true)
fun test_goal_budget_rejects () =
  ((codec_guard 1000000 (fn () => Codec.goal
      (ref (dempty codec_string_compare)) (Codec.new_work 0)
      ["source","target"] true (goal_text ([],boolSyntax.T))) (); false)
   handle CodecFailure (Resource "index work") => true
        | CodecFailure (Resource "expansion work") => true)
fun test_set_combined_probe action = test_combined_probe := action
fun test_set_sequence_probe action = test_sequence_probe := action
fun test_active_goals () = !Codec.test_active_goals
fun test_reset_active_goals () = Codec.test_active_goals := 0
fun test_ordinary_restore action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_ordinary_classification
      val _ = test_ordinary_classification := true
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_ordinary_classification := previous
    in Exn.release result end)
fun test_set_classification_probe action = test_classification_probe := action
fun test_ordinary_counts_restore action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_ordinary_counts
      val _ = test_ordinary_counts := true
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_ordinary_counts := previous
    in Exn.release result end)
fun test_count_cache_stats () =
  (!test_count_cache_hits,!test_count_cache_misses)
fun test_set_observation_limit n = test_observation_limit := n
fun test_persistent_membership_restore action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_persistent_membership
      val _ = test_persistent_membership := true
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_persistent_membership := previous
    in Exn.release result end)
fun test_membership_limit maximum action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_active_payload_limit
      val saved = !test_payload_limit
      val _ = test_active_payload_limit := maximum
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_active_payload_limit := previous
      val _ = test_payload_limit := saved
    in Exn.release result end)
fun test_membership_ids (State {premise_ids,...}) =
  map (identity_text o #1) (dlist premise_ids)
fun test_membership_stats () = (!test_membership_visits,!test_membership_new)
fun test_set_membership_probe action = test_membership_probe := action
fun test_uncached_rebound action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_rebound_cache
      val _ = test_rebound_cache := false
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_rebound_cache := previous
    in Exn.release result end)
fun test_rebound_stats () =
  (!test_rebound_hits,!test_rebound_misses,!test_rebound_exact_calls)
fun test_set_rebound_limit n = test_rebound_limit := n
fun test_set_rebound_probe action = test_rebound_probe := action
fun test_persistent_df_restore action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_persistent_df
      val _ = test_persistent_df := true
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_persistent_df := previous
    in Exn.release result end)
fun test_trace_df_restore action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_df_trace
      val events = ref []
      val _ = test_df_trace := SOME events
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_df_trace := previous
    in (Exn.release result, rev (!events)) end)
fun test_set_df_probe action = test_df_probe := action
datatype row_result = RowValue of int | RowError of codec_error | RowInterrupt
fun test_row_scalar {legacy,number,wire,stop,initial} = let
  val position = ref initial
  val _ = test_row_known := false
  val u = (if legacy then Codec.oracle_row_word else Codec.row_word)
    wire stop position
  val parse = if number then
      (if legacy then Codec.oracle_row_number else Codec.row_number)
        wire stop position u
    else u
  val outcome = Exn.capture (fn () => codec_guard (size wire) parse ()) ()
  val result = case outcome of
      Exn.Res value => RowValue value
    | Exn.Exn (CodecFailure error) => RowError error
    | Exn.Exn Interrupt => RowInterrupt
    | Exn.Exn error => raise error
in (result,!position) end
fun test_legacy_rows_restore action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_legacy_rows
      val _ = test_legacy_rows := true
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_legacy_rows := previous
    in Exn.release result end)
fun test_set_row_probe action = test_row_probe := action
fun test_lookup_rejected reason action = ((action (); false)
  handle CodecFailure (Resource actual) => actual=reason)
fun test_atom_collisions () = codec_guard 1000000 (fn () => let
  val remaining = ref 100000
  fun charge () = if !remaining=0 then
      raise CodecFailure (Resource "index work")
    else remaining := !remaining-1
  val strings = List.tabulate (12,fn i => "common-prefix:" ^ Int.toString i)
  val expected = List.tabulate (12,fn i => i)
  val bytes = foldl (fn (s,n) => size s+n) 0 strings
  val (intern,stats) = Codec.new_atom_index charge (fn _ => 0w0) 12 100000
  val distinct = map intern strings=expected
  val promoted = stats ()=(12,bytes,1)
  val repeated = map intern (rev strings)=rev expected
  val count_limited = test_lookup_rejected "goal atoms"
    (fn () => ignore (intern "additional"))
  val _ = remaining := 2
  val work_limited = test_lookup_rejected "index work"
    (fn () => ignore (intern "more"))
  val _ = remaining := 100000
  val recovered = stats ()=(12,bytes,1) andalso map intern strings=expected
  val (byte_intern,byte_stats) = Codec.new_atom_index charge
    (fn _ => 0w0) 20 bytes
  val _ = app (ignore o byte_intern) strings
  val byte_limited = test_lookup_rejected "goal atoms"
    (fn () => ignore (byte_intern "x"))
in distinct andalso promoted andalso repeated andalso count_limited andalso
   work_limited andalso recovered andalso byte_limited andalso
   byte_stats ()=(12,bytes,1) andalso map byte_intern strings=expected end) ()
fun test_key_collisions () = codec_guard 1000000 (fn () => let
  val remaining = ref 100000
  fun charge () = if !remaining=0 then
      raise CodecFailure (Resource "index work")
    else remaining := !remaining-1
  val keys = List.tabulate (12,fn i => [1,2,i,4])
  val expected = List.tabulate (12,fn i => (i,true))
  val units = foldl (fn (k,n) => length k+n) 0 keys
  val made = ref 0
  fun make () = let val i = !made in made := i+1; i end
  val (intern,stats) = Codec.new_key_index charge (fn _ => 0w0) 12 100000
  fun add key = intern key make
  val distinct = map add keys=expected
  val promoted = stats ()=(12,units,1)
  val repeated = map add (rev keys)=
    rev (map (fn (i,_) => (i,false)) expected) andalso !made=12
  val count_limited = test_lookup_rejected "goal keys"
    (fn () => ignore (add [9]))
  val _ = remaining := 2
  val work_limited = test_lookup_rejected "index work"
    (fn () => ignore (add [0]))
  val _ = remaining := 100000
  val recovered = stats ()=(12,units,1) andalso !made=12 andalso
    map add keys=map (fn (i,_) => (i,false)) expected
  val (unit_intern,unit_stats) = Codec.new_key_index charge
    (fn _ => 0w0) 20 units
  val _ = made := 0
  val _ = app (fn k => ignore (unit_intern k make)) keys
  val unit_limited = test_lookup_rejected "goal keys"
    (fn () => ignore (unit_intern [9] make))
in distinct andalso promoted andalso repeated andalso count_limited andalso
   work_limited andalso recovered andalso unit_limited andalso !made=12 andalso
   unit_stats ()=(12,units,1) andalso
   map (fn k => unit_intern k make) keys=
     map (fn (i,_) => (i,false)) expected end) ()
fun test_hash_charges () = codec_guard 1000000 (fn () => let
  fun atom_reference text = let
    fun loop i h = if i=size text then h else loop (i+1)
      (Word64.* (Word64.xorb (h,
        Word64.fromInt (Char.ord (String.sub (text,i)))),0w16777619))
  in Word64.toInt (Word64.andb (loop 0 0w2166136261,0w255)) end
  fun atom text = let
    val used = valOf (!Codec.byte_budget)
    val start = !used
    val h = Codec.atom_hash text
  in !used-start=size text andalso Codec.slot h=atom_reference text end
  fun numeric key = let
    val charges = ref 0
    fun charge () = charges := !charges+1
    val h = Codec.numeric_key_hash charge key
    val old = foldl (fn (i,h) => Word64.*
      (Word64.xorb (h,Word64.fromInt i),0w16777619)) 0w2166136261 key
  in !charges=length key andalso Codec.slot h=
       Word64.toInt (Word64.andb (old,0w255)) end
  val strings = List.tabulate (5,fn i => String.implode
    (List.tabulate (List.nth ([0,1,4095,4096,4097],i),
       fn j => Char.chr (j mod 256))))
in List.all atom strings andalso
   List.all numeric [[],[0],[1,2,3],[200000000,0,19]] end) ()
(* Assert cleanup immediately after the production guard unwinds. The
   sentinel state differs from both guard defaults and fixture defaults. *)
fun test_compare_recovery interrupt pair =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val old_bytes = !codec_compare_bytes
      val old_steps = !codec_compare_steps
      val old_cache = !codec_compare_cache
      val sentinel_calls = ref 0
      fun sentinel_bytes _ = sentinel_calls := !sentinel_calls+1
      fun sentinel_steps () = sentinel_calls := !sentinel_calls+1
      val sentinel_rows =
        [(CodecTextKey "sentinel-a",CodecTextKey "sentinel-b",LESS)]
      val sentinel_cache = ref sentinel_rows
      val _ = codec_compare_bytes := sentinel_bytes
      val _ = codec_compare_steps := sentinel_steps
      val _ = codec_compare_cache := SOME sentinel_cache
      val outcome = Exn.capture (fn () => codec_guard 1000000 (fn () => let
          val _ = if interrupt then
              codec_compare_bytes := (fn _ => raise Interrupt)
            else case !(Codec.scan_budget) of
                SOME {limit,...} => limit := 0
              | NONE => raise Fail "missing scan budget"
        in ignore (codec_string_compare pair) end) ()) ()
      val restored =
        PolyML.pointerEq (!codec_compare_bytes,sentinel_bytes) andalso
        PolyML.pointerEq (!codec_compare_steps,sentinel_steps) andalso
        (case !codec_compare_cache of SOME current =>
           PolyML.pointerEq (current,sentinel_cache) andalso
           PolyML.pointerEq (!current,sentinel_rows) | NONE => false) andalso
        !sentinel_calls=0
      val expected = case outcome of
          Exn.Exn Interrupt => interrupt
        | Exn.Exn (CodecFailure (Resource "comparison scan")) => not interrupt
        | _ => false
      val _ = codec_compare_bytes := old_bytes
      val _ = codec_compare_steps := old_steps
      val _ = codec_compare_cache := old_cache
    in restored andalso expected end)
fun test_compare metered maximum interrupt_at pair =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val old_bytes = !codec_compare_bytes
      val old_steps = !codec_compare_steps
      val old_cache = !codec_compare_cache
      val charges = ref [] and total = ref 0 and calls = ref 0
      fun charge n = (calls := !calls+1;
        if !calls=interrupt_at then raise Interrupt else ();
        if n>maximum - !total then
          raise CodecFailure (Resource "comparison scan") else ();
        total := !total+n; charges := n :: !charges)
      val _ = codec_compare_bytes :=
        (if metered then charge else codec_compare_bytes_noop)
      val _ = codec_compare_steps := codec_compare_steps_noop
      val _ = codec_compare_cache := NONE
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ =>
          (codec_string_compare pair,rev (!charges)))) ()
      val _ = codec_compare_bytes := old_bytes
      val _ = codec_compare_steps := old_steps
      val _ = codec_compare_cache := old_cache
    in Exn.release result end)
fun test_neutral_arity_rejects () =
  ((codec_guard 1000000 (fn () => let
      val key = sequence "qualified-type" ["target","min","bool"]
      val arities = ref (dadd key 1 (dempty codec_string_compare))
    in Codec.goal arities (Codec.new_work 1000000)
         ["target"] false (goal_text ([],boolSyntax.T)) end) (); false)
   handle CodecFailure (Malformed "foreign arity") => true)
fun test_sequence initial tag fields = codec_guard 1000000 (fn () =>
  (Codec.byte_budget := SOME (ref initial);
   Codec.bounded_sequence tag fields)) ()
fun test_frames old initial s = codec_guard 1000000 (fn () =>
  (Codec.byte_budget := SOME (ref initial);
   (if old then Codec.oracle_frames else Codec.frames) s)) ()
fun test_span_frame_parity initial owner start len = let
  fun run old = let
    val used = ref initial
    val result = Exn.capture (codec_guard 1000000 (fn () =>
      (Codec.byte_budget := SOME used;
       if old then Codec.oracle_frames (String.substring(owner,start,len))
       else map Codec.span_text
         (Codec.span_frames {owner=owner,start=start,len=len})))) ()
  in (result,!used) end
  val (old,old_used) = run true
  val (current,current_used) = run false
in old_used=current_used andalso
  (case (old,current) of
       (Exn.Res a,Exn.Res b) => a=b
     | (Exn.Exn (CodecFailure a),Exn.Exn (CodecFailure b)) => a=b
     | (Exn.Exn Interrupt,_) => raise Interrupt
     | (_,Exn.Exn Interrupt) => raise Interrupt
     | _ => false)
end
type span_document_input =
  {key:string,compatibility:string,schema:string,subject:string option,
   features:int list}
datatype span_document_result = SpanDocumentValue of int
  | SpanDocumentError of codec_error | SpanDocumentInterrupt
fun test_span_document_with feature_hash old initial step_limit
    scan_limit interrupt_at
    ({key,compatibility,schema,subject,features}:span_document_input) = let
  val used = ref initial and steps = ref 0 and scan = ref 0
  val events = ref [] and goals = ref []
  fun goal context active text = goals := (context,active,text) :: !goals
  val result = Exn.capture (codec_guard 1000000 (fn () => let
    val _ = Codec.byte_budget := SOME used
    val _ = codec_compare_steps := (fn () =>
      (steps := !steps+1;
       if !steps>step_limit then
         raise CodecFailure (Resource "comparison work") else ()))
    val _ = codec_compare_bytes := (fn n =>
      (events := n :: !events;
       if length (!events)=interrupt_at then raise Interrupt else ();
       if n>scan_limit - !scan then
         raise CodecFailure (Resource "comparison scan") else ();
       scan := !scan+n))
  in (if old then Codec.oracle_document
      else Codec.document_with_hash feature_hash)
       goal true key compatibility schema subject features end)) ()
  val outcome = case result of Exn.Res n => SpanDocumentValue n
    | Exn.Exn (CodecFailure error) => SpanDocumentError error
    | Exn.Exn Interrupt => SpanDocumentInterrupt
    | Exn.Exn error => raise error
in (outcome,!used,!steps,rev (!events),rev (!goals)) end
fun test_span_document old initial steps scan interrupt input =
  test_span_document_with Codec.span_hash old initial steps scan interrupt
    input
fun test_feature_document old initial steps scan interrupt warm input = let
  val feature_hash = Codec.new_feature_hash 65536 16777216 64000000
  val _ = test_span_document_with feature_hash false 0 1000000
    2147483647 0 warm
in test_span_document_with feature_hash old initial steps scan interrupt
     input end
fun test_feature_hashes {entries,bytes,budget} spans = let
  val hash = Codec.new_feature_hash entries bytes budget
  val _ = test_feature_hash_calls := 0
  val results = map (fn (owner,start,len) => hash
    {owner=owner,start=start,len=len}) spans
in (results,!test_feature_hash_calls) end
fun test_feature_hash_interrupt () = let
  val hash = Codec.new_feature_hash 65536 16777216 1000000
  val span = {owner="prefixatom-suffix",start=6,len=4}
  val _ = test_feature_hash_calls := 0
  val _ = test_feature_hash_probe := (fn () => raise Interrupt)
  val stopped = (hash span; false) handle Interrupt => true
  val _ = test_feature_hash_probe := (fn () => ())
  val first = hash span
  val second = hash span
in stopped andalso first=hash_string "atom" andalso second=first andalso
   !test_feature_hash_calls=2 end
fun test_without_feature_hashes action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_plain_feature_hash
      val _ = test_plain_feature_hash := true
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_plain_feature_hash := previous
    in Exn.release result end)
fun test_reset_feature_hash_calls () = test_feature_hash_calls := 0
fun test_feature_hash_calls_count () = !test_feature_hash_calls
fun test_span_hash owner start len =
  Codec.span_hash {owner=owner,start=start,len=len}
fun test_span_bounds () = let
  fun rejects (owner,start,len) =
    ((codec_guard 1000000 (fn () =>
      Codec.span_frames {owner=owner,start=start,len=len}) (); false)
     handle CodecFailure (Malformed "frame bounds") => true)
in List.all rejects [("",~1,0),("",0,~1),("",1,0),("1:a",1,3),
     ("",valOf Int.maxInt,1),("1:a",2,valOf Int.maxInt)] end
fun test_nat old s = codec_guard 1000000
  (if old then Codec.oracle_nat else Codec.nat) s
fun test_decimal_slice finite s a b = codec_guard 1000000 (fn () =>
  Codec.canonical_decimal (if finite then Int.maxInt else NONE)
    (fn () => Codec.oracle_nat (String.substring (s,a,b-a))) s a b) ()
fun test_canonical_int old s = codec_guard 1000000 (fn () =>
  if old then case Int.fromString s of SOME n =>
      if Int.toString n=s then n else raise Fail "noncanonical integer"
    | NONE => raise Fail "integer"
  else Codec.canonical_int s) ()
(* Fixture-only exports: insert inside hhLearnDelta after structure Codec.
   Keep these out of the production signature. No HOL parsing or validation is
   bypassed by the encoder; this hook only inspects its symbolic output. *)
fun test_v2_encoder witness (state as State {observations,...}) = let
  val wire = Codec.encode_v2 witness state
  val meter = Codec.V2Syntax.new_meter ()
  val arena as {atoms,descriptors,types,terms,goals,bindings,documents,rows} =
    Codec.V2Syntax.parse meter {owner=wire,start=0,len=size wire}
  val _ = Codec.V2Syntax.check_layout meter arena
  val materialized = Codec.V2Syntax.materializer meter arena
  fun atom i = Vector.sub(atoms,i)
  fun list values = Vector.foldr op:: [] values
  val entries = Vector.fromList (map #2 (dlist observations))
  fun exact i = let
    val {document=d,premises,origins,representative,bytes,incidences} =
      Vector.sub(rows,i)
    val {descriptor,subject,features,...} = Vector.sub(documents,d)
    val {compatibility,schema,...} = Vector.sub(descriptors,descriptor)
    val e = Vector.sub(entries,i)
    val Observation {document=source,premises=ps,provenance,
                     bytes=bs,incidences=ns,...} = #observation e
    val subject = case subject of Codec.V2Syntax.Anonymous _ => NONE
      | Codec.V2Syntax.Saved b => SOME (#binding materialized b)
  in #document materialized d=identity_text(#key source) andalso
    atom compatibility= #compatibility source andalso
    atom schema= #schema source andalso
    subject=Option.map identity_text (#subject_fact source) andalso
    list features= #features source andalso
    map (#binding materialized) (list premises)=map identity_text ps andalso
    map atom (list origins)=map #1 (dlist (#provenance e)) andalso
    atom representative=provenance andalso
    bytes+size (frame provenance)=bs andalso incidences=ns
  end
  fun every i = i=Vector.length rows orelse (exact i andalso every (i+1))
  fun descriptor {compatibility,schema,witness} =
    (atom compatibility,atom schema,Option.map atom witness)
  fun term_form (Codec.V2Syntax.Free _) = 0
    | term_form (Codec.V2Syntax.Bound _) = 1
    | term_form (Codec.V2Syntax.Const _) = 2
    | term_form (Codec.V2Syntax.Apply _) = 3
    | term_form (Codec.V2Syntax.Abs _) = 4
  val raw_features = Vector.foldl
    (fn ({raw,...}:Codec.V2Syntax.document,n) =>
      n+Codec.V2Syntax.refs_length raw)
    0 documents
  val numeric_features = Vector.foldl
    (fn ({features,...}:Codec.V2Syntax.document,n) => n+Vector.length features)
    0 documents
in {wire=wire,exact=Vector.length entries=Vector.length rows andalso every 0,
    atoms=Vector.length atoms,types=Vector.length types,
    terms=Codec.V2Syntax.table_length terms,goals=Vector.length goals,
    bindings=Vector.length bindings,documents=Vector.length documents,
    rows=Vector.length rows,descriptors=map descriptor (list descriptors),
    term_forms=unique Int.compare (map term_form
      (List.tabulate (Codec.V2Syntax.table_length terms,
        fn i => Codec.V2Syntax.table_sub(terms,i)))),
    raw_features=raw_features,numeric_features=numeric_features} end

(* Fixture-only readback. Insert inside hhLearnDelta after the stored type and
   helper definitions; no hook constructs a checked row or certificate. *)
fun test_v2_state_rows (State {observations,...}) =
  map (fn (key,e:entry) => let
    val Observation {provenance,incidences,...} = #observation e
  in (identity_key_text key,map #1 (dlist (#provenance e)),
      provenance,incidences) end)
    (dlist observations)
fun test_v2_retained_rows (Stored {owners,...}) =
  map (fn {part=Codec.Loaded {retained,...},...}:owner =>
    test_v2_state_rows retained) owners
fun test_v2_projection_rows stored =
  test_v2_state_rows (snapshot_projection stored)
fun test_v2_stamps (Stored {stamps,...}) =
  map (fn (_,{owner,source,origin,time}:stamp) =>
    (owner,identity_key_text source,origin,time)) (dlist stamps)
fun test_v2_size_parity witness state = codec_guard Codec.limit (fn () => let
  val wire=Codec.encode_v2 witness state
  val meter=Codec.V2Syntax.new_meter ()
  val arena=Codec.V2Syntax.parse meter {owner=wire,start=0,len=size wire}
  val _ = Codec.V2Syntax.check_layout meter arena
  val materialized=Codec.V2Syntax.materializer meter arena
  val logical=Codec.V2Syntax.logical_size meter arena materialized
in logical=size (Codec.encode witness state) end) ()

(* Layout readback validates its own inner tables, without the public
   single-descriptor-owner gate masking representative/duplicate failures. *)
fun test_v2_layout wire = codec_guard Codec.limit (fn () => let
  val meter = Codec.V2Syntax.new_meter ()
  val arena as {bindings,documents,...} = Codec.V2Syntax.parse meter
    {owner=wire,start=0,len=size wire}
  val _ = Codec.V2Syntax.check_layout meter arena
  val view = Codec.V2Syntax.materializer meter arena
in (Vector.foldri (fn (i,_,rest) => #binding view i::rest) [] bindings,
    Vector.foldri (fn (i,_,rest) => #document view i::rest) [] documents)
end) ()
(* Exercise shared owner counters at their actual existing boundaries.
   The rejecting call precedes the allocation marker, as prepare does. *)
fun test_v2_aggregate_limits source = let
  val parent = Codec.V2Syntax.new_meter ()
  val first = Codec.V2Syntax.owner_meter parent
  val second = Codec.V2Syntax.owner_meter parent
  val maximum = if source then Codec.limit else #payload_bytes limits
  fun charge meter n = if source then
      Codec.V2Syntax.claim_source meter (IntInf.fromInt n)
    else Codec.V2Syntax.claim_payload meter n
  val _ = charge first (maximum-1)
  val _ = charge second 1
  val allocated = ref false
  val failure = Exn.capture (fn () =>
    (charge (Codec.V2Syntax.owner_meter parent) 1; allocated := true)) ()
  val rejected = case failure of
      Exn.Exn (CodecFailure (Resource reason)) =>
        reason=(if source then "wire" else "semantic state")
    | _ => false
in rejected andalso not (!allocated) end
fun test_encode_snapshot_v1 authority state =
  encode_snapshot_with true authority state
fun test_encode_snapshot_v2 authority state =
  encode_snapshot_v2 authority state
fun test_encode_retained_v2 stored = encode_retained_v2 stored
fun test_set_v2_probe callback = test_v2_probe := callback
(* Fixture-only: insert inside hhLearnDelta work_before its final end. *)
structure ExactIndexFixture = struct
structure V = Codec.V2Syntax
fun scratch (V.Meter {scratch,...}) = !scratch
fun used_work (V.Meter {work,...}) =
  let val Codec.Work {index,...} = !work in !index end
fun resolves find values = Vector.foldli
  (fn (i,value,ok) => ok andalso find value=SOME i) true values
fun ints meter (values : int vector) = V.new_exact_index meter
  (fn _ => (V.step meter (); 0w0))
  (fn (a,b) => (V.step meter (); a=b))
  (fn i => (V.step meter (); Vector.sub(values,i)))
  (fn () => Vector.length values)
fun vector_hash meter values =
  (Vector.app (fn _ => V.step meter ()) values; 0w0)
fun vector_equal meter (left : int vector,right : int vector) = let
  fun loop i = i=Vector.length left orelse
    (V.step meter (); Vector.sub(left,i)=Vector.sub(right,i) andalso
     loop (i+1))
in Vector.length left=Vector.length right andalso loop 0 end
fun vectors meter equal (values : int vector vector) =
  V.new_exact_index meter (vector_hash meter) equal
    (fn i => (V.step meter (); Vector.sub(values,i)))
    (fn () => Vector.length values)

fun collision () = let
  val meter=V.new_meter ()
  val values=Vector.fromList [11,22,33]
  val index=ints meter values
  val _ = List.app (#remember index) [0,1,2]
  val work_before=used_work meter
  val ok= #indexed index ()=3 andalso resolves (#find index) values andalso
    #find index 44=NONE andalso used_work meter>work_before
  val _ = #close index ()
  val after=scratch meter
  val _ = #close index ()
in ok andalso after=96 andalso scratch meter=after andalso
  #indexed index ()=0 end

fun zero () = let
  fun check room = let
    val meter=V.new_meter ()
    val reserved=V.scratch_limit-room
    val _ = V.reserve meter reserved
    val values=Vector.fromList [4,8,12]
    val index=ints meter values
    val _ = List.app (#remember index) [0,1,2]
    val work_before=used_work meter
    val ok= #indexed index ()=0 andalso resolves (#find index) values andalso
      #find index 99=NONE andalso used_work meter>work_before
    val _ = #close index ()
  in ok andalso scratch meter=reserved end
in check 0 andalso check 2080 end

fun suffix () = let
  val meter=V.new_meter ()
  val reserved=V.scratch_limit-2224
  val _ = V.reserve meter reserved
  val values=Vector.fromList (map Vector.fromList
    [[1,2],[3,4],[3,4],[5,6]])
  val index=vectors meter (vector_equal meter) values
  val _ = List.app (#remember index) [0,1,2,3]
  val work_before=used_work meter
  val ok= #indexed index ()=1 andalso scratch meter=V.scratch_limit andalso
    #find index (Vector.fromList [1,2])=SOME 0 andalso
    #find index (Vector.fromList [3,4])=SOME 1 andalso
    #find index (Vector.fromList [5,6])=SOME 3 andalso
    #find index (Vector.fromList [3,5])=NONE andalso
    used_work meter>work_before
  val _ = #close index ()
in ok andalso scratch meter=reserved+96 end

fun eviction () = let
  val meter=V.new_meter ()
  val values=Vector.fromList [10,20,30,40]
  val index=ints meter values
  val _ = List.app (#remember index) [0,1,2,3]
  val indexed= #indexed index ()=4
  val _ = V.reserve meter (V.scratch_limit-96)
  val work_before=used_work meter
  val ok=indexed andalso #indexed index ()=0 andalso
    scratch meter=V.scratch_limit andalso resolves (#find index) values andalso
    #find index 50=NONE andalso used_work meter>work_before
  val rejected=((V.reserve meter 1; false)
    handle CodecFailure (Resource "v2 scratch") => true)
  val _ = #close index ()
in ok andalso rejected andalso scratch meter=V.scratch_limit end

fun interrupt () = let
  fun check limited = let
    val meter=V.new_meter ()
    val _ = if limited then V.reserve meter (V.scratch_limit-2224) else ()
    val values=Vector.fromList (map Vector.fromList [[1,1],[2,2],[3,3]])
    val remaining=ref 0
    fun equal pair =
      (if !remaining=1 then (remaining := 0; raise Interrupt)
       else if !remaining>1 then remaining := !remaining-1 else ();
       vector_equal meter pair)
    val index=vectors meter equal values
    val _ = List.app (#remember index) [0,1,2]
    val prefix= #indexed index ()
    val charged=scratch meter
    val work_before=used_work meter
    val _ = remaining := 2
    val interrupted=((#find index (Vector.fromList [2,2]); false)
      handle Interrupt => true)
    val stable= #indexed index ()=prefix andalso scratch meter=charged
    val charged_work=used_work meter>work_before
    val recovered=resolves (#find index) values andalso
      #find index (Vector.fromList [4,4])=NONE
    val _ = #close index ()
  in interrupted andalso stable andalso charged_work andalso recovered end
in check false andalso check true end
end
fun test_exact_index_collision () = ExactIndexFixture.collision ()
fun test_exact_index_zero () = ExactIndexFixture.zero ()
fun test_exact_index_suffix () = ExactIndexFixture.suffix ()
fun test_exact_index_eviction () = ExactIndexFixture.eviction ()
fun test_exact_index_interrupt () = ExactIndexFixture.interrupt ()

(* Fixture-only numeric spelling/remap oracle; syntax parsing, not trust. *)
structure SerializerNumericFixture = struct
structure V = Codec.V2Syntax
fun table values =
  {length=Vector.length values,sub=fn i => Vector.sub(values,i)}
fun empty () = {length=0,sub=fn _ => raise Fail "empty fixture table"}
fun run () = codec_guard 1000000 (fn () => let
  val low=case Int.minInt of NONE => [] | SOME n => [n]
  val high=case Int.maxInt of NONE => [] | SOME n => [n]
  val features=Vector.fromList (low @
    [~1000,~999,~100,~99,~10,~9,~1,0,1,9,10,99,100,999,1000] @ high)
  val bytes=Vector.foldl (fn (n,total) =>
    total+4+size(Int.toString n)) 127 features
  val closed=ref 0
  val encoding=Codec.V2Encoding
    {atoms=table (Vector.fromList
       [{text="c",original=2},{text="s",original=0},{text="x",original=1}]),
     descriptors=table (Vector.fromList
       [{compatibility=2,schema=0,witness=NONE}]),
     types=table (Vector.fromList [V.Var 1]),
     terms=table (Vector.fromList [V.Free(1,0)]),
     goals=table (Vector.fromList
       [{hypotheses=Vector.fromList [],conclusion=0}]),
     bindings=empty (),
     documents=table (Vector.fromList [{descriptor=0,subject=V.Anonymous 0,
       raw=V.OwnedRefs(Vector.fromList []),features=features}]),
     rows=empty (),atom_id=fn old => case old of 0 => 1 | 1 => 2 | 2 => 0
       | _ => raise Fail "fixture atom ID",
     bytes=bytes,meter=V.new_meter (),close=fn () => closed := !closed+1}
  val wire=Codec.serialize_v2 encoding
  val arena=V.parse (V.new_meter ()) {owner=wire,start=0,len=size wire}
  (* Header/tables before the first numeric feature payload in this fixture:
     12+19 atoms+16 descriptors+12 types+16 terms+12 goals+4 bindings+
     24 document/count fields. Compare the actual bytes to the Basis oracle. *)
  val position=ref (12+19+16+12+16+12+4+24)
  val word=Codec.row_word wire (size wire-8) position
  fun exact (number,ok) = let
    val count=word ()
    val expected=Int.toString number
    val same=count=size expected andalso
      String.substring(wire,!position,count)=expected
    val _ = position := !position+count
  in ok andalso same end
  val exact_fields=Vector.foldl exact true features andalso
    !position=size wire-12
  val {features=parsed,...}=Vector.sub(#documents arena,0)
  val descriptor=Vector.sub(#descriptors arena,0)
  val remapped=(case (Vector.sub(#types arena,0),
                     V.table_sub(#terms arena,0)) of
      (V.Var 2,V.Free(2,0)) => true | _ => false)
in !closed=1 andalso size wire=bytes andalso exact_fields andalso
  V.vector_list parsed=V.vector_list features andalso
  #compatibility descriptor=0 andalso #schema descriptor=1 andalso remapped
end) ()
end
fun test_serialize_v2_numbers () = SerializerNumericFixture.run ()

(* Fixture-only: the actual shared-meter helper supplies all index behavior. *)
structure ExactIndexScalingFixture = struct
structure V = Codec.V2Syntax
fun scratch (V.Meter {scratch,...}) = !scratch
fun used_work (V.Meter {work,...}) =
  let val Codec.Work {index,...} = !work in !index end
fun hints () = let
  fun check forced = let
    val meter=V.new_meter ()
    val values=Vector.fromList [0,256,512,768]
    val comparisons=ref 0
    fun hash value =
      (V.step meter (); if forced then 0w0 else Word.fromInt value)
    fun equal (a:int,b:int) =
      (V.step meter (); comparisons := !comparisons+1; a=b)
    val index=V.new_exact_index meter hash equal
      (fn i => (V.step meter (); Vector.sub(values,i)))
      (fn () => Vector.length values)
    val _ = List.app (#remember index) [0,1,2,3]
    val work_before=used_work meter
    val miss= #find index 1024=NONE
    val miss_compares= !comparisons
    val _ = comparisons := 0
    val hit= #find index 256=SOME 1
    val hit_compares= !comparisons
    val covered= #indexed index ()=4
    val _ = #close index ()
  in covered andalso miss andalso hit andalso
    used_work meter>work_before andalso
    (if forced then miss_compares=4 andalso hit_compares>0
     else miss_compares=0 andalso hit_compares=1) end
in check false andalso check true end
fun growth () = let
  val count=1025
  val values=Vector.tabulate(count+2,
    fn i => if i=count then 17 else if i=count+1 then 4096 else i)
  fun make meter = V.new_exact_index meter
    (fn value => (V.step meter (); Word.fromInt value))
    (fn (a:int,b:int) => (V.step meter (); a=b))
    (fn i => (V.step meter (); Vector.sub(values,i)))
    (fn () => Vector.length values)
  fun remember add stop = List.app add
    (List.tabulate(stop,fn i => i))
  fun prefix_resolves find stop = let
    fun loop i = i=stop orelse (find i=SOME i andalso loop (i+1))
  in loop 0 end
  fun grown () = let
    val meter=V.new_meter ()
    val index=make meter
    val _ = remember (#remember index) 512
    val initial= #capacity index ()=256 andalso #indexed index ()=512
    val _ = #remember index 512
    val once= #capacity index ()=512 andalso #indexed index ()=513
    val _ = List.app (#remember index) (List.tabulate(512,fn i => i+513))
    val twice= #capacity index ()=1024 andalso #indexed index ()=count
    val ok=initial andalso once andalso twice andalso
      prefix_resolves (#find index) count andalso
      #find index 17=SOME 17 andalso
      #find index 4096=SOME (count+1) andalso #find index 5000=NONE
    val _ = #close index ()
  in ok andalso scratch meter=96 end
  fun bounded () = let
    val meter=V.new_meter ()
    val index=make meter
    val _ = remember (#remember index) 512
    val reserved=V.scratch_limit-scratch meter-48
    val _ = V.reserve meter reserved
    val _ = #remember index 512
    val ok= #capacity index ()=256 andalso #indexed index ()=513 andalso
      scratch meter=V.scratch_limit andalso
      prefix_resolves (#find index) 513 andalso
      #find index 17=SOME 17 andalso #find index 4096=SOME (count+1)
    val _ = #close index ()
  in ok andalso scratch meter=reserved+96 end
  fun interrupted () = let
    val meter=V.new_meter ()
    val index=make meter
    val _ = remember (#remember index) 512
    val charged=scratch meter
    val work_before=used_work meter
    val V.Meter {peak,...}=meter
    val peak_before= !peak
    val _ = V.test_exact_index_step_remaining := 10
    val raised=((#remember index 512; false) handle Interrupt => true)
    val stable= #capacity index ()=256 andalso #indexed index ()=512 andalso
      scratch meter=charged andalso used_work meter>work_before andalso
      !peak>peak_before andalso !V.test_exact_index_step_remaining=0
    val _ = V.test_exact_index_step_remaining := 0
    val _ = #remember index 512
    val recovered= #capacity index ()=512 andalso #indexed index ()=513 andalso
      prefix_resolves (#find index) 513 andalso #find index 17=SOME 17
    val _ = #close index ()
  in raised andalso stable andalso recovered andalso scratch meter=96 end
in grown () andalso bounded () andalso interrupted () end
end
fun test_exact_index_hints () = ExactIndexScalingFixture.hints ()
fun test_exact_index_growth () = ExactIndexScalingFixture.growth ()


local
structure V = Codec.V2Syntax
in
fun test_compact_terms wire malformed = let
  val meter as V.Meter {scratch,work,...} = V.new_meter ()
  val {terms,...} = V.parse meter {owner=wire,start=0,len=size wire}
  val count = V.table_length terms
  val charged = !scratch
  val Codec.Work {index,...} = !work
  val work_before = !index
  val values = Vector.tabulate(count,fn i => V.table_sub(terms,i))
  val same = Vector.foldli (fn (i,value,ok) =>
    ok andalso V.table_sub(terms,i)=value) true values
  fun invalid i = case Exn.capture (fn () => V.table_sub(terms,i)) () of
      Exn.Exn (Fail "v2 reference") => true
    | Exn.Exn Interrupt => raise Interrupt | _ => false
  val eager = case Exn.capture (fn () => V.parse (V.new_meter ())
      {owner=malformed,start=0,len=size malformed}) () of
      Exn.Exn (Fail "v2 reference") => true
    | Exn.Exn Interrupt => raise Interrupt | _ => false
in same andalso count>0 andalso !scratch=charged andalso !index>work_before
  andalso invalid (~1) andalso invalid count andalso eager end
fun test_neutral_type_nodes wire = let
  val meter as V.Meter {scratch,work,...}=V.new_meter ()
  val arena as {types,goals,...}=V.parse meter
    {owner=wire,start=0,len=size wire}
  val view=V.materializer meter arena
  val old_meter=V.new_meter ()
  val old=V.test_original_materializer old_meter arena
  fun steps ()=let val Codec.Work {index,...}= !work in !index end
  fun one i=let
    val initial= !scratch
    val started=steps()
    val all= Codec.V2Syntax.materialized_nodes view true i
    val walked=steps()-started
    val full_fee= !scratch-initial
    val _= Codec.V2Syntax.release_nodes meter all
    val started=steps()
    val selected= Codec.V2Syntax.materialized_nodes view false i
    val same_walk=steps()-started=walked
    val selected_fee= !scratch-initial
    val _= Codec.V2Syntax.release_nodes meter selected
    val oracle= Codec.V2Syntax.materialized_nodes old true i
    val _= Codec.V2Syntax.release_nodes old_meter oracle
    val expected=List.filter(fn n=>n<Vector.length types) oracle
    fun interrupted at=let
      val before= !scratch
      val old_probe= !V.test_length_event
      val count=ref 0
      val result=Exn.capture(fn()=>
        (V.test_length_event:=(fn(event,_)=>if event="step" then
           (count:= !count+1;if !count=at then raise Interrupt else ())
           else ());
         Codec.V2Syntax.materialized_nodes view false i))()
      val _=V.test_length_event:=old_probe
      val stopped=case result of Exn.Exn Interrupt=>true | _=>false
      val retry= Codec.V2Syntax.materialized_nodes view false i
      val _= Codec.V2Syntax.release_nodes meter retry
    in stopped andalso !scratch=before andalso retry=expected end
    val positions=Lib.mk_set[1,IntInf.toInt walked div 2+1,
      IntInf.toInt walked]
  in all=oracle andalso selected=expected andalso same_walk andalso
    full_fee=64*length all andalso selected_fee=64*length selected andalso
    length selected<length all andalso !scratch=initial andalso
    List.all interrupted positions end
  val result=Vector.foldri(fn(i,_,ok)=>one i andalso ok) true goals
  val _= #close view ()
in result end
fun test_checked_factory_refund () = let
  fun one count=let
    val meter as V.Meter {scratch,...}=V.new_meter ()
    val charge=8192+4*(32+8*count)
    val admitted=V.optional_cells meter (charge-32) 1
    val held= !scratch=charge
    val owned=ref true
    val mode=V.CheckedTextMode
      {charge=ref charge,owned=owned,ranks=ref NONE}
    val old_probe= !test_identity_probe
    val queued=ref false
    val _=test_identity_probe:=(fn event=>
      if event="factory-refunded" andalso not(!queued) then
        (queued:=true;Thread.interrupt(Thread.self())) else ())
    val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
      Thread_Attributes.private_interrupts
      (fn _=>V.close_checked meter mode))()
    val _=test_identity_probe:=old_probe
    val stopped=case result of Exn.Exn Interrupt=>true | _=>false
    val _=V.close_checked meter mode
  in admitted andalso held andalso !queued andalso stopped andalso
    not(!owned) andalso !scratch=0 end
in List.all one [0,1,37] end
fun test_packed_programs wire = let
  val meter as V.Meter {scratch,...}=V.new_meter()
  val arena as {goals,bindings,documents,atoms,descriptors,...}=
    V.parse meter {owner=wire,start=0,len=size wire}
  val builder=V.new_program_builder meter (Vector.length goals)
  val view=V.materializer_with_capture (#capture builder) meter arena
  val _=V.payload_preflight meter arena view
  val _=V.source_preflight meter arena view
  val initial= !scratch
  val _= #enable builder ()
  val _=Vector.appi(fn(i,_)=> #validate_goal view i) goals
  val programs= #freeze builder ()
  val nd=Vector.length documents
  val lengths=Vector.tabulate(nd+Vector.length bindings,fn i=>
    if i<nd then #document_size view i else #binding_size view (i-nd))
  val keys={programs=programs,atoms=atoms,descriptors=descriptors,
    bindings=bindings,documents=documents,lengths=lengths,token=ref ()}
    :V.packed_keys
  val old=V.materializer meter arena
  fun equal values get expected=Vector.foldri
    (fn(i,_,ok)=>ok andalso get i=expected i) true values
  val bytes=equal goals (V.packed_goal_text keys) (#goal old) andalso
    equal bindings (fn i=>V.packed_text keys(nd+i)) (#binding old) andalso
    equal documents (V.packed_text keys) (#document old)
  fun text i=if i<nd then #document old i else #binding old(i-nd)
  val ranks=V.canonical_ranks_by meter (Vector.length lengths)
    (V.packed_compare keys)
  val oracle=V.canonical_text_ranks meter (Vector.length lengths) text
  val ordering=ranks=oracle andalso Vector.foldri(fn(i,_,ok)=>ok andalso
    List.all(fn suffix=>V.packed_compare_text keys(i,text i^suffix)=
      String.compare(text i,text i^suffix)) ["","x","\000\255"] andalso
    Vector.foldri(fn(j,_,good)=>good andalso
      V.packed_compare keys(i,j)=String.compare(text i,text j)) true lengths)
    true lengths
  fun index(true,i)=i | index(false,i)=nd+i
  fun validate(true,i)= #validate_document view i
    | validate(false,i)= #validate_binding view i
  val logical=V.logical_size_by meter arena
    (V.packed_length keys o index)
    (fn(k,s)=>V.packed_compare_text keys(index k,s)) validate
  val expected=V.logical_size meter arena old
  val old_scratch= !scratch
  val _= #close view ()
  val _= #close old ()
  (* Published bytes work after both original materializers close. *)
  val pure=Vector.foldri(fn(i,_,ok)=>ok andalso
    size(V.packed_text keys i)=Vector.sub(lengths,i)) true lengths
  val accounting=initial>=0 andalso old_scratch>= !scratch
  val _= #close builder ()
in bytes andalso ordering andalso logical=expected andalso pure andalso
  accounting end
fun test_compact_materializer wire = let
  val meter = V.new_meter ()
  val arena as {goals,bindings,documents,...} = V.parse meter
    {owner=wire,start=0,len=size wire}
  val view = V.materializer meter arena
  fun check i = let
    val expected = #goal_size view i
    val nodes = Codec.V2Syntax.materialized_nodes view true i
    val _ = Codec.V2Syntax.release_nodes meter nodes
    val text = #goal view i
    val nodes = Codec.V2Syntax.materialized_nodes view true i
    val _ = Codec.V2Syntax.release_nodes meter nodes
  in size text>0 andalso expected=size text andalso #goal view i=text
    andalso #goal_size view i=expected end
  val normal = Vector.foldri (fn (i,_,ok) => check i andalso ok) true goals
  (* Validation sentinels prove only that traversal ran. Rendering must
     replace them with complete canonical strings, including nested keys. *)
  val validated = V.materializer meter arena
  val _ = Vector.appi (fn(i,_)=> #validate_goal validated i) goals
  val _ = Vector.appi (fn(i,_)=> #validate_binding validated i) bindings
  val _ = Vector.appi (fn(i,_)=> #validate_document validated i) documents
  fun equal values get expected = Vector.foldri
    (fn(i,_,ok)=>ok andalso get i=expected i) true values
  val rendered = equal goals (#goal validated) (#goal view) andalso
    equal bindings (#binding validated) (#binding view) andalso
    equal documents (#document validated) (#document view)
  val V.Meter {scratch,...} = meter
  val before_close = !scratch
  val old_probe = !test_identity_probe
  val queued = ref false
  val _ = test_identity_probe := (fn event=>
    if event="materializer-cleared" andalso not(!queued) then
      (queued:=true;Thread.interrupt(Thread.self())) else ())
  val stopped = Exn.capture (fn()=>
    Thread_Attributes.with_attributes Thread_Attributes.private_interrupts
      (fn _=> #close validated ())) ()
  val _ = test_identity_probe := old_probe
  val refunded = before_close- #storage_fee validated= !scratch
  val _ = #close validated ()
  val once = before_close- #storage_fee validated= !scratch
  val interrupted_close = case stopped of Exn.Exn Interrupt=>true
    | Exn.Exn error=>Exn.reraise error | Exn.Res _=>false
  val fresh_view = V.materializer meter arena
  val _ = V.test_exact_index_step_remaining := 1
  val failure = Exn.capture (#goal_size fresh_view) 0
  val _ = V.test_exact_index_step_remaining := 0
  val interrupted = case failure of Exn.Exn Interrupt => true | _ => false
in normal andalso rendered andalso Vector.length goals>0 andalso interrupted
  andalso !queued andalso interrupted_close andalso refunded andalso once
  andalso #goal_size fresh_view 0=size (#goal fresh_view 0) end
fun test_compact_symbol_eviction action = let
  val prior = !test_v2_evict_symbols
  val _ = test_v2_evictions := 0
  val _ = test_v2_evict_symbols := true
  val outcome = Exn.capture action ()
  val evictions = if not (!test_v2_evict_symbols) then
    !test_v2_evictions else 0
  val _ = test_v2_evict_symbols := prior
in (Exn.release outcome,evictions) end

end

(* Private fixture: exercise the real checked parser and raw-reference view. *)
structure RawRefsFixture = struct
structure V = Codec.V2Syntax
fun parse wire = V.parse (V.new_meter ())
  {owner=wire,start=0,len=size wire}
fun first ({documents,...}:V.arena) = Vector.sub(documents,0)
fun owned ({descriptor,subject,raw,features}:V.document) : V.document =
  {descriptor=descriptor,subject=subject,features=features,
   raw=V.OwnedRefs(Vector.fromList(V.refs_list (V.new_meter ()) raw))}
fun arena_docs
    ({atoms,descriptors,types,terms,goals,bindings,rows,...}:V.arena)
    documents : V.arena =
  {atoms=atoms,descriptors=descriptors,types=types,terms=terms,goals=goals,
   bindings=bindings,documents=documents,rows=rows}
fun table vector =
  {length=Vector.length vector,sub=fn i => Vector.sub(vector,i)}
fun serialize bytes
    ({atoms,descriptors,types,terms,goals,bindings,documents,rows}:V.arena) =
  Codec.serialize_v2 (Codec.V2Encoding
    {atoms=table(Vector.mapi (fn (i,text) => {text=text,original=i}) atoms),
     descriptors=table descriptors,types=table types,
     terms={length=V.table_length terms,sub=fn i=>V.table_sub(terms,i)},
     goals=table goals,bindings=table bindings,documents=table documents,
     rows=table rows,atom_id=fn i => i,bytes=bytes,meter=V.new_meter (),
     close=fn () => ()})
fun equivalence wire = codec_guard 10000000 (fn () => let
  val owner="prefix" ^ wire ^ "suffix"
  val arena=V.parse (V.new_meter ())
    {owner=owner,start=6,len=size wire}
  val document=first arena
  val copied=owned document
  val raw= #raw document and copy= #raw copied
  val meter=V.new_meter ()
  val lists=V.refs_list meter raw=V.refs_list meter copy
  val sums=V.refs_foldl meter (op +) 0 raw=V.refs_foldl meter (op +) 0 copy
  val keys=V.arena_keys meter (fn i => Vector.sub(#descriptors arena,i))
  val (hash,equal)= #documents keys
  val exact=hash document=hash copied andalso equal(document,copied) andalso
    equal(copied,document)
  val copied_arena=arena_docs arena (Vector.fromList [copied])
  val materialized=V.materializer (V.new_meter ()) arena
  val copied_materialized=V.materializer (V.new_meter ()) copied_arena
  val canonical= #document materialized 0= #document copied_materialized 0
    andalso #document_size materialized 0=
      #document_size copied_materialized 0
  val preserved=(case raw of V.WireRefs {owner=original,...} =>
    PolyML.pointerEq(owner,original) | _ => false)
in lists andalso sums andalso exact andalso canonical andalso preserved
  andalso serialize (size wire) arena=wire
  andalso serialize (size wire) copied_arena=wire
end) ()
fun bounds wire = codec_guard 10000000 (fn () => let
  val document=first(parse wire)
  val raw= #raw document and copy= #raw(owned document)
  val count=V.refs_length raw
  val meter=V.new_meter ()
  fun rejected view i =
    ((V.refs_sub meter view i; false) handle Subscript => true)
  val valid=count>0 andalso V.refs_sub meter raw 0=V.refs_sub meter copy 0
    andalso V.refs_sub meter raw (count-1)=V.refs_sub meter copy (count-1)
in valid andalso rejected raw ~1 andalso rejected raw count andalso
  rejected copy ~1 andalso rejected copy count andalso
  V.refs_length raw=V.refs_length copy
end) ()
fun failure wire = (parse wire; "accepted")
  handle Fail reason => reason
    | CodecFailure (Resource reason) => "resource:" ^ reason
    | Interrupt => raise Interrupt
fun prevalidation wire = codec_guard 10000000 (fn () => let
  val arena=parse wire
  val {raw,...}=first arena
  val (start,count)=case raw of V.WireRefs {start,count,...} => (start,count)
    | _ => raise Fail "expected wire references"
  val _ = if count>=2 then () else raise Fail "expected two raw references"
  val first=V.refs_sub (V.new_meter ()) raw 0
  fun replace text position value = String.substring(text,0,position) ^
    value ^ String.extract(text,position+size value,NONE)
  fun seal text = let val prefix=String.substring(text,0,size text-8)
    in prefix ^ Codec.checksum prefix end
  fun change position value = seal(replace wire position value)
  val duplicate=change (start+4) (Codec.word first)
  val out_of_range=change start (Codec.word(Vector.length(#atoms arena)))
  val truncated=change (start-4) (Codec.word((size wire-8-start) div 4+1))
  val numeric_start=start+4*count+8
  val bad_numeric=change numeric_start "x"
  val both_order_and_numeric=seal(replace duplicate numeric_start "x")
  val both_ref_and_numeric=seal(replace out_of_range numeric_start "x")
in failure duplicate="v2 features" andalso
  failure out_of_range="v2 reference" andalso
  failure truncated="resource:v2 count" andalso
  failure bad_numeric="integer" andalso
  failure both_order_and_numeric="integer" andalso
  failure both_ref_and_numeric="v2 reference"
end) ()
end
fun test_raw_refs_equivalence wire = RawRefsFixture.equivalence wire
fun test_raw_refs_bounds wire = RawRefsFixture.bounds wire
fun test_raw_refs_prevalidation wire = RawRefsFixture.prevalidation wire


structure AtomHashFixture = struct
structure V = Codec.V2Syntax
fun scratch (V.Meter {scratch,...}) = !scratch
fun atoms () = Vector.fromList ["",String.implode (map Char.chr
  (if hash_modulo=1002487 then [14,129,194]
   else [2,103,239,128,99,20,144])),"ordinary"]
fun calls () = !test_feature_hash_calls
fun hits () = let
  val values=atoms ()
  val meter=V.new_meter ()
  val memo=Codec.new_atom_hash_memo meter values
  val _ = test_feature_hash_calls := 0
  val expected=Vector.map hash_string values
  val first=Vector.tabulate(3,#hash memo)
  val second=Vector.tabulate(3,#hash memo)
  val count=calls ()
  val retained=scratch meter
  val _ = #close memo ()
in first=expected andalso second=expected andalso count=3 andalso
  Vector.sub(values,0)<>Vector.sub(values,1) andalso
  Vector.sub(expected,0)=Vector.sub(expected,1) andalso
  retained=16*3+64+96 andalso scratch meter=96 end
fun capacity () = let
  fun run free expected_calls retained = let
    val meter=V.new_meter ()
    val base=V.scratch_limit-free
    val _ = V.reserve meter base
    val values=Vector.fromList ["a","b"]
    val memo=Codec.new_atom_hash_memo meter values
    val _ = test_feature_hash_calls := 0
    val one= #hash memo 0
    val two= #hash memo 0
    val count=calls ()
    val _ = #close memo ()
  in one=hash_string "a" andalso two=one andalso count=expected_calls
    andalso scratch meter=base+retained end
in run 0 2 0 andalso run 191 2 0 andalso run 192 1 96 end
fun eviction () = let
  val meter=V.new_meter ()
  val memo=Codec.new_atom_hash_memo meter (Vector.fromList ["evict"])
  val previous= !test_feature_hash_probe
  val forced=ref false
  val _ = test_feature_hash_calls := 0
  val _ = test_feature_hash_probe := (fn () => if !forced then () else let
    val _ = forced := true
    val amount=V.scratch_limit-scratch meter+1
    val _ = V.reserve meter amount
    val _ = V.release meter amount
  in if scratch meter=96 then () else raise Fail "atom memo not evicted"
  end)
  val result=Exn.capture (fn () => (#hash memo 0,#hash memo 0)) ()
  val _ = test_feature_hash_probe := previous
  val pair=Exn.release result
  val count=calls ()
  val _ = #close memo ()
in !forced andalso pair=(hash_string "evict",hash_string "evict")
  andalso count=2 andalso scratch meter=96 end
fun interrupted () = let
  val meter=V.new_meter ()
  val memo=Codec.new_atom_hash_memo meter (Vector.fromList ["retry"])
  val previous= !test_feature_hash_probe
  val _ = test_feature_hash_calls := 0
  val _ = test_feature_hash_probe := (fn () => raise Interrupt)
  val stopped=Exn.capture (#hash memo) 0
  val _ = test_feature_hash_probe := previous
  val first= #hash memo 0
  val second= #hash memo 0
  val count=calls ()
  val _ = #close memo ()
in (case stopped of Exn.Exn Interrupt => true | _ => false) andalso
  first=hash_string "retry" andalso second=first andalso count=2 andalso
  scratch meter=96 end
fun debits () = let
  val old_bytes= !Codec.byte_budget
  val old_comparisons= !Codec.comparison_budget
  val old_scan= !Codec.scan_budget
  val bytes=ref 123 and comparisons=ref 45
  val scan=Codec.new_scan 1024
  val _ = Codec.byte_budget := SOME bytes
  val _ = Codec.comparison_budget := SOME comparisons
  val _ = Codec.scan_budget := SOME scan
  val meter as V.Meter {work,...}=V.new_meter ()
  val Codec.Work {index,expansion,...}= !work
  val outcome=Exn.capture (fn () => let
    val memo=Codec.new_atom_hash_memo meter (atoms ())
    val first= #hash memo 0
    val second= #hash memo 0
    val _ = #close memo ()
  in first=second andalso !bytes=123 andalso !comparisons=45 andalso
    Codec.scan_used ()=0 andalso !index=0 andalso !expansion=0 end) ()
  val _ = Codec.byte_budget := old_bytes
  val _ = Codec.comparison_budget := old_comparisons
  val _ = Codec.scan_budget := old_scan
in Exn.release outcome end
end
fun test_atom_hash_hits () = AtomHashFixture.hits ()
fun test_atom_hash_capacity () = AtomHashFixture.capacity ()
fun test_atom_hash_eviction () = AtomHashFixture.eviction ()
fun test_atom_hash_interrupt () = AtomHashFixture.interrupted ()
fun test_atom_hash_debits () = AtomHashFixture.debits ()
fun test_atom_hash_mode disabled action = let
  val previous= !test_disable_atom_hash
  val _ = test_disable_atom_hash := disabled
  val _ = test_feature_hash_calls := 0
  val outcome=Exn.capture action ()
  val count= !test_feature_hash_calls
  val _ = test_disable_atom_hash := previous
in (Exn.release outcome,count) end
fun test_atom_hash_abort action = let
  val previous= !test_feature_hash_probe
  val _ = test_feature_hash_probe := (fn () => raise Interrupt)
  val stopped=Exn.capture action ()
  val _ = test_feature_hash_probe := previous
  val recovered=action ()
in ((case stopped of Exn.Exn Interrupt => true | _ => false),recovered) end

structure LengthFixture = struct
structure V = Codec.V2Syntax
fun vector xs = Vector.fromList xs
fun arena n : V.arena =
  {atoms=vector ["'a","thy","pair","triple","x","bool","C","\000\255"],
   descriptors=vector [],types=vector [V.Var 0,
     V.Oper(1,2,vector [0,0]),V.Oper(1,3,vector [1,0,1])],
   terms=V.owned_table(vector [V.Free(4,0),V.Bound(n,0),V.Const(5,6,1),
     V.Apply(0,2),V.Abs(2,3),V.Apply(4,1)]),
   goals=vector [{hypotheses=vector [0,3,0],conclusion=5},
     {hypotheses=vector [],conclusion=4}],bindings=vector [],
   documents=vector [],rows=vector []}
fun wide hypotheses : V.arena = let
  val repeated=Vector.tabulate(350000,fn _ => 0)
in {atoms=vector ["'a","thy","wide","x"],descriptors=vector [],
  types=if hypotheses then vector [V.Var 0] else
    vector [V.Var 0,V.Oper(1,2,repeated)],
  terms=V.owned_table(vector [V.Free(3,if hypotheses then 0 else 1)]),
  goals=vector [{hypotheses=if hypotheses then repeated else vector [],
    conclusion=0}],bindings=vector [],documents=vector [],rows=vector []} end
fun outcome (Exn.Res value) = "ok:" ^ value
  | outcome (Exn.Exn error) = General.exnMessage error
fun run_factory factory make limit budget stop evict mode =
  codec_guard 1000000 (fn () => let
    val before_context=Context.snapshot ()
    val before_serial=Context.mutation_serial ()
    val meter=V.new_meter ()
    val data=make meter
    val V.Meter {scratch,peak,work,output,...}=meter
    val _ = case budget of NONE => () | SOME n => let
      val Codec.Work {expansion,expansion_limit,...}= !work
    in work := Codec.Work {index=ref 0,expansion=expansion,
      index_limit=n,expansion_limit=expansion_limit} end
    val _ = V.test_length_output_limit := limit
    val view=factory meter data
    val _ = V.test_length_output_limit := NONE
    val optional=if evict then let
      val index=V.new_exact_index meter (fn (_:int) => 0w0) (op =)
        (fn i => i) (fn () => 2)
      val _ = #remember index 0
      val _ = #remember index 1
      val _ = V.reserve meter (V.scratch_limit- !scratch-2500)
    in SOME index end else NONE
    val events=ref ([] : (string * IntInf.int) list)
    val position=ref 0
    fun event value =
      (events := value:: !events; position := !position+1;
       if stop=SOME (!position) then raise Interrupt else ())
    fun action () = if mode=0 then
        Int.toString (#goal_size view 0)
      else if mode=2 then let
        fun one (i,_,rest) = let
          val expected= #goal_size view i
          val _= #validate_goal view i
          val text= #goal view i
          val cached= #goal view i
          val _= #validate_goal view i
        in (Int.toString expected ^ ":" ^ text ^ ":" ^ cached)::rest end
      in String.concat(Vector.foldri one [] (#goals data)) end
      else let
        val n= #goal_size view 0
        val cached= #goal_size view 0
        val text= #goal view 0
        val nodes= Codec.V2Syntax.materialized_nodes view true 0
        val _ = Codec.V2Syntax.release_nodes meter nodes
        val other= #goal_size view 1
        val text_again= #goal view 0
      in Int.toString n ^ ":" ^ Int.toString cached ^ ":" ^ text ^ ":" ^
        String.concatWith "," (map Int.toString nodes) ^ ":" ^
        Int.toString other ^ ":" ^ text_again end
    fun metrics () = let val Codec.Work {index,expansion,...}= !work
      val indexed=case optional of NONE => ~1 | SOME index => #indexed index ()
    in (!scratch,!peak,!index,!expansion,!output,indexed) end
    val _ = V.test_length_event := event
    val result=Exn.capture action ()
    val first_trace=rev (!events)
    val first_metrics=metrics ()
    val _ = events := []
    val _ = V.test_length_event := (fn value => events := value:: !events)
    val retry=case result of Exn.Exn error =>
        if Exn.is_interrupt error then SOME (outcome(Exn.capture action ()))
        else NONE
      | _ => NONE
    val retry_trace=rev (!events)
    val final_metrics=metrics ()
    val _ = V.test_length_event := (fn _ => ())
    val unchanged=PolyML.pointerEq(before_context,Context.snapshot ()) andalso
      before_serial=Context.mutation_serial ()
  in (outcome result,first_trace,first_metrics,retry,retry_trace,
      final_metrics,unchanged) end) ()
fun run original data limit budget stop evict mixed =
  run_factory (if original then V.test_original_materializer
    else V.materializer) (fn _=>data) limit budget stop evict
      (if mixed then 1 else 0)
fun pair data limit budget stop evict mixed =
  run true data limit budget stop evict mixed=
  run false data limit budget stop evict mixed
fun equivalent () = let
  val extremes=case Int.maxInt of NONE => [] | SOME n => [n]
  val cases=map arena ([0,1,9,10,99,100,999,1000] @ extremes)
  fun check data = codec_guard 1000000 (fn () => let
    val old=V.test_original_materializer (V.new_meter ()) data
    val current=V.materializer (V.new_meter ()) data
    fun goal i = let
      val expected= #goal old i
      val length= #goal_size current i
    in length=size expected andalso #goal current i=expected end
  in goal 0 andalso goal 1 end) ()
in List.all check cases andalso
  List.all (fn data => pair data NONE NONE NONE false false) cases end
fun trace () = pair (arena 100) NONE NONE NONE false true andalso
  pair (arena 100) NONE NONE NONE true false andalso
  let val (_,_,(_,_,_,_,_,indexed),_,_,_,current)=
    run false (arena 100) NONE NONE NONE true false
  in indexed=0 andalso current end
fun limits () = let
  val data=arena 100
  val outputs=List.all (fn n => pair data (SOME n) NONE NONE false false)
    [0,1,16,32,64,128,256,1024]
  val work=List.all (fn n => pair data NONE (SOME n) NONE false false)
    [0,1,4,9,24,64]
  fun guarded data = pair data NONE NONE NONE false false andalso
    let val (result,_,_,_,_,_,_)=
      run false data NONE NONE NONE false false
    in String.isSubstring "v2 scratch" result end
in outputs andalso work andalso guarded(wide false) andalso
  guarded(wide true) end
fun interrupts () = let
  val data=arena 100
  val (_,trace,_,_,_,_,_)=run true data NONE NONE NONE false true
  val count=length trace
  val _ = if count>20 then () else raise Fail "empty length event ledger"
  fun check i = pair data NONE NONE (SOME i) false true andalso
    let val (first,_,_,retry,_,_,current)=
      run false data NONE NONE (SOME i) false true
    in String.isSubstring "Interrupt" first andalso
      (case retry of SOME value => String.isPrefix "ok:" value
        | NONE => false) andalso current end
in List.all check (List.tabulate(count,fn i => i+1)) end
fun planner_run prior make limit budget stop evict =
  run_factory (if prior then V.test_planned_materializer
    else V.materializer) make limit budget stop evict 2
fun planner_pair make limit budget stop evict =
  planner_run true make limit budget stop evict =
  planner_run false make limit budget stop evict
fun parsed wire meter = V.parse meter
  {owner=wire,start=0,len=size wire}
fun planner_trace wire = let
  val cases=map arena [0,1,9,10,99,100,999,1000]
  val owned=List.all(fn data=>planner_pair (fn _=>data)
    NONE NONE NONE false) cases
in owned andalso planner_pair (parsed wire) NONE NONE NONE false end
fun planner_limits () = let
  val make=fn _=>arena 100
  val outputs=List.all(fn n=>planner_pair make (SOME n) NONE NONE false)
    [0,1,16,32,64,128,256,1024]
  val work=List.all(fn n=>planner_pair make NONE (SOME n) NONE false)
    [0,1,4,9,24,64,128,256]
  val denied=List.all(fn data=>planner_pair (fn _=>data)
    NONE NONE NONE false) [wide false,wide true]
in outputs andalso work andalso denied andalso
  planner_pair make NONE NONE NONE true end
fun planner_interrupts wire = let
  val make=parsed wire
  val (_,events,_,_,_,_,_)=planner_run true make NONE NONE NONE false
  val kinds=Lib.mk_set(map #1 events)
  fun positions kind=let
    val all=List.mapPartial(fn(i,(name,_))=>if name=kind then SOME(i+1)
      else NONE) (ListPair.zip(List.tabulate(length events,I),events))
  in [hd all,List.nth(all,length all div 2),List.last all] end
  val cuts=Lib.mk_set(List.concat(map positions kinds))
  fun one at=planner_pair make NONE NONE (SOME at) false andalso
    let val (first,_,_,retry,_,_,current)=
      planner_run false make NONE NONE (SOME at) false
    in String.isSubstring "Interrupt" first andalso current andalso
      (case retry of SOME text=>String.isPrefix "ok:" text | NONE=>false)
    end
in length cuts>=10 andalso List.all one cuts end
(* Compare every observable field with the frozen current implementation,
   not a reimplementation of the new membership/formatting skeleton. *)
fun ecb_run make limit budget stop evict mode =
  run_factory V.test_ecb_materializer make limit budget stop evict mode
fun ecb_pair make limit budget stop evict mode =
  ecb_run make limit budget stop evict mode =
  run_factory V.materializer make limit budget stop evict mode
fun ecb_trace wire = let
  val extremes=case Int.maxInt of NONE=>[] | SOME n=>[n]
  val cases=map arena
    ([~1,0,1,9,10,99,100,999,1000,4095,4096,4097,9999,10000] @ extremes)
  fun one make=List.all(fn mode=>ecb_pair make NONE NONE NONE false mode)
    [0,2]
in List.all(fn data=>one(fn _=>data)) cases andalso one(parsed wire) end
fun ecb_limits () = let
  val make=fn _=>arena 4097
  fun one mode=List.all(fn n=>ecb_pair make (SOME n) NONE NONE false mode)
      [0,1,16,32,64,128,256,1024] andalso
    List.all(fn n=>ecb_pair make NONE (SOME n) NONE false mode)
      [0,1,4,9,24,64,128,256] andalso
    List.all(fn data=>ecb_pair(fn _=>data) NONE NONE NONE false mode)
      [wide false,wide true] andalso
    ecb_pair make NONE NONE NONE true mode
in List.all one [0,2] end
fun ecb_interrupts wire = let
  val make=parsed wire
  fun one mode=let
    val (_,events,_,_,_,_,_)=ecb_run make NONE NONE NONE false mode
    val kinds=Lib.mk_set(map #1 events)
    fun positions kind=let
      val all=List.mapPartial(fn(i,(name,_))=>if name=kind then SOME(i+1)
        else NONE) (ListPair.zip(List.tabulate(length events,I),events))
    in [hd all,List.nth(all,length all div 2),List.last all] end
    val cuts=Lib.mk_set(List.concat(map positions kinds))
    fun cut at=ecb_pair make NONE NONE (SOME at) false mode andalso
      let val (first,_,_,retry,_,_,current)=
        run_factory V.materializer make NONE NONE (SOME at) false mode
      in String.isSubstring "Interrupt" first andalso current andalso
        (case retry of SOME text=>String.isPrefix "ok:" text | NONE=>false)
      end
  in length cuts>=10 andalso List.all cut cuts end
in List.all one [0,2] end
fun planner_prefixes () = let
  fun data n = let
    val {descriptors,types,terms,goals,bindings,documents,rows,...}=arena 100
    val atom=String.implode(List.tabulate(n,fn i=>
      if i mod 7=0 then #"\000" else if i mod 11=0 then #"\255" else #"x"))
  in {atoms=vector[atom,"thy","pair","triple","x","bool","C",""],
      descriptors=descriptors,types=types,terms=terms,goals=goals,
      bindings=bindings,documents=documents,rows=rows}:V.arena end
in List.all(fn n=>planner_pair (fn _=>data n) NONE NONE NONE false)
  [0,1,9,10,99,100,248,254,255,256,257,999,8193] end

end
fun test_length_equivalence () = LengthFixture.equivalent ()
fun test_length_trace () = LengthFixture.trace ()
fun test_length_limits () = LengthFixture.limits ()
fun test_length_interrupts () = LengthFixture.interrupts ()


fun test_planner_trace wire = LengthFixture.planner_trace wire
fun test_planner_limits () = LengthFixture.planner_limits ()
fun test_planner_interrupts wire = LengthFixture.planner_interrupts wire
fun test_planner_prefixes () = LengthFixture.planner_prefixes ()
fun test_ecb_planner_trace wire = LengthFixture.ecb_trace wire
fun test_ecb_planner_limits () = LengthFixture.ecb_limits ()
fun test_ecb_planner_interrupts wire = LengthFixture.ecb_interrupts wire

structure RenderFixture = struct
structure V = Codec.V2Syntax
val long_atom=String.concat(List.tabulate(8193,fn _ => "x"))
fun arena n : V.arena = let
  val {atoms,descriptors,types,terms,goals,bindings,documents,rows}=
    LengthFixture.arena n
  val atoms=Vector.mapi (fn (i,text) =>
    if i=0 then "" else if i=1 then long_atom
    else if i=4 then "\000\255:9" else text) atoms
in {atoms=atoms,descriptors=descriptors,types=types,terms=terms,goals=goals,
  bindings=bindings,documents=documents,rows=rows} end
fun framing () = codec_guard 1000000 (fn () => let
  val previous= !V.test_render_copy_probe
  val copies=ref ([] : int list)
  fun check n = let
    val data=arena n
    val old=V.test_original_materializer (V.new_meter ()) data
    val current=V.materializer (V.new_meter ()) data
    val expected= #goal old 0
    val other= #goal old 1
    val _ = V.test_render_copy_probe := (fn (phase,text) =>
      if phase="after" then copies := size text:: !copies else ())
    val actual= #goal current 0
    val actual_other= #goal current 1
  in actual=expected andalso actual_other=other andalso
    #goal_size current 0=size actual andalso
    #goal_size current 1=size actual_other end
  val extremes=case Int.maxInt of SOME maximum => [maximum] | NONE => []
  val outcome=Exn.capture (fn () => List.all check
    ([0,9,10,99,100,999,1000] @ extremes)) ()
  val _ = V.test_render_copy_probe := previous
in Exn.release outcome andalso List.exists (fn n => n=8193) (!copies)
  andalso List.exists (fn n => n=0) (!copies) end) ()
fun bounds () = codec_guard 1000000 (fn () => let
  val data=arena 100
  val old=V.test_original_materializer (V.new_meter ()) data
  val expected= #goal old 0
  fun check capacity reason = let
    val current=V.materializer (V.new_meter ()) data
    val previous= !V.test_render_capacity
    val _ = V.test_render_capacity := SOME capacity
    val outcome=Exn.capture (#goal current) 0
    val _ = V.test_render_capacity := previous
    val rejected=case outcome of
        Exn.Exn (CodecFailure (Internal actual)) => actual=reason
      | Exn.Exn Interrupt => raise Interrupt | _ => false
  in rejected andalso #goal current 0=expected end
in check 1 "v2 goal write bounds" andalso
  check (size expected+1) "v2 goal total size" end) ()
fun interrupted () = codec_guard 1000000 (fn () => let
  val data=arena 100
  val old=V.test_original_materializer (V.new_meter ()) data
  val expected= #goal old 0
  val current=V.materializer (V.new_meter ()) data
  val previous= !V.test_render_copy_probe
  val copied=ref false
  val _ = V.test_render_copy_probe := (fn (phase,text) =>
    if phase="after" andalso size text=8193 then
      (copied := true; raise Interrupt) else ())
  val stopped=Exn.capture (#goal current) 0
  val _ = V.test_render_copy_probe := previous
  val recovered= #goal current 0
  val _ = V.test_render_copy_probe :=
    (fn _ => raise Fail "cached goal copied again")
  val cached=Exn.capture (#goal current) 0
  val _ = V.test_render_copy_probe := previous
in !copied andalso
  (case stopped of Exn.Exn Interrupt => true | _ => false) andalso
  recovered=expected andalso Exn.release cached=expected end) ()
end
fun test_render_framing () = RenderFixture.framing ()
fun test_render_bounds () = RenderFixture.bounds ()
fun test_render_interrupt () = RenderFixture.interrupted ()


(* Exercise the exact private seam, without exposing a production flag. *)
fun test_lookup_mode plain action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_lookup_plain
      val saved_reads = !test_lookup_reads
      val _ = test_lookup_plain := plain
      val _ = test_lookup_reads := 0
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val reads = !test_lookup_reads
      val _ = test_lookup_plain := previous
      val _ = test_lookup_reads := saved_reads
    in (Exn.release result,reads) end)
fun test_lookup_add cached request prior =
  add_with_document_lookup
    (if cached then cached_document_lookup else document_lookup)
    register_premises update_counts
    (fn old => update_document_with_old
      (fn change => fn fs => fn df => foldl
        (fn (f,t) => adjust change f t) df fs) (old ()))
    (fn context => fn obs as Observation {premises,...} => let
      val reason = status context obs
    in (reason,if Option.isSome reason then []
       else effective context premises) end) request prior
fun test_lookup_limits payload documents action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val old_payload = !test_payload_limit
      val old_documents = !test_document_limit
      val _ = test_payload_limit := payload
      val _ = test_document_limit := documents
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val _ = test_payload_limit := old_payload
      val _ = test_document_limit := old_documents
    in Exn.release result end)
fun test_lookup_set_probe probe = test_lookup_probe := probe
fun test_lookup_order observation prior = let
  val events = ref []
  fun event value = events := value:: !events
  val old_probe = !test_lookup_probe
  val _ = test_lookup_probe := (fn () => event "lookup")
  fun register premises ids = let
    val result = register_premises premises ids
    val _ = event "register"
  in result end
  fun classify context (obs as Observation {premises,...}) = let
    val _ = event "classify"
    val reason = status context obs
  in (reason,if Option.isSome reason then []
     else effective context premises) end
  val result = Exn.capture (fn () => add_with_document_lookup
    cached_document_lookup register update_counts
    (fn old => update_document_with_old
      (fn change => fn fs => fn df => foldl
        (fn (f,t) => adjust change f t) df fs) (old ())) classify
    {epoch=epoch prior,observation=observation} prior) ()
  val _ = test_lookup_probe := old_probe
  val _ = Exn.release result
in rev (!events)=["register","lookup","classify"] end
fun test_lookup_failures () = let
  val fail = ref false
  val stop = ref false
  val comparisons = ref 0
  fun compare pair =
    (comparisons := !comparisons+1;
     if !stop then (stop := false; raise Interrupt) else ();
     if !fail then (fail := false; raise Fail "lookup compare") else ();
     String.compare pair)
  val document = {key="a",compatibility="c",schema="s",
    subject_fact=NONE,features=[1]}
  val documents = dadd "a" {document=document,active=0} (dempty compare)
  val cached = cached_document_lookup (documents,"a")
  val _ = comparisons := 0
  val _ = fail := true
  val first = not (#member cached ()) andalso !comparisons=1
  val retry = case #entry cached () of SOME d => #active d=0 | _ => false
  val hit = #member cached () andalso Option.isSome (#entry cached ())
    andalso !comparisons=2
  val missing = cached_document_lookup (documents,"b")
  val _ = comparisons := 0
  val miss = not (#member missing ()) andalso
    not (Option.isSome (#entry missing ())) andalso !comparisons=1
  val interrupted = cached_document_lookup (documents,"a")
  val _ = stop := true
  val irq = ((#member interrupted (); false) handle Interrupt => true)
  val recover = #member interrupted ()
  val original = document_lookup (documents,"a")
  val _ = fail := true
  val ordinary = not (#member original ()) andalso
    Option.isSome (#entry original ())
  val failed_entry = cached_document_lookup (documents,"a")
  val _ = fail := true
  val propagated = ((#entry failed_entry (); false)
    handle Fail "lookup compare" => true | _ => false)
  val entry_retry = Option.isSome (#entry failed_entry ())
in first andalso retry andalso hit andalso miss andalso irq andalso
   recover andalso ordinary andalso propagated andalso entry_retry end


fun test_world_guard ctx other mode = let
  fun altered environment generation = let
    val Context {namespace,namespace_generation,compatibility,schema,
      names,identities,background_oracles,...}=ctx
  in Context {environment=environment,generation=generation,
    namespace=namespace,namespace_generation=namespace_generation,
    compatibility=compatibility,schema=schema,names=names,
    identities=identities,background_oracles=background_oracles} end
  fun capture live namespace = V2World.capture {context=ctx,
    environment=Context.snapshot (),generation=Context.mutation_serial (),
    namespace=namespace,live=live}
  fun fresh live = valOf(capture live
    (hhAuthority.capture_namespace_fence ()))
  fun denied action = ((action (); false) handle
    CodecFailure (Unauthorized _) => true | _ => false)
  val world = fresh false
  fun check () = V2World.check world
in case mode of
    0 => let
      val owned=Codec.validation_context (Codec.SharedWorld world)
      val Context {compatibility=expected,...}=ctx
      val Context {compatibility=actual,...}=owned
      val Context {compatibility=foreign,...}=other
      val _=hhAuthority.fixture_reset_checks ()
    in check (); actual=expected andalso actual<>foreign andalso
       hhAuthority.fixture_checks ()=1 end
  | 1 => let val prior=Context.snapshot ()
         in Context.restore prior; denied check end
  | 2 => let
      val _=hhAuthority.fixture_dirty true
      val result=denied check
      val _=hhAuthority.fixture_dirty false
    in result end
  | 3 => let
      val (_,value)=hd(#allVal PolyML.globalNameSpace ())
      val _=hhAuthority.fixture_enter ("world_fence_write",value)
    in denied check end
  | 4 => let
      val _=hhAuthority.fixture_begin ()
      val pending=hhAuthority.capture_namespace_fence ()
      val rejected=denied(fn () => ignore(capture false pending))
      val old_rejected=denied check
      val _=hhAuthority.fixture_commit ()
      val committed=valOf(capture false pending)
      val _=V2World.check committed
      val _=check ()
    in rejected andalso old_rejected end
  | 5 => let
      val _=Context.restore(Context.snapshot ())
      val ordinary=Option.isSome(capture false
        (hhAuthority.capture_namespace_fence ()))
      val authority=denied(fn () => ignore(capture true
        (hhAuthority.capture_namespace_fence ())))
    in ordinary andalso authority end
  | 6 => let
      val _=hhAuthority.fixture_available false
      val absent=capture false (hhAuthority.capture_namespace_fence ())
      val _=hhAuthority.fixture_available true
    in not(Option.isSome absent) andalso Option.isSome(capture false
       (hhAuthority.capture_namespace_fence ())) end
  | 7 => let
      val _=hhAuthority.fixture_check_probe (fn () => raise Interrupt)
      val result=((check (); false) handle Interrupt => true | _ => false)
      val _=hhAuthority.fixture_check_probe (fn () => ())
    in result end
  | 8 => let
      val original=Context.snapshot ()
      val _=Theory.new_constant ("world_invariant_private",
        type_of(concl(DB.fetch "bool" "TRUTH")))
      val foreign=Context.snapshot ()
      val _=Context.restore original
      val wrong=altered foreign (Context.mutation_serial ())
      val valid=valOf(V2World.capture {
        context=altered (Context.snapshot ()) (Context.mutation_serial ()),
        environment=Context.snapshot (),generation=Context.mutation_serial (),
        namespace=hhAuthority.capture_namespace_fence (),live=true})
      val _=V2World.check valid
      val _=hhAuthority.fixture_reset_checks ()
      val absent=V2World.capture {context=wrong,environment=Context.snapshot (),
        generation=Context.mutation_serial (),namespace=NONE,live=true}
      val result=Exn.capture (fn()=>V2World.capture {context=wrong,
        environment=Context.snapshot (),generation=Context.mutation_serial (),
        namespace=hhAuthority.capture_namespace_fence (),live=false}) ()
    in not(Option.isSome absent) andalso hhAuthority.fixture_checks ()=0
      andalso (case result of
        Exn.Exn(CodecFailure(Unauthorized "stale v2 capture"))=>true
      | _=>false) end
  | 9 => let
      val environment=Context.snapshot ()
      val generation=Context.mutation_serial ()
      val wrong=altered environment (generation+1)
      fun make live=V2World.capture {context=wrong,environment=environment,
        generation=generation,namespace=hhAuthority.capture_namespace_fence (),
        live=live}
      val ordinary=valOf(make false)
      val _=V2World.check ordinary
      val exact=PolyML.pointerEq(V2World.context ordinary,wrong)
      val result=Exn.capture make true
    in exact andalso (case result of
        Exn.Exn(CodecFailure(Unauthorized "stale v2 capture"))=>true
      | _=>false) end
  | 10 => let
      val snapshot=Context.snapshot ()
      val serial=Context.mutation_serial ()
      val _=hhAuthority.fixture_reset_checks ()
      val _=hhAuthority.fixture_check_probe (fn()=>Context.restore snapshot)
      val result=Exn.capture check ()
      val _=hhAuthority.fixture_check_probe (fn()=>())
    in Context.snapshot_key snapshot=
         Context.snapshot_key(Context.snapshot ()) andalso
       Context.mutation_serial ()>serial andalso
       hhAuthority.fixture_checks ()=1 andalso
       (case result of
         Exn.Exn(CodecFailure(Unauthorized "stale v2 capture"))=>true
       | _=>false) end
  | _ => false
end

fun test_world_certificates ctx wire = codec_guard Codec.limit (fn () => let
  fun prepare () = let
    val meter=Codec.V2Syntax.new_meter ()
    val arena=Codec.V2Syntax.parse meter {owner=wire,start=0,len=size wire}
  in Codec.V2Syntax.prepare meter arena end
  val world=valOf(V2World.capture {context=ctx,
    environment=Context.snapshot (),generation=Context.mutation_serial (),
    namespace=hhAuthority.capture_namespace_fence (),live=false})
  val generic_prepared=prepare ()
  val callbacks=ref 0
  fun callback () = (callbacks:= !callbacks+1; V2World.check world)
  val _=hhAuthority.fixture_reset_checks ()
  val generic=Codec.new_v2_certificates callback ctx generic_prepared
  val generic_checks=hhAuthority.fixture_checks ()
  val callback_count= !callbacks
  val _= #close generic ()
  val shared_prepared=prepare ()
  val _=hhAuthority.fixture_reset_checks ()
  val shared=Codec.new_v2_certificates_source
    (Codec.SharedWorld world) shared_prepared
  val shared_checks=hhAuthority.fixture_checks ()
  val _= #close shared ()
  val _=hhAuthority.fixture_available false
  val absent=V2World.capture {context=ctx,
    environment=Context.snapshot (),generation=Context.mutation_serial (),
    namespace=hhAuthority.capture_namespace_fence (),live=false}
  val _=hhAuthority.fixture_available true
  val fallback=Codec.new_v2_certificates (fn () => ()) ctx (prepare ())
  val _= #test_activate fallback 0
  val later_capture=not(Option.isSome absent) andalso
    #test_cached fallback 0
  val _= #close fallback ()
  val weak_prepared=prepare ()
  val weak=Codec.new_v2_certificates (fn () => ()) ctx weak_prepared
  val _=Context.restore(Context.snapshot ())
  val weak_reject=((#current weak (); false) handle
    CodecFailure (Unauthorized _) => true | _ => false)
  val _= #close weak ()
  val stopped=Exn.capture (fn () => Codec.new_v2_certificates
    (fn () => raise Interrupt) ctx (prepare ())) ()
  val interrupted=case stopped of Exn.Exn Interrupt => true | _ => false
in generic_checks=3*shared_checks andalso shared_checks>0 andalso
   callback_count=2*shared_checks andalso later_capture andalso
   weak_reject andalso interrupted
end) ()

structure SymbolAdmissionFixture = struct
structure V = Codec.V2Syntax
fun scratch (V.Meter {scratch,...}) = !scratch
fun costs (V.Meter {work,...}) = let
  val Codec.Work {index,expansion,...}= !work
in (!index,!expansion) end
fun with_scope ctx wire action = codec_guard Codec.limit (fn () => let
  val meter=V.new_meter ()
  val arena=V.parse meter {owner=wire,start=0,len=size wire}
  val prepared=V.prepare meter arena
  fun current () = if current_context ctx then () else
    raise CodecFailure (Unauthorized "symbol fixture context changed")
  val proof=Codec.new_v2_certificates current ctx prepared
  val outcome=Exn.capture (fn () => action(meter,proof)) ()
  val _ = #close proof ()
in Exn.release outcome end) ()
fun capacity ctx wire = let
  fun run free ordinary = with_scope ctx wire (fn (meter,proof) => let
    val base= #test_charge proof ()
    val expected=8* #test_count proof+64
    val _ = if base=expected andalso #test_count proof=2 then ()
      else raise Fail "symbol capacity control"
    val _ = V.reserve meter (V.scratch_limit-scratch meter-free)
    val _ = test_symbol_activations := 0
    val activate=if ordinary then #test_uncached proof
      else #test_activate proof
    val _ = activate 0
    val first= #test_charge proof ()
    val _ = activate 0
    val count= !test_symbol_activations
    val state=(#test_cached proof 0,#test_cached proof 1)
    val debit=costs meter
  in (base,first,count,state,debit) end)
  val missed=run 63 false
  val ordinary=run 63 true
  val (base,charged,calls,state,_)=run 64 false
in missed=ordinary andalso
  (case missed of (n,m,2,(false,false),_) => n=m | _ => false) andalso
  charged=base+64 andalso calls=1 andalso state=(true,false) end
fun eviction ctx wire = with_scope ctx wire (fn (meter,proof) => let
  val base= #test_total_charge proof ()
  val initial_scratch=scratch meter
  val previous= !test_symbol_probe
  val forced=ref false
  val _ = test_symbol_probe := (fn phase => if phase<>"fee" then () else let
    val amount=V.scratch_limit-scratch meter+1
    val _ = V.reserve meter amount
    val _ = V.release meter amount
    val _ = if #test_charge proof ()=0 andalso
      #test_generation proof ()=1 then ()
      else raise Fail "symbol fee eviction did not clear"
  in forced := true end)
  val outcome=Exn.capture (#test_activate proof) 0
  val _ = test_symbol_probe := previous
  val _ = Exn.release outcome
  val _ = #test_activate proof 0
in !forced andalso not (#test_cached proof 0) andalso
  #test_charge proof ()=0 andalso scratch meter=initial_scratch-base end)
fun rollback ctx wire = let
  fun run interrupt = with_scope ctx wire (fn (_,proof) => let
    val base= #test_charge proof ()
    val previous= !test_symbol_probe
    val _ = test_symbol_probe := (fn phase => if phase<>"fee" then () else
      if interrupt then raise Interrupt else raise Fail "symbol fee probe")
    val outcome=Exn.capture (#test_activate proof) 0
    val _ = test_symbol_probe := previous
    val expected=case outcome of Exn.Exn Interrupt => interrupt
      | Exn.Exn (Fail "symbol fee probe") => not interrupt | _ => false
    val clean= #test_charge proof ()=base andalso
      not (#test_cached proof 0) andalso #test_generation proof ()=0
    val _ = #test_activate proof 0
  in expected andalso clean andalso #test_cached proof 0 andalso
    #test_charge proof ()=base+64 end)
in run false andalso run true end
fun asynchronous ctx wire = with_scope ctx wire (fn (_,proof) => let
  val base= #test_charge proof ()
  val previous= !test_symbol_probe
  val requested=ref false
  val _ = test_symbol_activations := 0
  val _ = test_symbol_probe := (fn phase => if phase<>"fee" then () else
    (requested := true; Thread.interrupt (Thread.self ())))
  val outcome=Thread_Attributes.with_attributes
    Thread_Attributes.public_interrupts (fn _ =>
      Exn.capture (#test_activate proof) 0)
  val _ = test_symbol_probe := previous
  val published= #test_cached proof 0 andalso
    #test_charge proof ()=base+64
  val _ = #test_activate proof 0
in !requested andalso published andalso !test_symbol_activations=1 andalso
  (case outcome of Exn.Exn Interrupt => true | _ => false) end)
fun fence ctx wire = with_scope ctx wire (fn (_,proof) => let
  val base= #test_charge proof ()
  val previous= !test_symbol_probe
  val reached=ref false
  val _ = test_symbol_probe := (fn phase => if phase<>"built" then () else
    (reached := true; Context.restore (Context.snapshot ())))
  val outcome=Exn.capture (#test_activate proof) 0
  val _ = test_symbol_probe := previous
in !reached andalso not (#test_cached proof 0) andalso
  #test_charge proof ()=base andalso
  (case outcome of Exn.Exn (CodecFailure (Unauthorized _)) => true
    | Exn.Exn Interrupt => raise Interrupt | _ => false) end)
end
fun test_symbol_capacity ctx wire = SymbolAdmissionFixture.capacity ctx wire
fun test_symbol_eviction ctx wire = SymbolAdmissionFixture.eviction ctx wire
fun test_symbol_rollback ctx wire = SymbolAdmissionFixture.rollback ctx wire
fun test_symbol_async ctx wire = SymbolAdmissionFixture.asynchronous ctx wire
fun test_symbol_fence ctx wire = SymbolAdmissionFixture.fence ctx wire
fun test_symbol_mode disabled action = let
  val previous= !test_symbol_no_fill
  val _ = test_symbol_no_fill := disabled
  val _ = test_symbol_activations := 0
  val outcome=Exn.capture action ()
  val count= !test_symbol_activations
  val _ = test_symbol_no_fill := previous
in (Exn.release outcome,count) end


structure TypedRefsFixture = struct
open Codec
fun outcome (Exn.Res ()) = "ok"
  | outcome (Exn.Exn Interrupt) = "interrupt"
  | outcome (Exn.Exn (Fail why)) = "fail:" ^ why
  | outcome (Exn.Exn (CodecFailure (Resource why))) = "resource:" ^ why
  | outcome (Exn.Exn (CodecFailure (Internal why))) = "internal:" ^ why
  | outcome (Exn.Exn error) = "other:" ^ General.exnMessage error
fun run numeric kind budget stop = codec_guard 1000000 (fn () => let
  val before_context = Context.snapshot ()
  val serial = Context.mutation_serial ()
  val Work {index,expansion,...} = new_work 1000000
  val maximum = case budget of NONE => 4000000 | SOME n => n
  val fuel = Work {index=index,expansion=expansion,
    index_limit=8000000,expansion_limit=maximum}
  val owner = ref ()
  val expected = if kind=7 then NONE else SOME owner
  val graph = new_recipe_graph NONE (ref (dempty codec_string_compare))
    fuel [] true false (if kind=0 orelse kind=9 then 11 else 12)
    (fn _ => ()) (RetainCanonical expected)
  fun number n = if numeric then Index n else Text (Int.toString n)
  fun op_type a b = [Text "t",Text "min",Text "fun",number a,number b]
  val definitions =
    [[Text "v",Text "'a"],[Text "t",Text "min",Text "bool"],
     op_type 0 1,op_type 0 2,
     [Text "C",Text "min",Text "=",number 3],
     [Text "B",number 0,number 0],[Text "L",number 0,number 5],
     [Text "F",Text "x",number 0],[Text "A",number 6,number 7],
     [Text "A",number 4,number 8],[Text "A",number 9,number 7]]
  val events = ref ([] : (string * int) list)
  val position = ref 0
  val old_event = !test_refs_event
  val old_native = !test_native_probe
  fun event value =
    (events := value:: !events; position := !position+1;
     if stop=SOME (!position) then raise Interrupt else ())
  val _ = test_refs_event := event
  val _ = test_native_probe := (fn name => event ("native:" ^ name,0))
  fun define (i,parts) = ignore (#verified graph
    (CheckedDefinition(owner,i,parts)))
  fun action () = let
    val _ = foldl (fn (parts,i) => (define(i,parts); i+1)) 0 definitions
    val _ = if kind=1 then define (11,[Text "F",Text "bad",number 11])
      else if kind=2 then define (11,[Text "F",Text "bad",number 12])
      else if kind=3 then define (11,[Text "F",Text "bad",number 7])
      else if kind=4 then define (11,[Text "B",number (~1),number 1])
      else if kind=5 then define (11,[Text "A",number 10,number 7])
      else if kind=6 then ignore (#verified graph
        (CheckedDefinition(ref (),11,[Text "v",Text "'b"])))
      else if kind=8 then
        (define (11,[Text "B",number 0,number 1]);
         #scope graph ([],number 11))
      else if kind=9 then #ordered graph [number 10,number 10]
      else ()
    val _ = #scope graph ([],number 10)
    val _ = #ordered graph []
    val _ = #canonical graph ([],number 10)
    val _ = List.app (#activate graph) [0,1,2,3,4]
  in () end
  val result = Exn.capture action ()
  val _ = test_refs_event := old_event
  val _ = test_native_probe := old_native
  val bytes = case !byte_budget of NONE => ~1 | SOME n => !n
  val metrics = (!index,!expansion,scan_used (),bytes)
  val unchanged = PolyML.pointerEq(before_context,Context.snapshot ()) andalso
    serial=Context.mutation_serial ()
in (outcome result,rev (!events),metrics,unchanged) end) ()
fun pair kind budget stop =
  run false kind budget stop = run true kind budget stop
fun equivalent () = pair 0 NONE NONE andalso
  let val (result,events,_,fresh) = run true 0 NONE NONE
  in result="ok" andalso length events>20 andalso fresh end andalso
  List.all (fn n => pair 0 (SOME n) NONE) [0,1,4,15,31,63,100]
fun ownership_and_wire () = codec_guard 1000000 (fn () => let
  val owner = ref ()
  val graph = new_recipe_graph NONE (ref (dempty codec_string_compare))
    (new_work 1000000) [] false false 2 (fn _ => ())
    (RetainCanonical (SOME owner))
  val _ = #define graph (["v","'a"],17,0)
  val duplicate = outcome (Exn.capture (fn () =>
    ignore (#define graph (["v","'a"],17,1))) ())
  val _ = #verified graph
    (CheckedDefinition(owner,1,[Text "v",Text "'a"]))
  val bad_text = new_recipe_graph NONE
    (ref (dempty codec_string_compare)) (new_work 1000000)
    [] false false 2 (fn _ => ()) (RetainCanonical NONE)
  val _ = #define bad_text (["v","'a"],0,0)
  val malformed = outcome (Exn.capture (fn () =>
    ignore (#define bad_text (["F","x","00"],0,1))) ())
  val wire_graph = new_recipe_graph NONE
    (ref (dempty codec_string_compare)) (new_work 1000000)
    [] false false 1 (fn _ => ()) (RetainCanonical NONE)
  val _ = #define wire_graph (["t","min","bool"],23,0)
  val prior = case !byte_budget of SOME n => !n | NONE => ~1
  val _ = #canonical wire_graph ([],Text "0")
  val after = case !byte_budget of SOME n => !n | NONE => ~1
in duplicate="fail:duplicate recipe" andalso malformed="fail:integer"
   andalso after-prior=23 end) ()
fun errors () = let
  val expected = [(1,"fail:forward"),(2,"fail:node index"),
    (3,"fail:type sort"),(4,"fail:integer"),
    (5,"fail:application function"),
    (6,"internal:recipe certificate scope"),
    (7,"internal:unexpected recipe certificate"),
    (8,"fail:unbound or mistyped"),
    (9,"fail:noncanonical hypothesis order")]
  fun check (kind,message) = pair kind NONE NONE andalso
    let val (actual,_,_,fresh) = run true kind NONE NONE
    in actual=message andalso fresh end
in List.all check expected andalso ownership_and_wire () end
fun interrupts () = let
  val (good,events,_,_) = run false 0 NONE NONE
  val count = length events
  fun check position = pair 0 NONE (SOME position) andalso
    let val (result,_,_,fresh) = run true 0 NONE (SOME position)
    in result="interrupt" andalso fresh andalso pair 0 NONE NONE end
in good="ok" andalso count>20 andalso
   List.all check (List.tabulate(count,fn i => i+1)) end
fun prechecked_layout () = let
  fun run omitted maximum = codec_guard 1000000 (fn () => let
    val environment=Context.snapshot ()
    val serial=Context.mutation_serial ()
    val owner=ref ()
    val Work {index,expansion,...}=new_work 1000000
    val fuel=Work {index=index,expansion=expansion,
      index_limit=8000000,expansion_limit=maximum}
    val mode=if omitted then PrecheckedLayout owner
      else RetainCanonical (SOME owner)
    val graph=new_recipe_graph NONE (ref(dempty codec_string_compare))
      fuel [] false false 2 (fn _=>()) mode
    val events=ref ([]:(string * int) list)
    val previous= !test_refs_event
    val _=test_refs_event := (fn event=>events:=event:: !events)
    fun define scope i parts=ignore(#verified graph
      (CheckedDefinition(scope,i,parts)))
    val wrong=outcome(Exn.capture(fn()=>define (ref()) 0
      [Text "t",Text "min",Text "bool"])())
    val result=Exn.capture(fn()=>
      (define owner 0 [Text "t",Text "min",Text "bool"];
       define owner 1 [Text "F",Text "p",Index 0];
       #scope graph ([],Index 1); #ordered graph []))()
    fun metrics ()=(!index,!expansion,scan_used (),
      case !byte_budget of NONE=> ~1 | SOME used=> !used)
    val semantic=(outcome result,rev(!events),metrics(),wrong)
    val prior_metrics=metrics()
    val calls=length(!events)
    (* Invalid roots must not be inspected in the omitted mode. *)
    val canonical=outcome(Exn.capture(fn()=> #canonical graph
      ([],Index(if omitted then ~1 else 1)))())
    val untouched=not omitted orelse
      (prior_metrics=metrics() andalso calls=length(!events))
    val _=test_refs_event := previous
    val fresh=PolyML.pointerEq(environment,Context.snapshot()) andalso
      serial=Context.mutation_serial()
  in (semantic,canonical,untouched andalso fresh) end)()
  fun equal budget=let
    val (kept,_,fresh1)=run false budget
    val (omitted,_,fresh2)=run true budget
  in kept=omitted andalso fresh1 andalso fresh2 end
  val ((good,_,_,wrong),canonical,fresh)=run false 1000
  val (_,rejected,untouched)=run true 1000
in List.all equal [0,1,2,4,1000] andalso good="ok" andalso
  wrong="internal:recipe certificate scope" andalso canonical="ok" andalso
  rejected="internal:canonical replay of prechecked layout" andalso
  fresh andalso untouched end
end
fun test_refs_equivalence () = TypedRefsFixture.equivalent ()
fun test_prechecked_layout () = TypedRefsFixture.prechecked_layout ()
fun test_refs_errors () = TypedRefsFixture.errors ()
fun test_refs_interrupts () = TypedRefsFixture.interrupts ()
fun test_width_boundaries () = let
  val maximum = case Int.maxInt of SOME n => n | NONE => 1000000000
  fun powers n = n :: (if n<=maximum div 10 then powers(n*10) else [])
  fun around n = [n-1,n] @ (if n<maximum then [n+1] else [])
  val positive = List.concat (map around (powers 1))
  val values = 0 :: positive @ map (fn n => ~n) positive @
    (case Int.minInt of NONE => [] | SOME n => [n]) @
    (case Int.maxInt of NONE => [] | SOME n => [n])
in List.all (fn n => decimal_width n=size(Int.toString n)) values end
fun test_refs_mode text action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !Codec.test_refs_text
      val formats = !Codec.test_refs_formats
      val _ = Codec.test_refs_text := text
      val _ = Codec.test_refs_formats := 0
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val actual = !Codec.test_refs_formats
      val _ = Codec.test_refs_text := previous
      val _ = Codec.test_refs_formats := formats
    in (Exn.release result,actual) end)

structure NumericCounterFixture = struct
open Codec
structure V=V2Syntax
fun scratch (V.Meter {scratch,...}) = !scratch
fun peak (V.Meter {peak,...}) = !peak
fun width counter = case !counter of NumericBuckets {buckets,...} =>
  Array.length buckets | _ => 0
fun equal_counts values = let
  val expected=foldl (fn (f,table) => dadd f
    (1+(case Redblackmap.peek(table,f) of NONE => 0 | SOME n => n)) table)
    (dempty Int.compare) values
  val meter=V.new_meter ()
  val counter=new_numeric_counter ()
  val initial=scratch meter
  val _=List.app (increment_numeric_counter (SOME meter) counter) values
  val grown=width counter>0
  val result=ordered_numeric_counter counter
  val _=close_numeric_counter (SOME meter) counter
in grown andalso result=dlist expected andalso scratch meter=initial end
fun collisions () = let
  val colliding=List.tabulate(257,fn i => i*65537)
  val extremes=List.mapPartial (fn x => x) [Int.minInt,Int.maxInt]
  val values=colliding @ [~1,0,1] @ extremes
in List.all (fn f => counter_position 128 f=0) colliding andalso
  equal_counts (values @ rev values) end
fun capacity () = let
  val meter=V.new_meter ()
  val counter=new_numeric_counter ()
  val initial=scratch meter
  val blocked=V.scratch_limit-7000
  val _=V.reserve meter blocked
  val values=List.tabulate(128,fn i => i-64)
  val _=List.app (increment_numeric_counter (SOME meter) counter) values
  val stayed=width counter=2
  val charge=scratch meter-blocked-initial
  val _=V.release meter blocked
  val _=increment_numeric_counter (SOME meter) counter 128
  val latched=width counter=2 andalso scratch meter=charge
  val other=new_numeric_counter ()
  val _=List.app (increment_numeric_counter (SOME meter) other) values
  val grew=width other>2
  val _=close_numeric_counter (SOME meter) other
  val expected=map (fn f => (f,1)) (values @ [128])
  val result=ordered_numeric_counter counter
  val _=close_numeric_counter (SOME meter) counter
  val _=V.reserve meter V.scratch_limit
  val fallback=new_numeric_counter ()
  val _=List.app (increment_numeric_counter (SOME meter) fallback) values
  val no_array=width fallback=0 andalso
    ordered_numeric_counter fallback=map (fn f => (f,1)) values
  val _=close_numeric_counter (SOME meter) fallback
  val _=V.release meter V.scratch_limit
in stayed andalso latched andalso grew andalso result=expected andalso
  no_array andalso
  scratch meter=initial andalso peak meter<=V.scratch_limit end
fun interruption () = let
  fun run async = let
    val meter=V.new_meter ()
    val counter=new_numeric_counter ()
    val _=List.app (increment_numeric_counter (SOME meter) counter) [0,1,2]
    val previous= !test_counter_rebuild_probe
    val reached=ref false
    val _=test_counter_rebuild_probe := (fn () =>
      (reached := true; if async then Thread.interrupt(Thread.self ())
       else raise Interrupt))
    val outcome=Thread_Attributes.with_attributes
      Thread_Attributes.public_interrupts (fn _ =>
        Exn.capture (increment_numeric_counter (SOME meter) counter) 3)
    val _=test_counter_rebuild_probe := previous
    val clean=scratch meter=0 andalso width counter=0
    val _=increment_numeric_counter (SOME meter) counter 4
    val recovered=ordered_numeric_counter counter=
      map (fn f => (f,1)) [0,1,2,3,4]
    val _=close_numeric_counter (SOME meter) counter
  in !reached andalso clean andalso recovered andalso scratch meter=0
    andalso (case outcome of Exn.Exn Interrupt => true | _ => false) end
in run false andalso run true end
end
structure UniformCounterFixture = struct
open Codec
fun row fs = let val total=ref 0
  in (total,new_uniform_counter fs total) end
fun bump meter (total,cells) fs = let
  val old= !total
  val _=total:=old+1
in increment_count_features meter old cells fs end
fun trace action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val old= !codec_restore_step
      val events=ref []
      val _=codec_restore_step:=(fn n=>events:=n:: !events)
      val result=Exn.capture(fn()=>Thread_Attributes.with_attributes original
        (fn _=>action()))()
      val _=codec_restore_step:=old
    in (Exn.release result,rev(!events)) end)
fun sequence updates = let
  val first=case updates of []=>[] | fs::_=>fs
  val left=row first
  val right=(ref 0,new_numeric_counter())
  fun run target = trace(fn()=>map (fn fs=>
    (bump NONE target fs; ordered_numeric_counter (#2 target))) updates)
  val (actual,events)=run left
  val (expected,old_events)=run right
  val _=close_numeric_counter NONE (#2 left)
  val _=close_numeric_counter NONE (#2 right)
in actual=expected andalso events=old_events andalso
   List.all (fn n=>n=50) events andalso
   length events=foldl (fn(fs,n)=>length fs+n) 0 updates end
fun ownership () = let
  val fs=[1,3,8]
  val left=row fs
  val right=row fs
  val _=bump NONE left fs
  val _=bump NONE right fs
  val _=bump NONE left [3,9]
  val independent=ordered_numeric_counter (#2 right)=[(1,1),(3,1),(8,1)]
  val scalar=Exn.capture(increment_numeric_counter NONE (#2 right)) 1
  val rejected=case scalar of
    Exn.Exn(CodecFailure(Internal "uniform scalar increment"))=>true | _=>false
  val _=close_numeric_counter NONE (#2 left)
  val _=close_numeric_counter NONE (#2 right)
  val closed=Exn.capture(increment_numeric_counter NONE (#2 right)) 1
in independent andalso rejected andalso
  (case closed of Exn.Exn(CodecFailure(Internal "closed counter"))=>true
    | _=>false) end
fun faults () = let
  val updates=[[1,3,8],[1,3,8],[3,9],[],[1]]
  fun run uniform stop kind =
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn original=>let
        val target=if uniform then row(hd updates)
          else (ref 0,new_numeric_counter())
        val old= !codec_restore_step
        val events=ref []
        val _=codec_restore_step:=(fn n=>(events:=n:: !events;
          if length(!events)=stop then
            if kind=0 then raise CodecFailure(Resource "restore work")
            else if kind=1 then raise Interrupt
            else Thread.interrupt(Thread.self())
          else ()))
        val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
          Thread_Attributes.public_interrupts
          (fn _=>List.app(bump NONE target) updates))()
        val _=codec_restore_step:=old
        val _=close_numeric_counter NONE (#2 target)
        val stopped=case result of
          Exn.Exn(CodecFailure(Resource "restore work"))=>kind=0
        | Exn.Exn Interrupt=>kind<>0 | _=>false
      in (stopped,rev(!events)) end)
  fun attempt stop kind = let
    val left=run true stop kind
    val right=run false stop kind
  in #1 left andalso #1 right andalso #2 left= #2 right end
in List.all (fn stop=>List.all(attempt stop) [0,1,2])
     (List.tabulate(9,fn i=>i+1)) andalso sequence updates end
structure V=V2Syntax
val initial_features=[1,3,5,7]
val uniform_updates=[initial_features,initial_features,initial_features]
val seeded_updates=uniform_updates @ [[],[9],[11,13,15,17]]
fun scratch (V.Meter {scratch,...}) = !scratch
fun charge cells = case !cells of NumericBuckets {charge,...}=>charge | _=>0
fun oracle updates = foldl (fn(fs,table)=>foldl (fn(f,t)=>dadd f
  (1+(case Redblackmap.peek(t,f) of NONE=>0 | SOME n=>n)) t) table fs)
  (dempty Int.compare) updates
fun closed cells = case !cells of NumericClosed=>true | _=>false
fun metered denied = let
  val meter=V.new_meter()
  val target as (_,cells)=row initial_features
  val blocked=if denied then V.scratch_limit else 0
  val _=V.reserve meter blocked
  val _=List.app (bump (SOME meter) target) uniform_updates
  val uniform=case !cells of NumericUniform _=>true | _=>false
  val _=bump (SOME meter) target []
  val seeded=case !cells of NumericTree table=>
    map (fn(f,n)=>(f,!n)) (dlist table)=dlist(oracle uniform_updates)
    | _=>false
  val _=bump (SOME meter) target [9]
  val first=if denied then (case !cells of NumericFixed _=>true | _=>false)
    else (case !cells of NumericBuckets {buckets,...}=>
      Array.length buckets=2 | _=>false)
  val first_charge=charge cells
  val _=bump (SOME meter) target [11,13,15,17]
  val grown=if denied then (case !cells of NumericFixed _=>true | _=>false)
    else (case !cells of NumericBuckets {buckets,...}=>
      Array.length buckets>2 | _=>false)
  val exact=ordered_numeric_counter cells=dlist(oracle seeded_updates)
  val accounted=scratch meter=blocked+charge cells andalso
    (if denied then charge cells=0 else charge cells>first_charge)
  val _=close_numeric_counter (SOME meter) cells
  val refunded=closed cells andalso scratch meter=blocked
  val _=V.release meter blocked
in uniform andalso seeded andalso first andalso grown andalso exact andalso
  accounted andalso refunded andalso scratch meter=0 end
fun metered_faults () = let
  fun attempt rebuilding kind =
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn _=>let
        val meter=V.new_meter()
        val target as (_,cells)=row initial_features
        val _=List.app (bump (SOME meter) target)
          (uniform_updates @ [[],[9]])
        val owned=charge cells>0 andalso scratch meter=charge cells
        val initial_charge=scratch meter
        val old_work= !codec_restore_step
        val old_probe= !test_counter_rebuild_probe
        val fired=ref false
        fun stop ()=(fired:=true;
          if kind=0 then raise CodecFailure(Resource "restore work")
          else if kind=1 then raise Interrupt
          else Thread.interrupt(Thread.self()))
        val _=if rebuilding then test_counter_rebuild_probe:=stop
          else codec_restore_step:=(fn _=>stop())
        val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
          Thread_Attributes.public_interrupts (fn _=>
            bump (SOME meter) target [11]))()
        val _=codec_restore_step:=old_work
        val _=test_counter_rebuild_probe:=old_probe
        val stopped=case result of
          Exn.Exn(CodecFailure(Resource "restore work"))=>kind=0
        | Exn.Exn Interrupt=>kind<>0 | _=>false
        (* A rebuild abort retains its prior bucket authority; only the new
           semantic cell inserted before rebuilding is committed. *)
        val updates=uniform_updates @ [[],[9]] @
          (if rebuilding then [[11]] else [])
        val exact=ordered_numeric_counter cells=dlist(oracle updates)
        val balanced=scratch meter=initial_charge andalso
          charge cells=initial_charge
        val _=close_numeric_counter (SOME meter) cells
        val clean=closed cells andalso scratch meter=0
      in owned andalso !fired andalso stopped andalso exact andalso balanced
        andalso clean andalso metered false end)
in List.all (fn rebuilding=>List.all (attempt rebuilding) [0,1,2])
  [false,true] end
end
val test_uniform_metered=UniformCounterFixture.metered
val test_uniform_metered_faults=UniformCounterFixture.metered_faults
val test_uniform_sequence=UniformCounterFixture.sequence
val test_uniform_faults=UniformCounterFixture.faults
val test_uniform_ownership=UniformCounterFixture.ownership
fun test_uniform_mode enabled action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val old=(!Codec.test_uniform_enabled,!Codec.test_uniform_created,
        !Codec.test_uniform_promoted,!Codec.test_disable_count_batches)
      val _=Codec.test_disable_count_batches:=true
      val _=Codec.test_uniform_enabled:=enabled
      val _=Codec.test_uniform_created:=0
      val _=Codec.test_uniform_promoted:=0
      val result=Exn.capture(fn()=>Thread_Attributes.with_attributes original
        (fn _=>action()))()
      val stats={created= !Codec.test_uniform_created,
        promoted= !Codec.test_uniform_promoted}
      val (enabled,created,promoted,disabled)=old
      val _=Codec.test_disable_count_batches:=disabled
      val _=Codec.test_uniform_enabled:=enabled
      val _=Codec.test_uniform_created:=created
      val _=Codec.test_uniform_promoted:=promoted
    in (Exn.release result,stats) end)
fun test_counter_collisions ()=NumericCounterFixture.collisions ()
fun test_counter_capacity ()=NumericCounterFixture.capacity ()
fun test_counter_interrupt ()=NumericCounterFixture.interruption ()
fun test_counter_mode plain action = let
  val previous= !Codec.test_counter_tree
  val _=Codec.test_counter_tree := plain
  val _=Codec.test_counter_promotions := 0
  val _=Codec.test_counter_cleanup := []
  val outcome=Exn.capture action ()
  val promotions= !Codec.test_counter_promotions
  val cleanup= !Codec.test_counter_cleanup
  val _=Codec.test_counter_tree := previous
in (Exn.release outcome,promotions,
  not(null cleanup) andalso List.all (fn (a,b) => a=b) cleanup) end
fun test_counter_abort action = let
  fun run threshold interrupt = let
    val previous= !Codec.test_counter_rebuild_probe
    val reached=ref false
    val owned=ref false
    val _=Codec.test_counter_promotions := 0
    val _=Codec.test_counter_frequency_owned := false
    val _=Codec.test_counter_rebuild_probe := (fn () =>
      if !Codec.test_counter_promotions<threshold then () else
        (reached := true;
         owned := !Codec.test_counter_frequency_owned;
         if interrupt then raise Interrupt
         else raise Fail "counter rebuild probe"))
    val _=Codec.test_counter_cleanup := []
    val outcome=Exn.capture action ()
    val cleanup= !Codec.test_counter_cleanup
    val completed= !Codec.test_counter_promotions
    val _=Codec.test_counter_rebuild_probe := previous
    val expected=case outcome of Exn.Exn Interrupt => interrupt
      | Exn.Exn (CodecFailure (Malformed "counter rebuild probe")) =>
          not interrupt
      | _ => false
    val (recovered,_,closed)=test_counter_mode false action
  in (!reached andalso completed>=threshold andalso
      (if threshold=0 then not (!owned) else !owned) andalso
      expected andalso closed andalso not(null cleanup) andalso
      List.all (fn (a,b) => a=b) cleanup,recovered) end
  val (failed,first)=run 0 false
  val (interrupted,second)=run 0 true
  val (late_failed,third)=run 5 false
  val (late_interrupted,fourth)=run 5 true
in (failed andalso interrupted andalso late_failed andalso late_interrupted,
    first,second,third,fourth) end

fun test_workspace_mode keep action = let
  val previous= !Codec.test_workspace_keep
  val _=Codec.test_workspace_keep := keep
  val _=Codec.test_workspace_drops := []
  val outcome=Exn.capture action ()
  val drops=rev (!Codec.test_workspace_drops)
  val _=Codec.test_workspace_keep := previous
in (Exn.release outcome,drops) end


fun test_decimal_text n = decimal_text n
fun test_decimal_frame s = frame s
fun test_decimal_storage () =
  (Vector.length decimal_text_table,
   Vector.foldl (fn (s,n) => size s+n) 0 decimal_text_table,
   PolyML.objSize decimal_text_table)
fun test_decimal_set_probe probe = test_decimal_probe := probe
fun test_decimal_mode plain action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !test_decimal_plain
      val hits = !test_decimal_hits
      val formats = !test_decimal_formats
      val _ = test_decimal_plain := plain
      val _ = test_decimal_hits := 0
      val _ = test_decimal_formats := 0
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val actual = (!test_decimal_hits,!test_decimal_formats)
      val _ = test_decimal_plain := previous
      val _ = test_decimal_hits := hits
      val _ = test_decimal_formats := formats
    in (Exn.release result,actual) end)

structure RetainedFixture = struct
structure V = Codec.V2Syntax
fun scratch (V.Meter {scratch,...}) = !scratch
val texts = Vector.fromList ["a","alias","pure"]
val rows = Vector.fromList
  [Vector.fromList [0,1],Vector.fromList [1,2],Vector.fromList [0,2]]
val last_scopes = ref 0
fun mode plain action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = !Codec.test_retained_plain
      val probe = !test_retained_probe
      val saved_closed = !Codec.test_retained_closed
      val row_probe = !Codec.test_retained_rows
      val begin_probe = !Codec.test_retained_begin
      val scopes = ref 0
      val calls = ref []
      val ids = ref (dempty Int.compare)
      val valid = ref true
      fun row (_,indices,expected) = let
        fun visit ([],i) = if i=Vector.length indices then ()
              else valid := false
          | visit (p::rest,i) = let
              val id = Vector.sub(indices,i)
              val _ = case Redblackmap.peek(!ids,id) of
                  NONE => ids := dadd id p (!ids)
                | SOME old => if old=p then () else valid := false
            in visit(rest,i+1) end
      in visit(expected,0) end
      val _ = Codec.test_retained_plain := plain
      val _ = test_retained_probe := (fn p =>
        (calls := p:: !calls; probe p))
      val _ = Codec.test_retained_closed := []
      val _ = Codec.test_retained_rows := row
      val _ = Codec.test_retained_begin := (fn () =>
        (scopes := !scopes+1; ids := dempty Int.compare))
      val outcome = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val actual = (rev (!calls),rev (!Codec.test_retained_closed),!valid)
      val _ = Codec.test_retained_plain := previous
      val _ = test_retained_probe := probe
      val _ = Codec.test_retained_closed := saved_closed
      val _ = Codec.test_retained_rows := row_probe
      val _ = Codec.test_retained_begin := begin_probe
      val _ = last_scopes := !scopes
    in (Exn.release outcome,#1 actual,#2 actual,#3 actual) end)
fun run plain room = let
  val meter = V.new_meter ()
  val held = V.scratch_limit-room
  val _ = V.reserve meter held
  val compares = ref 0
  fun compare (a,b) = (compares := !compares+1;
    String.compare(identity_text a,identity_text b))
  fun replay registration = let
    fun visit (i,(table,bytes)) = let
      val ps = Vector.foldr (fn (id,ps) => identity_from_text(Vector.sub(texts,id))::ps) []
        (Vector.sub(rows,i))
      val (table,extra) = registration i ps ps table
    in (table,bytes+extra) end
    val (table,bytes) = foldl visit (dempty compare,0) [0,1,2]
  in (map (fn(p,())=>(identity_text p,())) (dlist table),bytes) end
  val (value,calls,closed,valid) = mode plain (fn () =>
    Codec.with_retained_registration meter 3 (fn i => Vector.sub(rows,i))
      replay)
in (value,calls,closed,valid,!compares,scratch meter=held) end
fun equivalence () = let
  val (current,calls,closed,valid,compares,clean) = run false 10000
  val (old,old_calls,_,_,old_compares,old_clean) = run true 10000
in current=old andalso calls=["a","alias","pure"] andalso
   length old_calls=6 andalso compares<old_compares andalso
   closed=[(V.scratch_limit-10000,V.scratch_limit-10000)] andalso
   valid andalso clean andalso old_clean end
fun capacity () = let
  val (old,old_calls,_,_,_,_) = run true 10000
  fun fallback room = let
    val (value,calls,closed,valid,_,clean) = run false room
  in value=old andalso calls=old_calls andalso null closed andalso
     valid andalso clean end
  val (value,calls,closed,valid,_,clean) = run false 1048
in fallback 0 andalso fallback 1047 andalso value=old andalso
   length calls=3 andalso closed=[(V.scratch_limit-1048,
     V.scratch_limit-1048)] andalso valid andalso clean end
fun failure () = let
  fun attempt interrupt = let
    val meter = V.new_meter ()
    val old = !test_retained_probe
    val first = ref true
    val calls = ref 0
    val _ = test_retained_probe := (fn _ =>
      (calls := !calls+1;
       if !first then (first := false;
         if interrupt then raise Interrupt else raise Fail "retained probe")
       else ()))
    val ps = [identity_from_text "pure"]
    val prior = dempty identity_compare
    fun replay registration = let
      val register = registration 0 ps
      val failed = Exn.capture (fn () => register ps prior) ()
      val cause = case failed of Exn.Exn Interrupt => interrupt
        | Exn.Exn (Fail why) => not interrupt andalso why="retained probe"
        | _ => false
      val (next,bytes) = register ps prior
      val (again,extra) = register ps next
    in cause andalso map (identity_text o #1) (dlist next)=
      map (identity_text o #1) (dlist again) andalso
      bytes=size(frame "pure") andalso extra=0 andalso !calls=2 end
    val outcome = Exn.capture (fn () =>
      Codec.with_retained_registration meter 1
        (fn _ => Vector.fromList [0]) replay) ()
    val _ = test_retained_probe := old
    val recovered = #6 (run false 10000)
  in Exn.release outcome andalso scratch meter=0 andalso recovered end
  fun escaping interrupt = let
    val meter = V.new_meter ()
    val ps = [identity_from_text "pure"]
    fun ids _ = if interrupt then raise Interrupt
      else raise Fail "retained IDs"
    val result = Exn.capture (fn () =>
      Codec.with_retained_registration meter 1 ids
        (fn registration => registration 0 ps ps
          (dempty identity_compare))) ()
    val cause = case result of Exn.Exn Interrupt => interrupt
      | Exn.Exn (Fail why) => not interrupt andalso why="retained IDs"
      | _ => false
  in cause andalso scratch meter=0 andalso #6 (run false 10000) end
in attempt false andalso attempt true andalso
   escaping false andalso escaping true end
end
fun test_retained_equivalence () = RetainedFixture.equivalence ()
fun test_retained_capacity () = RetainedFixture.capacity ()
fun test_retained_failure () = RetainedFixture.failure ()
fun test_retained_mode plain action = RetainedFixture.mode plain action
fun test_retained_set_probe probe = test_retained_probe := probe
fun test_retained_scopes () = !RetainedFixture.last_scopes

(* Directly exercise the production helper and ordinary add reference. *)
val test_bulk_balanced = ref true
fun test_bulk_set_probe probe = Codec.test_bulk_probe := probe
fun test_bulk_balance () = !test_bulk_balanced
fun test_bulk_charge n = Codec.retained_bulk_bytes
  (List.tabulate(n,fn _ => ([],NONE):Codec.checked_row))
fun test_bulk_wire state = Codec.encode (fn _ => NONE) state
fun test_bulk_mode plain action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val saved = !Codec.test_bulk_plain
      val uses = !Codec.test_bulk_uses
      val _ = Codec.test_bulk_plain := plain
      val _ = Codec.test_bulk_uses := 0
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val actual = !Codec.test_bulk_uses
      val _ = Codec.test_bulk_plain := saved
      val _ = Codec.test_bulk_uses := uses
    in (Exn.release result,actual) end)
fun test_bulk_direct room plain ctx groups =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      fun key [] = raise Fail "empty bulk fixture group"
        | key (Observation {key,...}::_) = key
      val rows = map (fn (_,os) => (os,NONE):Codec.checked_row)
        (dlist (dnew observation_compare (map (fn os => (key os,os)) groups)))
      val meter as Codec.V2Syntax.Meter {scratch,...} =
        Codec.V2Syntax.new_meter ()
      val fill = Codec.V2Syntax.scratch_limit-room
      val _ = Codec.V2Syntax.reserve meter fill
      val prior_scratch = !scratch
      val trace = ref []
      val saved = !codec_restore_step
      val _ = codec_restore_step := (fn n => trace := n:: !trace)
      fun insert (obs,state) = let
        val changed = add {epoch=epoch state,observation=obs} state
      in case #outcome changed of Rejected _ =>
           raise CodecFailure (Resource "semantic state")
         | _ => #state changed end
      fun registration _ _ = register_premises
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ =>
          if plain then SOME (foldl insert (empty ctx)
            (List.concat (map #1 rows)))
          else Codec.retained_bulk meter ctx rows registration)) ()
      val _ = codec_restore_step := saved
      val _ = test_bulk_balanced := !scratch=prior_scratch
      val _ = Codec.V2Syntax.release meter fill
    in (Exn.release result,rev (!trace)) end)
fun test_bulk_limits {observations,documents,payload,incidences} action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val saved = (!test_observation_limit,!test_document_limit,
                   !test_payload_limit,!test_incidence_limit)
      val _ = test_observation_limit := observations
      val _ = test_document_limit := documents
      val _ = test_payload_limit := payload
      val _ = test_incidence_limit := incidences
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val (observations,documents,payload,incidences) = saved
      val _ = test_observation_limit := observations
      val _ = test_document_limit := documents
      val _ = test_payload_limit := payload
      val _ = test_incidence_limit := incidences
    in Exn.release result end)

fun test_typed_writer old limits goal =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val saved = (!test_typed_frame_enabled,!test_typed_frames)
      val _ = test_typed_frame_enabled := true
      val _ = test_typed_frames := []
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ =>
          (if old then test_original_captured_goal_text_budgeted_with
           else captured_goal_text_budgeted_with) limits goal)) ()
      val trace = rev (!test_typed_frames)
      val _ = test_typed_frame_enabled := #1 saved
      val _ = test_typed_frames := #2 saved
    in (Exn.release result,trace) end)
fun test_typed_keys () = let
  val _ = test_typed_keys_enabled := true
  val _ = test_typed_keys_result := NONE
  val result = Exn.capture (fn () => captured_goal_text
    ([],boolSyntax.T)) ()
  val _ = test_typed_keys_enabled := false
in ignore (Exn.release result); !test_typed_keys_result=SOME true end
fun test_typed_interrupts goal = let
  val limits = {visits=4194304,scan=1073741824:IntInf.int,
    output=134217728,scratch=268435456:IntInf.int,depth=4096}
  val expected = #1 (test_typed_writer true limits goal)
  fun attempt old failure =
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn original => let
        val saved = !test_typed_step
        val count = ref 0
        val _ = test_typed_step := (fn () =>
          (count := !count+1; if !count=12 then
            if failure then raise Fail "typed writer probe"
            else raise Interrupt else ()))
        val result = Exn.capture (fn () =>
          Thread_Attributes.with_attributes original (fn _ =>
            test_typed_writer old limits goal)) ()
        val _ = test_typed_step := saved
        val stopped = case result of
            Exn.Exn Interrupt => not failure
          | Exn.Exn (Fail text) => failure andalso text="typed writer probe"
          | _ => false
        val actual = #1 (test_typed_writer old limits goal)
      in !count>=12 andalso stopped andalso actual=expected end)
in List.all (fn old => attempt old false andalso attempt old true)
     [true,false] end

fun test_match_last () = !test_match_report
fun test_match_set_probe probe = test_match_probe := probe
fun test_match_set_limit limit = test_match_visit_limit := limit
fun test_match_set_corruption mode = test_match_corruption := mode
fun test_match_state (Context {names,...}) name =
  case Redblackmap.peek(names,name) of NONE => "missing" | SOME fact =>
    case !(#memo fact) of Available NONE => "available"
      | Available (SOME _) => "pending" | Demanded NONE => "demanded"
      | Demanded (SOME _) => "in-progress" | Adopted _ => "adopted"
fun test_match_memos (Context {names,...}) name =
  case Redblackmap.peek(names,name) of NONE => NONE | SOME fact =>
    SOME(force_identity fact,force_statement fact)
fun test_match_mode enabled room action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val saved = (!test_match_enabled,!test_match_room)
      val _ = test_match_enabled := enabled
      val _ = test_match_room := room
      val _ = test_match_reads := 0
      val _ = test_match_emits := 0
      val _ = test_match_adopted := 0
      val _ = test_match_attempts := 0
      val _ = test_match_steps := 0
      val _ = test_match_need := 0
      val _ = test_match_captured_steps := 0
      val _ = test_match_normalized_steps := 0
      val _ = test_match_balanced := true
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val stats = test_match_snapshot ()
      val _ = test_match_report := stats
      val _ = test_match_enabled := #1 saved
      val _ = test_match_room := #2 saved
    in (Exn.release result,stats) end)

(* Append inside the private staged hhLearnDelta structure only. *)
structure CRCVectorFixture = struct
open Codec.V2Syntax
fun hexadecimal word = StringCvt.padLeft #"0" 8
  (String.map Char.toLower (Word32.toString word))
fun oracle {owner,start,len} = Codec.checksum
  (String.substring(owner,start,len))
fun vectors () = let
  val empty = ""
  val digits = "123456789"
  val nul = String.str (Char.chr 0)
  val payload = String.implode (List.tabulate(131089,fn i =>
    Char.chr ((37*i+11) mod 256)))
  val prefix = "unused" ^ nul ^ "prefix:"
  val owner = prefix ^ payload ^ nul ^ "unused-suffix"
  fun direct value = {owner=value,start=0,len=size value}
  fun slice n = {owner=owner,start=size prefix,len=n}
  val cases = [direct empty,direct digits,direct nul,
    {owner="ignored" ^ nul ^ digits ^ nul,start=8,len=9},
    {owner="before" ^ nul ^ "after",start=6,len=1}] @
    List.concat (map (fn n =>
      [direct (String.substring(payload,0,n)),slice n])
      [65535,65536,65537,131089])
  val known = Codec.checksum empty="00000000" andalso
    Codec.checksum digits="cbf43926" andalso
    Codec.checksum nul="d202ef8d"
  (* Exercise the actual checksum caller as well as the independent oracle.
     Same-meter admission/fallback controls belong to the companion fixture. *)
  val caller = List.all (fn view => checksum_view (new_meter ()) view=
    oracle view) cases
  val backend = #get native_crc32_provider ()
  val native = case backend of NONE =>
      (print "CRC_PROVIDER\tstatus=unavailable\tportable-only\n"; true)
    | SOME backend => let
        val {path,version} = #identity backend
        val canonical = OS.Path.isAbsolute path andalso
          OS.FileSys.realPath path=path andalso version<>""
        val _ = print ("CRC_PROVIDER\tstatus=native\tpath=" ^ path ^
          "\tversion=" ^ version ^ "\n")
      in canonical andalso List.all (fn view =>
        hexadecimal (native_crc32_checksum backend view)=oracle view) cases
      end
in known andalso caller andalso native end
fun classifiers () = let
  val tricky = "/tmp/No such file or directory/libz.so.1"
  val prefix = "Loading <" ^ tricky ^ "> failed: "
  val symbol = "load_sym <crc32> : /lib/libz.so.1: "
  fun typed code = native_crc32_missing_path
    (OS.SysErr ("No such file or directory",code))
in typed (SOME Posix.Error.noent) andalso
   typed (SOME Posix.Error.notdir) andalso
   not (typed (SOME Posix.Error.nomem)) andalso
   not (typed (SOME Posix.Error.mfile)) andalso not (typed NONE) andalso
   not (native_crc32_missing_path (Fail "No such file or directory"))
   andalso not (native_crc32_missing_library tricky
     (prefix ^ "Cannot allocate memory")) andalso
   not (native_crc32_missing_library tricky
     (prefix ^ "Too many open files")) andalso
   native_crc32_missing_library tricky
     (prefix ^ "libz.so.1: No such file or directory") andalso
   native_crc32_missing_library tricky (prefix ^ "image not found") andalso
   native_crc32_missing_library tricky
     (prefix ^ "wrong ELF class: ELFCLASS32") andalso
   not (native_crc32_missing_library "/other"
     (prefix ^ "No such file or directory")) andalso
   not (native_crc32_missing_library tricky
     ("No such file or directory: " ^ prefix ^ "Cannot allocate memory"))
   andalso not (native_crc32_missing_symbol "crc32"
     (symbol ^ "Cannot allocate memory")) andalso
   native_crc32_missing_symbol "crc32"
     (symbol ^ "undefined symbol: crc32") andalso
   not (native_crc32_missing_symbol "crc32"
     (symbol ^ "undefined symbol: crc32_extra")) andalso
   not (native_crc32_missing_symbol "crc32"
     (symbol ^ "undefined symbol: other_crc32")) andalso
   not (native_crc32_missing_symbol "crc32"
     ("load_sym <crc32_extra> : undefined symbol: crc32")) andalso
   not (native_crc32_missing_symbol "other"
     (symbol ^ "undefined symbol: crc32")) andalso
   native_crc32_missing_symbol "crc32"
     "load_sym <crc32> : /usr/lib/libz.dylib: symbol not found" andalso
   not (native_crc32_missing_symbol "crc32"
     (symbol ^ "undefined symbol: crc32; Cannot allocate memory"))
end
end
fun test_crc_vectors () = CRCVectorFixture.vectors ()
fun test_crc_classifiers () = CRCVectorFixture.classifiers ()

structure CRCResourceFixture = struct
open Codec.V2Syntax
type stats = {allocs:int,frees:int,live:int,peak:int,calls:int,
              sml:int,denied:int,gets:int}
fun snapshot () : stats =
  {allocs= !crc_test_allocs,frees= !crc_test_frees,
   live= !crc_test_live,peak= !crc_test_peak,calls= !crc_test_calls,
   sml= !crc_test_sml,denied= !crc_test_denied,gets= !crc_test_gets}
val last = ref (snapshot ())
fun mode disabled action = Thread_Attributes.with_attributes
  Thread_Attributes.no_interrupts (fn original => let
    val old = !crc_test_disabled
    val _ = crc_test_disabled := disabled
    val _ = crc_test_allocs := 0
    val _ = crc_test_frees := 0
    val _ = crc_test_live := 0
    val _ = crc_test_peak := 0
    val _ = crc_test_calls := 0
    val _ = crc_test_sml := 0
    val _ = crc_test_denied := 0
    val _ = crc_test_gets := 0
    val outcome = Exn.capture (fn () =>
      Thread_Attributes.with_attributes original (fn _ => action ())) ()
    val stats = snapshot ()
    val _ = last := stats
    val _ = crc_test_disabled := old
  in (Exn.release outcome,stats) end)
fun available () = Option.isSome (#get native_crc32_provider ())
fun balanced ({allocs,frees,live,...}:stats) = allocs=frees andalso live=0
fun span text = {owner=text,start=0,len=size text}
fun text n = CharVector.tabulate(n,fn i => Char.chr((31*i+i div 17) mod 256))

fun real_reload () = Thread_Attributes.with_attributes
  Thread_Attributes.no_interrupts (fn original => let
    val old = !crc_test_paths
    fun identity (backend:native_crc32_backend) = #identity backend
    val saved_identity = Option.map identity (#get native_crc32_provider ())
    val outcome = Exn.capture (fn () =>
      Thread_Attributes.with_attributes original (fn _ => let
        val _ = crc_test_paths :=
          SOME ["/__hol_crc_missing_fixture__/libz.so.1"]
        val _ = Foreign.Memory.setVolatileRef(crc_test_default_session,0w0)
        val missing = not (Option.isSome (#get native_crc32_provider ()))
        val _ = crc_test_paths := old
        val _ = Foreign.Memory.setVolatileRef(crc_test_default_session,0w0)
        val restored_identity =
          Option.map identity (#get native_crc32_provider ())
      in missing andalso saved_identity=restored_identity end)) ()
    val _ = crc_test_paths := old
    val _ = Foreign.Memory.setVolatileRef(crc_test_default_session,0w0)
  in Exn.release outcome end)

fun lifecycle () = let
  val resolves = ref 0 and present = ref true
  val fake : native_crc32_backend =
    {identity={path="/fixture/not-opened",version="fixture"},
     update=fn _ => (0:LargeInt.int)}
  val provider = new_native_crc32_provider (fn () =>
    (resolves := !resolves+1; if !present then SOME fake else NONE))
  val token = valOf (!crc_test_session)
  val first = Option.isSome (#get provider ()) andalso !resolves=1
  val _ = present := false
  val cached = Option.isSome (#get provider ()) andalso !resolves=1
  (* Simulate the exact runtime-cleared volatile token, retaining ML cache. *)
  val _ = Foreign.Memory.setVolatileRef(token,0w0)
  val missing = not (Option.isSome (#get provider ())) andalso !resolves=2
  val _ = present := true
  val _ = Foreign.Memory.setVolatileRef(token,0w0)
  val restored = Option.isSome (#get provider ()) andalso !resolves=3
  val _ = #reset provider ()
  val reset = Option.isSome (#get provider ()) andalso !resolves=4
  fun fault asynchronous = let
    val fail = ref true
    val provider = new_native_crc32_provider (fn () =>
      if !fail then (if asynchronous then raise Interrupt
                     else raise Fail "crc resolver fault") else NONE)
    val result = Exn.capture (#get provider) ()
    val stopped = case result of Exn.Exn Interrupt => asynchronous
      | Exn.Exn (Fail "crc resolver fault") => not asynchronous | _ => false
    val _ = fail := false
  in stopped andalso not (Option.isSome (#get provider ())) end
in first andalso cached andalso missing andalso restored andalso reset
   andalso fault false andalso fault true andalso real_reload () end

fun room () = let
  val input = text 65536
  val expected = Codec.checksum input
  val fee = native_crc32_fee (size input)
  val has_native = available ()
  fun attempt available_room disabled expect_fast = let
    val meter as Meter {scratch,...} = new_meter ()
    val _ = reserve meter (scratch_limit-available_room)
    val initial = !scratch
    val result = Exn.capture (fn () => mode disabled
      (fn () => checksum_view meter (span input))) ()
    val stats = !last
  in if available_room<4096 then
       (case result of Exn.Exn (CodecFailure(Resource "v2 scratch")) =>
          !scratch=initial andalso #gets stats=0 andalso #allocs stats=0
        | _ => false)
     else case result of Exn.Res (actual,stats) =>
       actual=expected andalso !scratch=initial andalso balanced stats andalso
       (if expect_fast then #gets stats=1 andalso
          (if has_native andalso not disabled then
             #calls stats=1 andalso #sml stats=0
           else #calls stats=0 andalso #sml stats=1)
        else #gets stats=0 andalso #calls stats=0 andalso #sml stats=1)
     | _ => false
  end
in attempt 0 false false andalso attempt 4095 false false andalso
   attempt 4096 false false andalso attempt (4096+fee-1) false false andalso
   attempt (4096+fee) false true andalso
   attempt (4096+fee) true true end

fun faults () = if not (available ()) then
  (print "CRC32_LIFETIME portable-only: native unavailable\n"; true)
  else let
    val input = text 65537
    val expected = Codec.checksum input
    fun attempt (event,index) kind = let
      val meter as Meter {scratch,...} = new_meter ()
      val old = !crc_test_probe
      val fired = ref false
      val _ = crc_test_probe := (fn actual =>
        if actual=(event,index) andalso not (!fired) then
          (fired := true;
           case kind of 0 => raise Fail "crc scoped fault"
             | 1 => raise Interrupt
             | 2 => Thread.interrupt(Thread.self ())
             | _ => raise CodecFailure(Resource "crc scoped resource"))
        else ())
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes Thread_Attributes.private_interrupts
          (fn _ => mode false (fn () => checksum_view meter (span input)))) ()
      val stats = !last
      val _ = crc_test_probe := old
      val stopped = case result of
          Exn.Exn (Fail "crc scoped fault") => kind=0
        | Exn.Exn Interrupt => kind=1 orelse kind=2
        | Exn.Exn (CodecFailure(Resource "crc scoped resource")) => kind=3
        | _ => false
      val clean = !scratch=4096 andalso balanced stats andalso
        #allocs stats=1 andalso #peak stats=1 andalso
        (kind<>2 orelse #calls stats=1)
      val fresh as Meter {scratch=fresh_scratch,...} = new_meter ()
      val (again,retry) = mode false
        (fn () => checksum_view fresh (span input))
    in !fired andalso stopped andalso clean andalso again=expected andalso
       !fresh_scratch=0 andalso balanced retry andalso #allocs retry=2
    end
    val events = [("allocated",65536),("copy",32767),
                  ("call",65536),("called",65536)]
  in List.all (fn event => List.all (attempt event) [0,1,2,3]) events end
end

type crc_stats = CRCResourceFixture.stats
val test_crc_mode = CRCResourceFixture.mode
val test_crc_available = CRCResourceFixture.available
val test_crc_lifecycle = CRCResourceFixture.lifecycle
val test_crc_room = CRCResourceFixture.room
val test_crc_faults = CRCResourceFixture.faults

(* Active publication controls exist only in the isolated codec harness. *)
type active_builder_stats = {attempts:int,admitted:int,balanced:bool}
val test_active_last_result = ref
  ({attempts=0,admitted=0,balanced=true}:active_builder_stats)
fun test_active_last () = !test_active_last_result
fun test_active_set_probe probe = Codec.test_active_builder_probe := probe
fun test_active_charge n = Codec.active_bulk_bytes
  (List.tabulate(n,fn _ => ([],NONE):Codec.checked_row))
fun test_active_mode enabled action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = (!Codec.test_active_enabled,
        !Codec.test_active_attempts,!Codec.test_active_admitted,
        !Codec.test_active_balanced)
      val _ = Codec.test_active_enabled := enabled
      val _ = Codec.test_active_attempts := 0
      val _ = Codec.test_active_admitted := 0
      val _ = Codec.test_active_balanced := true
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val stats = {attempts= !Codec.test_active_attempts,
        admitted= !Codec.test_active_admitted,
        balanced= !Codec.test_active_balanced}
      val _ = test_active_last_result := stats
      val (enabled,attempts,admitted,balanced) = previous
      val _ = Codec.test_active_enabled := enabled
      val _ = Codec.test_active_attempts := attempts
      val _ = Codec.test_active_admitted := admitted
      val _ = Codec.test_active_balanced := balanced
    in (Exn.release result,stats) end)
val test_active_direct_trace = ref ([]:int list)
fun test_active_trace () = !test_active_direct_trace
fun test_active_direct room plain ctx groups =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      fun key [] = raise Fail "empty active fixture group"
        | key (Observation {key,...}::_) = key
      val groups = map #2 (dlist (dnew observation_compare
        (map (fn os => (key os,os)) groups)))
      fun row os = let
        val obs as Observation {premises,...} = hd os
        val projected = if Option.isSome(status ctx obs) then NONE else
          SOME (os,map (fn p => (0,p)) (effective ctx premises),
                   map (fn p => (0,p)) premises)
      in (os,projected):Codec.checked_row end
      (* Insert a genuine unprojected gap without changing selected order.
         Direct helper tests own this private checked-row premise; the
         separate public decode tests prove the frontend gate itself. *)
      fun gaps [] = []
        | gaps (r::rs) = r::([],NONE)::gaps rs
      val rows = gaps (map row groups)
      val selected = List.concat (List.mapPartial
        (fn (_,p) => Option.map #1 p) rows)
      val meter as Codec.V2Syntax.Meter {scratch,...} =
        Codec.V2Syntax.new_meter ()
      val fill = Codec.V2Syntax.scratch_limit-room
      val _ = Codec.V2Syntax.reserve meter fill
      val saved = !codec_restore_step
      val trace = ref []
      val _ = codec_restore_step := (fn n => trace := n:: !trace)
      fun insert (obs,state) = let
        val result = add {epoch=epoch state,observation=obs} state
      in case #outcome result of Rejected _ =>
          raise CodecFailure(Resource "semantic state")
        | _ => #state result end
      fun register _ _ actual ids = register_premises actual ids
      fun update _ _ amount ps fs counts = update_counts amount ps fs counts
      fun update_df amount fs df = foldl
        (fn (f,t) => adjust amount f t) df fs
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ =>
          if plain then SOME(foldl insert (empty ctx) selected)
          else Codec.active_bulk meter ctx rows register (fn _=>update)
            (fn _=>update_df) (fn _=>()))) ()
      val _ = codec_restore_step := saved
      val _ = test_active_direct_trace := rev (!trace)
      val clean = !scratch=fill
      val _ = Codec.test_active_balanced :=
        (!Codec.test_active_balanced andalso clean)
      val _ = Codec.V2Syntax.release meter fill
    in (Exn.release result,rev (!trace)) end)

(* Threshold1 owns completed DF buckets; threshold5 also owns frequency
   buckets. These are actual protected numeric swaps, not guessed visits. *)
fun test_active_counter_abort threshold kind action = let
  val previous= !Codec.test_counter_rebuild_probe
  val reached=ref false
  val owned=ref false
  val _=Codec.test_counter_promotions := 0
  val _=Codec.test_counter_frequency_owned := false
  val _=Codec.test_counter_cleanup := []
  val _=Codec.test_counter_rebuild_probe := (fn () =>
    if !Codec.test_counter_promotions<threshold then () else
      (reached := true;
       owned := !Codec.test_counter_frequency_owned;
       if kind=0 then raise Fail "active numeric fault"
       else if kind=1 then raise Interrupt
       else Thread.interrupt(Thread.self ())))
  val result=Exn.capture (fn () =>
    Thread_Attributes.with_attributes Thread_Attributes.private_interrupts
      (fn _ => action ())) ()
  val completed= !Codec.test_counter_promotions
  val cleanup= !Codec.test_counter_cleanup
  val numeric_clean= !Codec.test_active_numeric_live=0
  val active=test_active_last ()
  val _=Codec.test_counter_rebuild_probe := previous
  val stopped=case result of Exn.Exn Interrupt => kind<>0
    | Exn.Exn(CodecFailure(Malformed "active numeric fault")) => kind=0
    | _ => false
  val (retry,promotions,closed)=test_counter_mode false action
  val retried=test_active_last ()
in (!reached andalso completed>=threshold andalso
    !owned=(threshold=5) andalso stopped andalso
    #admitted active=1 andalso #balanced active andalso numeric_clean andalso
    not(null cleanup) andalso List.all (fn (a,b) => a=b) cleanup andalso
    promotions>5 andalso closed andalso #admitted retried=1 andalso
    #balanced retried andalso !Codec.test_active_numeric_live=0,retry) end


type source_index_stats =
  {attempts:int,admitted:int,cleanups:(int * int) list}
val test_source_index_report = ref
  ({attempts=0,admitted=0,cleanups=[]}:source_index_stats)
fun test_source_index_last () = !test_source_index_report
fun test_source_index_values (Stored {owners,...}) =
  map (fn {part=Codec.Loaded {source_keys,...},...}:owner =>
    map (fn (target,source) =>
      (identity_key_text target,identity_key_text source))
      (dlist source_keys)) owners
fun test_source_index_probe probe = Codec.test_sources_probe := probe
fun test_source_index_mode enabled room action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val previous = (!Codec.test_sources_enabled,!Codec.test_sources_room,
        !Codec.test_sources_attempts,!Codec.test_sources_admitted,
        !Codec.test_sources_cleanups)
      val _ = Codec.test_sources_enabled := enabled
      val _ = Codec.test_sources_room := room
      val _ = Codec.test_sources_attempts := 0
      val _ = Codec.test_sources_admitted := 0
      val _ = Codec.test_sources_cleanups := []
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action ())) ()
      val stats = {attempts= !Codec.test_sources_attempts,
        admitted= !Codec.test_sources_admitted,
        cleanups=rev(!Codec.test_sources_cleanups)}
      val _ = test_source_index_report := stats
      val (enabled,room,attempts,admitted,cleanups) = previous
      val _ = Codec.test_sources_enabled := enabled
      val _ = Codec.test_sources_room := room
      val _ = Codec.test_sources_attempts := attempts
      val _ = Codec.test_sources_admitted := admitted
      val _ = Codec.test_sources_cleanups := cleanups
    in (Exn.release result,stats) end)

type checked_identity_stats =
  {chosen:int,cleanups:(int * int * int) list}
fun test_packed_mode enabled action = let
  val old= !test_packed_enabled
  val _=test_packed_enabled:=enabled
  val result=Exn.capture action ()
  val _=test_packed_enabled:=old
in Exn.release result end
fun test_packed_controller () = let
  fun one room kind = let
    val meter as Codec.V2Syntax.Meter {scratch,...}=Codec.V2Syntax.new_meter()
    val initial=Codec.V2Syntax.scratch_limit-room
    val _=Codec.V2Syntax.reserve meter initial
    val entered=ref false
    val live=ref false
    val saved_probe= !test_identity_probe
    val _=if kind=4 then test_identity_probe:=(fn event=>
      if event="controller-refunded" then Thread.interrupt(Thread.self())
      else ()) else ()
    val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
      Thread_Attributes.private_interrupts (fn _=>
        Codec.V2Syntax.with_program_controller meter (fn()=>
          (entered:=true;live:=true;
           let val outcome=Exn.capture(fn()=>
             if kind=0 then () else if kind=1 orelse kind=4 then
               raise Fail "controller"
             else if kind=2 then raise Interrupt
             else Thread.interrupt(Thread.self()))()
               val _=live:=false
           in Exn.release outcome end))))()
    val _=test_identity_probe:=saved_probe
    val expected=if room<1024 then
        (case result of Exn.Exn(CodecFailure(Resource "v2 scratch"))=>true
          | _=>false) andalso not(!entered) andalso !scratch=initial
      else if kind=0 then
        (case result of Exn.Res _=>true | _=>false) andalso
          !scratch=initial+1024
      else (case result of Exn.Exn(Fail "controller")=>kind=1 orelse kind=4
          | Exn.Exn Interrupt=>kind>1 | _=>false) andalso !scratch=initial
  in print("controller diag room="^Int.toString room^
       " kind="^Int.toString kind^" entered="^Bool.toString(!entered)^
       " live="^Bool.toString(!live)^" initial="^Int.toString initial^
       " final="^Int.toString(!scratch)^" expected="^
       Bool.toString expected^" result="^
       (case result of Exn.Res _=>"returned"
         | Exn.Exn error=>General.exnMessage error)^"\n");
     expected andalso not(!live) end
in one 1023 0 andalso List.all(one 1024) [0,1,2,3,4] end
fun test_packed_workspace () = let
  val workspace=Codec.new_identity_workspace()
  val unsealed=case Exn.capture (#reserve workspace) 1 of
      Exn.Exn(CodecFailure(Internal "unsealed checked workspace"))=>true
    | _=>false
  val cap=Codec.V2Syntax.scratch_limit
  val _= #seal workspace (137,200)
  val exact= #reserve workspace (cap-137)
  val denied=not(#reserve workspace 1)
  val _= #release workspace (cap-137)
  val retry= #reserve workspace (cap-137)
  val _= #release workspace (cap-137)
in unsealed andalso exact andalso denied andalso retry end
fun test_checked_identity_last () = !test_identity_report
fun test_checked_identity_probe probe = test_identity_probe:=probe
val test_checked_identity_key = identity_from_text
fun test_checked_rank_debit action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val old_bytes= !codec_compare_bytes
      val old_steps= !codec_compare_steps
      val bytes=ref 0 and steps=ref 0
      val _=codec_compare_bytes:=(fn n=>bytes:= !bytes+n)
      val _=codec_compare_steps:=(fn()=>steps:= !steps+1)
      val result=Exn.capture(fn()=>Thread_Attributes.with_attributes original
        (fn _=>action()))()
      val _=codec_compare_bytes:=old_bytes
      val _=codec_compare_steps:=old_steps
    in (Exn.release result,!steps,!bytes) end)
fun test_checked_rank_order values =
  codec_guard Codec.limit (fn()=>let
    val texts=Vector.fromList values
    val count=Vector.length texts
    val meter as Codec.V2Syntax.Meter {scratch,peak,...}=
      Codec.V2Syntax.new_meter()
    val fee=3*(32+8*count)
    val _=Codec.V2Syntax.reserve meter fee
    val ranks=Codec.V2Syntax.canonical_text_ranks meter count
      (fn i=>Vector.sub(texts,i))
    fun pair i j=Int.compare(Vector.sub(ranks,i),Vector.sub(ranks,j))=
      String.compare(Vector.sub(texts,i),Vector.sub(texts,j))
    val exact=Vector.foldri(fn(i,_,ok)=>ok andalso
      Vector.foldri(fn(j,_,good)=>good andalso pair i j) true texts)
      true texts
    val charged= !scratch=fee andalso !peak=fee
    val _=Codec.V2Syntax.release meter fee
  in exact andalso charged andalso !scratch=0 end) ()
fun test_checked_rank_guard cut action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val old= !test_identity_rank_cut
      val _=test_identity_rank_cut:=cut
      val result=Exn.capture(fn()=>Thread_Attributes.with_attributes original
        (fn _=>action()))()
      val _=test_identity_rank_cut:=old
    in Exn.release result end)
fun test_checked_rank_budget action = test_checked_rank_guard 1 action
fun test_checked_identity_size_parity witness state =
  codec_guard Codec.limit (fn()=>let
    val wire=Codec.encode_v2 witness state
    val meter=Codec.V2Syntax.new_meter()
    val arena=Codec.V2Syntax.parse meter {owner=wire,start=0,len=size wire}
    val prepared=Codec.V2Syntax.prepare_with true meter arena
    val (selected,logical)=Codec.V2Syntax.with_prepared prepared
      (fn{compact,legacy_size,view,...}=>let
        val selected=Option.isSome compact
        val _= #close view ()
        (* Keep fixed factory charges until this private meter and the
           prepared record leave the whole fixture callee together. *)
      in (selected,legacy_size) end)
  in selected andalso logical=size(Codec.encode witness state) end) ()
fun test_checked_identity_mode enabled room action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val old_enabled= !test_compact_enabled
      val old_room= !test_identity_room
      val old_chosen= !test_identity_chosen
      val old_seal= !test_identity_seal_on_publish
      val old_cleanups= !test_identity_cleanups
      val _=test_compact_enabled:=enabled
      val _=test_identity_room:=room
      val _=test_identity_chosen:=0
      val _=test_identity_seal_on_publish:=enabled
      val _=test_identity_cleanups:=[]
      val result=Exn.capture (fn()=>Thread_Attributes.with_attributes original
        (fn _=>action())) ()
      val report={chosen= !test_identity_chosen,
                  cleanups=rev(!test_identity_cleanups)}
      val _=test_compact_enabled:=old_enabled
      val _=test_identity_room:=old_room
      val _=test_identity_chosen:=old_chosen
      val _=test_identity_seal_on_publish:=old_seal
      val _=test_identity_cleanups:=old_cleanups
      val _=test_identity_report:=report
    in (Exn.release result,report) end)
fun test_checked_identity_stamp_budget action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val old= !test_identity_stamp_cut
      val comparison= !Codec.comparison_budget
      val _=test_identity_stamp_cut:=true
      val result=Exn.capture (fn()=>Thread_Attributes.with_attributes original
        (fn _=>action())) ()
      val _=test_identity_stamp_cut:=old
      val _=Codec.comparison_budget:=comparison
    in Exn.release result end)
fun test_checked_identity_owner_budget action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val old= !test_identity_owner_cut
      val _=test_identity_owner_cut:=true
      val result=Exn.capture (fn()=>Thread_Attributes.with_attributes original
        (fn _=>action())) ()
      val _=test_identity_owner_cut:=old
    in Exn.release result end)
fun test_checked_identity_budget limit action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val old= !test_identity_work_limit
      val _=test_identity_work_limit:=limit
      val result=Exn.capture (fn()=>Thread_Attributes.with_attributes original
        (fn _=>action())) ()
      val _=test_identity_work_limit:=old
    in Exn.release result end)
fun test_checked_identity_fill_output action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val old= !test_identity_fill_output
      val _=test_identity_fill_output:=true
      val result=Exn.capture(fn()=>Thread_Attributes.with_attributes original
        (fn _=>action()))()
      val _=test_identity_fill_output:=old
    in Exn.release result end)
fun test_checked_identity_output limit action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val old= !Codec.V2Syntax.test_length_output_limit
      val _=Codec.V2Syntax.test_length_output_limit:=limit
      val result=Exn.capture (fn()=>Thread_Attributes.with_attributes original
        (fn _=>action())) ()
      val _=Codec.V2Syntax.test_length_output_limit:=old
    in Exn.release result end)


structure CellHintFixture = struct
open Codec
structure V=V2Syntax
fun values counter = ordered_numeric_counter(ref(numeric_core counter))
fun scratch(V.Meter{scratch,...}) = !scratch
fun oracle updates = foldl(fn(fs,t)=>foldl(fn(f,t)=>dadd f
  (1+(case Redblackmap.peek(t,f) of NONE=>0 | SOME n=>n)) t) t fs)
  (dempty Int.compare) updates
fun protected action = Thread_Attributes.with_attributes
  Thread_Attributes.no_interrupts (fn original=>let
    val old= !codec_restore_step
    val result=Exn.capture(fn()=>Thread_Attributes.with_attributes original
      (fn _=>action())) ()
    val _=codec_restore_step:=old
    val _=test_hint_publish:=(fn()=>())
  in Exn.release result end)
fun run cached uniform updates stop kind = protected(fn()=>let
  val meter=V.new_meter()
  val _=V.reserve meter 256
  val pool:count_hint_pool={enabled=ref true,live=ref 0}
  val total=ref 0
  val first=case updates of []=>[] | fs::_=>fs
  val counter=if uniform then new_uniform_counter first total
    else new_numeric_counter()
  fun visit f=f counter
  val reclaim=reclaim_numeric_hints pool (SOME meter) visit
  val events=ref []
  val _=codec_restore_step:=(fn n=>(events:=n:: !events;
    if length(!events)=stop then
      if kind=0 then raise CodecFailure(Resource "restore work")
      else if kind=1 then raise Interrupt
      else Thread.interrupt(Thread.self()) else ()))
  fun bump fs=let val prior= !total val _=total:=prior+1
    in if cached then increment_cached_features reclaim pool meter
        prior counter fs
      else increment_count_features (SOME meter) prior counter fs end
  val outcome=Exn.capture(fn()=>List.app bump updates) ()
  val got=values counter
  val _=finish_numeric_hints pool (SOME meter) visit
  val clean= !(#live pool)=0 andalso
    (case !counter of NumericCellHints _=>false | _=>true)
  val _=close_numeric_counter (SOME meter) counter
  val _=V.release meter 256
  val result=case outcome of Exn.Res()=>"ok"
    | Exn.Exn(CodecFailure(Resource name))=>name
    | Exn.Exn Interrupt=>"interrupt"
    | Exn.Exn error=>General.exnMessage error
in (got,rev(!events),result,clean andalso scratch meter=0) end)
val changes=[[~17,0,3],[~17,0,5],[~17,0,5],[0,3],[0,3,8,13],[],[5]]
fun sequences () = let
  val _=test_hint_hits:=0
  fun one uniform = let
    val actual=run true uniform changes ~1 0
    val expected=run false uniform changes ~1 0
  in actual=expected andalso #1 actual=dlist(oracle changes) andalso
    #3 actual="ok" andalso #4 actual end
in List.all one [false,true] andalso !test_hint_hits>0 end
fun growth () = let
  fun one denied=protected(fn()=>let
    val meter=V.new_meter()
    val _=V.reserve meter 256
    val pool:count_hint_pool={enabled=ref true,live=ref 0}
    val counter=new_numeric_counter()
    val alias=counter
    val _=List.app(increment_numeric_counter(SOME meter) counter) [0,1,2]
    val original=case numeric_core counter of NumericTree t=>dfind 0 t
      | _=>raise Fail "seed grew"
    val room=if denied then 0 else 8000
    val fill=V.scratch_limit-256-room
    val _=V.reserve meter fill
    fun visit f=f counter
    val reclaim=reclaim_numeric_hints pool (SOME meter) visit
    val _=test_hint_reclaims:=0
    val _=ensure_numeric_hints reclaim pool meter counter 128
    val _=increment_cached_features reclaim pool meter 0 alias [0,1,2,3]
    val same=case numeric_core counter of NumericBuckets{buckets,...}=>
        not denied andalso Array.length buckets=2 andalso
        PolyML.pointerEq(original,dfind 0 (Array.sub(buckets,
          counter_position(Array.length buckets) 0)))
      | NumericFixed t=>denied andalso PolyML.pointerEq(original,dfind 0 t)
      | _=>false
    val got=values counter=[(0,2),(1,2),(2,2),(3,1)]
    val disabled=not(!(#enabled pool)) andalso !(#live pool)=0 andalso
      !test_hint_reclaims=1
    val _=finish_numeric_hints pool (SOME meter) visit
    val _=close_numeric_counter (SOME meter) counter
    val _=V.release meter (fill+256)
  in same andalso got andalso disabled andalso scratch meter=0 end)
in one false andalso one true end
fun guards () = protected(fn()=>let
  val meter=V.new_meter() val _=V.reserve meter 256
  val pool:count_hint_pool={enabled=ref true,live=ref 0}
  val total=ref 0
  val counter=new_uniform_counter [1,2] total
  fun visit f=f counter
  val reclaim=reclaim_numeric_hints pool (SOME meter) visit
  fun bump fs=let val n= !total val _=total:=n+1
    in increment_cached_features reclaim pool meter n counter fs end
  val _=bump [1,2] val _=bump [1,2]
  val uniform=numeric_hint_capacity counter=0
  val _=bump [2,3]
  val _=test_hint_hits:=0
  val old_writes= !test_hint_writes
  val _=bump [2,3]
  val hits= !test_hint_hits=2 andalso !test_hint_writes=old_writes
  val expected=values counter=[(1,2),(2,4),(3,2)]
  val fired=ref false
  val _=codec_restore_step:=(fn _=>if !fired then () else
    (fired:=true;close_numeric_counter (SOME meter) counter))
  val stopped=Exn.capture(fn()=>bump [2,3]) ()
  val closed=case stopped of Exn.Exn(CodecFailure(Internal "closed counter"))
    =>true | _=>false
  val _=finish_numeric_hints pool (SOME meter) visit
  val _=close_numeric_counter (SOME meter) counter
  val _=V.release meter 256
in uniform andalso hits andalso expected andalso closed andalso
  !(#live pool)=0 andalso scratch meter=0 end)
fun faults () = let
  val count=foldl(fn(fs,n)=>length fs+n) 0 changes
  fun one stop kind=let
    val actual=run true false changes stop kind
    val expected=run false false changes stop kind
  in actual=expected andalso #4 actual end
in List.all(fn stop=>List.all(one stop) [0,1,2])
  (List.tabulate(count,fn i=>i+1)) andalso sequences() end
fun atomic () = protected(fn()=>let
  fun one asynchronous=let
    val meter=V.new_meter() val _=V.reserve meter 256
    val pool:count_hint_pool={enabled=ref true,live=ref 0}
    val counter=new_numeric_counter()
    fun visit f=f counter
    val reclaim=reclaim_numeric_hints pool (SOME meter) visit
    val _=increment_cached_features reclaim pool meter 0 counter [1]
    val _=test_hint_publish:=(fn()=>if asynchronous then
      Thread.interrupt(Thread.self()) else raise Interrupt)
    val outcome=Exn.capture(fn()=>increment_cached_features reclaim pool
      meter 1 counter [2]) ()
    val _=test_hint_publish:=(fn()=>())
    val _=increment_cached_features reclaim pool meter 2 counter [2]
    val exact=values counter=[(1,1),(2,2)]
    val interrupted=case outcome of Exn.Exn Interrupt=>true | _=>false
    val _=finish_numeric_hints pool (SOME meter) visit
    val _=close_numeric_counter (SOME meter) counter
    val _=V.release meter 256
  in exact andalso interrupted andalso scratch meter=0 end
in one false andalso one true end)
end
fun test_cell_hint_sequences () = CellHintFixture.sequences()
fun test_cell_hint_growth () = CellHintFixture.growth()
fun test_cell_hint_guards () = CellHintFixture.guards()
fun test_cell_hint_faults () = CellHintFixture.faults()
fun test_cell_hint_atomic () = CellHintFixture.atomic()

fun test_neutral_mode enabled action = let
  val prior = !test_neutral_disabled
  val _ = test_neutral_disabled := not enabled
  val _ = test_neutral_hits := 0
  val _ = test_neutral_misses := 0
  val result = Exn.capture action ()
  val _ = test_neutral_disabled := prior
in (Exn.release result,!test_neutral_hits,!test_neutral_misses) end

fun test_neutral_sharing ctx wire mode = codec_guard Codec.limit (fn()=>let
  val meter = Codec.V2Syntax.new_meter ()
  val arena = Codec.V2Syntax.parse meter {owner=wire,start=0,len=size wire}
  val prepared = Codec.V2Syntax.prepare meter arena
  val Context {compatibility=descriptor,...} = ctx
  val other = valOf(List.find (fn text=>text<>descriptor)
    (Vector.foldr (op ::) [] (#atoms arena)))
  val _=if mode=8 then hhAuthority.fixture_available false else ()
  val proof = Codec.new_v2_certificates (fn()=>()) ctx prepared
  val _=hhAuthority.fixture_available true
  val Codec.V2Syntax.Meter {scratch,...} = meter
  val base = #test_charge proof ()
  val initial = !scratch
  val _ = test_neutral_hits := 0
  val _ = test_neutral_misses := 0
  fun get name = #neutral proof name 0
  fun use name value = #use_neutral proof name 0 value
  fun rejected result = case result of
      Exn.Exn (CodecFailure (Internal _))=>true | _=>false
  fun evict () = let
    val amount = Codec.V2Syntax.scratch_limit- !scratch+1
    val _ = Codec.V2Syntax.reserve meter amount
  in Codec.V2Syntax.release meter amount end
  val result = Exn.capture (fn()=>case mode of
      0=>let val first=get descriptor val second=get descriptor
        in use descriptor first; use descriptor second;
          !test_neutral_hits=1 andalso !test_neutral_misses=1 end
    | 1=>let
        val first=get descriptor
        val foreign=get other
        val again=get descriptor
        val cached=get descriptor
      in use descriptor first; use other foreign; use descriptor again;
        use descriptor cached;
        rejected(Exn.capture (use other) cached) andalso
        !test_neutral_hits=1 andalso !test_neutral_misses=3 end
    | 2=>let
        val _=test_neutral_force_deny:=true
        val first=get descriptor
        val _=test_neutral_force_deny:=false
        val _=use descriptor first
      in #test_charge proof()=base andalso
        !test_neutral_hits=0 andalso !test_neutral_misses=1 end
    | 3=>let
        val first=get descriptor
        val _=evict()
        val second=get descriptor
      in use descriptor first; use descriptor second;
        #test_charge proof()=0 andalso !test_neutral_hits=0 andalso
        !test_neutral_misses=2 end
    | 4=>let
        val fired=ref false
        val _=test_neutral_probe:=(fn at=>if at="admit" then
          (fired:=true;evict()) else ())
        val first=get descriptor
        val _=test_neutral_probe:=(fn _=>())
      in use descriptor first; !fired andalso #test_charge proof()=0 end
    | 5=>let
        val first=get descriptor
        val _=Context.restore(Context.snapshot())
        val result=Exn.capture get descriptor
      in case result of Exn.Exn(CodecFailure(Unauthorized _))=>true
        | _=>false end
    | 9=>let
        val first=get descriptor
        val copy=String.implode(List.tabulate(size descriptor,
          fn i=>String.sub(descriptor,i)))
        fun limited maximum = let
          val previous= !codec_compare_steps
          val steps=ref 0
          val _=codec_compare_steps:=(fn()=>
            (steps:= !steps+1;if !steps>maximum then
              raise CodecFailure(Resource "comparison work") else ()))
          val outcome=Exn.capture get copy
          val _=codec_compare_steps:=previous
        in case outcome of
            Exn.Exn(CodecFailure(Resource "comparison work"))=>true
          | _=>false end
        val lookup=limited 0
        val property=limited 1
        val previous= !codec_compare_bytes
        val prior_cache= !codec_compare_cache
        val _=codec_compare_cache:=NONE
        val _=codec_compare_bytes:=(fn _=>raise Interrupt)
        val stopped=Exn.capture get copy
        val _=codec_compare_bytes:=previous
        val _=codec_compare_cache:=prior_cache
        val _=use descriptor first
        val fresh=get copy
      in use copy fresh;
        lookup andalso property andalso
        (case stopped of Exn.Exn Interrupt=>true | _=>false) andalso
        !test_neutral_misses=1 end
    | kind=>if kind=6 orelse kind=7 then let
        val _=test_neutral_probe:=(fn at=>if at="admit" then
          (if kind=6 then raise Interrupt else raise Fail "neutral allocation")
          else ())
        val stopped=Exn.capture get descriptor
        val balanced= #test_charge proof()=base andalso !scratch=initial
        val _=test_neutral_probe:=(fn _=>())
        val fresh=get descriptor
      in use descriptor fresh; balanced andalso
        (case stopped of Exn.Exn Interrupt=>kind=6
          | Exn.Exn(Fail "neutral allocation")=>kind=7 | _=>false) end
      else if kind=8 then let val first=get descriptor
        val second=get descriptor
      in use descriptor first; use descriptor second;
        #test_charge proof()=0 andalso
        !test_neutral_hits=0 andalso !test_neutral_misses=2 end
      else false) ()
  val _=test_neutral_probe:=(fn _=>())
  val _=test_neutral_disabled:=false
  val _=test_neutral_force_deny:=false
  val _= #close proof ()
in Exn.release result end) ()

(* Appended only to the already isolated codec fixture implementation. *)
structure ScalarGoalFixture = struct
structure V = Codec.V2Syntax
fun arena n width extra : V.arena = let
  val {descriptors,types,terms,goals,bindings,documents,rows,...}=
    LengthFixture.arena n
  val atom=String.implode(List.tabulate(width,fn i=>
    if i mod 3=0 then #"\000" else if i mod 3=1 then #"\255" else #":"))
  val terms=Vector.concat[Vector.tabulate(V.table_length terms,
      fn i=>V.table_sub(terms,i)),
    Vector.tabulate(extra,fn i=>V.Apply(5+i,0))]
  val last={hypotheses=Vector.fromList[0,0],
    conclusion=Vector.length terms-1}
  val goals=Vector.concat[goals,Vector.fromList[last,last]]
in {atoms=Vector.fromList[atom,"thy","pair","triple","x","bool","C",""],
  descriptors=descriptors,types=types,terms=V.owned_table terms,goals=goals,
  bindings=bindings,documents=documents,rows=rows} end
fun run factory data limit budget stop evict =
  LengthFixture.run_factory factory (fn _=>data)
    limit budget stop evict 2
fun old data = run V.test_ecb_materializer data
fun current data = run V.materializer data
fun pair data limit budget stop evict =
  old data limit budget stop evict=current data limit budget stop evict
fun traces () = let
  val extremes=(case Int.minInt of NONE=>[] | SOME n=>[n]) @
    (case Int.maxInt of NONE=>[] | SOME n=>[n])
  val numbers=[~1,0,1,9,10,99,100,255,256,999,1000,4096,4097] @ extremes
  val bounds=List.all(fn n=>pair(arena n 4 0) NONE NONE NONE false) numbers
  val binary=List.all(fn width=>pair(arena 4097 width 0)
    NONE NONE NONE false) [0,1,9,10,99,100,255,256,257,8193]
  val ids=List.all(fn n=>pair(arena 100 4 n)
    NONE NONE NONE false) [8,9,10,98,99,100,254,255,256,1025]
in bounds andalso binary andalso ids end
fun fields () = codec_guard 1000000 (fn()=>let
  val data=arena 4097 257 256
  val view=V.materializer (V.new_meter()) data
  val prior=V.test_ecb_materializer (V.new_meter()) data
  val _=V.test_scalar_text_calls:=0
  val _=V.test_scalar_width_calls:=0
  val _=Vector.appi(fn(i,_)=> #validate_goal view i) (#goals data)
  val no_text= !V.test_scalar_text_calls=0 andalso
    !V.test_scalar_width_calls>256
  val exact=Vector.foldli(fn(i,_,ok)=>
    ok andalso #goal view i= #goal prior i) true (#goals data)
  val rendered= !V.test_scalar_text_calls>256
  val texts= !V.test_scalar_text_calls
  val widths= !V.test_scalar_width_calls
  val _=Vector.appi(fn(i,_)=> #validate_goal view i) (#goals data)
in no_text andalso exact andalso rendered andalso
  !V.test_scalar_text_calls=texts andalso !V.test_scalar_width_calls=widths
end) ()
fun programs () = codec_guard 1000000 (fn()=>let
  val data=arena 10000 255 100
  fun recorded render = let
    val words=ref ([]:int list)
    fun begin_program _ (header:V.program_header) =
      (words := [#length header,#nodes_size header,#hyp_size header,
          #hypotheses header,#conclusion header,#node_count header] @ !words;
       SOME{word=fn n=>words:=n:: !words,complete=fn()=>(),abort=fn()=>()})
    val capture={summary=fn _=>(),begin_program=begin_program}
      :V.program_capture
    val view=V.materializer_with_capture capture (V.new_meter()) data
    val _=Vector.appi(fn(i,_)=>if render then ignore(#goal view i)
      else #validate_goal view i) (#goals data)
  in rev(!words) end
in recorded false=recorded true end) ()
fun limits () = let
  val data=arena 4097 257 100
  val output=List.all(fn n=>pair data (SOME n) NONE NONE false)
    [0,1,16,32,64,128,256,1024,4096,16384]
  val work=List.all(fn n=>pair data NONE (SOME n) NONE false)
    [0,1,4,9,24,64,128,256,1024,4096]
  val wide=List.all(fn data=>pair data NONE NONE NONE false)
    [LengthFixture.wide false,LengthFixture.wide true]
in output andalso work andalso wide andalso
  pair data NONE NONE NONE true end
fun interrupts () = let
  val data=arena 4097 257 10
  val (_,events,_,_,_,_,_)=old data NONE NONE NONE false
  val kinds=Lib.mk_set(map #1 events)
  fun positions kind = let
    val all=List.mapPartial(fn(i,(name,_))=>
      if name=kind then SOME(i+1) else NONE)
      (ListPair.zip(List.tabulate(length events,I),events))
  in [hd all,List.nth(all,length all div 2),List.last all] end
  val cuts=Lib.mk_set(List.concat(map positions kinds))
  fun one at = pair data NONE NONE (SOME at) false andalso let
    val (first,_,_,retry,_,_,unchanged)=
      current data NONE NONE (SOME at) false
  in String.isSubstring "Interrupt" first andalso unchanged andalso
    (case retry of SOME text=>String.isPrefix "ok:" text | NONE=>false) end
in length cuts>=10 andalso List.all one cuts end
(* Small fixture limits force aggregate saturation without a large arena.
   Each node still fits; an invalid later conclusion must win over output. *)
fun saturated invalid : V.arena =
  {atoms=Vector.fromList["a","x"],descriptors=Vector.fromList[],
   types=Vector.fromList[V.Var 0],
   terms=V.owned_table(Vector.tabulate(12,fn _=>V.Free(1,0))),
   goals=Vector.fromList[{hypotheses=Vector.tabulate(12,I),
     conclusion=if invalid then 12 else 11}],
   bindings=Vector.fromList[],documents=Vector.fromList[],
   rows=Vector.fromList[]}
fun saturation () = let
  val data=saturated false
  val (result,events,_,_,_,_,_)=current data (SOME 32) NONE NONE false
  val epochs=List.filter(fn(name,_)=>name="epoch") events
in pair data (SOME 32) NONE NONE false andalso
  String.isSubstring "v2 canonical output" result andalso
  length epochs=1 andalso
  List.last events=("size",33) end
fun later_error () = let
  val data=saturated true
  val (result,_,_,_,_,_,unchanged)=current data (SOME 32) NONE NONE false
  val (_,events,_,_,_,_,_)=old data (SOME 32) NONE NONE false
  val cuts=List.tabulate(length events,fn i=>i+1)
  fun one at=pair data (SOME 32) NONE (SOME at) false
in pair data (SOME 32) NONE NONE false andalso unchanged andalso
  String.isSubstring "v2 reference" result andalso List.all one cuts end
end
fun test_scalar_goal_saturation ()=ScalarGoalFixture.saturation()
fun test_scalar_goal_later_error ()=ScalarGoalFixture.later_error()
fun test_scalar_goal_traces ()=ScalarGoalFixture.traces()
fun test_scalar_goal_fields ()=ScalarGoalFixture.fields()
fun test_scalar_goal_programs ()=ScalarGoalFixture.programs()
fun test_scalar_goal_limits ()=ScalarGoalFixture.limits()
fun test_scalar_goal_interrupts ()=ScalarGoalFixture.interrupts()

(* Isolated oracle: identical builder programs and semantic debit ledgers.
   Only optional header admission differs; the eager planner stays unchanged. *)
structure StreamGoalFixture = struct
structure V = Codec.V2Syntax
fun semantic (name,_) = List.exists(fn key=>key=name)
  ["step","decimal","size","output","epoch"]
fun recorded enabled evict data budget stop = codec_guard 1000000 (fn()=>let
  val previous= !V.test_stream_enabled
  val _=V.test_stream_enabled:=enabled
  val meter=V.new_meter()
  val V.Meter {scratch,work,...}=meter
  val builder=V.new_program_builder meter (Vector.length(#goals data))
  val view=V.materializer_with_stream (#capture builder)
    (#stream builder) meter data
  val _=V.test_stream_enabled:=previous
  val _=Vector.appi(fn(i,_)=>ignore(#goal_size view i)) (#goals data)
  val _=if not evict then () else let
    val amount=V.scratch_limit- !scratch+1
    val _=V.reserve meter amount
  in V.release meter amount end
  val _= #enable builder ()
  val _=case budget of NONE=>() | SOME n=>let
    val Codec.Work {expansion,expansion_limit,...}= !work
  in work:=Codec.Work {index=ref 0,expansion=expansion,
    index_limit=n,expansion_limit=expansion_limit} end
  val events=ref([] : (string * IntInf.int) list)
  val index=ref 0
  fun event value=if semantic value then
    (events:=value:: !events;index:= !index+1;
     if stop=SOME(!index) then raise Interrupt else ()) else ()
  val _=V.test_length_event:=event
  val before_calls= !V.test_stream_calls
  val result=Exn.capture(fn()=>
    (Vector.appi(fn(i,_)=> #validate_goal view i) (#goals data);
     Vector.foldr(fn(program,rest)=>
       Word8Vector.foldr(op ::) [] program::rest) [] (#freeze builder()))) ()
  val calls= !V.test_stream_calls-before_calls
  val _=V.test_length_event:=(fn _=>())
  val trace=rev(!events)
  val _= #close builder ()
  val _= #close view ()
  val charge= !scratch
  val value=case result of Exn.Res programs=>SOME programs | _=>NONE
  val error=case result of Exn.Res _=>"ok"
    | Exn.Exn cause=>General.exnMessage cause
in (value,error,trace,charge,calls) end) ()
fun parity () = let
  fun one (n,width,extra)=let
    val data=ScalarGoalFixture.arena n width extra
    val (old,cause,trace,charge,_)=recorded false false data NONE NONE
    val (now,why,events,held,calls)=recorded true false data NONE NONE
  in old=now andalso cause=why andalso trace=events andalso
    charge=0 andalso held=0 andalso calls=Vector.length(#goals data) end
  val base=LengthFixture.arena 0
  val tiny={atoms= #atoms base,descriptors= #descriptors base,
    types=Vector.fromList[V.Var 0],
    terms=V.owned_table(Vector.fromList[V.Free(4,0)]),
    goals=Vector.fromList[{hypotheses=Vector.fromList[],conclusion=0}],
    bindings= #bindings base,documents= #documents base,rows= #rows base}
    :V.arena
  val (old_tiny,cause,trace,charge,_)=recorded false false tiny NONE NONE
  val (new_tiny,why,events,held,calls)=recorded true false tiny NONE NONE
  val minimal=old_tiny=new_tiny andalso cause=why andalso trace=events andalso
    charge=0 andalso held=0 andalso calls=1
in minimal andalso List.all one
  [(0,0,0),(9,9,8),(10,10,9),(255,255,98),
   (256,256,99),(4097,257,256)] end
fun fallback () = let
  val data=ScalarGoalFixture.arena 4097 257 100
  val (old,cause,trace,charge,_)=recorded false false data NONE NONE
  val (now,why,events,held,calls)=recorded true true data NONE NONE
in old=now andalso cause=why andalso trace=events andalso
  charge=0 andalso held=0 andalso calls=0 end
fun limits () = let
  val data=ScalarGoalFixture.arena 4097 257 10
  fun one n=let
    val (old,cause,trace,charge,_)=recorded false false data (SOME n) NONE
    val (now,why,events,held,_)=recorded true false data (SOME n) NONE
  in old=now andalso cause=why andalso trace=events andalso charge=held end
  val (_,_,trace,_,_)=recorded false false data NONE NONE
  val count=length trace
  fun cut n=let
    val (old,cause,events,charge,_)=recorded false false data NONE (SOME n)
    val (now,why,actual,held,_)=recorded true false data NONE (SOME n)
  in old=now andalso cause=why andalso events=actual andalso charge=held end
in List.all one [0,1,4,9,24,64,128,256,1024,4096] andalso
  List.all cut [1,2,count div 4,count div 2,count-1,count] end
fun room () = codec_guard 1000000 (fn()=>let
  val data=ScalarGoalFixture.arena 4097 257 10
  val meter as V.Meter {scratch,...}=V.new_meter()
  val builder=V.new_program_builder meter (Vector.length(#goals data))
  val view=V.materializer_with_stream (#capture builder)
    (#stream builder) meter data
  val _=Vector.appi(fn(i,_)=>ignore(#goal_size view i)) (#goals data)
  val fee= V.stream_header_fee (#header_owner builder)
  fun admits ()=V.test_stream_packed_room meter data view true fee
    (!(#total builder)) (!(#maximum builder)) (IntInf.fromInt Codec.limit)
  fun at n = let val _=V.reserve meter n
    val result=admits()
    val _=V.release meter n
  in result end
  fun boundary lo hi=if hi-lo<=1 then lo else let
    val middle=lo+(hi-lo) div 2
  in if at middle then boundary middle hi else boundary lo middle end
  val n=boundary 0 (V.scratch_limit- !scratch)
  val _=V.reserve meter n
  val live=admits()
  val old_false=not(V.test_stream_packed_room meter data view true 0
    (!(#total builder)) (!(#maximum builder)) (IntInf.fromInt Codec.limit))
  val _= #drop_headers builder ()
  val dead=V.test_stream_packed_room meter data view false 0
    (!(#total builder)) (!(#maximum builder)) (IntInf.fromInt Codec.limit)
  val _=V.reserve meter 1
  val denied=not(V.test_stream_packed_room meter data view false 0
    (!(#total builder)) (!(#maximum builder)) (IntInf.fromInt Codec.limit))
  val _=V.release meter (n+1)
  val _= #close builder ()
  val _= #close view ()
in fee>0 andalso live andalso old_false andalso dead andalso denied
  andalso !scratch=0 end) ()

fun fixed () = codec_guard 1000000 (fn()=>let
  val data=ScalarGoalFixture.arena 4097 257 10
  val prior=V.materializer (V.new_meter()) data
  val _=ignore(#goal_size prior 0)
  val peak= #planning_peak prior ()
  val _= #close prior ()
  val meter as V.Meter {scratch,...}=V.new_meter()
  val builder=V.new_program_builder meter (Vector.length(#goals data))
  val view=V.materializer_with_stream (#capture builder)
    (#stream builder) meter data
  val amount=V.scratch_limit- !scratch-peak-2047
  val _=V.reserve meter amount
  val _=ignore(#goal_size view 0)
  val denied=V.stream_header_fee (#header_owner builder)=0
  val _=V.release meter amount
  val _=Vector.appi(fn(i,_)=>ignore(#goal_size view i)) (#goals data)
  val _= #enable builder ()
  val _=Vector.appi(fn(i,_)=> #validate_goal view i) (#goals data)
  val programs=Vector.foldr(fn(program,rest)=>
    Word8Vector.foldr(op ::) [] program::rest) [] (#freeze builder())
  val _= #close builder ()
  val _= #close view ()
  val (old,_,_,_,_)=recorded false false data NONE NONE
in denied andalso old=SOME programs andalso !scratch=0 end) ()
fun registry () = codec_guard 1000000 (fn()=>let
  val data=ScalarGoalFixture.arena 4097 257 0
  val meter as V.Meter {scratch,evictions,...}=V.new_meter()
  val builder=V.new_program_builder meter (Vector.length(#goals data))
  val view=V.materializer_with_stream (#capture builder)
    (#stream builder) meter data
  val original= !evictions
  val baseline= !scratch
  val _=ignore(#goal_size view 0)
  val fee=V.stream_header_fee (#header_owner builder)
  val registered=length(!evictions)=length original+1
  val current= !evictions
  val _=V.reserve meter 96
  val intruder=ref(NONE : (unit -> unit) option)
  val _=evictions:=intruder::current
  val stopped=Exn.capture (#drop_headers builder) ()
  val held=V.stream_header_fee (#header_owner builder)=fee
  val _=evictions:=current
  val _= #drop_headers builder ()
  val same=PolyML.pointerEq(!evictions,original)
  val _=V.release meter 96
  val clean= !scratch=baseline
  val _= #close builder ()
  val _= #close view ()
in fee>=2048 andalso registered andalso held andalso same andalso clean
  andalso !scratch=0 andalso
  (case stopped of Exn.Exn(CodecFailure(Internal
    "stream registration order"))=>true | _=>false) end) ()

end
fun test_stream_goal_parity ()=StreamGoalFixture.parity()
fun test_stream_goal_fallback ()=StreamGoalFixture.fallback()
fun test_stream_goal_limits ()=StreamGoalFixture.limits()
fun test_stream_goal_room ()=StreamGoalFixture.room()
fun test_stream_goal_fixed ()=StreamGoalFixture.fixed()
fun test_stream_goal_registry ()=StreamGoalFixture.registry()

structure StreamGoalEarly = struct
structure V = Codec.V2Syntax
fun run wire = let
  fun run enabled kind = codec_guard 1000000 (fn()=>let
    val meter as V.Meter {scratch,evictions,...}=V.new_meter()
    val arena=V.parse meter {owner=wire,start=0,len=size wire}
    val previous= !V.test_stream_enabled
    val _=V.test_stream_enabled:=enabled
    val fired=ref false
    val _=test_identity_probe:=(fn at=>if at="stream-preflight" then
      (fired:=true;if kind=0 then raise CodecFailure(Resource "early stream")
       else if kind=1 then raise Fail "early stream"
       else if kind=2 then raise Interrupt
       else Thread.interrupt(Thread.self())) else ())
    val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
      Thread_Attributes.private_interrupts (fn _=>V.prepare meter arena)) ()
    val _=test_identity_probe:=(fn _=>())
    val balance= !scratch
    val cause=case result of Exn.Exn error=>General.exnMessage error
      | _=>"unexpected success"
    val retried=V.prepare meter arena
    val size=V.with_prepared retried (fn{legacy_size,view,...}=>
      (#close view ();legacy_size))
    val final= !scratch
    val _=V.test_stream_enabled:=previous
  in (!fired,cause,balance,size,final,length(!evictions)) end) ()
  fun one kind=let val (fired,cause,balance,size,held,registered)=run false kind
    val (fired',cause',balance',size',held',registered')=run true kind
  in fired andalso fired' andalso cause=cause' andalso
    balance=balance' andalso size=size' andalso held=held' andalso
    registered=registered' end
in List.all one [0,1,2,3] end
end
fun test_stream_goal_early wire=StreamGoalEarly.run wire

structure TypeIdFixture = struct
open Codec
fun result (Exn.Res ())="ok"
  | result (Exn.Exn Interrupt)="interrupt"
  | result (Exn.Exn (Fail s))="fail:"^s
  | result (Exn.Exn (CodecFailure(Resource s)))="resource:"^s
  | result (Exn.Exn (CodecFailure(Internal s)))="internal:"^s
  | result (Exn.Exn e)="other:"^General.exnMessage e
fun run disabled canonical mode remaining observer =
  codec_guard 1000000 (fn()=>let
    val old_disabled= !test_type_ids_disabled
    val old_bytes= !codec_compare_bytes
    val old_steps= !codec_compare_steps
    val _=test_type_ids_disabled:=disabled
    val events=ref ([]:int list)
    val calls=ref 0
    fun compare ()=(calls:= !calls+1;events:=0:: !events;
      if observer=2 then raise Interrupt else old_steps())
    val _=if observer=0 then () else
      (codec_compare_steps:=compare;
       codec_compare_bytes:=(fn n=>(events:=n:: !events;old_bytes n)))
    val Work{index,expansion,...}=new_work 1000000
    val fuel=Work{index=index,expansion=expansion,
      index_limit=8000000,expansion_limit=4000000}
    val owner=ref()
    val layout=if canonical then PrecheckedLayout owner
      else RetainCanonical(SOME owner)
    val graph=new_recipe_graph NONE (ref(dempty codec_string_compare))
      fuel [] false false 30 (fn _=>()) layout
    fun define i parts=ignore(#verified graph
      (CheckedDefinition(owner,i,parts)))
    fun funty a b=[Text "t",Text "min",Text "fun",Index a,Index b]
    fun prepare ()=let
      val _=define 0 [Text "v",Text "'a"]
      val _=define 1 [Text "t",Text "min",Text "bool"]
      fun deep i=if i=11 then () else
        (define i (funty (if i=2 then 0 else i-1)
          (if i=2 then 0 else i-1));deep(i+1))
      val _=deep 2
      val _=define 11 (funty (if mode=1 then 2 else 10) 1)
      val _=define 12 [Text "C",Text "fixture",Text "P",Index 11]
      val _=define 13 [Text "F",Text "x",Index 10]
      val _=define 14 [Text "B",Index 0,Index 0]
      val _=define 15 [Text "L",Index 0,Index 14]
    in () end
    fun action ()=let
      val _=prepare()
      val _=calls:=0
      val _=events:=[]
      val _=expansion:=4000000-remaining
      val _=if mode=3 then ignore(#verified graph
          (CheckedDefinition(ref(),16,[Text "F",Text "x",Index 0])))
        else if mode=4 then define 16 [Text "F",Text "x",Index 29]
        else define 16 [Text "A",Index 12,
          Index(if mode=1 then 15 else if mode=2 then 14 else 13)]
      val _=if mode>=3 then () else #scope graph ([],Index 16)
    in () end
    val outcome=Exn.capture action ()
    val spent= !expansion-(4000000-remaining)
    val trace=rev(!events)
    val _=codec_compare_bytes:=old_bytes
    val _=codec_compare_steps:=old_steps
    val _=test_type_ids_disabled:=old_disabled
  in (result outcome,spent,trace) end)()
fun semantic ()=List.all(fn mode=>let
    val (a,_,_)=run true true mode 4000000 0
    val (b,_,_)=run false true mode 4000000 0
    val (c,_,_)=run false false mode 4000000 0
    val expected=case mode of 0=>"ok" | 1=>"ok"
      | 2=>"fail:application domain"
      | 3=>"internal:recipe certificate scope" | _=>"fail:forward"
  in a=expected andalso a=b andalso a=c end) [0,1,2,3,4]
fun work ()=let
  val (old,old_work,_)=run true true 0 4000000 0
  val (fast,fast_work,_)=run false true 0 4000000 0
  val (zero,_,_)=run false true 0 0 0
  val (small,_,_)=run false true 0 fast_work 0
  val (short,_,_)=run false true 0 (fast_work-1) 0
in old="ok" andalso fast=old andalso old_work>fast_work+1000 andalso
  zero="resource:expansion work" andalso small="ok" andalso
  short="resource:expansion work" end
fun hooks ()=let
  val old=run true true 0 4000000 1
  val current=run false true 0 4000000 1
  val (good,_,trace)=current
  val irq_old=run true true 0 4000000 2
  val irq_current=run false true 0 4000000 2
  val (interrupted,_,_)=irq_current
  val (retry,_,_)=run false true 0 4000000 0
in good="ok" andalso length trace>1000 andalso old=current andalso
  irq_old=irq_current andalso interrupted="interrupt" andalso retry="ok"
end
fun scope_test disabled depth shared = codec_guard 1000000 (fn()=>let
  val old= !test_type_ids_disabled
  val _=test_type_ids_disabled:=disabled
  val count=if shared then 5+3*depth else 4+depth
  val fuel=Work{index=ref 0,expansion=ref 0,
    index_limit=8000000,expansion_limit=200000000}
  val owner=ref()
  val graph=new_recipe_graph NONE (ref(dempty codec_string_compare))
    fuel [] false false count (fn _=>()) (case !V2Syntax.test_scope_override of NONE=>PrecheckedLayout owner
      | SOME slot=>ScopedPrecheckedLayout(owner,slot))
  fun define i parts=ignore(#verified graph
    (CheckedDefinition(owner,i,parts)))
  val _=define 0 [Text "t",Text "min",Text "bool"]
  val _=define 1 [Text "t",Text "min",Text "fun",Index 0,Index 0]
  val _=if shared then define 2
      [Text "t",Text "min",Text "fun",Index 0,Index 1] else ()
  val const=if shared then 3 else 2
  val leaf=if shared then 4 else 3
  val _=define const [Text "C",Text "fixture",Text "P",
    Index(if shared then 2 else 1)]
  val _=define leaf [Text "F",Text "p",Index 0]
  fun build 0 last=last
    | build n last=if shared then let
        val i=5+3*(depth-n)
        val _=define i [Text "A",Index const,Index last]
        val _=define(i+1)[Text "A",Index i,Index last]
      in build(n-1)(i+1) end else let
        val i=4+depth-n
        val _=define i [Text "A",Index const,
          Index last]
      in build(n-1)i end
  val outcome=Exn.capture(fn()=>
    #scope graph([],Index(build depth leaf)))()
  val _=test_type_ids_disabled:=old
in result outcome end)()
fun limits ()=
  (* A shared Boolean DAG exceeds the literal expanded-node cap without
     approaching the separate depth or actual-expansion-work limits. *)
  scope_test false 22 true="resource:scope depth/work" andalso
  scope_test true 22 true="resource:scope depth/work" andalso
  List.all(fn disabled=>scope_test disabled 4096 false="ok" andalso
    scope_test disabled 4097 false="resource:scope depth/work") [false,true]
end
fun test_type_ids_semantics ()=TypeIdFixture.semantic()
fun test_type_ids_work ()=TypeIdFixture.work()
fun test_type_ids_hooks ()=TypeIdFixture.hooks()
fun test_type_ids_limits ()=TypeIdFixture.limits()

structure ArityProofFixture = struct
open Codec
structure V=V2Syntax
fun rejected action = ((action();false)
  handle Fail "foreign arity"=>true | _=>false)
fun run enabled action=codec_guard Codec.limit (fn()=>let
  val meter=V.new_meter()
  val arity_proofs=ref(NONE:arity_proof_owner option)
  val misses=ref 0
  val atoms=Vector.fromList ["D","E","op","thy"]
  val types=Vector.fromList
    [V.Oper(3,2,Vector.fromList []),
     V.Oper(3,2,Vector.fromList [0]),V.Var 0]
  val offset=Vector.length types
  val now="D"
  val now_id=0
  fun atom i=Vector.sub(atoms,i)
  fun atom_id text=let
    fun find a b=if a=b then NONE else let
      val _=V.step meter()
      val middle=a+(b-a) div 2
    in case codec_string_compare(text,atom middle) of
        EQUAL=>SOME middle | LESS=>find a middle
      | GREATER=>find(middle+1)b end
  in find 0 (Vector.length atoms) end
  val registered=ref(dempty(list_compare Int.compare))
  fun close()=retire_arity_proofs meter arity_proofs
  fun install()=Thread_Attributes.with_attributes
    Thread_Attributes.no_interrupts
    (fn _=>arity_proofs:=allocate_arity_proofs meter offset)
  (* Model the existing proof owner's shared callback; production adds no
     registry cell. This host fixture controls that owner explicitly. *)
  val V.Meter{evictions,...}=meter
  val _=evictions:=[ref(SOME close)]
  val _=if enabled then install() else ()
        fun register_arities descriptor ids = let
        val descriptor_id = if same(descriptor,now) then now_id else
          case atom_id descriptor of SOME i => i | NONE =>
            raise CodecFailure (Internal "v2 descriptor atom")
        fun one i = if i>=offset then () else
          case Vector.sub(types,i) of V2Syntax.Var _ => ()
          | V2Syntax.Oper (thy,name,args) => let
              val _ = V2Syntax.step meter ()
              val cached=standard_arity_hooks () andalso
                cached_arity_proof arity_proofs i=descriptor_id
            in if cached then () else let
              (* A peek has returned only an integer before this reserve,
                 which may evict the owner. Reacquire only after success. *)
              val _=misses:= !misses+1
              val _ = V2Syntax.reserve meter 224
              val key = [descriptor_id,thy,name]
              val _ = case Redblackmap.peek(!registered,key) of
                  NONE => registered := dadd key (Vector.length args)
                    (!registered)
                | SOME n =>
                    (V2Syntax.release meter 224;
                     if n=Vector.length args then () else
                       raise Fail "foreign arity")
            in if standard_arity_hooks () then
                remember_arity_proof arity_proofs i descriptor_id else ()
            end end
      in app one ids end

  val outcome=Exn.capture action
    {call=register_arities,meter=meter,slot=arity_proofs,misses=misses,
     install=install,close=close}
  val cleanup=Exn.capture close()
in case outcome of Exn.Exn error=>Exn.reraise error
  | Exn.Res result=>(Exn.release cleanup;result) end)()
fun reuse()=run true (fn {call,meter,slot,misses,...}=>let
  val _=call "D" [0,0,2,3]
  val first= !misses
  val _=call "D" [0]
  val hit= !misses=first andalso cached_arity_proof slot 0=0
  val _=call "E" [0,0]
  val other= !misses=first+1 andalso cached_arity_proof slot 0=1
  val _=call "D" [0]
  val changed= !misses=first+2 andalso cached_arity_proof slot 0=0
  val V.Meter{work,...}=meter
  val Work{index,index_limit,...}= !work
  val prior= !index
  val _=index:=index_limit
  val limited=((call "D" [0];false)
    handle CodecFailure(Resource "index work")=>true | _=>false)
  val _=index:=prior
in first=1 andalso hit andalso other andalso changed andalso limited end)
fun foreign()=List.all(fn enabled=>run enabled
  (fn {call,slot,...}=>let
    val _=call "D" [0]
    val mismatch=rejected(fn()=>call "D" [1])
    val _=call "E" [1]
    val other=rejected(fn()=>call "E" [0])
    val _=call "D" [0]
  in mismatch andalso other andalso
    (not enabled orelse cached_arity_proof slot 0=0) end)) [false,true]
fun lifecycle()=run true (fn {call,meter,slot,misses,install,close}=>let
  val V.Meter{scratch,...}=meter
  val fee=1056+8*3
  val initial= !scratch
  val _=call "D" [0]
  (* Leave223 bytes so the actual old224-byte miss reservation evicts
     the helper between its scalar peek and reacquired remember. *)
  val amount=V.scratch_limit- !scratch-223
  val _=V.reserve meter amount
  val _=call "E" [0]
  val evicted=not(Option.isSome(!slot))
  val _=V.release meter amount
  val old= !misses
  val _=call "E" [0]
  val fallback= !misses=old+1 andalso !scratch=448
  val _=install()
  val _=call "D" [0]
  val retry=cached_arity_proof slot 0=0
  val _=close()
  val _=close()
  val refunded= !scratch=448
  val fill=V.scratch_limit- !scratch
  val _=V.reserve meter fill
  val _=install()
  val denied=not(Option.isSome(!slot)) andalso !scratch=V.scratch_limit
  val _=V.release meter fill
  val _=call "D" [0]
in initial=fee andalso evicted andalso fallback andalso retry andalso
  refunded andalso denied andalso !scratch=448 end)
fun hooks()=run true (fn {call,slot,misses,...}=>let
  val _=call "D" [0]
  val old_bytes= !codec_compare_bytes
  val old_steps= !codec_compare_steps
  val events=ref([]:int list)
  val interrupt=ref false
  fun compared()=(events:=0:: !events;
    if !interrupt then raise Interrupt else old_steps())
  val _=codec_compare_steps:=compared
  val _=codec_compare_bytes:=
    (fn n=>(events:=n:: !events;old_bytes n))
  val outcome=Exn.capture(fn()=>let
    val prior= !misses
    val _=call "D" [0]
    val first=rev(!events)
    val _=events:=[]
    val _=call "D" [0]
    val exact=first=rev(!events) andalso not(null first) andalso
      !misses=prior+2
    val _=interrupt:=true
    val irq=((call "D" [0];false) handle Interrupt=>true | _=>false)
    val _=interrupt:=false
    val _=call "D" [0]
  in exact andalso irq end)()
  val _=codec_compare_bytes:=old_bytes
  val _=codec_compare_steps:=old_steps
  val _=call "D" [0]
in Exn.release outcome andalso cached_arity_proof slot 0=0 end)
end
fun test_arity_proof_reuse()=ArityProofFixture.reuse()
fun test_arity_proof_foreign()=ArityProofFixture.foreign()
fun test_arity_proof_lifecycle()=ArityProofFixture.lifecycle()
fun test_arity_proof_hooks()=ArityProofFixture.hooks()

structure ScopeProofFixture = struct
open Codec
structure V=V2Syntax
fun result value=TypedRefsFixture.outcome value
fun scratch (V.Meter{scratch,...})= !scratch
fun with_cache count capacity enabled action=let
  val meter=V.new_meter()
  val slot=ref(NONE:closed_scope_data option)
  val previous=(!V.test_scope_capacity,!V.test_scope_enabled,
    !V.test_scope_dense)
  val _=V.test_scope_dense:= !V.test_scope_fixture_dense
  val _=V.test_scope_capacity:=capacity
  val _=V.test_scope_enabled:=enabled
  val outcome=Exn.capture(fn()=>
    (V.allocate_closed_scopes meter count slot;action(meter,slot)))()
  val _=V.clear_closed_scopes meter slot
  val _=V.test_scope_capacity:= #1 previous
  val _=V.test_scope_enabled:= #2 previous
  val _=V.test_scope_dense:= #3 previous
  val _=if scratch meter=0 then () else raise Fail "scope fee leak"
in Exn.release outcome end
fun run_with enabled capacity custom stop action=codec_guard 1000000 (fn()=>
  with_cache 40 capacity enabled (fn (_,slot)=>let
    val owner=ref()
    val Work{index,expansion,...}=new_work 1000000
    val fuel=Work{index=index,expansion=expansion,
      index_limit=8000000,expansion_limit=4000000}
    val graph=new_recipe_graph NONE (ref(dempty codec_string_compare))
      fuel [] false false 40 (fn _=>())
      (ScopedPrecheckedLayout(owner,slot))
    fun define i parts=ignore(#verified graph
      (CheckedDefinition(owner,i,parts)))
    fun ty i a b=define i
      [Text "t",Text "min",Text "fun",Index a,Index b]
    val _=define 0 [Text "t",Text "min",Text "bool"]
    val _=define 1 [Text "v",Text "'a"]
    val _=define 2 [Text "v",Text "'b"]
    val _=List.app(fn(i,a,b)=>ty i a b)
      [(3,0,0),(4,0,3),(5,1,0),(6,2,0),(7,5,0),(8,6,0),
       (9,1,1),(10,9,0),(11,2,1),(12,11,0)]
    fun constant i t=define i [Text "C",Text "fixture",Text "P",Index t]
    fun apply i f x=define i [Text "A",Index f,Index x]
    fun abs i t b=define i [Text "L",Index t,Index b]
    val _=constant 13 4
    val _=define 14 [Text "F",Text "p",Index 0]
    val _=apply 15 13 14
    val _=apply 16 15 14
    val _=abs 17 1 16
    val _=abs 18 2 16
    val _=constant 19 7
    val _=constant 20 8
    val _=apply 21 19 17
    val _=apply 22 20 18
    val _=define 23 [Text "B",Index 0,Index 1]
    val _=abs 24 1 23
    val _=constant 25 10
    val _=apply 26 25 24
    val _=abs 27 2 23
    val _=constant 28 12
    val _=apply 29 28 27
    val _=define 32 [Text "B",Index 0,Index 0]
    val old_bytes= !codec_compare_bytes
    val old_steps= !codec_compare_steps
    val old_event= !test_refs_event
    val trace=ref ([]:int list)
    val calls=ref 0
    val _=if not custom then () else
      (codec_compare_steps:=(fn()=>
         (trace:=0:: !trace;old_steps()));
       codec_compare_bytes:=(fn n=>(trace:=n:: !trace;old_bytes n)))
    val _=test_refs_event:=(fn event=>(old_event event;
      if #1 event<>"expansion" then () else
        (calls:= !calls+1;if stop=SOME(!calls) then raise Interrupt else ())))
    val _=test_scope_hits:=0
    val before= !expansion
    fun scope id=result(Exn.capture(fn()=> #scope graph([],Index id))())
    val outcomes=action(scope,slot)
    val spent= !expansion-before
    val hits= !test_scope_hits
    val _=test_refs_event:=old_event
    val _=codec_compare_bytes:=old_bytes
    val _=codec_compare_steps:=old_steps
  in (outcomes,spent,hits,rev(!trace)) end))()
fun run enabled capacity custom stop=run_with enabled capacity custom stop
  (fn(scope,_)=>map scope [21,22,26,29,32,21])
val expected=["ok","ok","ok","fail:unbound or mistyped",
  "fail:unbound or mistyped","ok"]
fun semantics ()=let
  val (old,_,_,_)=run false NONE false NONE
  val (actual,_,hits,_)=run true NONE false NONE
in old=expected andalso actual=old andalso hits>0 end
fun collision ()=let
  val (old,_,_,_)=run false NONE false NONE
  val (actual,_,_,_)=run true (SOME 1) false NONE
  val (denied,_,_,_)=run true (SOME 0) false NONE
in actual=old andalso denied=old end
fun work ()=let
  val (old,a,_,_)=run false NONE false NONE
  val (actual,b,hits,_)=run true NONE false NONE
in old=actual andalso hits>0 andalso b<a end
fun hooks ()=let
  val old=run false NONE true NONE
  val actual=run true NONE true NONE
  val (a,_,hits,events)=actual
  val interrupted=run true NONE true (SOME 3)
  val baseline=run false NONE true (SOME 3)
in old=actual andalso a=expected andalso hits=0 andalso not(null events)
  andalso interrupted=baseline andalso semantics() end
fun limits ()=let
  fun one depth shared=with_cache (5+3*depth) NONE true (fn (_,slot)=>let
    val previous= !V.test_scope_override
    val _=V.test_scope_override:=SOME slot
    val outcome=Exn.capture(fn()=>TypeIdFixture.scope_test false depth shared)()
    val _=V.test_scope_override:=previous
  in Exn.release outcome end)
in one 22 true="resource:scope depth/work" andalso
  one 4096 false="ok" andalso
  one 4097 false="resource:scope depth/work" end
fun allocation ()=let
  val previous_dense= !V.test_scope_dense
  val _=V.test_scope_dense:=false
  fun one room kind=let
    val meter=V.new_meter()
    val slot=ref(NONE:closed_scope_data option)
    val amount=2080+96*4
    val initial=V.scratch_limit-room
    val _=V.reserve meter initial
    val saved= !V.test_scope_probe
    val _=V.test_scope_probe:=(fn event=>
      if event="paid" andalso (kind=1 orelse kind=4) then
        raise Fail "scope allocation"
      else if event="paid" andalso kind=2 then raise Interrupt
      else if event="installed" andalso kind=3 then
        Thread.interrupt(Thread.self())
      else if event="refunded" andalso kind=4 then
        Thread.interrupt(Thread.self()) else ())
    val outcome=Exn.capture(fn()=>Thread_Attributes.with_attributes
      Thread_Attributes.private_interrupts(fn _=>
        V.allocate_closed_scopes meter 4 slot))()
    val _=V.test_scope_probe:=saved
    val expected=if room<amount then
        result outcome="ok" andalso not(Option.isSome(!slot)) andalso
        scratch meter=initial
      else if kind=0 then result outcome="ok" andalso
        Option.isSome(!slot) andalso scratch meter=initial+amount
      else (result outcome=(if kind=1 orelse kind=4 then
          "fail:scope allocation" else "interrupt")) andalso
        not(Option.isSome(!slot)) andalso scratch meter=initial
    val _=V.clear_closed_scopes meter slot
  in expected andalso scratch meter=initial end
  val outcome=Exn.capture(fn()=>one (2080+96*4-1) 0 andalso
    List.all(fn k=>one (2080+96*4) k) [0,1,2,3,4])()
  val _=V.test_scope_dense:=previous_dense
in Exn.release outcome end
fun owner ctx wire=SymbolAdmissionFixture.with_scope ctx wire
  (fn(meter,proof)=>let
    val scope_fee= #test_scope_fee proof()
    val total= #test_total_charge proof()
    val initial=scratch meter
    val amount=V.scratch_limit-initial+1
    val _=V.reserve meter amount
    val _=V.release meter amount
    val evicted= #test_scope_fee proof()=0 andalso
      #test_generation proof()=1 andalso scratch meter=initial-total
    val Context{compatibility,...}=ctx
    val p= #neutral proof compatibility 0
    val _= #use_neutral proof compatibility 0 p
  in scope_fee>0 andalso evicted andalso #test_scope_fee proof()=0 end)

fun saved (slot:closed_scope_data option ref)=case !slot of NONE=>NONE
  | SOME{storage=SparseScopes(keys,counts,heights),...}=>let
      val n=Array.sub(counts,0)
    in if n=0 then NONE else
      SOME(Array.sub(keys,0),n,Array.sub(heights,0)) end
  | SOME{storage=PackedSparseScopes(keys,values),...}=>let
      val code=Array.sub(values,0)
    in if code=0 then NONE else SOME(Array.sub(keys,0),
      code div packed_scope_radix,code mod packed_scope_radix) end
  | SOME _=>raise Fail "expected sparse proof fixture"
fun replacement ()=let
  val (old,a,_,_)=run_with false NONE false NONE
    (fn(scope,_)=>map scope [16,21,21,16,22,21])
  val ((actual,states),b,hits,_)=run_with true (SOME 1) false NONE
    (fn(scope,slot)=>let
      val small=scope 16
      val first=saved slot=SOME(16,5,2)
      val large=scope 21
      val larger=saved slot=SOME(21,8,4)
      val repeated=scope 21
      val small_again=scope 16
      val retained=saved slot=SOME(21,8,4)
      val tied=scope 22
      val equal_retained=saved slot=SOME(21,8,4)
      val final=scope 21
    in ([small,large,repeated,small_again,tied,final],
      first andalso larger andalso retained andalso equal_retained)end)
in actual=old andalso List.all(fn x=>x="ok")actual andalso states
  andalso hits>=3 andalso b<a end
fun publication ()=let
  fun one phase=let
    val ((interrupted,retry,atomic),_,_,_)=
      run_with true (SOME 1) false NONE (fn(scope,slot)=>let
        val _=scope 16
        val prior= !test_scope_publish_probe
        val entry_before=ref NONE
        val seen=ref false
        val _=test_scope_publish_probe:=(fn(event,id)=>
          if event=phase andalso id=21 then
            (seen:=true;entry_before:=saved slot;raise Interrupt) else ())
        val interrupted=scope 21
        val _=test_scope_publish_probe:=prior
        val intact= !seen andalso saved slot= !entry_before
        val retry=scope 21
      in (interrupted,retry,intact andalso saved slot=SOME(21,8,4))end)
  in interrupted="interrupt" andalso retry="ok" andalso atomic end
in one "before" andalso one "after" end
end
fun test_scope_proofs_semantics ()=ScopeProofFixture.semantics()
fun test_scope_proofs_collision ()=ScopeProofFixture.collision()
fun test_scope_proofs_work ()=ScopeProofFixture.work()
fun test_scope_proofs_hooks ()=ScopeProofFixture.hooks()
fun test_scope_proofs_limits ()=ScopeProofFixture.limits()
fun test_scope_proofs_allocation ()=ScopeProofFixture.allocation()
fun test_scope_proofs_owner ctx wire=ScopeProofFixture.owner ctx wire
fun test_scope_proofs_replacement ()=ScopeProofFixture.replacement()
fun test_scope_proofs_publication ()=ScopeProofFixture.publication()

structure DenseScopeFixture = struct
open Codec
structure V=V2Syntax
fun with_mode dense action=let
  val previous=(!V.test_scope_dense,!V.test_scope_fixture_dense)
  val _=V.test_scope_dense:=dense
  val _=V.test_scope_fixture_dense:=dense
  val outcome=Exn.capture action()
  val _=V.test_scope_dense:= #1 previous
  val _=V.test_scope_fixture_dense:= #2 previous
in Exn.release outcome end
fun entry (slot:closed_scope_data option ref) i=case !slot of
    SOME{storage=DenseScopes(counts,heights),...}=>
      SOME(Array.sub(counts,i),Array.sub(heights,i))
  | SOME{storage=PackedDenseScopes values,...}=>let
      val code=Array.sub(values,i)
    in SOME(code div packed_scope_radix,code mod packed_scope_radix) end
  | _=>NONE
fun run dense enabled=with_mode dense(fn()=>
  ScopeProofFixture.run enabled NONE false NONE)
fun semantics()=let
  val (old,old_work,_,_)=run false false
  val (actual,actual_work,hits,_)=run true true
  fun shared_case dense=with_mode dense(fn()=>
    ScopeProofFixture.run_with true(SOME 1)false NONE(fn(scope,slot)=>let
      val results=map scope[16,21,22,16,21,22,32]
      val exact=if dense then
          entry slot 16=SOME(5,2) andalso entry slot 21=SOME(8,4)
          andalso entry slot 22=SOME(8,4) andalso entry slot 14=SOME(0,0)
          andalso (case entry slot 32 of SOME(0,_)=>true | _=>false)
        else true
    in (results,exact) end))
  val ((expected,_),sparse_work,_,_)=shared_case false
  val ((shared,exact),dense_work,shared_hits,_)=shared_case true
in old=ScopeProofFixture.expected andalso actual=old andalso hits>0
  andalso actual_work<old_work andalso expected=shared andalso exact
  andalso shared_hits>0 andalso dense_work<sparse_work end
fun kind (slot:closed_scope_data option ref)=case !slot of NONE=>"none"
  | SOME{storage=DenseScopes _,...}=>"dense"
  | SOME{storage=PackedDenseScopes _,...}=>"dense" | SOME _=>"sparse"
fun admission()=with_mode true(fn()=>let
  fun one count room expected=let
    val meter as V.Meter{scratch,...}=V.new_meter()
    val slot=ref(NONE:closed_scope_data option)
    val initial=V.scratch_limit-room
    val _=V.reserve meter initial
    val result=Exn.capture(fn()=>V.allocate_closed_scopes meter count slot)()
    val fee=case !slot of NONE=>0 | SOME{charge,...}=>charge
    val good=ScopeProofFixture.result result="ok" andalso kind slot=expected
      andalso !scratch=initial+fee
      andalso (case !slot of SOME{storage=DenseScopes(a,b),...}=>
        Array.length a=count andalso Array.length b=count andalso
        Array.foldl(fn(n,ok)=>ok andalso n=0)true a andalso
        Array.foldl(fn(n,ok)=>ok andalso n=0)true b
        andalso fee=2080+16*count
      | SOME{storage=PackedDenseScopes values,...}=>
          Array.length values=count andalso
          Array.foldl(fn(n,ok)=>ok andalso n=0)true values andalso
          fee=2080+8*count
      | SOME{storage=SparseScopes(keys,counts,heights),...}=>
          Array.length keys=Int.min(count,4*Int.min(count,8192))
          andalso Array.length counts=Array.length keys
          andalso Array.length heights=Array.length keys
          andalso fee=2080+96*Int.min(count,8192)
      | SOME{storage=PackedSparseScopes(keys,values),...}=>
          Array.length keys=Int.min(count,6*Int.min(count,8192)) andalso
          Array.length values=Array.length keys andalso
          Array.foldl(fn(n,ok)=>ok andalso n=0)true keys andalso
          Array.foldl(fn(n,ok)=>ok andalso n=0)true values andalso
          fee=2080+96*Int.min(count,8192)
      | NONE=>true)
    val _=V.clear_closed_scopes meter slot
  in good andalso !scratch=initial end
  val maximum=case Int.maxInt of SOME n=>n | NONE=>V.scratch_limit
  val sparse=2080+96*8192
  val width=if !V.test_scope_packed then 8 else 16
  val fallback_count=if !V.test_scope_packed then 120000 else 60000
  fun fault mode=let
    val meter as V.Meter{scratch,...}=V.new_meter()
    val slot=ref(NONE:closed_scope_data option)
    val prior= !V.test_scope_probe
    val seen=ref false
    val _=V.test_scope_probe:=(fn event=>
      if event="paid" andalso mode=0 then
        (seen:=true;raise Fail "dense allocation")
      else if event="paid" andalso mode=1 then
        (seen:=true;raise Interrupt)
      else if event="installed" andalso mode=2 then
        (seen:=true;Thread.interrupt(Thread.self())) else ())
    val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
      Thread_Attributes.private_interrupts(fn _=>
        V.allocate_closed_scopes meter 40 slot))()
    val _=V.test_scope_probe:=prior
    val _=V.clear_closed_scopes meter slot
  in !seen andalso !scratch=0 andalso kind slot="none" andalso
    ScopeProofFixture.result result=
      (if mode=0 then "fail:dense allocation" else "interrupt") end
in one 40 (2080+width*40) "dense" andalso
  one 40 (2080+width*40-1) "none" andalso
  one fallback_count sparse "sparse" andalso
  one fallback_count(sparse-1)"none"
  andalso one maximum sparse "sparse" andalso one 0 0 "none"
  andalso List.all fault[0,1,2] end)
fun guards()=with_mode true(fn()=>let
  val (old,a,_,trace)=ScopeProofFixture.run false NONE true NONE
  val (actual,b,hits,seen)=ScopeProofFixture.run true NONE true NONE
  val interrupted=ScopeProofFixture.run true NONE true(SOME 3)
  val expected=ScopeProofFixture.run false NONE true(SOME 3)
in old=actual andalso a=b andalso hits=0 andalso trace=seen
  andalso interrupted=expected andalso ScopeProofFixture.limits() end)
fun publication()=with_mode true(fn()=>let
  fun one phase fault=let
    val ((stopped,retry,valid,seen),_,_,_)=
      ScopeProofFixture.run_with true NONE false NONE(fn(scope,slot)=>let
        val prior= !test_scope_publish_probe
        val fired=ref false
        val _=test_scope_publish_probe:=(fn(event,id)=>
          if event=phase andalso id=21 then
            (fired:=true;if fault then raise Fail "dense publish"
              else raise Interrupt) else ())
        val stopped=scope 21
        val _=test_scope_publish_probe:=prior
        val valid=case entry slot 21 of
            SOME(n,h)=>if phase="dense-after" then n=8 andalso h=4
              else n=0 | _=>false
        val retry=scope 21
      in (stopped,retry,valid andalso entry slot 21=SOME(8,4),!fired) end)
  in stopped=(if fault then "fail:dense publish" else "interrupt")
    andalso retry="ok" andalso valid andalso seen end
  fun queued()=let
    val ((done,interrupted,valid),_,_,_)=
      ScopeProofFixture.run_with true NONE false NONE(fn(scope,slot)=>let
        val prior= !test_scope_publish_probe
        val fired=ref false
        val _=test_scope_publish_probe:=(fn(event,id)=>
          if event="dense-height" andalso id=21 then
            (fired:=true;Thread.interrupt(Thread.self())) else ())
        val completed=ref NONE
        val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
          Thread_Attributes.no_interrupts(fn _=>
            (completed:=SOME(scope 21);
             Thread_Attributes.expose_interrupt())))()
        val _=test_scope_publish_probe:=prior
        val valid= !fired andalso entry slot 21=SOME(8,4)
        val retry=scope 21
      in (!completed,ScopeProofFixture.result result,
          valid andalso retry="ok") end)
  in done=SOME "ok" andalso interrupted="interrupt" andalso valid end
in List.all(fn phase=>one phase false andalso one phase true)
  ["dense-before","dense-height","dense-after"] andalso queued() end)
fun owner ctx wire=with_mode true(fn()=>
  SymbolAdmissionFixture.with_scope ctx wire(fn(meter,proof)=>let
    val dense= #test_scope_dense_mode proof()
    val held= #test_total_charge proof()
    val initial=ScopeProofFixture.scratch meter
    val amount=V.scratch_limit-initial+1
    val _=V.reserve meter amount
    val _=V.release meter amount
    val cleared= #test_scope_fee proof()=0 andalso
      not(#test_scope_dense_mode proof()) andalso
      ScopeProofFixture.scratch meter=initial-held
    val Context{compatibility,...}=ctx
    val neutral= #neutral proof compatibility 0
    val _= #use_neutral proof compatibility 0 neutral
  in dense andalso cleared andalso #test_scope_fee proof()=0 end))
end
fun test_dense_scope_semantics()=DenseScopeFixture.semantics()
fun test_dense_scope_admission()=DenseScopeFixture.admission()
fun test_dense_scope_guards()=DenseScopeFixture.guards()
fun test_dense_scope_publication()=DenseScopeFixture.publication()
fun test_dense_scope_owner ctx wire=DenseScopeFixture.owner ctx wire

structure PackedDenseFixture = struct
open Codec
structure V=V2Syntax
fun supported()=case Int.maxInt of NONE=>false
  | SOME maximum=>IntInf.fromInt maximum>=17184067584
fun with_mode action=let
  val old= !V.test_scope_packed
  val _=V.test_scope_packed:=supported()
  val result=Exn.capture action()
  val _=V.test_scope_packed:=old
in Exn.release result end
fun semantics()=with_mode DenseScopeFixture.semantics
fun admission()=with_mode DenseScopeFixture.admission
fun guards()=with_mode DenseScopeFixture.guards
fun publication()=with_mode DenseScopeFixture.publication
fun lifecycle()=with_mode(fn()=>DenseScopeFixture.with_mode true(fn()=>
  ScopeProofFixture.with_cache 40 NONE true(fn(meter,slot)=>let
    val V.Meter{scratch,evictions,...}=meter
    val fee=case !slot of NONE=>0 | SOME{charge,...}=>charge
    val exact=case !slot of
        SOME{storage=PackedDenseScopes values,...}=>let
          val maximum=4194304*packed_scope_radix+4096
          val _=Array.update(values,0,maximum)
          val decoded=DenseScopeFixture.entry slot 0
          val _=Array.update(values,0,0)
        in supported() andalso decoded=SOME(4194304,4096)
          andalso fee=2080+8*40 end
      | SOME{storage=DenseScopes _,...}=>not(supported())
          andalso fee=2080+16*40
      | _=>false
    val old= !evictions
    val cleared=ref 0
    val cell=ref(SOME(fn()=>(cleared:= !cleared+1;
      V.clear_closed_scopes meter slot)))
    val _=evictions:=cell::old
    val amount=V.scratch_limit- !scratch+1
    val _=V.reserve meter amount
    val _=V.release meter amount
    val retired=not(Option.isSome(!slot)) andalso !scratch=0
    val _=cell:=NONE
    val _=evictions:=old
    val _=V.clear_closed_scopes meter slot
  in exact andalso retired andalso !cleared=1 andalso !scratch=0 end)))
end
fun test_packed_dense_semantics()=PackedDenseFixture.semantics()
fun test_packed_dense_admission()=PackedDenseFixture.admission()
fun test_packed_dense_guards()=PackedDenseFixture.guards()
fun test_packed_dense_publication()=PackedDenseFixture.publication()
fun test_packed_dense_lifecycle()=PackedDenseFixture.lifecycle()

structure CompactScopeFixture = struct
open Codec
structure V=V2Syntax
fun sparse action=DenseScopeFixture.with_mode false action
fun dimensions(slot:closed_scope_data option ref)=case !slot of
    SOME{storage=SparseScopes(keys,counts,heights),charge,...}=>
      SOME(Array.length keys,Array.length counts,Array.length heights,charge)
  | _=>NONE
fun entry(slot:closed_scope_data option ref)id=case !slot of
    SOME{storage=SparseScopes(keys,counts,heights),...}=>let
      val at=id mod Array.length counts
      val n=Array.sub(counts,at)
    in if n=0 then NONE else
      SOME(Array.sub(keys,at),n,Array.sub(heights,at)) end
  | SOME{storage=PackedSparseScopes(keys,values),...}=>let
      val at=id mod Array.length values
      val code=Array.sub(values,at)
    in if code=0 then NONE else SOME(Array.sub(keys,at),
      code div packed_scope_radix,code mod packed_scope_radix) end
  | _=>NONE
fun capacity()=sparse(fn()=>let
  fun one count=ScopeProofFixture.with_cache count NONE true(fn(_,slot)=>let
    val old=Int.min(count,#observations limits)
    val slots=Int.min(count,4*old)
    val exact=dimensions slot=SOME(slots,slots,slots,2080+96*old)
    val empty=case !slot of
        SOME{storage=SparseScopes(keys,counts,heights),...}=>
          Array.foldl(fn(n,ok)=>ok andalso n=0)true keys andalso
          Array.foldl(fn(n,ok)=>ok andalso n=0)true counts andalso
          Array.foldl(fn(n,ok)=>ok andalso n=0)true heights
      | _=>false
  in exact andalso empty end)
  val forced=ScopeProofFixture.with_cache 40(SOME 1)true(fn(_,slot)=>
    dimensions slot=SOME(1,1,1,2080+96))
in List.all one[1,7,8191,8192,8193,32767,32768,32769,100000]
  andalso forced andalso ScopeProofFixture.allocation() end)
fun with_graph capacity enabled action=sparse(fn()=>codec_guard 1000000(fn()=>
  let val span= #observations limits
      val count=4*span+4
  in ScopeProofFixture.with_cache count capacity enabled(fn(meter,slot)=>let
    val owner=ref()
    val fuel as Work{expansion,...}=new_work 1000000
    val graph=new_recipe_graph NONE(ref(dempty codec_string_compare))
      fuel [] false false count(fn _=>())(ScopedPrecheckedLayout(owner,slot))
    fun define i fields=ignore(#verified graph
      (CheckedDefinition(owner,i,fields)))
    val _=define 0[Text "t",Text "min",Text "bool"]
    val _=define 1[Text "t",Text "min",Text "fun",Index 0,Index 0]
    val _=define 2[Text "C",Text "fixture",Text "P",Index 1]
    val roots=List.tabulate(4,fn i=>4+i*span)
    val _=List.app(fn(i,root)=>
      (define(root-1)[Text "F",Text("x"^Int.toString i),Index 0];
       define root[Text "A",Index 2,Index(root-1)]))
      (ListPair.zip(List.tabulate(4,I),roots))
    fun scope id=ScopeProofFixture.result
      (Exn.capture(fn()=> #scope graph([],Index id))())
  in action(meter,slot,scope,roots,expansion) end) end)())
fun work()=let
  fun run capacity enabled=with_graph capacity enabled
    (fn(_,slot,scope,roots,expansion)=>let
      val start= !expansion
      val results=map scope(roots@roots@roots)
      val exact=if not enabled then true else
        case capacity of SOME _=>true | NONE=>List.all(fn id=>
          entry slot id=SOME(id,3,1))roots
    in (results,!expansion-start,exact) end)
  val (literal,old_work,_)=run NONE false
  val (colliding,collision_work,_)=run(SOME(#observations limits))true
  val (actual,actual_work,exact)=run NONE true
in literal=colliding andalso actual=literal andalso exact
  andalso List.all(fn text=>text="ok")actual
  andalso actual_work<collision_work andalso collision_work<=old_work end
fun publication()=sparse(fn()=>let
  fun one phase fault=let
    val ((stopped,retry,valid,seen),_,_,_)=
      ScopeProofFixture.run_with true(SOME 1)false NONE(fn(scope,slot)=>let
        val _=scope 16
        val prior= !test_scope_publish_probe
        val initial=ref NONE
        val fired=ref false
        val _=test_scope_publish_probe:=(fn(event,id)=>if id<>21 then () else
          (if event="before" then initial:=entry slot id else ();
           if event=phase then
             (fired:=true;if fault then raise Fail "compact publish"
               else raise Interrupt) else ()))
        val stopped=scope 21
        val _=test_scope_publish_probe:=prior
        val valid=if phase="before" then entry slot 21= !initial
          else if phase="after" then entry slot 21=SOME(21,8,4)
          else entry slot 21=NONE
        val retry=scope 21
      in (stopped,retry,valid andalso entry slot 21=SOME(21,8,4),!fired) end)
  in stopped=(if fault then "fail:compact publish" else "interrupt")
    andalso retry="ok" andalso valid andalso seen end
  fun queued phase=let
    val ((done,interrupted,valid),_,_,_)=
      ScopeProofFixture.run_with true(SOME 1)false NONE(fn(scope,slot)=>let
        val _=scope 16
        val prior= !test_scope_publish_probe
        val fired=ref false
        val _=test_scope_publish_probe:=(fn(event,id)=>
          if event=phase andalso id=21 then
            (fired:=true;Thread.interrupt(Thread.self())) else ())
        val completed=ref NONE
        val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
          Thread_Attributes.no_interrupts(fn _=>
            (completed:=SOME(scope 21);
             Thread_Attributes.expose_interrupt())))()
        val _=test_scope_publish_probe:=prior
        val valid= !fired andalso entry slot 21=SOME(21,8,4)
        val retry=scope 21
      in (!completed,ScopeProofFixture.result result,
          valid andalso retry="ok") end)
  in done=SOME "ok" andalso interrupted="interrupt" andalso valid end
in List.all(fn phase=>one phase false andalso one phase true)
  ["before","invalidated","key","height","after"] andalso
  List.all queued["invalidated","key","height"] andalso
  ScopeProofFixture.replacement() andalso ScopeProofFixture.publication()
end)
fun lifecycle()=with_graph NONE true(fn(meter,slot,scope,roots,_)=>let
  val first=map scope roots
  val initial=ScopeProofFixture.scratch meter
  val fee=case !slot of SOME{charge,...}=>charge | _=>0
  val _=V.clear_closed_scopes meter slot
  val released=ScopeProofFixture.scratch meter=initial-fee
  val again=map scope roots
  val _=V.clear_closed_scopes meter slot
in fee>0 andalso first=again andalso List.all(fn text=>text="ok")again
  andalso released andalso not(Option.isSome(!slot))
  andalso ScopeProofFixture.scratch meter=initial-fee end)
end
fun test_compact_scope_capacity()=CompactScopeFixture.capacity()
fun test_compact_scope_work()=CompactScopeFixture.work()
fun test_compact_scope_publication()=CompactScopeFixture.publication()
fun test_compact_scope_lifecycle()=CompactScopeFixture.lifecycle()

structure BalancedScopeFixture = struct
open Codec
structure V=V2Syntax
fun with_mode packed dense action=let
  val old=(!V.test_scope_packed,!V.test_scope_dense,
    !V.test_scope_fixture_dense)
  val _=V.test_scope_packed:=(packed andalso PackedDenseFixture.supported())
  val _=V.test_scope_dense:=dense
  val _=V.test_scope_fixture_dense:=dense
  val result=Exn.capture action()
  val _=V.test_scope_packed:= #1 old
  val _=V.test_scope_dense:= #2 old
  val _=V.test_scope_fixture_dense:= #3 old
in Exn.release result end
fun capacity()=let
  fun one packed dense count room=with_mode packed dense(fn()=>let
    val meter as V.Meter{scratch,...}=V.new_meter()
    val slot=ref(NONE:closed_scope_data option)
    val initial=V.scratch_limit-room
    val _=V.reserve meter initial
    val _=V.allocate_closed_scopes meter count slot
    val wide=packed andalso PackedDenseFixture.supported()
    val width=if wide then 8 else 16
    val cap=Int.min(count,8192)
    val fee=2080+96*cap
    val dense_fee=2080+width*count
    val want_dense=dense andalso dense_fee<=fee andalso dense_fee<=room
    val want_some=want_dense orelse fee<=room
    val exact=case !slot of NONE=>not want_some
      | SOME{storage,charge,...}=>want_some andalso charge<=fee andalso
        (case storage of
          PackedDenseScopes values=>wide andalso want_dense andalso
            Array.length values=count andalso charge=dense_fee
        | DenseScopes(a,b)=>not wide andalso want_dense andalso
            Array.length a=count andalso Array.length b=count andalso
            charge=dense_fee
        | PackedSparseScopes(keys,values)=>wide andalso not want_dense
            andalso charge=fee andalso
            Array.length keys=Int.min(count,6*cap) andalso
            Array.length values=Array.length keys andalso
            Array.foldl(fn(n,ok)=>ok andalso n=0)true keys andalso
            Array.foldl(fn(n,ok)=>ok andalso n=0)true values
        | SparseScopes(keys,counts,heights)=>not wide andalso
            not want_dense andalso charge=fee andalso
            Array.length keys=Int.min(count,4*cap) andalso
            Array.length counts=Array.length keys andalso
            Array.length heights=Array.length keys)
    val held=case !slot of NONE=>0 | SOME{charge,...}=>charge
    val charged= !scratch=initial+held
    val _=V.clear_closed_scopes meter slot
  in exact andalso charged andalso !scratch=initial end)
  val fee=2080+96*8192
  val cases=[(false,true,49152,fee),(false,true,49153,fee),
    (true,true,98304,fee),(true,true,98305,fee),
    (true,true,120000,V.scratch_limit),
    (true,false,120000,fee),(true,false,120000,fee-1),
    (false,false,120000,fee),(true,false,7,2080+96*7)]
in List.all(fn(p,d,n,room)=>one p d n room)cases end
fun semantics()=let
  fun run packed=with_mode packed false(fn()=>
    ScopeProofFixture.run true(SOME 1)false NONE)
  val old=run false
  val actual=run true
in old=actual andalso with_mode true false(fn()=>
  ScopeProofFixture.semantics() andalso ScopeProofFixture.collision()
  andalso ScopeProofFixture.work() andalso ScopeProofFixture.replacement())
end
fun guards()=with_mode true false(fn()=>ScopeProofFixture.hooks()
  andalso ScopeProofFixture.limits() andalso ScopeProofFixture.allocation())
fun publication()=with_mode true false CompactScopeFixture.publication
fun lifecycle()=with_mode true false(fn()=>
  CompactScopeFixture.with_graph NONE true
    (fn(meter,slot,scope,roots,_)=>let
      val first=map scope roots
      val initial=ScopeProofFixture.scratch meter
      val fee=case !slot of NONE=>0 | SOME{charge,...}=>charge
      val V.Meter{evictions,...}=meter
      val old= !evictions
      val calls=ref 0
      val cell=ref(SOME(fn()=>(calls:= !calls+1;
        V.clear_closed_scopes meter slot)))
      val _=evictions:=cell::old
      val amount=V.scratch_limit-initial+1
      val _=V.reserve meter amount
      val _=V.release meter amount
      val _=cell:=NONE
      val _=evictions:=old
      val again=map scope roots
      val _=V.clear_closed_scopes meter slot
    in fee>0 andalso first=again andalso List.all(fn x=>x="ok")again
      andalso !calls=1 andalso not(Option.isSome(!slot))
      andalso ScopeProofFixture.scratch meter=initial-fee end))
end
fun test_balanced_scope_capacity()=BalancedScopeFixture.capacity()
fun test_balanced_scope_semantics()=BalancedScopeFixture.semantics()
fun test_balanced_scope_guards()=BalancedScopeFixture.guards()
fun test_balanced_scope_publication()=BalancedScopeFixture.publication()
fun test_balanced_scope_lifecycle()=BalancedScopeFixture.lifecycle()

structure CountFrequencyFixture = struct
open Codec
fun entries n=List.tabulate(n,fn i=>(2*i,1+i mod 5))
val original=entries 64
fun flat()=freeze_count_frequencies original
fun ordinary()=CountTree(Redblackmap.fromOrderedList Int.compare original)
fun values frequencies=list_count_frequencies frequencies
fun patch_size (CountFlat{patch,...})=Redblackmap.numItems patch
  | patch_size _=raise Fail "expected flat count row"
fun shapes()=List.all(fn n=>let
  val input=entries n
  val frozen=freeze_count_frequencies input
  val shape=case frozen of CountTree _=>n<32
    | CountFlat{keys,values,patch}=>n>=32 andalso
        Vector.length keys=n andalso Vector.length values=n andalso
        Redblackmap.numItems patch=0
in shape andalso list_count_frequencies frozen=input end)
  [0,1,2,31,32,33,64,512]
fun updates()=let
  val initial=flat()
  val changes=[(1,[0,1,3,64,127]),(~1,[0,1]),(~7,[2,128]),
    (1,[128,130]),(~1,[130]),(2,[7,7]),(~2,[7,7])]
  fun step((amount,features),(actual,oracle,good))=let
    val next=adjust_count_frequencies amount features actual
    val expected=adjust_count_frequencies amount features oracle
  in (next,expected,good andalso values next=values expected andalso
       values initial=original) end
  val long=List.tabulate(256,fn i=>
    (if i mod 3=0 then ~1 else 1,[2*(i mod 64),201+i mod 97]))
  val (actual,oracle,good)=foldl step (initial,ordinary(),true) (changes@long)
  val deleted=adjust_count_frequencies ~1 [0] initial
  val reinserted=adjust_count_frequencies 1 [0] deleted
  val extended=adjust_count_frequencies 1 [999] initial
  val erased=adjust_count_frequencies ~1 [999] extended
in good andalso values actual=values oracle andalso
  List.exists(fn(_,n)=>n<0)(values actual) andalso
  not(List.exists(fn(k,_)=>k=0)(values deleted)) andalso
  values reinserted=original andalso patch_size reinserted=0 andalso
  values erased=original andalso patch_size erased=0 end
fun folds()=let
  val changed=adjust_count_frequencies ~7 [2,128]
    (adjust_count_frequencies 1 [1,3,200] (flat()))
  val expected=values changed
  val seen=ref([]:(int*int)list)
  val nested=ref true
  val first=ref true
  val _=fold_count_frequencies(fn(k,n,())=>
    (if !first then (first:=false;nested:=values changed=expected) else ();
     seen:=(k,n):: !seen)) () changed
  val calls=ref 0
  val interrupted=((fold_count_frequencies(fn(_,_,())=>
    (calls:= !calls+1;if !calls=7 then raise Interrupt else ())) () changed;
      false) handle Interrupt=>true | _=>false)
in !nested andalso rev(!seen)=expected andalso interrupted andalso
  values changed=expected end
fun outcome (Exn.Res value)=SOME(values value)
  | outcome (Exn.Exn Interrupt)=NONE
  | outcome (Exn.Exn error)=Exn.reraise error
fun trial frequency stop budget=let
  val prior= !codec_restore_step
  val trace=ref([]:int list)
  val used=ref 0
  val calls=ref 0
  val _=codec_restore_step:=(fn n=>
    (trace:=n:: !trace;calls:= !calls+1;
     if stop=SOME(!calls) then raise Interrupt else ();
     if n>budget- !used then raise CodecFailure(Resource "fixture fuel")
       else used:= !used+n;prior n))
  val result=Exn.capture(fn()=>adjust_count_frequencies 1
    [3,0,7,200,4] frequency)()
  val _=codec_restore_step:=prior
in (result,rev(!trace)) end
fun interrupts()=List.all(fn cut=>let
  val initial=flat()
  val (actual,trace)=trial initial (SOME cut) 250
  val (expected,oldtrace)=trial (ordinary()) (SOME cut) 250
  val (retry,_)=trial initial NONE 250
  val (oldretry,_)=trial (ordinary()) NONE 250
in outcome actual=NONE andalso outcome expected=NONE andalso
  trace=oldtrace andalso values initial=original andalso
  outcome retry=outcome oldretry end) [1,2,3,4,5]
fun quota()=let
  fun limited(Exn.Exn(CodecFailure(Resource "fixture fuel")))=true
    | limited _=false
  val (exact,trace)=trial (flat()) NONE 250
  val (oldexact,oldtrace)=trial (ordinary()) NONE 250
  val (short,shorttrace)=trial (flat()) NONE 249
  val (oldshort,oldshorttrace)=trial (ordinary()) NONE 249
in outcome exact=outcome oldexact andalso trace=oldtrace andalso
  trace=[50,50,50,50,50] andalso limited short andalso limited oldshort
  andalso shorttrace=oldshorttrace end
val saved=ref(NONE:count_frequencies option)
fun save()=let
  val value=adjust_count_frequencies ~1 [0]
    (adjust_count_frequencies 1 [1,200] (flat()))
  val _=saved:=SOME value
in patch_size value=3 andalso values value=
  values(adjust_count_frequencies ~1 [0]
    (adjust_count_frequencies 1 [1,200] (ordinary()))) end
fun resumed()=case !saved of NONE=>false | SOME value=>let
  val old=values value
  val updated=adjust_count_frequencies 1 [0,202] value
in values value=old andalso patch_size updated=3 andalso
  values updated=values(adjust_count_frequencies 1 [0,202]
    (adjust_count_frequencies ~1 [0]
      (adjust_count_frequencies 1 [1,200] (ordinary())))) end
end
fun test_count_frequency_shapes()=CountFrequencyFixture.shapes()
fun test_count_frequency_updates()=CountFrequencyFixture.updates()
fun test_count_frequency_folds()=CountFrequencyFixture.folds()
fun test_count_frequency_interrupts()=CountFrequencyFixture.interrupts()
fun test_count_frequency_quota()=CountFrequencyFixture.quota()
fun test_count_frequency_save()=CountFrequencyFixture.save()
fun test_count_frequency_resumed()=CountFrequencyFixture.resumed()
fun test_count_frequency_state_shapes(State{counts,...})=
  Redblackmap.foldl(fn(_, {frequencies,...}:counts,(trees,flats))=>
    case frequencies of CountTree _=>(trees+1,flats)
      | CountFlat _=>(trees,flats+1)) (0,0) counts

structure NoHintFixture = struct
open Codec
  fun original_increment_cached_features reclaim (pool:count_hint_pool)
      meter prior_total counter fs = let
    val invalid=case numeric_core counter of NumericUniform _=>true
      | NumericClosed=>true | _=>false
    val _ = if invalid then
      ignore(clear_numeric_hints (SOME meter) counter) else ()
  in if prepare_count_features prior_total counter fs then
      List.app (fn _=>(!codec_restore_step) 50) fs
    else let
      val _ = ensure_numeric_hints reclaim pool meter counter (length fs)
      fun feature [] _ = () | feature(f::rest) i = let
        val _ = (!codec_restore_step) 50
        (* A callback can clear a hint or close a counter. Check the CURRENT
           authority kind; a hint never bypasses its ordinary error. *)
        val invalid=case numeric_core counter of NumericUniform _=>true
          | NumericClosed=>true | _=>false
        val _ = if invalid then
          ignore(clear_numeric_hints (SOME meter) counter) else ()
        val _ = if increment_hint counter i f then () else let
          val cell=increment_numeric_cell reclaim (SOME meter) counter f
        in remember_hint counter i f cell end
      in feature rest (i+1) end
    in feature fs 0 end end
structure V=V2Syntax
fun run old mode stop kind = CellHintFixture.protected(fn()=>let
  val meter=V.new_meter()
  val _=V.reserve meter 256
  val pool:count_hint_pool={enabled=ref(mode<>0 andalso mode<>3),live=ref 0}
  val table=foldl(fn(f,t)=>dadd f (ref 1) t)
    (dempty Int.compare) [0,1,2]
  val counter=ref(if mode=5 then NumericTree table else NumericFixed table)
  fun visit f=f counter
  val reclaim=reclaim_numeric_hints pool (SOME meter) visit
  val fill=if mode=5 then V.scratch_limit-256-8000 else 0
  val _=V.reserve meter fill
  val _=if mode=5 then ensure_numeric_hints reclaim pool meter counter 128
    else ()
  val events=ref []
  val changed=ref false
  val _=test_nohint_remembers:=0
  val _=codec_restore_step:=(fn n=>let
    val _=events:=n:: !events
    val _=if !changed then () else (changed:=true;
      if mode=2 then reclaim()
      else if mode=3 then (#enabled pool:=true;
        ensure_numeric_hints reclaim pool meter counter 6)
      else if mode=4 then close_numeric_counter(SOME meter)counter else ())
  in if length(!events)=stop then
      if kind=0 then raise CodecFailure(Resource "restore work")
      else if kind=1 then raise Interrupt
      else Thread.interrupt(Thread.self())
    else () end)
  val increment=if old then original_increment_cached_features
    else increment_cached_features
  val outcome=Exn.capture(fn()=>increment reclaim pool meter 0 counter
    [0,1,2,3,4,0]) ()
  val got=case numeric_core counter of NumericClosed=>[]
    | _=>CellHintFixture.values counter
  val calls= !test_nohint_remembers
  val hits=case !counter of NumericCellHints _=>true | _=>false
  val _=finish_numeric_hints pool (SOME meter) visit
  val _=close_numeric_counter(SOME meter)counter
  val _=V.release meter(fill+256)
  val clean= !(#live pool)=0 andalso CellHintFixture.scratch meter=0
  val result=case outcome of Exn.Res()=>"ok"
    | Exn.Exn(CodecFailure(Resource s))=>s
    | Exn.Exn(CodecFailure(Internal s))=>s
    | Exn.Exn Interrupt=>"interrupt"
    | Exn.Exn error=>General.exnMessage error
in ((got,rev(!events),result,clean,hits),calls) end)
fun equal mode stop kind = #1(run true mode stop kind)=
  #1(run false mode stop kind)
fun ordinary () = let
  val (prior,a)=run true 0 ~1 0
  val (actual,b)=run false 0 ~1 0
in prior=actual andalso a=6 andalso b=0 andalso
  #1 actual=[(0,3),(1,2),(2,2),(3,1),(4,1)] andalso
  #3 actual="ok" andalso #4 actual end
fun callbacks () = let
  val (_,cleared)=run false 2 ~1 0
  val (_,installed)=run false 3 ~1 0
in List.all(fn mode=>equal mode ~1 0) [1,2,3,4,5] andalso
  cleared=0 andalso installed=6 andalso
  #3(#1(run false 4 ~1 0))="closed counter" end
fun faults () = List.all(fn mode=>List.all(fn stop=>
  List.all(fn kind=>equal mode stop kind) [0,1])
  [1,2,3,4,5,6]) [0,1,2,3,5] andalso ordinary()
fun queued () = let
  fun one old mode = let
    val saved=ref NONE
    val outcome=Exn.capture(fn()=>Thread_Attributes.with_attributes
      Thread_Attributes.no_interrupts(fn _=>
        (saved:=SOME(run old mode 2 2);
         (* Poll explicitly: ambient synch/defer restoration need not. *)
         Thread_Attributes.expose_interrupt()))) ()
    val interrupted=case outcome of Exn.Exn Interrupt=>true | _=>false
  in (Option.map #1 (!saved),interrupted) end
in List.all(fn mode=>let val prior=one true mode
      val actual=one false mode
    in prior=actual andalso #2 actual andalso
      (case #1 actual of SOME(_,_,"ok",true,_)=>true | _=>false) end)
  [0,1,2,3,5] end
end
fun test_nohint_ordinary ()=NoHintFixture.ordinary()
fun test_nohint_callbacks ()=NoHintFixture.callbacks()
fun test_nohint_faults ()=NoHintFixture.faults()
fun test_nohint_queued ()=NoHintFixture.queued()

structure CountBatchFixture = struct
open Codec
structure V=V2Syntax
fun scratch(V.Meter{scratch,...})= !scratch
fun rows obs : checked_row list = [([],SOME
  (List.tabulate(8,fn _=>obs),
   List.tabulate(4,fn i=>(i,TextIdentity(Int.toString i))),[]))]
fun protected action=CellHintFixture.protected action
fun with_plan obs action=protected(fn()=>let
  val meter=V.new_meter()
  val _=V.reserve meter 256
  val owner=new_numeric_counter()
  val _=prepare_numeric_batches meter owner 8 (rows obs)
  val outcome=Exn.capture(fn()=>action meter owner) ()
  val _=Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn _=>(close_numeric_counter(SOME meter)owner;V.release meter 256))
  val ok=Exn.release outcome
in scratch meter=0 andalso ok end)
fun oracle fs=foldl(fn(xs,t)=>foldl(fn(f,t)=>dadd f
  (1+(case Redblackmap.peek(t,f)of NONE=>0 | SOME n=>n))t)t xs)
  (dempty Int.compare)fs
fun merge obs=with_plan obs(fn _=>fn owner=>let
  val inputs=[[~9,0,4],[],[~9,2,4],[0,4],[],[2,7]]
  val _=List.app(append_numeric_batch owner 0)inputs
  val expected=dlist(oracle inputs)
  val borrowed=case !owner of NumericBatchOwner{features,used,...}=>
      !used=4 andalso PolyML.pointerEq(Array.sub(features,0),hd inputs)
    | _=>false
in borrowed andalso ordered_numeric_batch owner 0=expected andalso
  ordered_numeric_batch owner 0=expected andalso
  ordered_numeric_batch owner 1=[] end)
fun admission ctx obs=protected(fn()=>let
  val meter=V.new_meter() val owner=new_numeric_counter()
  val fee=8192+8*9+16*40+16*8
  val fill=V.scratch_limit-fee+1
  val _=V.reserve meter fill
  val _=prepare_numeric_batches meter owner 8 (rows obs)
  val denied=numeric_batch_df owner<0 andalso scratch meter=fill
  val _=V.release meter 1
  val _=prepare_numeric_batches meter owner 8 (rows obs)
  val exact=numeric_batch_df owner=8 andalso scratch meter=V.scratch_limit
  val _=append_numeric_batch owner 0 []
  val empty=case !owner of NumericBatchOwner{used,...}=> !used=0 | _=>false
  val _=close_numeric_counter(SOME meter)owner
  val _=close_numeric_counter(SOME meter)owner
  val _=V.release meter(fill-1)
  val Context{compatibility,schema,...}=ctx
  val table=CheckedTable{rows=[([obs],NONE)],
    descriptors=Vector.fromList[(compatibility,schema,NONE)],
    source_id_count=0,rebound_id_count=0,direct_ids=true,
    rebound_intern=dempty identity_compare}
  val prior= !test_active_enabled
  val _=test_active_enabled:=true
  val stored=Exn.capture(fn()=>restore_checked_with
    (SOME{binding_count=0,rows=Vector.fromList[]}) (SOME meter)
    (fn()=>()) ctx table) ()
  val _=test_active_enabled:=prior
  val inactive=case Exn.release stored of Loaded{projection,inactive,...}=>
    inactive=1 andalso #active(usage projection)=0 andalso
    null(count_rows projection)
in denied andalso exact andalso empty andalso inactive andalso
  scratch meter=0 end)
fun faults obs=protected(fn()=>let
  fun direct ()=let
    val meter=V.new_meter() val owner=new_numeric_counter()
    val _=V.reserve meter 256
    val saved= !test_batch_make_probe
    val _=test_batch_make_probe:=(fn()=>raise Interrupt)
    val stopped=Exn.capture(fn()=>
      prepare_numeric_batches meter owner 8 (rows obs)) ()
    val _=test_batch_make_probe:=saved
    val clean=scratch meter=256 andalso numeric_batch_df owner<0
    val _=prepare_numeric_batches meter owner 8 (rows obs)
    val _=append_numeric_batch owner 0 [~2,0,3]
    val retry=ordered_numeric_batch owner 0=[(~2,1),(0,1),(3,1)]
    val _=close_numeric_counter(SOME meter)owner
    val _=V.release meter 256
  in clean andalso retry andalso scratch meter=0 andalso
    (case stopped of Exn.Exn Interrupt=>true | _=>false) end
  val retired=ref false
  val queued=Exn.capture(fn()=>Thread_Attributes.with_attributes
    Thread_Attributes.no_interrupts(fn _=>let
      val saved= !test_batch_make_probe
      val _=test_batch_make_probe:=(fn()=>Thread.interrupt(Thread.self()))
      val done=Exn.capture(fn()=>with_plan obs(fn _=>fn owner=>
        (append_numeric_batch owner 0 [1,3];
         ordered_numeric_batch owner 0=[(1,1),(3,1)]))) ()
      val _=test_batch_make_probe:=saved
      val _=retired:=Exn.release done
    in Thread_Attributes.expose_interrupt() end)) ()
in direct() andalso !retired andalso
  (case queued of Exn.Exn Interrupt=>true | _=>false) end)
end
fun test_count_batches_merge obs=CountBatchFixture.merge obs
fun test_count_batches_admission ctx obs=CountBatchFixture.admission ctx obs
fun test_count_batches_faults obs=CountBatchFixture.faults obs
fun test_count_batches_mode enabled stop action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val prior=(!Codec.test_disable_count_batches,!Codec.test_active_enabled,
        !Codec.test_batch_trace,!Codec.test_batch_step_probe,
        !Codec.test_active_balanced)
      val live= !Codec.test_active_numeric_live
      val ticks=ref 0 val events=ref []
      val _=Codec.test_disable_count_batches:=not enabled
      val _=Codec.test_active_enabled:=true
      val _=Codec.test_batch_trace:=SOME events
      val _=Codec.test_batch_admitted:=0
      val _=Codec.test_active_balanced:=true
      val _=Codec.test_batch_step_probe:=(fn()=>
        (ticks:= !ticks+1;if !ticks=stop then raise Interrupt else ()))
      val result=Exn.capture(fn()=>Thread_Attributes.with_attributes original
        (fn _=>action())) ()
      val admitted= !Codec.test_batch_admitted
      val clean= !Codec.test_active_numeric_live=live andalso
        !Codec.test_active_balanced
      val(disabled,active,trace,probe,balanced)=prior
      val _=Codec.test_disable_count_batches:=disabled
      val _=Codec.test_active_enabled:=active
      val _=Codec.test_batch_trace:=trace
      val _=Codec.test_batch_step_probe:=probe
      val _=Codec.test_active_balanced:=balanced
    in(result,rev(!events),admitted,clean)end)

structure LogicalControlsFixture = struct
structure V=Codec.V2Syntax
fun result(Exn.Res n)="ok:"^Int.toString n
  | result(Exn.Exn(CodecFailure(Resource s)))="resource:"^s
  | result(Exn.Exn e)=General.exnMessage e
fun arena texts controls count : V.arena =
  {atoms=Vector.fromList texts,
   descriptors=Vector.fromList(map(fn i=>
     {compatibility=i,schema=i,witness=SOME i})controls),
   types=Vector.fromList[],terms=V.owned_table(Vector.fromList[]),
   goals=Vector.fromList[],
   bindings=Vector.tabulate(count,fn _=>{descriptor=0,name=0,goal=0}),
   documents=Vector.fromList[],rows=Vector.fromList[]}
fun run old data keys mode stop room budget large=codec_guard Codec.limit
  (fn()=>let
    val meter as V.Meter{scratch,peak,work,...}=V.new_meter()
    val prior_bytes= !codec_compare_bytes
    val prior_steps= !codec_compare_steps
    val prior_event= !V.test_length_event
    val trace=ref([]:int list)
    val calls=ref 0
    val validations=ref 0
    fun event n=(trace:=n:: !trace;calls:= !calls+1;
      if stop=SOME(!calls) then raise Interrupt else ())
    fun custom()=(codec_compare_steps:=(fn()=>(event 0;prior_steps()));
      codec_compare_bytes:=(fn n=>(event n;prior_bytes n)))
    val _=if mode=1 then custom() else ()
    val _=case budget of NONE=>() | SOME maximum=>let
      val Codec.Work{expansion,expansion_limit,...}= !work
    in work:=Codec.Work{index=ref 0,expansion=expansion,
      index_limit=maximum,expansion_limit=expansion_limit} end
    val fill=case room of NONE=>0 | SOME n=>V.scratch_limit-n
    val _=V.reserve meter fill
    val _=V.test_length_event:=(fn(name,n)=>
      if mode=1 then event(if name="step" then ~1 else IntInf.toInt n)
      else ())
    fun text(false,i)=Vector.sub(keys,i)
      | text(true,_) = raise Fail "unexpected document"
    fun validate _=(validations:= !validations+1;
      if mode=2 andalso !validations=2 then custom() else
      if mode=2 andalso !validations=3 then
        (codec_compare_steps:=prior_steps;codec_compare_bytes:=prior_bytes)
      else ();if mode=3 then raise Fail "validation first" else ())
    fun length key=if large then Codec.limit else size(text key)
    fun compare(key,atom)=codec_string_compare(text key,atom)
    val action=if old then V.test_original_logical_size_by
      else V.logical_size_by_mode true
    val answer=Exn.capture(fn()=>action meter data length compare validate)()
    val Codec.Work{index,...}= !work
    val metrics=(!scratch-fill,!peak-fill,!index)
    val _=codec_compare_bytes:=prior_bytes
    val _=codec_compare_steps:=prior_steps
    val _=V.test_length_event:=prior_event
  in (result answer,rev(!trace),metrics,!validations) end)()
fun same data keys mode stop room budget large=
  run true data keys mode stop room budget large=
  run false data keys mode stop room budget large
val texts=["", "0:", "document", "middle", "saved-premise", "z"]
val keys=Vector.fromList["", "absent", "document", "saved-premise", "z"]
fun cases()=let
  fun one controls=let
    val data=arena texts controls (Vector.length keys)
    val (old,_,(_,old_peak,old_work),old_n)=
      run true data keys 0 NONE NONE NONE false
    val (current,_,(_,peak,spent),n)=
      run false data keys 0 NONE NONE NONE false
  in old=current andalso String.isPrefix "ok:" current andalso
    old_peak=peak andalso spent<=old_work andalso old_n=n end
in List.all one [[],[0],[2],[0,2,4,5],[0,0,2,2]] andalso
  same(arena [] [] 0)(Vector.fromList[])0 NONE NONE NONE false end
fun observers()=let
  val data=arena texts [0,2,4] (Vector.length keys)
  val (answer,events,_,_)=run false data keys 1 NONE NONE NONE false
  val old_flip=run true data keys 2 NONE NONE NONE false
  val new_flip=run false data keys 2 NONE NONE NONE false
  fun observed(a,b,_,d)=(a,b,d)
in String.isPrefix "ok:" answer andalso not(null events) andalso
  same data keys 1 NONE NONE NONE false andalso
  observed old_flip=observed new_flip andalso
  same data keys 3 NONE NONE NONE false end
fun limits()=let
  val data=arena texts [0,2,4] (Vector.length keys)
  val bytes=32+8*length texts
  fun denied room=same data keys 1 NONE(SOME room)NONE false
  val (wire,_,_,_)=run false data keys 1 NONE NONE NONE true
in denied(bytes-1) andalso denied bytes andalso
  same data keys 1 NONE NONE(SOME 0)false andalso
  same data keys 1 NONE NONE NONE true andalso
  String.isSubstring "wire" wire end
fun interrupts()=let
  val data=arena texts [0,2,4] (Vector.length keys)
  val (_,events,_,_)=run false data keys 1 NONE NONE NONE false
  val cuts=Lib.mk_set[1,length events div 2+1,length events]
  fun one cut=let
    val (answer,_,_,_)=run false data keys 1(SOME cut)NONE NONE false
    val (retry,_,_,_)=run false data keys 1 NONE NONE NONE false
  in String.isSubstring "Interrupt" answer andalso
    String.isPrefix "ok:" retry andalso
    same data keys 1(SOME cut)NONE NONE false end
in List.all one cuts end
end
fun test_logical_controls_cases()=LogicalControlsFixture.cases()
fun test_logical_controls_observers()=LogicalControlsFixture.observers()
fun test_logical_controls_limits()=LogicalControlsFixture.limits()
fun test_logical_controls_interrupts()=LogicalControlsFixture.interrupts()
fun test_logical_controls_mode old action=let
  val prior= !Codec.V2Syntax.test_logical_controls_old
  val _=Codec.V2Syntax.test_logical_controls_old:=old
  val answer=Exn.capture action()
  val _=Codec.V2Syntax.test_logical_controls_old:=prior
in Exn.release answer end

structure UnitIndexStepFixture = struct
structure V=Codec.V2Syntax
fun result(Exn.Res())="ok"
  | result(Exn.Exn(CodecFailure(Resource s)))="resource:"^s
  | result(Exn.Exn Interrupt)="interrupt"
  | result(Exn.Exn e)=General.exnMessage e
fun run old alias used limit other total_limit mode stop = let
  val index=ref used
  val total=if alias then index else ref other
  fun make counter maximum=Codec.Work{index=counter,expansion=ref 0,
    index_limit=maximum,expansion_limit=0}
  val work=ref(make index limit)
  val aggregate=ref(make total total_limit)
  val meter=V.Meter{scratch=ref 0,peak=ref 0,output=ref 0,
    work=work,aggregate=aggregate,payload=ref 0,source=ref 0,
    evictions=ref[]}
  val prior_event= !V.test_length_event
  val prior_stop= !V.test_exact_index_step_remaining
  val events=ref([]:(string*IntInf.int)list)
  val calls=ref 0
  fun event value=(events:=value:: !events;calls:= !calls+1;
    if mode=1 andalso !calls=1 then
      (work:=make(ref 40)41;aggregate:=make(ref 80)81)
    else if mode=2 andalso !calls=1 then let val shared=ref 90
      in work:=make shared 92;aggregate:=make shared 0 end
    else if mode=3 andalso stop=SOME(!calls) then raise Interrupt else ())
  val _=V.test_length_event:=event
  val _=V.test_exact_index_step_remaining:=
    (if mode=3 then 0 else case stop of NONE=>0 | SOME n=>n)
  val step=if old then V.test_original_unit_step else V.step
  fun state()=let
    val Codec.Work{index,index_limit,...}= !work
    val Codec.Work{index=total,index_limit=total_limit,...}= !aggregate
  in (!index,index_limit,!total,total_limit,
    PolyML.pointerEq(index,total)) end
  fun call()=let val outcome=Exn.capture(step meter)()
    in (result outcome,state(),!V.test_exact_index_step_remaining) end
  val outcomes=List.tabulate(4,fn _=>call())
  val _=V.test_length_event:=prior_event
  val _=V.test_exact_index_step_remaining:=prior_stop
in (outcomes,rev(!events)) end
fun same alias used limit other total_limit mode stop=
  run true alias used limit other total_limit mode stop=
  run false alias used limit other total_limit mode stop
fun aliases()=List.all(fn alias=>List.all(fn owner=>
  List.all(fn total=>same alias 0 owner 0 total 0 NONE)
    [0,1,2,4]) [0,1,2,4]) [false,true]
fun boundaries()=List.all(fn n=>
  same false n n n n 0 NONE andalso
  same false n(n+1)n(n+1)0 NONE andalso
  same true n(n+1)0 0 0 NONE)
  [0,1,1073741823,2147483647,4611686018427387904]
fun partial()=let
  val (answers,_)=run false false 0 2 0 0 0 NONE
  val first=List.nth(answers,0)
  val second=List.nth(answers,1)
  val third=List.nth(answers,2)
in first=("resource:index work",(1,2,0,0,false),0) andalso
  second=("resource:index work",(2,2,0,0,false),0) andalso
  third=second andalso same false 0 2 0 0 0 NONE end
fun replacements()=let
  val (distinct,_)=run false false 0 10 0 10 1 NONE
  val (shared,_)=run false false 0 10 0 10 2 NONE
in List.nth(distinct,1)=("ok",(41,41,81,81,false),0) andalso
  List.nth(shared,1)=("ok",(91,92,91,0,true),0) andalso
  List.all(fn mode=>same false 0 10 0 10 mode NONE andalso
    same true 0 10 0 0 mode NONE) [1,2] end
fun interrupts()=List.all(fn mode=>List.all(fn cut=>let
  val (outcomes,events)=run false false 0 10 0 10 mode(SOME cut)
  val raised=List.exists(fn(answer,_,_)=>answer="interrupt")outcomes
in raised andalso not(null events) andalso
  same false 0 10 0 10 mode(SOME cut) andalso
  same true 0 10 0 0 mode(SOME cut) end) [1,2,3]) [0,3]
end
fun test_unit_index_aliases()=UnitIndexStepFixture.aliases()
fun test_unit_index_boundaries()=UnitIndexStepFixture.boundaries()
fun test_unit_index_partial()=UnitIndexStepFixture.partial()
fun test_unit_index_replacements()=UnitIndexStepFixture.replacements()
fun test_unit_index_interrupts()=UnitIndexStepFixture.interrupts()

structure CompactObservationFixture = struct
fun failure(CodecFailure(Resource s))="resource:"^s
  | failure(CodecFailure(Malformed s))="malformed:"^s
  | failure(CodecFailure(Internal s))="internal:"^s
  | failure Interrupt="interrupt"
  | failure e=General.exnMessage e
fun run old compact mode authority stop = let
  val theorem=arithmeticTheory.ADD1
  val truth=DB.fetch "bool" "TRUTH"
  val facts=[("p",theorem),("alias",theorem),("pure",truth)]
  fun make_context compatibility schema facts=context
    {environment=Context.snapshot(),compatibility=compatibility,
     schema=schema,facts=facts}
  val source=make_context "compact-observation" "features" facts
  val target=make_context (if mode=3 then "foreign" else "compact-observation")
    (if mode=4 then "other-features" else "features")
    (if mode=1 then List.filter(fn(n,_)=>n<>"alias")facts else facts)
  fun observation subject theorem fs ps origin=case human source
      {subject=subject,theorem=theorem,features=fs,dependencies=SOME ps,
       original_count=length ps,definition=false,provenance=origin} of
        Verified value=>value | _=>raise Fail "observation fixture input"
  val first=observation Anonymous truth ["x","y"]
    ["p","alias","pure"] "z"
  val second=observation Anonymous truth ["x","y"]
    ["p","alias","pure"] "a"
  val saved=observation(Saved "p")theorem ["saved"] ["p","alias"] "saved"
  val pure=observation Anonymous truth ["pure"] ["pure"] "pure"
  val state=foldl(fn(obs,s)=> #state(add{epoch=epoch s,observation=obs}s))
    (empty source)[first,second,saved,pure]
  val wire=encode_snapshot(SOME(hhAuthority.fixture "first"))state
  val previous=(!Codec.test_compact_observation_old,
    !Codec.test_compact_observation_reused,
    !Codec.test_compact_premises_reused,!test_v2_probe,
    !test_identity_probe,!Codec.V2Syntax.test_length_event)
  val _=Codec.test_compact_observation_old:=old
  val _=Codec.test_compact_observation_reused:=0
  val _=Codec.test_compact_premises_reused:=0
  val events=ref([]:(string*IntInf.int)list)
  val calls=ref 0
  fun event value=(events:=value:: !events;calls:= !calls+1;
    if stop=SOME(!calls) then raise Interrupt else ())
  val _=test_v2_probe:=(fn name=>event("v2:"^name,0))
  val _=test_identity_probe:=(fn name=>event("identity:"^name,0))
  val _=Codec.V2Syntax.test_length_event:=(fn(name,n)=>event("meter:"^name,n))
  val _=hhAuthority.fixture_reset_checks()
  val ns_calls=ref 0
  val _=hhAuthority.fixture_check_probe(fn()=>
    (ns_calls:= !ns_calls+1;event("current",IntInf.fromInt(!ns_calls));
     if mode=5 andalso !ns_calls=3 then hhAuthority.fixture_dirty true
     else ()))
  val before_key=Context.snapshot_key(Context.snapshot())
  val before_serial=Context.mutation_serial()
  val answer=Exn.capture(fn()=>test_checked_identity_mode compact NONE
    (fn()=>decode_snapshot{context=target,
      authority=SOME(hhAuthority.fixture authority)}wire))()
  val trace=rev(!events)
  val checks=hhAuthority.fixture_checks()
  val reused= !Codec.test_compact_observation_reused
  val premises= !Codec.test_compact_premises_reused
  val _=hhAuthority.fixture_check_probe(fn()=>())
  val _=hhAuthority.fixture_dirty false
  val (prior_old,prior_reused,prior_ps,prior_v2,prior_identity,prior_meter)=
    previous
  val _=Codec.test_compact_observation_old:=prior_old
  val _=Codec.test_compact_observation_reused:=prior_reused
  val _=Codec.test_compact_premises_reused:=prior_ps
  val _=test_v2_probe:=prior_v2
  val _=test_identity_probe:=prior_identity
  val _=Codec.V2Syntax.test_length_event:=prior_meter
  fun inspect stored=let val projected=snapshot_projection stored
    in (usage projected,premise_counts projected,document_counts projected,
      document_entries projected,observation_entries projected,
      inactive_reasons projected,snapshot_retained_usage stored,
      snapshot_inactive_count stored,encode_retained stored,
      encode_snapshot(SOME(hhAuthority.fixture "first"))projected) end
  val observed=case answer of Exn.Res(stored,stats)=>
      ("ok",SOME(inspect stored), #chosen stats)
    | Exn.Exn e=>(failure e,NONE,0)
  val unchanged=before_key=Context.snapshot_key(Context.snapshot()) andalso
    before_serial=Context.mutation_serial()
in (observed,trace,checks,reused,premises,unchanged) end
fun comparable(a,b,c,_,_,f)=(a,b,c,f)
fun pair compact mode authority stop=
  comparable(run true compact mode authority stop)=
  comparable(run false compact mode authority stop)
fun active()=let
  val ((status,summary,chosen),_,_,reused,premises,unchanged)=
    run false true 0 "second" NONE
  val (_,_,_,old_reused,_,_)=run true true 0 "second" NONE
in status="ok" andalso Option.isSome summary andalso chosen=1 andalso
  reused>0 andalso premises>0 andalso old_reused=0 andalso unchanged andalso
  pair true 0 "second" NONE end
fun aliases()=let
  val ((_,summary,_),_,_,_,_,_)=run false true 0 "second" NONE
  val filtered=case summary of SOME(_,counts,_,_,observations,_,_,_,_,_)=>
      length counts=2 andalso List.exists
        (fn {premises,effective,...}=>length premises>length effective)
        observations
    | NONE=>false
in filtered andalso pair true 0 "second" NONE end
fun fallback()=List.all(fn(compact,mode,authority)=>let
  val ((status,summary,chosen),_,_,reused,_,unchanged)=
    run false compact mode authority NONE
  val generic=not compact orelse mode=3 orelse mode=4
in status="ok" andalso Option.isSome summary andalso unchanged andalso
  (if generic then chosen=0 andalso reused=0 else true) andalso
  (if authority="deny" then reused=0 else true) andalso
  pair compact mode authority NONE end)
  [(true,1,"second"),(true,0,"deny"),(true,3,"second"),
   (true,4,"second"),(false,0,"second")]
fun interrupts()=let
  val (_,events,_,_,_,_)=run false true 0 "second" NONE
  val cuts=Lib.mk_set[1,length events div 2+1,length events]
  fun one cut=let
    val ((status,_,_),_,_,_,_,unchanged)=run false true 0 "second"(SOME cut)
    val ((retry,_,_),_,_,_,_,_)=run false true 0 "second" NONE
  in status="interrupt" andalso retry="ok" andalso unchanged andalso
    pair true 0 "second"(SOME cut) end
in List.all one cuts end
fun fences()=let
  val ((status,_,_),trace,checks,_,_,_)=run false true 5 "second" NONE
  val ((retry,_,_),_,_,_,_,_)=run false true 0 "second" NONE
in status<>"ok" andalso checks>=3 andalso not(null trace) andalso
  retry="ok" andalso pair true 5 "second" NONE end
end
fun test_compact_observation_active()=CompactObservationFixture.active()
fun test_compact_observation_aliases()=CompactObservationFixture.aliases()
fun test_compact_observation_fallback()=CompactObservationFixture.fallback()
fun test_compact_observation_interrupts()=CompactObservationFixture.interrupts()
fun test_compact_observation_fences()=CompactObservationFixture.fences()

structure GraphNodesFixture = struct
structure V=Codec.V2Syntax
fun outcome(Exn.Res ids)="ok:"^String.concatWith ","(map Int.toString ids)
  | outcome(Exn.Exn e)=General.exnMessage e
fun run old data all stop budget room=codec_guard 1000000(fn()=>let
  val before_context=Context.snapshot()
  val before_serial=Context.mutation_serial()
  val meter as V.Meter{scratch,peak,work,...}=V.new_meter()
  val view=V.materializer meter data
  val prior_old= !V.test_graph_nodes_old
  val prior_event= !V.test_length_event
  val _=V.test_graph_nodes_old:=old
  val _=case budget of NONE=>() | SOME maximum=>let
    val Codec.Work{expansion,expansion_limit,...}= !work
  in work:=Codec.Work{index=ref 0,expansion=expansion,
    index_limit=maximum,expansion_limit=expansion_limit} end
  val fill=case room of NONE=>0
    | SOME amount=>V.scratch_limit- !scratch-amount
  val _=V.reserve meter fill
  val events=ref([]:(string*IntInf.int)list)
  val position=ref 0
  fun event value=(events:=value:: !events;position:= !position+1;
    if stop=SOME(!position) then raise Interrupt else ())
  val _=V.test_length_event:=event
  fun action()=let
    val ids= Codec.V2Syntax.materialized_nodes view all 0
    val _= Codec.V2Syntax.release_nodes meter ids
  in ids end
  fun metrics()=let val Codec.Work{index,expansion,...}= !work
    in (!scratch,!peak,!index,!expansion) end
  val first=Exn.capture action()
  val trace=rev(!events)
  val first_metrics=metrics()
  val _=events:=[]
  val _=V.test_length_event:=(fn value=>events:=value:: !events)
  val retry=case first of Exn.Exn e=>if Exn.is_interrupt e then
      SOME(outcome(Exn.capture action())) else NONE | _=>NONE
  val retry_trace=rev(!events)
  val final_metrics=metrics()
  val _=V.test_length_event:=prior_event
  val _=V.test_graph_nodes_old:=prior_old
  val _= #close view()
  val _=V.release meter fill
  val clean= !scratch=0
  val unchanged=Context.snapshot_key before_context=
      Context.snapshot_key(Context.snapshot()) andalso
    before_serial=Context.mutation_serial()
in (outcome first,trace,first_metrics,retry,retry_trace,final_metrics,
    clean,unchanged) end)()
fun pair data all stop budget room=
  run true data all stop budget room=run false data all stop budget room
fun deep n bad : V.arena=
  {atoms=Vector.fromList["'a","x"],descriptors=Vector.fromList[],
   types=Vector.fromList[V.Var 0],
   terms=V.owned_table(Vector.tabulate(n+1,fn i=>
     if i=0 then V.Free(1,0) else V.Apply(0,i-1))),
   goals=Vector.fromList[{hypotheses=Vector.fromList[0,0],
     conclusion=if bad then n+1 else n}],
   bindings=Vector.fromList[],documents=Vector.fromList[],
   rows=Vector.fromList[]}
fun semantics()=let
  val data=ScalarGoalFixture.arena 0 4 300
  fun one all=let
    val (answer,events,_,_,_,_,clean,unchanged)=
      run false data all NONE NONE NONE
    val steps=List.filter(fn(name,_)=>name="step")events
  in String.isPrefix "ok:" answer andalso not(null steps) andalso
    clean andalso unchanged andalso
    pair data all NONE NONE NONE end
in List.all one [false,true] andalso
  List.all(fn n=>pair(deep n false)true NONE NONE NONE) [0,1,10,1000]
end
fun failures()=let
  val data=ScalarGoalFixture.arena 0 4 100
  val (ok,_,(_,_,spent,_),_,_,_,_,_)=run true data true NONE NONE NONE
  fun short budget=pair data true NONE (SOME budget) NONE
  fun tight room=pair data true NONE NONE (SOME room)
  val (edge,_,_,_,_,_,_,_)=run false(deep 4096 false)true NONE NONE NONE
  val (over,_,_,_,_,_,_,_)=run false(deep 4097 false)true NONE NONE NONE
in String.isPrefix "ok:" ok andalso short spent andalso short(spent-1)
  andalso short 0 andalso List.all tight [0,1,32,64,128,256]
  andalso pair(deep 3 true)true NONE NONE NONE
  andalso String.isPrefix "ok:" edge
  andalso String.isSubstring "recipe depth" over
  andalso pair(deep 4096 false)true NONE NONE NONE
  andalso pair(deep 4097 false)true NONE NONE NONE end
fun interrupts()=let
  val data=ScalarGoalFixture.arena 0 4 20
  val (_,events,_,_,_,_,_,_)=run true data true NONE NONE NONE
  val positions=List.mapPartial(fn(i,(name,_))=>
    if name="step" orelse name="reserve" then SOME(i+1) else NONE)
    (ListPair.zip(List.tabulate(length events,I),events))
  val cuts=Lib.mk_set[hd positions,List.nth(positions,length positions div 2),
    List.last positions]
  fun one at=let
    val (answer,_,_,retry,_,_,clean,unchanged)=
      run false data true (SOME at) NONE NONE
  in String.isSubstring "Interrupt" answer andalso clean andalso unchanged
    andalso (case retry of SOME text=>String.isPrefix "ok:" text|_=>false)
    andalso pair data true (SOME at) NONE NONE end
in List.all one cuts andalso pair data false NONE NONE NONE end
end
fun test_graph_nodes_semantics()=GraphNodesFixture.semantics()
fun test_graph_nodes_failures()=GraphNodesFixture.failures()
fun test_graph_nodes_interrupts()=GraphNodesFixture.interrupts()

structure SymbolByteFixture = struct
structure V=Codec.V2Syntax
fun scratch(V.Meter{scratch,...})= !scratch
fun costs(V.Meter{work,...})=let val Codec.Work{index,expansion,...}= !work
  in(!index,!expansion)end
fun with_scope enabled shared custom ctx wire action=codec_guard Codec.limit
  (fn()=>let
    val disabled= !test_symbol_byte_disabled
    val steps= !codec_compare_steps
    val _=test_symbol_byte_disabled:=not enabled
    val _=if custom then codec_compare_steps:=(fn()=>steps())else()
    val meter=V.new_meter()
    val arena=V.parse meter{owner=wire,start=0,len=size wire}
    val prepared=V.prepare meter arena
    fun current()=if current_context ctx then()else
      raise CodecFailure(Unauthorized "byte fixture changed")
    val Context{environment,generation,...}=ctx
    val source=if shared then Codec.SharedWorld(valOf(V2World.capture
      {context=ctx,environment=environment,generation=generation,
       namespace=hhAuthority.capture_namespace_fence(),live=false}))
      else Codec.Standalone{context=ctx,current=current}
    val proof=Codec.new_v2_certificates_source source prepared
    val result=Exn.capture(fn()=>action(meter,proof))()
    val _= #close proof()
    val _=test_symbol_byte_disabled:=disabled
    val _=codec_compare_steps:=steps
  in Exn.release result end)()
fun parity ctx wire=let
  val prior_collector= !test_live_symbol_old
  val _=test_live_symbol_old:=true
  fun one enabled=with_scope enabled true false ctx wire(fn(meter,proof)=>let
    val initial= #test_charge proof()
    val _= #test_activate proof 0
    val _= #test_activate proof 0
    val warm= #test_cached proof 0 andalso not(#test_cached proof 1)
    val filled= #test_charge proof()
    val neutral= #neutral proof "v2-compat-source" 0
    val live= #live proof neutral
    val _= #use_live proof 0 live
    val _= #use_live proof 0 live
    val shared= #test_cached proof 0 andalso #test_cached proof 1
    val fee= #test_charge proof()
  in(initial,filled,fee,warm,shared,costs meter,
     #test_byte_live proof(),#test_mark_count proof())end)
  val(a,b,c,warm,shared,work,bytes,marks)=one true
  val(x,y,z,old_warm,old_shared,old_work,old_bytes,_)=one false
  val _=test_live_symbol_old:=prior_collector
in a=98 andalso b=a andalso c=a+160 andalso warm andalso shared
  andalso bytes andalso marks=2 andalso x=80 andalso y=x+64
  andalso z=x+160+128 andalso old_warm andalso old_shared
  andalso not old_bytes andalso work=old_work end
fun fallback ctx wire=let
  fun one shared custom=with_scope true shared custom ctx wire
    (fn(_,proof)=>let val initial= #test_charge proof()
      val _= #test_activate proof 0 val _= #test_activate proof 0
    in not(#test_byte_live proof()) andalso initial=80 andalso
      #test_charge proof()=initial+64 andalso #test_cached proof 0 end)
in one false false andalso one true true andalso
  SymbolAdmissionFixture.capacity ctx wire end
fun lifecycle ctx wire=with_scope true true false ctx wire
  (fn(meter,proof)=>let
    val _= #test_activate proof 0
    val initial=scratch meter val fee= #test_total_charge proof()
    val amount=V.scratch_limit-initial+1
    val _=V.reserve meter amount val _=V.release meter amount
    val clean= #test_generation proof()=1 andalso
      #test_total_charge proof()=0 andalso scratch meter=initial-fee
    val _= #test_activate proof 0
  in clean andalso not(#test_cached proof 0) andalso
    not(#test_byte_live proof()) andalso #test_charge proof()=0 end)
fun interrupts ctx wire=let
  fun one phase=with_scope true true false ctx wire(fn(_,proof)=>let
    val fee= #test_charge proof() val old= !test_symbol_byte_probe
    val fired=ref false
    val _=test_symbol_byte_probe:=(fn(event,_)=>if event=phase then
      (fired:=true;raise Interrupt)else())
    val stopped=Exn.capture(#test_activate proof)0
    val _=test_symbol_byte_probe:=old
    val valid= #test_cached proof 0=(phase="after")
    val _= #test_activate proof 0
  in !fired andalso valid andalso #test_cached proof 0 andalso
    #test_charge proof()=fee andalso
    (case stopped of Exn.Exn Interrupt=>true|_=>false)end)
  fun stale()=with_scope true true false ctx wire(fn(_,proof)=>let
    val fee= #test_charge proof() val old= !test_symbol_byte_probe
    val _=test_symbol_byte_probe:=(fn(event,_)=>if event="before" then
      hhAuthority.fixture_dirty true else())
    val stopped=Exn.capture(#test_activate proof)0
    val _=test_symbol_byte_probe:=old
    val _=hhAuthority.fixture_dirty false
    val clear=not(#test_cached proof 0)andalso #test_charge proof()=fee
    val _= #test_activate proof 0
  in clear andalso #test_cached proof 0 andalso
    (case stopped of Exn.Exn(CodecFailure(Unauthorized _))=>true|_=>false)end)
  fun stale_hit()=with_scope true true false ctx wire(fn(_,proof)=>let
    val _= #test_activate proof 0 val fee= #test_charge proof()
    val _=hhAuthority.fixture_dirty true
    val result=Exn.capture(#test_activate proof)0
    val _=hhAuthority.fixture_dirty false
    val _= #test_activate proof 0
  in #test_cached proof 0 andalso #test_charge proof()=fee andalso
    (case result of Exn.Exn(CodecFailure(Unauthorized _))=>true|_=>false)end)
  fun cleared()=with_scope true true false ctx wire(fn(_,proof)=>let
    val old= !test_symbol_byte_probe
    val _=test_symbol_byte_probe:=(fn(event,_)=>if event="before" then
      #close proof()else())
    val _= #test_activate proof 0
    val _=test_symbol_byte_probe:=old
  in #test_generation proof()=1 andalso #test_charge proof()=0 andalso
    not(#test_cached proof 0)end)
  fun queued()=let
    val completed=ref false val old= !test_symbol_byte_probe
    val outcome=Exn.capture(fn()=>Thread_Attributes.with_attributes
      Thread_Attributes.no_interrupts(fn _=>let
        val _=test_symbol_byte_probe:=(fn(event,_)=>if event="before" then
          Thread.interrupt(Thread.self())else())
        val _=with_scope true true false ctx wire(fn(_,proof)=>
          (#test_activate proof 0;completed:= #test_cached proof 0))
        val _=test_symbol_byte_probe:=old
      in Thread_Attributes.expose_interrupt()end))()
    val _=test_symbol_byte_probe:=old
  in !completed andalso(case outcome of Exn.Exn Interrupt=>true|_=>false)end
in one "before" andalso one "after" andalso stale() andalso
  stale_hit() andalso cleared() andalso queued() end
end
fun test_symbol_bytes_parity ctx wire=SymbolByteFixture.parity ctx wire
fun test_symbol_bytes_fallback ctx wire=SymbolByteFixture.fallback ctx wire
fun test_symbol_bytes_lifecycle ctx wire=SymbolByteFixture.lifecycle ctx wire
fun test_symbol_bytes_interrupts ctx wire=SymbolByteFixture.interrupts ctx wire
fun test_symbol_byte_mode enabled action=let
  val old= !test_symbol_byte_disabled
  val prior_count= !test_symbol_byte_admitted
  val _=test_symbol_byte_disabled:=not enabled
  val result=Exn.capture action()
  val _=test_symbol_byte_disabled:=old
in(Exn.release result,!test_symbol_byte_admitted-prior_count)end

structure JointScopeFixture = struct
open Codec
structure V=V2Syntax
fun owner ctx wire=let
  fun one enabled shared custom expected=
    SymbolByteFixture.with_scope enabled shared custom ctx wire
      (fn(_,proof)=>let
        val n= #test_count proof
        val initial= #test_scope_credit proof()
        val Context{compatibility,...}=ctx
        val _= #neutral proof compatibility 0
        val promoted= #test_scope_credit proof()=initial
        val _= #close proof()
      in n>=5 andalso initial=(if expected then 7*n-32 else 0)
        andalso promoted andalso #test_scope_credit proof()=0 end)
  val denied=let
    val old= !test_joint_pressure
    val _=test_joint_pressure:=true
    val result=Exn.capture(fn()=>
      SymbolByteFixture.with_scope true true false ctx wire
        (fn(meter,proof)=>let
          val paid= !test_joint_reserved
          val _=V.release meter paid
          val _=test_joint_reserved:=0
        in paid>0 andalso #test_charge proof()=0 andalso
          #test_scope_credit proof()=0 end))()
    val _=test_joint_pressure:=old
  in Exn.release result end
in one true true false true andalso one false true false false
  andalso one true false false false andalso one true true true false
  andalso denied end
fun parameters()=let val wide=PackedDenseFixture.supported()
  val count=if wide then 100000 else 60000
  val dense=2080+(if wide then 8 else 16)*count
  val sparse=2080+96*8192
in(count,dense,sparse,96+count,7*count-32)end
fun kind(slot:closed_scope_data option ref)=case !slot of NONE=>"none"
  | SOME{storage=DenseScopes _,...}=>"dense"
  | SOME{storage=PackedDenseScopes _,...}=>"dense" | SOME _=>"sparse"
fun capacity()=BalancedScopeFixture.with_mode true true(fn()=>let
  val(count,dense,sparse,base,saving)=parameters()
  val edge=dense-sparse
  fun one credit room wrapper expected fee=let
    val meter as V.Meter{scratch,...}=V.new_meter()
    val slot=ref(NONE:closed_scope_data option)
    val initial=V.scratch_limit-room
    val _=V.reserve meter initial
    val _=if wrapper then V.allocate_closed_scopes meter count slot else
      V.allocate_closed_scopes_with_credit meter count credit slot
    val held=case !slot of NONE=>0 | SOME{charge,...}=>charge
    val good=kind slot=expected andalso held=fee andalso
      !scratch=initial+held
    val _=V.clear_closed_scopes meter slot
  in good andalso !scratch=initial end
in edge>0 andalso saving>=edge andalso
  base+dense<=64+8*count+sparse andalso
  one 0 V.scratch_limit true "sparse" sparse andalso
  one (~1) V.scratch_limit false "sparse" sparse andalso
  one (edge-1) V.scratch_limit false "sparse" sparse andalso
  one edge V.scratch_limit false "dense" dense andalso
  one saving dense false "dense" dense andalso
  one saving sparse false "sparse" sparse andalso
  one saving(sparse-1)false "none" 0 end)
fun failures()=BalancedScopeFixture.with_mode true true(fn()=>let
  val(count,dense,_,base,saving)=parameters()
  fun one mode=let
    val meter as V.Meter{scratch,evictions,...}=V.new_meter()
    val slot=ref(NONE:closed_scope_data option)
    val _=V.reserve meter base
    val prior= !V.test_scope_probe
    val _=V.test_scope_probe:=(fn event=>if event="paid" andalso mode<2
      then(if mode=0 then raise Fail "joint allocation" else raise Interrupt)
      else if event="installed" andalso mode=3 then
        Thread.interrupt(Thread.self())else())
    val completed=ref false
    val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
      Thread_Attributes.no_interrupts(fn _=>let
        val _=V.allocate_closed_scopes_with_credit meter count saving slot
        val _=completed:=(kind slot="dense" andalso !scratch=base+dense)
        val _=V.clear_closed_scopes meter slot
        val _=V.release meter base
      in if mode=3 then Thread_Attributes.expose_interrupt()else()end))()
    val _=V.test_scope_probe:=prior
    val rolled=kind slot="none" andalso
      !scratch=(if mode<2 then base else 0)
    val _=if mode<2 then V.release meter base else()
    val _=V.allocate_closed_scopes_with_credit meter count saving slot
    val retry=kind slot="dense" andalso !scratch=dense
    val calls=ref 0
    val old= !evictions
    val cell=ref(SOME(fn()=>(calls:= !calls+1;
      V.clear_closed_scopes meter slot)))
    val _=evictions:=cell::old
    val amount=V.scratch_limit- !scratch+1
    val _=V.reserve meter amount val _=V.release meter amount
    val _=cell:=NONE val _=evictions:=old
    val expected=if mode=0 then "fail:joint allocation"
      else if mode=1 orelse mode=3 then "interrupt" else "ok"
  in ScopeProofFixture.result result=expected andalso rolled andalso retry
    andalso(mode<2 orelse !completed)andalso !calls=1 andalso !scratch=0 end
in List.all one[0,1,2,3]end)
end
fun test_joint_scope_owner ctx wire=JointScopeFixture.owner ctx wire
fun test_joint_scope_capacity()=JointScopeFixture.capacity()
fun test_joint_scope_failures()=JointScopeFixture.failures()

structure LiveSymbolFixture = struct
structure V=Codec.V2Syntax
fun arena() : V.arena=
  {atoms=Vector.fromList["'a","thy","C","x"],
   descriptors=Vector.fromList[],
   types=Vector.fromList[V.Var 0,V.Oper(1,2,Vector.fromList[0,0])],
   terms=V.owned_table(Vector.fromList[V.Free(3,0),V.Bound(0,0),
     V.Const(1,2,1),V.Apply(2,0),V.Abs(0,3),V.Apply(4,1)]),
   goals=Vector.fromList[{hypotheses=Vector.fromList[3,0,3],conclusion=5}],
   bindings=Vector.fromList[],documents=Vector.fromList[],
   rows=Vector.fromList[]}
fun symbol(data:V.arena)i=i<Vector.length(#types data) orelse
  (case V.table_sub(#terms data,i-Vector.length(#types data))of
     V.Const _=>true|_=>false)
fun result(Exn.Res text)=text
  | result(Exn.Exn(CodecFailure(Resource message)))="resource:"^message
  | result(Exn.Exn error)=General.exnMessage error
fun run selected data stop budget room=codec_guard 1000000(fn()=>let
  val meter as V.Meter{scratch,peak,work,...}=V.new_meter()
  val view=V.materializer meter data
  val prior= !V.test_length_event
  val _=case budget of NONE=>()|SOME limit=>let
    val Codec.Work{expansion,expansion_limit,...}= !work
  in work:=Codec.Work{index=ref 0,index_limit=limit,
       expansion=expansion,expansion_limit=expansion_limit}end
  val fill=case room of NONE=>0
    | SOME amount=>V.scratch_limit- !scratch-amount
  val _=V.reserve meter fill
  val events=ref([]:(string*IntInf.int)list)
  val position=ref 0
  fun event value=(events:=value:: !events;position:= !position+1;
    if stop=SOME(!position)then raise Interrupt else())
  val _=V.test_length_event:=event
  fun consume()=let
    val(ids,paid)=if selected then V.materialized_symbols view 0 else let
      val all= V.materialized_nodes view true 0
    in(List.filter(symbol data)all,64*length all)end
    val answer=String.concatWith ","(map Int.toString ids)
  in(answer,paid)end
  fun action()=let val(answer,paid)=consume()
    val _=V.release meter paid
  in answer end
  fun metrics()=let val Codec.Work{index,expansion,...}= !work
    in(!scratch,!peak,!index,!expansion)end
  val first=Exn.capture action()
  val trace=rev(!events) val first_metrics=metrics()
  val _=events:=[]
  val _=V.test_length_event:=(fn value=>events:=value:: !events)
  val retry=case first of Exn.Exn error=>if Exn.is_interrupt error then
      SOME(result(Exn.capture action()))else NONE|_=>NONE
  val retry_trace=rev(!events) val final_metrics=metrics()
  val _=V.test_length_event:=prior
  val _= #close view() val _=V.release meter fill
in(result first,trace,first_metrics,retry,retry_trace,final_metrics,
   !scratch=0)end)()
fun pair data stop budget room=
  run false data stop budget room=run true data stop budget room
fun selection()=let
  val data=arena()
  val(answer,_,(_,_,spent,_),_,_,_,clean)=run true data NONE NONE NONE
  val full=GraphNodesFixture.run false data true NONE NONE NONE
in answer="0,1,4" andalso clean andalso spent>0 andalso
  pair data NONE NONE NONE andalso
  (case full of(text,_,_,_,_,_,_,_)=>text<>"ok:"^answer)end
fun frontiers()=let
  val data=arena()
  val(_,_,(_,_,spent,_),_,_,_,_)=run true data NONE NONE NONE
in List.all(fn room=>pair data NONE NONE(SOME room))[0,1,63,64,128,512]
  andalso List.all(fn fuel=>pair data NONE(SOME fuel)NONE)
    [0,spent-1,spent]
  andalso pair(GraphNodesFixture.deep 3 true)NONE NONE NONE
  andalso pair(GraphNodesFixture.deep 4096 false)NONE NONE NONE
  andalso pair(GraphNodesFixture.deep 4097 false)NONE NONE NONE end
fun interrupts()=let
  val data=arena()
  val(_,events,_,_,_,_,_)=run true data NONE NONE NONE
  val positions=List.mapPartial(fn(i,(name,_))=>
    if name="step" orelse name="reserve" then SOME(i+1)else NONE)
    (ListPair.zip(List.tabulate(length events,I),events))
  val cuts=Lib.mk_set[hd positions,List.nth(positions,length positions div 2),
    List.last positions]
  fun one cut=let
    val(answer,_,_,retry,_,_,clean)=run true data(SOME cut)NONE NONE
  in String.isSubstring "Interrupt" answer andalso clean andalso
    Option.isSome retry andalso pair data(SOME cut)NONE NONE end
in List.all one cuts end
fun world ctx theorem=let
  val prior= !test_live_symbol_old
  val probe= !test_v2_probe
  fun one old custom=let
    val _=test_live_symbol_old:=old
    val steps= !codec_compare_steps
    val observation=case human ctx{subject=Anonymous,theorem=theorem,
      features=["f"],dependencies=SOME["p","alias"],original_count=2,
      definition=false,provenance="live symbols"}of
        Verified value=>value|_=>raise Fail "live symbol observation"
    val source= #state(add{epoch=0,observation=observation}(empty ctx))
    val wire=encode_snapshot(SOME(hhAuthority.fixture "first"))source
    val events=ref([]:string list)
    val calls= !test_live_symbol_calls
    val _=test_v2_probe:=(fn name=>(events:=name:: !events;
      if custom andalso name="preflight" then let
        val original= !codec_compare_steps
      in codec_compare_steps:=(fn()=>original())end else()))
    val loaded=decode_snapshot{context=ctx,
      authority=SOME(hhAuthority.fixture "second")}wire
    val _=codec_compare_steps:=steps
  in(encode_retained loaded,usage(snapshot_projection loaded),
     rev(!events),!test_live_symbol_calls-calls)end
  val(a,u,events,calls)=one false false
  val(b,v,old_events,old_calls)=one true false
  val(c,w,custom_events,custom_calls)=one false true
  val _=test_live_symbol_old:=prior val _=test_v2_probe:=probe
in a=b andalso b=c andalso u=v andalso v=w andalso events=old_events
  andalso old_events=custom_events andalso calls>0 andalso old_calls=0
  andalso custom_calls=0 end
end
fun test_live_symbol_selection()=LiveSymbolFixture.selection()
fun test_live_symbol_frontiers()=LiveSymbolFixture.frontiers()
fun test_live_symbol_interrupts()=LiveSymbolFixture.interrupts()
fun test_live_symbol_world ctx theorem=LiveSymbolFixture.world ctx theorem

structure LayoutVisitFixture = struct
structure V=Codec.V2Syntax
fun vec values=Vector.fromList values
fun arena() : V.arena=
  {atoms=vec["C","c","s","thy","w","x"],
   descriptors=vec[{compatibility=1,schema=2,witness=SOME 4}],
   types=vec[V.Var 5,V.Oper(3,0,vec[0,0])],
   terms=V.owned_table(vec[V.Free(5,0),V.Bound(0,0),V.Const(3,0,1),
     V.Apply(2,0),V.Abs(0,1),V.Apply(3,4)]),
   goals=vec[{hypotheses=vec[0,1,2,3,4],conclusion=5}],
   bindings=vec[{descriptor=0,name=5,goal=0}],
   documents=vec[{descriptor=0,subject=V.Anonymous 0,
     raw=V.OwnedRefs(vec[5]),features=vec[1]}],
   rows=vec[{document=0,premises=vec[0,0],origins=vec[4],
     representative=4,bytes=24,incidences=0}]}
fun modify(data:V.arena)which : V.arena=let
  val {atoms,descriptors,types,terms,goals,bindings,documents,rows}=data
  val d={compatibility=if which=9 then 2 else 1,schema=4,witness=NONE}
in {atoms=if which=0 then Vector.concat[atoms,vec["unused"]]else atoms,
    descriptors=if which=1 then Vector.concat[descriptors,descriptors]
      else if which>=7 andalso which<=9 then
        Vector.concat[descriptors,vec[d]]else descriptors,
    types=if which=2 then Vector.concat[types,vec[V.Var 5]]else types,
    terms=if which=3 then V.owned_table(Vector.concat[
      Vector.tabulate(V.table_length terms,fn i=>V.table_sub(terms,i)),
      vec[V.Free(5,0)]])else terms,
    goals=if which=4 then Vector.concat[goals,goals]
      else if which=10 then vec[{hypotheses=vec[1,0,2,3,4],conclusion=5}]
      else goals,
    bindings=if which=5 then Vector.concat[bindings,bindings]
      else if which>=7 andalso which<=9 then vec[
        {descriptor=1,name=5,goal=0}]else bindings,
    documents=if which=6 then Vector.concat[documents,documents]
      else if which=8 then vec[{descriptor=0,subject=V.Saved 0,
        raw=V.OwnedRefs(vec[5]),features=vec[1]}]else documents,
    rows=rows}end
fun deep n : V.arena=
  {atoms=vec["c","s","t","w","x"],
   descriptors=vec[{compatibility=0,schema=1,witness=SOME 3}],
   types=vec[V.Var 2],terms=V.owned_table(Vector.tabulate(n+1,
     fn i=>if i=0 then V.Free(4,0)else V.Apply(i-1,0))),
   goals=vec[{hypotheses=vec[],conclusion=n}],bindings=vec[],
   documents=vec[{descriptor=0,subject=V.Anonymous 0,
     raw=V.OwnedRefs(vec[4]),features=vec[]}],
   rows=vec[{document=0,premises=vec[],origins=vec[3],
     representative=3,bytes=8,incidences=0}]}
val empty_arena : V.arena={atoms=vec[],descriptors=vec[],types=vec[],
  terms=V.owned_table(vec[]),goals=vec[],bindings=vec[],documents=vec[],
  rows=vec[]}
fun result(Exn.Res())="ok"
  | result(Exn.Exn(CodecFailure(Resource message)))="resource:"^message
  | result(Exn.Exn(Fail message))="fail:"^message
  | result(Exn.Exn error)=General.exnMessage error
fun run old data stop budget room custom=codec_guard 1000000(fn()=>let
  val meter as V.Meter{scratch,peak,work,...}=V.new_meter()
  val before_context=Context.snapshot_key(Context.snapshot())
  val serial=Context.mutation_serial()
  val event_hook= !V.test_length_event
  val old_bytes= !codec_compare_bytes val old_steps= !codec_compare_steps
  val _=if custom then(codec_compare_bytes:=(fn n=>old_bytes n);
    codec_compare_steps:=(fn()=>old_steps()))else()
  val _=V.test_layout_old_calls:=0 val _=V.test_layout_current_calls:=0
  val _=case budget of NONE=>()|SOME maximum=>let
    val Codec.Work{expansion,expansion_limit,...}= !work
  in work:=Codec.Work{index=ref 0,index_limit=maximum,
       expansion=expansion,expansion_limit=expansion_limit}end
  val fill=case room of NONE=>0|SOME amount=>V.scratch_limit-amount
  val _=V.reserve meter fill
  val events=ref([]:(string*IntInf.int)list) val position=ref 0
  val _=V.test_length_event:=(fn value=>
    (events:=value:: !events;position:= !position+1;
     if stop=SOME(!position)then raise Interrupt else()))
  fun action()=if old then V.test_old_check_layout meter data
    else V.test_current_check_layout meter data
  fun metrics()=let val Codec.Work{index,expansion,...}= !work
    in(!scratch,!peak,!index,!expansion)end
  val first=Exn.capture action()
  val trace=rev(!events) val first_metrics=metrics()
  val calls=if old then !V.test_layout_old_calls
    else !V.test_layout_current_calls
  val _=events:=[]
  val _=V.test_length_event:=(fn value=>events:=value:: !events)
  val retry=case first of Exn.Exn error=>if Exn.is_interrupt error then
    SOME(result(Exn.capture action()))else NONE|_=>NONE
  val retry_trace=rev(!events) val final_metrics=metrics()
  val _=V.test_length_event:=event_hook
  val _=codec_compare_bytes:=old_bytes val _=codec_compare_steps:=old_steps
  val unchanged=before_context=Context.snapshot_key(Context.snapshot())
    andalso serial=Context.mutation_serial()
in(result first,trace,first_metrics,calls,retry,retry_trace,final_metrics,
   unchanged)end)()
fun pair data stop budget room custom=
  run true data stop budget room custom=run false data stop budget room custom
fun cross_schema compatibility : V.arena=let
  val {atoms,types,terms,goals,bindings,...}=arena()
  fun document d={descriptor=d,subject=V.Saved 0,
    raw=V.OwnedRefs(vec[5]),features=vec[1]}
  fun row d={document=d,premises=vec[0],origins=vec[4],
    representative=4,bytes=16,incidences=0}
in {atoms=atoms,types=types,terms=terms,goals=goals,bindings=bindings,
    descriptors=vec[{compatibility=1,schema=2,witness=SOME 4},
      {compatibility=compatibility,schema=4,witness=NONE}],
    documents=vec[document 0,document 1],rows=vec[row 0,row 1]}end
fun shared()=let
  val data=arena()
  val(answer,_,(scratch,_,_,_),calls,_,_,_,unchanged)=
    run false data NONE NONE NONE false
(* Six closed exact indexes leave their charged96-byte registration cells
   in the meter's eviction list; payloads, height arrays and flags refund. *)
in answer="ok" andalso scratch=6*96 andalso unchanged andalso calls>13
  andalso pair data NONE NONE NONE false
  andalso pair data NONE NONE NONE true andalso
  pair(cross_schema 1)NONE NONE NONE false andalso
  (case run false(cross_schema 1)NONE NONE NONE false of
    (answer,_,_,_,_,_,_,_)=>answer="ok")end
fun malformed()=let
  val data=arena()
  val reasons=["fail:v2 unused table value","fail:v2 duplicate table value",
    "fail:v2 duplicate table value","fail:v2 duplicate table value",
    "fail:v2 duplicate table value","fail:v2 duplicate table value",
    "fail:v2 duplicate document","fail:v2 binding descriptor",
    "fail:v2 binding descriptor","fail:v2 binding context",
    "fail:v2 table order"]
  fun one(i,wanted)=let
    val bad=modify data i
    val(answer,_,_,_,_,_,_,unchanged)=run false bad NONE NONE NONE false
  in answer=wanted andalso unchanged andalso pair bad NONE NONE NONE false end
  val changed=cross_schema 2
  val(answer,_,_,_,_,_,_,_)=run false changed NONE NONE NONE false
in List.all one(ListPair.zip(List.tabulate(length reasons,I),reasons))
  andalso answer="fail:v2 binding context"
  andalso pair changed NONE NONE NONE false end
fun bounds()=let
  val data=arena()
  val(_,_,(_,_,spent,_),_,_,_,_,_)=run false data NONE NONE NONE false
  fun edge n wanted=let
    val data=deep n
    val(answer,_,_,_,_,_,_,_)=run false data NONE NONE NONE false
  in answer=wanted andalso pair data NONE NONE NONE false end
in pair empty_arena NONE NONE NONE false andalso
  List.all(fn remaining=>pair data NONE(SOME remaining)NONE false)
    [0,spent-1,spent]
  andalso List.all(fn room=>pair data NONE NONE(SOME room)false)
    [0,31,32,64,128,1024]
  andalso edge 4095 "ok" andalso edge 4096 "resource:recipe depth" end
fun interrupts()=let
  val data=arena()
  val(_,events,_,_,_,_,_,_)=run false data NONE NONE NONE false
  val positions=List.mapPartial(fn(i,(name,_))=>
    if name="step" orelse name="reserve" then SOME(i+1)else NONE)
    (ListPair.zip(List.tabulate(length events,I),events))
  val cuts=Lib.mk_set[hd positions,List.nth(positions,length positions div 2),
    List.last positions]
  fun one cut=let
    val(answer,_,_,_,retry,_,_,unchanged)=
      run false data(SOME cut)NONE NONE false
  in String.isSubstring "Interrupt" answer andalso unchanged andalso
    retry=SOME "ok" andalso pair data(SOME cut)NONE NONE false end
in List.all one cuts end
fun public ctx theorem=let
  val observation=case human ctx{subject=Anonymous,theorem=theorem,
    features=["f"],dependencies=SOME["p","alias"],original_count=2,
    definition=false,provenance="layout visits"}of
      Verified value=>value|_=>raise Fail "layout observation"
  val source= #state(add{epoch=0,observation=observation}(empty ctx))
  val wire=encode_snapshot(SOME(hhAuthority.fixture "first"))source
  val old= !V.test_layout_use_old
  val probe= !test_v2_probe
  fun one original=let
    val _=V.test_layout_use_old:=original
    val events=ref([]:string list)
    val _=test_v2_probe:=(fn name=>events:=name:: !events)
    val loaded=decode_snapshot{context=ctx,
      authority=SOME(hhAuthority.fixture "second")}wire
  in(encode_retained loaded,usage(snapshot_projection loaded),rev(!events))end
  val actual=one false val expected=one true
  val _=V.test_layout_use_old:=old val _=test_v2_probe:=probe
in actual=expected end
end
fun test_layout_visits_shared()=LayoutVisitFixture.shared()
fun test_layout_visits_malformed()=LayoutVisitFixture.malformed()
fun test_layout_visits_bounds()=LayoutVisitFixture.bounds()
fun test_layout_visits_interrupts()=LayoutVisitFixture.interrupts()
fun test_layout_visits_public ctx theorem=LayoutVisitFixture.public ctx theorem

structure OwnedStepFixture = struct
open Codec
fun sample ctx theorem=let
  val features=List.tabulate(48,fn i=>"owned-step-"^Int.toString i)
  val observation=case human ctx{subject=Anonymous,theorem=theorem,
    features=features,dependencies=SOME["p","alias"],original_count=2,
    definition=false,provenance="owned step"}of Verified value=>value
      | _=>raise Fail "owned step observation"
  val state= #state(add{epoch=0,observation=observation}(empty ctx))
in(observation,encode_snapshot(SOME(hhAuthority.fixture "first"))state)end
fun normalized(Exn.Res stored)=let val state=snapshot_projection stored
  in("ok",SOME(encode_retained stored,usage state,premise_counts state,
       document_counts state,observation_entries state))end
  | normalized(Exn.Exn Interrupt)=("interrupt",NONE)
  | normalized(Exn.Exn(CodecFailure(Resource message)))=
      ("resource:"^message,NONE)
  | normalized(Exn.Exn(CodecFailure(Malformed message)))=
      ("malformed:"^message,NONE)
  | normalized(Exn.Exn error)=(General.exnMessage error,NONE)
fun run legacy mode stop budget ctx wire=
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val saved=(!test_owned_step_old,!test_active_enabled,
        !test_disable_count_batches,!test_batch_trace,!test_batch_step_probe,
        !test_batch_make_probe,!restore_limit,!test_active_balanced)
      val live= !test_active_numeric_live
      val _=test_owned_step_old:=legacy val _=test_active_enabled:=true
      val _=test_disable_count_batches:=false
      val _=test_active_balanced:=true val _=restore_limit:=budget
      val trace=ref[] val hooks=ref([]:(int*int)list)
      val ticks=ref 0 val fuel=ref(NONE:int ref option)
      val _=test_batch_trace:=SOME trace
      val _=test_owned_step_df:=0 val _=test_owned_step_counts:=0
      val _=test_batch_admitted:=0
      val _=test_batch_step_probe:=if stop<0 then test_batch_step_noop else
        (fn()=>(ticks:= !ticks+1;if !ticks=stop then raise Interrupt else()))
      val _=test_batch_make_probe:=(fn()=>let
        val _=fuel:= !shared_restore
        val owned= !codec_restore_step
        fun second n=(hooks:=(2,n):: !hooks;
          if mode=2 andalso length(!hooks)=3 then raise Fail "custom step"
          else owned n)
        fun first n=(hooks:=(1,n):: !hooks;codec_restore_step:=second;owned n)
      in if mode=1 orelse mode=2 then codec_restore_step:=first
         else if mode=3 then let val fired=ref false
           in test_batch_step_probe:=(fn()=>if !fired then () else
             (fired:=true;codec_restore_step:=second))end
         else if mode=4 then Thread.interrupt(Thread.self())else()end)
      val answer=Exn.capture(fn()=>Thread_Attributes.with_attributes original
        (fn _=> #1(test_checked_identity_mode true NONE(fn()=>
          decode_snapshot{context=ctx,
            authority=SOME(hhAuthority.fixture "second")}wire))))()
      val final_fuel=case !fuel of NONE=> ~1|SOME value=> !value
      val df= !test_owned_step_df val counts= !test_owned_step_counts
      val admitted= !test_batch_admitted
      val clean= !test_active_numeric_live=live andalso !test_active_balanced
      val(old,active,disabled,oldtrace,probe,maker,limit,balanced)=saved
      val _=test_owned_step_old:=old val _=test_active_enabled:=active
      val _=test_disable_count_batches:=disabled
      val _=test_batch_trace:=oldtrace val _=test_batch_step_probe:=probe
      val _=test_batch_make_probe:=maker val _=restore_limit:=limit
      val _=test_active_balanced:=balanced
    in(normalized answer,rev(!trace),rev(!hooks),final_fuel,
       df,counts,admitted,clean)end)
fun same((value,trace,hooks,fuel,_,_,_,clean),
         (other,oldtrace,oldhooks,oldfuel,_,_,_,oldclean))=
  value=other andalso trace=oldtrace andalso hooks=oldhooks andalso
  fuel=oldfuel andalso clean andalso oldclean
fun pair mode stop budget ctx wire=
  same(run false mode stop budget ctx wire,
       run true mode stop budget ctx wire)
fun default ctx theorem=let
  val(obs,wire)=sample ctx theorem
  val(actual,trace,_,fuel,df,counts,admitted,clean)=
    run false 0 ~1 1000000000 ctx wire
  val(_,_,_,_,old_df,old_counts,_,_)=run true 0 ~1 1000000000 ctx wire
in #1 actual="ok" andalso not(null trace)andalso fuel>0 andalso
  df=48 andalso counts=96 andalso admitted>0 andalso clean
  andalso old_df=0 andalso old_counts=0
  andalso pair 0 ~1 1000000000 ctx wire
  andalso CountBatchFixture.merge obs end
fun custom ctx theorem=let
  val(_,wire)=sample ctx theorem
  val(value,_,hooks,_,df,counts,admitted,clean)=
    run false 1 ~1 1000000000 ctx wire
  val failure=run false 2 ~1 1000000000 ctx wire
in #1 value="ok" andalso length hooks>3 andalso hd hooks=(1,50)
  andalso List.all(fn(tag,_)=>tag=2)(tl hooks)
  andalso df=0 andalso counts=0 andalso admitted>0 andalso clean
  andalso pair 1 ~1 1000000000 ctx wire
  andalso #1(#1 failure)="malformed:custom step"
  andalso pair 2 ~1 1000000000 ctx wire end
fun limits ctx theorem=let
  val(_,wire)=sample ctx theorem
  val(_,trace,_,fuel,_,_,_,_)=run false 0 ~1 1000000000 ctx wire
  fun one budget=pair 0 ~1 budget ctx wire
  val exact=run false 0 ~1 fuel ctx wire
  val short=run false 0 ~1(fuel-1)ctx wire
in fuel=foldl op+ 0 trace andalso #1(#1 exact)="ok"
  andalso #1(#1 short)="resource:restore work"
  andalso List.all one[0,49,50,fuel-1,fuel] end
fun interrupts ctx theorem=let
  val(obs,wire)=sample ctx theorem
  val(_,trace,_,_,_,_,_,_)=run false 0 ~1 1000000000 ctx wire
  val cuts=Lib.mk_set[1,length trace div 2,length trace]
  fun one at=let
    val(value,_,_,_,df,counts,_,clean)=run false 0 at 1000000000 ctx wire
  in #1 value="interrupt" andalso clean andalso df=0 andalso counts=0
    andalso pair 0 at 1000000000 ctx wire end
  fun queued legacy=let
    val completed=ref false
    val answer=Exn.capture(fn()=>Thread_Attributes.with_attributes
      Thread_Attributes.no_interrupts(fn _=>let
        val(value,_,_,_,df,counts,_,clean)=
          run legacy 4 ~1 1000000000 ctx wire
        val _=completed:=(#1 value="ok" andalso clean andalso
          (legacy orelse(df=48 andalso counts=96)))
      in Thread_Attributes.expose_interrupt()end))()
  in !completed andalso(case answer of Exn.Exn Interrupt=>true|_=>false)end
in List.all one cuts andalso queued false andalso queued true
  andalso CountBatchFixture.faults obs end
fun probe ctx theorem=let
  val(_,wire)=sample ctx theorem
  val(value,_,hooks,_,df,counts,admitted,clean)=
    run false 3 ~1 1000000000 ctx wire
in #1 value="ok" andalso not(null hooks)andalso
  df=0 andalso counts=0 andalso admitted>0 andalso clean
  andalso pair 3 ~1 1000000000 ctx wire end
end
fun test_owned_step_default ctx theorem=OwnedStepFixture.default ctx theorem
fun test_owned_step_custom ctx theorem=OwnedStepFixture.custom ctx theorem
fun test_owned_step_limits ctx theorem=OwnedStepFixture.limits ctx theorem
fun test_owned_step_interrupts ctx theorem=
  OwnedStepFixture.interrupts ctx theorem
fun test_owned_step_probe ctx theorem=OwnedStepFixture.probe ctx theorem

structure FeatureHashSetFixture = struct
fun old values=unique Int.compare values
fun values()=let
  val edges=List.mapPartial I [Int.minInt,SOME ~1,SOME 0,SOME 1,Int.maxInt]
  val cases=[[],[0],[1,0],[1,1],[2,~1,2,0,~1],edges,rev edges,
    List.tabulate(512,fn i=>i),List.tabulate(512,fn i=>511-i),
    List.tabulate(512,fn i=>(i*37)mod 19-9)]
  val generated=List.tabulate(64,fn n=>List.tabulate(n*8,
    fn i=>(i*97+n*13)mod(n+1)-n))
in List.all(fn input=>unique_feature_hashes input=old input)
     (cases@generated) end
fun result(Exn.Res n)="value:"^Int.toString n
  | result(Exn.Exn Interrupt)="interrupt"
  | result(Exn.Exn(CodecFailure(Malformed s)))="malformed:"^s
  | result(Exn.Exn e)=General.exnMessage e
fun with_old flag action=let
  val saved= !test_hash_set_old
  val _=test_hash_set_old:=flag
  val answer=Exn.capture action()
  val _=test_hash_set_old:=saved
in Exn.release answer end
fun legacy flag mode=with_old flag(fn()=>let
  val events=ref([]:string list)
  val fields=["a","b","c"]
  val key=sequence "document" ["c","s",
    sequence "anonymous" ["goal"],sequence "features" fields]
  fun hash span=let val name=Codec.span_text span
    val _=events:=name:: !events
    val _=if name="b" andalso mode=2 then raise Interrupt else ()
    val _=if name="b" andalso mode=3 then raise Fail "hash failure" else ()
  in if name="b" then ~1 else 2 end
  fun goal _ _ _=events:="goal":: !events
  val expected=if mode=1 then [~1,3] else [~1,2]
  val answer=Exn.capture(fn()=>codec_guard 1000000(fn()=>
    Codec.document_with_hash hash goal true key "c" "s" NONE expected)())()
in(result answer,rev(!events))end)
fun callbacks()=List.all(fn mode=>legacy true mode=legacy false mode)
    [0,1,2,3] andalso
  #2(legacy false 0)=["a","b","c","goal"] andalso
  #2(legacy false 1)=["a","b","c"] andalso
  legacy false 2=("interrupt",["a","b"]) andalso
  #2(legacy false 3)=["a","b"]
fun fixture()=let
  val truth=DB.fetch "bool" "TRUTH"
  val premise=arithmeticTheory.ADD1
  val ctx=context{environment=Context.snapshot(),compatibility="hash sets",
    schema="hash set features",facts=[("p",premise)]}
  val collision=String.implode(map Char.chr
    (if hash_modulo=1002487 then [14,129,194]
     else [2,103,239,128,99,20,144]))
  val fs=["",collision,"ordinary"]
  val _=if hash_string ""=hash_string collision andalso
      hash_string "ordinary">1 then () else raise Fail "hash collision"
  val observation=case human ctx{subject=Anonymous,theorem=truth,
      features=fs,dependencies=SOME["p"],original_count=1,
      definition=false,provenance="hash set fixture"} of
      Verified value=>value | _=>raise Fail "hash set input"
  val state= #state(add{epoch=0,observation=observation}(empty ctx))
in(ctx,state)end
fun summary stored=let val state=snapshot_projection stored
in(encode_retained stored,usage state,premise_counts state,
  document_counts state,observation_entries state)end
fun public flag=with_old flag(fn()=>let
  val _=Array.modify(fn _=>0)test_hash_set_calls
  val(ctx,state)=fixture()
  val authority=SOME(hhAuthority.fixture "first")
  val wire1=test_encode_snapshot_v1 authority state
  val wire2=encode_snapshot authority state
  fun load wire=decode_snapshot{context=ctx,
    authority=SOME(hhAuthority.fixture "second")}wire
  val first=summary(load wire1)
  val second=summary(#1(test_checked_identity_mode true NONE
    (fn()=>load wire2)))
  val sites=List.tabulate(3,fn i=>Array.sub(test_hash_set_calls,i))
in((wire1,wire2,first,second),List.all(fn n=>n>0)sites)end)
fun public_cases()=let val(a,used)=public false
  val(b,old_used)=public true
in a=b andalso used andalso old_used end
fun replace text at value=String.substring(text,0,at)^value^
  String.extract(text,at+size value,NONE)
fun seal text=let val prefix=String.substring(text,0,size text-8)
in prefix^Codec.checksum prefix end
fun u32 wire at=foldl(fn(i,n)=>n*256+Char.ord(String.sub(wire,at+i)))
  0 [0,1,2,3]
fun malformed flag=with_old flag(fn()=>let
  val(ctx,state)=fixture()
  val wire=encode_snapshot(SOME(hhAuthority.fixture "first"))state
  val inner=String.substring(wire,24,u32 wire 20)
  val arena=Codec.V2Syntax.parse(Codec.V2Syntax.new_meter())
    {owner=inner,start=0,len=size inner}
  val {raw,features,...}=Vector.sub(#documents arena,0)
  val _=if Vector.sub(features,0)=0 then () else raise Fail "zero hash"
  val(start,count)=case raw of Codec.V2Syntax.WireRefs{start,count,...}=>
      (start,count) | _=>raise Fail "wire refs"
  val numeric=start+4*count+8
  val _=if String.sub(inner,numeric)= #"0" then () else
    raise Fail "numeric payload"
  val bad=seal(replace wire 24(seal(replace inner numeric "1")))
  val answer=Exn.capture(fn()=>ignore(decode_snapshot{context=ctx,
    authority=SOME(hhAuthority.fixture "second")}bad))()
in case answer of Exn.Exn(CodecFailure(Malformed reason))=>
     if String.isSubstring "feature hashes" reason then reason
     else raise Fail reason
   | _=>raise Fail "expected malformed feature hashes" end)
fun malformed_cases()=malformed true=malformed false
end
fun test_feature_hash_set_values()=FeatureHashSetFixture.values()
fun test_feature_hash_set_callbacks()=FeatureHashSetFixture.callbacks()
fun test_feature_hash_set_public()=FeatureHashSetFixture.public_cases()
fun test_feature_hash_set_malformed()=FeatureHashSetFixture.malformed_cases()

structure ParsedTermPackFixture = struct
structure V=Codec.V2Syntax
fun word n=String.implode(List.tabulate(4,fn i=>Char.chr
  (IntInf.toInt((n div IntInf.pow(256,3-i)) mod 256))))
fun words ns=String.concat(map(word o IntInf.fromInt)ns)
fun text s=word(IntInf.fromInt(size s))^s
fun wire atoms types terms=let
  val body=word(IntInf.fromInt atoms)^String.concat(List.tabulate(atoms,
      fn i=>text("a"^StringCvt.padLeft #"0" 3(Int.toString i))))^
    words[0,types]^String.concat(List.tabulate(types,fn _=>words[0,0]))^
    word(IntInf.fromInt(length terms))^String.concat terms^words[0,0,0,0]
  val raw="HHDLTA02"^word(IntInf.fromInt(size body))^body
in raw^Codec.checksum raw end
fun sample n=wire n n
  [words[0,n-1,n-1],words[1]^word 4294967295^words[n-1],
   words[2,n-1,n-1,n-1],words[3,2,0],words[4,n-1,1]]
fun with_mode old bits action=let
  val saved=(!V.test_pack_old,!V.test_pack_bits,!V.test_pack_tick)
  val _=V.test_pack_old:=old val _=V.test_pack_bits:=bits
  val _=V.test_pack_tick:=(fn()=>())
  val answer=Exn.capture action()
  val(a,b,c)=saved
  val _=V.test_pack_old:=a val _=V.test_pack_bits:=b
  val _=V.test_pack_tick:=c
in Exn.release answer end
fun parsed old bits raw=with_mode old bits(fn()=>let
  val meter=V.new_meter()
  val arena=V.parse meter{owner=raw,start=0,len=size raw}
in(arena,meter)end)
fun all_terms (arena:V.arena)=Vector.tabulate(V.table_length(#terms arena),
  fn i=>V.table_sub(#terms arena,i))
fun work(V.Meter{work,...})=let val Codec.Work{index,...}= !work in index end
fun values()=let
  fun one n=let val raw=sample n
    val(a,m)=parsed false Word.wordSize raw
    val(b,old)=parsed true Word.wordSize raw
    val(c,wide)=parsed false 31 raw
    val initial= !(work m) val old_initial= !(work old)
    val wide_initial= !(work wide)
    val V.Meter{scratch,peak,...}=m
    val V.Meter{scratch=os,peak=opk,...}=old
    val V.Meter{scratch=ws,peak=wpk,...}=wide
  in initial=old_initial andalso initial=wide_initial andalso
    !scratch= !os andalso !scratch= !ws andalso !peak= !opk andalso
    !peak= !wpk andalso all_terms a=all_terms b andalso
    all_terms a=all_terms c andalso
    (case V.table_sub(#terms a,1)of V.Bound(4294967295,t)=>t=n-1|_=>false)
  end
  fun terms n=let
    val raw=wire 1 1(List.tabulate(n,fn i=>if i=0 then words[0,0,0]
      else if i mod 2=0 then words[4,0,i-1]else words[3,i-1,0]))
    val(a,_)=parsed false Word.wordSize raw
    val(b,_)=parsed true Word.wordSize raw
    val(c,_)=parsed false 31 raw
  in all_terms a=all_terms b andalso all_terms a=all_terms c end
  val empty=wire 0 0[]
  val(a,_)=parsed false Word.wordSize empty
  val(b,_)=parsed true Word.wordSize empty
  fun boundary bits expected=with_mode false bits(fn()=>
    (ignore(V.parse(V.new_meter())
      {owner=sample 2,start=0,len=size(sample 2)});
     !V.test_pack_adopted=expected))
in List.all one[1,2,3,4,7,8,9,15,16,17,31,32,33] andalso
  List.all terms[1,2,3,4,5,7,8,9,15,16,17,31,32,33,34,512] andalso
  all_terms a=all_terms b andalso V.table_length(#terms a)=0 andalso
  boundary 35 false andalso boundary 36 (Word.wordSize>=36)
end
fun outcome(Exn.Res t)=SOME t
  | outcome(Exn.Exn _)=NONE
fun result_kind(Exn.Res _)="ok"
  | result_kind(Exn.Exn Interrupt)="interrupt"
  | result_kind(Exn.Exn(CodecFailure(Resource s)))="resource:"^s
  | result_kind(Exn.Exn(Fail s))="fail:"^s
  | result_kind(Exn.Exn e)=General.exnMessage e
fun hooks_one old bits i stop fail=let
  val(a,_)=parsed old bits(sample 3)
  val saved=(!codec_compare_bytes,!codec_compare_steps)
  val trace=ref([]:int list)
  fun second()=(trace:=2:: !trace;
    if length(!trace)=stop then
      (if fail then raise Fail "observer"else raise Interrupt)else())
  fun first()=(trace:=1:: !trace;codec_compare_steps:=second;
    if stop=1 then(if fail then raise Fail "observer"else raise Interrupt)
    else())
  val _=codec_compare_bytes:=(fn _=>())
  val _=codec_compare_steps:=first
  val answer=Exn.capture(fn()=>V.table_cursor_sub(#terms a,i))()
  val _=codec_compare_bytes:= #1 saved val _=codec_compare_steps:= #2 saved
in(result_kind answer,outcome answer,rev(!trace))end
fun hooks()=let
  fun same i stop fail=hooks_one false Word.wordSize i stop fail=
    hooks_one true Word.wordSize i stop fail andalso
    hooks_one false 31 i stop fail=hooks_one true Word.wordSize i stop fail
  val raw=sample 3
  (* Parse under standard hooks, then install a custom observer afterwards. *)
  val(a,_)=parsed false Word.wordSize raw
  fun zero i=let val saved= !codec_compare_steps val count=ref 0
    val _=codec_compare_steps:=(fn()=>count:= !count+1)
    val answer=Exn.capture(fn()=>V.table_cursor_sub(#terms a,i))()
    val _=codec_compare_steps:=saved
  in !count=0 andalso result_kind answer<>"ok" end
in List.all(fn i=>List.all(fn stop=>same i stop false andalso
    same i stop true)[0,1,2,3,4])[0,1,2,3,4] andalso
  zero ~1 andalso zero 5 andalso
  #3(hooks_one false Word.wordSize 2 0 false)=[1,2,2,2]
end
fun work_cases()=let
  fun one old bits=let val(a,m)=parsed old bits(sample 3)
    val start_work= !(work m)
    val _=Vector.app(fn i=>ignore(V.table_sub(#terms a,i)))
      (Vector.fromList[0,1,2,3,4])
  in !(work m)-start_work end
  fun cursor old bits=codec_guard 1000000(fn()=>let
    val(a,_)=parsed old bits(sample 3)
    val used=case !Codec.comparison_budget of SOME n=>n
      |NONE=>raise Fail "comparison budget"
    val start_work= !used
    val _=Vector.app(fn i=>ignore(V.table_cursor_sub(#terms a,i)))
      (Vector.fromList[0,1,2,3,4])
  in !used-start_work end)()
  fun limited i=let val(a,m)=parsed false Word.wordSize(sample 3)
    val V.Meter{work=slot,...}=m
    val Codec.Work{expansion,expansion_limit,...}= !slot
    val _=slot:=Codec.Work{index=ref 0,index_limit=1,
      expansion=expansion,expansion_limit=expansion_limit}
    val first=Exn.capture(fn()=>V.table_sub(#terms a,i))()
    val second=Exn.capture(fn()=>V.table_sub(#terms a,i))()
  in result_kind first="ok" andalso
    result_kind second="resource:index work" end
in one false Word.wordSize=5 andalso one true Word.wordSize=16 andalso
  one false 31=16 andalso cursor false Word.wordSize=5 andalso
  cursor true Word.wordSize=16 andalso cursor false 31=16 andalso
  List.all limited[0,1,2,3,4]
end
fun parse_result old raw stop budget=with_mode old Word.wordSize(fn()=>let
  val meter as V.Meter{work=slot,...}=V.new_meter()
  val Codec.Work{expansion,expansion_limit,...}= !slot
  val _=slot:=Codec.Work{index=ref 0,index_limit=budget,
    expansion=expansion,expansion_limit=expansion_limit}
  val ticks=ref 0
  val _=V.test_pack_tick:=(fn()=>(ticks:= !ticks+1;
    if !ticks=stop then raise Interrupt else()))
  val result=Exn.capture(fn()=>ignore(V.parse meter
    {owner=raw,start=0,len=size raw}))()
in(result_kind result,!(work meter),!ticks)end)
fun errors()=let
  val cases=[sample 3,wire 0 0[],wire 1 1[words[5]],
    wire 1 1[words[0,1,0]],wire 1 1[words[0,0,1]],
    wire 1 1[words[1,0,1]],wire 1 1[words[2,0,1,0]],
    wire 1 1[words[3,0,0]],wire 1 1[words[4,0,0]],
    wire 0 0[words[1,0,0]],wire 1 1[words[2,0,0]]]
  fun same raw stop budget=parse_result false raw stop budget=
    parse_result true raw stop budget
in List.all(fn raw=>List.all(fn stop=>same raw stop 1000000)
    [0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,20,25,30,40,50]
    andalso List.all(fn budget=>same raw 0 budget)
      [0,1,2,3,4,5,6,7,8,9,10,15,20,30,40,50,60,100])cases
end
fun public()=let
  fun once old bits=with_mode old bits(fn()=>
    (FeatureHashSetFixture.public false,
     FeatureHashSetFixture.malformed false))
  val current=once false Word.wordSize
in current=once true Word.wordSize andalso current=once false 31 end
end
fun test_parsed_term_values()=ParsedTermPackFixture.values()
fun test_parsed_term_hooks()=ParsedTermPackFixture.hooks()
fun test_parsed_term_work()=ParsedTermPackFixture.work_cases()
fun test_parsed_term_errors()=ParsedTermPackFixture.errors()
fun test_parsed_term_public()=ParsedTermPackFixture.public()

end
