#!/usr/bin/env python3
"""Small immutable-plan reference runner. No prover/service dispatch exists."""
import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import re
import signal
import subprocess
import threading
import time

PIN = "4412c61b667836afeb6402f6be20b03a771a4692"
HISTORICAL_REFERENCE_PIN = "cccaa27d7099cbadc886983020cbe745db7793f3"
HERE = Path(__file__).resolve().parent
SOURCE_PATHS = ["src/AI/aiLib.sml", "src/AI/aiLib.sig"] + [
    f"src/AI/{directory}/{name}.{ext}"
    for directory, names in [
        ("machine_learning", ["mlFeature", "mlThmData",
                              "mlNearestNeighbor", "mlTacticData"]),
        ("sml_inspection", ["smlExecute", "smlLexer", "smlRedirect"])]
    for name in names for ext in ("sig", "sml")]


def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def save(path, value):
    with Path(path).open("x") as out:
        out.write(json.dumps(value, indent=2, sort_keys=True) + "\n")
        out.flush()
        os.fsync(out.fileno())


def identity(paths):
    return {str(Path(p).absolute()): digest(p) for p in sorted(set(paths))}


def verify(files):
    for path, sha in files.items():
        if digest(path) != sha:
            raise ValueError(f"frozen identity changed: {path}")


def fixed_inputs(root):
    """Read only fixed input descriptions, never experiment outcomes/stores."""
    root = Path(root)
    suite = json.loads((root / "suite.json").read_text())
    theories = (root / "theories").read_text().splitlines()
    if suite["schema"] != "hh-phase4-preflight-v1":
        raise ValueError("unsupported fixed corpus schema")
    if theories != suite["order"] or len(set(theories)) != len(theories):
        raise ValueError("fixed corpus order/duplicates mismatch")
    rows = [s.split("\t") for s in
            (root / "readiness-goals.tsv").read_text().splitlines()]
    if any(len(r) != 5 for r in rows):
        raise ValueError("invalid fixed goal row")
    groups = {}
    for ident, thy, name, method, limit in rows:
        if method not in {"mepo", "knn", "mash", "mesh"}:
            raise ValueError("unknown fixed method")
        if ident != f"{thy}/{name}/{method}" or int(limit) <= 0:
            raise ValueError("invalid fixed goal identity/limit")
        methods = groups.setdefault((thy, name, limit), set())
        if method in methods:
            raise ValueError("duplicate fixed method row")
        methods.add(method)
    measured = {g["name"] for ep in suite["episodes"] for g in ep["measured"]}
    for (thy, name, _), methods in groups.items():
        if thy not in theories or f"{thy}Theory.{name}" not in measured:
            raise ValueError("goal not in fixed measured corpus")
        if methods != {"mepo", "knn", "mash", "mesh"}:
            raise ValueError("incomplete fixed workload")
    goals = [f"{t}/{n}\t{t}\t{n}\t{k}" for t, n, k in groups]
    return theories, goals, identity([root / x for x in
        ("suite.json", "theories", "readiness-goals.tsv", "inputs.json")])


def walk_runtime(root, roots):
    """Follow mandatory HOL text-object edges, including source files."""
    root = Path(root)
    seen = set()

    def visit(path):
        path = Path(path).absolute()
        if not path.is_file():
            raise ValueError(f"missing required dependency: {path}")
        if str(path) in seen:
            return
        seen.add(str(path))
        if path.suffix not in {".uo", ".ui"}:
            return
        for row in path.read_text().splitlines():
            name = row.replace("$(HOLDIR)", str(root))
            if "$" in name:
                raise ValueError(f"unresolved object path: {name}")
            p = Path(name)
            if not p.is_absolute():
                p = path.parent / p
            if p.suffix in {".sml", ".sig", ".ML", ".dat"}:
                visit(p)
                if p.name.endswith("Theory.sml"):
                    data = p.with_suffix(".dat")
                    if not data.exists():
                        data = p.parent / ".hol/objs" / data.name
                    visit(data)
            else:
                found = []
                for ext in (".uo", ".ui", ".sml", ".sig"):
                    q = Path(str(p) + ext)
                    if not q.exists():
                        q = p.parent / ".hol/objs" / (p.name + ext)
                    if q.is_file():
                        found.append(q)
                if not any(q.suffix in {".uo", ".ui"} for q in found):
                    raise ValueError(f"missing object dependency: {p}")
                for q in found:
                    visit(q)

    for path in roots:
        visit(path)
    return seen


