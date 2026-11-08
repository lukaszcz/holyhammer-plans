#!/usr/bin/env python3
"""Generate private benchmark-only incremental timers; never edit product files.

No resulting timer is authorized for a run until the loader/observer coverage
and accounting are independently reviewed. A missing source pattern fails
closed instead of silently omitting work.
"""
from pathlib import Path
import argparse


def once(text, old, new):
    if text.count(old) != 1:
        raise ValueError('instrumentation source pattern missing or ambiguous: '+old[:100])
    return text.replace(old,new,1)


def reader(sig, sml):
    sig=once(sig,'  val bootstrap_names : unit -> string list\n',
'''  val benchmark_begin_bootstrap : unit -> unit
  val benchmark_incremental : unit ->
    {prepare : Time.time, buffer : Time.time, hashing : Time.time,
     ledger : Time.time, dictionary : Time.time, database : Time.time,
     wrapper : Time.time, bootstrap : Time.time, valid : bool}
  val bootstrap_names : unit -> string list
''')
    sml=once(sml,'fun prepare path =\n', '''(* Private benchmark counters; exceptions are re-raised unchanged. *)
val benchmark_prepare = ref Time.zeroTime
val benchmark_dictionary = ref Time.zeroTime
val benchmark_database = ref Time.zeroTime
val benchmark_active_reads = ref 0
val benchmark_buffer = ref Time.zeroTime
val benchmark_hashing = ref Time.zeroTime
val benchmark_ledger = ref Time.zeroTime
val benchmark_wrapper = ref Time.zeroTime
val benchmark_bootstrap = ref Time.zeroTime
val benchmark_checkpoint = ref Time.zeroTime
val benchmark_bootclock = ref (NONE : Timer.real_timer option)
val benchmark_boot_finished = ref false
val benchmark_valid = ref true
val benchmark_lock = PolyThread.Mutex.mutex ()
fun benchmark_locked f =
  Thread_Attributes.uninterruptible (fn _ => fn () =>
    let val _ = PolyThread.Mutex.lock benchmark_lock
        val result = Exn.capture f ()
        val _ = PolyThread.Mutex.unlock benchmark_lock
    in Exn.release result end) ()
fun benchmark_begin_bootstrap () = benchmark_locked (fn () =>
  case !benchmark_bootclock of
      NONE => benchmark_bootclock := SOME (Timer.startRealTimer ())
    | SOME _ => (benchmark_valid := false; raise Fail "bootstrap already started"))
fun benchmark_incremental () = benchmark_locked (fn () =>
  {prepare = !benchmark_prepare, buffer = !benchmark_buffer,
   hashing = !benchmark_hashing, ledger = !benchmark_ledger,
   dictionary = !benchmark_dictionary, database = !benchmark_database,
   wrapper = !benchmark_wrapper, bootstrap = !benchmark_bootstrap,
   valid = !benchmark_valid andalso !benchmark_active_reads = 0 andalso
           !benchmark_boot_finished})
fun benchmark_charge cell f =
  Thread_Attributes.uninterruptible (fn restore => fn () =>
    let val clock = Timer.startRealTimer ()
        val result = Exn.capture (restore f) ()
        val elapsed = Timer.checkRealTimer clock
        val _ = benchmark_locked (fn () =>
          (cell := Time.+ (!cell, elapsed);
           case result of Exn.Exn _ => benchmark_valid := false | _ => ()))
    in Exn.release result end) ()
fun prepare path =
''')
    sml=once(sml,'       val text = Byte.bytesToString bytes\n',
             '       val text = benchmark_charge benchmark_buffer\n         (fn () => Byte.bytesToString bytes)\n')
    sml=once(sml,'       val digest = sha text\n',
             '       val digest = benchmark_charge benchmark_hashing (fn () => sha text)\n')
    sml=once(sml,'       val stream = TextIO.openString text\n',
             '       val stream = benchmark_charge benchmark_buffer\n         (fn () => TextIO.openString text)\n')
    sml=once(sml,'       val _ = TextIO.closeIn stream\n',
             '       val _ = benchmark_charge benchmark_buffer\n         (fn () => TextIO.closeIn stream)\n')
    old='''      val event_stub = {name=thyname,hash=hash,digest=digest,
                        parents=map mungename parents,bindings=Symtab.empty}
      val event_size = size (event_text event_stub)
      val _ = if length (!import_events) >= max_imports orelse
                 event_size > max_control_bytes - !import_control_bytes orelse
                 List.exists (fn ({name,...}:import_event) => name=thyname)
                             (!import_events)
              then import_clean := false else ()
'''
    new='''      val event_size = benchmark_charge benchmark_ledger (fn () => let
        val event_stub = {name=thyname,hash=hash,digest=digest,
                          parents=map mungename parents,bindings=Symtab.empty}
        val event_size = size (event_text event_stub)
        val _ = if length (!import_events) >= max_imports orelse
                   event_size > max_control_bytes - !import_control_bytes orelse
                   List.exists (fn ({name,...}:import_event) => name=thyname)
                               (!import_events)
                then import_clean := false else ()
        in event_size end)
'''
    sml=once(sml,old,new)
    sml=once(sml, '            prepare path\n',
             '            benchmark_charge benchmark_prepare (fn () => prepare path)\n')
    sml=once(sml, """    val thmdict =
        List.foldl (fn ((n,th,i), D) => Symtab.update (n, (th,i)) D)
                   Symtab.empty
                   named_thms
""", """    val thmdict = benchmark_charge benchmark_dictionary (fn () =>
        List.foldl (fn ((n,th,i), D) => Symtab.update (n, (th,i)) D)
                   Symtab.empty
                   named_thms)
""")
    sml=once(sml, '    val _ = DB.bindl_import thyname named_thms\n',
             '    val _ = benchmark_charge benchmark_database\n'
             '      (fn () => DB.bindl_import thyname named_thms)\n')
    old='''    val binding_count = length named_thms
    val _ = if binding_count > 65536 orelse
                   binding_count > 262144 - !import_binding_count
            then import_clean := false else ()
    val event = {name=thyname,hash=hash,digest=digest,
                 parents=map mungename parents,bindings=thmdict}
'''
    new='''    val (binding_count,event) = benchmark_charge benchmark_ledger (fn () => let
      val binding_count = length named_thms
      val _ = if binding_count > 65536 orelse
                     binding_count > 262144 - !import_binding_count
              then import_clean := false else ()
      val event = {name=thyname,hash=hash,digest=digest,
                   parents=map mungename parents,bindings=thmdict}
      in (binding_count,event) end)
'''
    sml=once(sml,old,new)
    sml=once(sml,'''    Thread_Attributes.uninterruptible (fn _ => fn () =>
      (if !import_clean then
         (import_events := event :: !import_events;
          import_control_bytes := !import_control_bytes + event_size;
          import_binding_count := !import_binding_count + binding_count)
       else ();
       thmdict)) ()
''','''    benchmark_charge benchmark_ledger (fn () =>
      Thread_Attributes.uninterruptible (fn _ => fn () =>
        (if !import_clean then
           (import_events := event :: !import_events;
            import_control_bytes := !import_control_bytes + event_size;
            import_binding_count := !import_binding_count + binding_count)
         else ();
         thmdict)) ())
''')
    start='fun load_thydata_from_dat (r as {thyname,path,hash}) =\n'
    a=sml.index(start)+len(start);b=sml.index('\n(* Hook for alternative theorem sources.',a)
    body=sml[a:b]
    body=once(body,'      val result = Exn.capture (restore_attributes work) ()\n',
'''      val work_clock = Timer.startRealTimer ()
      val result = Exn.capture (restore_attributes work) ()
      val _ = work_elapsed := Timer.checkRealTimer work_clock
''')
    wrapped='''  Thread_Attributes.uninterruptible (fn restore_outer => fn () =>
  let val _ = benchmark_locked (fn () =>
        (if !benchmark_active_reads <> 0 then benchmark_valid := false else ();
         benchmark_active_reads := !benchmark_active_reads + 1))
      val outer_clock = Timer.startRealTimer ()
      val work_elapsed = ref Time.zeroTime
      val result = Exn.capture (restore_outer (fn () =>
'''+body+''')) ()
      val total = Timer.checkRealTimer outer_clock
      val _ = benchmark_locked (fn () =>
        (benchmark_active_reads := !benchmark_active_reads - 1;
         (case result of Exn.Exn _ => benchmark_valid := false | _ => ());
         if Time.< (total,!work_elapsed) then benchmark_valid := false
         else benchmark_wrapper := Time.+ (!benchmark_wrapper,
                Time.- (total,!work_elapsed))))
  in Exn.release result end) ()
'''
    sml=sml[:a]+wrapped+sml[b:]
    start='fun record_heap_checkpoint () =\n'
    a=sml.index(start)+len(start)
    b=sml.index('\n(* The interactive driver calls this once',a)
    body=sml[a:b]
    sml=sml[:a]+'''  Thread_Attributes.uninterruptible (fn restore => fn () =>
    let val result = Exn.capture (restore (fn () =>
          benchmark_charge benchmark_checkpoint (fn () =>
'''+body+'''))) ()
        val _ = benchmark_locked (fn () =>
          case (result,!benchmark_bootclock) of
              (Exn.Res _,SOME clock) =>
                (benchmark_bootstrap := Timer.checkRealTimer clock;
                 benchmark_boot_finished := true)
            | _ => benchmark_valid := false)
    in Exn.release result end) ()
'''+sml[b:]
    # Retain the already reviewed whole-reader counter as a conservative
    # fallback and as an independent count of actual reader invocations.
    sig=once(sig, '  val bootstrap_names : unit -> string list\n',
        '  val benchmark_imports : unit -> {elapsed : Time.time, calls : int}\n'
        '  val bootstrap_names : unit -> string list\n')
    sml=once(sml,'''fun load_thydata args =
  if PolyML.pointerEq (!load_thydata_fn, load_thydata_from_dat) then
    load_thydata_from_dat args
  else (import_clean := false; (!load_thydata_fn) args)
''','''val benchmark_elapsed = ref Time.zeroTime
val benchmark_calls = ref 0
fun benchmark_imports () = benchmark_locked (fn () =>
  {elapsed = !benchmark_elapsed, calls = !benchmark_calls})
fun load_thydata args =
  Thread_Attributes.uninterruptible (fn restore => fn () =>
    let val clock = Timer.startRealTimer ()
        val result = Exn.capture (restore (fn () =>
          if PolyML.pointerEq (!load_thydata_fn, load_thydata_from_dat) then
            load_thydata_from_dat args
          else (benchmark_locked (fn () => benchmark_valid := false);
                import_clean := false; (!load_thydata_fn) args))) ()
        val elapsed = Timer.checkRealTimer clock
        val _ = benchmark_locked (fn () =>
          (benchmark_elapsed := Time.+ (!benchmark_elapsed,elapsed);
           benchmark_calls := !benchmark_calls + 1;
           case result of Exn.Exn _ => benchmark_valid := false | _ => ()))
    in Exn.release result end) ()
''')
    return sig,sml


