#!/usr/bin/env python3
"""Bounded real native public-path fixture; never a whole-stdlib gate claim."""
import importlib.machinery
import importlib.util
import json
import copy
import os
from pathlib import Path
import sys
import tempfile

_, driver, executable, inventory = sys.argv
loader = importlib.machinery.SourceFileLoader("native_readiness", driver)
spec = importlib.util.spec_from_loader(loader.name, loader)
harness = importlib.util.module_from_spec(spec)
loader.exec_module(harness)
with tempfile.TemporaryDirectory(prefix="hh-readiness-native-") as temporary:
    root = Path(temporary)
    base, delta = root / "generated-base", root / "committed-delta"
    base.mkdir()
    delta.mkdir()
    theories, goals = root / "theories", root / "goals"
    theories.write_text("bool\n")
    goals.write_text("truth\tbool\tTRUTH\tmesh\t8\n")
    config = {"executable": str(Path(executable).resolve()),
        "inventory": str(Path(inventory).resolve()),
        "theories": str(theories), "goals": str(goals),
        "valid_base": str(base), "delta_state": str(delta),
        "store_id": "readiness-native-fixture",
        "kernel_files": [str(Path(executable).resolve())],
        "runtime_environment": {"PATH": os.defpath},
        # One sealed RTS memory profile covers preparation, all four setups
        # and cancellation. The production worker's default stays unchanged.
        "runtime_arguments": ["--minheap=512"],
        "os_page_cache": "native fixture: unknown page cache; no eviction",
        "samples_per_condition": 1, "timeout_seconds": 300,
        "cancel_grace_seconds": 5}
    # Unmeasured generation uses the same native executable, namespace and
    # loaded-theory boundary as subsequent workers. It explicitly records
    # every actual sealed theory, including the executable's imported basis.
    batch = root / "batch"
    (batch / "inputs").mkdir(parents=True)
    for name, source in (("inventory", inventory), ("theories", theories),
                          ("goals", goals)):
        (batch / "inputs" / name).write_bytes(Path(source).read_bytes())
    provisional = {"config": config, "identity": "native-fixture-preparation"}
    fixture = harness.run_worker(batch, provisional, "base-empty",
        {"base": str(base), "state": str(delta)}, action="fixture")
    assert fixture["exit_code"] == 0, fixture
    events = [event for event in fixture["events"]
              if event["event"] == "fixture"]
    assert len(events) == 1 and events[0]["base_theories"], fixture
    # init owns its sealed input tree; the provisional protocol paths belong
    # only to generation, so use a separate final batch root.
    batch = root / "measured"
    batch.mkdir()
    config_path = root / "config.json"
    config_path.write_text(json.dumps(config))
    harness.initialize(batch, config_path)
    seal = harness.verify_seal(batch)
    report = harness.run_batch(batch, 4, harness.CONDITIONS)
    assert len(report["raw"]) == 4, report
    assert all(row["valid"] for row in report["raw"]), report
    assert all(row["valid"] for row in report["comparisons"]), report
    assert report["gate"] == "not-assessed-TASK31", report
    for row in report["raw"]:
        worker = row["worker"]
        assert worker["rankings"][0]["identity"] == "truth", worker
        assert row["launch_to_ready_receipt_ns"] >= worker["post_load_ns"]
        if row["condition"] != "base-fallback":
            assert worker["counters"]["base_reextractions"] == 0, worker
        if row["condition"] == "cached-delta":
            assert worker["cache"] == "assembled-hit", worker
        if row["condition"] == "rebuilt-delta":
            assert any(name.startswith("base/") and ".integer-v" in name
                       for name in row["setup"]["removed_integer_files"]), row
            assert worker["source_cache_hits"] == 0, worker
            assert worker["assembled_bytes_read"] == 0, worker
        if row["condition"] == "base-fallback":
            assert worker["counters"]["base_reextractions"] > 0, worker
    # A separate, explicitly configured cancellation probe reaches actual
    # fallback feature extraction; it is never a readiness observation.
    probe_seal = copy.deepcopy(seal)
    probe_environment = probe_seal["config"]["runtime_environment"]
    probe_environment["READINESS_CANCEL_BASE_ROWS"] = "1"
    probe_seal["identity"] = harness.identity({key: value
        for key, value in probe_seal.items()
        if key not in ("identity", "preparation")})
    probe_setup = harness.setup(batch, "base-fallback", root / "cancel-probe")
    probe = harness.run_worker(batch, probe_seal, "base-fallback", probe_setup)
    assert probe["worker"]["status"] == "cancelled", probe
    assert probe["worker"]["counters"]["base_feature_rows"] == 1, probe
    assert not probe["terminated"] and not probe["killed"], probe
    assert probe["launch_to_ready_receipt_ns"] is None, probe
    print("native readiness fixtures: "
          "four public setups plus cancellation passed")
