"""Independent Linux fixture isolation; no production owner dependency.

The scope exclusively creates its isolation leader. A pre-existing direct-child
fence protects unrelated children; adopted children belong to this lineage.
Parent callbacks must not create other unfenced direct children. Actual waitid
checks authority before signalling; only consumed wait4 receipts retire IDs.
"""
import ctypes
import math
import os
from pathlib import Path
import signal
import time


class FixtureChildOwner:
    signals = (signal.SIGINT, signal.SIGTERM, signal.SIGHUP)

    def __init__(self, timeout=5):
        self.timeout = timeout
        self.first = None
        self.traceback = None
        self.secondary = []
        self.closing = False
        self.owns_signals = False
        self.original_mask = None
        self.handlers = {}
        self.subreaper = None
        self.subreaper_changed = False
        self.subreaper_restored = False
        self.fence = {}
        self.leader = None
        self.fork_attempted = False
        self.children = {}
        self.receipts = {}
        self.receipt_births = {}
        self.receipt_log = []
        self.uncertain = []
        self.adoption_uncertain = False
        self.state_restored = False
        self.libc = None

    def record(self, error, traceback=None):
        if self.first is None:
            self.first = error
            self.traceback = (error.__traceback__ if traceback is None
                              else traceback)
        elif error is not self.first:
            self.secondary.append(error)

    def capture(self, action):
        try:
            return True, action()
        except BaseException as error:
            self.record(error)
            return False, None

    def retry(self, action):
        for _ in range(2):
            ok, value = self.capture(action)
            if ok:
                return True, value
        return False, None

    def interrupted(self, number, frame):
        self.record(KeyboardInterrupt(
            f"fixture isolation interrupted: {number}"))
        if not self.closing:
            self.raise_first()

    def raise_first(self):
        if self.first is not None:
            raise self.first.with_traceback(self.traceback)

    def birth(self, pid):
        text = Path(f'/proc/{pid}/stat').read_text()
        # comm may contain spaces/parentheses; field22 follows its final ')'.
        return int(text[text.rindex(')') + 2:].split()[19])

    def direct_children(self):
        # This is the current parent's child roster, never a process sweep.
        result = {}
        for task in Path('/proc/self/task').iterdir():
            for value in (task/'children').read_text().split():
                pid = int(value)
                result[pid] = self.birth(pid)
        return result

    def set_subreaper(self, value):
        if self.libc.prctl(36, value, 0, 0, 0) != 0:
            raise OSError(ctypes.get_errno(), "fixture set subreaper")

    def __enter__(self):
        try:
            self.original_mask = signal.pthread_sigmask(signal.SIG_BLOCK,
                                                        set())
            self.handlers = {n: signal.getsignal(n) for n in self.signals}
            # Complete read-only snapshots precede possibly partial setters.
            self.owns_signals = True
            for number in self.signals:
                signal.signal(number, self.interrupted)
            self.fence = self.direct_children()
            self.libc = ctypes.CDLL(None, use_errno=True)
            original = ctypes.c_int()
            if self.libc.prctl(37, ctypes.byref(original), 0, 0, 0) != 0:
                raise OSError(ctypes.get_errno(), "fixture get subreaper")
            self.subreaper = original.value
            # Record ownership before a possibly post-effect setter failure.
            self.subreaper_changed = True
            self.set_subreaper(1)
            return self
        except BaseException as error:
            self.record(error)
            self.closing = True
            self.finish()
            self.raise_first()

    def __exit__(self, kind, error, traceback):
        if error is not None:
            self.record(error, traceback)
        self.closing = True
        try:
            self.finish()
        finally:
            self.closing = False
        self.raise_first()
        return False

    def child_exit(self, body, report):
        status = 1
        try:
            # The child's fixture chooses its own caller policy after restoring
            # the pre-owner state, independently of the parent guarding scope.
            for number, handler in self.handlers.items():
                signal.signal(number, handler)
            signal.pthread_sigmask(signal.SIG_SETMASK, self.original_mask)
            try:
                body()
                value = {"success": True}
                status = 0
            except BaseException as error:
                value = {"success": False, "error": repr(error)}
                status = 1
            try:
                report(value)
            except BaseException:
                status = 1
        finally:
            # Neither body, repr/serialization nor either report failure can
            # resume the inherited unittest runner or veto the real exit.
            os._exit(status)

    def acquire(self, body, report):
        before = signal.pthread_sigmask(signal.SIG_BLOCK, set(self.signals))
        try:
            self.fork_attempted = True
            pid = os.fork()
            if pid == 0:
                self.child_exit(body, report)
            # Exact fork return is registered before clock/report/restoration.
            self.leader = pid
            self.children[pid] = {"uncertain": False, "kill_attempts": 0,
                                  "birth": None}
            self.children[pid]["birth"] = self.birth(pid)
        except BaseException as error:
            # Selection precedes every failable finally diagnostic/restoration.
            self.record(error)
        finally:
            self.capture(lambda: signal.pthread_sigmask(signal.SIG_SETMASK,
                                                       before))
        self.raise_first()

    def reap(self, pid):
        child = self.children.get(pid)
        if child is None:
            return
        try:
            if not self.authority(pid):
                return
            found, status, usage = os.wait4(pid, os.WNOHANG)
        except BaseException:
            child["uncertain"] = True
            raise
        if found:
            # Consumed genuine receipt ends authority before any conversion.
            receipt = (found, status, usage)
            self.receipts[pid] = receipt
            self.receipt_births[pid] = child["birth"]
            del self.children[pid]
            self.receipt_log.append((child["birth"], receipt))

    def authority(self, pid):
        if pid not in self.children:
            return False
        try:
            os.waitid(os.P_PID, pid,
                      os.WEXITED | os.WNOHANG | os.WNOWAIT)
            birth = self.birth(pid)
            original = self.children[pid]["birth"]
            if original is not None and birth != original:
                raise ChildProcessError("fixture identity changed after wait")
            self.children[pid]["birth"] = birth
        except ChildProcessError:
            # A wrapper may have consumed without returning a receipt. Never
            # signal that recycled name or call the missing receipt success.
            del self.children[pid]
            self.uncertain.append((pid, "consumed wait unavailable"))
            self.record(RuntimeError("fixture wait receipt unavailable"))
            return False
        self.children[pid]["uncertain"] = False
        return True

    def kill(self, pid):
        if self.authority(pid):
            child = self.children[pid]
            if child["kill_attempts"] < 2:
                child["kill_attempts"] += 1
                try:
                    os.kill(pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass

    def admit_adopted(self):
        if not self.fork_attempted:
            return
        for pid, birth in self.direct_children().items():
            if self.fence.get(pid) == birth or pid in self.children:
                continue
            if self.receipt_births.get(pid) == birth:
                continue
            # The exclusive fork scope plus saved baseline fence identifies
            # adopted lineage; this actual call proves direct-child authority.
            os.waitid(os.P_PID, pid,
                      os.WEXITED | os.WNOHANG | os.WNOWAIT)
            self.children[pid] = {"uncertain": False, "kill_attempts": 0,
                                  "birth": birth}

    def run(self, body, report, observe=None):
        self.acquire(body, report)
        deadline = time.monotonic() + self.timeout
        attempts = max(1, math.ceil(self.timeout / 0.01) + 1)
        for _ in range(attempts):
            if observe is not None:
                observe(self)
            self.reap(self.leader)
            if self.leader in self.receipts:
                return self.receipts[self.leader][1]
            if time.monotonic() >= deadline:
                raise TimeoutError("fixture isolation observation deadline")
            time.sleep(0.01)
        raise TimeoutError("fixture isolation observation bound")

    def retire(self):
        if self.owns_signals and self.original_mask is not None:
            self.retry(lambda: signal.pthread_sigmask(
                signal.SIG_BLOCK, set(self.signals)))
        # Finite cleanup independent of the failable body clock/observer.
        quiet = 0
        for _ in range(100):
            admitted = self.capture(self.admit_adopted)[0]
            self.adoption_uncertain = not admitted
            for pid in list(self.children):
                self.capture(lambda p=pid: self.kill(p))
                self.capture(lambda p=pid: self.reap(p))
            if not self.children and admitted:
                quiet += 1
                if quiet == 2:
                    break
            else:
                quiet = 0
            self.capture(lambda: time.sleep(0.01))
        self.adoption_uncertain = not self.capture(self.admit_adopted)[0]
        for pid in list(self.children):
            self.capture(lambda p=pid: self.kill(p))
            self.capture(lambda p=pid: self.reap(p))
        if self.adoption_uncertain:
            self.uncertain.append(
                (None, "adopted lineage observation uncertain"))
            self.record(RuntimeError("fixture adoption receipt unavailable"))
        if self.children:
            self.uncertain.extend((pid, "retirement unobserved")
                                  for pid in self.children)
            self.record(RuntimeError("fixture child retirement unobserved"))

    def restore(self):
        if not self.owns_signals:
            return
        handlers_ok = False
        mask_ok = False
        owned = set(self.signals)
        # The independent fixture owner has the same required delivery safety,
        # but no dependency on the production implementation being exercised.
        for _ in range(2):
            handlers_ok = False
            mask_ok = False
            guards = True
            for number in self.handlers:
                ok, _ = self.retry(lambda n=number:
                    signal.signal(n, self.interrupted))
                guards = guards and ok
            blocked, _ = self.retry(lambda: signal.pthread_sigmask(
                signal.SIG_BLOCK, owned))
            drained = False
            for _ in range(2):
                try:
                    for _ in range(len(owned) + 1):
                        received = signal.sigtimedwait(owned, 0)
                        if received is None:
                            drained = True
                            break
                        self.record(KeyboardInterrupt(
                            f"fixture pending signal: {received.si_signo}"))
                except BaseException as error:
                    self.record(error)
                if drained:
                    break
            if not blocked:
                break
            target = self.original_mask if (guards and drained) else (
                self.original_mask | owned)
            ok, _ = self.capture(lambda: signal.pthread_sigmask(
                signal.SIG_SETMASK, target))
            if not ok:
                continue
            mask_ok = target == self.original_mask
            handlers_ok = True
            for number, handler in self.handlers.items():
                try:
                    signal.signal(number, handler)
                except BaseException as error:
                    self.record(error)
                    handlers_ok = False
                    break
            if handlers_ok:
                break
        if not (mask_ok and handlers_ok and drained):
            for number in self.handlers:
                self.retry(lambda n=number: signal.signal(n, self.interrupted))
            self.retry(lambda: signal.pthread_sigmask(signal.SIG_BLOCK, owned))
            self.uncertain.append((None, "caller signal state uncertain"))
            self.record(RuntimeError("fixture signal restoration uncertain"))
        else:
            self.owns_signals = False
        self.state_restored = (not self.owns_signals and mask_ok
            and handlers_ok and not self.children
            and not self.adoption_uncertain and (not self.subreaper_changed or
                                                 self.subreaper_restored))

    def finish(self):
        self.capture(self.retire)
        if self.subreaper_changed:
            if self.children or self.adoption_uncertain:
                self.uncertain.append(
                    (None, "subreaper retained for children"))
                self.record(RuntimeError("fixture subreaper state uncertain"))
            else:
                self.subreaper_restored = self.retry(
                    lambda: self.set_subreaper(self.subreaper))[0]
                if not self.subreaper_restored:
                    self.uncertain.append(
                        (None, "subreaper restore uncertain"))
                    self.record(RuntimeError(
                        "fixture subreaper state uncertain"))
        if self.owns_signals and self.original_mask is not None:
            self.capture(self.restore)