def observer(sml):
    sml=once(sml,'  val namespace : PolyML.NameSpace.nameSpace\n',
'''  val benchmark_hooks : unit -> {elapsed : Time.time, calls : int, valid : bool}
  val namespace : PolyML.NameSpace.nameSpace
''')
    sml=once(sml,'  open HolKernel boolLib\n', '''  open HolKernel boolLib
  (* Full callback times may overlap other counters; overcharging is safe. *)
  val benchmark_hook_elapsed = ref Time.zeroTime
  val benchmark_hook_calls = ref 0
  val benchmark_hook_active = ref 0
  val benchmark_hook_valid = ref true
  val benchmark_hook_lock = PolyThread.Mutex.mutex ()
  fun benchmark_locked f =
    Thread_Attributes.uninterruptible (fn _ => fn () =>
      let val _ = PolyThread.Mutex.lock benchmark_hook_lock
          val result = Exn.capture f ()
          val _ = PolyThread.Mutex.unlock benchmark_hook_lock
      in Exn.release result end) ()
  fun benchmark_hooks () = benchmark_locked (fn () =>
    {elapsed = !benchmark_hook_elapsed, calls = !benchmark_hook_calls,
     valid = !benchmark_hook_valid andalso !benchmark_hook_active = 0})
  fun benchmark_track f x =
    Thread_Attributes.uninterruptible (fn restore => fn () => let
      val _ = benchmark_locked (fn () =>
        (if !benchmark_hook_active <> 0 then benchmark_hook_valid := false else ();
         benchmark_hook_active := !benchmark_hook_active + 1))
      val clock = Timer.startRealTimer ()
      val result = Exn.capture (restore f) x
      val elapsed = Timer.checkRealTimer clock
      val _ = benchmark_locked (fn () =>
        (benchmark_hook_elapsed := Time.+ (!benchmark_hook_elapsed, elapsed);
         benchmark_hook_calls := !benchmark_hook_calls + 1;
         benchmark_hook_active := !benchmark_hook_active - 1;
         case result of Exn.Exn _ => benchmark_hook_valid := false | _ => ()))
      in Exn.release result end) ()
''')
    def wrapper(text,name,next_marker,kind='one'):
        text=once(text,'  fun '+name+' ', '  fun '+name+'_impl ')
        if kind=='wrap':
            declaration='  fun wrap kind enter pair = benchmark_track (wrap_impl kind enter) pair\n'
        else:
            declaration='  val '+name+' = benchmark_track '+name+'_impl\n'
        return once(text,next_marker,declaration+next_marker)
    sml=wrapper(sml,'wrap','  fun enterVal ',kind='wrap')
    sml=wrapper(sml,'enterVal','  val namespace : PolyML.NameSpace.nameSpace = {')
    sml=wrapper(sml,'command_open','  fun namespace_generation ')
    sml=wrapper(sml,'note_unobserved','  fun schedule ')
    sml=wrapper(sml,'begin_command','  fun read_char ')
    sml=wrapper(sml,'read_char','  fun flush_source ')
    sml=wrapper(sml,'boundary','  fun end_command ')
    sml=wrapper(sml,'end_command','  fun run text =')
    return sml


