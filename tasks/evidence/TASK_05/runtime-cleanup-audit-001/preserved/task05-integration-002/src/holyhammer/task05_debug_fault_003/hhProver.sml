(* ========================================================================= *)
(* FILE          : hhProver.sml                                              *)
(* DESCRIPTION   : HolyHammer prover registry and output parsers             *)
(* ========================================================================= *)

structure hhProver :> hhProver =
struct

open aiLib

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

val trim = hhConfig.trim
val trim_left = hhConfig.trim_left

fun first_word s =
  case String.tokens Char.isSpace s of
      [] => ""
    | word :: _ => word

fun status_of_word word =
  case word of
      "Theorem" => SzsTheorem
    | "Unsatisfiable" => SzsTheorem
    | "CounterSatisfiable" => SzsCounterSat
    | "Satisfiable" => SzsSatisfiable
    | "GaveUp" => SzsGaveUp
    | "Unknown" => SzsGaveUp
    | "Incomplete" => SzsGaveUp
    | "Timeout" => SzsTimeout
    | "ResourceOut" => SzsResourceOut
    | "MemoryOut" => SzsResourceOut
    | "Forced" => SzsGaveUp
    | "User" => SzsGaveUp
    | "Inappropriate" => SzsInappropriate
    | other => SzsUnknown other

fun szs_name SzsTheorem = "Theorem"
  | szs_name SzsCounterSat = "CounterSatisfiable"
  | szs_name SzsSatisfiable = "Satisfiable"
  | szs_name SzsGaveUp = "GaveUp"
  | szs_name SzsTimeout = "Timeout"
  | szs_name SzsResourceOut = "ResourceOut"
  | szs_name SzsInappropriate = "Inappropriate"
  | szs_name (SzsUnknown text) = text
  | szs_name (RunFailure text) = "failure: " ^ text

fun szs_of_line line =
  let
    val marker = "SZS status "
    val (_, rest) = Substring.position marker (Substring.full line)
  in
    if Substring.isEmpty rest then NONE
    else
      let
        val word =
          first_word (Substring.string
            (Substring.triml (String.size marker) rest))
      in
        if word = "" then NONE else SOME (status_of_word word)
      end
  end

fun is_comment line =
  let val line' = trim_left line in
    String.isPrefix "#" line' orelse String.isPrefix "%" line'
  end

fun unescape_axiom raw =
  let
    val bare = trim raw
    val unquoted =
      if String.size bare >= 2 andalso String.sub (bare, 0) = #"'" andalso
         String.sub (bare, String.size bare - 1) = #"'" then
        String.substring (bare, 1, String.size bare - 2)
      else bare
    val name = unescape unquoted handle _ => unquoted
  in
    if String.isPrefix "thm." name then
      SOME (String.extract (name, String.size "thm.", NONE))
    else if String.isPrefix "thm" name then
      let
        val start = String.size "thm"
        fun digits index =
          if index < String.size name andalso
             Char.isDigit (String.sub (name, index)) then digits (index + 1)
          else index
        val stop = digits start
      in
        (* Monomorphic copies are thm2.<nickname>, thm3.<nickname>, ... .
           They replay the original theorem, so axioms_from_tstp's distinct
           pass deliberately collapses them with the thm.<nickname> line. *)
        if stop > start andalso stop < String.size name andalso
           String.sub (name, stop) = #"." then
          SOME (String.extract (name, stop + 1, NONE))
        else NONE
      end
    else NONE
  end

fun comma_at_top s =
  let
    fun loop i depth quoted =
      if i = String.size s then NONE
      else
        let val c = String.sub (s, i) in
          if quoted then
            if c = #"'" then
              if i + 1 < String.size s andalso String.sub (s, i + 1) = #"'"
              then loop (i + 2) depth true
              else loop (i + 1) depth false
            else loop (i + 1) depth true
          else if c = #"'" then loop (i + 1) depth true
          else if c = #"(" then loop (i + 1) (depth + 1) false
          else if c = #")" then loop (i + 1) (depth - 1) false
          else if c = #"," andalso depth = 0 then SOME i
          else loop (i + 1) depth false
        end
  in
    loop 0 0 false
  end

fun closing_paren s start =
  let
    fun loop i depth quoted =
      if i = String.size s then NONE
      else
        let val c = String.sub (s, i) in
          if quoted then
            if c = #"'" then
              if i + 1 < String.size s andalso String.sub (s, i + 1) = #"'"
              then loop (i + 2) depth true
              else loop (i + 1) depth false
            else loop (i + 1) depth true
          else if c = #"'" then loop (i + 1) depth true
          else if c = #"(" then loop (i + 1) (depth + 1) false
          else if c = #")" then
            if depth = 1 then SOME i else loop (i + 1) (depth - 1) false
          else loop (i + 1) depth false
        end
  in
    loop start 1 false
  end

fun file_names line =
  let
    val marker = "file("
    val marker_size = String.size marker
    fun find i names =
      if i + marker_size > String.size line then List.rev names
      else if String.substring (line, i, marker_size) = marker then
        let
          val start = i + marker_size
        in
          case closing_paren line start of
              NONE => List.rev names
            | SOME finish =>
              let
                val args = String.substring (line, start, finish - start)
                val name =
                  case comma_at_top args of
                      NONE => NONE
                    | SOME comma =>
                      unescape_axiom
                        (String.extract (args, comma + 1, NONE))
                val names' =
                  case name of NONE => names | SOME item => item :: names
              in
                find (finish + 1) names'
              end
        end
      else find (i + 1) names
  in
    find 0 []
  end

