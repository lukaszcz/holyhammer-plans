#!/usr/bin/env python3
"""Own a source-bound full-profile consumer."""
import argparse
import fcntl
import hashlib
import json
import os
import shutil
import stat
from pathlib import Path
import sys
import types

HERE = Path(__file__).resolve().parent
BASE = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_05/z3style-runner-001/runner.py')
BASE_SHA = '5d2ff56af737c5a2b9330f2ff3e7d3ac3b3f695059bd84e291b7daf32ec2a9cb'


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check_source_stage(directory, files, extras=()):
    if directory.is_symlink() or directory.resolve(strict=True) != directory:
        raise ValueError('unsafe source stage')
    if {path.name for path in directory.iterdir()} != set(files) | set(extras):
        raise ValueError('source stage member set differs')
    for name, expected in files.items():
        path = directory / name
        if path.is_symlink() or not path.is_file() or digest(path) != expected:
            raise ValueError('source stage differs: ' + name)


def load(path, sha, name):
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != sha:
        raise ValueError('source differs: ' + str(path))
    mod = types.ModuleType(name)
    mod.__file__ = str(path)
    sys.modules[name] = mod
    exec(compile(raw, str(path), 'exec'), mod.__dict__)
    return mod


def check_profile_plan(profile_plan, module_arm, runtime, result, work, entry, built):
    profile_arm = 'develop' if module_arm == 'reference' else 'candidate'
    if (profile_plan.get('arm') != profile_arm or
            profile_plan.get('runtime') != str(runtime) or
            profile_plan.get('maxheap_mib') != 4096 or
            profile_plan.get('environment', {}).get('HOME') != str(work) or
            profile_plan.get('environment', {}).get('TMPDIR') != '/tmp' or
            profile_plan.get('environment', {}).get('HHQUAL_ENTRY') != str(entry) or
            profile_plan.get('environment', {}).get('TASK07_BOOT_MODULE') != str(built / 'module/boot') or
            profile_plan.get('output_plan', {}).get('directory') != str(result)):
        raise ValueError('consumer plan binding differs')


def read_pinned(path, expected):
    if path.is_symlink() or not path.is_file():
        raise ValueError('unsafe pinned input')
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != expected:
        raise ValueError('pinned input differs: ' + str(path))
    return raw


def check_loader_authority(profile_plan, module_arm, evidence, built):
    authority = evidence / 'cache-fix-loader-authority-001'
    bindings = evidence / 'cache-fix-preload-bindings-001'
    authority_raw = read_pinned(authority / 'MANIFEST.json',
            '868caf99b61875d24beb4f6385f80b220eaedc5c0312b189fe353a902f373028')
    binding_raw = read_pinned(bindings / 'MANIFEST.json',
            '5b4e01364a8f44f4c75990ae8f90cb273db4b9320b9edd32c1cd430f4add496a')
    am = json.loads(authority_raw)['arms'][module_arm]
    bm = json.loads(binding_raw)['arms'][module_arm]
    files = {'TASK07_PRELOAD_INITIAL': ('preload-initial.json', am['preload-initial.json']),
             'TASK07_STARTUP_SNAPSHOT': ('startup.json', am['startup.json']),
             'TASK07_PRELOAD_CLOSURE': ('closure.json', am['closure.json']),
             'TASK07_BOOTSTRAP_CLOSURE': ('closure.json', am['closure.json']),
             'TASK07_PATHS': ('load-paths.txt', am['load-paths.txt']),
             'HHQUAL_PATHS': ('load-paths.txt', am['load-paths.txt'])}
    env, inputs = profile_plan['environment'], profile_plan['inputs']
    for key, (name, expected) in files.items():
        path = authority / module_arm / name
        if env.get(key) != str(path) or inputs.get(str(path)) != expected or digest(path) != expected:
            raise ValueError('loader authority binding differs: ' + key)
    binding = bindings / (module_arm + '.json')
    if (env.get('TASK07_PRELOAD_BINDINGS') != str(binding) or
            inputs.get(str(binding)) != bm or digest(binding) != bm):
        raise ValueError('preload binding differs')
    for key, directory, name in (('FEATURE','module','mlFeature'), ('THMDATA','module','mlThmData'),
                                 ('KNN','module','mlNearestNeighbor'), ('SELFTEST','qualifier','RunSelftest')):
        stem = built / directory / name
        source = stem.with_suffix('.sml')
        if (env.get('TASK07_' + key + '_STEM') != str(stem) or
                env.get('TASK07_' + key + '_SOURCE') != str(source) or
                inputs.get(str(source)) != digest(source)):
            raise ValueError('preload stem differs: ' + key)
    boot = built / 'module/boot.sml'
    if env.get('TASK07_BOOT_SOURCE') != str(boot) or inputs.get(str(boot)) != digest(boot):
        raise ValueError('boot source differs')


