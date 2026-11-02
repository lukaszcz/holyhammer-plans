#!/usr/bin/env python3
"""Approved45GiB complete-root qualification, zero final native launches."""
import copy
import gc
import json
from pathlib import Path
import re
import shutil
import stat
import sys

HERE = Path(__file__).resolve().parent
AGENT = HERE.parents[3]
BASE = HERE.parent/'storage-v2'
sys.path.insert(0, str(BASE/'driver'))
import controller as c
import retained
import resources
import ram_materialize
import native_root

OLD = AGENT/c.load(BASE/'replacement-freeze.json')['epoch']
EPOCH = Path('/dev/shm/.agent-files/task24-certification-ram-v11')
QUAL = Path('/dev/shm/.agent-files/task24-qualification-ram-v11')
STAGING = Path('/dev/shm/.agent-files/task24-ram-donors-v11')
POLICY = dict(io_avg10_max='1.0', cpu_avg10_max='10.0',
              io_metric='effective-cgroup-some-avg10',
              admission_free_bytes=8*resources.GIB,
              consecutive_observations=2, poll_seconds=5, max_wait_seconds=300)
TRACE = ('-f', '-qq', '-ttt', '-T', '-yy', '-s', '192', '-e',
         'trace=%file,%desc,%network,%process,mmap,mprotect,mount,umount2,'
         'unshare,setns,pivot_root,chroot')


