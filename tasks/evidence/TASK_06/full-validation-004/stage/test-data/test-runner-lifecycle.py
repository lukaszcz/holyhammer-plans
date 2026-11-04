#!/usr/bin/env python3
"""Exercise the actual runner in isolated Poly processes without HOL builds.

The fault variant changes only the watchdog fork at a test seam.  This is not
an alternative to the full HOL selftest and must not run concurrently with a
measured workload.
"""
import os
import pathlib
import subprocess
import tempfile
import unittest

HERE = pathlib.Path(__file__).resolve().parent
SOURCE = HERE.parent


class RunnerLifecycle(unittest.TestCase):
    def run_case(self, name, inject=None, prelude=''):
        source = (SOURCE / 'hhProver.sml').read_text()
        source = source[source.index('fun elapsed started'):
                        source.index('fun read_process path args limit')]
        if inject == 'fork':
            old = 'val _ = Thread.fork (guarded_watchdog, [])'
            new = '''val _ =
              (OS.Process.sleep (Time.fromMilliseconds 200);
               raise Fail "injected watchdog fork failure")'''
        elif inject == 'read':
            old = 'nonblocking_read read_fd 8192'
            new = 'raise OS.SysErr ("injected reader failure", NONE)'
        elif inject == 'gate':
            old = 'val _ = reader_fd := reader_token'
            new = old + '\n              val _ = (OS.Process.sleep (Time.fromMilliseconds 200); raise Fail "injected watchdog fork failure")'
        elif inject == 'handoff':
            old = 'val _ = handed_off := true'
            new = old + '\n        val _ = raise Fail "injected handoff failure"'
        elif inject == 'drain_bounded':
            # The bound may be elapsed time or bytes; assert truncation only.
            old = 'nonblocking_read read_fd (Int.min (8192, remaining))'
            new = 'SOME (String.implode (List.tabulate (Int.min (8192, remaining), fn _ => #\"x\")))'
        elif inject == 'async_handoff':
            old = 'val _ = handed_off := true'
            new = old + '''
        val marker = TextIO.openOut "runner-handoff-marker"
        val _ = TextIO.closeOut marker
        val _ = OS.Process.sleep (Time.fromSeconds 2)'''
        elif inject == 'drain':
            old = 'val _ = reader_fd := reader_token'
            new = old + '\n              val _ = OS.Process.sleep (Time.fromMilliseconds 400)'
        elif inject == 'after_kill':
            old = '(signal_deadline (); finish_drain ())'
            new = '(signal_deadline (); OS.Process.sleep (Time.fromMilliseconds 100); finish_drain ())'
        elif inject == 'mutex_attributes':
            old = 'val _ = defer ()'
            new = old + '''
    val _ = if List.exists
      (fn Thread.EnableBroadcastInterrupt b => b = test_broadcast | _ => false)
      (Thread.getAttributes ()) then () else raise Fail "broadcast changed while deferred"'''
        elif inject == 'mutex_acquire':
            old = 'val _ = (Mutex.lock mutex handle exn => (restore (); raise exn))'
            new = old + '''
    val marker = TextIO.openOut "mutex-marker"
    val _ = TextIO.closeOut marker
    val _ = OS.Process.sleep (Time.fromMilliseconds 300)'''
        elif inject == 'mutex_unlock':
            old = 'val _ = Mutex.unlock mutex\n    val _ = restore ()'
            new = '''val _ = Mutex.unlock mutex
    val marker = TextIO.openOut "mutex-marker"
    val _ = TextIO.closeOut marker
    val _ = OS.Process.sleep (Time.fromMilliseconds 300)
    val _ = restore ()'''
        elif inject == 'reap':
            old = 'reaped_status := result;'
            new = '''(let val marker = TextIO.openOut "reap-marker"
                             in TextIO.closeOut marker end);
                            OS.Process.sleep (Time.fromMilliseconds 300);
                            reaped_status := result;'''
            source = 'val test_reap_calls = ref 0;\n' + source
            source = source.replace('case (Posix.Process.waitpid_nh',
                                    'case (test_reap_calls := !test_reap_calls + 1; Posix.Process.waitpid_nh', 1)
        elif inject == 'exec_timeout':
            old = 'nonblocking_read error_read_fd 1'
            new = '(OS.Process.sleep (Time.fromMilliseconds 250); NONE)'
        elif inject == 'eintr':
            old = 'val count = read_call'
            new = '''val count = (if !injected then read_call else
          (injected := true; pending := true; fn _ => ~1))'''
            source = source.replace('  val read_call = Foreign.buildCall3',
                                    '  val injected = ref false\n  val pending = ref false\n  val read_call = Foreign.buildCall3', 1)
            source = source.replace('let val code = error_code () in',
                                    'let val code = if !pending then (pending := false; Posix.Error.intr) else error_code () in', 1)
        if inject:
            self.assertEqual(source.count(old), 1)
            source = source.replace(old, new)
        with tempfile.TemporaryDirectory(prefix='hh-runner-test-') as temp:
            root = pathlib.Path(temp)
            libdir = root / 'src/holyhammer'
            libdir.mkdir(parents=True)
            subprocess.run(['cc', '-shared', '-fPIC', '-O2', '-Wall', '-Wextra',
                            '-Werror', '-o', str(libdir / 'hhMonotonic.so'),
                            str(SOURCE / 'hhMonotonic.c')], check=True)
            prefix = ('structure Globals = struct val HOLDIR = "' + temp +
                      '" end;\nstructure Mutex = Thread.Mutex;\n'
                      'structure Thread = Thread.Thread;\n'
                      'structure Thread_Attributes = struct val no_interrupts = ()\n'
                      'fun with_attributes _ f = f () end;\n'
                      'datatype szs = SzsTheorem | SzsTimeout | '
                      'SzsUnknown of string | RunFailure of string;\n')
            script = root / 'test.sml'
            script.write_text(prefix + prelude + source + '\n' +
                              (HERE / ('runner-lifecycle-' + name + '.sml')).read_text())
            result = subprocess.run(['poly', '--script', str(script)], cwd=temp,
                                    capture_output=True, text=True, timeout=10)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            return result.stdout

    def run_probe_case(self, fixture, executable_text=None, fifo=False,
                       stalled_handshake=False, stalled_hash=None,
                       blocked_discovery=False):
        source = (SOURCE / 'hhProver.sml').read_text()
        runner = source[source.index('fun elapsed started'):
                        source.index('fun read_process path args limit')]
        if stalled_handshake:
            old = 'nonblocking_read error_read_fd 1'
            self.assertEqual(runner.count(old), 1)
            runner = runner.replace(old, 'NONE')
        probe = source[source.index('(* Bound stranded workers'):
                       source.index('(* Reserve the output name atomically')]
        if stalled_hash:
            begin = probe.index('fun fingerprint_owned start path limit =')
            end = probe.index('fun identity_async path limit', begin)
            seam = """val test_hash_calls = ref 0
fun fingerprint_owned start path limit =
  (test_hash_calls := !test_hash_calls + 1;
   if !test_hash_calls = STAGE then
     let val process = start "/bin/sh"
       ["-c", "echo ready > hash-ready; exec sleep 20"] limit
     in ignore (#wait process ()); NONE end
   else SOME (String.implode (List.tabulate (64, fn _ => #"a"))))

""".replace('STAGE', str(stalled_hash))
            probe = probe[:begin] + seam + probe[end:]
        with tempfile.TemporaryDirectory(prefix='hh-probe-test-') as temp:
            root = pathlib.Path(temp)
            libdir = root / 'src/holyhammer'
            libdir.mkdir(parents=True)
            subprocess.run(['cc', '-shared', '-fPIC', '-O2', '-o',
                            str(libdir / 'hhMonotonic.so'),
                            str(SOURCE / 'hhMonotonic.c')], check=True)
            executable = root / 'prover'
            if fifo:
                os.mkfifo(executable, 0o700)
            else:
                executable.write_text(executable_text or
                    '#!/bin/sh\nprintf ready > probe-ready\nexec sleep 20\n')
                executable.chmod(0o700)
            prefix = ('structure Globals = struct val HOLDIR = "' + temp +
                      '" end;\nstructure Mutex = Thread.Mutex;\n'
                      'structure ConditionVar = Thread.ConditionVar;\n'
                      'structure Thread = Thread.Thread;\n'
                      'structure Thread_Attributes = struct val no_interrupts = ()\n'
                      'fun with_attributes _ f = f () end;\n'
                      'datatype szs = SzsTheorem | SzsTimeout | '
                      'SzsUnknown of string | RunFailure of string;\n'
                      'structure SHA1 = struct fun sha1_file _ = "digest" end;\n'
                      'type prover_config = {name : string, version_args : string list, '
                      'parse_version : string -> string option, '
                      'tested_versions : string list};\n'
                      'fun warn_untested _ _ _ = ();\n'
                      'fun find_exec (_ : prover_config) = SOME "' +
                      str(executable) + '";\n')
            if blocked_discovery:
                old = 'fun find_exec (_ : prover_config) = SOME '
                self.assertEqual(prefix.count(old), 1)
                prefix = prefix.replace(old,
                    'fun find_exec (_ : prover_config) = (OS.Process.sleep '
                    '(Time.fromSeconds 5); SOME ', 1)
                prefix = prefix.replace(str(executable) + '";\n',
                                        str(executable) + '");\n', 1)
            script = root / 'test.sml'
            script.write_text(prefix + runner + probe +
                              (HERE / ('runner-probe-' + fixture + '.sml')).read_text())
            result = subprocess.run(['poly', '--script', str(script)], cwd=temp,
                                    capture_output=True, text=True, timeout=10)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            return result.stdout

    def test_running_version_probe_is_cancellable(self):
        self.assertIn('running version probe cancelled', self.run_probe_case('cancel'))

    def test_version_probe_exec_handshake_is_cancellable(self):
        self.assertIn('running version probe cancelled',
                      self.run_probe_case('cancel', stalled_handshake=True))

    def test_fifo_fingerprint_returns_without_opening_fifo(self):
        self.assertIn('fifo rejected', self.run_probe_case('fifo', fifo=True))

    def test_cache_identity_check_is_cancellable(self):
        self.assertIn('identity hash cancelled',
                      self.run_probe_case('identity-cancel', stalled_hash=1))

    def test_blocked_discovery_obeys_owner_deadline(self):
        self.assertIn('blocked discovery returned by deadline',
                      self.run_probe_case('discovery-deadline',
                                          blocked_discovery=True))

    def test_nonzero_version_output_is_parsed(self):
        self.assertIn('nonzero version parsed', self.run_probe_case(
            'nonzero', executable_text='#!/bin/sh\necho v1\nexit 7\n'))

    def test_cancellation_during_before_and_after_fingerprint(self):
        for stage in (1, 2):
            with self.subTest(stage=stage):
                self.assertIn('stalled hash cancelled', self.run_probe_case(
                    'hash-cancel', executable_text='#!/bin/sh\necho v1\n',
                    stalled_hash=stage))

    def run_public_probe_interrupt(self, use_run, startup=False, errors=False,
                                   running=False, interrupted_wait=False,
                                   blocked_discovery=False, slow_parser=False,
                                   cancel_parser=False, slow_debug=False,
                                   deadline_race=False, saturation=False,
                                   z3_capability=False):
        source = (SOURCE / 'hhProver.sml').read_text()
        runner = source[source.index('fun elapsed started'):
                        source.index('fun read_process path args limit')]
        if startup:
            old = 'nonblocking_read error_read_fd 1'
            self.assertEqual(runner.count(old), 1)
            runner = runner.replace(old,
                '(if null args then NONE else nonblocking_read error_read_fd 1)')
        probe = source[source.index('(* Bound stranded workers'):
                       source.index('(* Reserve the output name atomically')]
        if saturation:
            old = 'fun release_owned_slot () = with_mutex owned_slots_mutex'
            new = ('fun release_owned_slot () = '
                   '(OS.Process.sleep (Time.fromMilliseconds 100); '
                   'with_mutex owned_slots_mutex')
            self.assertEqual(probe.count(old), 1)
            probe = probe.replace(old, new, 1)
            old = '(fn () => owned_slots := !owned_slots - 1)'
            self.assertEqual(probe.count(old), 1)
            probe = probe.replace(old, old + ')', 1)
        tail = source[source.index('fun missing_prover name ='):
                      source.rindex('\nend')]
        if deadline_race:
            probe = 'val test_pause = ref false;\n' + probe
            old = 'fun disarm_deadline () = state (fn () => deadline_active := false)'
            new = '''fun disarm_deadline () =
      (state (fn () => deadline_active := false);
       let val marker = TextIO.openOut "deadline-disarmed"
       in TextIO.closeOut marker end)'''
            self.assertEqual(probe.count(old), 1)
            probe = probe.replace(old, new)
            old = '''        | (NONE, NONE, _) =>
            if expire () then wait_loop ()
            else (OS.Process.sleep (Time.fromMilliseconds 20); wait_loop ())'''
            new = '''        | (NONE, NONE, _) =>
            (if not (!test_pause) then
               (test_pause := true;
                let fun await 0 = raise Fail "disarm marker not reached"
                      | await n = if OS.FileSys.access ("deadline-disarmed", [])
                        then () else (OS.Process.sleep (Time.fromMilliseconds 10);
                                      await (n-1))
                in await 100 end;
                OS.Process.sleep (Time.fromMilliseconds 2200))
             else ();
             if expire () then wait_loop ()
             else (OS.Process.sleep (Time.fromMilliseconds 20); wait_loop ()))'''
            self.assertEqual(probe.count(old), 1)
            probe = probe.replace(old, new)
        if blocked_discovery:
            probe = probe.replace('probe_async_owned config 7.0 false',
                                  'probe_async_owned config 0.3 false')
            tail = tail.replace('probe_async_owned config 7.0 false',
                                'probe_async_owned config 0.3 false')
        with tempfile.TemporaryDirectory(prefix='hh-public-probe-') as temp:
            root = pathlib.Path(temp)
            libdir = root / 'src/holyhammer'
            libdir.mkdir(parents=True)
            subprocess.run(['cc', '-shared', '-fPIC', '-O2', '-o',
                            str(libdir / 'hhMonotonic.so'),
                            str(SOURCE / 'hhMonotonic.c')], check=True)
            executable = root / 'prover'
            executable.write_text(
                '#!/bin/sh\ncase "$*" in *problem-reject.p*|"-tptp -h") '
                "echo 'Error: invalid command line option: -tptp'; exit 109;; esac\n"
                'echo theorem\n' if z3_capability else
                '#!/bin/sh\necho v1\n' if errors or slow_parser or cancel_parser or slow_debug or saturation else
                '#!/bin/sh\nif [ "$1" = --version ]; then echo v1; exit 0; fi\n'
                'echo $$ > probe-ready\nexec sleep 20\n' if running else
                '#!/bin/sh\necho $$ > probe-ready\nexec sleep 20\n')
            executable.chmod(0o700)
            prefix = ('''structure Globals = struct val HOLDIR = "ROOT" end;
structure Mutex = Thread.Mutex;
structure ConditionVar = Thread.ConditionVar;
structure Thread = Thread.Thread;
structure Thread_Attributes = struct
  val no_interrupts = [Thread.InterruptState Thread.InterruptDefer]
  fun with_attributes attrs f =
    let val old = Thread.getAttributes () val _ = Thread.setAttributes attrs
    in (f () before Thread.setAttributes old)
       handle exn => (Thread.setAttributes old; raise exn) end
end;
datatype szs = SzsTheorem | SzsTimeout | SzsUnknown of string | RunFailure of string;
type run_request = {timeout:int, format:string, problem:string, extra:string list,
                    debug_dir:string option};
type run_result = {szs:szs,used_axioms:string list option,time:real,
                   version:string option,output_file:string};
type running = {kill:unit->unit,wait:unit->run_result};
type prover_config = {name:string, version_args:string list,
 parse_version:string -> string option, tested_versions:string list,
 mk_command:string -> run_request -> string * string list,
 parse_output:string list -> szs * string list option};
fun find_exec (_ : prover_config) = SOME "EXEC";
fun warn_untested _ _ _ = ();
fun save_output _ _ _ = "";
''').replace('ROOT', temp).replace('EXEC', str(executable))
            if z3_capability:
                parser = source[source.index('fun parse_z3 lines ='):
                                source.index('fun version_after marker text =')]
                prefix += ("fun first_some f [] = NONE\n"
                           "  | first_some f (x::xs) = case f x of NONE => "
                           "first_some f xs | SOME y => SOME y;\n"
                           "fun szs_of_line _ = NONE;\n"
                           "fun core_axioms _ = [];\n" + parser)
            if blocked_discovery:
                old = 'fun find_exec (_ : prover_config) = SOME '
                self.assertEqual(prefix.count(old), 1)
                prefix = prefix.replace(old,
                    'fun find_exec (_ : prover_config) = (OS.Process.sleep '
                    '(Time.fromSeconds 5); SOME ', 1)
                prefix = prefix.replace(str(executable) + '";\n',
                                        str(executable) + '");\n', 1)
            if slow_debug:
                prefix = prefix.replace('fun save_output _ _ _ = "";',
                    'fun save_output _ _ _ = (OS.Process.sleep (Time.fromSeconds 3); "debug");')
            call = ('fun test_call c = ignore (' + ('run' if running else 'run_async') +
                    ' c {timeout=5,format="fof",problem="",extra=[],debug_dir=NONE});\n'
                    if use_run else 'fun test_call c = ignore (probe c);\n')
            script = root / 'test.sml'
            fixture = ('runner-owner-saturation.sml' if saturation else
                       'runner-z3-capability.sml' if z3_capability else
                       'runner-owner-slow-debug.sml' if slow_debug else
                       'runner-owner-parser-cancel.sml' if cancel_parser else
                       'runner-owner-slow-parser.sml' if slow_parser else
                       'runner-owner-public-discovery.sml' if blocked_discovery else
                       'runner-owner-callback-errors.sml' if errors else
                       'runner-owner-wait-interrupt.sml' if interrupted_wait else
                       'runner-prover-start-cancel.sml' if startup else
                       'runner-probe-public-interrupt.sml')
            executable_binding = 'val test_executable = "' + str(executable) + '";\n'
            script.write_text(prefix + runner + probe + tail + '\n' + call +
                              executable_binding + (HERE / fixture).read_text())
            result = subprocess.run(['poly', '--script', str(script)], cwd=temp,
                                    capture_output=True, text=True, timeout=10)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertIn('saturated probe run completed' if saturation else
                          'Z3 capability checks passed' if z3_capability else
                          'slow debug output preserved completed theorem' if slow_debug else
                          'post-process cancellation retained owner' if cancel_parser else
                          'slow parser preserved completed theorem' if slow_parser else
                          'public blocked discovery was bounded' if blocked_discovery else
                          'callback exceptions propagated' if errors else
                          'interrupted wait reaped and remained repeatable' if interrupted_wait else
                          'prover startup cancelled' if startup else
                          'public interruption reaped probe', result.stdout)

    def test_z3_capability_reports_explicit_rejection(self):
        self.run_public_probe_interrupt(False, z3_capability=True)

    def test_cancellation_during_post_process_is_bounded(self):
        self.run_public_probe_interrupt(False, cancel_parser=True)

    def test_saturated_probe_to_run_handoff(self):
        self.run_public_probe_interrupt(False, saturation=True)

    def test_completed_child_slow_debug_is_not_timed_out(self):
        self.run_public_probe_interrupt(False, slow_debug=True)

    def test_stale_deadline_snapshot_cannot_cancel_disarmed_owner(self):
        self.run_public_probe_interrupt(False, slow_parser=True, deadline_race=True)

    def test_completed_child_slow_parser_is_not_timed_out(self):
        self.run_public_probe_interrupt(False, slow_parser=True)

    def test_user_callback_exceptions_propagate(self):
        self.run_public_probe_interrupt(False, errors=True)

    def test_prover_exec_handshake_is_cancellable(self):
        self.run_public_probe_interrupt(False, startup=True)

    def test_interrupted_running_wait_reaps_and_repeats(self):
        self.run_public_probe_interrupt(True, running=True, interrupted_wait=True)

    def test_public_run_interruption_reaps_running_prover(self):
        self.run_public_probe_interrupt(True, running=True)

    def test_public_probe_blocked_discovery_deadline(self):
        self.run_public_probe_interrupt(False, blocked_discovery=True)

    def test_public_run_blocked_discovery_deadline(self):
        self.run_public_probe_interrupt(True, blocked_discovery=True)

    def test_public_probe_interruption_reaps_child(self):
        self.run_public_probe_interrupt(False)

    def test_public_run_async_interruption_reaps_probe(self):
        self.run_public_probe_interrupt(True)

    def test_clock_ignores_realtime_shift(self):
        with tempfile.TemporaryDirectory(prefix='hh-clock-test-') as temp:
            root = pathlib.Path(temp)
            lib = root / 'clock.so'
            shift = root / 'shift.so'
            for src, out in ((SOURCE / 'hhMonotonic.c', lib),
                             (HERE / 'runner-clock-shift.c', shift)):
                subprocess.run(['cc', '-shared', '-fPIC', '-O2', '-o',
                                str(out), str(src), '-ldl'], check=True)
            marker = root / 'shifted'
            script = root / 'test.sml'
            script.write_text(f'''val lib = Foreign.loadLibrary "{lib}";
val clock = Foreign.buildCall0
  (Foreign.getSymbol lib "hh_monotonic_seconds", (), Foreign.cDouble);
val m = clock (); val w = Time.now ();
val f = TextIO.openOut "{marker}"; val _ = TextIO.closeOut f;
val dm = clock () - m; val dw = Time.toReal (Time.- (Time.now (), w));
val _ = if dm >= 0.0 andalso dm < 2.0 andalso dw > 90.0
        then print "clock shift OK\\n" else raise Fail "clock shifted";
''')
            env = dict(os.environ, LD_PRELOAD=str(shift),
                       HH_TEST_CLOCK_MARKER=str(marker))
            result = subprocess.run(['poly', '--script', str(script)], env=env,
                                    capture_output=True, text=True, timeout=10)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertIn('clock shift OK', result.stdout)

    def test_bounded_escape_and_output(self):
        output = self.run_case('smoke')
        self.assertIn('output OK', output)
        self.assertIn('timeout classified', output)

    def test_setup_failure_reaps_leader(self):
        self.assertIn('setup failure reaped leader', self.run_case('fault', 'fork'))

    def test_reader_error_propagates(self):
        self.assertIn('reader error propagated',
                      self.run_case('readerror', 'read'))

    def test_reader_gate_handoff_failure(self):
        self.assertIn('setup failure reaped leader', self.run_case('fault', 'gate'))

    def test_interrupted_handoff_is_reaped(self):
        self.assertIn('guardian reaped abandoned child',
                      self.run_case('boundary', 'handoff'))

    def test_actual_async_interrupt_at_handoff(self):
        self.assertIn('asynchronous handoff interrupt reaped child',
                      self.run_case('handoff-interrupt', 'async_handoff'))

    def test_deadline_drains_queued_output(self):
        self.assertIn('queued status retained', self.run_case('drain', 'drain'))

    def test_truncation_is_reported_and_conclusive_status_retained(self):
        self.assertIn('truncation classified',
                      self.run_case('truncated', 'drain_bounded'))

    def test_delayed_escaped_output_is_not_reported_as_complete(self):
        self.assertIn('delayed output timed out', self.run_case('delayed'))

    def test_only_complete_output_records_reach_parser(self):
        output = self.run_case('lines')
        self.assertIn('output record boundaries preserved', output)
        self.assertIn('incomplete proof axioms suppressed', output)

    def test_killed_group_eof_does_not_certify_partial_proof(self):
        self.assertIn('killed proof axioms suppressed despite EOF',
                      self.run_case('killed-proof', 'after_kill'))

    def test_signalled_child_does_not_publish_partial_axioms(self):
        self.assertIn('signal proof axioms suppressed',
                      self.run_case('signal-proof'))

    def test_nonzero_child_does_not_publish_partial_axioms(self):
        self.assertIn('nonzero proof axioms suppressed',
                      self.run_case('nonzero-proof'))

    def test_mutex_attributes_and_broadcast(self):
        for state in ('InterruptSynch', 'InterruptAsynch'):
            for enabled in (False, True):
                with self.subTest(state=state, broadcast=enabled):
                    prelude = ('val test_state = Thread.' + state + ';\n' +
                               'val test_broadcast = ' +
                               ('true' if enabled else 'false') + ';\n')
                    self.assertIn('mutex attributes and broadcast verified',
                                  self.run_case('mutex-attributes', 'mutex_attributes',
                                                prelude=prelude))

    def test_interrupt_while_blocked_on_mutex(self):
        self.assertIn('blocked mutex released', self.run_case('mutex-blocked'))

    def test_interrupt_during_mutex_acquisition_handoff(self):
        self.assertIn('mutex released safely',
                      self.run_case('mutex-interrupt', 'mutex_acquire'))

    def test_interrupt_during_mutex_unlock_handoff(self):
        self.assertIn('mutex released safely',
                      self.run_case('mutex-interrupt', 'mutex_unlock'))

    def test_interrupt_after_reap_does_not_reap_twice(self):
        self.assertIn('reap status retired before interruption',
                      self.run_case('reap-interrupt', 'reap'))

    def test_eintr_is_retried(self):
        self.assertIn('output OK', self.run_case('smoke', 'eintr'))

    def test_exec_handshake_timeout_classification(self):
        self.assertIn('exec handshake timed out',
                      self.run_case('exectimeout', 'exec_timeout'))

    def test_interrupt_reaps_leader(self):
        self.assertIn('interrupt reaped leader', self.run_case('interrupt'))

    def test_bounded_owner_admission(self):
        source = (SOURCE / 'hhProver.sml').read_text()
        mutex = source[source.index('fun with_mutex mutex f ='):
                       source.index('\nval spawn_mutex')]
        owner = source[source.index('val owned_slots_mutex'):
                       source.index('\ntype probe_info')]
        prefix = '''structure Mutex = Thread.Mutex;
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
'''
        fixture = (HERE / 'runner-owner-admission.sml').read_text()
        with tempfile.TemporaryDirectory() as temp:
            script = pathlib.Path(temp) / 'test.sml'
            script.write_text(prefix + mutex + '\n' + owner + '\n' + fixture)
            result = subprocess.run(['poly', '--script', str(script)],
                                    cwd=temp, capture_output=True, text=True,
                                    timeout=15)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn('PASS: bounded queue', result.stdout)


if __name__ == '__main__':
    unittest.main()