def check_candidate_authority(profile_plan, entry, entry_sha, survey, completion, started,
                              survey_sha, completion_sha, started_sha):
    survey_raw = read_pinned(survey, survey_sha)
    completion_raw = read_pinned(completion, completion_sha)
    started_raw = read_pinned(started, started_sha)
    if (survey.parent != completion.parent or survey.parent != started.parent or
            json.loads(completion_raw)['survey_sha256'] != survey_sha):
        raise ValueError('dynamic survey predecessor differs')
    argv = json.loads(started_raw)['argv']
    if (argv.count('--guard-entry') != 1 or argv.count('--guard-entry-sha256') != 1 or
            argv[argv.index('--guard-entry') + 1] != str(entry) or
            argv[argv.index('--guard-entry-sha256') + 1] != entry_sha):
        raise ValueError('candidate guard predecessor differs')
    runtime = Path(profile_plan['runtime'])
    sources = json.loads(survey_raw)['sources']
    for key, relative in (('SLICE', 'src/holyhammer/hhSlice'),
                          ('DIRECT', 'src/holyhammer/hhDirectKnn'),
                          ('ADAPTER', 'src/holyhammer/reference-direct/DirectReference')):
        stem = str(runtime / relative)
        source = stem + '.sml'
        item = sources.get(source, {})
        if (profile_plan['environment'].get('TASK07_' + key + '_MODULE') != stem or
                profile_plan['environment'].get('TASK07_' + key + '_SOURCE') != source or
                item.get('path') != source or
                profile_plan['inputs'].get(source) != item.get('sha256')):
            raise ValueError('candidate dynamic stem differs: ' + key)
    closure = profile_plan['environment'].get('TASK07_MODULE_CLOSURE')
    if closure not in profile_plan['inputs']:
        raise ValueError('candidate closure not bound')
    raw = Path(closure).read_bytes()
    if (hashlib.sha256(raw).hexdigest() != profile_plan['inputs'][closure] or
            json.loads(raw) != {'sources': json.loads(survey_raw)['sources']}):
        raise ValueError('candidate dynamic closure differs')