def quse(sig, sml):
    """Bound all observer-enabled QUse work, including adapter/ordinary work.

    This deliberately times the full inner QUse call rather than inferring
    individual per-character overhead; nested/concurrent calls invalidate the
    selective bound and require the full-import fallback.
    """
    sig=once(sig,'val observer : observer option ref\n',
        'val observer : observer option ref\n'
        'val benchmark_observed_uses : unit ->\n'
        '  {elapsed : Time.time, calls : int, valid : bool}\n')
    sml=once(sml,'type passive_state =\n','''val benchmark_use_elapsed = ref Time.zeroTime
val benchmark_use_calls = ref 0
val benchmark_use_active = ref 0
val benchmark_use_valid = ref true
val benchmark_use_lock = PolyThread.Mutex.mutex ()
fun benchmark_locked f = uninterruptible (fn _ =>
  let val _ = PolyThread.Mutex.lock benchmark_use_lock
      val result = (Result (f ()) handle e => Raised e)
      val _ = PolyThread.Mutex.unlock benchmark_use_lock
  in case result of Result value => value
       | Raised e => PolyML.Exception.reraise e end)
fun benchmark_observed_uses () = benchmark_locked (fn () =>
  {elapsed = !benchmark_use_elapsed, calls = !benchmark_use_calls,
   valid = !benchmark_use_valid andalso !benchmark_use_active = 0})
fun benchmark_observed_use f = uninterruptible (fn restore => let
  val _ = benchmark_locked (fn () =>
    (if !benchmark_use_active <> 0 then benchmark_use_valid := false else ();
     benchmark_use_active := !benchmark_use_active + 1))
  val clock = Timer.startRealTimer ()
  val result = (Result (restore f) handle e => Raised e)
  val elapsed = Timer.checkRealTimer clock
  val _ = benchmark_locked (fn () =>
    (benchmark_use_elapsed := Time.+ (!benchmark_use_elapsed,elapsed);
     benchmark_use_calls := !benchmark_use_calls + 1;
     benchmark_use_active := !benchmark_use_active - 1;
     case result of Raised _ => benchmark_use_valid := false | _ => ()))
  in case result of Result value => value
       | Raised e => PolyML.Exception.reraise e end)

type passive_state =
''')
    sml=once(sml,'fun use_reader fname {read = infn, fileline, eof} =\n',
             'fun use_reader_impl fname {read = infn, fileline, eof} =\n')
    sml=once(sml,'fun reject_open exn =\n','''fun use_reader fname source =
  case !observer of NONE => use_reader_impl fname source
    | SOME _ => benchmark_observed_use (fn () => use_reader_impl fname source)

fun reject_open exn =
''')
    return sig,sml