def runtime_files(root):
    """Follow HOL text object dependencies, including source files."""
    root = Path(root)
    roots = [HERE / ".hol/objs/selftest.uo", HERE / "selftest.exe",
             root / "bin/hol", root / "bin/hol.state", root / "bin/hol.state0",
             HERE / "driver.py", HERE / "test_driver.py", HERE / "README.md",
             HERE / "Holmakefile"] + list(HERE.glob("*.sml"))
    # The dynamic loader/native runtime are not selected by the reference arm.
    native = subprocess.check_output(["ldd", str(root / "bin/hol")],
                                     text=True, stderr=subprocess.STDOUT)
    if "not found" in native:
        raise ValueError("unresolved native runtime dependency")
    native_paths = re.findall(r"(/[\w/+.,-]+)", native)
    if not native_paths:
        raise ValueError("native runtime dependency list is empty")
    roots.extend(native_paths)
    roots.extend(("/usr/local/bin/poly", "/usr/local/lib/libpolyml.so.16.0.0"))
    seen = walk_runtime(root, roots)
    if any("hhLearn" in p or "hhService" in p for p in seen):
        raise ValueError("old learning platform reached by runtime graph")
    return identity(seen)


def candidate_input(path):
    for row in Path(path).read_text().splitlines():
        parts = row.split("\t")
        if len(parts) != 2 or "Theory." not in parts[0]:
            raise ValueError("candidate needs qualified name<TAB>features")
        fs = parts[1].split(",") if parts[1] else []
        if any(not re.fullmatch(r"[0-9]+", f) for f in fs):
            raise ValueError("features must be nonnegative decimal integers")
        ns = list(map(int, fs))
        if ns != sorted(set(ns)):
            raise ValueError("features must be sorted and unique per row")
    # Duplicate names/identical vectors across rows are explicitly legal.


def machine():
    paths = ["/proc/self/cgroup", "/proc/meminfo", "/proc/cpuinfo",
             "/sys/fs/cgroup/cpuset.cpus.effective"]
    # Resolve this process's cgroup, not a guessed historical memory limit.
    cg = Path("/proc/self/cgroup").read_text().strip().split("::")[-1]
    base = Path("/sys/fs/cgroup") / cg.lstrip("/")
    while base.is_relative_to("/sys/fs/cgroup"):
        paths += [str(base / n) for n in
                  ("memory.max", "memory.high", "memory.current", "cpu.max",
                   "cpuset.cpus.effective")]
        if base == Path("/sys/fs/cgroup"):
            break
        base = base.parent
    return {"uname": list(platform.uname()), "observable": {
        p: Path(p).read_text() for p in paths if Path(p).is_file()},
        "cache": "fresh process; no eviction; OS/filesystem caches unknown",
        "interference": "no exclusive-host claim; agent trials serialized"}


def reference_runtime_head(root, pin=PIN):
    """Require the new develop pin in an explicitly recorded descendant."""
    subprocess.run(["git", "-C", str(root), "merge-base", "--is-ancestor",
                    pin, "HEAD"], check=True, stdout=subprocess.DEVNULL,
                   stderr=subprocess.PIPE)
    return subprocess.check_output(["git", "-C", str(root), "rev-parse",
                                    "--verify", "HEAD^{commit}"],
                                   text=True).strip()


def require_runtime_binding(root, here=HERE):
    expected = Path(root).resolve() / "src/AI/machine_learning/reference"
    if Path(here).resolve() != expected:
        raise ValueError("executing harness does not belong to runtime")


def audit_source_pins(root, paths, pin=PIN, historical=HISTORICAL_REFERENCE_PIN):
    result = {}
    for relative in paths:
        pinned = subprocess.check_output(
            ["git", "-C", str(root), "show", f"{pin}:{relative}"])
        sha = hashlib.sha256(pinned).hexdigest()
        prior = subprocess.check_output(
            ["git", "-C", str(root), "show", f"{historical}:{relative}"])
        if hashlib.sha256(prior).hexdigest() != sha:
            raise ValueError(f"reference differs from historical pin: {relative}")
        if digest(Path(root) / relative) != sha:
            raise ValueError(f"reference source differs: {relative}")
        result[relative] = sha
    return result


