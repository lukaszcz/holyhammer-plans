(* Snapshot before the explicit qualification bootstrap; startup has loaded
   this module and its transitive loader dependencies already. *)
structure QualificationBootstrap =
struct
val preQualificationLoaded = Meta.loaded ()
val used = ref ([] : string list)
fun observe path = (Meta.qquse path; used := path :: !used)
end

fun env name = case OS.Process.getEnv name of SOME value => value
  | NONE => raise Fail ("missing " ^ name)

val _ = (Meta.loadPath := String.tokens (fn c => c = #"\n")
            (let val input = TextIO.openIn (env "HHQUAL_PATHS")
                 val contents = TextIO.inputAll input
                 val _ = TextIO.closeIn input
             in contents end);
         Meta.loadPlan QualificationBootstrap.observe "Qualification";
         Meta.loadPlan QualificationBootstrap.observe "testutils";
         Meta.qquse (env "HHQUAL_ENTRY"))
  handle e => (TextIO.output (TextIO.stdErr, General.exnMessage e ^ "\n");
               OS.Process.exit OS.Process.failure)
