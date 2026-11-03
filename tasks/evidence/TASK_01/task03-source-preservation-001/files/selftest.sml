open HolKernel boolLib aiLib testutils

fun check label p = (tprint label; if p then OK () else die label)

fun tests () = let
  (* Independent small oracle: dot products are z=2,a=2,b=1,c=0.
     develop's heap compares scores ONLY: equal scores are NOT lexical. *)
  val weights = dnew Int.compare [(1,2.0),(2,1.0)]
  val rows = [("z",[1]),("a",[1]),("a",[1]),("b",[2]),("c",[])]
  val _ = check "reference weighted scoring and duplicate names"
    (mlNearestNeighbor.thmknn (weights,rows) 10 [1,2] =
     ["z","a","b","c"])
  (* For all-equal input heap removes root, then the last remaining element.
     The second a is suppressed by name; candidate order is observable. *)
  val ties = [("z",[]),("a",[]),("a",[]),("b",[])]
  val _ = check "reference heap ties retain input-sensitive order"
    (mlNearestNeighbor.thmknn (weights,ties) 9 [] = ["z","b","a"]
     andalso mlNearestNeighbor.thmknn (weights,rev ties) 9 [] =
       ["b","z","a"])
  val _ = check "reference limits include zero"
    (mlNearestNeighbor.thmknn (weights,rows) 0 [1] = [])
  val _ = Reference.fixture ()
  val dep = "ReferenceFixtureTheory.dep"
  val main = "ReferenceFixtureTheory.main"
  val alias = "ReferenceFixtureTheory.alias"
  val _ = check "real HOL dependencies from checked fixture proof"
    (List.exists (fn s => s = dep) (mlThmData.validdep_of_thmid main))
  val _ = check "dependency insertion order, deduplication and final limit"
    (mlNearestNeighbor.thmknn_wdep
       (weights,[(main,[1]),(dep,[2]),(main,[1])]) 2 [1] = [main,dep])
  val ns = mlThmData.unsafe_namespace_thms ()
  val _ = check "real namespace alias visibility"
    (List.exists (fn (s,_) => s = "reference_namespace") ns andalso
     List.exists (fn (s,_) => s = "reference_namespace_alias") ns)
  val (_,actual) = mlThmData.create_thmdata ()
  val _ = check "natural goal-based admission preserves one saved alias"
    (length (filter (fn (s,_) => s = main orelse s = alias) actual) = 1)
  val _ = check "natural namespace goal-based duplicate admission"
    (length (filter (fn (s,_) =>
      s = "namespace_tagTheory.reference_namespace" orelse
      s = "namespace_tagTheory.reference_namespace_alias") actual) = 1)
  val explicit = [(main,[1]),(alias,[1]),(main,[1]),(dep,[2])]
  val _ = check "matched explicit candidates preserve aliases and duplicates"
    (mlNearestNeighbor.thmknn (weights,explicit) 9 [1] =
     [main,alias,dep])
  val _ = check "matched uses source-identical dependency expansion"
    (mlNearestNeighbor.thmknn_wdep (weights,explicit) 2 [1] = [main,dep])
  val g = dest_thm (DB.fetch "ReferenceFixture" "main")
  val (a,data,_,_,_,_) = Reference.natural 8 g
  val (b,_,_,_,_,_) = Reference.natural 8 g
  val (m,_,_,_,_,_) = Reference.matched (#2 data) 8 g
  val _ = check "real repeated public natural calls deterministic" (a = b)
  val _ = check "matched-natural explicit population parity" (a = m)
  in () end

val _ = (case OS.Process.getEnv "HHREF_ARM" of
    NONE => tests ()
  | SOME _ => Reference.run ())
  handle e => (TextIO.output (TextIO.stdErr,General.exnMessage e ^ "\n");
               OS.Process.exit OS.Process.failure)
