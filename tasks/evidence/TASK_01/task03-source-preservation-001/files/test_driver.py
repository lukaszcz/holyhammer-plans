"""Small fixture expectations, manifest rejection and restart bookkeeping."""
import argparse
import io
import json
import subprocess
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import driver


class Inputs(unittest.TestCase):
    def test_reference_pin_is_preserved_in_a_recorded_descendant(self):
        root = Path("/reference-runtime")
        self.assertEqual(driver.PIN, "4412c61b667836afeb6402f6be20b03a771a4692")
        self.assertEqual(driver.HISTORICAL_REFERENCE_PIN,
                         "cccaa27d7099cbadc886983020cbe745db7793f3")
        with patch.object(driver.subprocess, "run") as ancestry, \
             patch.object(driver.subprocess, "check_output",
                          return_value="runtime-head\n") as head:
            self.assertEqual(driver.reference_runtime_head(root), "runtime-head")
            ancestry.assert_called_once_with(
                ["git", "-C", str(root), "merge-base", "--is-ancestor",
                 driver.PIN, "HEAD"], check=True,
                stdout=driver.subprocess.DEVNULL, stderr=driver.subprocess.PIPE)
            head.assert_called_once()
        with patch.object(driver.subprocess, "run",
                          side_effect=driver.subprocess.CalledProcessError(1, "git")):
            with self.assertRaises(driver.subprocess.CalledProcessError):
                driver.reference_runtime_head(root)

    def test_candidate_vectors_not_population_canonicalisation(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "candidates"
            p.write_text("xTheory.a\t1,2\nxTheory.a\t1,2\nxTheory.alias\t\n")
            driver.candidate_input(p)
            for bad in ["xTheory.a\t2,1\n", "xTheory.a\t1,1\n",
                        "xTheory.a\t1junk\n", "xTheory.a\t-1\n"]:
                p.write_text(bad)
                with self.assertRaises(ValueError):
                    driver.candidate_input(p)

    def test_real_git_ancestry_and_source_drift(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory) / "repo"
            root.mkdir()
            def git(*args):
                return subprocess.check_output(["git", "-C", str(root), *args],
                                               stderr=subprocess.STDOUT, text=True).strip()
            git("init", "-q")
            git("config", "user.email", "reference-test@example.invalid")
            git("config", "user.name", "reference-test")
            (root / "source.sml").write_text("original\n")
            git("add", "source.sml")
            git("commit", "-qm", "base")
            base = git("rev-parse", "HEAD")
            (root / "another").write_text("descendant\n")
            git("add", "another")
            git("commit", "-qm", "descendant")
            self.assertEqual(driver.reference_runtime_head(root, base), git("rev-parse", "HEAD"))
            self.assertIn("source.sml", driver.audit_source_pins(root, ["source.sml"], base, base))
            (root / "source.sml").write_text("drift\n")
            with self.assertRaises(ValueError):
                driver.audit_source_pins(root, ["source.sml"], base, base)
            with self.assertRaises(subprocess.CalledProcessError):
                driver.reference_runtime_head(root, "f" * 40)
            git("checkout", "--orphan", "unrelated")
            git("add", "source.sml")
            git("commit", "-qm", "unrelated")
            with self.assertRaises(subprocess.CalledProcessError):
                driver.reference_runtime_head(root, base)

    def test_missing_runtime_roots_and_object_edges_fail(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            obj = root / "entry.uo"
            with self.assertRaises(ValueError):
                driver.walk_runtime(root, [obj])
            obj.write_text("$(HOLDIR)/missing/Required\n")
            with self.assertRaises(ValueError):
                driver.walk_runtime(root, [obj])
            module = root / "missing/Required.ui"
            module.parent.mkdir()
            module.write_text("")
            self.assertIn(str(module), driver.walk_runtime(root, [obj]))
            obj.write_text("$(HOLDIR)/MissingTheory.sml\n")
            (root / "MissingTheory.sml").write_text("")
            with self.assertRaises(ValueError):
                driver.walk_runtime(root, [obj])

    def test_runtime_and_executing_harness_must_match(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            expected = root / "src/AI/machine_learning/reference"
            driver.require_runtime_binding(root, expected)
            with self.assertRaises(ValueError):
                driver.require_runtime_binding(root, root / "other")

    def test_prior_success_requires_complete_bound_outputs_and_history(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            prefix = root / "000-natural-develop"
            (root / "goals.tsv").write_text("goal\tbool\tTRUTH\t8\n")
            arm = "natural-develop"
            timings = {key: 0.1 for key in
                       ("public_seconds", "setup_seconds", "feature_seconds",
                        "score_dependency_seconds", "theory_load_attach_seconds",
                        "post_load_seconds", "entry_seconds")}
            events = [{"event": "entered", "arm": arm},
                      {"event": "result", "arm": arm, "phase": "first",
                       "goal": "goal", "limit": 8, "ranking": [], **timings},
                      {"event": "result", "arm": arm, "phase": "batch",
                       "goal": "goal", "limit": 8, "ranking": [], **timings},
                      {"event": "complete", "arm": arm, "batch_seconds": 0.2}]
            paths = {"log": Path(str(prefix) + ".log"),
                     "resources": Path(str(prefix) + ".resources.json"),
                     "audit": Path(str(prefix) + ".audit.jsonl")}
            paths["log"].write_text("".join("HHREF " + json.dumps(e) + "\n" for e in events))
            paths["resources"].write_text(json.dumps(dict(elapsed_seconds=1,
                max_rss_kib=1, filesystem_inputs=0, filesystem_outputs=0)))
            paths["audit"].write_text('{"kind":"context","candidates":0}\n'
                                      '{"kind":"ranking","goal":"goal"}\n')
            plan = {"plan_directory": str(root), "warm": 0}
            started = {"plan": "hash", "sample": 0, "arm": arm, "machine": {}}
            record = dict(plan="hash", sample=0, arm=arm, status="passed", exit=0,
                          timeout=False, parse_errors=[], events=events,
                          process_to_entry_seconds=0.1, process_to_first_result_seconds=0.2,
                          process_wall_seconds=1,
                          output_sha256={k: driver.digest(p) for k, p in paths.items()})
            def check(candidate=record, history=started):
                driver.validate_passed(candidate, history, prefix, plan, "hash", 0, arm)
            check()
            for field, value in (("plan", "other"), ("sample", 1), ("sample", False),
                                 ("arm", "other"), ("exit", 1), ("exit", False),
                                 ("timeout", True),
                                 ("process_wall_seconds", True)):
                with self.assertRaises(ValueError):
                    check(dict(record, **{field: value}))
            with self.assertRaises(ValueError):
                check(history=dict(started, arm="other"))
            altered = list(events)
            altered.pop(2)
            with self.assertRaises(ValueError):
                check(dict(record, events=altered))
            for index, key in ((1, "public_seconds"), (3, "batch_seconds")):
                altered = [dict(event) for event in events]
                altered[index][key] = True
                paths["log"].write_text("".join("HHREF " + json.dumps(e) + "\n"
                                                 for e in altered))
                changed_hashes = dict(record["output_sha256"], log=driver.digest(paths["log"]))
                with self.assertRaises(ValueError):
                    check(dict(record, events=altered, output_sha256=changed_hashes))
            paths["log"].write_text("".join("HHREF " + json.dumps(e) + "\n" for e in events))
            original_audit = paths["audit"].read_text()
            paths["audit"].write_text('{"kind":"context","candidates":1}\n')
            changed_hashes = dict(record["output_sha256"], audit=driver.digest(paths["audit"]))
            with self.assertRaises(ValueError):
                check(dict(record, output_sha256=changed_hashes))
            paths["audit"].write_text(original_audit)
            paths["resources"].write_text('{"elapsed_seconds":NaN}')
            changed_hashes = dict(record["output_sha256"], resources=driver.digest(paths["resources"]))
            with self.assertRaises(ValueError):
                check(dict(record, output_sha256=changed_hashes))
            for key in ("elapsed_seconds", "max_rss_kib", "filesystem_inputs",
                        "filesystem_outputs"):
                resource = dict(elapsed_seconds=1, max_rss_kib=1,
                                filesystem_inputs=0, filesystem_outputs=0)
                resource[key] = True
                paths["resources"].write_text(json.dumps(resource))
                changed_hashes = dict(record["output_sha256"],
                                      resources=driver.digest(paths["resources"]))
                with self.assertRaises(ValueError):
                    check(dict(record, output_sha256=changed_hashes))
            paths["resources"].write_text(json.dumps(dict(elapsed_seconds=1,
                max_rss_kib=1, filesystem_inputs=0, filesystem_outputs=0)))
            paths["audit"].write_text("changed\n")
            with self.assertRaises(ValueError):
                check()
            paths["audit"].unlink()
            with self.assertRaises(ValueError):
                check()

    def test_fixed_dispatch_independently(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            (root / "suite.json").write_text(json.dumps({
                "schema": "hh-phase4-preflight-v1", "order": ["bool"],
                "episodes": [{"measured": [{"name": "boolTheory.TRUTH"}]}]}))
            (root / "theories").write_text("bool\n")
            (root / "inputs.json").write_text("{}")
            rows = "".join(f"bool/TRUTH/{m}\tbool\tTRUTH\t{m}\t8\n"
                           for m in ("mepo", "knn", "mash", "mesh"))
            (root / "readiness-goals.tsv").write_text(rows)
            theories, goals, _ = driver.fixed_inputs(root)
            self.assertEqual(theories, ["bool"])
            self.assertEqual(goals, ["bool/TRUTH\tbool\tTRUTH\t8"])
            (root / "readiness-goals.tsv").write_text(rows + rows)
            with self.assertRaises(ValueError):
                driver.fixed_inputs(root)
            (root / "readiness-goals.tsv").write_text(
                rows.replace("TRUTH", "F"))
            with self.assertRaises(ValueError):
                driver.fixed_inputs(root)
            (root / "readiness-goals.tsv").write_text(rows)
            (root / "theories").write_text("other\n")
            with self.assertRaises(ValueError):
                driver.fixed_inputs(root)

    def test_identity_rejects_mutation(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "input"
            p.write_text("before")
            files = driver.identity([p])
            driver.verify(files)
            p.write_text("after")
            with self.assertRaises(ValueError):
                driver.verify(files)

    def test_restart_never_replaces_failures_or_interrupted_rows(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            plan = root / "plan.json"
            driver.save(plan, {"schema": 1, "pin": driver.PIN,
                               "historical_reference_pin": driver.HISTORICAL_REFERENCE_PIN,
                               "runtime": str(root), "runtime_head": "test-head",
                               "source_identical_to_pin": {},
                               "files": {}, "samples": 1, "warm": 0, "timeout_seconds": 1,
                               "plan_directory": str(root),
                               "arms": ["natural-develop",
                                        "matched-candidate"]})
            out = root / "runs"
            out.mkdir()
            (out / "plan.sha256").write_text(driver.digest(plan) + "\n")
            failed = out / "000-natural-develop.json"
            failed.write_text('{"status":"failed","raw":"keep me"}\n')
            before = failed.read_bytes()
            (out / "000-matched-candidate.started.json").write_text("{}")
            with patch.object(driver.subprocess, "Popen",
                              side_effect=AssertionError("must not relaunch")), \
                 patch.object(driver, "require_runtime_binding"), \
                 patch.object(driver, "reference_runtime_head", return_value="test-head"), \
                 patch.object(driver, "audit_source_pins", return_value={}), \
                 patch.object(driver, "runtime_files", return_value={}):
                for _ in range(2):
                    with self.assertRaises(ValueError):
                        driver.run(argparse.Namespace(plan=str(plan), output=str(out),
                                                      max_rows=None))
            self.assertEqual(failed.read_bytes(), before)
            self.assertFalse((out / "000-matched-candidate.json").exists())
            moved = root / "moved"
            moved.mkdir()
            (moved / "plan.json").write_bytes(plan.read_bytes())
            with self.assertRaises(ValueError):
                driver.run(argparse.Namespace(plan=str(moved / "plan.json"),
                                              output=str(out), max_rows=None))
            plan.write_text(plan.read_text() + "\n")
            with self.assertRaises(ValueError):
                driver.run(argparse.Namespace(plan=str(plan), output=str(out),
                                              max_rows=None))

    def test_later_artifact_after_unstarted_row_launches_nothing(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            plan = root / "plan.json"
            driver.save(plan, {"schema": 1, "pin": driver.PIN,
                               "historical_reference_pin": driver.HISTORICAL_REFERENCE_PIN,
                               "runtime": str(root), "runtime_head": "test-head",
                               "source_identical_to_pin": {}, "files": {}, "samples": 1,
                               "warm": 0, "timeout_seconds": 1,
                               "plan_directory": str(root),
                               "arms": ["natural-develop", "matched-candidate"]})
            out = root / "runs"
            out.mkdir()
            (out / "plan.sha256").write_text(driver.digest(plan) + "\n")
            (out / "000-matched-candidate.started.json").write_text("{}")
            with patch.object(driver.subprocess, "Popen") as spawn, \
                 patch.object(driver, "require_runtime_binding"), \
                 patch.object(driver, "reference_runtime_head", return_value="test-head"), \
                 patch.object(driver, "audit_source_pins", return_value={}), \
                 patch.object(driver, "runtime_files", return_value={}):
                with self.assertRaises(ValueError):
                    driver.run(argparse.Namespace(plan=str(plan), output=str(out), max_rows=None))
                spawn.assert_not_called()
                (out / "000-matched-candidate.started.json").unlink()
                (out / "000-natural-develop.started.json").symlink_to(root / "missing")
                with self.assertRaises(ValueError):
                    driver.run(argparse.Namespace(plan=str(plan), output=str(out), max_rows=None))
                spawn.assert_not_called()

    def test_new_failed_row_stops_before_second_launch(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            plan = root / "plan.json"
            driver.save(plan, {"schema": 1, "pin": driver.PIN,
                               "historical_reference_pin": driver.HISTORICAL_REFERENCE_PIN,
                               "runtime": str(root), "runtime_head": "test-head",
                               "source_identical_to_pin": {}, "files": {}, "samples": 1,
                               "warm": 0, "timeout_seconds": 1,
                               "runtime_arguments": [], "fixture": True,
                               "current_theory": "ReferenceFixture",
                               "plan_directory": str(root),
                               "arms": ["natural-develop", "matched-candidate"]})
            out = root / "runs"
            class FailedChild:
                stdout = io.BytesIO(b"")
                returncode = 1
                def wait(self, timeout=None):
                    return self.returncode
            with patch.object(driver.subprocess, "Popen", return_value=FailedChild()) as spawn, \
                 patch.object(driver, "require_runtime_binding"), \
                 patch.object(driver, "reference_runtime_head", return_value="test-head"), \
                 patch.object(driver, "audit_source_pins", return_value={}), \
                 patch.object(driver, "runtime_files", return_value={}), \
                 patch.object(driver, "machine", return_value={}):
                self.assertFalse(driver.run(argparse.Namespace(plan=str(plan), output=str(out),
                                                               max_rows=None)))
                self.assertEqual(spawn.call_count, 1)
            record = json.loads((out / "000-natural-develop.json").read_text())
            self.assertEqual(record["status"], "failed")
            self.assertEqual(record["exit"], 1)
            self.assertFalse((out / "000-matched-candidate.started.json").exists())


def validate_live(planpath, output):
    """Independent fixture results, NOT values copied from the first run."""
    plan = json.loads(Path(planpath).read_text())
    root = Path(output)
    names = ["ReferenceFixtureTheory.main", "ReferenceFixtureTheory.alias",
             "ReferenceFixtureTheory.main", "ReferenceFixtureTheory.dep"]
    for sample in range(plan["samples"]):
        for arm in plan["arms"]:
            prefix = root / f"{sample:03d}-{arm}"
            receipt = json.loads(Path(str(prefix) + ".json").read_text())
            assert receipt["status"] == "passed", receipt
            events = [r for r in receipt["events"] if r["event"] == "result"]
            assert len(events) == 1 + 2 * (1 + plan["warm"])
            assert receipt["process_to_first_result_seconds"] > 0
            audit = [json.loads(s) for s in Path(str(prefix) + ".audit.jsonl")
                     .read_text().splitlines()]
            candidates = [r for r in audit if r["kind"] == "candidate"]
            raw = [r for r in audit if r["kind"] == "raw"]
            for suffixes in [("ReferenceFixtureTheory.main",
                              "ReferenceFixtureTheory.alias"),
                             ("namespace_tagTheory.reference_namespace",
                              "namespace_tagTheory."
                              "reference_namespace_alias")]:
                groups = [r["goal_group"] for r in raw
                          if r["name"] in suffixes]
                assert len(groups) == 2 and groups[0] == groups[1]
            by_goal = {}
            for event in events:
                result = event["ranking"]
                assert len(result) == len(set(result)) <= event["limit"]
                if arm == "matched-candidate":
                    # All supplied features (1,2) are absent from real goal
                    # hashes: ties give main,dep,alias; dependency expansion
                    # inserts TRUTH immediately after dep, suppresses repeats.
                    assert result == [names[0], names[3],
                                      "boolTheory.TRUTH", names[1]], result
                elif event["goal"] == "fixture/main":
                    assert result[:3] == [names[0], names[3],
                                          "boolTheory.TRUTH"]
                by_goal.setdefault(event["goal"], []).append(result)
                assert event["setup_seconds"] >= 0
                assert (event["public_seconds"] >=
                        event["score_dependency_seconds"])
                assert isinstance(event["process_io_cumulative"],
                                  (dict, type(None)))
            for results in by_goal.values():
                assert all(r == results[0] for r in results)
            for ranking in (r for r in audit if r["kind"] == "ranking"):
                assert ranking["expanded"] == by_goal[ranking["goal"]][0]
            if arm == "matched-candidate":
                assert [r["name"] for r in candidates] == names
                assert [r["features"] for r in candidates] == [
                    [1], [1], [1], [2]]
            else:
                for aliases in [(names[0], names[1]),
                                ("namespace_tagTheory.reference_namespace",
                                 "namespace_tagTheory."
                                 "reference_namespace_alias")]:
                    assert len([r for r in candidates
                                if r["name"] in aliases]) == 1
    # Exact outputs/audits, excluding timings, are deterministic across fresh
    # processes. This complements, not replaces, the hard-coded expectations.
    for arm in plan["arms"]:
        audits = [Path(str(root / f"{i:03d}-{arm}") + ".audit.jsonl")
                  .read_bytes() for i in range(plan["samples"])]
        assert all(a == audits[0] for a in audits)
    print("live fixture expectations/capture/fresh-process determinism: OK")


if __name__ == "__main__":
    import sys
    if len(sys.argv) == 4 and sys.argv[1] == "--live":
        validate_live(sys.argv[2], sys.argv[3])
    else:
        unittest.main()