def freeze(args):
    out = Path(args.output).resolve()
    root = Path(args.runtime).resolve()
    require_runtime_binding(root)
    runtime_head = reference_runtime_head(root)
    out.mkdir(parents=True, exist_ok=False)
    fixed = fixed_inputs(args.fixed_root) if args.fixed_root else None
    if args.profile == "fixed" and not fixed:
        raise ValueError("fixed profile needs --fixed-root")
    fixture = args.profile == "fixture"
    theories, goals = ((["bool"], [
        "fixture/main\tReferenceFixture\tmain\t8",
        "bool/BOOL_CASES_AX\tbool\tBOOL_CASES_AX\t8"])
        if fixture else fixed[:2])
    (out / "theories.txt").write_text("\n".join(theories) + "\n")
    (out / "goals.tsv").write_text("\n".join(goals) + "\n")
    # No replacement population is chosen. Fixture data is intentionally
    # explicit, aliased, duplicated and differently ordered from natural data.
    if args.candidates:
        (out / "candidates.tsv").write_bytes(
            Path(args.candidates).read_bytes())
    elif fixture:
        (out / "candidates.tsv").write_text(
            "ReferenceFixtureTheory.main\t1\n"
            "ReferenceFixtureTheory.alias\t1\n"
            "ReferenceFixtureTheory.main\t1\n"
            "ReferenceFixtureTheory.dep\t2\n")
    elif args.arm != "natural-develop":
        raise ValueError("fixed matched arm requires explicit --candidates")
    else:
        (out / "candidates.tsv").write_text("")
    candidate_input(out / "candidates.tsv")
    files = runtime_files(root)
    source_audit = audit_source_pins(root, SOURCE_PATHS)
    files.update(identity(out.glob("*.tsv")))
    files.update(identity([out / "theories.txt"]))
    if fixed:
        files.update(fixed[2])
    if args.paths:
        (out / "paths.txt").write_bytes(Path(args.paths).read_bytes())
        files.update(identity([out / "paths.txt"]))
        # Freeze all supplied theory object/source/data attachments as well.
        for directory in (out / "paths.txt").read_text().splitlines():
            files.update(identity(p for p in Path(directory).glob("*")
                                  if p.is_file() and p.suffix in
                                  {".uo", ".ui", ".sml", ".sig", ".dat"}))
    plan = {"schema": 1, "pin": PIN,
            "historical_reference_pin": HISTORICAL_REFERENCE_PIN,
            "runtime_head": runtime_head,
            "runtime": str(root),
            "plan_directory": str(out),
            "label": "pinned-develop code; expanded selftest runtime; "
                     "NOT stock develop executable timing",
            "fixture": fixture, "profile": args.profile,
            "current_theory": "ReferenceFixture" if fixture
                              else args.current_theory,
            "warm": args.warm, "samples": args.samples,
            "arms": (["natural-develop", "matched-candidate"]
                     if args.arm == "both" else [args.arm]),
            "runtime_arguments": ["--gcthreads=1",
                                  f"--maxheap={args.maxheap_mib}"],
            "timeout_seconds": args.timeout, "files": files,
            "source_identical_to_pin": source_audit,
            "machine_at_freeze": machine(),
            "fixed_dispatch": None if not fixed else {
                "theories": len(fixed[0]), "goals": fixed[1],
                "source_files": fixed[2]}}
    save(out / "plan.json", plan)
    print(out / "plan.json")


