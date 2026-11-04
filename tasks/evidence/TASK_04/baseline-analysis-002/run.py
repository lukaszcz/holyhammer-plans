"""Run committed source-verified tests and analyze retained rows only."""
import hashlib
import json
from pathlib import Path
import subprocess

root = Path('/home/lukasz/work/HOL/worktrees/holyhammer')
worktree = root / '.agent-files/task04-build-worktree'
tool = worktree / 'tools/task04-reference'
evidence = root / '.agent-files/tasks/evidence/TASK_04'
out = evidence / 'baseline-analysis-002'
commit = 'a9f267976124905e64252aef09d44f0f07396246'
files = sorted(tool.glob('*.py')) + sorted((tool / 'inputs-profile005').iterdir())
files += [evidence / 'contract_math.py',
          evidence / 'baseline-row-supervisor-006/run.py',
          evidence / 'baseline-row-supervisor-006/AUTHORITY.json',
          evidence / 'baseline-plan-freeze-run-003/natural/plan.json',
          evidence / 'baseline-plan-freeze-run-003/matched/plan.json',
          Path('/usr/bin/python3'), out / 'run.py']

def sha(path):
    h = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda:stream.read(1024 * 1024), b''): h.update(chunk)
    return h.hexdigest()

def snapshot():
    return {str(path):{'sha256':sha(path), 'resolved':str(path.resolve(strict=True))}
            for path in files}

head = subprocess.check_output(['/usr/bin/git', '-C', str(worktree), 'rev-parse',
                                'HEAD'], text=True).strip()
if head != commit:
    raise ValueError('worktree is not at the reviewed source candidate')
for path in sorted(tool.glob('*.py')) + sorted((tool / 'inputs-profile005').iterdir()):
    expected = subprocess.check_output(['/usr/bin/git', '-C', str(worktree), 'show',
                                       commit + ':' + str(path.relative_to(worktree))])
    if path.read_bytes() != expected:
        raise ValueError('source differs from commit: ' + str(path))
before = snapshot()
env = {'PATH':'/usr/local/bin:/usr/bin:/bin', 'LANG':'C.UTF-8', 'TZ':'UTC'}
tests = ['/usr/bin/python3', '-B', str(tool / 'run_tests.py'), '--source-commit', commit]
analysis = ['/usr/bin/python3', '-B', str(tool / 'analyze_baseline.py'),
            '--evidence-root', str(evidence), '--output', str(out / 'ANALYSIS.json')]
with (out / 'STARTED.json').open('x') as f:
    json.dump({'cwd':str(root), 'env':env, 'source_commit':commit,
               'tests_argv':tests, 'analysis_argv':analysis, 'before':before},
              f, indent=2, sort_keys=True); f.write('\n')
with (out / 'tests.stdout').open('x') as stdout, (out / 'tests.stderr').open('x') as stderr:
    test = subprocess.run(tests, cwd=root, env=env, stdout=stdout, stderr=stderr)
if test.returncode != 0:
    raise SystemExit('source-only tests failed')
with (out / 'analysis.stdout').open('x') as stdout, (out / 'analysis.stderr').open('x') as stderr:
    analyzed = subprocess.run(analysis, cwd=root, env=env, stdout=stdout, stderr=stderr)
after = snapshot()
with (out / 'EXIT.json').open('x') as f:
    json.dump({'tests_exit':test.returncode, 'analysis_exit':analyzed.returncode,
               'source_unchanged':before == after, 'after':after},
              f, indent=2, sort_keys=True); f.write('\n')
if analyzed.returncode or before != after:
    raise SystemExit('analysis failed or source changed')
print('source-bound tests and analysis passed')
