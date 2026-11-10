structure hhReadinessMetrics :> hhReadinessMetrics =
struct

datatype phase = Extraction | Conversion | Sparse | MePo | IO
               | Selector | Ranking
type timing =
  {phase : phase, calls : int, failures : int,
   inclusive : Time.time, exclusive : Time.time}
datatype validity = Valid | Invalid of phase list
type report =
  {timings : timing list, counters : (string * IntInf.int) list,
   validity : validity}
exception Cancelled
fun is_cancelled Cancelled = true | is_cancelled _ = false

type frame = {children : Time.time ref, valid : bool ref}
type scope =
  {clock : unit -> Time.time, cancelled : unit -> bool,
   stack : frame list ref, timings : timing list ref,
   counters : (string * IntInf.int) list ref, validity : validity ref}
val local_scope = ThreadLocal.new () : scope option ThreadLocal.t
fun current () = case ThreadLocal.get local_scope of
    SOME value => value
  | NONE => NONE

fun phase_name Extraction = "extraction"
  | phase_name Conversion = "conversion"
  | phase_name Sparse = "sparse_counts"
  | phase_name MePo = "mepo"
  | phase_name IO = "io"
  | phase_name Selector = "selector"
  | phase_name Ranking = "ranking"

fun valid_report ({validity, ...} : report) =
  case validity of Valid => true | Invalid _ => false
fun measurements_valid () = case current () of
    NONE => true
  | SOME {validity, ...} =>
      (case !validity of Valid => true | Invalid _ => false)

fun invalidate phases = case current () of
    NONE => ()
  | SOME {validity, stack, ...} =>
      (validity := Invalid (phases @ (case !validity of
          Valid => [] | Invalid old => old));
       List.app (fn ({valid, ...} : frame) => valid := false) (!stack))

(* Thread_Attributes.with_attributes assumes restoration cannot fail. Here
   an already captured action error also owns the restoration boundary. *)
fun choose (Exn.Exn error, _) = Exn.reraise error
  | choose (_, Exn.Exn error) = Exn.reraise error
  | choose (Exn.Res value, Exn.Res ()) = value

(* Retirement separates actual operation from failable diagnostic recording.
   A captured operation exception stays first, including fatal exceptions. *)
fun retire {operation, record} =
  let val result = Exn.capture operation ()
      val diagnostic = Exn.capture record result
  in choose (result, diagnostic) end

fun with_attributes attributes action =
  let
    val original = Thread_Attributes.get_attributes ()
    val entered = Exn.capture Thread_Attributes.set_attributes
      (Thread_Attributes.safe_interrupts attributes)
    val result = case entered of
        Exn.Res () => Exn.capture action original
      | Exn.Exn error => (invalidate []; Exn.Exn error)
    val restored = Exn.capture Thread_Attributes.set_attributes original
    val _ = case restored of Exn.Res () => () | _ => invalidate []
  in choose (result, restored) end

fun has_scope () = Option.isSome (current ())

fun checkpoint () = case current () of
    NONE => ()
  | SOME {cancelled, ...} => if cancelled () then raise Cancelled else ()

fun count name value = case current () of
    NONE => ()
  | SOME {counters, ...} =>
      let
        fun add [] = [(name, value)]
          | add ((old, amount) :: rest) =
              if old = name then (old, amount + value) :: rest
              else (old, amount) :: add rest
      in counters := add (!counters) end

fun current_counter name = case current () of
    NONE => 0
  | SOME {counters, ...} =>
      (case List.find (fn (key, _) => key = name) (!counters) of
           SOME (_, amount) => amount
         | NONE => 0)

