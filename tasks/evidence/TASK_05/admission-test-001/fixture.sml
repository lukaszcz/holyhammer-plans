structure Mutex = Thread.Mutex;
structure Thread = Thread.Thread;
structure Thread_Attributes = struct
 val no_interrupts = [Thread.InterruptState Thread.InterruptDefer]
 fun with_attributes attrs f = let val old=Thread.getAttributes ()
   val _=Thread.setAttributes attrs in
   (f () before Thread.setAttributes old)
   handle e => (Thread.setAttributes old; raise e) end
end;
fun make_monotonic () = fn () => Time.toReal (Time.now ());
type process_running = {kill : unit -> unit};
fun start_process_cancel _ _ _ _ : process_running = {kill = fn () => ()};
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

fun owned_async fallback cancel_fallback early_cancel limit work =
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
      (state (fn () =>
         (case !result of NONE => result := SOME value | SOME _ => ();
          finished := true));
       release_owned_slot ())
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
                       else OwnedValue (work is_cancelled start disarm_deadline))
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

val gate = Mutex.mutex (); val released = ref false; val entered = ref 0;
fun locked f = with_mutex gate f;
fun work _ _ _ = (locked (fn () => entered := !entered + 1);
 let fun loop () = if locked (fn () => !released) then 7
                   else (OS.Process.sleep (Time.fromMilliseconds 5); loop ())
 in loop () end);
fun make () = owned_async ~2 ~1 false 10.0 work;
fun until f n = if f () then () else if n=0 then raise Fail "barrier timeout"
 else (OS.Process.sleep (Time.fromMilliseconds 10); until f (n-1));
val handles = List.tabulate (24, fn _ => make ());
val _ = until (fn () => locked (fn () => !entered = 16)) 300;
val _ = if !owned_slots = 24 andalso !owned_workers = 16 then ()
        else raise Fail "admission bounds";
val queued = List.nth (handles, 23); val _ = #kill queued ();
val _ = if #wait queued () = ~1 then () else raise Fail "queued cancel";
val _ = locked (fn () => released := true);
val values = map (fn h => #wait h ()) handles;
val _ = if length (List.filter (fn x => x=7) values) = 23 then ()
        else raise Fail "queued workers";
val _ = until (fn () => !owned_slots=0 andalso !owned_workers=0) 300;
val _ = locked (fn () => (released := false; entered := 0));
val saturated = List.tabulate (64, fn _ => make ());
val _ = until (fn () => locked (fn () => !entered = 16)) 300;
val overflow = make ();
val overflow_ok = ((ignore (#wait overflow ()); false)
                   handle Fail msg => msg = "prover owner capacity exhausted");
val _ = if overflow_ok then () else raise Fail "overflow";
val _ = locked (fn () => released := true);
val _ = List.app (fn h => ignore (#wait h ())) saturated;
val _ = until (fn () => !owned_slots=0 andalso !owned_workers=0) 300;
val _ = print "PASS: bounded queue, cancellation, release and overflow\n";
