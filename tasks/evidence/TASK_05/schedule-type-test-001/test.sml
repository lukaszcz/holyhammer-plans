structure hhProver = struct
  datatype szs =
      SzsTheorem
    | SzsCounterSat
    | SzsSatisfiable
    | SzsGaveUp
    | SzsTimeout
    | SzsResourceOut
    | SzsInappropriate
    | SzsUnknown of string
    | RunFailure of string

  type slice =
    {prover : string, format : string, type_enc : string,
     lam_trans : string, nfacts : int, filter : string,
     extra_opts : string list, slice_size : int}

  type run_request =
    {timeout : int, format : string, problem : string, extra : string list,
     debug_dir : string option}

  type run_result =
    {szs : szs, used_axioms : string list option, time : real,
     version : string option, output_file : string}

  type running =
    {kill : unit -> unit,
     wait : unit -> run_result}

  type prover_config =
    {name : string,
     exec_names : string list,
     env_var : string,
     version_args : string list,
     parse_version : string -> string option,
     tested_versions : string list,
     supported_formats : string list,
     mk_command : string -> run_request -> string * string list,
     parse_output : string list -> szs * string list option,
     mono_instances : int option,
     slices : unit -> slice list,
     legacy : bool}

end
fun distinct_configs schedule =
  let
    fun collect _ [] = []
      | collect seen (((config : hhProver.prover_config), _) :: rest) =
          if List.exists (fn name => #name config = name) seen then
            collect seen rest
          else config :: collect (#name config :: seen) rest
  in
    collect [] schedule
  end

fun config n : hhProver.prover_config =
 {name=n, exec_names=[], env_var="", version_args=[],
  parse_version=fn _ => NONE, tested_versions=[], supported_formats=[],
  mk_command=fn _ => fn _ => ("",[]),
  parse_output=fn _ => (hhProver.SzsTheorem,NONE),
  mono_instances=NONE, slices=fn () => [], legacy=false};
val a = config "a"; val b = config "b";
val got = distinct_configs [(a,1),(b,2),(a,3)];
val names = map (fn (x : hhProver.prover_config) => #name x) got;
val _ = if names = ["a","b"] then print "PASS\n" else raise Fail "order";