def validate_passed(receipt, started, prefix, plan, plan_sha, sample, arm):
    """Reject an inconsistent or incomplete prior success without rerunning it."""
    if (receipt.get("plan") != plan_sha or type(receipt.get("sample")) is not int or
            receipt.get("sample") != sample or
            receipt.get("arm") != arm or receipt.get("status") != "passed" or
            type(receipt.get("exit")) is not int or receipt.get("exit") != 0 or
            receipt.get("timeout") is not False or
            receipt.get("parse_errors") != []):
        raise ValueError("invalid passed receipt identity or outcome")
    if (started.get("plan") != plan_sha or type(started.get("sample")) is not int or
            started.get("sample") != sample or
            started.get("arm") != arm or not isinstance(started.get("machine"), dict)):
        raise ValueError("missing or inconsistent start history")
    files = {kind: Path(str(prefix) + suffix) for kind, suffix in
             (("log", ".log"), ("resources", ".resources.json"),
              ("audit", ".audit.jsonl"))}
    expected = receipt.get("output_sha256")
    if not isinstance(expected, dict) or set(expected) != set(files):
        raise ValueError("missing output identities")
    for kind, path in files.items():
        if not path.is_file() or path.stat().st_size == 0 or digest(path) != expected[kind]:
            raise ValueError(f"missing, empty or changed {kind}")
    resources = json.loads(files["resources"].read_text())
    for key in ("elapsed_seconds", "max_rss_kib", "filesystem_inputs", "filesystem_outputs"):
        value = resources.get(key)
        if not nonnegative_number(value):
            raise ValueError("invalid resource observation")
    events = [json.loads(line[6:]) for line in files["log"].read_text().splitlines()
              if line.startswith("HHREF ")]
    if events != receipt.get("events") or any(event.get("arm") != arm for event in events):
        raise ValueError("output events differ from receipt")
    goals = [(fields[0], int(fields[3])) for fields in
             (line.split("\t") for line in
              (Path(plan["plan_directory"]) / "goals.tsv").read_text().splitlines())]
    if not goals:
        raise ValueError("empty planned goals")
    context = None
    candidate_count = 0
    audit_goals = []
    with files["audit"].open() as stream:
        for line in stream:
            entry = json.loads(line)
            kind = entry.get("kind")
            if kind == "context":
                if context is not None:
                    raise ValueError("duplicate audit context")
                context = entry
            elif kind == "candidate":
                candidate_count += 1
            elif kind == "ranking":
                audit_goals.append(entry.get("goal"))
            elif kind != "raw":
                raise ValueError("unknown audit record")
    if (context is None or type(context.get("candidates")) is not int or
            context.get("candidates") != candidate_count or
            audit_goals != [goal for goal, _ in goals]):
        raise ValueError("incomplete audit records")
    expected_rows = [("first", *goals[0])] + [("batch", *g) for g in goals]
    expected_rows += [(f"warm-{i}", *g) for i in range(plan["warm"]) for g in goals]
    rows = [event for event in events if event.get("event") == "result"]
    observed = [(row.get("phase"), row.get("goal"), row.get("limit")) for row in rows]
    if (observed != expected_rows or
            sum(event.get("event") == "entered" for event in events) != 1 or
            sum(event.get("event") == "complete" for event in events) != 1 or
            len(events) != len(rows) + 2 or events[0].get("event") != "entered" or
            events[-1].get("event") != "complete" or
            any(not isinstance(row.get("ranking"), list) or
                not all(isinstance(name, str) for name in row["ranking"])
                for row in rows)):
        raise ValueError("incomplete or mismatched result sequence")
    for row in rows:
        if type(row.get("limit")) is not int or any(
                not nonnegative_number(row.get(key)) for key in
                ("public_seconds", "setup_seconds", "feature_seconds",
                 "score_dependency_seconds", "theory_load_attach_seconds",
                 "post_load_seconds", "entry_seconds")):
            raise ValueError("invalid result timing or limit")
    if not nonnegative_number(events[-1].get("batch_seconds")):
        raise ValueError("invalid batch timing")
    for key in ("process_to_entry_seconds", "process_to_first_result_seconds",
                "process_wall_seconds"):
        value = receipt.get(key)
        if not nonnegative_number(value):
            raise ValueError("invalid receipt timing")


def nonnegative_number(value):
    if type(value) not in (int, float):
        return False
    try:
        return math.isfinite(value) and value >= 0
    except OverflowError:
        return False


def prescan(plan, out, plan_sha):
    """Only a contiguous, fully verified success prefix may be resumed."""
    suffixes = (".json", ".started.json", ".log", ".resources.json", ".audit.jsonl")
    prefixes = [(sample, arm, out / f"{sample:03d}-{arm}")
                for sample in range(plan["samples"]) for arm in plan["arms"]]
    allowed = {"plan.sha256"} | {p.name + suffix for _, _, p in prefixes
                                 for suffix in suffixes}
    unexpected = [p.name for p in out.iterdir() if p.name not in allowed]
    if unexpected:
        raise ValueError("unexpected run artifacts: " + ", ".join(sorted(unexpected)))
    gap = False
    complete = set()
    for sample, arm, prefix in prefixes:
        artifacts = [Path(str(prefix) + suffix) for suffix in suffixes]
        present = [os.path.lexists(p) for p in artifacts]
        if any(p.is_symlink() for p in artifacts):
            raise ValueError("symbolic link in run artifacts")
        if not any(present):
            gap = True
            continue
        if gap:
            raise ValueError("later artifacts follow an unstarted row")
        if not all(present):
            raise ValueError("incomplete prior row")
        receipt = json.loads(artifacts[0].read_text())
        started = json.loads(artifacts[1].read_text())
        validate_passed(receipt, started, prefix, plan, plan_sha, sample, arm)
        complete.add((sample, arm))
    return complete


