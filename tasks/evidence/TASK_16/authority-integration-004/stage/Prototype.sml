(* Bounded experiment. Not an authority for the live HOL loader: the caller
   must confine all mutations, supply a trusted import root, and serialize. *)
open HolKernel boolLib testutils
structure Prototype =
struct
  exception Untrusted of string
  val max_bytes = 4 * 1024 * 1024
  fun sha text =
    let
      val lib = Foreign.loadLibrary "libcrypto.so.3"
      val call = Foreign.buildCall3
        (Foreign.getSymbol lib "SHA256",
         (Foreign.cString, Foreign.cLong, Foreign.cPointer), Foreign.cPointer)
      val out = Foreign.Memory.malloc 0w32
      fun calculate () =
        let
          val result = call (text, size text, out)
          val _ = if result = Foreign.Memory.null then
            raise Untrusted "SHA256 failure" else ()
          fun h i =
            let val n = Word8.toInt (Foreign.Memory.get8 (out, Word.fromInt i))
                val digits = "0123456789abcdef"
            in String.implode [String.sub (digits, n div 16),
                               String.sub (digits, n mod 16)] end
        in String.concat (List.tabulate (32, h)) end
      val r = Exn.capture calculate ()
      val _ = Foreign.Memory.free out
    in Exn.release r end
  fun read_once path =
    let val f = BinIO.openIn path
        val r = Exn.capture (fn () => BinIO.inputN (f, max_bytes + 1)) ()
        val _ = BinIO.closeIn f
        val bytes = Exn.release r
    in if Word8Vector.length bytes > max_bytes then
         raise Untrusted "input limit"
       else Byte.bytesToString bytes end
  (* Both operations use this immutable string. The raw decode has no live
     theory side effects. No import is committed or certified by this seam. *)
  fun prepare_bytes bytes =
    let
      val _ = if size bytes > max_bytes then raise Untrusted "input limit"
              else ()
      val digest = sha bytes
      val f = TextIO.openString bytes
      val result = Exn.capture (fn () => HOLsexp.fromStream f) ()
      val _ = TextIO.closeIn f
      val sexp = Exn.release result
      val raw = case RawTheoryReader.decode sexp of
          SOME r => r | NONE => raise Untrusted "invalid theory data"
    in {digest = digest, raw = raw, bytes = size bytes} end
  fun prepare path = prepare_bytes (read_once path)
  fun frame s = Int.toString (size s) ^ ":" ^ s
  fun same_ns (xs, ys) = ListPair.allEq
    (fn ((a,x),(b,y)) => a = b andalso PolyML.pointerEq (x,y)) (xs,ys)
  val watching = ref false
  val accepting = ref false
  val unobserved = ref false
  val seen : TheoryDelta.t list ref = ref []
  val _ = Theory.register_hook ("TASK16 prototype watcher", fn event =>
    if not (!watching) then ()
    else if !accepting then seen := event :: !seen
    else unobserved := true)
  datatype lineage = L of {context : Context.t, ns : (string * thm) list,
                           events : string list}
  fun begin root =
    if !watching then raise Untrusted "watcher already active" else
    (watching := true; L {context = Context.snapshot (),
                      ns = mlThmData.unsafe_namespace_thms (),
                      events = ["root", root]})
  fun fresh (L {context,ns,...}) =
    not (!unobserved) andalso
    PolyML.pointerEq (context, Context.snapshot ()) andalso
    same_ns (ns, mlThmData.unsafe_namespace_thms ()) andalso
    PolyML.pointerEq (context, Context.snapshot ())
  fun append (line as L {ns,events,...}) event matches mutate =
    if not (fresh line) then raise Untrusted "unknown prior mutation"
    else let
      val _ = (seen := []; accepting := true)
      val result = Exn.capture mutate ()
      val _ = accepting := false
      val _ = case result of Exn.Res () => ()
        | Exn.Exn e => (unobserved := true; Exn.reraise e)
      val _ = if matches (rev (!seen)) then ()
              else (unobserved := true;
                    raise Untrusted "unexpected theory hook events")
      val context = Context.snapshot ()
      val newns = mlThmData.unsafe_namespace_thms ()
      val _ = if same_ns (ns,newns) andalso
                 PolyML.pointerEq (context, Context.snapshot ()) then ()
              else raise Untrusted "unknown namespace mutation"
    in L {context=context, ns=newns, events=events @ [event]} end
  (* Restricted event vocabulary: the only supported type is bool, and
     the only supported theorem is the imported TRUTH object. *)
  fun theory line name = append line ("theory" ^ frame name)
    (fn [TheoryDelta.NewTheory {newseg,...}] => newseg=name | _ => false)
    (fn () => new_theory name)
  fun constant line name = append line ("bool-constant" ^ frame name)
    (fn [TheoryDelta.NewConstant {Name,...}] => Name=name | _ => false)
    (fn () => new_constant (name, bool))
  val info = {private=false, loc=DB_dtype.Unknown, class=DB_dtype.Thm}
  fun local_truth line name = append line ("local-TRUTH" ^ frame name)
    null
    (fn () => DB.store_local info name TRUTH)
  fun bound_truth line name = append line ("saved-TRUTH" ^ frame name)
    (fn [TheoryDelta.NewBinding (n,_)] => n=name | _ => false)
    (fn () => ignore (save_thm (name, TRUTH)))
  fun digest (line as L {events,...}) =
    if fresh line then sha (String.concat (map frame events))
    else raise Untrusted "unknown mutation at capture"
end
