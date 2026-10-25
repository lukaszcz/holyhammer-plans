#!/usr/bin/env python3
"""Immutable semantic native staging and SINGLE serialized qualification launch.

No matrix, optimizer or product edits. Each arm is explicitly requested.
"""
import argparse
import importlib.util
import json
from pathlib import Path
import shutil

HERE = Path(__file__).resolve().parent


def module(name):
    spec = importlib.util.spec_from_file_location(name, HERE / (name + '.py'))
    result = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(result)
    return result


s = module('semantics')
r = module('runtime')


def attachment(epoch):
    source = r.REFERENCE
    manifest = json.loads((source / 'manifest.json').read_text())
    prefix = 'tmp/holyhammer-task18-repair-evidence/fixed-theories/'
    expected = {v['member'][len(prefix):]: v['sha256']
                for v in manifest['locations'].values()
                if v.get('member', '').startswith(prefix)}
    root = epoch / 'work/ordinary/fixed-theories'
    s.require(len(expected) == manifest['ordinary_attachment_files'],
              'attachment cardinality')
    for name, digest in expected.items():
        s.require(s.sha(root / name) == digest, 'attachment bytes: ' + name)
    theories = (source / 'inputs/theories.txt').read_text().splitlines()
    s.require(len(theories) == 279, 'theory cardinality')
    for thy in theories:
        for suffix in ('.ui', '.uo', '.sml', '.sig', '.dat'):
            name = thy + 'Theory' + suffix
            s.require(name in expected, 'theory attachment: ' + name)
    return dict(files=len(expected), theories=len(theories),
                identities=expected)


def stage(parent, out, epoch, revision, reuse_oracle_from=None):
    old = s.verify_preparation(parent)
    r.verify(epoch)
    s.require(not out.exists(), 'stage already exists')
    audit = attachment(epoch)
    shutil.copytree(parent, out)
    # New preparation owns its changed source identities, never edits parent.
    for name in ('qualification.sml', 'qualification-candidate.sml'):
        shutil.copyfile(HERE / name, out / name)
    common = (HERE / 'qualification.sml').read_text().split(
        '(* Ordinary simp metadata,')[0]
    (out / 'qualification-common.sml').write_text(common)
    for name in ('semantics.py', 'test_semantics.py', 'semantics-native.py'):
        shutil.copyfile(HERE / name, out / 'preparation' / name)
    # Original attachment is flat with historical absolute module edges.
    # Retain it unchanged; create a private, relocated HOLFileSys view.
    theory_root = out / 'theories'
    theory_root.mkdir()
    theory_objects = theory_root / '.hol/objs'
    theory_objects.mkdir(parents=True)
    source_root = epoch / 'work/ordinary/fixed-theories'
    for name, digest in audit['identities'].items():
        source = source_root / name
        target = theory_root / name
        if source.suffix in ('.ui', '.uo'):
            lines = source.read_text().splitlines()
            relocated = []
            for line in lines:
                if not line:
                    continue
                base = Path(line).name
                s.require(base in audit['identities'] or
                          base + '.ui' in audit['identities'],
                          'unresolved ordinary edge: ' + line)
                relocated.append(str(theory_root / base))
            target.write_text(''.join(line + '\n' for line in relocated))
        else:
            shutil.copyfile(source, target)
        if source.suffix in ('.ui', '.uo') or (
                source.stem.endswith('Theory') and
                source.suffix in ('.sml', '.sig', '.dat')):
            shutil.copyfile(target, theory_objects / name)
    # The original retained corpus export included boolTheory's 196 global
    # aliases (interactive ordinary context); hol run does not open them.
    # Recreate that namespace, not a synthetic corpus or altered comparator.
    for name in ('selftest.sml', 'candidate-selftest.sml'):
        path = out / name
        text = path.read_text()
        text = text.replace('val _ = use "qualification',
                            'open boolTheory;\nval _ = use "qualification')
        path.write_text(text)
    objects = out / '.hol/objs'
    objects.mkdir(parents=True, exist_ok=True)
    for name in ('selftest', 'candidate-selftest'):
        (objects / (name + '.ui')).write_text('')
        (objects / (name + '.uo')).write_text(
            str(out / (name + '.sml')) + '\n')
    work = epoch / ('work/semantics-' + revision)
    work.mkdir(exist_ok=False)
    for name in ('oracle', 'candidate'):
        (work / name).mkdir()
    paths = work / 'paths.txt'
    paths.write_text(str(theory_root) + '\n')
    controls = dict(revision=revision, epoch=str(epoch),
        oracle=str(work / 'oracle'), candidate=str(work / 'candidate'),
        paths=str(paths), paths_sha256=s.sha(paths),
        labels={'oracle': 'semantics-oracle-' + revision, **{
            st + '-' + m: 'semantics-' + st + '-' + m + '-' + revision
            for st in s.STATES for m in s.METHODS}})
    # Existing manifest belongs to the parent; preserve it in the child.
    (out / 'manifest.json').rename(out / 'parent-manifest.json')
    s.put(out / 'attachment-audit.json', audit)
    if reuse_oracle_from is not None:
        prior = s.verify_preparation(reuse_oracle_from)['native']
        r.verify(Path(prior['epoch']))
        controls['oracle'] = prior['oracle']
        controls['oracle_reuse'] = s.freeze_oracle_reuse(
            out, reuse_oracle_from, epoch)
    identities = {str(p.relative_to(out)): s.sha(p) for p in out.rglob('*')
                  if p.is_file()}
    s.put(out / 'manifest.json', dict(old, files=identities,
        parent=str(parent), parent_sha256=s.sha(parent / 'manifest.json'),
        native=controls, driver_sha256=s.sha(HERE / 'semantics.py')))
    s.verify_preparation(out)
    print(json.dumps(controls, sort_keys=True))


