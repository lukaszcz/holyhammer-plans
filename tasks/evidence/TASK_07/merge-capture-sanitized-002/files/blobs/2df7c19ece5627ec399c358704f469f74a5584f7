#!/usr/bin/env python3
"""Hermetic driver fixtures. Simulated timings never prove a TASK31 gate."""
import contextlib
import ctypes
import importlib.machinery
import importlib.util
import json
import os
from pathlib import Path
import signal
import sys
import tempfile
import time
import unittest
from unittest import mock

from readiness_fixture_owner import FixtureChildOwner

DRIVER = Path(sys.argv.pop(1)).resolve()
loader = importlib.machinery.SourceFileLoader("readiness_driver", str(DRIVER))
spec = importlib.util.spec_from_loader(loader.name, loader)
harness = importlib.util.module_from_spec(spec)
loader.exec_module(harness)
FAKE = '''#!/usr/bin/env python3
import json, os, signal, sys, time
from pathlib import Path
inherited_mask = signal.pthread_sigmask(signal.SIG_BLOCK, set())
assert not inherited_mask & {signal.SIGINT, signal.SIGTERM, signal.SIGHUP}
state = Path(os.environ["HHREADY_STATE"])
base = Path(os.environ["HHREADY_BASE"])
condition = os.environ["HHREADY_CONDITION"]
seal = os.environ["HHREADY_SEAL"]
delta = dict(epoch=0, generation=1, digest="delta", evidence_sets=1,
             facts=1, documents=1, observations=1, source_proofs=1)
def emit(event):
    print(json.dumps(dict(protocol=1, seal=seal, **event)), flush=True)
if os.environ["HHREADY_ACTION"] == "prepare":
    cache = state / "learning-cache"
    cache.mkdir(exist_ok=True)
    (cache / "assembled-v1-fixture.bin").write_text("cache")
    (cache / "source-fixture.integer-v1-19-fixture.bin").write_text("integer")
    emit(dict(event="prepared", kernel="fixture", delta=delta))
    sys.exit(0)
mode = os.environ.get("READINESS_FIXTURE_MODE", "normal")
if mode in ("failed-null", "cancelled-null") and (
        state.parent.name.endswith("-00-1")):
    status = mode.split("-")[0]
    if status == "cancelled":
        while not Path(os.environ["HHREADY_CANCEL"]).exists():
            time.sleep(0.001)
    emit(dict(event="result", status=status, condition=condition,
              generation=None, error="fixture " + status,
              shutdown="complete"))
    sys.exit(1)
if mode == "close-and-hang":
    os.close(1)
    os.close(2)
    time.sleep(30)
if mode == "cancel":
    while not Path(os.environ["HHREADY_CANCEL"]).exists():
        time.sleep(0.001)
    emit(dict(event="result", status="cancelled", condition=condition,
              shutdown="complete"))
    sys.exit(1)
cache = state / "learning-cache"
if condition == "base-empty":
    assert not (state / "state").exists() and not cache.exists()
elif condition == "rebuilt-delta":
    assert not cache.exists()
    assert not any(".integer-v" in p.name for p in base.rglob("*"))
    assert (state / "state").read_text() == "canonical delta"
else:
    assert (state / "state").read_text() == "canonical delta"
    assert (cache / "assembled-v1-fixture.bin").exists()
if condition != "base-fallback":
    assert (base / "manifest").exists()
components = [dict(component=name, calls=1, failures=0,
                   inclusive_ns=10, exclusive_ns=10)
    for name in ("extraction", "conversion", "sparse_counts", "mepo", "io",
                 "selector", "ranking")]
counters = {name: 0 for name in ("base_hits", "base_misses",
    "base_reextractions", "base_feature_rows", "selector_feature_rows",
    "goal_feature_rows", "conversions", "selector_conversions",
    "goal_conversions", "bytes_read", "bytes_written")}
counters.update(bytes_read=42, goal_feature_rows=1)
if condition == "base-fallback":
    counters.update(base_misses=1, base_reextractions=1, base_feature_rows=2)
else:
    counters["base_hits"] = 1
emit(dict(event="ready", certified=True, post_load_ns=100,
          ready_wall_ns=time.time_ns()))
if condition == "base-empty":
    delta = dict(epoch=0, generation=0, digest="initial", evidence_sets=0,
                 facts=0, documents=0, observations=0, source_proofs=0)
emit(dict(event="result", status="ready", condition=condition, delta=delta,
    shutdown="complete", post_load_ns=100, theory_load_ns=20,
    measurements_valid=True, invalid_measurement_phases=[],
    components=components, counters=counters,
    cache="assembled-hit" if condition == "cached-delta" else "memory-rebuilt",
    canonical="canonical", model="model", epoch=0,
    generation=0 if condition == "base-empty" else 1,
    pool=["boolTheory.TRUTH"],
    rankings=[dict(identity="q", names=["boolTheory.TRUTH"])],
    candidates=1, documents=1, observations=1,
    source_cache_hits=0, assembled_bytes_read=0, assembled_bytes_written=0))
if mode in ("retired-buffered-writer", "retired-escaped-writer"):
    pid_path = Path(os.environ["READINESS_FIXTURE_WRITER_PID"])
    writer = os.fork()
    if writer:
        # Leader retirement occurs only after the writer is established,
        # including its independent session in the escaped-writer case.
        while not pid_path.exists():
            time.sleep(0.001)
        sys.exit(0)
    if mode == "retired-escaped-writer":
        os.setsid()
    pid_path.write_text(str(os.getpid()))
    release = Path(os.environ["READINESS_FIXTURE_WRITER_RELEASE"])
    while not release.exists():
        time.sleep(0.001)
    emit(dict(event="fixture-drained"))
    print("writer released after leader retirement", flush=True)
    os._exit(0)
'''


@contextlib.contextmanager
def fixture_writer_owner(pid_path):
    """Linux fixture owns/adopts its writer, independently of worker PGIDs."""
    libc = ctypes.CDLL(None, use_errno=True)
    original = ctypes.c_int()
    # PR_GET_CHILD_SUBREAPER and PR_SET_CHILD_SUBREAPER establish an exact
    # parent-child waitpid proof before any fixture descendant is signalled.
    if libc.prctl(37, ctypes.byref(original), 0, 0, 0) != 0:
        raise OSError(ctypes.get_errno(), "get fixture subreaper")
    if libc.prctl(36, 1, 0, 0, 0) != 0:
        raise OSError(ctypes.get_errno(), "set fixture subreaper")
    primary = None
    try:
        yield
    except BaseException as error:
        primary = error
        raise
    finally:
        failures = []
        try:
            if pid_path.exists():
                pid = int(pid_path.read_text())
                owned, _ = os.waitpid(pid, os.WNOHANG)
                if owned == 0:
                    # waitpid proves this is our still-unreaped child, so the
                    # numeric PID cannot have been recycled before this kill.
                    os.kill(pid, signal.SIGTERM)
                    os.waitpid(pid, 0)
        except BaseException as error:
            failures.append(error)
        try:
            if libc.prctl(36, original.value, 0, 0, 0) != 0:
                raise OSError(ctypes.get_errno(), "restore fixture subreaper")
        except BaseException as error:
            failures.append(error)
        if failures:
            if primary is None:
                raise failures[0]
            # Preserve the original assertion/interruption even if cleanup
            # fails; retain diagnostics rather than replacing its cause.
            for error in failures:
                note = "fixture writer cleanup: " + repr(error)
                if hasattr(primary, "add_note"):
                    primary.add_note(note)
                else:
                    print(note, file=sys.stderr)


class DriverTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.directory = Path(self.temp.name)
        self.root = self.directory / "batch"
        self.root.mkdir()
        worker = self.directory / "worker"
        worker.write_text(FAKE)
        worker.chmod(0o755)
        base = self.directory / "base"
        base.mkdir()
        (base / "manifest").write_text("canonical base")
        (base / "bool.base").write_text("canonical row")
        (base / "bool.base.integer-v1-19-fixture.bin").write_text("integer")
        state = self.directory / "delta"
        state.mkdir()
        (state / "state").write_text("canonical delta")
        inventory = self.directory / "inventory"
        stem = self.directory / "boolTheory"
        for suffix in (".dat", ".uo", ".ui", ".sig", ".sml"):
            stem.with_suffix(suffix).write_text("fixture " + suffix)
        inventory.write_text(json.dumps({"schema": "hh-theory-inventory-v1",
            "entries": [{"name": "bool", "data": str(stem.with_suffix(".dat")),
                "object_stem": str(stem), "parent_closure": [],
                "loadability": {"kind": "certified"}}]}))
        theories = self.directory / "theories"
        theories.write_text("bool\n")
        goals = self.directory / "goals"
        goals.write_text("q\tbool\tTRUTH\tmesh\t1\n")
        self.config = {"executable": str(worker), "inventory": str(inventory),
            "theories": str(theories), "goals": str(goals),
            "valid_base": str(base), "delta_state": str(state),
            "store_id": "fixture", "kernel_files": [str(worker)],
            "os_page_cache": "fixture: no eviction, page cache unknown",
            "runtime_environment": {"PATH": os.defpath},
            "samples_per_condition": 20, "timeout_seconds": 3,
            "cancel_grace_seconds": 0.1}
        self.config_path = self.directory / "config.json"

    def tearDown(self):
        self.temp.cleanup()

    def initialize(self):
        self.config_path.write_text(json.dumps(self.config))
        harness.initialize(self.root, self.config_path)
        return harness.verify_seal(self.root)

    def phase4_module(self):
        loader = importlib.machinery.SourceFileLoader(
            "phase4_runtime_fixture", str(DRIVER.parent / "hammer-phase4"))
        spec = importlib.util.spec_from_loader(loader.name, loader)
        module = importlib.util.module_from_spec(spec)
        loader.exec_module(module)
        return module

    def phase4_seal_fixture(self):
        module = self.phase4_module()
        root = self.directory / "phase4-seal"
        root.mkdir()
        executable = self.directory / "phase4-argv"
        executable.write_text("#!/usr/bin/env python3\n"
                              "import json, sys\n"
                              "print(json.dumps(sys.argv[1:]))\n")
        executable.chmod(0o755)
        config = dict(self.config, phase4_executable=str(executable),
                      runtime_arguments=["--sealed-profile"],
                      phase4_environment={"PATH": os.defpath},
                      configuration_files=[])
        config_path = root / "readiness-config.json"
        module.write_json(config_path, config)
        # Real readiness initialization/verification and fake-worker transport;
        # this tiny fixture makes no corpus, native or performance claim.
        (root / "readiness").mkdir()
        harness.initialize(root / "readiness", config_path)
        seal = module.preflight_seal(
            config, [config_path, root / "readiness/seal.json", executable],
            "fixture-source-tree")
        module.write_json(root / "seal.json", seal)
        return module, root, seal

    def test_phase4_top_seal_identity_and_native_arguments(self):
        module, root, seal = self.phase4_seal_fixture()
        self.assertEqual(module.verify(root), seal)
        # Canonical identity is independent of JSON presentation and key order.
        (root / "seal.json").write_text(json.dumps(
            dict(reversed(list(seal.items()))), indent=4))
        (root / "setup.json").write_text("fixture setup")
        module.record_preparation_completion(
            root, seal, module.digest(root / "setup.json"),
            {str(root / "readiness-config.json"):
             module.digest(root / "readiness-config.json")})
        module.run(module.argparse.Namespace(
            root=str(root), profiles=None, name="restarted"))
        argv = json.loads((root / "logs/restarted-0000.log").read_text())
        self.assertEqual(argv, ["--sealed-profile", "run", str(root),
                                "restarted", "32", *module.PROFILES])

    def test_phase4_top_seal_rejects_edits_before_file_or_metadata_use(self):
        module, root, seal = self.phase4_seal_fixture()
        bound_config = (root / "readiness-config.json").read_bytes()
        cases = []
        mutations = {"config": dict(seal["config"],
                                     runtime_arguments=["--changed-profile"]),
                     "profiles": ["mepo-control-128"],
                     "restart_every_source_units": 1,
                     "source_tree": "changed-source-tree",
                     "outcomes": "changed-outcome-declaration",
                     "files": {**seal["files"], "unsealed-path": "changed"},
                     "identity": "changed-identity"}
        for key, value in mutations.items():
            changed = dict(seal, **{key: value})
            cases.append((key + "-changed", changed))
            removed = dict(seal)
            removed.pop(key)
            cases.append((key + "-removed", removed))
        for name in seal["files"]:
            changed = dict(seal, files=dict(seal["files"]))
            changed["files"][name] = "changed-digest"
            cases.append((name + "-digest-changed", changed))
            removed = dict(seal, files=dict(seal["files"]))
            removed["files"].pop(name)
            cases.append((name + "-entry-removed", removed))
        cases.append(("extra-metadata", dict(seal, extra="edited")))
        for label, changed in cases:
            with self.subTest(label=label):
                module.write_json(root / "seal.json", changed)
                # A broken identity must fail before even hashing its file map
                # or loading the separate readiness verifier.
                with mock.patch.object(module, "digest", side_effect=
                                       AssertionError("file map consumed")), \
                     mock.patch.object(module, "readiness_driver", side_effect=
                                       AssertionError("readiness consumed")):
                    with self.assertRaisesRegex(ValueError,
                                                "preflight seal was edited"):
                        module.run(module.argparse.Namespace(
                            root=str(root), profiles=None, name="restarted"))
        self.assertFalse((root / "logs").exists())
        self.assertEqual((root / "readiness-config.json").read_bytes(),
                         bound_config)
        module.write_json(root / "seal.json", seal)
        self.assertEqual(module.verify(root), seal)

    def test_phase4_top_seal_requires_bound_matching_configuration(self):
        module, root, seal = self.phase4_seal_fixture()
        config_path = root / "readiness-config.json"
        for change in ("embedded-config", "missing-config-binding"):
            with self.subTest(change=change):
                changed = json.loads(json.dumps(seal))
                if change == "embedded-config":
                    changed["config"]["runtime_arguments"] = ["--changed"]
                else:
                    changed["files"].pop(str(config_path))
                # Even a newly identified body must agree with its bound file.
                changed["identity"] = module.preflight_identity(changed)
                module.write_json(root / "seal.json", changed)
                with self.assertRaisesRegex(ValueError, "configuration"):
                    module.verify(root)
        module.write_json(root / "seal.json", seal)
        config_path.write_text("{}")
        with self.assertRaisesRegex(ValueError, "changed sealed input"):
            module.verify(root)

    def test_phase4_top_seal_rejects_legacy_schema(self):
        module = self.phase4_module()
        module.write_json(self.root / "seal.json",
                          {"schema": "hh-phase4-preflight-v1"})
        with self.assertRaisesRegex(ValueError, "checked migration"):
            module.verify(self.root)

    def test_preparation_resources_are_separate_from_timed_profile(self):
        self.config["runtime_arguments"] = ["--timed-profile"]
        self.config["preparation_runtime_arguments"] = ["--preparation-profile"]
        self.config["preparation_timeout_seconds"] = 11
        self.config_path.write_text(json.dumps(self.config))
        harness.initialize(self.root, self.config_path)
        seal = harness.verify_seal(self.root)
        self.assertEqual(seal["preparation"]["argv"],
                         [self.config["executable"], "--preparation-profile"])
        self.assertEqual(harness.worker_argv(seal["config"]),
                         [self.config["executable"], "--timed-profile"])
        self.assertEqual(harness.worker_timeout(seal["config"]),
                         self.config["timeout_seconds"])
        self.assertEqual(harness.worker_timeout(seal["config"], True), 11)

    def test_preparation_resources_default_to_existing_timed_configuration(self):
        config = {"executable": "worker", "runtime_arguments": ["--old"],
                  "timeout_seconds": 17}
        self.assertEqual(harness.worker_argv(config, True),
                         harness.worker_argv(config))
        self.assertEqual(harness.worker_timeout(config, True), 17)

    def test_bad_preparation_resources_preserve_owned_retry_inputs(self):
        markers = [self.root / "inputs/marker", self.root / "preparation/marker"]
        for marker in markers:
            marker.parent.mkdir()
            marker.write_text("preserve")
        cases = [("preparation_runtime_arguments", value)
                 for value in ("bad", [None], [""], ["x\0y"])]
        cases += [("preparation_timeout_seconds", value)
                  for value in (0, True, float("nan"), 86401)]
        for key, value in cases:
            with self.subTest(key=key, value=value):
                config = dict(self.config, **{key: value})
                self.config_path.write_text(json.dumps(config))
                with mock.patch.object(harness, "run_worker",
                                       side_effect=AssertionError("unexpected launch")):
                    with self.assertRaises(ValueError):
                        harness.initialize(self.root, self.config_path)
                self.assertEqual([marker.read_text() for marker in markers],
                                 ["preserve", "preserve"])

    def native_receipt_fixture(self):
        module = self.phase4_module()
        root = self.directory / "native-receipt"
        root.mkdir()
        base = root / "base"
        base.mkdir()
        (base / "manifest").write_text("base manifest")
        inventory = root / "inventory"
        inventory.write_text("inventory")
        executable = root / "phase4-native"
        executable.write_text("native bytes")
        readiness = root / "readiness-native"
        readiness.write_text("readiness bytes")
        runtime = root / "runtime-files.json"
        runtime.write_text(json.dumps({"schema": "hh-phase4-runtime-files-v1",
                                       "files": [], "provenance": "fixture"}))
        config = {"inventory": str(inventory), "valid_base": str(base),
                  "phase4_executable": str(executable),
                  "executable": str(readiness), "theory_files": [str(runtime)],
                  "configuration_files": [], "runtime_arguments": ["--timed"],
                  "preparation_runtime_arguments": ["--prepare"],
                  "preparation_resources": {"artifact_workers": 2,
                                             "setup_workers": 1}}
        for name in ("inputs.json", "environment.digest", "theories",
                     "readiness-goals.tsv", "readiness-delta/state"):
            path = root / name
            path.parent.mkdir(exist_ok=True)
            path.write_text("captured fixture")
        (root / "suite.json").write_text(json.dumps(
            {"episodes": [{"theory": "bool"}, {"theory": "min"}]}))
        for arm in ("paired", "restarted"):
            for episode in ("bool", "min"):
                state = root / "evaluation" / arm / episode / "incremental/state"
                state.mkdir(parents=True)
                (state / "state.lock").write_text("")
        archive = root / "native-stage-config.json"
        archive.write_text(json.dumps(config))
        (root / "readiness-config.json").write_text(json.dumps(config))
        log = root / "native.log"
        log.write_text("mocked native success")
        receipt = module.native_success_receipt(
            root, config, {"commit": "fixture", "tree": "fixture-tree"}, archive,
            {"kind": "native-exit-0", "exit_code": 0,
             "evidence": {str(log): module.digest(log)}})
        (root / "native-success.json").write_text(json.dumps(receipt))
        return module, root, config, receipt

    def test_native_success_receipt_binds_config_inputs_runtime_and_layouts(self):
        module, root, config, receipt = self.native_receipt_fixture()
        def git(arguments, **kwargs):
            return "fixture-tree\n" if arguments[1] == "rev-parse" else ""
        with mock.patch.object(module.subprocess, "check_output", git):
            self.assertEqual(module.validate_native_success(root, config), receipt)
            self.assertEqual(len(receipt["layouts"]), 4)
            adjusted = dict(config, preparation_timeout_seconds=10800)
            module.validate_native_success(root, adjusted)
            for changed in (dict(adjusted, preparation_runtime_arguments=["other"]),
                            dict(adjusted, inventory="changed")):
                with self.assertRaises(ValueError):
                    module.validate_native_success(root, changed)
            for name in ("inputs.json", "runtime-files.json", "phase4-native"):
                path = root / name
                original = path.read_bytes()
                path.write_bytes(original + b"changed")
                with self.assertRaises((ValueError, json.JSONDecodeError)):
                    module.validate_native_success(root, config)
                path.write_bytes(original)
            outcome = root / "evaluation/paired/bool/paired.jsonl"
            outcome.write_text("outcome")
            with self.assertRaises(ValueError):
                module.validate_native_success(root, config)
            outcome.unlink()
            for sealed in (root / "seal.json", root / "readiness/seal.json"):
                sealed.parent.mkdir(exist_ok=True)
                sealed.write_text("sealed")
                with self.assertRaises(ValueError):
                    module.finish_preparation(root, config)
                sealed.unlink()
            observations = root / "readiness/observations"
            observations.mkdir()
            with self.assertRaises(ValueError):
                module.validate_native_success(root, config)
            observations.rmdir()
            # Dropping a bound entry cannot turn mutation into valid reuse.
            incomplete = dict(receipt, files=dict(receipt["files"]))
            incomplete["files"].pop(str(root / "inputs.json"))
            (root / "native-success.json").write_text(json.dumps(incomplete))
            with self.assertRaises(ValueError):
                module.validate_native_success(root, config)

    def test_resume_preparation_requires_receipt_and_uses_shared_finalizer(self):
        module, root, config, _ = self.native_receipt_fixture()
        args = module.argparse.Namespace(root=str(root))
        with mock.patch.object(module, "finish_preparation") as finish:
            module.resume_preparation(args)
        finish.assert_called_once_with(root, config)
        (root / "native-success.json").unlink()
        with self.assertRaises(ValueError):
            module.validate_native_success(root, config)

    def finalization_fixture(self):
        module, root, _, _ = self.native_receipt_fixture()
        executable = root / "phase4-native"
        executable.write_text("""#!/usr/bin/env python3
import json, sys
from pathlib import Path
assert sys.argv[1] == "dry-run"
root = Path(sys.argv[2])
launches = root / "native-launches"
with launches.open("a") as output:
    output.write("dry-run\\n")
fail = root / "fail-native"
if fail.exists() and len(launches.read_text().splitlines()) == 2:
    fail.unlink()
    sys.exit(7)
(root / "setup.json").write_text(json.dumps({"resume": "Empty"}))
""")
        executable.chmod(0o755)
        worker = Path(self.config["executable"])
        worker.write_text(FAKE.replace(
            '    cache = state / "learning-cache"',
            '    count = Path(os.environ["FIXTURE_PREPARE_COUNT"])\n'
            '    with count.open("a") as output:\n'
            '        output.write("prepare\\n")\n'
            '    cache = state / "learning-cache"', 1))
        for target, source in (("theories", "theories"),
                               ("readiness-goals.tsv", "goals")):
            (root / target).write_bytes(Path(self.config[source]).read_bytes())
        (root / "readiness-delta/state").write_text("canonical delta")
        environment = {"PATH": os.defpath,
                       "FIXTURE_PREPARE_COUNT": str(root / "prepare-count")}
        config = dict(self.config, phase4_executable=str(executable),
                      theories=str(root / "theories"),
                      goals=str(root / "readiness-goals.tsv"),
                      delta_state=str(root / "readiness-delta"),
                      theory_files=[], runtime_arguments=[],
                      preparation_runtime_arguments=[],
                      preparation_timeout_seconds=3,
                      preparation_resources={"artifact_workers": 2,
                                             "setup_workers": 1},
                      runtime_environment=environment,
                      configuration_files=[], phase4_environment={
                          "PATH": os.defpath,
                          **{key: str(worker) for key in
                             ("HOL4_EPROVER_EXECUTABLE",
                              "HOL4_VAMPIRE_EXECUTABLE",
                              "HOL4_ZIPPERPOSITION_EXECUTABLE")}})
        module.write_json(root / "readiness-config.json", config)
        archive = root / "native-stage-config.json"
        module.write_json(archive, config)
        receipt = module.native_success_receipt(
            root, config, module.source_identity(), archive,
            {"kind": "native-exit-0", "exit_code": 0,
             "evidence": {str(root / "native.log"):
                          module.digest(root / "native.log")}})
        module.write_json(root / "native-success.json", receipt)
        return module, root, config

    def readiness_bytes(self, root):
        return {str(path.relative_to(root)): path.read_bytes()
                for path in (root / "readiness").rglob("*")
                if path.is_file()}

    def test_finalization_resumes_each_published_stage_without_reprepare(self):
        for boundary in ("readiness", "top", "dry-run"):
            with self.subTest(boundary=boundary), \
                 tempfile.TemporaryDirectory() as directory:
                # Each boundary gets an independent fixture and real workers.
                original = self.directory
                self.directory = Path(directory)
                try:
                    module, root, config = self.finalization_fixture()
                    if boundary == "readiness":
                        patch = mock.patch.object(module, "publish_preflight",
                            side_effect=OSError("fixture after readiness"))
                    elif boundary == "top":
                        patch = mock.patch.object(module, "dry_run",
                            side_effect=OSError("fixture after top"))
                    else:
                        (root / "fail-native").touch()
                        patch = contextlib.nullcontext()
                    error = RuntimeError if boundary == "dry-run" else OSError
                    message = ("native exit 7" if boundary == "dry-run"
                               else "fixture")
                    with patch, self.assertRaisesRegex(error, message):
                        module.finish_preparation(root, config)
                    frozen = self.readiness_bytes(root)
                    self.assertTrue((root / "readiness/seal.json").is_file())
                    completion = root / "preparation-complete.json"
                    self.assertFalse(completion.exists())
                    top = root / "seal.json"
                    top_bytes = top.read_bytes() if top.exists() else None
                    if boundary == "dry-run":
                        self.assertEqual((root / "native-launches")
                                         .read_text().splitlines(),
                                         ["dry-run", "dry-run"])
                    args = module.argparse.Namespace(root=str(root))
                    with mock.patch.object(harness, "initialize", side_effect=
                                           AssertionError("second prepare")), \
                         mock.patch.object(module, "readiness_driver",
                                           return_value=harness):
                        module.resume_preparation(args)
                        seal = module.verify(root)
                        module.verify_preparation_completion(root, seal)
                        launches = (root / "native-launches").read_bytes()
                        module.resume_preparation(args)
                    self.assertEqual(self.readiness_bytes(root), frozen)
                    if top_bytes is not None:
                        self.assertEqual(top.read_bytes(), top_bytes)
                    self.assertEqual((root / "prepare-count").read_text(),
                                     "prepare\n")
                    self.assertEqual((root / "native-launches").read_bytes(),
                                     launches)
                    expected = 4 if boundary == "dry-run" else 2
                    self.assertEqual(len(launches.splitlines()), expected)
                finally:
                    self.directory = original

    def test_finalization_rejects_changed_sealed_stages_and_outcomes(self):
        module, root, config = self.finalization_fixture()
        with mock.patch.object(module, "publish_preflight", side_effect=
                               OSError("fixture after readiness")):
            with self.assertRaises(OSError):
                module.finish_preparation(root, config)
        frozen = self.readiness_bytes(root)
        changed_config = dict(config, runtime_arguments=["--changed"])
        module.write_json(root / "readiness-config.json", changed_config)
        with self.assertRaisesRegex(ValueError, "configuration/root mismatch"):
            module.resume_preparation(
                module.argparse.Namespace(root=str(root)))
        module.write_json(root / "readiness-config.json", config)
        for name in ("inputs.json", "phase4-native"):
            path = root / name
            original = path.read_bytes()
            path.write_bytes(original + b"changed")
            with self.assertRaisesRegex(ValueError, "native-stage input/file"):
                module.finish_preparation(root, config)
            path.write_bytes(original)
        ready_path = root / "readiness/seal.json"
        changed = json.loads(ready_path.read_text())
        changed["config"]["runtime_arguments"] = ["--changed"]
        changed["identity"] = harness.identity({
            key: value for key, value in changed.items()
            if key not in ("identity", "preparation")})
        module.write_json(ready_path, changed)
        with self.assertRaisesRegex(ValueError, "configuration differs"):
            module.resume_preparation(
                module.argparse.Namespace(root=str(root)))
        ready_path.write_bytes(frozen["readiness/seal.json"])
        bound = root / "readiness/inputs/delta-state/learning-cache"
        cache = next(bound.iterdir())
        original = cache.read_bytes()
        cache.write_bytes(original + b"changed")
        with self.assertRaisesRegex(ValueError, "sealed input bytes changed"):
            module.finish_preparation(root, config)
        cache.write_bytes(original)
        for path in (root / "readiness/observations",
                     root / "evaluation/paired/bool/paired.jsonl"):
            if path.name == "observations":
                path.mkdir()
            else:
                path.write_text("x")
            with self.assertRaises(ValueError):
                module.finish_preparation(root, config)
            if path.is_dir():
                path.rmdir()
            else:
                path.unlink()
        for value in ({"schema": "hh-phase4-preflight-v1"},
                      {"schema": module.PREFLIGHT_SCHEMA, "identity": "bad"}):
            module.write_json(root / "seal.json", value)
            with self.assertRaises(ValueError):
                module.finish_preparation(root, config)
            (root / "seal.json").unlink()
        self.assertEqual(self.readiness_bytes(root), frozen)
        module.finish_preparation(root, config)
        seal = module.verify(root)
        completion_path = root / "preparation-complete.json"
        completion = json.loads(completion_path.read_text())
        launches = (root / "native-launches").read_bytes()
        for key, value in (("identity", "bad"),
                           ("preflight_identity", "other"),
                           ("setup_sha256", "other"), ("evidence", {})):
            changed = dict(completion, **{key: value})
            if key != "identity":
                changed["identity"] = module.preflight_identity(changed)
            module.write_json(completion_path, changed)
            with self.assertRaisesRegex(ValueError, "completion receipt"):
                module.finish_preparation(root, config)
            with self.assertRaises(ValueError):
                module.run(module.argparse.Namespace(
                    root=str(root), profiles=None, name="paired"))
        module.write_json(completion_path, completion)
        setup = root / "setup.json"
        original = setup.read_bytes()
        setup.write_bytes(original + b"changed")
        with self.assertRaisesRegex(ValueError, "completion receipt"):
            module.finish_preparation(root, config)
        setup.write_bytes(original)
        self.assertEqual((root / "native-launches").read_bytes(), launches)
        module.verify_preparation_completion(root, seal)
        # Explicit later setup checks retain a valid completion receipt.
        module.dry_run(root)
        module.verify_preparation_completion(root, seal)

    def test_run_rejects_unfinished_preparation_without_native_launch(self):
        module, root, config = self.finalization_fixture()
        with mock.patch.object(module, "dry_run", side_effect=
                               OSError("fixture before dry-run")):
            with self.assertRaises(OSError):
                module.finish_preparation(root, config)
        with self.assertRaisesRegex(ValueError, "preparation incomplete"):
            module.run(module.argparse.Namespace(
                root=str(root), profiles=None, name="paired"))
        self.assertFalse((root / "native-launches").exists())

    def test_phase4_runtime_files_exact_manifest(self):
        module = self.phase4_module()
        target = self.directory / "support"
        target.write_text("support bytes")
        alias = self.directory / "support-alias"
        alias.symlink_to(target)
        manifest = self.directory / "runtime-files.json"
        good = {"schema": "hh-phase4-runtime-files-v1",
                "files": [str(alias), str(target)]}
        manifest.write_text(json.dumps(good))
        self.assertEqual(module.runtime_files(None), [])
        self.assertEqual(module.runtime_files(str(manifest)),
                         [str(manifest), str(alias), str(target)])
        invalid = [[], {"schema": "wrong", "files": []},
                   {"schema": good["schema"], "files": "bad"}]
        invalid += [{"schema": good["schema"], "files": paths} for paths in
                    ([7], ["relative"], [str(alias), str(alias)],
                     [str(self.directory / "missing")], [str(manifest)],
                     [str(self.directory) + "/nested/../support"])]
        for value in invalid:
            with self.subTest(value=value):
                manifest.write_text(json.dumps(value))
                with self.assertRaises(ValueError):
                    module.runtime_files(str(manifest))
        with self.assertRaises(ValueError):
            module.runtime_files("relative.json")

    def test_phase4_runtime_files_config_before_native(self):
        module = self.phase4_module()
        producer = module.source_identity()
        executable = self.directory / "src/holyhammer/phase4-process.exe"
        executable.parent.mkdir(parents=True)
        executable.write_text("fixture native bytes; transport intercepted")
        alias = self.directory / "support-alias"
        alias.symlink_to(self.directory / "boolTheory.sig")
        manifest = self.directory / "runtime-files.json"
        manifest.write_text(json.dumps(
            {"schema": "hh-phase4-runtime-files-v1", "files": [str(alias)]}))
        args = module.argparse.Namespace(
            root=str(self.directory / "phase4"), runtime_files=str(manifest),
            inventory=self.config["inventory"], base=self.config["valid_base"],
            prepare_workers=8, setup_workers=2, prepare_maxheap=24576)
        captured = []

        class BeforeNative(Exception):
            pass

        def transport(config, root, arguments, label, preparation=False):
            captured.append((config, arguments, preparation))
            raise BeforeNative()

        # Isolate ambient configuration/discovery and the native boundary.
        pins = {key: self.config["executable"] for key in
                ("HOL4_EPROVER_EXECUTABLE", "HOL4_VAMPIRE_EXECUTABLE",
                 "HOL4_ZIPPERPOSITION_EXECUTABLE")}
        with mock.patch.object(module, "native", transport), \
             mock.patch.object(module, "REPOSITORY", self.directory), \
             mock.patch.object(module, "source_identity", \
                               return_value=producer), \
             mock.patch.object(module, "runtime_dependencies", \
                               return_value=[]), \
             mock.patch.object(module.Path, "home", \
                               return_value=self.directory), \
             mock.patch.dict(os.environ, pins):
            with self.assertRaises(BeforeNative):
                module.prepare(args)
            config, arguments, preparation = captured[0]
            self.assertEqual(config["theory_files"],
                             [str(manifest), str(alias)])
            self.assertEqual(config["runtime_arguments"],
                             ["--gcthreads=1", "--maxheap=8192"])
            self.assertEqual(config["preparation_runtime_arguments"],
                             ["--gcthreads=2", "--maxheap=24576"])
            self.assertEqual(arguments[-2:], ["8", "2"])
            self.assertTrue(preparation)
            manifest.write_text(json.dumps({
                "schema": "hh-phase4-runtime-files-v1",
                "files": [str(self.directory / "missing")]}))
            args.root = str(self.directory / "rejected")
            with self.assertRaises(ValueError):
                module.prepare(args)
            self.assertFalse(Path(args.root).exists())
            self.assertEqual(len(captured), 1)

    def test_runtime_alias_initialize_and_retarget_seal(self):
        first = self.directory / "boolTheory.sig"
        second = self.directory / "boolTheory.sml"
        alias = self.directory / "support-alias"
        alias.symlink_to(first)
        self.config["theory_files"] = [str(alias)]
        seal = self.initialize()  # Actual fixture transport, no native claim.
        self.assertEqual(seal["config"]["theory_files"], [str(alias)])
        self.assertIn(str(alias), seal["theory_files"])
        for suffix in (".dat", ".uo", ".ui", ".sig", ".sml"):
            self.assertIn(str((self.directory / ("boolTheory" + suffix))
                              .resolve()), seal["theory_files"])
        alias.unlink()
        alias.symlink_to(second)  # Different bytes, target already sealed.
        with self.assertRaisesRegex(ValueError,
                                    "sealed theory output changed"):
            harness.verify_seal(self.root)
        alias.unlink()
        with self.assertRaises(OSError):
            harness.verify_seal(self.root)
        alias.symlink_to(first)
        original = first.read_bytes()
        first.write_bytes(original + b" changed")
        with self.assertRaisesRegex(ValueError,
                                    "sealed theory output changed"):
            harness.verify_seal(self.root)
        first.write_bytes(original)
        harness.verify_seal(self.root)

    def select_layout(self, layout):
        directory = self.directory / (
            "sigobj" if layout == "sigobj" else "layout-" + layout)
        loader_directory = directory
        if layout == "munged":
            directory = directory / ".hol" / "objs"
        directory.mkdir(parents=True)
        outputs = {}
        for suffix in (".dat", ".uo", ".ui", ".sig", ".sml"):
            path = directory / ("boolTheory" + suffix)
            path.write_text("selected fixture " + suffix)
            outputs[suffix] = path
        loader_stem = loader_directory / "boolTheory"
        inventory = {"schema": "hh-theory-inventory-v1", "entries": [
            {"name": "bool", "data": str(outputs[".dat"]),
             "object_stem": str(loader_stem), "parent_closure": [],
             "loadability": {"kind": "certified"}}]}
        Path(self.config["inventory"]).write_text(json.dumps(inventory))
        return outputs, loader_stem

    def test_selected_output_layouts_and_generated_source_seals(self):
        for layout in ("ordinary", "sigobj", "munged"):
            with self.subTest(layout=layout):
                outputs, loader_stem = self.select_layout(layout)
                if layout == "munged":
                    self.assertFalse(loader_stem.with_suffix(".uo").exists())
                    self.assertFalse(loader_stem.with_suffix(".ui").exists())
                self.root = self.directory / ("batch-" + layout)
                self.root.mkdir()
                seal = self.initialize()
                self.assertEqual(set(seal["theory_files"]),
                    {str(path.resolve()) for path in outputs.values()})
                for suffix in (".sig", ".sml"):
                    with self.subTest(generated_source=suffix):
                        path = outputs[suffix]
                        original = path.read_bytes()
                        path.write_bytes(original + b" changed")
                        with self.assertRaisesRegex(ValueError,
                                "sealed theory output changed"):
                            harness.verify_seal(self.root)
                        path.write_bytes(original)
                        harness.verify_seal(self.root)
                        path.unlink()
                        with self.assertRaisesRegex(ValueError,
                                "missing required theory output"):
                            harness.verify_seal(self.root)
                        path.write_bytes(original)
                        harness.verify_seal(self.root)

    def test_same_name_decoys_cannot_replace_selected_outputs(self):
        outputs, loader_stem = self.select_layout("munged")
        seal = self.initialize()
        decoy = loader_stem.with_suffix(".uo")
        decoy.write_text("unselected same-name output")
        self.assertNotIn(str(decoy.resolve()), seal["theory_files"])
        harness.verify_seal(self.root)
        decoy.write_text("changed unselected output")
        harness.verify_seal(self.root)
        outputs[".uo"].write_text("changed selected output")
        with self.assertRaisesRegex(ValueError,
                "sealed theory output changed"):
            harness.verify_seal(self.root)

    def test_missing_required_outputs_reject_even_with_decoys(self):
        outputs, loader_stem = self.select_layout("munged")
        for suffix, path in outputs.items():
            loader_stem.with_suffix(suffix).write_text("unselected decoy")
            original = path.read_bytes()
            path.unlink()
            with self.subTest(missing=suffix):
                with self.assertRaisesRegex(ValueError,
                        "missing required theory output"):
                    self.initialize()
                self.assertFalse((self.root / "seal.json").exists())
            path.write_bytes(original)

    def test_selected_parent_and_supplemental_closure_are_sealed(self):
        outputs, _ = self.select_layout("munged")
        parent_directory = self.directory / "sigobj"
        parent_directory.mkdir()
        parent_outputs = []
        for suffix in (".dat", ".uo", ".ui", ".sig", ".sml"):
            path = parent_directory / ("parentTheory" + suffix)
            path.write_text("parent fixture " + suffix)
            parent_outputs.append(path)
        inventory_path = Path(self.config["inventory"])
        inventory = json.loads(inventory_path.read_text())
        inventory["entries"][0]["parent_closure"] = [{"name": "parent"}]
        inventory["entries"].append({"name": "parent",
            "data": str(parent_outputs[0]), "parent_closure": [],
            "object_stem": str(parent_directory / "parentTheory"),
            "loadability": {"kind": "certified"}})
        inventory_path.write_text(json.dumps(inventory))
        supplemental = self.directory / "supplemental.sml"
        supplemental.write_text("explicit non-theory dependency")
        self.config["theory_files"] = [str(supplemental)]
        seal = self.initialize()
        expected = list(outputs.values()) + parent_outputs + [supplemental]
        self.assertEqual(set(seal["theory_files"]),
                         {str(path.resolve()) for path in expected})
        self.assertIn(self.config["executable"], seal["external_files"])
        parent_outputs[-1].write_text("changed parent source")
        with self.assertRaisesRegex(ValueError,
                "sealed theory output changed"):
            harness.verify_seal(self.root)

    def test_inconsistent_theory_layout_and_duplicate_rows_reject(self):
        outputs, loader_stem = self.select_layout("munged")
        inventory_path = Path(self.config["inventory"])
        original = inventory_path.read_text()
        inventory = json.loads(original)
        inventory["entries"][0]["object_stem"] = str(
            loader_stem.parent / "otherTheory")
        inventory_path.write_text(json.dumps(inventory))
        with self.assertRaisesRegex(ValueError, "loader/data layout mismatch"):
            harness.manifest_files(self.config)
        inventory = json.loads(original)
        inventory["entries"][0]["data"] = str(
            outputs[".dat"].parent / "otherTheory.dat")
        inventory_path.write_text(json.dumps(inventory))
        with self.assertRaisesRegex(ValueError, "theory/data name mismatch"):
            harness.manifest_files(self.config)
        inventory = json.loads(original)
        inventory["entries"].append(dict(inventory["entries"][0]))
        inventory_path.write_text(json.dumps(inventory))
        with self.assertRaisesRegex(ValueError, "duplicate inventory theory"):
            harness.manifest_files(self.config)

    def boundary_successor(self, seal, label):
        seal["config"]["runtime_environment"].pop("READINESS_FIXTURE_MODE",
                                                 None)
        working = harness.setup(self.root, "base-empty",
                                self.root / (label + "-successor"))
        result = harness.certify(harness.run_worker(
            self.root, seal, "base-empty", working), seal, "base-empty")
        self.assertTrue(result["valid"], result["invalid_reasons"])
        self.assertEqual(result["exit_code"], 0)
        self.assertGreater(result["peak_rss_bytes"], 0)

    def exercise_owner_boundary(self, seal, stage, order):
        marker = RuntimeError("owned boundary " + stage)
        later = RuntimeError("later cleanup boundary")
        owners, spawned, receipts, signals, unrelated = [], [], [], [], []
        fired = False
        late_sent = False
        original_init = harness.WorkerOwner.__init__
        original_finish = harness.WorkerOwner.finish
        original_spawn, original_wait = os.posix_spawn, os.wait4
        original_close, original_kill = os.close, os.killpg
        original_mask, original_handler = signal.pthread_sigmask, signal.signal
        original_selector = harness.selectors.DefaultSelector
        original_fdopen, original_open = os.fdopen, Path.open
        saved_mask = original_mask(signal.SIG_BLOCK, set())
        saved_handlers = {n: signal.getsignal(n)
                          for n in harness.WorkerOwner.signals}
        def remember(owner):
            original_init(owner)
            owners.append(owner)
        def fault():
            nonlocal fired
            if fired:
                return
            fired = True
            if order == "signal-first":
                original_mask(signal.SIG_BLOCK, {signal.SIGINT})
                os.kill(os.getpid(), signal.SIGINT)
            raise marker
        def later_signal(owner):
            nonlocal late_sent
            if (order == "ordinary-first" and owner.first is marker and
                    not late_sent):
                late_sent = True
                original_mask(signal.SIG_BLOCK, {signal.SIGINT})
                os.kill(os.getpid(), signal.SIGINT)
                owner.capture(lambda: (_ for _ in ()).throw(later))
                owner.admit_pending()
        def finish(owner):
            later_signal(owner)
            return original_finish(owner)
        def spawn(*args, **kwargs):
            pid = original_spawn(*args, **kwargs)
            spawned.append(pid)
            return pid
        def wait(pid, options):
            if stage == "wait" and not fired:
                fault()
            receipt = original_wait(pid, options)
            if receipt[0]:
                receipts.append(receipt)
            return receipt
        def kill(pid, number):
            self.assertNotIn(pid, {row[0] for row in receipts})
            signals.append((pid, number))
            if stage == "signal" and not fired:
                fault()
            return original_kill(pid, number)
        def close(descriptor):
            owner = owners[-1]
            if (stage == "writer-close" and not fired and
                    owner.process is not None and owner.process.pid and
                    owner.writer is None):
                original_close(descriptor)
                # Actual reuse of the just-consumed raw descriptor must not
                # become renewed owner authority after a post-close failure.
                target = os.open(self.directory / "unrelated", os.O_CREAT |
                                 os.O_RDWR, 0o600)
                if target != descriptor:
                    os.dup2(target, descriptor)
                    original_close(target)
                unrelated.append(descriptor)
                fault()
                return
            return original_close(descriptor)
        class Proxy:
            def __init__(self, resource, kind):
                self.resource, self.kind = resource, kind
            def __getattr__(self, name):
                return getattr(self.resource, name)
            def __enter__(self):
                self.resource.__enter__()
                return self
            def __exit__(self, kind, error, traceback):
                return self.resource.__exit__(kind, error, traceback)
            def register(self, *args, **kwargs):
                if stage == "selector-setup":
                    fault()
                return self.resource.register(*args, **kwargs)
            def select(self, *args, **kwargs):
                if stage in ("monitor", "signal", "wait",
                             "cleanup-block", "cleanup-query"):
                    if stage == "monitor":
                        fault()
                    elif not owners[-1].closing:
                        raise marker
                return self.resource.select(*args, **kwargs)
            def close(self):
                self.resource.close()
                if stage == self.kind + "-close":
                    fault()
        def selector():
            return Proxy(original_selector(), "selector")
        def fdopen(*args, **kwargs):
            return Proxy(original_fdopen(*args, **kwargs), "stdout")
        def log_open(path, *args, **kwargs):
            if path.name == "worker.log":
                if stage == "log-setup":
                    fault()
                return Proxy(original_open(path, *args, **kwargs), "log")
            return original_open(path, *args, **kwargs)
        def mask(how, values):
            owner = owners[-1] if owners else None
            if owner is not None and owner.closing:
                later_signal(owner)
            result = original_mask(how, values)
            if owner is not None and owner.closing:
                if (stage == "cleanup-block" and how == signal.SIG_BLOCK
                        and values):
                    fault()
                if (stage == "cleanup-query" and how == signal.SIG_BLOCK
                        and not values):
                    fault()
                if stage == "mask-restore" and how == signal.SIG_SETMASK:
                    fault()
            return result
        def handler(number, value):
            if owners and owners[-1].closing:
                later_signal(owners[-1])
            result = original_handler(number, value)
            if (owners and owners[-1].closing and value is
                    saved_handlers[number] and
                    stage == "handler-" + str(number)):
                fault()
            return result
        seal["config"]["runtime_environment"]["READINESS_FIXTURE_MODE"] = (
            "close-and-hang" if stage in ("writer-close", "selector-setup",
                "log-setup", "monitor", "signal", "wait", "cleanup-block",
                "cleanup-query") else "normal")
        working = harness.setup(self.root, "base-empty",
                                self.root / (stage + "-" + order))
        caught = None
        try:
            with contextlib.ExitStack() as stack:
                replacements = (
                    (harness.WorkerOwner, "__init__", remember),
                    (harness.WorkerOwner, "finish", finish),
                    (harness.os, "posix_spawn", spawn),
                    (harness.os, "wait4", wait),
                    (harness.os, "killpg", kill),
                    (harness.os, "close", close),
                    (harness.os, "fdopen", fdopen),
                    (harness.selectors, "DefaultSelector", selector),
                    (Path, "open", log_open),
                    (harness.signal, "pthread_sigmask", mask),
                    (harness.signal, "signal", handler))
                for target, name, replacement in replacements:
                    stack.enter_context(mock.patch.object(target, name,
                                                          replacement))
                try:
                    harness.run_worker(self.root, seal, "base-empty", working)
                except BaseException as error:
                    caught = error
            owner = owners[-1]
            self.assertTrue(spawned)
            self.assertTrue(fired, stage)
            if order == "ordinary-first":
                self.assertTrue(late_sent)
            if order == "signal-first" and stage not in (
                    "signal", "wait", "cleanup-block", "cleanup-query"):
                self.assertIsInstance(caught, KeyboardInterrupt)
            else:
                self.assertIs(caught, marker)
            self.assertIs(caught, owner.first)
            if caught is marker:
                frames = []
                current = caught.__traceback__
                while current is not None:
                    frames.append(current)
                    current = current.tb_next
                self.assertIn(owner.traceback, frames)
            if caught is marker:
                self.assertIsNotNone(owner.traceback)
            self.assertEqual({row[0] for row in receipts}, set(spawned))
            self.assertTrue(all(row[2].ru_maxrss > 0 for row in receipts))
            self.assertTrue(owner.process.waited)
            self.assertIsNotNone(owner.process.usage)
            for name in ("selector", "stdout", "log", "reader", "writer"):
                self.assertIsNone(getattr(owner, name), name)
            self.assertEqual(original_mask(signal.SIG_BLOCK, set()),
                             saved_mask)
            for number, value in saved_handlers.items():
                self.assertIs(signal.getsignal(number), value)
            for pid in spawned:
                with self.assertRaises(ChildProcessError):
                    os.waitpid(pid, os.WNOHANG)
            for descriptor in unrelated:
                self.assertEqual(os.write(descriptor, b"still owned"), 11)
                self.assertGreater(os.fstat(descriptor).st_size, 0)
        finally:
            for descriptor in unrelated:
                original_close(descriptor)
        self.boundary_successor(seal, stage + "-" + order)

    @unittest.skipUnless(sys.platform.startswith("linux"),
                         "actual POSIX wait and pending signal ownership")
    def test_all_worker_owner_boundaries_and_both_real_signal_orders(self):
        seal = self.initialize()
        stages = ("writer-close", "selector-setup", "log-setup", "monitor",
            "selector-close", "stdout-close", "log-close", "cleanup-block",
            "cleanup-query", "signal", "wait", "mask-restore") + tuple(
                "handler-" + str(n) for n in harness.WorkerOwner.signals)
        for stage in stages:
            for order in ("ordinary-first", "signal-first"):
                with self.subTest(stage=stage, order=order):
                    self.exercise_owner_boundary(seal, stage, order)

    def test_first_pending_record_survives_later_observation_fault(self):
        owner = harness.WorkerOwner()
        saved = signal.pthread_sigmask(signal.SIG_BLOCK,
                                      {signal.SIGINT, signal.SIGTERM})
        original_pending = signal.sigpending
        original_wait = signal.sigtimedwait
        observations = 0
        marker = RuntimeError("later pending observation")
        first = None
        def pending(numbers, timeout):
            nonlocal observations, first
            observations += 1
            if observations == 2:
                first = owner.first
                os.kill(os.getpid(), signal.SIGTERM)
                raise marker
            return original_wait(numbers, timeout)
        try:
            owner.install()
            os.kill(os.getpid(), signal.SIGINT)
            with mock.patch.object(harness.signal, "sigtimedwait", pending):
                owner.select(RuntimeError("later blocked action"))
            self.assertIsInstance(first, KeyboardInterrupt)
            self.assertIs(owner.first, first)
            self.assertIn(marker, owner.secondary)
            owner.admit_pending()
            self.assertIs(owner.first, first)
            self.assertFalse(original_pending() & set(owner.signals))
        finally:
            owner.finish()
            signal.pthread_sigmask(signal.SIG_SETMASK, saved)
        seal = self.initialize()
        self.boundary_successor(seal, "pending-observation")

    @unittest.skipUnless(sys.platform.startswith("linux"),
                         "actual child wait and terminal observation bound")
    def test_post_kill_bound_with_real_cleanup_receipt(self):
        worker = Path(self.config["executable"])
        worker.write_text(FAKE.replace('if mode == "close-and-hang":',
            'if mode == "close-and-hang":\n'
            '    signal.signal(signal.SIGTERM, signal.SIG_IGN)'))
        worker.chmod(0o755)
        self.config["timeout_seconds"] = 0.1
        self.config["runtime_environment"]["READINESS_FIXTURE_MODE"] = (
            "close-and-hang")
        seal = self.initialize()
        original_init = harness.WorkerOwner.__init__
        original_reap = harness.WorkerProcess.reap
        original_wait, original_kill = os.wait4, os.killpg
        owners, receipts, signals = [], [], []
        withheld = 0
        late = RuntimeError("cleanup after genuine retirement receipt")
        def remember(owner):
            original_init(owner)
            owners.append(owner)
        def reap(process):
            nonlocal withheld
            if not process.owner.closing:
                # Observation is unavailable: no wait primitive is called,
                # and no status/RSS/zero-result receipt is manufactured.
                withheld += 1
                return None
            result = original_reap(process)
            if process.waited and late not in process.owner.secondary:
                raise late
            return result
        def wait(pid, flags):
            result = original_wait(pid, flags)
            if result[0]:
                receipts.append(result)
            return result
        def kill(pid, number):
            self.assertNotIn(pid, {r[0] for r in receipts})
            signals.append((pid, number))
            return original_kill(pid, number)
        working = harness.setup(self.root, "base-empty", self.root / "bound")
        started = time.monotonic()
        with contextlib.ExitStack() as stack:
            for target, name, value in (
                    (harness.WorkerOwner, "__init__", remember),
                    (harness.WorkerProcess, "reap", reap),
                    (harness.os, "wait4", wait),
                    (harness.os, "killpg", kill)):
                stack.enter_context(mock.patch.object(target, name, value))
            with self.assertRaisesRegex(RuntimeError,
                    "worker wait unobserved after kill bound") as caught:
                harness.run_worker(self.root, seal, "base-empty", working)
        self.assertLess(time.monotonic() - started, 3)
        owner = owners[-1]
        self.assertIs(caught.exception, owner.first)
        self.assertGreater(withheld, 0)
        self.assertTrue(owner.process.waited)
        self.assertEqual([r[0] for r in receipts], [owner.process.pid])
        self.assertIs(owner.process.usage, receipts[0][2])
        self.assertGreater(owner.process.usage.ru_maxrss, 0)
        self.assertIn(late, owner.secondary)
        self.assertIn((owner.process.pid, signal.SIGKILL), signals)
        with self.assertRaises(ChildProcessError):
            os.waitpid(owner.process.pid, os.WNOHANG)
        self.assertFalse(owner.restoration_uncertain)
        self.assertTrue(owner.mask_restored)
        self.boundary_successor(seal, "post-kill-bound")

    def isolated_pending_retirement(self, seal, order, failure):
        # Only this isolated real process adopts a default SIGTERM policy.
        # Persistent faulty observation must never kill the test parent.
        original_mask = signal.pthread_sigmask
        original_handler = signal.signal
        original_wait = signal.sigtimedwait
        caller_mask = original_mask(signal.SIG_BLOCK, set())
        caller_handlers = {n: signal.getsignal(n)
                           for n in harness.WorkerOwner.signals}
        owned = set(harness.WorkerOwner.signals)
        original_mask(signal.SIG_UNBLOCK, owned)
        original_handler(signal.SIGTERM, signal.SIG_DFL)
        expected_mask = original_mask(signal.SIG_BLOCK, set())
        expected_handlers = {n: signal.getsignal(n) for n in owned}
        original_init = harness.WorkerOwner.__init__
        original_finish = harness.WorkerOwner.finish
        original_reap = harness.WorkerProcess.reap
        owners = []
        body_error = RuntimeError("original monitor body")
        wait_error = RuntimeError("persistent direct drain unavailable")
        query_error = RuntimeError("unnecessary pending query forbidden")
        observations = 0
        queued = False
        first_signal = None
        def remember(owner):
            original_init(owner)
            owners.append(owner)
        def reap(process):
            if not process.owner.closing and order == "body-first":
                raise body_error
            return original_reap(process)
        def timedwait(numbers, timeout):
            nonlocal observations, first_signal
            observations += 1
            if order == "signal-first" and observations == 1:
                receipt = original_wait(numbers, timeout)
                self.assertIsNotNone(receipt)
                return receipt
            if failure == "persistent" or (
                    failure == "temporary" and observations == 1):
                if first_signal is None and owners:
                    first_signal = owners[-1].first
                raise wait_error
            return original_wait(numbers, timeout)
        def finish(owner):
            nonlocal queued
            original_mask(signal.SIG_BLOCK, owned)
            if order == "signal-first":
                os.kill(os.getpid(), signal.SIGINT)
                # Admit the first actual receipt before any later diagnostic.
                owner.admit_pending()
            os.kill(os.getpid(), signal.SIGTERM)
            queued = True
            return original_finish(owner)
        working = harness.setup(self.root, "base-empty",
            self.root / ("isolated-" + order + "-" + failure))
        caught = None
        try:
            with contextlib.ExitStack() as stack:
                for target, name, value in (
                        (harness.WorkerOwner, "__init__", remember),
                        (harness.WorkerOwner, "finish", finish),
                        (harness.WorkerProcess, "reap", reap),
                        (harness.signal, "sigpending",
                         lambda: (_ for _ in ()).throw(query_error)),
                        (harness.signal, "sigtimedwait", timedwait)):
                    stack.enter_context(mock.patch.object(target, name, value))
                try:
                    harness.run_worker(self.root, seal, "base-empty", working)
                except BaseException as error:
                    caught = error
            owner = owners[-1]
            self.assertTrue(queued)
            self.assertIs(caught, owner.first)
            if order == "body-first":
                self.assertIs(caught, body_error)
                frames = []
                current = caught.__traceback__
                while current is not None:
                    frames.append(current)
                    current = current.tb_next
                self.assertIn(owner.traceback, frames)
            elif order == "signal-first":
                self.assertIsInstance(caught, KeyboardInterrupt)
                self.assertIs(caught, first_signal)
            elif failure == "query-only":
                self.assertIsInstance(caught, KeyboardInterrupt)
            else:
                self.assertIs(caught, wait_error)
            self.assertNotIn(query_error, owner.secondary)
            self.assertTrue(owner.process.waited)
            self.assertGreater(owner.process.usage.ru_maxrss, 0)
            with self.assertRaises(ChildProcessError):
                os.waitpid(owner.process.pid, os.WNOHANG)
            if failure == "persistent":
                self.assertTrue(owner.restoration_uncertain)
                self.assertFalse(owner.mask_restored)
                self.assertTrue(owned <= original_mask(signal.SIG_BLOCK,
                                                       set()))
                self.assertIs(signal.getsignal(signal.SIGTERM), signal.SIG_DFL)
                first = owner.first
                owner.closing = True
                try:
                    # Deliberate recovery only after removing injected faults.
                    owner.restore()
                finally:
                    owner.closing = False
                self.assertIs(owner.first, first)
                self.assertTrue(any(isinstance(e, KeyboardInterrupt)
                                    for e in owner.secondary))
            self.assertFalse(owner.restoration_uncertain)
            self.assertTrue(owner.mask_restored)
            self.assertEqual(original_mask(signal.SIG_BLOCK, set()),
                             expected_mask)
            for number, value in expected_handlers.items():
                self.assertIs(signal.getsignal(number), value)
            self.boundary_successor(seal, order + "-" + failure)
        finally:
            original_mask(signal.SIG_BLOCK, owned)
            for _ in range(len(owned) + 1):
                if original_wait(owned, 0) is None:
                    break
            for number, value in caller_handlers.items():
                original_handler(number, value)
            original_mask(signal.SIG_SETMASK, caller_mask)

    @unittest.skipUnless(sys.platform.startswith("linux"),
                         "isolated actual SIGTERM and wait/RSS controls")
    def test_isolated_pending_delivery_failure_orders_and_recovery(self):
        seal = self.initialize()
        cases = (("body-first", "persistent"),
                 ("signal-first", "persistent"),
                 ("observation-first", "persistent"),
                 ("body-first", "temporary"),
                 ("observation-first", "temporary"),
                 ("body-first", "query-only"))
        for order, failure in cases:
            with self.subTest(order=order, failure=failure):
                result_path = self.directory / (
                    order + "-" + failure + ".json")
                with FixtureChildOwner(timeout=5) as isolation:
                    receipt = isolation.run(
                        lambda: self.isolated_pending_retirement(
                            seal, order, failure),
                        lambda value: result_path.write_text(
                            json.dumps(value)))
                    self.assertIsNotNone(receipt,
                                         "isolated child wait unavailable")
                    self.assertEqual(os.waitstatus_to_exitcode(receipt), 0,
                        result_path.read_text() if result_path.exists() else
                        "isolated child terminated before reporting")
                    self.assertTrue(json.loads(
                        result_path.read_text())["success"])

    def isolated_mask_handoff(self, seal, order, fatal):
        original_mask = signal.pthread_sigmask
        original_handler = signal.signal
        caller_mask = original_mask(signal.SIG_BLOCK, set())
        caller_handlers = {n: signal.getsignal(n)
                           for n in harness.WorkerOwner.signals}
        owned = set(harness.WorkerOwner.signals)
        original_mask(signal.SIG_UNBLOCK, owned)
        original_handler(signal.SIGTERM, signal.SIG_DFL)
        expected_mask = original_mask(signal.SIG_BLOCK, set())
        expected_handlers = {n: signal.getsignal(n) for n in owned}
        original_init = harness.WorkerOwner.__init__
        original_reap = harness.WorkerProcess.reap
        original_finish = harness.WorkerOwner.finish
        owners = []
        body_error = RuntimeError("earlier handoff body")
        mask_error = (KeyboardInterrupt("actual mask handoff fault") if fatal
                      else RuntimeError("actual mask handoff fault"))
        block_error = RuntimeError("reblocking persistently unavailable")
        mutated = False
        delivered = 0
        first_signal = None
        def remember(owner):
            original_init(owner)
            owners.append(owner)
        def reap(process):
            if order == "body-first" and not process.owner.closing:
                raise body_error
            return original_reap(process)
        def finish(owner):
            nonlocal first_signal
            if order == "signal-first":
                original_mask(signal.SIG_BLOCK, owned)
                os.kill(os.getpid(), signal.SIGINT)
                owner.admit_pending()
                first_signal = owner.first
            return original_finish(owner)
        def mask(how, values):
            nonlocal mutated, delivered
            owner = owners[-1] if owners else None
            if owner is not None and owner.closing:
                if mutated and how == signal.SIG_BLOCK and values:
                    guard = signal.getsignal(signal.SIGTERM)
                    self.assertIs(getattr(guard, "__self__", None), owner)
                    os.kill(os.getpid(), signal.SIGTERM)
                    delivered += 1
                    raise block_error
                if (not mutated and how == signal.SIG_SETMASK and
                        values == expected_mask):
                    result = original_mask(how, values)
                    mutated = True
                    raise mask_error
            return original_mask(how, values)
        caught = None
        try:
            working = harness.setup(self.root, "base-empty",
                self.root / ("handoff-" + order + "-" + str(fatal)))
            with contextlib.ExitStack() as stack:
                for target, name, value in (
                        (harness.WorkerOwner, "__init__", remember),
                        (harness.WorkerProcess, "reap", reap),
                        (harness.WorkerOwner, "finish", finish),
                        (harness.signal, "pthread_sigmask", mask)):
                    stack.enter_context(mock.patch.object(target, name, value))
                try:
                    harness.run_worker(self.root, seal, "base-empty", working)
                except BaseException as error:
                    caught = error
            owner = owners[-1]
            self.assertTrue(mutated)
            self.assertGreater(delivered, 0)
            self.assertIs(caught, owner.first)
            expected = (body_error if order == "body-first" else first_signal
                        if order == "signal-first" else mask_error)
            self.assertIs(caught, expected)
            if order != "signal-first":
                frames = []
                current = caught.__traceback__
                while current is not None:
                    frames.append(current)
                    current = current.tb_next
                self.assertIn(owner.traceback, frames)
            self.assertTrue(owner.process.waited)
            self.assertGreater(owner.process.usage.ru_maxrss, 0)
            with self.assertRaises(ChildProcessError):
                os.waitpid(owner.process.pid, os.WNOHANG)
            self.assertTrue(owner.restoration_uncertain)
            self.assertFalse(owner.mask_restored)
            self.assertTrue(all(owner.guards_confirmed.values()))
            self.assertFalse(any(owner.handlers_restored.values()))
            self.assertEqual(original_mask(signal.SIG_BLOCK, set()),
                             expected_mask)
            self.assertIs(getattr(signal.getsignal(signal.SIGTERM),
                                  "__self__", None), owner)
            self.assertIn(block_error, owner.secondary)
            self.assertTrue(any(isinstance(e, KeyboardInterrupt)
                                for e in owner.secondary))
            first = owner.first
            owner.closing = True
            try:
                owner.restore()
            finally:
                owner.closing = False
            self.assertIs(owner.first, first)
            self.assertFalse(owner.restoration_uncertain)
            self.assertTrue(owner.mask_restored)
            for number, value in expected_handlers.items():
                self.assertIs(signal.getsignal(number), value)
            self.assertEqual(original_mask(signal.SIG_BLOCK, set()),
                             expected_mask)
            self.boundary_successor(seal, "handoff-" + order + str(fatal))
        finally:
            original_mask(signal.SIG_BLOCK, owned)
            for _ in range(len(owned) + 1):
                if signal.sigtimedwait(owned, 0) is None:
                    break
            for number, value in caller_handlers.items():
                original_handler(number, value)
            original_mask(signal.SIG_SETMASK, caller_mask)

    @unittest.skipUnless(sys.platform.startswith("linux"),
                         "real default SIGTERM during uncertain mask recovery")
    def test_isolated_post_effect_mask_handoff_and_failed_reblocking(self):
        seal = self.initialize()
        for order in ("body-first", "restore-first", "signal-first"):
            for fatal in (False, True):
                with self.subTest(order=order, fatal=fatal):
                    path = self.directory / (order + str(fatal) + ".json")
                    with FixtureChildOwner(timeout=5) as isolation:
                        status = isolation.run(
                            lambda: self.isolated_mask_handoff(seal, order,
                                                              fatal),
                            lambda value: path.write_text(json.dumps(value)))
                        self.assertEqual(os.waitstatus_to_exitcode(status), 0,
                                         path.read_text())
                        self.assertTrue(json.loads(
                            path.read_text())["success"])

    @unittest.skipUnless(sys.platform.startswith("linux"),
                         "real fenced/adopted child and independent owner")
    def test_fixture_owner_parent_exits_and_nested_worker_retirement(self):
        import readiness_fixture_owner as fixture_owner
        self.config["runtime_environment"]["READINESS_FIXTURE_MODE"] = (
            "close-and-hang")
        seal = self.initialize()
        unrelated_path = self.directory / "unrelated-child-report"
        unrelated_file = self.directory / "unrelated-owned-resource"
        descriptor = os.open(unrelated_file, os.O_CREAT | os.O_RDWR, 0o600)
        saved_mask = signal.pthread_sigmask(signal.SIG_BLOCK, set())
        saved_handlers = {n: signal.getsignal(n)
                          for n in FixtureChildOwner.signals}
        original_sleep = time.sleep
        try:
            with FixtureChildOwner(timeout=5) as unrelated:
                unrelated.acquire(lambda: original_sleep(120),
                    lambda value: unrelated_path.write_text(json.dumps(value)))
                for stage in ("observer", "clock", "sleep", "wait", "signal",
                              "interrupt", "fork-post-effect", "mask-entry"):
                    with self.subTest(stage=stage):
                        marker = RuntimeError("first fixture " + stage)
                        later = RuntimeError("later actual receipt diagnostic")
                        isolation = FixtureChildOwner(timeout=5)
                        nested_path = self.directory / (stage + "-nested-pid")
                        report_path = self.directory / (stage + "-report")
                        original_spawn = os.posix_spawn
                        original_fork = os.fork
                        original_wait = os.wait4
                        original_kill = os.kill
                        original_clock = time.monotonic
                        original_mask = signal.pthread_sigmask
                        original_reap = FixtureChildOwner.reap
                        parent_pid = os.getpid()
                        acquired = []
                        late_fired = False
                        fired = False
                        def child_body():
                            def spawn(*args, **kwargs):
                                pid = original_spawn(*args, **kwargs)
                                nested_path.write_text(str(pid))
                                return pid
                            working = harness.setup(self.root, "base-empty",
                                                    self.root / stage)
                            with mock.patch.object(harness.os, "posix_spawn",
                                                   spawn):
                                harness.run_worker(self.root, seal,
                                                   "base-empty", working)
                        def ready():
                            return (os.getpid() == parent_pid and
                                    isolation.leader is not None and
                                    nested_path.exists())
                        def fault():
                            nonlocal fired
                            if not fired:
                                fired = True
                                raise marker
                        def observe(owner):
                            if ready():
                                if stage == "observer":
                                    fault()
                                if stage == "signal":
                                    owner.kill(owner.leader)
                                if stage == "interrupt":
                                    original_kill(parent_pid, signal.SIGINT)
                        def fork():
                            pid = original_fork()
                            if pid and os.getpid() == parent_pid:
                                acquired.append(pid)
                                if stage == "fork-post-effect":
                                    fault()
                            return pid
                        def clock():
                            if stage == "clock" and ready() and not (
                                    isolation.closing):
                                fault()
                            return original_clock()
                        def sleep(seconds):
                            if stage == "sleep" and ready() and not (
                                    isolation.closing):
                                fault()
                            return original_sleep(seconds)
                        def wait(pid, flags):
                            if stage == "wait" and ready() and not (
                                    isolation.closing):
                                fault()
                            return original_wait(pid, flags)
                        def kill(pid, number):
                            if pid in isolation.receipts:
                                self.fail("signal of retired fixture identity")
                            result = original_kill(pid, number)
                            if (stage == "signal" and ready() and
                                    not isolation.closing):
                                fault()
                            return result
                        def mask(how, values):
                            result = original_mask(how, values)
                            if (stage == "mask-entry" and
                                    os.getpid() == parent_pid and not
                                    isolation.fork_attempted and values):
                                fault()
                            return result
                        def reap(owner, pid):
                            nonlocal late_fired
                            result = original_reap(owner, pid)
                            if (owner is isolation and owner.closing and
                                    pid in owner.receipts and not late_fired):
                                late_fired = True
                                raise later
                            return result
                        caught = None
                        with contextlib.ExitStack() as stack:
                            for target, name, value in (
                                    (fixture_owner.os, "fork", fork),
                                    (fixture_owner.os, "wait4", wait),
                                    (fixture_owner.os, "kill", kill),
                                    (fixture_owner.time, "monotonic", clock),
                                    (fixture_owner.time, "sleep", sleep),
                                    (fixture_owner.signal, "pthread_sigmask",
                                     mask),
                                    (FixtureChildOwner, "reap", reap)):
                                stack.enter_context(mock.patch.object(
                                    target, name, value))
                            try:
                                with isolation:
                                    isolation.run(child_body,
                                        lambda value: report_path.write_text(
                                            json.dumps(value)), observe)
                            except BaseException as error:
                                caught = error
                        self.assertIs(caught, isolation.first)
                        if stage == "interrupt":
                            self.assertIsInstance(caught, KeyboardInterrupt)
                        else:
                            self.assertTrue(fired)
                            self.assertIs(caught, marker)
                            frames = []
                            current = caught.__traceback__
                            while current is not None:
                                frames.append(current)
                                current = current.tb_next
                            self.assertIn(isolation.traceback, frames)
                        self.assertFalse(isolation.children)
                        self.assertFalse(isolation.uncertain)
                        self.assertTrue(isolation.state_restored)
                        self.assertTrue(isolation.subreaper_restored)
                        actual_subreaper = ctypes.c_int()
                        self.assertEqual(isolation.libc.prctl(37,
                            ctypes.byref(actual_subreaper), 0, 0, 0), 0)
                        self.assertEqual(actual_subreaper.value,
                                         isolation.subreaper)
                        self.assertEqual(original_mask(signal.SIG_BLOCK,
                                                       set()),
                                         isolation.original_mask)
                        for number, value in isolation.handlers.items():
                            self.assertIs(signal.getsignal(number), value)
                        if stage != "mask-entry":
                            self.assertTrue(acquired)
                            self.assertTrue(late_fired)
                            self.assertIn(later, isolation.secondary)
                            self.assertIn(acquired[0], isolation.receipts)
                            self.assertTrue(all(r[2].ru_maxrss > 0 for r in
                                                isolation.receipts.values()))
                            if stage != "fork-post-effect":
                                self.assertTrue(nested_path.exists())
                                self.assertIn(int(nested_path.read_text()),
                                              isolation.receipts)
                            for pid in isolation.receipts:
                                with self.assertRaises(ChildProcessError):
                                    os.waitpid(pid, os.WNOHANG)
                        else:
                            self.assertFalse(acquired)
                        self.assertTrue(unrelated.authority(unrelated.leader))
                        self.assertNotIn(unrelated.leader, isolation.receipts)
                        self.assertEqual(os.write(descriptor, b"unrelated"), 9)
                        successor = self.directory / (stage + "-successor")
                        with FixtureChildOwner(timeout=5) as clean:
                            status = clean.run(lambda: None, lambda value:
                                successor.write_text(json.dumps(value)))
                            self.assertEqual(os.waitstatus_to_exitcode(status),
                                             0)
                            self.assertTrue(json.loads(
                                successor.read_text())["success"])
            self.assertEqual(signal.pthread_sigmask(signal.SIG_BLOCK, set()),
                             saved_mask)
            for number, value in saved_handlers.items():
                self.assertIs(signal.getsignal(number), value)
        finally:
            os.close(descriptor)

    @unittest.skipUnless(sys.platform.startswith("linux"),
                         "actual child/report failure and unconditional exit")
    def test_fixture_child_report_failures_cannot_resume_inherited_tests(self):
        parent = os.getpid()
        for body_fails, report_fails in ((False, False), (True, False),
                                        (True, True), (False, True)):
            with self.subTest(body=body_fails, report=report_fails):
                name = str(body_fails) + "-" + str(report_fails)
                path = self.directory / (name + "-child-report")
                continued = self.directory / (name + "-inherited-continuation")
                body_error = RuntimeError("real child body failure")
                failed_report = self.directory / (name + "-report-directory")
                if report_fails:
                    failed_report.mkdir()
                def body():
                    if body_fails:
                        raise body_error
                def report(value):
                    if report_fails:
                        # A real failed filesystem write cannot veto _exit.
                        failed_report.write_text(json.dumps(value))
                    path.write_text(json.dumps(value))
                with FixtureChildOwner(timeout=5) as isolation:
                    status = isolation.run(body, report)
                    if os.getpid() != parent:
                        continued.write_text("resumed inherited unittest flow")
                    self.assertEqual(os.waitstatus_to_exitcode(status),
                                     1 if body_fails or report_fails else 0)
                    self.assertFalse(continued.exists())
                    self.assertGreater(
                        isolation.receipts[isolation.leader][2].ru_maxrss, 0)
                    if not report_fails:
                        self.assertEqual(json.loads(
                            path.read_text())["success"], not body_fails)
                    else:
                        self.assertFalse(path.exists())
        path = self.directory / "report-failure-clean-successor"
        with FixtureChildOwner(timeout=5) as clean:
            status = clean.run(lambda: None,
                lambda value: path.write_text(json.dumps(value)))
            self.assertEqual(os.waitstatus_to_exitcode(status), 0)
            self.assertTrue(json.loads(path.read_text())["success"])

    @unittest.skipUnless(sys.platform.startswith("linux"),
                         "actual acquisition/finally first-cause ordering")
    def test_acquisition_cause_precedes_restore_with_real_lineage(self):
        import readiness_fixture_owner as fixture_owner
        self.config["runtime_environment"]["READINESS_FIXTURE_MODE"] = (
            "close-and-hang")
        seal = self.initialize()
        original_fork, original_spawn = os.fork, os.posix_spawn
        original_kill = os.kill
        original_mask = signal.pthread_sigmask
        original_record = FixtureChildOwner.record
        original_birth = FixtureChildOwner.birth
        original_reap = FixtureChildOwner.reap
        original_sleep, original_clock = time.sleep, time.monotonic
        saved_mask = original_mask(signal.SIG_BLOCK, set())
        saved_handlers = {n: signal.getsignal(n)
                          for n in FixtureChildOwner.signals}
        descriptor = os.open(self.directory / "acquisition-unrelated",
                             os.O_CREAT | os.O_RDWR, 0o600)
        parent = os.getpid()
        cases = (("fork", False, "none"), ("fork", True, "none"),
                 ("birth", False, "none"), ("birth", True, "none"),
                 ("restore", False, "none"), ("restore", True, "none"),
                 ("birth", False, "signal"), ("fork", False, "body"))
        try:
            with FixtureChildOwner(timeout=5) as unrelated:
                unrelated.acquire(lambda: original_sleep(120), lambda _: None)
                for phase, fatal, prior in cases:
                    with self.subTest(phase=phase, fatal=fatal, prior=prior):
                        label = phase + str(fatal) + prior
                        seal["config"]["runtime_environment"][
                            "READINESS_FIXTURE_MODE"] = "close-and-hang"
                        isolation = FixtureChildOwner(timeout=5)
                        acquisition_error = (
                            KeyboardInterrupt("original acquisition") if fatal
                            else RuntimeError("original acquisition"))
                        restore_error = (
                            KeyboardInterrupt("first actual mask restore")
                            if phase == "restore" and fatal else
                            RuntimeError("later actual mask restore"))
                        body_error = RuntimeError("prior actual body")
                        cleanup_error = RuntimeError("after real cleanup wait")
                        nested_path = self.directory / (label + "-nested-pid")
                        report_path = self.directory / (label + "-report")
                        acquired = []
                        recordings = []
                        incoming_first = None
                        incoming_traceback = None
                        restored = False
                        acquisition_fired = False
                        cleanup_fired = False
                        actual_signal = None
                        def child_body():
                            def spawn(*args, **kwargs):
                                pid = original_spawn(*args, **kwargs)
                                nested_path.write_text(str(pid))
                                return pid
                            working = harness.setup(self.root, "base-empty",
                                                    self.root / label)
                            with mock.patch.object(harness.os, "posix_spawn",
                                                   spawn):
                                harness.run_worker(self.root, seal,
                                                   "base-empty", working)
                        def await_nested():
                            deadline = original_clock() + 2
                            for _ in range(200):
                                if nested_path.exists():
                                    return
                                if original_clock() >= deadline:
                                    break
                                original_sleep(0.01)
                            raise TimeoutError(
                                "actual nested worker unavailable")
                        def record(owner, error, traceback=None):
                            nonlocal incoming_first, incoming_traceback
                            if owner is isolation:
                                recordings.append(error)
                                if owner.first is None:
                                    incoming_first = error
                                    incoming_traceback = (error.__traceback__
                                        if traceback is None else traceback)
                            return original_record(owner, error, traceback)
                        def fork():
                            nonlocal acquisition_fired
                            pid = original_fork()
                            if pid and os.getpid() == parent:
                                acquired.append(pid)
                                if phase == "fork":
                                    await_nested()
                                    acquisition_fired = True
                                    raise acquisition_error
                            return pid
                        def birth(owner, pid):
                            nonlocal acquisition_fired, actual_signal
                            value = original_birth(owner, pid)
                            if (owner is isolation and not owner.closing and
                                    pid == owner.leader):
                                self.assertIn(pid, owner.children)
                                await_nested()
                                if prior == "signal":
                                    original_mask(signal.SIG_UNBLOCK,
                                                  {signal.SIGINT})
                                    try:
                                        original_kill(parent, signal.SIGINT)
                                    except KeyboardInterrupt as error:
                                        actual_signal = error
                                        acquisition_fired = True
                                        raise
                                if phase == "birth":
                                    acquisition_fired = True
                                    raise acquisition_error
                            return value
                        def mask(how, values):
                            nonlocal restored
                            result = original_mask(how, values)
                            if (os.getpid() == parent and not restored and
                                    isolation.fork_attempted and not
                                    isolation.closing and how ==
                                    signal.SIG_SETMASK):
                                restored = True
                                raise restore_error
                            return result
                        def reap(owner, pid):
                            nonlocal cleanup_fired
                            result = original_reap(owner, pid)
                            if (owner is isolation and owner.closing and not
                                    cleanup_fired and pid in owner.receipts):
                                cleanup_fired = True
                                raise cleanup_error
                            return result
                        def kill(pid, number):
                            self.assertNotIn(pid, isolation.receipts)
                            return original_kill(pid, number)
                        caught = None
                        started = original_clock()
                        with contextlib.ExitStack() as stack:
                            for target, name, value in (
                                    (fixture_owner.os, "fork", fork),
                                    (fixture_owner.os, "kill", kill),
                                    (fixture_owner.signal, "pthread_sigmask",
                                     mask),
                                    (FixtureChildOwner, "record", record),
                                    (FixtureChildOwner, "birth", birth),
                                    (FixtureChildOwner, "reap", reap)):
                                stack.enter_context(mock.patch.object(
                                    target, name, value))
                            try:
                                with isolation:
                                    if prior == "body":
                                        isolation.capture(lambda:
                                            (_ for _ in ()).throw(body_error))
                                    isolation.run(child_body,
                                        lambda value: report_path.write_text(
                                            json.dumps(value)))
                            except BaseException as error:
                                caught = error
                        expected = (body_error if prior == "body" else
                            actual_signal if prior == "signal" else
                            restore_error if phase == "restore" else
                            acquisition_error)
                        self.assertIs(caught, expected)
                        self.assertIs(isolation.first, expected)
                        self.assertIs(incoming_first, expected)
                        self.assertIs(isolation.traceback, incoming_traceback)
                        if incoming_traceback is not None:
                            frames = []
                            current = caught.__traceback__
                            while current is not None:
                                frames.append(current)
                                current = current.tb_next
                            self.assertIn(incoming_traceback, frames)
                        if phase != "restore":
                            self.assertTrue(acquisition_fired)
                            local_cause = (actual_signal if prior == "signal"
                                           else acquisition_error)
                            self.assertLess(recordings.index(local_cause),
                                            recordings.index(restore_error))
                        self.assertTrue(restored)
                        self.assertTrue(cleanup_fired)
                        self.assertIn(cleanup_error, isolation.secondary)
                        if expected is not restore_error:
                            self.assertIn(restore_error, isolation.secondary)
                        if prior == "body":
                            self.assertIn(acquisition_error,
                                          isolation.secondary)
                        self.assertLess(original_clock() - started, 4)
                        self.assertTrue(acquired)
                        self.assertTrue(nested_path.exists())
                        nested = int(nested_path.read_text())
                        self.assertEqual(set(isolation.receipts),
                                         {acquired[0], nested})
                        self.assertTrue(all(row[2].ru_maxrss > 0 for row in
                                            isolation.receipts.values()))
                        self.assertFalse(isolation.children)
                        self.assertFalse(isolation.uncertain)
                        self.assertFalse(isolation.adoption_uncertain)
                        self.assertTrue(isolation.state_restored)
                        self.assertTrue(isolation.subreaper_restored)
                        if phase == "fork":
                            self.assertIsNone(isolation.leader)
                        else:
                            self.assertEqual(isolation.leader, acquired[0])
                        for pid in isolation.receipts:
                            with self.assertRaises(ChildProcessError):
                                os.waitpid(pid, os.WNOHANG)
                        actual_subreaper = ctypes.c_int()
                        self.assertEqual(isolation.libc.prctl(37,
                            ctypes.byref(actual_subreaper), 0, 0, 0), 0)
                        self.assertEqual(actual_subreaper.value,
                                         isolation.subreaper)
                        self.assertEqual(original_mask(signal.SIG_BLOCK,
                                                       set()),
                                         isolation.original_mask)
                        for number, value in isolation.handlers.items():
                            self.assertIs(signal.getsignal(number), value)
                        self.assertTrue(unrelated.authority(unrelated.leader))
                        self.assertNotIn(unrelated.leader, isolation.receipts)
                        self.assertEqual(os.write(descriptor, b"unrelated"), 9)
                        path = self.directory / (label + "-owner-successor")
                        with FixtureChildOwner(timeout=5) as clean:
                            status = clean.run(lambda: None, lambda value:
                                path.write_text(json.dumps(value)))
                            self.assertEqual(os.waitstatus_to_exitcode(status),
                                             0)
                            self.assertTrue(json.loads(
                                path.read_text())["success"])
                        self.boundary_successor(seal, label + "-worker")
            self.assertEqual(original_mask(signal.SIG_BLOCK, set()),
                             saved_mask)
            for number, value in saved_handlers.items():
                self.assertIs(signal.getsignal(number), value)
        finally:
            os.close(descriptor)

    def test_invalid_measurement_and_unavailable_elapsed_recertification(self):
        seal = self.initialize()
        working = harness.setup(self.root, "base-empty",
                                self.root / "validity-negative")
        original = harness.run_worker(self.root, seal, "base-empty", working)
        self.assertTrue(harness.certify(original, seal, "base-empty")["valid"])
        for field, value in (("measurements_valid", False),
                ("measurements_valid", None),
                ("invalid_measurement_phases", ["io"]),
                ("post_load_ns", None)):
            with self.subTest(field=field, value=value):
                row = json.loads(json.dumps(original))
                row["worker"][field] = value
                result = harness.certify(row, seal, "base-empty")
                self.assertFalse(result["valid"])
                self.assertTrue(result["invalid_reasons"])
        for field in ("measurements_valid", "invalid_measurement_phases"):
            row = json.loads(json.dumps(original))
            del row["worker"][field]
            self.assertFalse(harness.certify(row, seal, "base-empty")["valid"])
        self.boundary_successor(seal, "validity")

    @unittest.skipUnless(sys.platform.startswith("linux"),
                         "isolated partial snapshots and genuine child waits")
    def test_isolated_partial_signal_snapshot_preserves_caller_state(self):
        seal = self.initialize()
        original_mask = signal.pthread_sigmask
        original_handler = signal.getsignal
        original_init = harness.WorkerOwner.__init__
        original_dispose = harness.WorkerOwner.dispose_streams
        cases = (None,) + tuple(harness.WorkerOwner.signals)
        for number in cases:
            for fatal in (False, True):
                label = "snapshot-" + str(number) + "-" + str(fatal)
                with self.subTest(number=number, fatal=fatal):
                    report_path = self.directory / (label + "-report.json")
                    def isolated():
                        caller_mask = original_mask(signal.SIG_BLOCK, set())
                        caller_handlers = {n: original_handler(n)
                            for n in harness.WorkerOwner.signals}
                        descriptor = os.open(self.directory / (label + "-fd"),
                                             os.O_CREAT | os.O_RDWR, 0o600)
                        try:
                            with FixtureChildOwner(timeout=5) as unrelated:
                                unrelated.acquire(lambda: time.sleep(120),
                                                  lambda _: None)
                                saved_mask = original_mask(signal.SIG_BLOCK,
                                                           set())
                                saved_handlers = {n: original_handler(n)
                                    for n in harness.WorkerOwner.signals}
                                marker = (KeyboardInterrupt(label) if fatal
                                          else RuntimeError(label))
                                later = RuntimeError("later empty disposal")
                                owners, mask_calls, spawned, child_ops = (
                                    [], [], [], [])
                                fired = False
                                incoming_traceback = None
                                def remember(owner):
                                    original_init(owner)
                                    owners.append(owner)
                                def fail():
                                    nonlocal fired, incoming_traceback
                                    if not fired:
                                        fired = True
                                        try:
                                            raise marker
                                        except BaseException as error:
                                            incoming_traceback = (
                                                error.__traceback__)
                                            raise
                                def mask(how, values):
                                    mask_calls.append((how, set(values)))
                                    result = original_mask(how, values)
                                    if number is None:
                                        fail()
                                    return result
                                def get(value):
                                    result = original_handler(value)
                                    if value == number:
                                        fail()
                                    return result
                                def dispose(owner):
                                    original_dispose(owner)
                                    raise later
                                def spawn(*args, **kwargs):
                                    spawned.append((args, kwargs))
                                    raise AssertionError("startup spawned")
                                def child_operation(*args, **kwargs):
                                    child_ops.append((args, kwargs))
                                    raise AssertionError("unacquired child op")
                                working = harness.setup(self.root,
                                    "base-empty", self.root / label)
                                caught = None
                                with contextlib.ExitStack() as stack:
                                    for target, name, value in (
                                        (harness.WorkerOwner, "__init__",
                                         remember),
                                        (harness.WorkerOwner,
                                         "dispose_streams", dispose),
                                        (harness.signal, "pthread_sigmask",
                                         mask),
                                        (harness.signal, "getsignal", get),
                                        (harness.os, "posix_spawn", spawn),
                                        (harness.WorkerProcess, "reap",
                                         child_operation),
                                        (harness.WorkerProcess, "signal",
                                         child_operation)):
                                        stack.enter_context(mock.patch.object(
                                            target, name, value))
                                    try:
                                        harness.run_worker(self.root, seal,
                                            "base-empty", working)
                                    except BaseException as error:
                                        caught = error
                                owner = owners[-1]
                                self.assertTrue(fired)
                                self.assertIs(caught, marker)
                                self.assertIs(owner.first, marker)
                                frames = []
                                current = caught.__traceback__
                                while current is not None:
                                    frames.append(current)
                                    current = current.tb_next
                                self.assertIn(incoming_traceback, frames)
                                self.assertIn(owner.traceback, frames)
                                self.assertIn(later, owner.secondary)
                                self.assertFalse(owner.owns_signals)
                                self.assertEqual(owner.original_mask,
                                    None if number is None else saved_mask)
                                self.assertTrue(all(how == signal.SIG_BLOCK
                                    and not values for how, values in
                                    mask_calls), mask_calls)
                                self.assertFalse(spawned)
                                self.assertFalse(child_ops)
                                self.assertIsNone(owner.process)
                                for name in ("selector", "stdout", "log",
                                             "reader", "writer"):
                                    self.assertIsNone(getattr(owner, name))
                                self.assertEqual(original_mask(
                                    signal.SIG_BLOCK, set()), saved_mask)
                                for n, value in saved_handlers.items():
                                    self.assertIs(original_handler(n), value)
                                self.assertEqual(os.waitpid(unrelated.leader,
                                                            os.WNOHANG),
                                                 (0, 0))
                                self.assertEqual(os.write(descriptor,
                                                          b"unrelated"), 9)
                                self.assertGreater(
                                    os.fstat(descriptor).st_size, 0)
                                self.boundary_successor(seal, label)
                                self.assertEqual(os.waitpid(unrelated.leader,
                                                            os.WNOHANG),
                                                 (0, 0))
                            self.assertTrue(unrelated.state_restored)
                            receipt = unrelated.receipts[unrelated.leader]
                            self.assertGreater(receipt[2].ru_maxrss, 0)
                            with self.assertRaises(ChildProcessError):
                                os.waitpid(unrelated.leader, os.WNOHANG)
                            self.assertEqual(original_mask(signal.SIG_BLOCK,
                                                           set()), caller_mask)
                            for n, value in caller_handlers.items():
                                self.assertIs(original_handler(n), value)
                            with FixtureChildOwner(timeout=5) as clean:
                                status = clean.run(lambda: None,
                                                   lambda _: None)
                                self.assertEqual(
                                    os.waitstatus_to_exitcode(status), 0)
                            self.assertTrue(clean.state_restored)
                            self.assertGreater(
                                clean.receipts[clean.leader][2].ru_maxrss, 0)
                        finally:
                            os.close(descriptor)
                    with FixtureChildOwner(timeout=5) as isolation:
                        status = isolation.run(isolated, lambda value:
                            report_path.write_text(json.dumps(value)))
                        self.assertEqual(os.waitstatus_to_exitcode(status), 0,
                            report_path.read_text() if report_path.exists()
                            else "isolated startup ended before reporting")
                        self.assertTrue(json.loads(
                            report_path.read_text())["success"])
                    self.assertTrue(isolation.state_restored)
                    self.assertGreater(
                        isolation.receipts[isolation.leader][2].ru_maxrss, 0)

    @unittest.skipUnless(sys.platform.startswith("linux"),
                         "isolated actual fixture snapshot and setter effects")
    def test_fixture_snapshot_authority_and_partial_setter_recovery(self):
        seal = self.initialize()
        original_mask = signal.pthread_sigmask
        original_get = signal.getsignal
        original_set = signal.signal
        original_wait = signal.sigtimedwait
        original_record = FixtureChildOwner.record
        owned = set(FixtureChildOwner.signals)
        cases = tuple(("query", n, fatal)
            for n in (None,) + FixtureChildOwner.signals
            for fatal in (False, True)) + tuple(("setter", n, fatal)
            for n in FixtureChildOwner.signals for fatal in (False, True))
        for phase, number, fatal in cases:
            label = "fixture-snapshot-" + phase + str(number) + str(fatal)
            with self.subTest(phase=phase, number=number, fatal=fatal):
                report_path = self.directory / (label + "-report.json")
                def isolated():
                    caller_mask = original_mask(signal.SIG_BLOCK, set())
                    caller_handlers = {n: original_get(n) for n in owned}
                    descriptor = os.open(self.directory / (label + "-fd"),
                                         os.O_CREAT | os.O_RDWR, 0o600)
                    try:
                        with FixtureChildOwner(timeout=5) as unrelated:
                            unrelated.acquire(lambda: time.sleep(120),
                                              lambda _: None)
                            before_queue = original_mask(signal.SIG_BLOCK,
                                                         set())
                            if phase == "query":
                                original_mask(signal.SIG_BLOCK, owned)
                                for n in owned:
                                    os.kill(os.getpid(), n)
                            expected_mask = original_mask(signal.SIG_BLOCK,
                                                          set())
                            expected_handlers = {n: original_get(n)
                                                 for n in owned}
                            expected_pending = signal.sigpending()
                            if phase == "query":
                                self.assertTrue(owned <= expected_pending)
                            else:
                                self.assertFalse(owned & expected_pending)
                            tested = FixtureChildOwner(timeout=5)
                            marker = (KeyboardInterrupt(label) if fatal else
                                      RuntimeError(label))
                            mutation, drains, child_ops, subreaper_ops = (
                                [], [], [], [])
                            setter_authority = []
                            fired = False
                            incoming_traceback = None
                            selected_traceback = None
                            def fail():
                                nonlocal fired, incoming_traceback
                                fired = True
                                try:
                                    raise marker
                                except BaseException as error:
                                    incoming_traceback = error.__traceback__
                                    raise
                            def record(owner, error, traceback=None):
                                nonlocal selected_traceback
                                if owner is tested and owner.first is None:
                                    selected_traceback = error.__traceback__
                                return original_record(owner, error, traceback)
                            def mask(how, values):
                                if how != signal.SIG_BLOCK or values:
                                    mutation.append(("mask", how, set(values)))
                                result = original_mask(how, values)
                                if (phase == "query" and number is None and
                                        not fired):
                                    fail()
                                return result
                            def get(n):
                                result = original_get(n)
                                if (phase == "query" and n == number and
                                        not fired):
                                    fail()
                                return result
                            def setter(n, handler):
                                setter_authority.append(tested.owns_signals)
                                mutation.append(("handler", n))
                                result = original_set(n, handler)
                                if (phase == "setter" and n == number and
                                        not fired):
                                    self.assertTrue(tested.owns_signals)
                                    self.assertEqual(tested.original_mask,
                                                     expected_mask)
                                    self.assertEqual(tested.handlers,
                                                     expected_handlers)
                                    self.assertEqual(original_get(n), handler)
                                    fail()
                                return result
                            def wait(numbers, timeout):
                                drains.append((set(numbers), timeout))
                                return original_wait(numbers, timeout)
                            def child_operation(*args, **kwargs):
                                child_ops.append((args, kwargs))
                                raise AssertionError("unacquired child op")
                            def subreaper_operation(*args, **kwargs):
                                subreaper_ops.append((args, kwargs))
                                raise AssertionError("unacquired subreaper op")
                            caught = None
                            with contextlib.ExitStack() as stack:
                                for target, name, value in (
                                    (signal, "pthread_sigmask", mask),
                                    (signal, "getsignal", get),
                                    (signal, "signal", setter),
                                    (signal, "sigtimedwait", wait),
                                    (FixtureChildOwner, "record", record),
                                    (FixtureChildOwner, "direct_children",
                                     child_operation),
                                    (FixtureChildOwner, "set_subreaper",
                                     subreaper_operation),
                                    (ctypes, "CDLL", subreaper_operation),
                                    (os, "fork", child_operation),
                                    (os, "waitid", child_operation),
                                    (os, "wait4", child_operation),
                                    (os, "kill", child_operation),
                                    (os, "killpg", child_operation)):
                                    stack.enter_context(mock.patch.object(
                                        target, name, value))
                                try:
                                    with tested:
                                        self.fail("failed entry reached body")
                                except BaseException as error:
                                    caught = error
                            self.assertTrue(fired)
                            self.assertIs(caught, marker)
                            self.assertIs(tested.first, marker)
                            self.assertIs(tested.traceback, selected_traceback)
                            frames = []
                            current = caught.__traceback__
                            while current is not None:
                                frames.append(current)
                                current = current.tb_next
                            self.assertIn(incoming_traceback, frames)
                            self.assertIn(selected_traceback, frames)
                            self.assertFalse(tested.owns_signals)
                            self.assertFalse(tested.fork_attempted)
                            self.assertIsNone(tested.leader)
                            self.assertIsNone(tested.libc)
                            self.assertIsNone(tested.subreaper)
                            self.assertFalse(tested.subreaper_changed)
                            self.assertFalse(tested.children)
                            self.assertFalse(tested.receipts)
                            self.assertFalse(tested.adoption_uncertain)
                            self.assertFalse(tested.uncertain)
                            self.assertFalse(child_ops)
                            self.assertFalse(subreaper_ops)
                            self.assertEqual(original_mask(signal.SIG_BLOCK,
                                                           set()),
                                             expected_mask)
                            for n, value in expected_handlers.items():
                                self.assertIs(original_get(n), value)
                            self.assertEqual(signal.sigpending(),
                                             expected_pending)
                            if phase == "query":
                                self.assertFalse(mutation)
                                self.assertFalse(drains)
                                self.assertFalse(setter_authority)
                                self.assertFalse(tested.state_restored)
                                consumed = []
                                for _ in range(len(owned) + 1):
                                    receipt = original_wait(owned, 0)
                                    if receipt is None:
                                        break
                                    consumed.append(receipt.si_signo)
                                self.assertEqual(set(consumed), owned)
                                self.assertEqual(len(consumed), len(owned))
                                self.assertEqual(signal.sigpending(),
                                                 expected_pending - owned)
                                self.assertIsNone(original_wait(owned, 0))
                                original_mask(signal.SIG_SETMASK, before_queue)
                            else:
                                self.assertTrue(mutation)
                                self.assertTrue(drains)
                                self.assertTrue(setter_authority)
                                self.assertTrue(all(setter_authority))
                                self.assertTrue(tested.state_restored)
                            self.assertEqual(os.waitpid(unrelated.leader,
                                                        os.WNOHANG), (0, 0))
                            self.assertEqual(os.write(descriptor,
                                                      b"unrelated"), 9)
                            self.assertGreater(os.fstat(descriptor).st_size, 0)
                            # Injections are removed before real successors.
                            with FixtureChildOwner(timeout=5) as clean:
                                status = clean.run(lambda: None,
                                                   lambda _: None)
                                self.assertEqual(
                                    os.waitstatus_to_exitcode(status), 0)
                            self.assertFalse(clean.owns_signals)
                            self.assertTrue(clean.state_restored)
                            self.assertFalse(clean.children)
                            self.assertFalse(clean.uncertain)
                            self.assertGreater(
                                clean.receipts[clean.leader][2].ru_maxrss, 0)
                            with self.assertRaises(ChildProcessError):
                                os.waitpid(clean.leader, os.WNOHANG)
                            self.boundary_successor(seal, label)
                            self.assertEqual(os.waitpid(unrelated.leader,
                                                        os.WNOHANG), (0, 0))
                            self.assertGreater(
                                os.write(descriptor, b"live"), 0)
                        self.assertFalse(unrelated.owns_signals)
                        self.assertTrue(unrelated.state_restored)
                        self.assertFalse(unrelated.children)
                        self.assertFalse(unrelated.uncertain)
                        usage = unrelated.receipts[unrelated.leader][2]
                        self.assertGreater(usage.ru_maxrss, 0)
                        with self.assertRaises(ChildProcessError):
                            os.waitpid(unrelated.leader, os.WNOHANG)
                        self.assertEqual(
                            original_mask(signal.SIG_BLOCK, set()),
                            caller_mask)
                        for n, value in caller_handlers.items():
                            self.assertIs(original_get(n), value)
                    finally:
                        os.close(descriptor)
                with FixtureChildOwner(timeout=5) as isolation:
                    status = isolation.run(isolated, lambda value:
                        report_path.write_text(json.dumps(value)))
                    self.assertEqual(os.waitstatus_to_exitcode(status), 0,
                        report_path.read_text() if report_path.exists() else
                        "isolated fixture snapshot ended before reporting")
                    self.assertTrue(json.loads(
                        report_path.read_text())["success"])
                self.assertFalse(isolation.owns_signals)
                self.assertTrue(isolation.state_restored)
                self.assertFalse(isolation.children)
                self.assertFalse(isolation.uncertain)
                self.assertGreater(
                    isolation.receipts[isolation.leader][2].ru_maxrss, 0)

    @unittest.skipUnless(sys.platform.startswith("linux"),
                         "isolated actual drain uncertainty and recovery")
    def test_fixture_signal_authority_survives_unconfirmed_drain(self):
        seal = self.initialize()
        original_mask = signal.pthread_sigmask
        original_wait = signal.sigtimedwait
        original_record = FixtureChildOwner.record
        owned = set(FixtureChildOwner.signals)
        for fatal in (False, True):
            label = "fixture-drain-" + str(fatal)
            with self.subTest(fatal=fatal):
                report_path = self.directory / (label + "-report.json")
                def isolated():
                    caller_mask = original_mask(signal.SIG_BLOCK, set())
                    caller_handlers = {n: signal.getsignal(n) for n in owned}
                    descriptor = os.open(self.directory / (label + "-fd"),
                                         os.O_CREAT | os.O_RDWR, 0o600)
                    try:
                        with FixtureChildOwner(timeout=5) as unrelated:
                            unrelated.acquire(lambda: time.sleep(120),
                                              lambda _: None)
                            before_queue = original_mask(signal.SIG_BLOCK,
                                                         owned)
                            expected_mask = original_mask(signal.SIG_BLOCK,
                                                          set())
                            expected_handlers = {n: signal.getsignal(n)
                                                 for n in owned}
                            body_error = (KeyboardInterrupt("earlier body")
                                if fatal else RuntimeError("earlier body"))
                            drain_error = (KeyboardInterrupt("drain fault")
                                if fatal else RuntimeError("drain fault"))
                            tested = FixtureChildOwner(timeout=5)
                            attempts, guarding_blocks = [], []
                            incoming_traceback = None
                            selected_traceback = None
                            def record(owner, error, traceback=None):
                                nonlocal selected_traceback
                                if owner is tested and owner.first is None:
                                    selected_traceback = traceback
                                return original_record(owner, error, traceback)
                            def unavailable(numbers, timeout):
                                attempts.append((set(numbers), timeout))
                                self.assertTrue(tested.owns_signals)
                                # Persistent failure before the real primitive:
                                # all actual pending signals remain unconsumed.
                                raise drain_error
                            def guarded_mask(how, numbers):
                                if how == signal.SIG_BLOCK and numbers:
                                    guarding_blocks.append(all(
                                        signal.getsignal(n) ==
                                        tested.interrupted for n in owned))
                                return original_mask(how, numbers)
                            caught = None
                            with mock.patch.object(FixtureChildOwner, "record",
                                                   record):
                                try:
                                    with mock.patch.object(signal,
                                        "sigtimedwait", unavailable), \
                                         mock.patch.object(signal,
                                        "pthread_sigmask", guarded_mask):
                                        with tested:
                                            for n in owned:
                                                os.kill(os.getpid(), n)
                                            self.assertTrue(
                                                owned <= signal.sigpending())
                                            try:
                                                raise body_error
                                            except BaseException as error:
                                                incoming_traceback = (
                                                    error.__traceback__)
                                                raise
                                except BaseException as error:
                                    caught = error
                            self.assertIs(caught, body_error)
                            self.assertIs(tested.first, body_error)
                            self.assertIs(tested.traceback, selected_traceback)
                            frames = []
                            current = caught.__traceback__
                            while current is not None:
                                frames.append(current)
                                current = current.tb_next
                            self.assertIn(incoming_traceback, frames)
                            self.assertIn(selected_traceback, frames)
                            self.assertIn(drain_error, tested.secondary)
                            self.assertTrue(attempts)
                            self.assertTrue(guarding_blocks)
                            self.assertTrue(all(guarding_blocks))
                            self.assertTrue(tested.owns_signals)
                            self.assertFalse(tested.state_restored)
                            self.assertTrue(tested.uncertain)
                            self.assertFalse(tested.children)
                            self.assertFalse(tested.receipts)
                            self.assertTrue(tested.subreaper_restored)
                            self.assertEqual(original_mask(signal.SIG_BLOCK,
                                                           set()),
                                             expected_mask)
                            self.assertEqual(
                                signal.sigpending() & owned, owned)
                            for n in owned:
                                self.assertEqual(signal.getsignal(n),
                                                 tested.interrupted)
                            self.assertEqual(os.waitpid(unrelated.leader,
                                                        os.WNOHANG), (0, 0))
                            self.assertEqual(os.write(descriptor,
                                                      b"unrelated"), 9)
                            receipts = []
                            def recovering_wait(numbers, timeout):
                                receipt = original_wait(numbers, timeout)
                                if receipt is not None:
                                    receipts.append(receipt.si_signo)
                                return receipt
                            tested.closing = True
                            try:
                                with mock.patch.object(signal, "sigtimedwait",
                                                       recovering_wait):
                                    tested.restore()
                            finally:
                                tested.closing = False
                            self.assertEqual(set(receipts), owned)
                            self.assertEqual(len(receipts), len(owned))
                            self.assertFalse(signal.sigpending() & owned)
                            self.assertFalse(tested.owns_signals)
                            self.assertTrue(tested.state_restored)
                            self.assertIs(tested.first, body_error)
                            self.assertIs(tested.traceback, selected_traceback)
                            self.assertIn(drain_error, tested.secondary)
                            self.assertEqual(original_mask(signal.SIG_BLOCK,
                                                           set()),
                                             expected_mask)
                            for n, value in expected_handlers.items():
                                self.assertIs(signal.getsignal(n), value)
                            original_mask(signal.SIG_SETMASK, before_queue)
                            with FixtureChildOwner(timeout=5) as clean:
                                status = clean.run(lambda: None,
                                                   lambda _: None)
                                self.assertEqual(
                                    os.waitstatus_to_exitcode(status), 0)
                            self.assertFalse(clean.owns_signals)
                            self.assertTrue(clean.state_restored)
                            self.assertFalse(clean.children)
                            self.assertFalse(clean.uncertain)
                            self.assertGreater(
                                clean.receipts[clean.leader][2].ru_maxrss, 0)
                            self.boundary_successor(seal, label)
                            self.assertEqual(os.waitpid(unrelated.leader,
                                                        os.WNOHANG), (0, 0))
                            self.assertGreater(
                                os.write(descriptor, b"live"), 0)
                        self.assertFalse(unrelated.owns_signals)
                        self.assertTrue(unrelated.state_restored)
                        self.assertFalse(unrelated.children)
                        usage = unrelated.receipts[unrelated.leader][2]
                        self.assertGreater(usage.ru_maxrss, 0)
                        self.assertEqual(
                            original_mask(signal.SIG_BLOCK, set()),
                            caller_mask)
                        for n, value in caller_handlers.items():
                            self.assertIs(signal.getsignal(n), value)
                    finally:
                        os.close(descriptor)
                with FixtureChildOwner(timeout=5) as isolation:
                    status = isolation.run(isolated, lambda value:
                        report_path.write_text(json.dumps(value)))
                    self.assertEqual(os.waitstatus_to_exitcode(status), 0,
                        report_path.read_text() if report_path.exists() else
                        "isolated fixture drain ended before reporting")
                    self.assertTrue(json.loads(
                        report_path.read_text())["success"])
                self.assertFalse(isolation.owns_signals)
                self.assertTrue(isolation.state_restored)
                self.assertFalse(isolation.children)
                self.assertFalse(isolation.uncertain)
                self.assertGreater(
                    isolation.receipts[isolation.leader][2].ru_maxrss, 0)

    def test_initial_signal_state_faults_preserve_unmodified_ownership(self):
        seal = self.initialize()
        original_mask = signal.pthread_sigmask
        original_handler = signal.signal
        original_getsignal = signal.getsignal
        original_spawn = os.posix_spawn
        saved_mask = original_mask(signal.SIG_BLOCK, set())
        saved = {n: original_getsignal(n)
                 for n in harness.WorkerOwner.signals}
        stages = ["mask-query"] + ["query-" + str(n) for n in saved] + [
            "install-" + str(n) for n in saved]
        for stage in stages:
            with self.subTest(stage=stage):
                marker = RuntimeError(stage)
                fired = False
                spawned = []
                def once():
                    nonlocal fired
                    if not fired:
                        fired = True
                        raise marker
                def mask(how, values):
                    value = original_mask(how, values)
                    if stage == "mask-query":
                        once()
                    return value
                def get(number):
                    value = original_getsignal(number)
                    if stage == "query-" + str(number):
                        once()
                    return value
                def handler(number, value):
                    result = original_handler(number, value)
                    if stage == "install-" + str(number):
                        once()
                    return result
                def spawn(*args, **kwargs):
                    pid = original_spawn(*args, **kwargs)
                    spawned.append(pid)
                    return pid
                working = harness.setup(self.root, "base-empty",
                                        self.root / stage)
                with mock.patch.object(harness.signal, "pthread_sigmask",
                                       mask), \
                     mock.patch.object(harness.signal, "getsignal", get), \
                     mock.patch.object(harness.signal, "signal", handler), \
                     mock.patch.object(harness.os, "posix_spawn", spawn):
                    with self.assertRaises(RuntimeError) as caught:
                        harness.run_worker(self.root, seal, "base-empty",
                                           working)
                self.assertIs(caught.exception, marker)
                self.assertTrue(fired)
                self.assertFalse(spawned)
                self.assertEqual(original_mask(signal.SIG_BLOCK, set()),
                                 saved_mask)
                for number, value in saved.items():
                    self.assertIs(original_getsignal(number), value)
                self.boundary_successor(seal, stage)

    def test_statistics(self):
        self.assertEqual(harness.nearest_rank(list(range(20, 0, -1))), 19)
        self.assertEqual(harness.median(list(range(20, 0, -1))), 10.5)
        self.assertEqual(harness.nearest_rank([7]), 7)
        with self.assertRaises(ValueError):
            harness.nearest_rank([])

    def test_four_transitions_and_counters(self):
        seal = self.initialize()
        for condition in harness.CONDITIONS:
            working = harness.setup(
                self.root, condition, self.root / condition)
            base, state = Path(working["base"]), Path(working["state"])
            if condition == "base-empty":
                self.assertFalse((state / "state").exists())
                self.assertFalse((state / "learning-cache").exists())
            else:
                self.assertEqual((state / "state").read_text(),
                                 "canonical delta")
            if condition == "rebuilt-delta":
                self.assertTrue(working["removed_integer_files"])
                self.assertFalse(any(".integer-v" in p.name
                                     for p in base.rglob("*")))
                self.assertFalse((state / "learning-cache").exists())
                self.assertEqual((base / "bool.base").read_text(),
                                 "canonical row")
            result = harness.certify(harness.run_worker(
                self.root, seal, condition, working), seal, condition)
            self.assertTrue(result["valid"], result["invalid_reasons"])
            self.assertGreater(result["peak_rss_bytes"], 0)
            self.assertIsNotNone(result["launch_to_ready_receipt_ns"])
            self.assertEqual(result["worker"]["counters"]["bytes_read"], 42)
            self.assertEqual(result["worker"]["post_load_ns"], 100)
            self.assertEqual(result["worker"]["theory_load_ns"], 20)

    def echo_runtime_arguments(self):
        worker = Path(self.config["executable"])
        worker.write_text(FAKE.replace('def emit(event):',
            'def emit(event):\n'
            '    event["fixture_runtime_arguments"] = sys.argv[1:]'))

    def test_runtime_arguments_default_and_empty(self):
        for explicit in (False, True):
            with self.subTest(explicit=explicit):
                self.tearDown()
                self.setUp()
                self.echo_runtime_arguments()
                if explicit:
                    self.config["runtime_arguments"] = []
                seal = self.initialize()
                self.assertEqual(seal["config"]["runtime_arguments"], [])
                self.assertEqual(seal["preparation"]["argv"],
                                 [self.config["executable"]])
                working = harness.setup(self.root, "base-empty",
                                        self.root / "default-arguments")
                result = harness.certify(harness.run_worker(
                    self.root, seal, "base-empty", working),
                    seal, "base-empty")
                self.assertTrue(result["valid"], result)
                self.assertEqual(result["argv"],
                                 [self.config["executable"]])
                self.assertEqual(result["worker"][
                    "fixture_runtime_arguments"], [])

    def test_runtime_arguments_propagate_and_resume(self):
        self.echo_runtime_arguments()
        marker = self.directory / "shell-must-not-run"
        arguments = ["--minheap=512", "literal space",
                     "$(touch " + str(marker) + ")", ";touch " + str(marker)]
        self.config["runtime_arguments"] = arguments
        self.config["samples_per_condition"] = 1
        seal = self.initialize()
        self.assertEqual(seal["config"]["runtime_arguments"], arguments)
        self.assertEqual(seal["preparation"]["argv"],
                         [self.config["executable"], *arguments])
        self.assertTrue(all(event["fixture_runtime_arguments"] == arguments
                            for event in seal["preparation"]["events"]))
        first = harness.run_batch(self.root, 4, harness.CONDITIONS)
        self.assertEqual(len(first["raw"]), 4)
        for row in first["raw"]:
            self.assertTrue(row["valid"], row)
            self.assertEqual(row["argv"],
                             [self.config["executable"], *arguments])
            self.assertEqual(row["worker"]["fixture_runtime_arguments"],
                             arguments)
        observations = {path: path.read_bytes() for path in
                        (self.root / "observations").glob("*.json")}
        with mock.patch.object(harness.os, "posix_spawn", side_effect=
                               AssertionError("resume relaunched")):
            resumed = harness.run_batch(self.root, 100, harness.CONDITIONS)
        self.assertEqual(resumed["raw"], first["raw"])
        self.assertTrue(all(path.read_bytes() == original
                            for path, original in observations.items()))
        self.assertFalse(marker.exists())

    def test_runtime_arguments_reject_invalid_before_resources(self):
        invalid = [None, "", "--minheap=512", {}, 1, True, [""],
                   ["bad\0argument"], [None], [1], [True], [{}], [["nested"]]]
        unopened = self.directory / "unopened-worker"
        working = {"base": self.config["valid_base"],
                   "state": str(unopened / "state")}
        for arguments in invalid:
            with self.subTest(arguments=arguments):
                self.config["runtime_arguments"] = arguments
                self.config_path.write_text(json.dumps(self.config))
                with mock.patch.object(harness.os, "posix_spawn",
                                       side_effect=AssertionError("launched")):
                    with self.assertRaisesRegex(ValueError,
                                                "runtime arguments"):
                        harness.initialize(self.root, self.config_path)
                    with self.assertRaisesRegex(ValueError,
                                                "runtime arguments"):
                        harness.run_worker(self.root,
                            {"config": self.config, "identity": "invalid"},
                            "base-empty", working)
                self.assertFalse((self.root / "seal.json").exists())
                self.assertFalse((self.root / "inputs").exists())
                self.assertFalse(unopened.exists())
        self.config["runtime_arguments"] = ("--minheap=512",)
        with self.assertRaisesRegex(ValueError, "runtime arguments"):
            harness.run_worker(self.root,
                {"config": self.config, "identity": "invalid"},
                "base-empty", working)

    def test_runtime_arguments_seal_and_raw_launch_identity(self):
        self.echo_runtime_arguments()
        self.config["runtime_arguments"] = ["--minheap=512"]
        self.config["samples_per_condition"] = 1
        seal = self.initialize()
        harness.run_batch(self.root, 1, ["base-empty"])
        seal_path = self.root / "seal.json"
        original_seal = seal_path.read_bytes()
        altered = harness.read_json(seal_path)
        altered["config"]["runtime_arguments"] = ["--minheap=1024"]
        harness.write_json(seal_path, altered)
        with self.assertRaisesRegex(ValueError, "batch seal was edited"):
            harness.verify_seal(self.root)
        seal_path.write_bytes(original_seal)
        observation = self.root / "observations/base-empty-00.json"
        original_observation = observation.read_bytes()
        altered = harness.read_json(observation)
        altered["argv"] = [self.config["executable"], "--minheap=1024"]
        altered.pop("receipt_sha256")
        altered["receipt_sha256"] = harness.identity(altered)
        harness.write_json(observation, altered)
        with self.assertRaisesRegex(ValueError, "launch arguments changed"):
            harness.summarize(self.root, seal)
        observation.write_bytes(original_observation)
        with mock.patch.object(harness.os, "posix_spawn", side_effect=
                               AssertionError("resume relaunched")):
            report = harness.run_batch(self.root, 1, ["base-empty"])
        self.assertEqual(report["raw"][0]["argv"],
                         [self.config["executable"], "--minheap=512"])
        self.assertEqual(observation.read_bytes(), original_observation)

    def test_generation_rejects_missing_and_invalid_scalars(self):
        seal = self.initialize()
        missing = object()
        for condition in harness.CONDITIONS:
            working = harness.setup(self.root, condition,
                                    self.root / (condition + "-scalar"))
            original = harness.run_worker(self.root, seal, condition, working)
            self.assertTrue(harness.certify(
                original, seal, condition)["valid"])
            for value in (missing, None, False, True, "0", "1", "",
                          0.0, 1.0, -1):
                with self.subTest(condition=condition, generation=value):
                    row = json.loads(json.dumps(original))
                    if value is missing:
                        del row["worker"]["generation"]
                    else:
                        row["worker"]["generation"] = value
                    result = harness.certify(row, seal, condition)
                    self.assertFalse(result["valid"])
                    reason = ("empty-delta/no-assembled-cache setup violated"
                        if condition == "base-empty" else
                        "committed delta setup has no committed generation")
                    self.assertIn(reason, result["invalid_reasons"])

    def test_generation_accepts_only_exact_integer_boundaries(self):
        seal = self.initialize()
        for condition in harness.CONDITIONS:
            working = harness.setup(self.root, condition,
                                    self.root / (condition + "-boundary"))
            original = harness.run_worker(self.root, seal, condition, working)
            self.assertTrue(harness.certify(
                original, seal, condition)["valid"])
            for value in (0, 1, 2 ** 80):
                with self.subTest(condition=condition, generation=value):
                    row = json.loads(json.dumps(original))
                    row["worker"]["generation"] = value
                    result = harness.certify(row, seal, condition)
                    expected = (value == 0 if condition == "base-empty"
                                else value > 0)
                    self.assertEqual(result["valid"], expected,
                                     result["invalid_reasons"])

    def test_null_failed_generations_preserve_raw_report_and_resume(self):
        self.config["samples_per_condition"] = 2
        self.config["timeout_seconds"] = 0.1
        for status in ("failed", "cancelled"):
            for condition in harness.CONDITIONS:
                with self.subTest(status=status, condition=condition):
                    self.root = self.directory / (status + "-" + condition)
                    self.root.mkdir()
                    self.config["runtime_environment"][
                        "READINESS_FIXTURE_MODE"] = status + "-null"
                    seal = self.initialize()
                    first = harness.run_batch(self.root, 1, [condition])
                    self.assertEqual(len(first["raw"]), 1)
                    failed = first["raw"][0]
                    self.assertFalse(failed["valid"])
                    self.assertEqual(failed["exit_code"], 1)
                    self.assertEqual(failed["worker"]["status"], status)
                    self.assertEqual(failed["worker"]["error"],
                                     "fixture " + status)
                    self.assertIsNone(failed["worker"]["generation"])
                    self.assertEqual(failed["cancellation_requested"],
                                     status == "cancelled")
                    self.assertIn("worker exit failure",
                                  failed["invalid_reasons"])
                    self.assertIn("full requested selection/ranking not ready",
                                  failed["invalid_reasons"])
                    self.assertIn(failed["worker"], failed["events"])
                    path = self.root / "observations" / (
                        condition + "-00.json")
                    raw_bytes = path.read_bytes()
                    log_bytes = Path(failed["log"]).read_bytes()
                    report = harness.summarize(self.root, seal)
                    self.assertEqual(report["raw"], first["raw"])
                    self.assertEqual(harness.read_json(
                        self.root / "report.json"), report)
                    second = harness.run_batch(self.root, 1, [condition])
                    self.assertEqual(len(second["raw"]), 2)
                    self.assertEqual(second["conditions"][condition]["valid"],
                                     1)
                    successor = next(row for row in second["raw"]
                                     if row["ordinal"] == 1)
                    self.assertTrue(successor["valid"],
                                    successor["invalid_reasons"])
                    third = harness.run_batch(self.root, 10, [condition])
                    self.assertEqual(third["raw"], second["raw"])
                    self.assertEqual(len(list((self.root / "runs").iterdir())),
                                     2)
                    self.assertEqual(path.read_bytes(), raw_bytes)
                    self.assertEqual(Path(failed["log"]).read_bytes(), log_bytes)
                    self.assertEqual(harness.verify_seal(self.root)["identity"],
                                     seal["identity"])

    def test_resume_all_raw_observations_without_gate_claim(self):
        seal = self.initialize()
        first = harness.run_batch(self.root, 3, harness.CONDITIONS)
        self.assertEqual(len(first["raw"]), 3)
        second = harness.run_batch(self.root, 100, harness.CONDITIONS)
        self.assertEqual(len(second["raw"]), 80)
        self.assertEqual({(row["condition"], row["ordinal"])
                          for row in second["raw"]},
            {(condition, ordinal) for condition in harness.CONDITIONS
             for ordinal in range(20)})
        self.assertEqual(second["gate"], "not-assessed-TASK31")
        self.assertEqual(second["engineering_budget_seconds"], 10)
        self.assertEqual(second["conditions"]["cached-delta"]
                         ["post_load_p95_ns"], 100)
        third = harness.run_batch(self.root, 1, harness.CONDITIONS)
        self.assertEqual(len(third["raw"]), 80)
        self.assertEqual(len(list((self.root / "runs").iterdir())), 80)
        self.assertEqual(harness.verify_seal(self.root)["identity"],
                         seal["identity"])

    def test_raw_tamper_and_log_tamper_rejected(self):
        seal = self.initialize()
        harness.run_batch(self.root, 1, harness.CONDITIONS)
        path = next((self.root / "observations").glob("*.json"))
        original = path.read_bytes()
        row = harness.read_json(path)
        row["worker"]["post_load_ns"] = 1
        harness.write_json(path, row)
        with self.assertRaises(ValueError):
            harness.run_batch(self.root, 1, harness.CONDITIONS)
        path.write_bytes(original)
        log = Path(harness.read_json(path)["log"])
        log.write_text(log.read_text() + "altered\n")
        with self.assertRaises(ValueError):
            harness.summarize(self.root, seal)

    def test_environment_and_sealed_input(self):
        seal = self.initialize()
        working = harness.setup(self.root, "base-empty", self.root / "env")
        os.environ["POLY_UNSEALED_FIXTURE"] = "changed"
        try:
            env = harness.environment(self.root, seal, "base-empty",
                                      working, "measure")
            self.assertNotIn("POLY_UNSEALED_FIXTURE", env)
        finally:
            del os.environ["POLY_UNSEALED_FIXTURE"]
        (self.root / "inputs/goals").write_text("changed")
        with self.assertRaises(ValueError):
            harness.verify_seal(self.root)

    @unittest.skipUnless(sys.platform.startswith("linux"),
                         "exact orphan ownership uses Linux subreaper")
    def test_retirement_ends_signalling_and_bounds_inherited_writer(self):
        self.config["cancel_grace_seconds"] = 0.3
        seal = self.initialize()
        original_wait4 = os.wait4
        original_killpg = os.killpg
        original_clock = time.monotonic_ns
        for mode in ("retired-buffered-writer", "retired-escaped-writer"):
            with self.subTest(mode=mode):
                pid_path = self.directory / (mode + ".pid")
                release = self.directory / (mode + ".release")
                runtime = seal["config"]["runtime_environment"]
                runtime.update(READINESS_FIXTURE_MODE=mode,
                    READINESS_FIXTURE_WRITER_PID=str(pid_path),
                    READINESS_FIXTURE_WRITER_RELEASE=str(release))
                working = harness.setup(self.root, "base-fallback",
                                        self.root / mode)
                retired = set()
                signals = []
                def observed_wait4(pid, options):
                    receipt = original_wait4(pid, options)
                    if receipt[0]:
                        retired.add(pid)
                        if mode == "retired-buffered-writer":
                            release.touch()
                    return receipt
                def owned_signal(pid, number):
                    signals.append((pid, number, pid in retired))
                    self.assertNotIn(pid, retired,
                                     "signal targeted a retired leader")
                    return original_killpg(pid, number)
                def clock_after_reap():
                    # Advance beyond the original deadline deterministically
                    # after reaping; the drain clock advances consistently.
                    return original_clock() + (10**12 if retired else 0)
                started = time.monotonic()
                with fixture_writer_owner(pid_path):
                    with mock.patch.object(harness.os, "wait4",
                                           observed_wait4), \
                         mock.patch.object(harness.os, "killpg",
                                           owned_signal), \
                         mock.patch.object(harness.time, "monotonic_ns",
                                           clock_after_reap):
                        result = harness.run_worker(
                            self.root, seal, "base-fallback", working)
                    self.assertLess(time.monotonic() - started, 3)
                    self.assertTrue(retired)
                    self.assertEqual(signals, [])
                    self.assertFalse(result["cancellation_requested"])
                    self.assertEqual(result["exit_code"], 0)
                    self.assertEqual(result["stdout_drain_bound_ns"],
                                     300_000_000)
                    self.assertIsNotNone(result["retirement_ns"])
                    self.assertIsNotNone(result["worker"])
                    if mode == "retired-buffered-writer":
                        self.assertFalse(result["stdout_drain_timed_out"])
                        self.assertIn(
                            "writer released after leader retirement",
                            Path(result["log"]).read_text())
                        self.assertTrue(any(
                            event["event"] == "fixture-drained"
                            for event in result["events"]))
                        self.assertTrue(harness.certify(
                            result, seal, "base-fallback")["valid"])
                    else:
                        self.assertTrue(result["stdout_drain_timed_out"])
                        self.assertFalse(harness.certify(
                            result, seal, "base-fallback")["valid"])
                        self.assertIn(
                            "stdout remained open after "
                            "retirement drain bound",
                            result["invalid_reasons"])

    def test_eof_deadline_and_cooperative_cancel(self):
        self.config["timeout_seconds"] = 0.1
        seal = self.initialize()
        seal["config"]["runtime_environment"]["READINESS_FIXTURE_MODE"] = (
            "close-and-hang")
        working = harness.setup(self.root, "base-fallback", self.root / "eof")
        result = harness.run_worker(self.root, seal, "base-fallback", working)
        self.assertTrue(result["cancellation_requested"])
        self.assertTrue(result["terminated"])
        self.assertFalse(result["killed"])
        self.assertEqual(result["exit_code"], -signal.SIGTERM)
        self.assertLess(result["process_total_ns"], 3_000_000_000)
        seal["config"]["runtime_environment"]["READINESS_FIXTURE_MODE"] = (
            "cancel")
        working = harness.setup(
            self.root, "base-fallback", self.root / "cancel")
        result = harness.run_worker(self.root, seal, "base-fallback", working)
        self.assertEqual(result["worker"]["status"], "cancelled")
        self.assertTrue(result["cancellation_requested"])
        self.assertFalse(result["terminated"])
        self.assertIsNone(result["launch_to_ready_receipt_ns"])


if __name__ == "__main__":
    unittest.main()
