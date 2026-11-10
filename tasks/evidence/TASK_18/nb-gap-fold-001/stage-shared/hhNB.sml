structure hhNB :> hhNB =
struct
open HolKernel aiLib

val ERR = mk_HOL_ERR "hhNB"
(* Shards consume only frozen numeric arrays, never ambient HOL context. *)
fun parallel n f xs =
  Thread_Attributes.uninterruptible (fn _ => fn () =>
    smlParallel.parmap_exact n f xs) ()
type document = {identity : string, features : int list}
type candidate =
  {name : string, identity : string, document : string, pure : bool}
type observation =
  {document : string, premises : string list, effective : string list,
   active : bool}
(* One proof frontend over opaque external identities. The ordinary path
   retains text comparison/lazy resolvers; the checked adapter supplies IDs. *)
type 'id attachment_document = {identity:'id,features:int list}
type 'id attachment_observation =
  {document:'id,premises:'id list,effective:'id list,active:bool}
type indexed_document = {identity:int,features:int list}
type indexed_candidate =
  {name:string,identity:int,document:int,pure:bool}
type indexed_observation =
  {document:int,premises:int list,effective:int list,active:bool}
type identity_resolver =
  {facts:int,documents:int,fact:string -> int option,
   document:string -> int option}
type counts = {total : int, frequencies : (int * int) list}
type counts_row =
  {total : int, frequencies : ((int * int) -> unit) -> unit}
type score_parts =
  {prior : real, positive : real, absent : real, negative : real,
   total : real}
type frequencies = (int, int) Redblackmap.dict
(* Parallel integer vectors avoid a retained pair object at every cell.
   The public diagnostics still expose ascending integer keys. *)
type cells = {keys : int vector, counts : int vector}
datatype count_source =
    ListCounts of (int * int) list
  | FoldCounts of (((int * int) -> unit) -> unit)
datatype supplied_counts =
    ListRows of (int * counts) list
  | FoldRows of (int * counts_row) list
type row = {total : int, frequencies : cells}
type document_table =
  {indices : (int, int) Redblackmap.dict, features : int vector vector}
type compiled =
  {row : row, positive : RealVector.vector, negative : RealVector.vector,
   prior : real}
type proof_key = int * int list
(* Captured structural identities are often physically shared. This is only
   an equality fast path; different objects still compare their exact text. *)
fun text_compare (s : string, t : string) =
  if PolyML.pointerEq (s, t) then EQUAL else
    case Int.compare (size s, size t) of EQUAL => String.compare (s, t)
      | order => order
fun proof_compare ((d, ps), (e, qs)) =
  case Int.compare (d, e) of
      EQUAL => list_compare Int.compare (ps, qs)
    | order => order

type feature_index =
  {keys : int vector, frozen_index : (int * int) list vector}

(* Resolver-free numeric output for the trusted FILE preparation worker.
   The ordinary indexed compiler binds the original resolver immediately. *)
type numeric_tables =
  {candidates : indexed_candidate vector, admitted_pool : string list,
   admitted_indices : int list,
   names : (string, int) Redblackmap.dict,
   identities : (int, int) Redblackmap.dict,
   documents : document_table,
   proofs : (proof_key, unit) Redblackmap.dict,
   df : frequencies, population : int, rows : compiled vector,
   classes : compiled vector, row_classes : int vector,
   feature_index : feature_index, df_counts : int vector,
   log_df : RealVector.vector}
datatype numeric_core = NumericCore of
  {fact_bound:int,document_bound:int,tables:numeric_tables}
datatype baseline = Baseline of
  {candidates : indexed_candidate vector, admitted_pool : string list,
   resolver : identity_resolver,
   admitted_indices : int list,
   names : (string, int) Redblackmap.dict,
   identities : (int, int) Redblackmap.dict,
   documents : document_table,
   proofs : (proof_key, unit) Redblackmap.dict,
   df : frequencies, population : int, rows : compiled vector,
   classes : compiled vector, row_classes : int vector,
   feature_index : feature_index, df_counts : int vector,
   log_df : RealVector.vector}
datatype model = Model of
  {baseline : baseline, df : frequencies, population : int,
   rows : compiled vector, classes : compiled vector,
   row_classes : int vector, weighted_negative : RealVector.vector vector,
   negative_prefix : RealVector.vector vector,
   prefix_modes : IEEEReal.rounding_mode option vector}

fun bump amount key table =
  let val n = amount + (case Redblackmap.peek (table, key) of
          NONE => 0 | SOME n => n)
  in if n < 0 then raise ERR "bump" "negative sparse count"
     else if n = 0 then
       if dmem key table then #1 (Redblackmap.remove (table, key)) else table
     else dadd key n table end
fun ordered_set compare xs =
  let fun ordered [] = true
        | ordered [_] = true
        | ordered (x :: (rest as y :: _)) =
            compare (x, y) = LESS andalso ordered rest
  in if ordered xs then xs else mk_fast_set compare xs end
fun features fs = ordered_set Int.compare fs
(* Tabulate in list order without allocating a second, mapped list spine. *)
fun list_vector f xs =
  let val pending = ref xs
  in Vector.tabulate (length xs, fn _ =>
       case !pending of
           x :: rest => (pending := rest; f x)
         | [] => raise ERR "list_vector" "exhausted input") end
(* In-place max-heapsort of [0, n); the unused suffix is untouched.
   Guaranteed O(n log n), constant scratch, no per-element allocation.
   Sifting moves a hole down the heap; all loops are tail-recursive. *)
fun sort_prefix (a : int array) n =
  let
    fun sift stop root value =
      if root >= stop div 2 then Array.update (a, root, value) else
      let
        val left = 2 * root + 1
        val right = left + 1
        val child = if right < stop andalso
          Array.sub (a, right) > Array.sub (a, left) then right else left
        val next = Array.sub (a, child)
      in if value >= next then Array.update (a, root, value)
         else (Array.update (a, root, next); sift stop child value)
      end
    fun build root = if root < 0 then () else
      (sift n root (Array.sub (a, root)); build (root - 1))
    fun extract stop = if stop <= 0 then () else
      let val value = Array.sub (a, stop) in
        Array.update (a, stop, Array.sub (a, 0));
        sift stop 0 value;
        extract (stop - 1)
      end
  in build (n div 2 - 1); extract (n - 1) end

(* Compare canonical lists without copying retained document vectors. *)
fun vector_list_equal (v : int vector) xs =
  let
    val size = Vector.length v
    fun equal i [] = i = size
      | equal i (x :: rest) =
          i < size andalso Vector.sub (v, i) = x andalso equal (i + 1) rest
  in equal 0 xs end
fun weight population frequency =
  Math.ln (Real.fromInt population) - Math.ln (Real.fromInt frequency)
fun idf df population f =
  case Redblackmap.peek (df, f) of
      NONE => raise ERR "idf" "count feature has no document frequency"
    | SOME n => weight population n
fun logs total frequency =
  (Math.ln (5.0 * Real.fromInt frequency / Real.fromInt total),
   Math.ln (1.0 - Real.fromInt (frequency - 1) / Real.fromInt total))
(* Private, resizing integer buckets. Mutable buckets/counters never escape
   into a baseline or model. Only the int-valued feature index is frozen;
   DF ingestion counters remain private to their construction phase. *)
fun integer_builder () =
  let
    val buckets = ref (Array.array (256, []))
    val size = ref 0
    fun index n f = Word.toInt
      (Word.andb (Word.fromInt f, Word.fromInt (n - 1)))
    fun find f =
      let fun seek [] = NONE
            | seek ((g, x) :: rest) = if f = g then SOME x else seek rest
          val a = !buckets
      in seek (Array.sub (a, index (Array.length a) f)) end
    fun insert (f, x) =
      let
        val a = !buckets
        val i = index (Array.length a) f
        val _ = Array.update (a, i, (f, x) :: Array.sub (a, i))
        val _ = size := !size + 1
      in if !size <= 2 * Array.length a then () else
        let val b = Array.array (2 * Array.length a, [])
            fun move (f, x) =
              let val i = index (Array.length b) f
              in Array.update (b, i, (f, x) :: Array.sub (b, i)) end
        in Array.app (List.app move) a; buckets := b end
      end
    fun entries () = Array.foldr (op @) [] (!buckets)
    fun freeze () = Array.vector (!buckets)
  in {find = find, insert = insert, entries = entries,
      freeze = freeze} end

(* Total, read-only incidence lookup: capture only immutable int buckets
   and their power-of-two mask, never the builder or its mutable refs. *)
fun frozen_slot (buckets : (int * int) list vector) =
  let
    val mask = Word.fromInt (Vector.length buckets - 1)
    fun seek [] _ = raise ERR "compile" "unknown count/document feature"
      | seek ((g, i) :: rest) f = if f = g then i else seek rest f
  in fn f => seek (Vector.sub (buckets,
       Word.toInt (Word.andb (Word.fromInt f, mask)))) f end

(* Paired direct-mapped cache shared across rows within ONE shard.
   Both integer arguments must match; hits share the stored pair and reals.
   Collisions only cause recomputation. *)
fun log_builder () =
  let
    val totals = Array.array (8192, ~1)
    val counts = Array.array (8192, ~1)
    val values : (real * real) array = Array.array (8192, (0.0, 0.0))
  in fn total => fn frequency =>
    let val i = Word.toInt (Word.andb (0w8191,
          Word.xorb (Word.* (Word.fromInt total, 0w65599),
            Word.fromInt frequency)))
    in if Array.sub (totals, i) = total andalso
          Array.sub (counts, i) = frequency then Array.sub (values, i)
       else let val value = logs total frequency
            in Array.update (totals, i, total);
               Array.update (counts, i, frequency);
               Array.update (values, i, value); value end
    end
  end

fun feature_builder df =
  let
    val entries = dlist df
    val keys = list_vector #1 entries
    val table = integer_builder ()
    val _ = Vector.appi (fn (i, f) => #insert table (f, i)) keys
    val frozen_index = #freeze table ()
    val slot = frozen_slot frozen_index
  in {keys = keys, frozen_index = frozen_index, slot = slot} end

(* Bounded, synchronous calls only. Each contiguous range owns its scratch
   and counters; the feature index is read-only by this point.
   parmap_exact joins ALL started tasks, even after startup failure,
   before returning/releasing an exception.
   Do not change the session's parallelism flags or retain any workers. *)
fun row_shards_bounded limit n work =
  if n = 0 then [] else
  let
    val processors = case Thread.numPhysicalProcessors () of
        SOME n => n | NONE => Thread.numProcessors ()
    val count = Int.min (n, Int.min (limit, Int.max (1, processors)))
    val width = n div count
    val extra = n mod count
    val ranges = List.tabulate (count, fn i =>
      (i * width + Int.min (i, extra),
       width + (if i < extra then 1 else 0)))
  in parallel count work ranges end
(* Reserve one of eight execution slots for the waiting caller. *)
fun row_shards n work = row_shards_bounded 7 n work

(* Library row data is immutable and independent of document frequencies.
   Only new count rows need log compilation, never unchanged library rows. *)
fun compile_unweighted_rows_bounded limit (rows : row vector) =
  let
    fun shard (first, size) =
      let
        val expression = log_builder ()
        fun compile j =
          let
            val row as {total, frequencies = {keys, counts}} =
              Vector.sub (rows, first + j)
            val row_expression = expression total
            val size = Vector.length keys
            val positive = RealArray.array (size, 0.0)
            val negative = RealArray.array (size, 0.0)
            fun loop k = if k = size then () else
              let val (pos, neg) = row_expression (Vector.sub (counts, k))
              in RealArray.update (positive, k, pos);
                 RealArray.update (negative, k, neg);
                 loop (k + 1)
              end
            val _ = loop 0
          in {row = row, positive = RealArray.vector positive,
               negative = RealArray.vector negative,
               prior = 30.0 * Math.ln (Real.fromInt total)} end
      in Vector.tabulate (size, compile) end
  in Vector.concat (row_shards_bounded limit (Vector.length rows) shard) end
fun compile_unweighted_rows rows = compile_unweighted_rows_bounded 7 rows

(* An integer recipe is sufficient for exact equality of all coefficients.
   Hashes select private buckets only; every hit compares the complete total
   and ordered key/count vectors. Builders and their class-number refs never
   escape. Seed coefficients are immutable and DF-independent; projected
   negatives always belong to the newly built model's current DF. *)
fun recipe_equal ({total=t,frequencies={keys=ks,counts=ns}} : row,
                  {total=u,frequencies={keys=ls,counts=ms}} : row) =
  let
    val size=Vector.length ks
    fun loop i = i=size orelse
      (Vector.sub(ks,i)=Vector.sub(ls,i) andalso
       Vector.sub(ns,i)=Vector.sub(ms,i) andalso loop(i+1))
  in t=u andalso size=Vector.length ls andalso
     Vector.length ns=Vector.length ms andalso loop 0 end
fun recipe_hash ({total,frequencies={keys,counts}} : row) =
  let
    fun mix (n,w)=Word.xorb(Word.*(w,0w65599),Word.fromInt n)
    fun loop i w = if i=Vector.length keys then w else
      loop (i+1) (mix(Vector.sub(counts,i),mix(Vector.sub(keys,i),w)))
  in loop 0 (mix(Vector.length keys,Word.fromInt total)) end
fun partition_recipes hash (seed : compiled vector) (rows : row vector) =
  let
    val buckets=ref (Array.array(256,[] :
      (word * row * compiled option * int option ref) list))
    val count=ref 0
    val sources=ref ([] : (row * compiled option) list)
    val classes=ref 0
    fun position size w=Word.toInt(Word.andb(w,Word.fromInt(size-1)))
    fun insert entry =
      let
        val a= !buckets
        val (w,_,_,_)=entry
        val i=position (Array.length a) w
        val _=Array.update(a,i,entry::Array.sub(a,i))
        val _=count:= !count+1
      in if !count<=2*Array.length a then () else
        let
          val b=Array.array(2*Array.length a,[])
          fun move (entry as (w,_,_,_)) =
            let val i=position (Array.length b) w
            in Array.update(b,i,entry::Array.sub(b,i)) end
        in Array.app (List.app move) a; buckets:=b end
      end
    val _=Vector.app (fn compiled=>let val row= #row compiled
      in insert(hash row,row,SOME compiled,ref NONE) end) seed
    fun intern row =
      let
        val w=hash row
        fun seek []=NONE
          | seek ((v,old,compiled,index)::rest)=
              if w=v andalso recipe_equal(row,old)
              then SOME(compiled,index) else seek rest
        val (compiled,index)=case seek
            (Array.sub(!buckets,position (Array.length(!buckets)) w)) of
              SOME entry=>entry
            | NONE=>let val index=ref NONE
                in insert(w,row,NONE,index); (NONE,index) end
      in case !index of SOME i=>i | NONE=>
        let val i= !classes
        in classes:=i+1; index:=SOME i;
           sources:=(row,compiled):: !sources; i end
      end
    val indices=Vector.map intern rows
  in {indices=indices,sources=Vector.fromList(List.rev(!sources))} end
fun compile_recipes_bounded limit seed rows =
  let
    val {indices,sources}=partition_recipes recipe_hash seed rows
    val pending=Vector.foldr (fn ((row,old),rest)=>
      case old of NONE=>row::rest | SOME _=>rest) [] sources
    val fresh=compile_unweighted_rows_bounded limit (Vector.fromList pending)
    val next=ref 0
    val classes=Vector.map (fn (_,old)=>case old of SOME value=>value
      | NONE=>let val i= !next
          in next:=i+1; Vector.sub(fresh,i) end) sources
  in {rows=Vector.map (fn i=>Vector.sub(classes,i)) indices,
      classes=classes,row_classes=indices} end

(* State-specific IDF weights are applied once; row vectors remain immutable.
   Each query still adds these products in the legacy row-feature order. *)
(* Mode observation is optional numeric metadata. Unsupported observation
   disables the prefix shortcut; it never changes the caller's mode. *)
fun observed_rounding_mode () = SOME (IEEEReal.getRoundingMode ())
  handle Interrupt => raise Interrupt | _ => NONE

fun project_rows {keys, weights, slot, frozen_index}
      (rows : compiled vector) =
  let
    fun shard (first, count) = let
      val mode = observed_rounding_mode ()
    in Vector.tabulate (count, fn j =>
      let
        val {row = {frequencies = {keys, ...}, ...}, negative, ...} =
          Vector.sub (rows, first + j)
        val size = Vector.length keys
        val cells = RealVector.tabulate (size, fn k =>
          RealVector.sub (weights, slot (Vector.sub (keys, k))) *
          RealVector.sub (negative, k))
        (* A score starts its negative accumulator at 0.0. Before its first
           matched key, this is the exact original left fold, including
           signed zeros/nonfinite cells. No subtraction or reassociation. *)
        val sum = ref 0.0
        val prefix = RealVector.tabulate (size+1, fn k =>
          if k=0 then 0.0 else
            (sum := !sum+RealVector.sub(cells,k-1); !sum))
      in (cells,prefix,mode) end) end
    val projected = Vector.concat (row_shards (Vector.length rows) shard)
  in {weighted_negative=Vector.map #1 projected,
      negative_prefix=Vector.map #2 projected,
      prefix_modes=Vector.map #3 projected} end

fun projection_builder
      ({keys = base_keys, frozen_index = base_index} : feature_index)
      base_counts base_log_df df population =
  let
    (* Attach only adds positive new-document incidences: equal cardinality
       therefore means exactly the baseline vocabulary, in the same order. *)
    val reuse = Redblackmap.numItems df = Vector.length base_keys
    val {keys, slot, frozen_index} = if reuse then
        {keys = base_keys, frozen_index = base_index,
         slot = frozen_slot base_index}
      else feature_builder df
    val log_population = if Vector.length keys = 0 then 0.0 else
      Math.ln (Real.fromInt population)
    val pending = ref (dlist df)
    (* The new-feature fallback also reuses unchanged baseline logarithms.
       Both key vectors are ascending, so this merge needs no tree lookups. *)
    val base_next = ref 0
    fun base_position f =
      let fun seek i =
        if i = Vector.length base_keys then (base_next := i; ~1) else
        let val g = Vector.sub (base_keys, i) in
          if g < f then seek (i + 1)
          else (base_next := i; if g = f then i else ~1)
        end
      in seek (!base_next) end
    val weights = RealVector.tabulate (Vector.length keys, fn i =>
      case !pending of
          (f, n) :: rest =>
            let
              val _ = pending := rest
              val base_i = if reuse then i else base_position f
              val log_frequency =
                if base_i >= 0 andalso
                   n = Vector.sub (base_counts, base_i) then
                  RealVector.sub (base_log_df, base_i)
                else Math.ln (Real.fromInt n)
            in log_population - log_frequency end
        | [] => raise ERR "projection_builder" "exhausted input")
  in {keys = keys, weights = weights, slot = slot,
      frozen_index = frozen_index} end

fun cells_app visit ({keys, counts} : cells) =
  Vector.appi (fn (i, f) => visit (f, Vector.sub (counts, i))) keys
fun cells_foldl visit initial ({keys, counts} : cells) =
  Vector.foldli (fn (i, f, result) =>
    visit ((f, Vector.sub (counts, i)), result)) initial keys
fun list_cells key count xs : cells =
  {keys = list_vector key xs, counts = list_vector count xs}

fun frequency ({keys, counts} : cells) f =
  let fun search lo hi = if lo >= hi then NONE else
        let val mid = lo + (hi - lo) div 2
            val g = Vector.sub (keys, mid)
        in case Int.compare (f, g) of
            LESS => search lo mid | GREATER => search (mid + 1) hi
          | EQUAL => SOME (Vector.sub (counts, mid)) end
  in search 0 (Vector.length keys) end
(* Linear merge for the common canonical-count attachment. Keep a dense
   fallback for unordered fixture counts and proof-incidence corrections. *)
fun ordered_counts [] = true
  | ordered_counts [_] = true
  | ordered_counts ((f, _) :: (rest as (g, _) :: _)) =
      f < g andalso ordered_counts rest
fun merge_cells ({keys = old_keys, counts = old_counts} : cells) additions =
  let
    val size = Vector.length old_keys
    fun merge visit =
      let
        fun emit f n =
          if n < 0 then raise ERR "bump" "negative sparse count"
          else if n = 0 then () else visit f n
        fun loop i [] =
              if i = size then () else
                (emit (Vector.sub (old_keys, i)) (Vector.sub (old_counts, i));
                 loop (i + 1) [])
          | loop i (more as (g, m) :: rest) =
              if i = size then (emit g m; loop i rest) else
              let val f = Vector.sub (old_keys, i)
                  val n = Vector.sub (old_counts, i)
              in case Int.compare (f, g) of
                    LESS => (emit f n; loop (i + 1) more)
                  | GREATER => (emit g m; loop i rest)
                  | EQUAL => (emit f (n + m); loop (i + 1) rest)
              end
      in loop 0 additions end
    (* Count/validate first, then tabulate each vector directly using the
       same private sorted-merge cursor. No mutable cursor escapes. *)
    val length = ref 0
    val _ = merge (fn _ => fn _ => length := !length + 1)
    val position = ref 0
    val pending = ref additions
    fun next key_only =
      let
        fun emit f n =
          if n < 0 then raise ERR "bump" "negative sparse count"
          else if n = 0 then next key_only else if key_only then f else n
        val i = !position
      in case !pending of
          [] =>
            if i = size then raise ERR "merge_cells" "exhausted input"
            else (position := i + 1;
                  emit (Vector.sub (old_keys, i)) (Vector.sub (old_counts, i)))
        | (g, m) :: rest =>
            if i = size then (pending := rest; emit g m) else
            let val f = Vector.sub (old_keys, i)
                val n = Vector.sub (old_counts, i)
            in case Int.compare (f, g) of
                  LESS => (position := i + 1; emit f n)
                | GREATER => (pending := rest; emit g m)
                | EQUAL => (position := i + 1; pending := rest; emit f (n + m))
            end
      end
    val keys = Vector.tabulate (!length, fn _ => next true)
    val _ = (position := 0; pending := additions)
    val counts = Vector.tabulate (!length, fn _ => next false)
  in {keys = keys, counts = counts} end

(* Merge a canonical sparse fold DIRECTLY into its final numeric buffers.
   No separate delta vectors, slot lookup, sort or per-cell list. If a
   producer breaks ascending order, seed a private sparse fallback from the
   emitted prefix plus untouched old suffix and continue in visit order.
   Thus duplicates/zero/negative cells retain ordinary sequential semantics
   and the producer is invoked once, including on fallback/failure. *)
fun merge_fold_cells ({keys = old_keys, counts = old_counts} : cells)
      frequencies : cells =
  let
    val size = Vector.length old_keys
    val position = ref 0
    val used = ref 0
    val keys = ref (Array.array (Int.max (32, size), 0))
    val counts = ref (Array.array (Int.max (32, size), 0))
    val previous = ref NONE
    val fallback = ref NONE
    fun grow array =
      let val old = !array
          val fresh = Array.array (2 * Array.length old, 0)
      in Array.copy {src = old, dst = fresh, di = 0}; array := fresh end
    fun emit f n =
      if n < 0 then raise ERR "bump" "negative sparse count"
      else if n = 0 then () else
        (if !used = Array.length (!keys) then (grow keys; grow counts) else ();
         Array.update (!keys, !used, f);
         Array.update (!counts, !used, n); used := !used + 1)
    fun seed () =
      let
        fun prefix i table = if i = !used then table else
          prefix (i + 1) (dadd (Array.sub (!keys, i))
            (Array.sub (!counts, i)) table)
        fun suffix i table = if i = size then table else
          suffix (i + 1) (dadd (Vector.sub (old_keys, i))
            (Vector.sub (old_counts, i)) table)
      in suffix (!position) (prefix 0 (dempty Int.compare)) end
    fun visit (f, n) = case !fallback of
        SOME table => fallback := SOME (bump n f table)
      | NONE =>
        if (case !previous of SOME g => f <= g | NONE => false) then
          fallback := SOME (bump n f (seed ()))
        else
          let
            fun copy_before () = if !position < size andalso
                Vector.sub (old_keys, !position) < f then
              (emit (Vector.sub (old_keys, !position))
                 (Vector.sub (old_counts, !position));
               position := !position + 1; copy_before ()) else ()
            val _ = copy_before ()
            val c = if !position < size andalso
                Vector.sub (old_keys, !position) = f then
              let val old = Vector.sub (old_counts, !position)
              in position := !position + 1; old + n end else n
          in emit f c; previous := SOME f end
    val _ = frequencies visit
    fun finish () = if !position = size then () else
      (emit (Vector.sub (old_keys, !position))
         (Vector.sub (old_counts, !position));
       position := !position + 1; finish ())
  in case !fallback of
      SOME table => list_cells #1 #2 (dlist table)
    | NONE => (finish ();
        {keys = ArraySlice.vector (ArraySlice.slice (!keys, 0, SOME (!used))),
         counts = ArraySlice.vector
           (ArraySlice.slice (!counts, 0, SOME (!used)))})
  end

fun proof_key ({document, premises, ...} : indexed_observation) =
  (document, ordered_set Int.compare premises)

(* Resolve the COMPLETE premise set before filtering pure logic. Effective
   is diagnostic input only: it cannot make an unresolved proof eligible. *)
fun targets fact identities (candidates : indexed_candidate vector) premises =
  let
    fun resolve [] resolved indices =
          SOME (ordered_set Int.compare resolved,
                ordered_set Int.compare indices)
      | resolve (p :: ps) resolved indices =
          let val p = fact p in
            case Redblackmap.peek (identities, p) of NONE => NONE
              | SOME i => resolve ps (p :: resolved)
                  (if #pure (Vector.sub (candidates, i)) then indices
                   else i :: indices)
          end
  in resolve premises [] [] end

fun compile_indexed_core_bounded limit
      {fact_bound,document_bound,documents : indexed_document list,
       candidates : indexed_candidate list,
       observations : indexed_observation list, aliases : (int * int) list} =
  let
    val _ = if limit >= 1 andalso limit <= 7 then ()
      else raise ERR "compile" "numeric worker bound outside 1..7"
    val _ = if fact_bound >= 0 andalso document_bound >= 0 then ()
      else raise ERR "compile" "negative resolver identity bound"
    fun check bound i = if i >= 0 andalso i < bound then () else
      raise ERR "compile" "indexed identity outside resolver bound"
    val fact = check fact_bound
    val doc = check document_bound
    val _ = List.app (fn d : indexed_document => doc (#identity d)) documents
    val _ = List.app (fn c : indexed_candidate =>
      (fact (#identity c); doc (#document c))) candidates
    val _ = List.app (fn o' : indexed_observation =>
      if #active o' then
        (doc (#document o'); List.app fact (#premises o')) else ()) observations
    val _ = List.app (fn (a,b) => (fact a; fact b)) aliases
    (* Document incidences update private hash counters. Build the ordered
       immutable DF map once, after all distinct documents are counted. *)
    val frequencies = integer_builder ()
    fun count_document f =
      case #find frequencies f of
          SOME n => n := !n + 1
        | NONE => #insert frequencies (f, ref 1)
    (* Bulk-freeze document keys once, rather than allocating a persistent
       tree path per input. Dense document indices also let the temporary
       numbered-feature cache avoid a second exact-string-key tree. *)
    fun add_document ({identity, features = fs} : indexed_document, entries) =
      let
        val fs = features fs
        fun keep () = (List.app count_document fs; (identity, fs) :: entries)
      in case entries of
          (previous, old) :: _ =>
            if Int.compare (identity, previous) <> EQUAL then keep ()
            else if fs = old then entries else
              raise ERR "compile" "inconsistent exact document"
        | [] => keep ()
      end
    val entries = Vector.fromList (List.rev (foldl add_document []
      (Listsort.sort (fn (a : indexed_document, b : indexed_document) =>
        Int.compare (#identity a, #identity b)) documents)))
    val docs : document_table =
      {indices = Redblackmap.fromOrderedList Int.compare
         (Vector.foldri (fn (i, (key, _), rest) => (key, i) :: rest)
           [] entries),
       features = Vector.map (fn (_, fs) => Vector.fromList fs) entries}
    val df = Redblackmap.fromOrderedList Int.compare
      (Listsort.sort (fn ((f, _), (g, _)) => Int.compare (f, g))
        (map (fn (f, n) => (f, !n)) (#entries frequencies ())))
    val population = Vector.length entries
    val cs = Vector.fromList candidates
    fun candidate_index compare key =
      let
        val entries = Listsort.sort
          (fn ((s, _), (t, _)) => compare (s, t))
          (Vector.foldri (fn (i, c, rest) => (key c, i) :: rest) [] cs)
        fun check [] = ()
          | check [_] = ()
          | check ((s, _) :: (rest as (t, _) :: _)) =
              if compare (s, t) = EQUAL then
                raise ERR "compile"
                  "duplicate candidate name or statement identity"
              else check rest
      in check entries; Redblackmap.fromOrderedList compare entries end
    val names = candidate_index text_compare #name
    val candidate_ids = candidate_index Int.compare #identity
    fun add_alias ((alias, target), ids) =
      let val i = case Redblackmap.peek (candidate_ids, target) of
            SOME i => i
          | NONE => raise ERR "compile" "alias target is not a candidate"
      in case Redblackmap.peek (ids, alias) of
          NONE => dadd alias i ids
        | SOME j => if i = j then ids else
            raise ERR "compile" "conflicting premise alias"
      end
    val identities = foldl add_alias candidate_ids aliases
    (* Number only documents used by candidates/eligible proofs. The cache
       is private to SERIAL preparation; workers see frozen self/use vectors,
       never the cache or the document lookup function. *)
    val builder = feature_builder df
    val feature_keys = #keys builder
    val feature_index =
      {keys = feature_keys, frozen_index = #frozen_index builder}
    val df_counts = list_vector #2 (dlist df)
    val log_df = RealVector.tabulate (Vector.length df_counts, fn i =>
      Math.ln (Real.fromInt (Vector.sub (df_counts, i))))
    val slot = #slot builder
    fun document key = case Redblackmap.peek (#indices docs, key) of
        NONE => raise ERR "compile" "missing candidate/proof document"
      | SOME i => Vector.sub (#features docs, i)
    (* Keep shared document vectors until each row is finished. A proof adds
       one vector pointer per target, rather than rebuilding a tree per cell. *)
    val uses = Array.array (Vector.length cs, [])
    fun proof (obs : indexed_observation, seen) =
      if not (#active obs) then seen else
      let val key = proof_key obs in
        case targets (fn p => p) identities cs (#2 key) of
            NONE => seen
          | SOME (_, indices) =>
              if dmem key seen then seen else
                ((case indices of [] => () | _ =>
                   let val fs = document (#document obs) in
                     List.app (fn i => Array.update (uses, i,
                       fs :: Array.sub (uses, i))) indices
                   end);
                 dadd key () seen)
      end
    val proofs = foldl proof (dempty proof_compare) observations
    val self_documents = Vector.map (fn c => document (#document c)) cs
    val uses = Array.vector uses
    fun shard (first, size) =
      let
        val cells = Array.array (Vector.length feature_keys, 0)
        val touched = Array.array (Vector.length feature_keys, 0)
        val ntouched = ref 0
        fun finish i =
          let
            val _ = ntouched := 0
            fun add amount feature =
              let val f = slot feature
                  val old = Array.sub (cells, f) in
                if old = 0 then
                  (Array.update (touched, !ntouched, f);
                   ntouched := !ntouched + 1)
                else ();
                Array.update (cells, f, old + amount)
              end
            val observations = Vector.sub (uses, i)
            val total = 1000 + length observations
            val _ = Vector.app (add 1000) (Vector.sub (self_documents, i))
            val _ = List.app (Vector.app (add 1)) observations
            fun count f =
              let val n = Array.sub (cells, f) in
                Array.update (cells, f, 0); n
              end
            (* Slot order IS feature order. Retain compact exact counts;
               unweighted logarithms are compiled once after this pass. *)
            val _ = sort_prefix touched (!ntouched)
            val frequencies =
              {keys = Vector.tabulate (!ntouched, fn j =>
                 Vector.sub (feature_keys, Array.sub (touched, j))),
               counts = Vector.tabulate (!ntouched, fn j =>
                 count (Array.sub (touched, j)))}
          in {total = total, frequencies = frequencies} end
        val rows = Vector.tabulate (size, fn j => finish (first + j))
      in rows end
    val shards = row_shards_bounded limit (Vector.length cs) shard
    val compiled = compile_recipes_bounded limit (Vector.fromList [])
      (Vector.concat shards)
  in NumericCore {fact_bound=fact_bound,document_bound=document_bound,
       tables={candidates = cs,
       admitted_pool = Vector.foldr (fn (c, ns) => #name c :: ns) [] cs,
       admitted_indices = List.tabulate (Vector.length cs, fn i => i),
       names = names, identities = identities,
       documents = docs, proofs = proofs, df = df, population = population,
       rows = #rows compiled, classes = #classes compiled,
       row_classes = #row_classes compiled, feature_index = feature_index,
       df_counts = df_counts, log_df = log_df}} end

fun bind_indexed_core (resolver:identity_resolver)
    (NumericCore {fact_bound,document_bound,tables}) = let
  val _ = if #facts resolver=fact_bound andalso
    #documents resolver=document_bound then () else
    raise ERR "bind_indexed_core" "resolver identity bounds differ"
  val {candidates,admitted_pool,admitted_indices,names,identities,documents,
       proofs,df,population,rows,classes,row_classes,feature_index,df_counts,
       log_df} = tables
in Baseline {candidates=candidates,resolver=resolver,
  admitted_pool=admitted_pool,admitted_indices=admitted_indices,names=names,
  identities=identities,documents=documents,proofs=proofs,df=df,
  population=population,rows=rows,classes=classes,row_classes=row_classes,
  feature_index=feature_index,
  df_counts=df_counts,log_df=log_df} end

fun compile_indexed_bounded limit
    {resolver:identity_resolver,documents,candidates,observations,aliases} =
  bind_indexed_core resolver (compile_indexed_core_bounded limit
    {fact_bound= #facts resolver,document_bound= #documents resolver,
     documents=documents,candidates=candidates,observations=observations,
     aliases=aliases})

(* Both entry frontends feed this one numeric compiler. Their immutable
   resolvers preserve exact external equality; no resolver runs in a shard. *)
fun string_interner () = let
  val table = ref (dempty text_compare)
  val count = ref 0
  fun intern key = case Redblackmap.peek (!table,key) of SOME i => i
    | NONE => let val i = !count in count := i+1;
        table := dadd key i (!table); i end
  fun freeze () = let val frozen = !table and size = !count
    in {count=size,find=fn key => Redblackmap.peek (frozen,key)} end
in {intern=intern,freeze=freeze} end

fun compile_with_aliases_bounded limit
      {documents : document list,candidates : candidate list,
       observations : observation list,aliases} = let
  val fact_ids = string_interner ()
  val doc_ids = string_interner ()
  val fact = #intern fact_ids and document = #intern doc_ids
  val documents = map (fn {identity,features} =>
    {identity=document identity,features=features} : indexed_document) documents
  val candidates = map (fn {name,identity,document=doc,pure} =>
    {name=name,identity=fact identity,document=document doc,pure=pure}
      : indexed_candidate) candidates
  val observations = List.mapPartial
    (fn {document=doc,premises,effective,active} =>
      if active then SOME ({document=document doc,premises=map fact premises,
        effective=[],active=true} : indexed_observation) else NONE) observations
  val aliases = map (fn (a,b) => (fact a,fact b)) aliases
  val facts = #freeze fact_ids () and docs = #freeze doc_ids ()
  val resolver = {facts= #count facts,documents= #count docs,
                  fact= #find facts,document= #find docs}
in compile_indexed_bounded limit {resolver=resolver,documents=documents,
     candidates=candidates,observations=observations,aliases=aliases} end

fun compile_with_aliases fields = compile_with_aliases_bounded 7 fields

fun compile {documents, candidates, observations} =
  compile_with_aliases {documents = documents, candidates = candidates,
                       observations = observations, aliases = []}

fun document_matches (Baseline
      {resolver,documents={indices,features=rows},...})
      ({identity,features=fs} : document) =
  case #document resolver identity of NONE => NONE
    | SOME id => case Redblackmap.peek (indices,id) of NONE => NONE
      | SOME i => SOME (vector_list_equal (Vector.sub(rows,i)) (features fs))

fun empty (baseline as Baseline
      {df, population, rows, classes, row_classes, feature_index, df_counts,
       log_df, ...}) =
  let val {weighted_negative,negative_prefix,prefix_modes} =
    project_rows
      (projection_builder feature_index df_counts log_df df population) classes
  in Model {baseline = baseline, df = df, population = population,
       rows = rows, classes = classes, row_classes = row_classes,
       weighted_negative = weighted_negative,
       negative_prefix = negative_prefix,
       prefix_modes = prefix_modes} end
fun names (Baseline {admitted_pool, ...}) = admitted_pool
fun baseline_statistics (Baseline {population, df, ...}) =
  {population = population, frequencies = df}

fun same_baseline (Model {baseline = a, ...}, Model {baseline = b, ...}) =
  PolyML.pointerEq (a, b)

fun 'id attach_internal identity_compare
    (baseline as Baseline {candidates, identities,
      documents = {indices = base_doc_indices,
                   features = base_doc_features},
      proofs = base_proofs, df = base_df,
      population = base_population, rows, classes, feature_index, df_counts,
      log_df, ...})
      {documents, observations, had_source_proofs} supplied
      {fact, document = resolve_document} =
  if null documents andalso not had_source_proofs then empty baseline else
  let
    val increments = integer_builder ()
    fun increment f = case #find increments f of
        SOME n => n := !n + 1
      | NONE => #insert increments (f, ref 1)
    (* Keep only NEW documents locally. Union lookup consults the immutable
       baseline index; no copied baseline tree paths are needed at attach. *)
    fun add_document ({identity, features = fs} : indexed_document, docs) =
      let
        val fs = features fs
        fun consistent same = if same then docs else
          raise ERR "attach" "inconsistent exact document"
      in case Redblackmap.peek (base_doc_indices, identity) of
          SOME i => consistent
            (vector_list_equal (Vector.sub (base_doc_features, i)) fs)
        | NONE => case Redblackmap.peek (docs, identity) of
            SOME old => consistent (old = fs)
          | NONE => (List.app increment fs; dadd identity fs docs)
      end
    val docs = foldl add_document (dempty Int.compare) documents
    (* Only one persistent update per DISTINCT changed DF key. *)
    val df = foldl (fn ((f, n), table) => bump (!n) f table)
      base_df (#entries increments ())
    val population = base_population + Redblackmap.numItems docs
    val builder =
      projection_builder feature_index df_counts log_df df population
    val slot = #slot builder
    val keys = #keys builder
    val nrows = Vector.length rows
    val additions = Array.array (nrows, [] : count_source list)
    val totals = Array.array (nrows, 0)
    val adjustments = Array.array (nrows, [] : (int * int vector) list)
    fun supply identity total source =
      case Redblackmap.peek (identities, identity) of NONE => ()
        | SOME i => (Array.update (totals, i, Array.sub (totals, i) + total);
            Array.update (additions, i, source :: Array.sub (additions, i)))
    val _ = case supplied of NONE => ()
      | SOME (ListRows counts) => List.app (fn (identity, c : counts) =>
          supply identity (#total c) (ListCounts (#frequencies c))) counts
      | SOME (FoldRows counts) => List.app (fn (identity, c : counts_row) =>
          supply identity (#total c) (FoldCounts (#frequencies c))) counts
    (* Replays/corrections share numbered document vectors. The normal
       attach_counts path does not number/replay ANY proof incidence. *)
    val numbered = ref (dempty Int.compare)
    fun document key = case Redblackmap.peek (!numbered, key) of
        SOME fs => fs
      | NONE =>
          let
            val fs = case Redblackmap.peek (docs, key) of
                SOME fs => list_vector slot fs
              | NONE => case Redblackmap.peek (base_doc_indices, key) of
                  SOME i => Vector.map slot (Vector.sub (base_doc_features, i))
                | NONE => raise ERR "attach" "missing proof document"
          in numbered := dadd key fs (!numbered); fs end
    fun adjust amount (obs : 'id attachment_observation) indices =
      let val fs = document (resolve_document (#document obs))
      in List.app (fn i =>
        (Array.update (totals, i, Array.sub (totals, i) + amount);
         Array.update (adjustments, i,
           (amount, fs) :: Array.sub (adjustments, i)))) indices end
    (* Resolve proof fields only as eligibility/deduplication needs them.
       A missing complete premise makes later premises and the document
       irrelevant to replay. This entire preparation remains SERIAL. *)
    fun proof (obs : 'id attachment_observation, seen) =
      if not (#active obs) then seen else
      let
        val eligible = targets fact identities candidates
          (ordered_set identity_compare (#premises obs))
        fun key premises = (resolve_document (#document obs), premises)
      in
        case (supplied, eligible) of
            (NONE, NONE) => seen
          | (NONE, SOME (premises, indices)) =>
              let val key = key premises in
                if dmem key seen then seen else
                  (adjust 1 obs indices; dadd key () seen)
              end
          | (SOME _, targets) =>
              let
                (* Supplied rows count original effective identities. Map
                   each to its slot, then correct to exactly one use for
                   each eligible target of a non-baseline proof. *)
                val mapped = List.mapPartial
                  (fn p => Redblackmap.peek (identities, fact p))
                  (#effective obs)
                val wanted = case targets of
                    SOME (_, []) => []
                  | SOME (premises, indices) =>
                      if dmem (key premises) base_proofs then [] else indices
                  | NONE => []
                val unique_mapped = ordered_set Int.compare mapped
                val _ = if length mapped = length wanted andalso
                  unique_mapped = wanted then () else
                  let
                    fun change amount i table =
                      let val n = amount + (case Redblackmap.peek (table, i) of
                            SOME value => value | NONE => 0)
                      in if n = 0 then #1 (Redblackmap.remove (table, i))
                         else dadd i n table end
                    val deltas = foldl (fn (i, table) => change ~1 i table)
                      (dempty Int.compare) mapped
                    val deltas = foldl (fn (i, table) => change 1 i table)
                      deltas wanted
                  in List.app (fn (i, amount) => adjust amount obs [i])
                       (dlist deltas) end
              in seen end
      end
    val _ = foldl proof base_proofs observations
    (* Linearly merge canonical list rows; fold immutable sparse rows straight
       into dense scratch, also used for subtractions/fixture inputs. Freeze
       just changed rows in feature order; baseline counts and unweighted
       logs are never rebuilt. *)
    val totals = Array.vector totals
    val additions = Array.vector additions
    val adjustments = Array.vector adjustments
    (* Balance only rows that need work, even when a delta targets a small
       contiguous part of the baseline. Keep global row indices ascending. *)
    val indices = Vector.fromList (List.rev
      (Vector.foldli (fn (i, extra, rest) =>
        if extra = 0 then rest else i :: rest) [] totals))
    fun shard (first, size) =
      let
        (* Canonical list merges need no dense counters/stamps. Allocate
           these only for fold rows, corrections or unordered fixtures,
           and then reuse them within this shard. *)
        val scratch = ref (NONE :
          (int array * int array * int array) option)
        val ntouched = ref 0
        fun dense () = case !scratch of
            SOME arrays => arrays
          | NONE =>
              let val arrays = (Array.array (Vector.length keys, 0),
                                Array.array (Vector.length keys, ~1),
                                Array.array (Vector.length keys, 0))
              in scratch := SOME arrays; arrays end
        fun finish (i, old : compiled) =
          let val extra = Vector.sub (totals, i) in
            if extra < 0 then
              raise ERR "attach_counts" "inconsistent supplied delta counts"
            else let
              val {total = old_total, frequencies = old_cells} = #row old
              val total = old_total + extra
              val added = Vector.sub (additions, i)
              val corrections = Vector.sub (adjustments, i)
              fun merge_dense () =
                let
                  val (cells, stamps, touched) = dense ()
                  val _ = ntouched := 0
                  fun add amount f =
                    let
                      val first = Array.sub (stamps, f) <> i
                      val n = amount +
                        (if first then 0 else Array.sub (cells, f))
                    in
                      if n < 0 then raise ERR "bump" "negative sparse count"
                      else ();
                      if first then
                        (Array.update (stamps, f, i);
                         Array.update (touched, !ntouched, f);
                         ntouched := !ntouched + 1)
                      else ();
                      Array.update (cells, f, n)
                    end
                  val _ = cells_app (fn (f, n) => add n (slot f)) old_cells
                  (* Invoke supplied folds directly: no intermediate cell
                     pairs, lists or vectors before the final compact row. *)
                  val _ = List.app (fn source => case source of
                      ListCounts counts =>
                        List.app (fn (f, n) => add n (slot f)) counts
                    | FoldCounts frequencies =>
                        frequencies (fn (f, n) => add n (slot f))) added
                  val _ = List.app
                    (fn (amount, fs) => Vector.app (add amount) fs)
                    (List.rev corrections)
                  val _ = sort_prefix touched (!ntouched)
                  fun compact j used =
                    if j = !ntouched then used else
                    let val f = Array.sub (touched, j) in
                      if Array.sub (cells, f) = 0 then compact (j + 1) used
                      else (Array.update (touched, used, f);
                            compact (j + 1) (used + 1))
                    end
                  val size = compact 0 0
                in {keys = Vector.tabulate (size, fn j =>
                      Vector.sub (keys, Array.sub (touched, j))),
                    counts = Vector.tabulate (size, fn j =>
                      Array.sub (cells, Array.sub (touched, j)))} end
              val frequencies = case (corrections, added) of
                  ([], []) => old_cells
                | ([], [ListCounts counts]) =>
                    if ordered_counts counts then merge_cells old_cells counts
                    else merge_dense ()
                | ([], [FoldCounts frequencies]) =>
                    merge_fold_cells old_cells frequencies
                | _ => merge_dense ()
            in {total = total, frequencies = frequencies} end
          end
        val changed = Vector.tabulate (size, fn j =>
          let val i = Vector.sub (indices, first + j)
          in finish (i, Vector.sub (rows, i)) end)
      in changed end
    val shards = row_shards (Vector.length indices) shard
    val changed = Vector.concat shards
    (* Finish every original callback/correction before interning. Candidate
       order and cardinality remain unchanged; only immutable equal recipes
       share coefficients. The temporary seed index is discarded on return. *)
    val next = ref 0
    val rawrows = Vector.mapi (fn (i, old) =>
      if !next < Vector.length indices andalso
         Vector.sub (indices, !next) = i then
        let val replacement = Vector.sub (changed, !next)
        in next := !next + 1; replacement end
      else #row old) rows
    val compiled = compile_recipes_bounded 7 classes rawrows
    val {weighted_negative,negative_prefix,prefix_modes} =
      project_rows builder (#classes compiled)
  in Model {baseline = baseline, df = df, population = population,
       rows = #rows compiled, classes = #classes compiled,
       row_classes = #row_classes compiled,
       weighted_negative = weighted_negative,
       negative_prefix = negative_prefix,
       prefix_modes = prefix_modes} end

(* Unknown external identities are interned exactly for this attachment.
   The required opaque tables scale with caller input and die on return.
   Known-result memoization is optional: capacity falls back to the resolver. *)
fun attachment_ids_by {compare,size} {facts,documents,fact,document} = let
  fun resolve bound lookup = let
    val known = ref (dempty compare)
    val unknown = ref (dempty compare)
    val next = ref bound
    val count = ref 0 and bytes = ref 0
    fun remember key i =
      if !count < 4096 andalso size key <= 33554432 - !bytes then
        (known := dadd key i (!known); count := !count+1;
         bytes := !bytes+size key) else ()
    fun id key = case Redblackmap.peek (!known,key) of SOME i => i
      | NONE => case Redblackmap.peek (!unknown,key) of SOME i => i
        | NONE => case lookup key of
            SOME i => if i >= 0 andalso i < bound then
                (remember key i; i)
              else raise ERR "attach" "resolver identity outside baseline"
          | NONE => let val i = !next in next := i+1;
              unknown := dadd key i (!unknown); i end
  in id end
in {fact=resolve facts fact,document=resolve documents document} end

fun attachment_ids resolver = attachment_ids_by
  {compare=text_compare,size=String.size} resolver

fun attach_frontend identity_compare baseline
      {documents : 'id attachment_document list,
       observations : 'id attachment_observation list} supplied
      {fact,document} =
  if null documents andalso null observations then empty baseline else let
    val documents = map (fn {identity,features} =>
      {identity=document identity,features=features} : indexed_document)
      documents
    (* Preserve the original nonempty-input behavior for supplied counts,
       while inactive proofs and replay-only effective diagnostics stay
       inert. *)
    val had_source_proofs = not (null observations)
    val supplied = Option.map (fn make => make fact) supplied
  in attach_internal identity_compare baseline
       {documents=documents,observations=observations,
        had_source_proofs=had_source_proofs} supplied
       {fact=fact,document=document} end

fun attach_external (baseline as Baseline {resolver,...})
      (fields as {documents:document list,observations:observation list})
      supplied =
  if null documents andalso null observations then empty baseline else
    attach_frontend text_compare baseline fields supplied
      (attachment_ids resolver)

fun attach baseline fields = attach_external baseline fields NONE
fun attach_counts baseline {documents,observations,counts} =
  attach_external baseline {documents=documents,observations=observations}
    (SOME (fn fact => ListRows (map (fn (id,c) => (fact id,c)) counts)))
fun attach_count_rows baseline {documents,observations,counts} =
  attach_external baseline {documents=documents,observations=observations}
    (SOME (fn fact => FoldRows (map (fn (id,c) => (fact id,c)) counts)))

(* The checked identity view remains opaque through eligibility. Translation
   happens only at the ordinary frontend demands, so a later Text identity
   stays inert after an earlier missing premise or inactive observation. *)
fun attach_identity_count_rows baseline
    {compare,fact,document}
    {documents,observations,counts} =
  attach_frontend compare baseline
    {documents=documents,observations=observations}
    (SOME (fn fact => FoldRows
      (map (fn (identity,row) => (fact identity,row)) counts)))
    {fact=fact,document=document}

(* Trusted integer identity domains, distinct from candidate row slots.
   NBData binds these IDs to its exact library/context receipt. Unknown IDs
   are outside the baseline domains, but retain exact local equivalence.
   Validate on the same frontend demands; inactive proof fields stay inert. *)
fun attach_indexed_count_rows baseline fields = let
  fun checked field id = if id>=0 then id else
    raise ERR "attach" ("negative indexed " ^ field ^ " identity")
in attach_identity_count_rows baseline
  {compare=Int.compare,fact=checked "fact",document=checked "document"}
  fields end

fun population (Model {population, ...}) = population
fun document_frequency (Model {df, ...}) f = Redblackmap.peek (df, f)
fun current_row (Model {rows, ...}) i = Vector.sub (rows, i)
fun row_of (model as Model {baseline = Baseline {names, ...}, ...}) n =
  case Redblackmap.peek (names, n) of
      NONE => NONE
    | SOME i => SOME (#row (current_row model i))
fun counts model n =
  Option.map (fn {total, frequencies = {keys, counts}} =>
    {total = total, frequencies = Vector.foldri (fn (i, f, rest) =>
      (f, Vector.sub (counts, i)) :: rest) [] keys}) (row_of model n)
fun prepare (Model {df, population, ...}) goal =
  map (fn (f, w) => (f, w, idf df population f))
    (dlist (foldl (fn ((f, w), table) =>
      if not (dmem f df) then table else
        dadd f (case Redblackmap.peek (table, f) of
          NONE => w | SOME old => old + w) table)
      (dempty Int.compare) goal))

(* Merge ascending query and row features while preserving each legacy
   accumulator's exact operation and order, including floating-point ties. *)
fun query (model as Model
      {classes, row_classes, weighted_negative, negative_prefix,
       prefix_modes, ...})
      goal =
  let
    (* These products depend only on the prepared query, not the row.
       Keep the original left-associated expressions and accumulator order. *)
    val prepared = map (fn (f, w, idf) =>
      let val weighted = w * idf
      in (f, weighted, weighted * ~18.0) end) (prepare model goal)
    val query_size = length prepared
    fun score mode finish i =
      let
        val {row = {frequencies = {keys, ...}, ...}, positive, prior, ...} =
          Vector.sub (classes, i)
        val negative_cells = Vector.sub (weighted_negative, i)
        val prefixes = Vector.sub (negative_prefix, i)
        val size = Vector.length keys
        fun loop ([], j, pos, absent, neg) =
              if j = size then finish prior pos absent (0.2 * neg)
              else loop ([], j + 1, pos, absent,
                         neg + RealVector.sub (negative_cells, j))
          | loop (rest as (f, weighted, missing) :: tail, j, pos, absent, neg) =
              if j = size then
                loop (tail, j, pos, absent + missing, neg)
              else case Int.compare (f, Vector.sub (keys, j)) of
                  LESS => loop (tail, j, pos, absent + missing, neg)
                | EQUAL => loop (tail, j + 1,
                    pos + weighted * RealVector.sub (positive, j), absent, neg)
                | GREATER => loop (rest, j + 1, pos, absent,
                    neg + RealVector.sub (negative_cells, j))
        (* Find the first exact match without walking its negative prefix.
           Missing query terms still accumulate in their original order.
           Once a match is found, the old merge owns every later operation;
           a suffix sum or prefix difference would change rounding. *)
        fun lower_bound f first =
          let fun seek lo hi = if lo=hi then lo else let
                val middle=lo+(hi-lo) div 2
              in if Vector.sub(keys,middle)<f then seek (middle+1) hi
                 else seek lo middle end
          in if first=size orelse f<=Vector.sub(keys,first) then first
             else seek (first+1) size end
        (* Between exact query matches the old merge only adds negative
           cells. Keep that same left fold, without inspecting row keys or
           redispatching the query head for every negative cell. *)
        fun negatives stop j sum = if j=stop then sum else
          negatives stop (j+1) (sum+RealVector.sub(negative_cells,j))
        fun gaps ([],j,pos,absent,neg) =
              finish prior pos absent (0.2*negatives size j neg)
          | gaps ((f,weighted,missing)::tail,j,pos,absent,neg) = let
              val next=lower_bound f j
              val neg=negatives next j neg
            in if next<size andalso Vector.sub(keys,next)=f then
                gaps(tail,next+1,
                  pos+weighted*RealVector.sub(positive,next),absent,neg)
              else gaps(tail,next,pos,absent+missing,neg)
            end
        fun first_match [] _ absent =
              finish prior 0.0 absent (0.2*RealVector.sub(prefixes,size))
          | first_match (rest as (f,_,missing)::tail) first absent =
              let val j=lower_bound f first
              in if j<size andalso Vector.sub(keys,j)=f then
                  gaps(rest,j,0.0,absent,RealVector.sub(prefixes,j))
                else first_match tail j (absent+missing)
              end
      in if size<=query_size then loop(prepared,0,0.0,0.0,0.0) else
        case (Vector.sub(prefix_modes,i),mode) of
          (SOME built,SOME current) => if built=current then
            first_match prepared 0 0.0 else loop(prepared,0,0.0,0.0,0.0)
        | _ => loop(prepared,0,0.0,0.0,0.0) end
    fun parts prior positive absent negative =
      {prior = prior, positive = positive, absent = absent,
       negative = negative, total = prior + positive + absent + negative}
    fun total prior positive absent negative =
      prior + positive + absent + negative
  in {parts = fn i=>score (observed_rounding_mode ()) parts
        (Vector.sub(row_classes,i)),
      total = fn i=>score (observed_rounding_mode ()) total
        (Vector.sub(row_classes,i)),
      class_total_for_mode = fn mode=>score mode total} end

fun score_parts (model as Model {baseline = Baseline {names, ...}, ...})
    goal name = Option.map (#parts (query model goal))
      (Redblackmap.peek (names, name))

(* The same ranges, fork tree and joins serve immutable diagnostic vectors
   and the ranker's one request-owned output array. No row is skipped. *)
fun score_ranges_with_shards shards count range join_two join_four =
  let
    val processors = case Thread.numPhysicalProcessors () of
        SOME n => n | NONE => Thread.numProcessors ()
  in
    if count < 8192 orelse processors < 4 then range 0 count
    else if shards = 2 then
      let
        val first = (count + 1) div 2
        val (left, right) = smlParallel.fork_join
          (fn () => range 0 first) (fn () => range first (count - first))
      in join_two (left, right) end
    else
      let
        val width = count div 4
        val extra = count mod 4
        fun part i =
          range (i * width + Int.min (i, extra))
            (width + (if i < extra then 1 else 0))
        val ((a, b), (c, d)) = smlParallel.fork_join
          (fn () => smlParallel.fork_join (fn () => part 0) (fn () => part 1))
          (fn () => smlParallel.fork_join (fn () => part 2) (fn () => part 3))
      in join_four (a, b, c, d) end
  end

fun score_values_with_shards shards
      (model as Model {classes,row_classes,...}) goal =
  let
    val scoring = query model goal
    val count = Vector.length classes
    fun range first size = let
      val score = #class_total_for_mode scoring (observed_rounding_mode ())
    in RealVector.tabulate (size, fn i => score (first+i)) end
    val values = score_ranges_with_shards shards count range
      (fn (a,b) => RealVector.concat [a,b])
      (fn (a,b,c,d) => RealVector.concat [a,b,c,d])
  in RealVector.tabulate(Vector.length row_classes,
       fn i=>RealVector.sub(values,Vector.sub(row_classes,i))) end

(* Workers write disjoint ascending ranges and every started task joins
   before the caller sorts or releases this array. Its cells never escape
   through the public immutable score-vector API. *)
fun score_class_array_with_shards shards
      (model as Model {classes,...}) goal =
  let
    val scoring = query model goal
    val count = Vector.length classes
    val values = RealArray.array (count, 0.0)
    fun range first size =
      let
        val score = #class_total_for_mode scoring (observed_rounding_mode ())
        val stop = first + size
        fun loop i = if i = stop then () else
          (RealArray.update (values, i, score i); loop (i+1))
      in loop first end
    val _ = score_ranges_with_shards shards count range
      (fn _ => ()) (fn _ => ())
  in values end

(* Preserve row-indexed diagnostic arrays as well as immutable vectors.
   Production rank compares class cells directly and needs no row expansion. *)
fun score_array_with_shards shards (model as Model {row_classes,...}) goal =
  let val values=score_class_array_with_shards shards model goal
  in RealArray.tabulate(Vector.length row_classes,
       fn i=>RealArray.sub(values,Vector.sub(row_classes,i))) end

fun score_values model goal = score_values_with_shards 4 model goal

fun scores (model as Model {baseline = Baseline {names, ...}, ...})
      {pool, goal_features} =
  let val values = score_values model goal_features
  in List.mapPartial (fn n => Option.map (fn i =>
       (n, RealVector.sub (values, i)))
       (Redblackmap.peek (names, n))) pool end

fun take n xs = if n <= 0 then [] else
  case xs of [] => [] | x :: rest => x :: take (n - 1) rest

(* Exactly Listsort.sort's natural runs and binary merge counters, including
   its unstable ties: a NEW run is the LEFT merge input and wins EQUAL.
   Only run/merge tails beyond k are discarded. Scan even discarded run
   elements, comparing against the last ORIGINAL element, so truncation
   cannot change run boundaries or the subsequent merge tree. *)
fun prefix_sort k ordr xs =
  if k <= 0 then [] else
  case xs of
      [] => []
    | [_] => xs
    | [x, y] => take k
        (if ordr (x, y) = GREATER then [y, x] else xs)
    | _ =>
      let
        fun merge 0 _ _ = []
          | merge n [] ys = take n ys
          | merge n xs [] = take n xs
          | merge n (xs as x :: xr) (ys as y :: yr) =
              if ordr (x, y) <> GREATER then x :: merge (n - 1) xr ys
              else y :: merge (n - 1) xs yr
        fun mergepairs l1 [] counter = [l1]
          | mergepairs l1 (ls as l2 :: lr) counter =
              if counter mod 2 = 1 then l1 :: ls
              else mergepairs (merge k l1 l2) lr (counter div 2)
        fun nextrun last run kept [] = (List.rev run, [])
          | nextrun last run kept (xs as x :: xr) =
              if ordr (x, last) = LESS then (List.rev run, xs)
              else if kept < k then nextrun x (x :: run) (kept + 1) xr
              else nextrun x run kept xr
        fun sorting [] runs counter = List.hd (mergepairs [] runs 0)
          | sorting (x :: xr) runs counter =
              let val (run, tail) = nextrun x [x] 1 xr
              in sorting tail (mergepairs run runs (counter + 1))
                   (counter + 1) end
      in sorting xs [] 0 end

fun rank_with_shards shards (model as Model {baseline = Baseline
      {candidates, admitted_pool, admitted_indices, names, ...},
       row_classes, ...})
      {pool, goal_features, n} =
  if n <= 0 then [] else
  let
    val values = score_class_array_with_shards shards model goal_features
    (* The standard admitted pool needs neither name lookups, SOME wrappers
       nor name/score tuples. Generic pools retain caller order and repeats;
       unknown names (including non-admitted aliases) are still filtered. *)
    val indices = if PolyML.pointerEq (pool, admitted_pool) then
        admitted_indices
      else List.mapPartial (fn name => Redblackmap.peek (names, name)) pool
    fun compare (a, b) = Real.compare
      (RealArray.sub (values, Vector.sub(row_classes,b)),
       RealArray.sub (values, Vector.sub(row_classes,a)))
  in map (fn i => #name (Vector.sub (candidates, i)))
       (prefix_sort n compare indices) end

fun rank model args = rank_with_shards 4 model args
fun rank_two_shards model args = rank_with_shards 2 model args
(* Frozen8f300bac38 query/getter; only private fixture names changed. *)
fun test_original_query
    (model as Model {classes, row_classes, weighted_negative, ...})
      goal =
  let
    (* These products depend only on the prepared query, not the row.
       Keep the original left-associated expressions and accumulator order. *)
    val prepared = map (fn (f, w, idf) =>
      let val weighted = w * idf
      in (f, weighted, weighted * ~18.0) end) (prepare model goal)
    fun score finish i =
      let
        val {row = {frequencies = {keys, ...}, ...}, positive, prior, ...} =
          Vector.sub (classes, i)
        val negative_cells = Vector.sub (weighted_negative, i)
        val size = Vector.length keys
        fun loop ([], j, pos, absent, neg) =
              if j = size then finish prior pos absent (0.2 * neg)
              else loop ([], j + 1, pos, absent,
                         neg + RealVector.sub (negative_cells, j))
          | loop (rest as (f, weighted, missing) :: tail, j, pos, absent, neg) =
              if j = size then
                loop (tail, j, pos, absent + missing, neg)
              else case Int.compare (f, Vector.sub (keys, j)) of
                  LESS => loop (tail, j, pos, absent + missing, neg)
                | EQUAL => loop (tail, j + 1,
                    pos + weighted * RealVector.sub (positive, j), absent, neg)
                | GREATER => loop (rest, j + 1, pos, absent,
                    neg + RealVector.sub (negative_cells, j))
      in loop (prepared, 0, 0.0, 0.0, 0.0) end
    fun parts prior positive absent negative =
      {prior = prior, positive = positive, absent = absent,
       negative = negative, total = prior + positive + absent + negative}
    fun total prior positive absent negative =
      prior + positive + absent + negative
  in {parts = fn i=>score parts (Vector.sub(row_classes,i)),
      total = fn i=>score total (Vector.sub(row_classes,i)),
      class_total = score total} end

fun test_original_parts (model as Model {baseline = Baseline {names, ...}, ...})
    goal name = Option.map (#parts (test_original_query model goal))
      (Redblackmap.peek (names, name))

(* Frozen d6704e2eec query/getter; only private fixture names changed. *)
fun test_unguarded_query (model as Model
      {classes, row_classes, weighted_negative, negative_prefix, ...})
      goal =
  let
    (* These products depend only on the prepared query, not the row.
       Keep the original left-associated expressions and accumulator order. *)
    val prepared = map (fn (f, w, idf) =>
      let val weighted = w * idf
      in (f, weighted, weighted * ~18.0) end) (prepare model goal)
    fun score finish i =
      let
        val {row = {frequencies = {keys, ...}, ...}, positive, prior, ...} =
          Vector.sub (classes, i)
        val negative_cells = Vector.sub (weighted_negative, i)
        val prefixes = Vector.sub (negative_prefix, i)
        val size = Vector.length keys
        fun loop ([], j, pos, absent, neg) =
              if j = size then finish prior pos absent (0.2 * neg)
              else loop ([], j + 1, pos, absent,
                         neg + RealVector.sub (negative_cells, j))
          | loop (rest as (f, weighted, missing) :: tail, j, pos, absent, neg) =
              if j = size then
                loop (tail, j, pos, absent + missing, neg)
              else case Int.compare (f, Vector.sub (keys, j)) of
                  LESS => loop (tail, j, pos, absent + missing, neg)
                | EQUAL => loop (tail, j + 1,
                    pos + weighted * RealVector.sub (positive, j), absent, neg)
                | GREATER => loop (rest, j + 1, pos, absent,
                    neg + RealVector.sub (negative_cells, j))
        (* Find the first exact match without walking its negative prefix.
           Missing query terms still accumulate in their original order.
           Once a match is found, the old merge owns every later operation;
           a suffix sum or prefix difference would change rounding. *)
        fun lower_bound f first =
          let fun seek lo hi = if lo=hi then lo else let
                val middle=lo+(hi-lo) div 2
              in if Vector.sub(keys,middle)<f then seek (middle+1) hi
                 else seek lo middle end
          in if first=size orelse f<=Vector.sub(keys,first) then first
             else seek (first+1) size end
        fun first_match [] _ absent =
              finish prior 0.0 absent (0.2*RealVector.sub(prefixes,size))
          | first_match (rest as (f,_,missing)::tail) first absent =
              let val j=lower_bound f first
              in if j<size andalso Vector.sub(keys,j)=f then
                  loop(rest,j,0.0,absent,RealVector.sub(prefixes,j))
                else first_match tail j (absent+missing)
              end
      in first_match prepared 0 0.0 end
    fun parts prior positive absent negative =
      {prior = prior, positive = positive, absent = absent,
       negative = negative, total = prior + positive + absent + negative}
    fun total prior positive absent negative =
      prior + positive + absent + negative
  in {parts = fn i=>score parts (Vector.sub(row_classes,i)),
      total = fn i=>score total (Vector.sub(row_classes,i)),
      class_total = score total} end

fun test_unguarded_parts
    (model as Model {baseline = Baseline {names, ...}, ...})
    goal name = Option.map (#parts (test_unguarded_query model goal))
      (Redblackmap.peek (names, name))

end