def run(out, arm):
    manifest = s.verify_preparation(out)
    c = manifest['native']
    epoch = Path(c['epoch'])
    s.require(s.sha(c['paths']) == c['paths_sha256'], 'paths changed')
    # Runtime verification is read-only and must precede every fresh process.
    r.verify(epoch)
    common = {'HHSEM_INPUTS': str(Path(manifest['source']) / 'inputs'),
              'HHREF_PATHS': c['paths']}
    if arm == 'oracle':
        s.require('oracle_reuse' not in c,
                  'frozen reused oracle must not be relaunched')
        heap = epoch / 'work/candidate/bin/hol.state'
        script = 'selftest'
        env = dict(common, HHSEM_OUTPUT=c['oracle'],
                   HHSEM_GRAPH=str(epoch / 'work/reference-graph'))
    else:
        state, method = arm.split('-')
        s.require(state in s.STATES and method in s.METHODS, 'invalid arm')
        heap = epoch / 'runtime/candidate-clock.state'
        script = 'candidate-selftest'
        env = dict(common, HHSEM_OUTPUT=c['candidate'],
                   HHREF_STATE=state, HHREF_METHOD=method)
    command = [epoch / 'work/candidate/bin/hol', 'run',
               '--holstate=' + str(heap), '--minheap=4096', '--maxheap=4096',
               '--gcthreads=1', script]
    r.run(epoch, c['labels'][arm], command, out, env)
    print('completed', c['labels'][arm], flush=True)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    commands = p.add_subparsers(dest='command', required=True)
    q = commands.add_parser('stage')
    q.add_argument('--parent', type=Path, required=True)
    q.add_argument('--out', type=Path, required=True)
    q.add_argument('--epoch', type=Path, required=True)
    q.add_argument('--revision', required=True)
    q.add_argument('--reuse-oracle-from', type=Path)
    q = commands.add_parser('run')
    q.add_argument('--out', type=Path, required=True)
    q.add_argument('--arm', required=True)
    args = p.parse_args()
    if args.command == 'stage':
        stage(args.parent.resolve(), args.out.resolve(), args.epoch.resolve(),
              args.revision, args.reuse_oracle_from.resolve()
              if args.reuse_oracle_from else None)
    else:
        run(args.out.resolve(), args.arm)


if __name__ == '__main__':
    main()