def run(args):
    planpath = Path(args.plan).resolve()
    plan = json.loads(planpath.read_text())
    if (plan.get("schema") != 1 or plan.get("pin") != PIN or
            plan.get("historical_reference_pin") != HISTORICAL_REFERENCE_PIN):
        raise ValueError("frozen plan pin/schema mismatch")
    if (type(plan.get("samples")) is not int or plan["samples"] <= 0 or
            type(plan.get("warm")) is not int or plan["warm"] < 0 or
            type(plan.get("timeout_seconds")) is not int or plan["timeout_seconds"] <= 0 or
            plan.get("arms") not in (["natural-develop"], ["matched-candidate"],
                                     ["natural-develop", "matched-candidate"])):
        raise ValueError("invalid planned sample, time or arm constraints")
    require_runtime_binding(plan["runtime"])
    runtime = Path(plan["runtime"])
    verify(plan["files"])
    root = planpath.parent
    if str(root) != plan["plan_directory"]:
        raise ValueError("frozen plan relocation is unsupported; freeze anew")
    out = Path(args.output).resolve()
    out.mkdir(parents=True, exist_ok=True)
    bound = out / "plan.sha256"
    sha = digest(planpath)
    if bound.is_symlink():
        raise ValueError("symbolic link in plan binding")
    if bound.exists() and bound.read_text().strip() != sha:
        raise ValueError("restart plan changed")
    if not bound.exists():
        if any(out.iterdir()):
            raise ValueError("unbound output directory is not empty")
        with bound.open("x") as stream:
            stream.write(sha + "\n")
            stream.flush()
            os.fsync(stream.fileno())
    completed = prescan(plan, out, sha)
    if reference_runtime_head(runtime) != plan.get("runtime_head"):
        raise ValueError("runtime revision changed")
    if audit_source_pins(runtime, SOURCE_PATHS) != plan.get("source_identical_to_pin"):
        raise ValueError("reference source audit differs")
    current_graph = runtime_files(runtime)
    if any(plan["files"].get(path) != value for path, value in current_graph.items()):
        raise ValueError("runtime graph differs from frozen plan")
    attempted = 0
    failed = False
    for sample in range(plan["samples"]):
        for arm in plan["arms"]:
            prefix = out / f"{sample:03d}-{arm}"
            receipt = Path(str(prefix) + ".json")
            # Completed/failed rows stay completed/failed. No filtering,
            # automatic retry or replacement observation on restart.
            if (sample, arm) in completed:
                continue
            if args.max_rows is not None and attempted >= args.max_rows:
                return not failed
            attempted += 1
            save(str(prefix) + ".started.json", {"plan": sha,
                 "sample": sample, "arm": arm, "machine": machine()})
            env = {"PATH": "/usr/bin:/bin", "HOME": str(Path.home()),
                   "HOLDIR": plan["runtime"], "HHREF_ARM": arm,
                   "HHREF_THEORIES": str(root / "theories.txt"),
                   "HHREF_GOALS": str(root / "goals.tsv"),
                   "HHREF_CANDIDATES": str(root / "candidates.tsv"),
                   "HHREF_FIXTURE": str(plan["fixture"]).lower(),
                   "HHREF_CURRENT": plan["current_theory"],
                   "HHREF_WARM": str(plan["warm"]),
                   "HHREF_AUDIT": str(prefix) + ".audit.jsonl"}
            if (root / "paths.txt").exists():
                env["HHREF_PATHS"] = str(root / "paths.txt")
            command = ["/usr/bin/time", "-f",
                       '{"elapsed_seconds":%e,"max_rss_kib":%M,'
                       '"filesystem_inputs":%I,"filesystem_outputs":%O}',
                       "-o", str(prefix) + ".resources.json",
                       str(HERE / "selftest.exe"),
                       *plan["runtime_arguments"]]
            events = []
            first = []
            entered = []
            errors = []
            start = time.monotonic_ns()
            for suffix in (".log", ".resources.json", ".audit.jsonl"):
                if os.path.lexists(str(prefix) + suffix):
                    raise ValueError("output exists before launch: " + str(prefix) + suffix)
            with open(str(prefix) + ".log", "xb") as log:
                proc = subprocess.Popen(command, cwd=HERE, env=env,
                                        stdout=subprocess.PIPE,
                                        stderr=subprocess.STDOUT,
                                        start_new_session=True)

                def reader():
                    for row in proc.stdout:
                        arrived = time.monotonic_ns()
                        log.write(row)
                        log.flush()
                        if row.startswith(b"HHREF "):
                            try:
                                value = json.loads(row[6:])
                                events.append(value)
                                if value.get("phase") == "first":
                                    first.append((arrived - start) / 1e9)
                                if value.get("event") == "entered":
                                    entered.append((arrived - start) / 1e9)
                            except ValueError as e:
                                errors.append(str(e))
                thread = threading.Thread(target=reader)
                thread.start()
                timeout = False
                try:
                    proc.wait(timeout=plan["timeout_seconds"])
                except subprocess.TimeoutExpired:
                    timeout = True
                    # Terminate only this trial's private process group.
                    try:
                        os.killpg(proc.pid, signal.SIGKILL)
                    except ProcessLookupError:
                        pass
                    proc.wait()
                thread.join()
            complete = any(e.get("event") == "complete" for e in events)
            status = ("passed" if proc.returncode == 0 and complete
                      and not errors and len(first) == 1 else "failed")
            outputs = {kind: digest(str(prefix) + suffix) for kind, suffix in
                       (("log", ".log"), ("resources", ".resources.json"),
                        ("audit", ".audit.jsonl"))
                       if Path(str(prefix) + suffix).is_file()}
            record = {"plan": sha, "sample": sample, "arm": arm,
                 "status": status, "exit": proc.returncode, "timeout": timeout,
                 "command": command, "environment": env, "events": events,
                 "parse_errors": errors,
                 "process_to_entry_seconds": entered[0] if entered else None,
                 "process_to_first_result_seconds":
                     first[0] if first else None,
                 "process_wall_seconds": (time.monotonic_ns() - start) / 1e9,
                 "limits": "RSS process peak; I/O GNU time filesystem blocks, "
                           "NOT bytes; /proc self I/O events are cumulative bytes "
                           "(rchar/wchar include cached reads/writes); "
                           "CPU/page caches uncontrolled; parent "
                           "first-result includes launch/pipe/JSON emission; "
                           "no learned restore in reference", "output_sha256": outputs}
            if status == "passed":
                validate_passed(record,
                    json.loads(Path(str(prefix) + ".started.json").read_text()),
                    prefix, plan, sha, sample, arm)
            save(receipt, record)
            print(prefix.name, status)
            if status != "passed":
                return False
    return not failed


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="action", required=True)
    p = sub.add_parser("freeze")
    p.add_argument("--runtime", required=True)
    p.add_argument("--output", required=True)
    p.add_argument("--profile", choices=["fixture", "fixed"],
                   default="fixture")
    p.add_argument("--fixed-root")
    p.add_argument("--candidates")
    p.add_argument("--arm", choices=["natural-develop", "matched-candidate",
                                     "both"], default="both")
    p.add_argument("--paths")
    p.add_argument("--samples", type=int, default=1)
    p.add_argument("--warm", type=int, default=2)
    p.add_argument("--timeout", type=int, default=120)
    p.add_argument("--maxheap-mib", type=int, default=1024)
    p.add_argument("--current-theory", default="ReferenceContext")
    p = sub.add_parser("run")
    p.add_argument("--plan", required=True)
    p.add_argument("--output", required=True)
    p.add_argument("--max-rows", type=int)
    p = sub.add_parser("validate-fixed")
    p.add_argument("--fixed-root", required=True)
    p.add_argument("--output", required=True)
    args = parser.parse_args()
    if args.action == "validate-fixed":
        theories, goals, files = fixed_inputs(args.fixed_root)
        save(args.output, {"theories": theories, "goals": goals,
                           "source_files": files})
        return
    if args.action == "freeze":
        if (args.samples <= 0 or args.warm < 0 or args.timeout <= 0
                or not 1 <= args.maxheap_mib <= 24576):
            parser.error("positive samples/timeout; nonnegative warm; "
                         "heap in 1..24576 MiB required")
        freeze(args)
    else:
        if not run(args):
            raise SystemExit(1)


if __name__ == "__main__":
    main()