def main():
    p = argparse.ArgumentParser()
    for k in ('authority', 'plan', 'scratch', 'ledger', 'ledger-manifest',
              'output', 'build-source', 'stage', 'stage-receipt', 'paths',
              'loader', 'closure-source', 'target', 'stage-completion', 'copy-completion',
              'stage-exit', 'stage-sync', 'inspector-argv', 'expected-inventory',
              'upper-freeze', 'profile-graph', 'profile-graph-completion',
              'integration-graph', 'integration-completion', 'integration-owner',
              'module-source', 'module-manifest', 'qualifier-source', 'qualifier-manifest',
              'built', 'descriptors', 'build-completion', 'build-owner', 'entry',
              'consumer-plan', 'consumer', 'result', 'work', 'adapter',
              'adapter-snapshot', 'adapter-completion', 'adapter-owner',
              'dynamic-survey', 'dynamic-completion', 'dynamic-started', 'dynamic-owner'):
        p.add_argument('--' + k, type=Path, required=True)
    for k in ('authority-sha256', 'plan-sha256', 'execute-sha256',
              'inspector-sha256', 'last-group-sha256', 'ledger-manifest-sha256',
              'stage-sha256', 'paths-sha256', 'loader-sha256', 'closure-sha256',
              'support-sha256', 'graph-sha256', 'mount-sha256', 'owner-sha256',
              'stage-completion-sha256', 'copy-completion-sha256', 'stage-exit-sha256',
              'inspector-argv-sha256', 'expected-inventory-sha256', 'stage-sync-sha256',
              'upper-freeze-sha256', 'profile-graph-sha256', 'profile-graph-completion-sha256',
              'integration-graph-sha256', 'integration-completion-sha256',
              'integration-owner-sha256', 'overlay-tree-sha256', 'checker-sha256',
              'module-manifest-sha256', 'qualifier-manifest-sha256',
              'inner-sha256', 'heap-sha256', 'holmake-sha256', 'hol-sha256',
              'descriptors-sha256', 'build-completion-sha256', 'build-owner-sha256', 'entry-sha256',
              'consumer-plan-sha256', 'consumer-sha256', 'adapter-snapshot-sha256',
              'adapter-completion-sha256', 'adapter-owner-sha256',
              'dynamic-survey-sha256', 'dynamic-completion-sha256', 'dynamic-started-sha256',
              'dynamic-owner-sha256'):
        p.add_argument('--' + k, required=True)
    p.add_argument('--module-arm', choices=('reference', 'candidate'), required=True)
    a = p.parse_args()
    if digest(Path(__file__)) != a.owner_sha256:
        raise ValueError('owner differs')
    evidence = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_07')
    if (a.output.exists() or a.output.is_symlink() or a.output.parent != evidence or
            a.output.parent.resolve(strict=True) != evidence or
            not a.output.name.startswith('cache-fix-profile-owner-')):
        raise ValueError('unsafe output')
    a.output.mkdir(mode=0o700)
    base = load(BASE, BASE_SHA, 'task07_stage_compare_base')
    base.write_json(a.output / 'STARTED.json', {'argv': sys.argv})
    try:
        inputs = ((a.authority, a.authority_sha256), (a.plan, a.plan_sha256),
                  (a.ledger_manifest, a.ledger_manifest_sha256),
                  (a.stage_receipt, a.stage_sha256), (a.paths, a.paths_sha256),
                  (a.loader, a.loader_sha256), (a.closure_source, a.closure_sha256),
                  (a.stage_completion, a.stage_completion_sha256),
                  (a.copy_completion, a.copy_completion_sha256),
                  (a.stage_exit, a.stage_exit_sha256), (a.stage_sync, a.stage_sync_sha256),
                  (a.inspector_argv, a.inspector_argv_sha256),
                  (a.expected_inventory, a.expected_inventory_sha256),
                  (a.upper_freeze, a.upper_freeze_sha256),
                  (a.profile_graph, a.profile_graph_sha256),
                  (a.profile_graph_completion, a.profile_graph_completion_sha256),
                  (a.integration_graph, a.integration_graph_sha256),
                  (a.integration_completion, a.integration_completion_sha256),
                  (a.integration_owner, a.integration_owner_sha256),
                  (HERE / 'overlay_tree.py', a.overlay_tree_sha256),
                  (HERE / 'composite_check.py', a.checker_sha256),
                  (HERE / 'lower_stage_support.py', a.support_sha256),
                  (HERE / 'qualification_stage_graph.py', a.graph_sha256),
                  (HERE / 'composite_adapter_mount.sh', a.mount_sha256),
                  (HERE / 'profile_consumer_inner.py', a.inner_sha256),
                  (a.module_manifest, a.module_manifest_sha256),
                  (a.qualifier_manifest, a.qualifier_manifest_sha256),
                  (a.descriptors, a.descriptors_sha256),
                  (a.build_completion, a.build_completion_sha256),
                  (a.build_owner, a.build_owner_sha256), (a.entry, a.entry_sha256),
                  (a.consumer_plan, a.consumer_plan_sha256), (a.consumer, a.consumer_sha256),
                  (a.adapter_snapshot, a.adapter_snapshot_sha256),
                  (a.adapter_completion, a.adapter_completion_sha256),
                  (a.adapter_owner, a.adapter_owner_sha256),
                  (a.dynamic_survey, a.dynamic_survey_sha256),
                  (a.dynamic_completion, a.dynamic_completion_sha256),
                  (a.dynamic_started, a.dynamic_started_sha256),
                  (a.dynamic_owner, a.dynamic_owner_sha256),
                  (HERE / 'postbuild_inspect.py', a.inspector_sha256),
                  (HERE / 'execute_groups.py', a.execute_sha256),
                  (Path(__file__), a.owner_sha256))
        def check():
            if any(path.is_symlink() or digest(path) != sha for path, sha in inputs):
                raise ValueError('pinned input differs')
        check()
        stage_complete = json.loads(a.stage_completion.read_bytes())
        copy_complete = json.loads(a.copy_completion.read_bytes())
        if (stage_complete['stage_sha256'] != a.stage_sha256 or
                stage_complete['private_after_sha256'] != copy_complete['copy_sha256'] or
                stage_complete['sync_sha256'] != a.stage_sync_sha256 or
                not base.clean(json.loads(a.stage_exit.read_bytes()))):
            raise ValueError('stage build or private runtime provenance differs')
        authority = json.loads(a.authority.read_bytes())
        plan = json.loads(a.plan.read_bytes())
        generated = authority['runtime_identity']['generated']
        if (generated['bin/hol']['sha256'] != a.hol_sha256 or
                generated['bin/Holmake']['sha256'] != a.holmake_sha256 or
                generated['bin/hol.state.min']['sha256'] != a.heap_sha256):
            raise ValueError('Holmake or heap differs from accepted authority')
        execute = load(HERE / 'execute_groups.py', a.execute_sha256, 'task07_compare_execute')
        arm = execute.validate_authority(plan, authority, a.plan_sha256)
        if arm != 'candidate':
            raise ValueError('composite is candidate-only')
        runtime = Path(execute.RUNTIMES[arm]).resolve(strict=True)
        targets = {'develop': 'src/AI/machine_learning/task04-namespace-diagnostic-002',
                   'candidate': 'src/AI/machine_learning/reference'}
        if (a.target != runtime / targets[arm] or str(a.scratch) != authority['scratch'] or
                str(a.ledger) != authority['ledger'] or a.stage.is_symlink() or
                a.stage.resolve(strict=True) != a.stage):
            raise ValueError('runtime or stage path differs')
        profile_complete = json.loads(a.profile_graph_completion.read_bytes())
        integration_complete = json.loads(a.integration_completion.read_bytes())
        if (profile_complete['graph_sha256'] != a.profile_graph_sha256 or
                integration_complete['output_hashes']['loader-after.json'] != a.integration_graph_sha256 or
                not base.clean(json.loads(a.integration_owner.read_bytes()))):
            raise ValueError('accepted graph owner evidence differs')
        upper_summary = json.loads(a.upper_freeze.read_bytes())
        bound = upper_summary.get('integration_receipts_and_prior_inventory', {})
        if any(bound.get(str(path)) != value for path, value in (
                (a.integration_completion, a.integration_completion_sha256),
                (a.integration_owner, a.integration_owner_sha256),
                (a.integration_graph, a.integration_graph_sha256))):
            raise ValueError('upper freeze integration pairing differs')
        upper_root = a.upper_freeze.parent
        if (digest(upper_root / 'PROFILE.json') != upper_summary['profile_sha256'] or
                digest(upper_root / 'INTEGRATION.json') != upper_summary['integration_sha256'] or
                upper_summary['ledger_manifest_sha256'] != a.ledger_manifest_sha256 or
                upper_summary['tree_sha256'] != a.overlay_tree_sha256):
            raise ValueError('upper freeze differs')
        tree = load(HERE / 'overlay_tree.py', a.overlay_tree_sha256, 'task07_composite_tree')
        profile_upper = a.scratch / 'upper'
        integration_upper = Path('/tmp/task07-cache-exact-integration-run-002/upper')
        profile_snapshot = json.loads((upper_root / 'PROFILE.json').read_bytes())['entries']
        integration_snapshot = json.loads((upper_root / 'INTEGRATION.json').read_bytes())['entries']
        def check_uppers():
            if (tree.snapshot(profile_upper) != profile_snapshot or
                    tree.snapshot(integration_upper) != integration_snapshot):
                raise ValueError('retained upper changed')
        build = execute.load_build(a.build_source.resolve(strict=True))
        module_raw = a.module_manifest.read_bytes()
        qualifier_raw = a.qualifier_manifest.read_bytes()
        if (hashlib.sha256(module_raw).hexdigest() != a.module_manifest_sha256 or
                hashlib.sha256(qualifier_raw).hexdigest() != a.qualifier_manifest_sha256):
            raise ValueError('source manifest differs')
        module_files = json.loads(module_raw)['files'][a.module_arm]
        qualifier_files = json.loads(qualifier_raw)['files']
        if (a.module_source.name != a.module_arm or
                a.module_manifest != a.module_source.parent / 'MANIFEST.json' or
                a.qualifier_manifest != a.qualifier_source / 'SOURCE.json'):
            raise ValueError('source manifest pairing differs')
        if (set(module_files) != {'mlFeature.sml', 'mlFeature.sig', 'mlThmData.sml',
                                  'mlThmData.sig', 'mlNearestNeighbor.sml',
                                  'mlNearestNeighbor.sig', 'boot.sml'} or
                set(qualifier_files) != {'Qualification.sml', 'TrackedLoad.sml',
                                         'TieWitness.sml', 'RunSelftest.sml',
                                         'RunEntry.sml', 'Reference.sml', 'Holmakefile'}):
            raise ValueError('source stage inventory differs')
        def check_sources():
            check_source_stage(a.module_source, module_files)
            check_source_stage(a.qualifier_source, qualifier_files, ('SOURCE.json',))
        check_sources()
        support = load(HERE / 'lower_stage_support.py', a.support_sha256, 'task07_adapter_support')
        if (a.built.is_symlink() or a.built.resolve(strict=True) != a.built or
                a.descriptors != a.built / 'DESCRIPTORS.json' or
                a.build_completion != a.built / 'COMPLETED.json' or
                a.build_owner != a.built / 'EXIT.json'):
            raise ValueError('descriptor owner pairing differs')
        built = json.loads(a.descriptors.read_bytes())
        completion = json.loads(a.build_completion.read_bytes())
        if (built.get('arm') != a.module_arm or
                completion.get('descriptors_sha256') != a.descriptors_sha256 or
                not base.clean(json.loads(a.build_owner.read_bytes()))):
            raise ValueError('descriptor completion differs')
        def check_built():
            if (support.snapshot(a.built / 'module') != built['module'] or
                    support.snapshot(a.built / 'qualifier') != built['qualifier']):
                raise ValueError('built descriptor stage differs')
        check_built()
        expected_stage = json.loads(a.stage_receipt.read_bytes())['files']
        if support.snapshot(a.stage) != expected_stage:
            raise ValueError('qualified reference stage differs')
        before = build.runtime_identity(runtime)
        if before != authority['runtime_identity']:
            raise ValueError('lower runtime differs')
        fd = os.open(a.ledger / '.outer.lock', os.O_RDONLY | getattr(os, 'O_NOFOLLOW', 0))
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        os.set_inheritable(fd, True)
        try:
            inspector = load(HERE / 'postbuild_inspect.py', a.inspector_sha256,
                             'task07_compare_inspector')
            manifest = json.loads(a.ledger_manifest.read_bytes())
            def ledger_check():
                if (inspector.ledger_inventory(a.ledger) != manifest['files'] or
                        digest(a.ledger / ('group-%03d.json' % (len(plan['groups']) - 1))) !=
                        a.last_group_sha256):
                    raise ValueError('ledger differs')
                return inspector.verify_owners(a.ledger, a.authority_sha256,
                                               a.plan_sha256, base.clean)
            owners = ledger_check()
            check_uppers()
            check_built()
            (a.output / 'tmp').mkdir()
            profile_raw = a.consumer_plan.read_bytes()
            if hashlib.sha256(profile_raw).hexdigest() != a.consumer_plan_sha256:
                raise ValueError('consumer plan differs')
            profile_plan = json.loads(profile_raw)
            check_profile_plan(profile_plan, a.module_arm, runtime, a.result, a.work,
                               a.entry, a.built)
            check_loader_authority(profile_plan, a.module_arm, evidence, a.built)
            profile_env = profile_plan['environment']
            if (profile_env.get('TASK07_PROVIDER_GRAPH') != str(a.profile_graph) or
                    profile_plan['inputs'].get(str(a.profile_graph)) != a.profile_graph_sha256):
                raise ValueError('provider graph binding differs')
            if a.module_arm == 'candidate':
                if (a.dynamic_owner.parent != a.dynamic_completion.parent or
                        not base.clean(json.loads(a.dynamic_owner.read_bytes()))):
                    raise ValueError('dynamic survey owner differs')
                check_candidate_authority(profile_plan, a.entry, a.entry_sha256,
                                          a.dynamic_survey, a.dynamic_completion,
                                          a.dynamic_started, a.dynamic_survey_sha256,
                                          a.dynamic_completion_sha256, a.dynamic_started_sha256)
            for directory in (a.result, a.work):
                if (directory.parent != evidence or directory.is_symlink() or
                        directory.resolve(strict=True) != directory or not directory.is_dir() or
                        directory.stat().st_uid != os.getuid() or
                        stat.S_IMODE(directory.stat().st_mode) != 0o700):
                    raise ValueError('unsafe result or work path')
            if a.result == a.work or a.result == a.output or a.work == a.output:
                raise ValueError('private paths overlap')
            if any(a.work.iterdir()):
                raise ValueError('private work is not empty')
            if (a.adapter.is_symlink() or a.adapter.resolve(strict=True) != a.adapter or
                    digest(a.adapter / 'DirectReference.sml') !=
                    '12c2fabf5669a0c5f930345467e7f47a79646923f66e0cbf7e4684002cb4ab2d'):
                raise ValueError('adapter source differs')
            if (a.adapter_snapshot != a.adapter.parent / 'ADAPTER.json' or
                    a.adapter_completion != a.adapter.parent / 'COMPLETED.json' or
                    a.adapter_owner != a.adapter.parent / 'EXIT.json' or
                    json.loads(a.adapter_completion.read_bytes()).get('adapter_sha256') != a.adapter_snapshot_sha256 or
                    not base.clean(json.loads(a.adapter_owner.read_bytes()))):
                raise ValueError('adapter predecessor differs')
            adapter_snapshot = json.loads(a.adapter_snapshot.read_bytes())['files']
            if support.snapshot(a.adapter) != adapter_snapshot:
                raise ValueError('adapter snapshot differs')
            checker = HERE / 'composite_check.py'
            bootstrap = ('import hashlib,pathlib,sys; p=pathlib.Path(sys.argv[1]); '
                         'b=p.read_bytes(); hashlib.sha256(b).hexdigest()==sys.argv[2] '
                         'or sys.exit("source differs"); sys.argv=[str(p)]+sys.argv[3:]; '
                         'exec(compile(b,str(p),"exec"),{"__name__":"__main__",'
                         '"__file__":str(p)})')
            inner_script = HERE / 'profile_consumer_inner.py'
            inner = ['/usr/bin/python3', '-B', '-c', bootstrap, str(inner_script),
                     a.inner_sha256, str(runtime), str(a.output / 'merged'),
                     str(a.output), str(fd),
                     str(a.profile_graph), a.profile_graph_sha256, str(a.integration_graph),
                     a.integration_graph_sha256, str(checker), a.checker_sha256,
                     a.heap_sha256, a.hol_sha256, str(a.consumer), a.consumer_sha256,
                     str(a.consumer_plan), a.consumer_plan_sha256, str(a.result), str(a.work),
                     str(a.adapter), a.module_arm]
            cmd = ['/usr/bin/unshare', '--user', '--map-root-user', '--mount', '--propagation',
                   'private', '/bin/sh', str(HERE / 'composite_adapter_mount.sh'), str(runtime),
                   str(profile_upper), str(integration_upper), str(a.output), *inner]
            env = {'PATH': '/usr/local/bin:/usr/bin:/bin', 'LC_ALL': 'C', 'TZ': 'UTC',
                   'HOME': str(a.output), 'HOLDIR': str(runtime)}
            base.WORKTREE = runtime
            base.write_json(a.output / 'COMMAND.json', {'argv': cmd, 'env': env,
                                                        'cwd': str(runtime), 'timeout': 3900})
            base.write_json(a.output / 'PREFLIGHT.json', base.capacity('task07-stage-compare', True))
            check()
            previous = Path.cwd()
            try:
                os.chdir(runtime)
                base.run_owned(base.owner_module(base.OWNER_SHA), 'task07-stage-compare',
                               cmd, env, a.output, 3900)
            finally:
                os.chdir(previous)
            check_uppers()
            check_sources()
            check_built()
            check_loader_authority(profile_plan, a.module_arm, evidence, a.built)
            if a.module_arm == 'candidate':
                check_candidate_authority(profile_plan, a.entry, a.entry_sha256,
                                          a.dynamic_survey, a.dynamic_completion,
                                          a.dynamic_started, a.dynamic_survey_sha256,
                                          a.dynamic_completion_sha256, a.dynamic_started_sha256)
            if support.snapshot(a.stage) != expected_stage:
                raise ValueError('stage source changed')
            if support.snapshot(a.adapter) != adapter_snapshot:
                raise ValueError('adapter changed')
            if ledger_check() != owners or build.runtime_identity(runtime) != before:
                raise ValueError('frozen state differs')
            check()
            base.write_json(a.output / 'COMPLETED.json',
                            {'descriptors_sha256': a.descriptors_sha256,
                             'consumer_plan_sha256': a.consumer_plan_sha256,
                             'consumer_sha256': a.consumer_sha256,
                             'matrix_sha256': digest(a.result / 'MATRIX-CHECKS.json'),
                             'identities_sha256': digest(a.result / 'IDENTITIES.json'),
                             'before_graph_sha256': digest(a.output / 'before.json'),
                             'after_graph_sha256': digest(a.output / 'after.json'),
                             'scope': 'source-bound owned full-profile consumer'})
        finally:
            os.close(fd)
    except BaseException as exc:
        base.write_json(a.output / 'FAILED.json', {'error': repr(exc)})
        raise


if __name__ == '__main__':
    main()