def main():
    c.require(not any(p.exists() for p in (EPOCH, QUAL, STAGING)),
              'exclusive prospective roots required')
    old = c.verify_frozen(OLD)
    c.require(c.load(OLD/'complete.json')['status'] == 'INVALID',
              'old epoch not preserved INVALID')
    observation = resources.check(resources.observe(Path('/dev/shm')))
    identity = resources.identity(observation)
    previous_identity = c.load(OLD/'controls/resource-identity.json')
    c.require(identity['memory_max'] == 45*resources.GIB and
              identity == dict(previous_identity, memory_max=45*resources.GIB),
              'only approved32->45GiB resource amendment allowed')
    cost = c.load(BASE/'cost.json')
    c.require(observation['free_disk_bytes'] >=
              cost['required_free_bytes']+8*resources.GIB,
              'insufficient tmpfs preparation/qualification capacity')
    c.require(any(x.split()[1:3] == ['/dev/shm', 'tmpfs'] for x in
                  Path('/proc/mounts').read_text().splitlines()), 'not tmpfs')
    config = c.load(OLD/'config.json')
    config['policy']['hard_budget_seconds'] = 86400
    STAGING.mkdir(parents=True)
    material = ram_materialize.materialize(OLD, STAGING, config['files'])
    text = (OLD/'drivers/run.sh').read_text()
    r = re.search(r'^R=(.+)$', text, re.M).group(1)
    q = re.search(r'^Q=(.+)$', text, re.M).group(1)
    legacy_alias = str(Path(r).parent/'benchmark-006/payload/theories')
    alias_audit = c.load(HERE.parent/'ram-v7/theory-alias-audit.json')
    original_theories = {n[len('payload/theories/'):]: digest
                        for n, digest in old['files'].items()
                        if n.startswith('payload/theories/')}
    c.require(alias_audit['status'] == 'PASS' and
              alias_audit['proposed_alias'] == legacy_alias and
              {x['path']: x['pinned_sha256'] for x in alias_audit['rows']} ==
              original_theories and all(x['equal'] for x in alias_audit['rows']),
              'legacy alias must expose all and only original pinned bytes')
    alias = dict(target=legacy_alias, source='payload/theories',
                 original_files=len(original_theories),
                 original_file_map_sha256=c.digest(c.encode(original_theories)),
                 audit_sha256=c.sha(HERE.parent/'ram-v7/theory-alias-audit.json'),
                 new_theory_bytes=False, historical_live_path_pinned=False)
    c.put(HERE/'legacy-theory-alias.json', alias)
    mounts = [str(EPOCH), str(QUAL), r+'/work/candidate', r+'/runtime',
              r+'/work/reference-graph', q+'/theories', legacy_alias]
    layout = native_root.capture(STAGING, config['files'],
                                 c.load(OLD/'controls/external.json'), mounts)

    def asset(name, data):
        ram_materialize.replace_asset(STAGING, config['files'], name, data)

    asset('controls/native-root-layout.json', c.encode(layout))
    asset('controls/legacy-theory-alias.json', c.encode(alias))
    asset('controls/resource-identity.json', c.encode(identity))
    asset('controls/admission-policy.json', c.encode(POLICY))
    for name in ('admission.py', 'run.py', 'resume.py', 'native_root.py'):
        asset('controls/retest-'+name, (HERE/name).read_bytes())
    asset('controls/retest-protocol.md', (HERE/'PROTOCOL.md').read_bytes())
    controls = ['controls/admission-policy.json',
                'controls/retest-admission.py', 'controls/retest-run.py',
                'controls/retest-resume.py', 'controls/retest-native_root.py',
                'controls/retest-protocol.md', 'controls/native-root-layout.json',
                'controls/legacy-theory-alias.json']
    native_files = sorted(layout['files'])
    for launch in config['launch'].values():
        launch['identity_files']['controls'] += controls
        launch['identity_files']['runtime'] += native_files

    def commands(target, traced):
        config['manifest']['epoch'] = target.name
        asset('drivers/run.sh', native_root.launcher(text, OLD, target,
              legacy_theory_alias=legacy_alias).encode())
        for role in ('candidate', 'reference'):
            asset('drivers/.hol/objs/'+role+'.uo',
                  (str(target/'drivers'/(role+'.sml'))+'\n').encode())
        # Always derive paths from original commands, never previous expansion.
        for name, launch in config['launch'].items():
            for key in ('command', 'validator'):
                original = old['launch'][name][key]
                spec = {k: copy.deepcopy(original[k])
                        for k in ('argv', 'cwd', 'env')}
                spec['argv'] = [s.replace(str(OLD), str(target))
                                for s in spec['argv']]
                spec['cwd'] = spec['cwd'].replace(str(OLD), str(target))
                spec['env'] = {k: v.replace(str(OLD), str(target)).replace(
                    OLD.name, target.name) for k, v in spec['env'].items()}
                if key == 'command' and traced:
                    spec['argv'] = ['/usr/bin/strace', *TRACE, '-o',
                        str(target/'traces'/(name+'.trace')), '--', *spec['argv']]
                launch[key] = spec

    def prepare(target, traced):
        commands(target, traced)
        cfg = STAGING/'config.json'
        c.put(cfg, config, replace=cfg.exists())
        receipt = STAGING/'preflight.json'
        c.put(receipt, dict(config_sha256=c.sha(cfg),
            files={n: x['sha256'] for n, x in config['files'].items()}),
            replace=receipt.exists())
        frozen = c.prepare(cfg, target)
        native_root.install(target, layout)
        native_root.verify(target, layout)
        return frozen

    final = prepare(EPOCH, False)
    exceptions = {'config.json', 'checker-manifest.json', 'drivers/run.sh',
                  'drivers/.hol/objs/candidate.uo',
                  'drivers/.hol/objs/reference.uo',
                  'controls/resource-identity.json'}
    for name, expected in old['files'].items():
        if name not in exceptions:
            c.require(final['files'][name] == expected,
                      'original consumed byte identity changed: '+name)
    descriptors = lambda slots: [{k: v for k, v in s.items()
                                  if k != 'identities'} for s in slots]
    c.require(descriptors(final['manifest']['slots']) ==
              descriptors(old['manifest']['slots']), 'schedule drift')
    for key in ('candidate_revision', 'reference_revision', 'workload', 'goals',
                'resources', 'schema_version'):
        c.require(final['manifest'][key] == old['manifest'][key],
                  'product/numerical manifest drift')
    qual = prepare(QUAL, True)
    (QUAL/'traces').mkdir()
    chosen, seen = [], set()
    for slot in qual['manifest']['slots']:
        arm = (slot['role'], slot['method'], slot['state'])
        if arm not in seen:
            seen.add(arm)
            chosen.append(slot['slot_id'])
    c.require(len(chosen) == 15, 'expected14 physical arms+reference')
    c.put(HERE/'qualification-plan.json', dict(schema='task24-ram-v8-qual-v1',
        epoch=str(QUAL), final_epoch=str(EPOCH), slots=chosen,
        manifest_sha256=c.sha(QUAL/'manifest.json'), hard_seconds=14400,
        native_timeout_seconds=600, validator_timeout_seconds=600,
        timing_credit=0, trace_options=list(TRACE),
        strace_sha256=c.sha(Path('/usr/bin/strace')),
        native_root_layout_sha256=c.sha(EPOCH/'controls/native-root-layout.json'),
        reason='Fixed allphysicalarms+reference semantic/consumed-FS closure; '
               'no final timing sample or performance-selected trace'))
    c.put(HERE/'native-root-layout.json', layout)
    c.put(HERE/'resource-amendment.json', dict(previous=previous_identity,
        approved_actual=identity, only_memory_cap_changed=True,
        native_heaps_gc_timeouts_and_rss_limits_unchanged=True))
    del old, config, final, qual
    gc.collect()
    for target in (EPOCH, QUAL):
        frozen = c.load(target/'manifest.json')
        metadata = [target/n for n in frozen['files'] if n.endswith('.json')
                    and n.split('/')[0] in {'oracles', 'qualification'}]
        del frozen
        gc.collect()
        for path in metadata+[target/'manifest.json', target/'config.json']:
            retained.archive(path)
    shutil.rmtree(STAGING)
    del metadata
    gc.collect()
    for target in (EPOCH, QUAL):
        c.verify_frozen(target)
        native_root.verify(target, layout)
    actual = {}
    for target in (EPOCH, QUAL):
        for path in [target, *target.rglob('*')]:
            info = path.lstat()
            c.require(info.st_dev == EPOCH.stat().st_dev, 'non-RAM inode')
            actual[(info.st_dev, info.st_ino)] = info.st_blocks*512
    material.update(actual_unique_allocated_bytes=sum(actual.values()),
        includes_qualification_epoch=True, native_root_files=len(layout['files']),
        native_root_links=len(layout['links']), native_root_dirs=len(layout['dirs']),
        memory_budget_bytes=sum(actual.values())+cost['retained_budget_bytes']+
                            16*resources.GIB)
    c.require(material['memory_budget_bytes'] <= 45*resources.GIB,
              'RAM image+retention/reserves exceeds approved scope')
    c.put(HERE/'materialization.json', material)
    previous = c.load(BASE/'replacement-freeze.json')
    freeze = dict(schema='task24-ram-v8', epoch=str(EPOCH),
        manifest_sha256=c.sha(EPOCH/'manifest.json'),
        source=previous['source'], reference=previous['reference'],
        original_compact_sha256=previous['original_compact_sha256'],
        required_free_bytes=cost['required_free_bytes'],
        numerical_checker_sha256=c.sha(BASE/'driver/checker.py'),
        predecessor=str(OLD.relative_to(AGENT)), old_observation_credit=0,
        physical_processes=360, reference_processes=24,
        exact_before_mid_after_schedule=True, policy=POLICY,
        hard_epoch_seconds=86400, qualification_required=True,
        reason='Approved fullRAMnativefilesystem+45GiBprofile qualification. '
               'V7 terminal import failure retained; V8 adds one missing legacy '
               'lookup alias onto original pinned theory bytes only. All setup '
               'remains inside original parent clocks for BOTH roles. No new '
               'theory bytes, source/gate/deadline change or old timing credit.')
    c.put(HERE/'freeze.json', freeze)
    c.put(HERE/'freeze-seal.json', dict(sha256=c.sha(HERE/'freeze.json')))
    print(json.dumps(freeze, sort_keys=True))


if __name__ == '__main__':
    main()