fun measure_observing selected phase action = case current () of
    NONE => action ()
  | SOME {clock, stack, timings, ...} =>
      with_attributes Thread_Attributes.no_interrupts (fn original =>
      let
        (* Origin is explicit: observe only the diagnostic selected by this
           measurement, while retirement and interrupts remain protected.
           A faulty observer cannot replace the already selected diagnostic. *)
        fun notify error = ignore (Exn.capture selected error)
        fun restored run = with_attributes original (fn _ => run ())
        val parents = !stack
        val frame : frame = {children = ref Time.zeroTime, valid = ref true}
        val started = Exn.capture (fn () => (restored checkpoint;
          restored clock)) ()
        fun measured start =
          let
            val _ = stack := frame :: parents
            val result = Exn.capture (fn () => restored action) ()
            (* Detach the frame before every failable ending diagnostic. *)
            val _ = stack := parents
            val diagnostics = Exn.capture (fn () =>
              let
                val ended = restored clock
                val elapsed = Time.- (ended, start)
                val exclusive = Time.- (elapsed, !(#children frame))
                val failed = case result of Exn.Res _ => 0 | _ => 1
                val parent_time = case parents of [] => NONE
                  | parent :: _ => SOME
                      (parent, Time.+ (!(#children parent), elapsed))
                fun add [] =
                      [{phase = phase, calls = 1, failures = failed,
                        inclusive = elapsed, exclusive = exclusive}]
                  | add ((old : timing) :: rest) =
                      if #phase old = phase then
                        {phase = phase, calls = #calls old + 1,
                         failures = #failures old + failed,
                         inclusive = Time.+ (#inclusive old, elapsed),
                         exclusive = Time.+ (#exclusive old, exclusive)} ::
                          rest
                      else old :: add rest
                val totals = add (!timings)
              in
                if !(#valid frame) then
                  ((case parent_time of NONE => ()
                     | SOME (parent, time) => #children parent := time);
                   timings := totals)
                else invalidate [phase]
              end) ()
            val _ = case diagnostics of
                Exn.Res () => ()
              | _ => invalidate [phase]
            val _ = case (result, diagnostics) of
                (Exn.Res _, Exn.Exn error) => notify error
              | _ => ()
          in choose (result, diagnostics) end
      in
        case started of Exn.Res time => measured time
          | Exn.Exn error =>
              (invalidate [phase]; notify error; Exn.reraise error)
      end)

fun measure phase action = measure_observing (fn _ => ()) phase action

fun with_owner release action =
  with_attributes Thread_Attributes.no_interrupts (fn original =>
  let
    val owned = ref NONE
    val closed = ref false
    fun close () = with_attributes Thread_Attributes.no_interrupts (fn _ =>
      if !closed then () else
        (closed := true;
         case !owned of NONE => () | SOME resource => release resource))
    fun acquire operation =
      with_attributes Thread_Attributes.no_interrupts (fn _ =>
        if !closed then raise Fail "resource owner already retired" else
        case !owned of SOME _ => raise Fail "resource owner acquired twice"
          | NONE =>
              let val resource = operation () val _ = owned := SOME resource
              in resource end)
    val result = Exn.capture (fn () =>
      with_attributes original (fn _ => action (acquire, close))) ()
    val disposed = Exn.capture close ()
  in choose (result, disposed) end)

fun with_resource_observing selected phase {acquire, release} action =
  with_owner release (fn (register, close) =>
    let
      val resource = measure_observing selected phase
        (fn () => register acquire)
    in action (resource, close) end)

fun with_resource phase fields action =
  with_resource_observing (fn _ => ()) phase fields action

fun capture {clock, cancelled} action =
  let
    val original = Thread_Attributes.get_attributes ()
    val entered = Exn.capture Thread_Attributes.set_attributes
      Thread_Attributes.no_interrupts
    val previous = current ()
    fun zero phase : timing =
      {phase = phase, calls = 0, failures = 0,
       inclusive = Time.zeroTime, exclusive = Time.zeroTime}
    val phases = [Extraction, Conversion, Sparse, MePo, IO, Selector, Ranking]
    val names = ["base_hits", "base_misses", "base_reextractions",
      "base_feature_rows", "selector_feature_rows", "goal_feature_rows",
      "conversions", "selector_conversions", "goal_conversions",
      "bytes_read", "bytes_written"]
    val scope : scope =
      {clock = clock, cancelled = cancelled, stack = ref [],
       timings = ref (map zero phases), validity = ref Valid,
       counters = ref (map (fn name => (name, 0)) names)}
    val result = case entered of
        Exn.Exn error => (#validity scope := Invalid []; Exn.Exn error)
      | Exn.Res () => Exn.capture (fn () =>
          (ThreadLocal.set (local_scope, SOME scope);
           with_attributes original (fn _ => (checkpoint (); action ())))) ()
    val detached = Exn.capture (fn () =>
      ThreadLocal.set (local_scope, previous)) ()
    val restored = Exn.capture Thread_Attributes.set_attributes original
    val _ = case (detached, restored) of
        (Exn.Res (), Exn.Res ()) => ()
      | _ => #validity scope := Invalid []
    val final = case (result, detached, restored) of
        (Exn.Exn error, _, _) => Exn.Exn error
      | (_, Exn.Exn error, _) => Exn.Exn error
      | (_, _, Exn.Exn error) => Exn.Exn error
      | (value, _, _) => value
  in
    (final, {timings = rev (!(#timings scope)),
             counters = rev (!(#counters scope)),
             validity = !(#validity scope)})
  end

fun counter ({counters, ...} : report) name =
  case List.find (fn (key, _) => key = name) counters of
      SOME (_, value) => value
    | NONE => 0

end