def builder(sml):
    """Start the clock in already-loaded common-parent code before hload."""
    return once(sml,'  app hload objs;\n',
'''  (if OS.Process.getEnv "HOL_BENCH_PREENTRY" = SOME "1" then
      invoke_theory_reader "benchmark_begin_bootstrap" else ());
  app hload objs;
''')

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('source',type=Path);p.add_argument('destination',type=Path)
    a=p.parse_args()
    sig,sml=reader((a.source/'src/postkernel/TheoryReader.sig').read_text(),
                   (a.source/'src/postkernel/TheoryReader.sml').read_text())
    obs=observer((a.source/'src/holyhammer/hhGlobalObserver.sml').read_text())
    boot=builder((a.source/'tools-poly/hol.ML').read_text())
    qsig,qsml=quse((a.source/'tools-poly/poly/quse.sig').read_text(),
                   (a.source/'tools-poly/poly/quse.sml').read_text())
    a.destination.mkdir(parents=True,exist_ok=False)
    (a.destination/'TheoryReader.sig').write_text(sig)
    (a.destination/'TheoryReader.sml').write_text(sml)
    (a.destination/'hhGlobalObserver.sml').write_text(obs)
    (a.destination/'quse.sig').write_text(qsig)
    (a.destination/'quse.sml').write_text(qsml)
    (a.destination/'hol.ML').write_text(boot)

if __name__=='__main__':main()