fun axiom_name line =
  let
    val open_paren = String.fields (fn c => c = #"(") line
  in
    case open_paren of
        _ :: rest =>
          (case String.fields (fn c => c = #",") (String.concat rest) of
               first :: second :: _ =>
                 if trim second = "axiom" then unescape_axiom first else NONE
             | _ => NONE)
      | [] => NONE
  end

val distinct = mk_sameorder_set String.compare

fun axioms_from_tstp lines =
  let
    val proof_lines = List.filter (not o is_comment) lines
    val from_files = distinct (List.concat (map file_names proof_lines))
  in
    if null from_files
    then distinct (List.mapPartial axiom_name proof_lines)
    else from_files
  end

val first_some = hhConfig.first_some

fun parse_tstp lines =
  let
    val status =
      case first_some szs_of_line lines of
          SOME result => result
        | NONE =>
            if List.exists (String.isSubstring "Time limit reached!") lines
            then SzsTimeout
            else RunFailure "no SZS status"
    val axioms = axioms_from_tstp lines
  in
    case status of
        SzsTheorem => (status, SOME axioms)
      | _ => (status, NONE)
  end

fun core_axioms lines =
  let
    fun old_core line =
      case String.fields (fn c => c = #"[") line of
          _ :: tail =>
            (case String.fields (fn c => c = #"]") (String.concat tail) of
                 names :: _ =>
                   List.mapPartial unescape_axiom
                     (String.fields (fn c => c = #",") names)
               | [] => [])
        | [] => []
    val szs_marker = "% SZS core "
    fun from_line line =
      let val stripped = trim_left line in
        if String.isPrefix "core" stripped then old_core stripped
        else if String.isPrefix szs_marker stripped then
          List.mapPartial unescape_axiom
            (String.tokens Char.isSpace
              (String.extract (stripped, String.size szs_marker, NONE)))
        else []
      end
  in
    distinct (List.concat (map from_line lines))
  end

fun parse_z3 lines =
  let
    val status =
      case first_some szs_of_line lines of
          SOME result => result
        | NONE =>
            if List.exists
                 (String.isSubstring "invalid command line option: -tptp") lines
            then RunFailure "Z3 executable does not support TPTP input"
            else RunFailure "no SZS status"
  in
    case status of
        SzsTheorem => (status, SOME (core_axioms lines))
      | _ => (status, NONE)
  end

fun version_after marker text =
  let
    val n = String.size marker
    fun find i =
      if i + n > String.size text then NONE
      else if String.substring (text, i, n) = marker then
        let val version = first_word (String.extract (text, i + n, NONE)) in
          if version = "" then NONE else SOME version
        end
      else find (i + 1)
  in
    find 0
  end

fun e_version output = version_after "E " output
fun vampire_version output = version_after "Vampire " output
fun zipperposition_version output = version_after "zipperposition " output

fun version_between left right text =
  let
    val left_size = String.size left
    fun seek index =
      if index + left_size > String.size text then NONE
      else if String.substring (text, index, left_size) = left then
        let
          val start = index + left_size
          fun finish cursor =
            if cursor = String.size text then NONE
            else if String.isPrefix right
              (String.extract (text, cursor, NONE)) then
              SOME (String.substring (text, start, cursor - start))
            else finish (cursor + 1)
        in
          finish start
        end
      else seek (index + 1)
  in
    seek 0
  end

fun z3_version output =
  case version_after "Z3 version " output of
      SOME version => SOME version
    | NONE => version_between "Z3tptp [" "]" output

fun same_slice (left : slice) (right : slice) =
  #prover left = #prover right andalso #format left = #format right andalso
  #type_enc left = #type_enc right andalso
  #lam_trans left = #lam_trans right andalso
  #nfacts left = #nfacts right andalso #filter left = #filter right andalso
  #extra_opts left = #extra_opts right andalso
  #slice_size left = #slice_size right

fun mk_slice prover (format, type_enc, lam_trans) nfacts extra_opts : slice =
  {prover = prover, format = format, type_enc = type_enc, lam_trans = lam_trans,
   nfacts = nfacts, filter = "knn", extra_opts = extra_opts,
   slice_size = 1}

fun mk_filtered_slice prover (format, type_enc, lam_trans) filter nfacts
    extra_opts : slice =
  {prover = prover, format = format, type_enc = type_enc,
   lam_trans = lam_trans, nfacts = nfacts, filter = filter,
   extra_opts = extra_opts, slice_size = 1}

fun slices prover entries () =
  map (fn (triple, nfacts, extra_opts) =>
    mk_slice prover triple nfacts extra_opts) entries

fun filtered_slices prover entries =
  map (fn (triple, filter, nfacts, extra_opts) =>
    mk_filtered_slice prover triple filter nfacts extra_opts) entries

(* Pinned E 3.2.5-ho, Vampire 5.0.1, and Zipperposition 2.1 smoke
   recordings validate these TPTP-3 dialect choices for every Phase 2 slice.
   E's --tstp-in and Zipperposition's --input tptp are base command options;
   Vampire alone requires its explicit TPTP input selector. *)
fun e_command executable {timeout, problem, extra, ...} =
  (executable,
   ["--auto-schedule", "--tstp-in", "--tstp-out", "-s",
    "--cpu-limit=" ^ Int.toString timeout, "--proof-object=1"] @
   extra @ [problem])

fun vampire_command executable {timeout, problem, extra, ...} =
  (executable,
   ["--mode", "portfolio", "--schedule", "casc",
    "--input_syntax", "tptp",
    "--proof", "tptp", "--output_axiom_names", "on", "-t",
    Int.toString timeout, "--input_file"] @ extra @ [problem])

fun zipperposition_command executable {timeout, problem, extra, ...} =
  (executable,
   ["--input", "tptp", "--output", "tptp", "--timeout",
    Int.toString timeout] @ extra @ [problem])

fun z3_command executable {timeout, problem, extra, ...} =
  if String.isSubstring "z3_tptp" (OS.Path.file executable) then
    (executable,
     ["-c", "-smt.pull_nested_quantifiers:true",
      "-t:" ^ Int.toString timeout] @ extra @ ["-file:" ^ problem])
  else
    (executable,
     ["-tptp", "DISPLAY_UNSAT_CORE=true", "ELIM_QUANTIFIERS=true",
      "PULL_NESTED_QUANTIFIERS=true", "-T:" ^ Int.toString timeout] @
     extra @ [problem])

val e_config : prover_config =
  {name = "e", exec_names = ["eprover-ho", "eprover"],
   env_var = "HOL4_EPROVER_EXECUTABLE", version_args = ["--version"],
   parse_version = e_version, tested_versions = ["3.2.5"],
   supported_formats = ["fof", "tf0", "tx0-", "th0"],
   mk_command = e_command,
   parse_output = parse_tstp, mono_instances = SOME 128,
   slices = fn () =>
     slices "e"
       [(("fof", "", ""), 128, []),
        (("fof", "", ""), 512, []),
        (("tx0-", "mono_native_fool", "lifting"), 128, []),
        (("th0", "mono_native_higher", "keep_lams"), 512, []),
        (* §4.7 substitution: E 3.2.5-ho rejects the generated TF0
           polymorphic proxy declaration used by combs_and_lifting.  TX0-
           preserves that lambda mode and is its parser-supported
           candidate. *)
        (("tx0-", "mono_native_fool", "combs_and_lifting"), 1024, [])] () @
     filtered_slices "e"
       [(("fof", "", ""), "mesh", 128, []),
        (("fof", "", ""), "mepo", 512, []),
        (("tx0-", "mono_native_fool", "lifting"), "mash", 128, [])],
   legacy = false}

val vampire_config : prover_config =
  {name = "vampire", exec_names = ["vampire"],
   env_var = "HOL4_VAMPIRE_EXECUTABLE", version_args = ["--version"],
   parse_version = vampire_version, tested_versions = ["5.0.1"],
   supported_formats = ["fof", "tf0", "tf1", "tx0", "th0", "th1"],
   mk_command = vampire_command,
   parse_output = parse_tstp, mono_instances = SOME 256,
   slices = fn () =>
     slices "vampire"
       [(("fof", "", ""), 96, []),
        (("fof", "", ""), 512, []),
        (("fof", "", ""), 32, []),
        (("fof", "", ""), 1024, []),
        (("tx0", "mono_native_fool", "lifting"), 96, []),
        (* §4.7 substitution: Vampire 5.0.1 rejects TF1 rank-1 type
           quantifiers (!>) as higher-order types.  TH0 is its next tested
           table candidate; this is a parser-equivalence correction, not a
           tuning change. *)
        (("th0", "mono_native_higher", "keep_lams"), 512, []),
        (("tx0", "mono_native_fool", "combs"), 512, [])] () @
     filtered_slices "vampire"
       [(("fof", "", ""), "mesh", 96, []),
        (("tx0", "mono_native_fool", "lifting"), "mesh", 512, []),
        (("fof", "", ""), "mepo", 1024, []),
        (("fof", "", ""), "mash", 256, [])],
   legacy = false}

val zipperposition_config : prover_config =
  {name = "zipperposition", exec_names = ["zipperposition"],
   env_var = "HOL4_ZIPPERPOSITION_EXECUTABLE", version_args = ["--version"],
   parse_version = zipperposition_version, tested_versions = ["2.1"],
   supported_formats = ["fof", "th1"],
   mk_command = zipperposition_command, parse_output = parse_tstp,
   mono_instances = NONE,
   slices = fn () =>
     slices "zipperposition"
       [(("fof", "", ""), 128, []),
        (("fof", "", ""), 512, []),
        (("th1", "mono_native_higher_fool", "keep_lams"), 128, []),
        (* §4.7 substitution: Zipperposition 2.1 rejects FOF guard proxy
           helpers as a prop/individual type clash.  Its legacy FOF/32
           candidate parses; this is a parser-equivalence correction. *)
        (("fof", "", ""), 32, [])] () @
     filtered_slices "zipperposition"
       [(("th1", "mono_native_higher_fool", "keep_lams"),
         "mesh", 128, [])],
   legacy = false}

val z3_config : prover_config =
  {name = "z3", exec_names = ["z3_tptp", "z3"],
   env_var = "HOL4_Z3_EXECUTABLE",
   version_args = ["--version"], parse_version = z3_version,
   tested_versions = ["4.11.2"], supported_formats = ["fof"],
   mk_command = z3_command,
   parse_output = parse_z3, mono_instances = NONE,
   slices = fn () => [], legacy = true}

val registry = ref
  [e_config, vampire_config, zipperposition_config, z3_config]

fun all () = !registry

fun lookup name =
  List.find (fn ({name = other, ...} : prover_config) => name = other)
    (!registry)

val _ = hhConfig.register_prover_validator (Option.isSome o lookup)

fun register (config : prover_config) =
  let val name = #name config in
    case lookup name of
        SOME _ => raise Fail ("duplicate HolyHammer prover: " ^ name)
      | NONE => registry := !registry @ [config]
  end

fun find_exec ({name, exec_names, env_var, ...} : prover_config) =
  hhConfig.find_exec_with_env name env_var exec_names

fun is_found config = Option.isSome (find_exec config)

fun default_provers () =
  map #name (List.filter (fn config =>
    not (#legacy config) andalso is_found config) (!registry))

fun elapsed started = Time.toReal (Time.- (Time.now (), started))

(* The Basis real timer follows wall time in Poly/ML.  The shim is loaded at
   use time so a saved heap never retains a stale foreign-library handle. *)
fun make_monotonic () =
  let
    val path = OS.Path.concat
      (OS.Path.concat (Globals.HOLDIR, "src/holyhammer"), "hhMonotonic.so")
    val library = Foreign.loadLibrary path
    val now = Foreign.buildCall0
      (Foreign.getSymbol library "hh_monotonic_seconds", (), Foreign.cDouble)
    fun read () =
      let val value = now () in
        if value < 0.0 orelse not (Real.isFinite value) then
          raise Fail "CLOCK_MONOTONIC unavailable"
        else value
      end
  in
    read
  end

fun with_mutex mutex f =
  let
    val attributes = Thread.getAttributes ()
    fun defer () = Thread.setAttributes
      [Thread.InterruptState Thread.InterruptDefer]
    fun restore () = Thread.setAttributes attributes
    val _ = defer ()
    val _ = (Mutex.lock mutex handle exn => (restore (); raise exn))
    val result =
      ((restore (); let val value = f ()
                    in defer (); value end) handle exn =>
        (defer (); Mutex.unlock mutex; restore (); raise exn))
    val _ = Mutex.unlock mutex
    val _ = restore ()
  in result end

val spawn_mutex = Mutex.mutex ()
val spawn_counter = ref 0

fun spawn_count () =
  with_mutex spawn_mutex (fn () => !spawn_counter)

fun reset_spawn_count () =
  with_mutex spawn_mutex (fn () => spawn_counter := 0)

fun note_spawn () =
  with_mutex spawn_mutex (fn () => spawn_counter := !spawn_counter + 1)

fun text_instream fd =
  let
    open Posix.IO
    val (flags, _) = getfl fd
    val reader = mkTextReader
      {fd = fd, name = "", initBlkMode = not (O.allSet (O.nonblock, flags))}
  in
    TextIO.mkInstream (TextIO.StreamIO.mkInstream (reader, ""))
  end

(* Basis readVec can wait despite O_NONBLOCK.  Use an actual nonblocking
   system call so EOF and an idle pipe are distinguished without waiting. *)
local
  val executable = Foreign.loadExecutable ()
  val read_call = Foreign.buildCall3
    (Foreign.getSymbol executable "read",
     (Foreign.cInt, Foreign.cPointer, Foreign.cLong), Foreign.cLong)
  fun find_errno [] = raise Fail "cannot locate C errno accessor"
    | find_errno (name :: names) =
        Foreign.getSymbol executable name handle _ => find_errno names
  val errno_location = Foreign.buildCall0
    (find_errno ["__errno_location", "__error", "___errno"],
     (), Foreign.cPointer)
  fun error_code () = Posix.Error.fromWord
    (SysWord.fromLargeWord
      (Word32.toLargeWord (Foreign.Memory.get32 (errno_location (), 0w0))))
in
  fun nonblocking_read fd size =
    let
      val buffer = Foreign.Memory.malloc (Word.fromInt size)
      fun read () =
        let val count = read_call
          (SysWord.toInt (Posix.FileSys.fdToWord fd), buffer, size)
        in
          if count >= 0 then
            SOME (Byte.bytesToString (Word8Vector.tabulate (count, fn index =>
              Foreign.Memory.get8 (buffer, Word.fromInt index))))
          else
            let val code = error_code () in
              if OS.errorName code = "EAGAIN" orelse
                 OS.errorName code = "EWOULDBLOCK" then NONE
              else if OS.errorName code = "EINTR" then read ()
              else raise OS.SysErr ("prover output read failed", SOME code)
            end
        end
    in
      (read () before Foreign.Memory.free buffer)
      handle exn => (Foreign.Memory.free buffer; raise exn)
    end
end

exception ProverReadFailure of exn
exception ProverStartTimeout of real

type process_result =
  {output : string, exec_failed : bool, killed : bool,
   deadline_expired : bool, truncated : bool, complete : bool,
   status : Posix.Process.exit_status, time : real}

(* A complete conclusive status survives a late kill or a bounded drain.
   Otherwise do not report a capped output as a complete prover answer. *)
fun classify_result parsed
    {exec_failed, killed, deadline_expired, truncated, complete, status} =
  case parsed of
      RunFailure message =>
        if exec_failed orelse status = Posix.Process.W_EXITSTATUS 0w127 then
          RunFailure "could not execute prover"
        else if truncated then RunFailure "prover output truncated"
        else if deadline_expired orelse killed then SzsTimeout
        else if not complete then RunFailure "prover output incomplete"
        else if status <> Posix.Process.W_EXITED andalso
                (message = "no SZS status" orelse message = "") then
          RunFailure "prover exited unsuccessfully"
        else RunFailure message
    | SzsUnknown _ =>
        if truncated then RunFailure "prover output truncated"
        else if deadline_expired orelse killed then SzsTimeout
        else if not complete then RunFailure "prover output incomplete"
        else parsed
    | value => value

(* Only complete newline-terminated records are safe to parse when capture
   ended without EOF; a cut status or axiom name must never become proof data.
     *)
fun output_lines output complete =
  let val lines = String.fields (fn c => c = #"\n") output in
    if complete then lines
    else case List.rev lines of [] => [] | _ :: rest => List.rev rest
  end

(* EOF after termination can still follow only a prefix of a proof. *)
fun complete_axioms {complete, killed, deadline_expired, truncated, status}
    axioms =
  if status = Posix.Process.W_EXITED andalso complete andalso
     not killed andalso not deadline_expired andalso not truncated then axioms
  else NONE

type process_running =
  {kill : unit -> unit,
   wait : unit -> process_result}

fun is_esrch error = OS.errorName error = "ESRCH"

(* pipe(2) and fork(2) are separate operations in the Basis interface.  Keep
   that setup window serial so a concurrent child cannot inherit a pipe
   before its close-on-exec flags have been installed. *)
val fork_mutex = Mutex.mutex ()

fun start_process_cancel path args limit is_cancelled : process_running =
  with_mutex fork_mutex
  (fn () =>
  let
    val owned = ref ([] : Posix.FileSys.file_desc list)
    val child_pid = ref (NONE : Posix.Process.pid option)
    val abandoned = ref false
    val handed_off = ref false
    val finish_reader = ref (fn () => ())
    val retire_setup = ref (fn () => ())
    val reader_fd = ref (NONE : Posix.FileSys.file_desc option)
    fun own fd = (owned := fd :: !owned; fd)
    fun close_owned fd =
      (owned := List.filter (fn other => other <> fd) (!owned);
       Posix.IO.close fd)
    fun cleanup_setup exn =
      let
        val _ = abandoned := true
        val _ = !retire_setup ()
        val _ = case !child_pid of
            NONE => ()
          | SOME pid =>
              ((Posix.Process.kill (Posix.Process.K_GROUP pid,
                                    Posix.Signal.kill) handle _ => ());
               (Posix.Process.kill (Posix.Process.K_PROC pid,
                                    Posix.Signal.kill) handle _ => ()))
        val _ = (!finish_reader () handle _ => ())
        val _ = List.app (fn fd =>
          if SOME fd = !reader_fd then () else (Posix.IO.close fd handle _ =>
            ()))
          (!owned)
        val _ = case !child_pid of
            NONE => ()
          | SOME pid => (ignore (Posix.Process.waitpid
                                   (Posix.Process.W_CHILD pid, []))
                         handle _ => ())
      in raise exn end
    fun setup () =
    let
    val monotonic = make_monotonic ()
    val started = monotonic ()
    fun process_elapsed () = monotonic () - started
    val environment = Posix.ProcEnv.environ ()
    val arguments = path :: args
    val execute = (path, arguments, environment)
    val child_group = {pid = NONE, pgid = NONE}
    val exec_failure : Word8.word = 0w127
    val {infd = read_raw, outfd = write_raw} = Posix.IO.pipe ()
    val read_fd = own read_raw
    val write_fd = own write_raw
    val {infd = error_read_raw, outfd = error_write_raw} = Posix.IO.pipe ()
    val error_read_fd = own error_read_raw
    val error_write_fd = own error_write_raw
    val close_on_exec = Posix.IO.FD.flags [Posix.IO.FD.cloexec]
    val _ = List.app (fn fd => Posix.IO.setfd (fd, close_on_exec))
      [read_fd, write_fd, error_read_fd, error_write_fd]
    val error_byte = Word8Vector.fromList [0w1]
    val error_slice = Word8VectorSlice.full error_byte
    val stdout_dup = {old = write_fd, new = Posix.FileSys.stdout}
    val stderr_dup = {old = write_fd, new = Posix.FileSys.stderr}
    (* Keep this branch to syscalls over values forced above.  In
       particular, it must not allocate or acquire a runtime lock between
       fork and exec: this is the safe fork pattern in threaded Poly/ML. *)
    fun child () =
      ((Posix.ProcEnv.setpgid child_group;
        Posix.IO.dup2 stdout_dup;
        Posix.IO.dup2 stderr_dup;
        Posix.IO.close read_fd;
        Posix.IO.close write_fd;
        Posix.IO.close error_read_fd;
        Posix.Process.exece execute)
       handle _ =>
         ((ignore (Posix.IO.writeVec (error_write_fd, error_slice))
           handle _ => ());
          Posix.Process.exit exec_failure))
  in
    case Posix.Process.fork () of
        NONE => child ()
      | SOME pid =>
      let
        val _ = child_pid := SOME pid
        val _ = note_spawn ()
        (* The child also calls setpgid.  Doing it here closes the race in
           which a caller kills immediately after run_async returns. *)
        val _ =
          (Posix.ProcEnv.setpgid {pid = SOME pid, pgid = SOME pid}
           handle OS.SysErr _ => ())
        val _ = close_owned write_fd
        val _ = close_owned error_write_fd
        fun nonblock fd =
          let val (flags, _) = Posix.IO.getfl fd in
            Posix.IO.setfl (fd, Posix.IO.O.flags [flags, Posix.IO.O.nonblock])
          end
        val _ = nonblock error_read_fd
        val _ = nonblock read_fd
        fun await_exec () =
          if is_cancelled () then raise Thread.Interrupt
          else case nonblocking_read error_read_fd 1 of
              SOME bytes => bytes <> ""
            | NONE =>
                if process_elapsed () >= limit then
                  raise ProverStartTimeout (process_elapsed ())
                else (OS.Process.sleep (Time.fromMilliseconds 20); await_exec
                  ())
        val exec_failed = await_exec () before close_owned error_read_fd
        val chunks = ref ([] : string list)
        val reader_error = ref (NONE : exn option)
        val watchdog_error = ref (NONE : exn option)
        val state_mutex = Mutex.mutex ()
        val wait_mutex = Mutex.mutex ()
        val reader_done = ref false
        val process_done = ref false
        val reaped_status = ref
          (NONE : (Posix.Process.pid * Posix.Process.exit_status) option)
        val was_killed = ref false
        val deadline_expired = ref false
        val truncated = ref false
        val eof_seen = ref false
        val waited = ref (NONE : process_result option)
        fun state f = with_mutex state_mutex f
        val _ = retire_setup := (fn () => state (fn () => process_done := true))
        fun signal_group () =
          state (fn () =>
            if !process_done orelse !was_killed then ()
            else
              let
                val signalled =
                  ((Posix.Process.kill
                      (Posix.Process.K_GROUP pid, Posix.Signal.kill);
                    true)
                   handle exn as OS.SysErr (_, SOME error) =>
                     if is_esrch error then false else raise exn)
              in
                if signalled then was_killed := true else ()
              end)
        fun signal_deadline () =
          (state (fn () => deadline_expired := true); signal_group ())
        val reader_gate = Mutex.mutex ()
        fun read_stdout () =
          let
            val _ = Mutex.lock reader_gate
            val _ = Mutex.unlock reader_gate
            (* Keep already queued output, but bound a live escaped writer. *)
            fun drain deadline remaining =
              if remaining <= 0 orelse monotonic () >= deadline then
                state (fn () => truncated := true)
              else case nonblocking_read read_fd (Int.min (8192, remaining)) of
                  NONE => ()
                | SOME "" => state (fn () => eof_seen := true)
                | SOME chunk =>
                    (chunks := chunk :: !chunks;
                     drain deadline (remaining - size chunk))
            fun finish_drain () = drain (monotonic () + 0.25) 1048576
            fun loop () =
              if !abandoned then ()
              else if process_elapsed () >= limit then
                (signal_deadline (); finish_drain ())
              else case nonblocking_read read_fd 8192 of
                  NONE =>
                    if state (fn () => !was_killed) then finish_drain ()
                    else (OS.Process.sleep (Time.fromMilliseconds 20); loop ())
                | SOME "" => state (fn () => eof_seen := true)
                | SOME chunk => (chunks := chunk :: !chunks; loop ())
            val outcome = (loop (); NONE) handle exn => SOME exn
            val _ = (Posix.IO.close read_fd handle _ => ())
          in
            state (fn () => (reader_error := outcome; reader_done := true))
          end
        val reader_started = ref false
        val reader_token = SOME read_fd
        fun join_reader () =
          if not (!reader_started) orelse state (fn () => !reader_done) then ()
          else (OS.Process.sleep (Time.fromMilliseconds 20); join_reader ())
        val _ = finish_reader := join_reader
        val _ = Mutex.lock reader_gate
        val _ =
          ((let
              val _ = (Thread.fork (read_stdout, []); ())
              val _ = reader_started := true
              val _ = reader_fd := reader_token
              val _ = owned := []
            in Mutex.unlock reader_gate end)
           handle exn => (Mutex.unlock reader_gate; raise exn))
        fun watchdog () =
          if !abandoned orelse state (fn () => !process_done orelse
            !was_killed) then ()
          else if process_elapsed () >= limit then signal_deadline ()
          else
            (OS.Process.sleep (Time.fromMilliseconds 20);
             watchdog ())
        fun guarded_watchdog () =
          watchdog () handle exn =>
            (state (fn () => watchdog_error := SOME exn);
             signal_group () handle _ => ())
        val _ = Thread.fork (guarded_watchdog, [])
        fun await_reader () =
          if state (fn () => !reader_done) then ()
          else
            (if process_elapsed () >= limit then signal_deadline () else ();
             OS.Process.sleep (Time.fromMilliseconds 20);
             await_reader ())
        (* Reap and retire the process group under the same state lock used
           by signal_group.  Defer interruption until the status is recorded;
           the nonblocking wait never holds that lock while waiting. *)
        fun reap () =
          let
            val attributes = Thread.getAttributes ()
            val _ = Thread.setAttributes
              [Thread.InterruptState Thread.InterruptDefer]
            fun restore () = Thread.setAttributes attributes
            fun step () = state (fn () =>
              case !reaped_status of
                  result as SOME _ => result
                | NONE =>
                    (case (Posix.Process.waitpid_nh
                             (Posix.Process.W_CHILD pid, [])
                           handle exn as OS.SysErr (_, SOME error) =>
                             if OS.errorName error = "EINTR" then NONE
                             else raise exn) of
                         NONE => NONE
                       | result as SOME _ =>
                           (reaped_status := result;
                            process_done := true; result)))
            val next = (step () handle exn => (restore (); raise exn))
            val _ = restore ()
          in
            case next of SOME (_, status) => status
              | NONE => (OS.Process.sleep (Time.fromMilliseconds 20); reap ())
          end
        fun finish () =
          let
            val _ = await_reader ()
            val _ = case state (fn () => !reader_error) of
                NONE => ()
              | SOME Thread.Interrupt => raise Thread.Interrupt
              | SOME exn => raise ProverReadFailure exn
            val _ = case state (fn () => !watchdog_error) of
                NONE => () | SOME exn => raise exn
            val status = reap ()
            val result =
              {output = String.concat (List.rev (!chunks)),
               exec_failed = exec_failed,
               killed = state (fn () => !was_killed),
               deadline_expired = state (fn () => !deadline_expired),
               truncated = state (fn () => !truncated),
               complete = state (fn () => !eof_seen),
               status = status, time = process_elapsed ()}
          in
            result
          end
        fun cleanup exn =
          let
            val attributes = Thread.getAttributes ()
            val synchronous =
              [Thread.InterruptState Thread.InterruptDefer,
               Thread.EnableBroadcastInterrupt true]
            val _ = Thread.setAttributes synchronous
            val _ = (signal_group () handle _ => ())
            val _ = (await_reader () handle _ => ())
            val _ = (ignore (reap ()) handle _ => ())
            val _ = state (fn () => process_done := true)
            val _ = Thread.setAttributes attributes
          in
            raise exn
          end
        fun wait () =
          with_mutex wait_mutex (fn () =>
            case !waited of
                SOME result => result
              | NONE =>
                  let
                    val result = finish () handle exn => cleanup exn
                    val _ = waited := SOME result
                  in
                    result
                  end)
        (* Retain ownership even if an asynchronous interruption lands between
           returning the handle and its caller recording it.  The ordinary
           waiter still reaps promptly; an unclaimed handle is reaped at its
           original deadline. *)
        fun guardian () =
          if !abandoned orelse state (fn () => !process_done) then ()
          else if !handed_off andalso process_elapsed () >= limit then
            (ignore (wait ()) handle _ => ())
          else (OS.Process.sleep (Time.fromMilliseconds 20); guardian ())
        fun guarded_guardian () =
          guardian () handle _ =>
            if not (!handed_off) then ()
            else ((signal_group () handle _ => ());
                  (ignore (wait ()) handle _ => ()))
        val _ = Thread.fork (guarded_guardian, [])
      in
        {kill = signal_group, wait = wait}
      end
    end
    val attributes = Thread.getAttributes ()
    val _ = Thread.setAttributes
      [Thread.InterruptState Thread.InterruptDefer,
       Thread.EnableBroadcastInterrupt true]
    fun restore () = Thread.setAttributes attributes
  in
    ((let
        val running = setup ()
        val _ = restore ()
        val _ = handed_off := true
        val _ = owned := []
        val _ = child_pid := NONE
      in running end)
     handle exn =>
       (Thread.setAttributes
          [Thread.InterruptState Thread.InterruptDefer,
           Thread.EnableBroadcastInterrupt true];
        (if !handed_off then (restore (); raise exn)
         else (cleanup_setup exn handle saved => (restore (); raise saved)))))
  end)

fun start_process path args limit =
  start_process_cancel path args limit (fn () => false)

fun read_process path args limit =
  #wait (start_process path args limit) ()

fun warn_untested name path version =
  TextIO.output (TextIO.stdErr,
    "HolyHammer: " ^ name ^ " at " ^ path ^ " has untested version " ^
    version ^ "\n")

(* Bound stranded workers if the kernel cannot interrupt an I/O operation. *)
val owned_slots_mutex = Mutex.mutex ()
val owned_slots = ref 0
val owned_workers = ref 0
val owned_slot_limit = 16
val owned_queue_limit = 64
fun acquire_owned_slot () = with_mutex owned_slots_mutex (fn () =>
  if !owned_slots >= owned_queue_limit then false
  else (owned_slots := !owned_slots + 1; true))
fun release_owned_slot () = with_mutex owned_slots_mutex
  (fn () => owned_slots := !owned_slots - 1)
fun acquire_owned_worker () = with_mutex owned_slots_mutex (fn () =>
  if !owned_workers >= owned_slot_limit then false
  else (owned_workers := !owned_workers + 1; true))
fun release_owned_worker () = with_mutex owned_slots_mutex
  (fn () => owned_workers := !owned_workers - 1)

(* Cancellation publishes a fallback immediately while the owner retains the
   child until reap.  A slot remains occupied if the kernel cannot complete
   I/O, so repeated failures cannot create unbounded detached workers. *)
datatype 'a owned_result = OwnedValue of 'a | OwnedError of exn

fun owned_async cancel_fallback early_cancel limit work =
  let
    val mutex = Mutex.mutex ()
    val cancelled = ref false
    val cancel_time = ref (NONE : real option)
    val clock = make_monotonic ()
    val deadline = clock () + Real.max (0.0, limit)
    val deadline_active = ref true
    val active = ref (NONE : process_running option)
    val result = ref NONE
    val finished = ref false
    fun state f = with_mutex mutex f
    fun is_cancelled () = state (fn () => !cancelled)
    fun disarm_deadline () = state (fn () => deadline_active := false)
    fun start path args child_limit =
      let
        val _ = if is_cancelled () then raise Thread.Interrupt else ()
        val process = start_process_cancel path args child_limit is_cancelled
        val stop = state (fn () => (active := SOME process; !cancelled))
        val _ = if stop then #kill process () else ()
      in process end
    fun finish value =
      (release_owned_slot ();
       state (fn () =>
         (case !result of NONE => result := SOME value | SOME _ => ();
          finished := true)))
    val admitted = acquire_owned_slot ()
    val _ =
      if not admitted then state (fn () =>
        (result := SOME (OwnedError (Fail "prover owner capacity exhausted"));
         finished := true))
      else
        (Thread.fork (fn () =>
          (Thread.setAttributes
             [Thread.InterruptState Thread.InterruptDefer,
              Thread.EnableBroadcastInterrupt false];
           let
             fun await_worker () =
               if is_cancelled () orelse clock () >= deadline then false
               else if acquire_owned_worker () then true
               else (OS.Process.sleep (Time.fromMilliseconds 20);
                     await_worker ())
             fun execute () =
               if await_worker () then
                 let
                   val value =
                     ((if is_cancelled () orelse clock () >= deadline then
                         OwnedValue cancel_fallback
                       else OwnedValue
                         (work is_cancelled start disarm_deadline))
                      handle exn => OwnedError exn)
                   val _ = release_owned_worker ()
                 in value end
               else OwnedValue cancel_fallback
           in finish (execute () handle exn => OwnedError exn) end), []); ())
        handle exn => (release_owned_slot (); raise exn)
    fun kill () =
      let
        val process = state (fn () =>
          (cancelled := true;
           if Option.isSome (!cancel_time) then ()
           else cancel_time := SOME (clock ());
           if early_cancel then
             (case !result of NONE => result := SOME (OwnedValue
               cancel_fallback)
                              | SOME _ => ())
           else ();
           !active))
      in case process of NONE => () | SOME value => #kill value () end
    (* Decide expiry under the same lock as disarm_deadline.  A waiter may
       have observed an old deadline flag before the worker disarmed it. *)
    fun expire () =
      let
        val (expired, process) = state (fn () =>
          if !deadline_active andalso not (!cancelled) andalso
             not (Option.isSome (!result)) andalso clock () >= deadline then
            (cancelled := true; cancel_time := SOME (clock ());
             if early_cancel then result := SOME (OwnedValue cancel_fallback)
             else ();
             (true, !active))
          else (false, NONE))
        val _ = if expired then
          (case process of NONE => () | SOME value => #kill value ()) else ()
      in expired end
    (* An uninterruptible kernel operation may outlive this bounded join; its
       owner retains the process and slot until it really exits. *)
    fun join () =
      let
        val until = clock () + 1.0
        fun loop () =
          if state (fn () => !finished) orelse clock () >= until then ()
          else (OS.Process.sleep (Time.fromMilliseconds 20); loop ())
      in loop () end
    fun wait_loop () =
      case state (fn () => (!result, !cancel_time, !deadline_active)) of
          (SOME (OwnedValue value), _, _) => value
        | (SOME (OwnedError exn), _, _) => raise exn
        | (NONE, SOME at, _) =>
            if clock () - at >= 1.0 then
              (state (fn () =>
                case !result of NONE => result := SOME (OwnedValue
                  cancel_fallback)
                              | _ => ()); wait_loop ())
            else (OS.Process.sleep (Time.fromMilliseconds 20); wait_loop ())
        | (NONE, NONE, _) =>
            if expire () then wait_loop ()
            else (OS.Process.sleep (Time.fromMilliseconds 20); wait_loop ())
    fun wait () = wait_loop () handle Thread.Interrupt =>
      Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
        (fn _ => (kill (); join (); raise Thread.Interrupt))
  in {kill = kill, wait = wait, join = join} end

type probe_info =
  {path : string, version : string option, tested : bool,
   identity : string option}
type probe_running = {kill : unit -> unit, wait : unit -> probe_info option}
type identity_running = {kill : unit -> unit, wait : unit -> string option}

(* The regular-file check and read run in the owned child, so even a FIFO
   substitution or a blocked filesystem cannot trap the scheduler thread. *)
fun fingerprint_owned start path limit =
  let
    val script =
      "test -f \"$1\" || exit 1; " ^
      "if [ -x /usr/bin/sha256sum ]; then exec /usr/bin/sha256sum < \"$1\"; " ^
      "elif [ -x /usr/bin/shasum ]; then exec /usr/bin/shasum -a \
        \256 < \"$1\"; " ^
      "else exit 1; fi"
    val process = start "/bin/sh" ["-c", script, "hh-digest", path] limit
    val {output, killed, deadline_expired, complete, status, ...} = #wait
      process ()
    val words = String.tokens Char.isSpace output
    fun hex c = Char.isDigit c orelse (#"a" <= c andalso c <= #"f") orelse
                (#"A" <= c andalso c <= #"F")
  in
    case words of
        digest :: _ =>
          if not killed andalso not deadline_expired andalso complete andalso
             status = Posix.Process.W_EXITED andalso size digest = 64 andalso
             List.all hex (String.explode digest) then SOME digest else NONE
      | [] => NONE
  end

fun identity_async path limit : identity_running =
  let val owner = owned_async NONE true limit (fn cancelled => fn start
    => fn _ =>
        ((if cancelled () then NONE else fingerprint_owned start path limit)
         handle ProverStartTimeout _ => NONE | ProverReadFailure _ => NONE
              | OS.SysErr _ => NONE | IO.Io _ => NONE))
  in {kill = #kill owner, wait = #wait owner} end

fun probe_async_owned (config : prover_config) limit fingerprint =
  owned_async NONE true limit (fn cancelled => fn start => fn _ =>
    let
      val clock = make_monotonic ()
      val deadline = clock () + limit
      fun remaining () = Real.max (0.001, deadline - clock ())
      fun identity path = if fingerprint andalso not (cancelled ()) andalso
                             clock () < deadline then
          fingerprint_owned start path (remaining ()) else NONE
    in
      case find_exec config of
          NONE => NONE
        | SOME path =>
            let
              val initial_identity = identity path
              val _ = if cancelled () orelse clock () >= deadline then
                        raise Thread.Interrupt else ()
              val process = start path (#version_args config) (remaining ())
              val {output, killed, deadline_expired, complete, ...} = #wait
                process ()
              val version = if killed orelse deadline_expired orelse not
                complete
                            then NONE else (#parse_version config output)
              val tested = case version of NONE => false
                | SOME text => List.exists (fn prefix =>
                    String.isPrefix prefix text) (#tested_versions config)
              val _ = case version of SOME text => if tested then ()
                else warn_untested (#name config) path text
                | NONE => warn_untested (#name config) path "unknown"
              val after = identity path
              val identity = if initial_identity = after then initial_identity
                             else NONE
            in SOME {path = path, version = version, tested = tested,
                     identity = identity} end
    end handle ProverStartTimeout _ => NONE | ProverReadFailure _ => NONE
             | OS.SysErr _ => NONE | IO.Io _ => NONE)

fun probe_async config limit fingerprint : probe_running =
  let val owner = probe_async_owned config limit fingerprint
  in {kill = #kill owner, wait = #wait owner} end

fun probe config =
  let
    val owner = probe_async_owned config 7.0 false
    val found = #wait owner ()
  in
    case found of NONE => NONE
      | SOME {path, version, tested, ...} =>
          SOME {path = path, version = version, tested = tested}
  end

(* Reserve the output name atomically: different HOL processes can share
   a debug directory, so a prior existence check is not sufficient. *)
val output_mutex = Mutex.mutex ()
val output_counter = ref 0

fun next_output_number () =
  with_mutex output_mutex (fn () =>
    (output_counter := !output_counter + 1; !output_counter))

fun save_output directory name contents =
  let
    val _ = hhConfig.ensure_dir directory
    fun reserve () =
      let
        val path = OS.Path.concat
          (directory, name ^ "-" ^ Int.toString (next_output_number ()) ^
            ".out")
        val fd = Posix.FileSys.createf
          (path, Posix.FileSys.O_WRONLY,
           Posix.FileSys.O.flags [Posix.FileSys.O.excl],
           Posix.FileSys.S.flags
             [Posix.FileSys.S.irusr, Posix.FileSys.S.iwusr,
              Posix.FileSys.S.irgrp, Posix.FileSys.S.iwgrp,
              Posix.FileSys.S.iroth, Posix.FileSys.S.iwoth])
      in
        (path, fd)
      end
      handle exn as OS.SysErr (_, SOME error) =>
        if error = Posix.Error.exist then reserve () else raise exn
    val bytes = Byte.stringToBytes contents
  in
    (* Defer asynchronous interrupts until the descriptor has been closed and
       any incomplete file removed.  Allocate the byte vector before creating
       the file, so allocation failure cannot leave an empty reservation. *)
    (hhDebugFault.enable_interrupts ();
    hhDebugFault.checkpoint "before";
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts (fn _ =>
      let
        val (path, fd) = reserve ()
        val _ = hhDebugFault.checkpoint "reserved"
        fun write offset =
          if offset = Word8Vector.length bytes then ()
          else
            let
              val _ = hhDebugFault.checkpoint "writing"
              val count = hhDebugFault.writeVec
                (fd, Word8VectorSlice.slice (bytes, offset, NONE))
              val _ = hhDebugFault.checkpoint "written"
            in
              if count <= 0 then raise Fail "short debug output write"
              else write (offset + count)
            end
        fun remove () = OS.FileSys.remove path handle OS.SysErr _ => ()
        val _ = (write 0 handle exn =>
          ((Posix.IO.close fd handle OS.SysErr _ => ()); remove (); raise exn))
        (* A failed close may already have released the descriptor; do not
           retry it, since another thread could have reused its number. *)
        val _ = (hhDebugFault.close fd handle exn => (remove (); raise exn))
      in
        path
      end))
  end

fun missing_prover name =
  "HolyHammer prover '" ^ name ^
  "' was not found; install it with tools/download-provers"

fun completed result : running =
  {kill = fn () => (), wait = fn () => result}

fun run_async_command (config : prover_config)
    ({version, ...} : probe_info) request (path, args) =
  let
    val cancelled = {szs = SzsTimeout, used_axioms = NONE, time = 0.0,
                     version = version, output_file = ""}
    fun work is_cancelled start disarm_deadline =
      let
        val process = start path args (Real.fromInt (#timeout request) + 2.0)
        val {output, exec_failed, killed, deadline_expired,
             truncated, complete, status, time} = #wait process ()
        val _ = disarm_deadline ()
        val (parsed, parsed_axioms) = #parse_output config
          (output_lines output complete)
        val used_axioms = complete_axioms
          {complete = complete, killed = killed, deadline_expired =
            deadline_expired,
           truncated = truncated, status = status} parsed_axioms
        val szs = classify_result parsed
          {exec_failed = exec_failed, killed = killed, deadline_expired =
            deadline_expired,
           truncated = truncated, complete = complete, status = status}
        val output_file = case #debug_dir request of NONE => ""
          | SOME directory => save_output directory (#name config) output
      in
        {szs = szs, used_axioms = used_axioms, time = time,
         version = version, output_file = output_file}
      end
      handle Thread.Interrupt =>
        if is_cancelled () then cancelled else raise Thread.Interrupt
           | ProverStartTimeout duration =>
        {szs = SzsTimeout, used_axioms = NONE, time = duration,
         version = version, output_file = ""}
           | ProverReadFailure _ =>
        {szs = RunFailure "could not read prover output", used_axioms = NONE,
         time = 0.0, version = version, output_file = ""}
           | OS.SysErr _ =>
        {szs = RunFailure "could not execute prover", used_axioms = NONE,
         time = 0.0, version = version, output_file = ""}
           | IO.Io _ =>
        {szs = RunFailure "could not execute prover", used_axioms = NONE,
         time = 0.0, version = version, output_file = ""}
    val owner = owned_async cancelled false
      (Real.fromInt (#timeout request) + 2.0) work
  in {kill = #kill owner, wait = #wait owner} end

fun run_async_probed config (descriptor : probe_info) request =
  run_async_command config descriptor request
    (#mk_command config (#path descriptor) request)

fun run_async (config : prover_config) request =
  let
    val owner = probe_async_owned config 7.0 false
    val found = #wait owner ()
  in
    case found of
        NONE => completed {szs = RunFailure (missing_prover (#name config)),
                           used_axioms = NONE, time = 0.0,
                           version = NONE, output_file = ""}
      | SOME descriptor => run_async_probed config descriptor request
  end
  handle ProverReadFailure _ =>
    completed {szs = RunFailure "could not read prover version", used_axioms =
      NONE,
               time = 0.0, version = NONE, output_file = ""}

fun run config request = #wait (run_async config request) ()

end
