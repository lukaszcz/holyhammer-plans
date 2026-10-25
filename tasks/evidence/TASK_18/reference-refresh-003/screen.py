#!/usr/bin/env python3
"""Read-only preflight and config materializer. Never launches HOL or a build.

materialize --runtime E --runtime-seal S --qualification Q --fixture F
            --qualification-seal QS --out MATERIALS --epoch BENCHMARK
verify --materials MATERIALS

MATERIALS/config.json is controller.prepare's exact API. It is published LAST,
after a complete semantic receipt and runtime seal pass readback. BENCHMARK
must not exist; this command does not prepare or run it. Paths cannot relocate.
All writes are exclusive, under .agent-files. Failed staging is never reused.
"""
import argparse
import hashlib
import json
import os
import re
from pathlib import Path
import shlex
import shutil
import struct
import subprocess
import sys
import sysconfig

import checker
import controller as c
import semantics as s
import validator as v

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[4]
def revision(runtime):
    """A full commit owned by the qualified runtime, never receiving HEAD."""
    value = c.load(runtime / 'preparation.json')['candidate_commit']
    require(isinstance(value, str) and re.fullmatch(r'[0-9a-f]{40}', value),
            'full sealed candidate revision required')
    return value
GIB = 1024 ** 3
RESOURCES = dict(minheap_mib=4096, maxheap_mib=4096, gcthreads=1,
                 trial_timeout_seconds=600)
POLICY = dict(min_free_disk_bytes=8 * GIB,
              min_available_memory_bytes=8 * GIB, max_rss_kib=8 * 1024 ** 2,
              hard_budget_seconds=4200)
require = c.require


def under_agent(path):
    path = Path(path).resolve()
    require('.agent-files' in path.parts,
            'retention must be under .agent-files')
    return path


def inventory_seal(runtime, seal_path):
    seal = c.load(seal_path)
    require(seal.get('qualified') is True and
            seal.get('timed_matrix_launched') is False,
            'runtime must be qualified without matrix launches')
    require(isinstance(seal.get('files'), dict) and seal['files'],
            'runtime inventory absent')
    for name, identity in seal['files'].items():
        path = c.inside(runtime, name)
        if isinstance(identity, str):
            good = c.sha(path) == identity
        elif 'link' in identity:
            good = (path.is_symlink() and
                    str(path.readlink()) == identity['link'])
        else:
            good = c.sha(path) == identity['sha256']
        require(good, 'runtime seal drift: ' + name)
    require('preparation.json' in seal['files'], 'preparation not sealed')
    prep = c.load(runtime / 'preparation.json')
    candidate_revision = revision(runtime)
    require(prep['candidate_commit'] == candidate_revision and
            prep['inverse_checked'] is True, 'candidate source seal')
    # Bind the public namespace-fix source independently of the donor label.
    # The runtime qualification owns inverse-clock and code-only heap checks.
    original = runtime / 'runtime/hhDeltaContext.original.sml'
    source = c.load(runtime / 'candidate-source.json')
    require(source['commit'] == candidate_revision and
            c.sha(original) == source['files'][
                'src/holyhammer/hhDeltaContext.sml']['sha256'],
            'wrong candidate source revision')
    require('candidate-source.json' in seal['files'],
            'audited git source manifest must be sealed')
    require('runtime/hhDeltaContext.original.sml' in seal['files'] and
            'runtime/candidate-clock.state' in seal['files'],
            'runtime source/heap not sealed')
    for name in ('runtime/closure.json', 'qualification/complete.json'):
        require(name in seal['files'], 'runtime closure receipt not sealed')
    return seal


def qualification_seal(runtime, seal_path, qualification, fixture_path):
    """Bind the checker actually used to qualify, not its older staging copy.

    The preparation stays immutable. The later seal retains and attests the
    corrected checker that produced fixture.checker_sha256 independently.
    """
    seal = c.load(seal_path)
    require(seal['schema'] == 'TASK18-fixed-qualification-v1' and
            seal['candidate_commit'] == revision(runtime) and
            seal['native_qualified'] is True and seal['comparisons'] == 128 and
            seal['public_processes'] == 16 and
            seal['timed_matrix_launched'] is False, 'qualification seal')
    require(fixture_path == runtime / 'qualified-fixture.json' and
            c.sha(fixture_path) == seal['fixture_sha256'] and
            seal['files']['qualified-fixture.json']['sha256'] ==
            seal['fixture_sha256'], 'sealed fixture identity')
    require(seal['external_evidence'][str(qualification / 'manifest.json')] ==
            c.sha(qualification / 'manifest.json'), 'sealed preparation')
    current = c.sha(HERE / 'semantics.py')
    require(seal['external_evidence'][str(HERE / 'semantics.py')] == current
            and seal['files']['retained-sources-v2/semantics.py']['sha256'] ==
            current, 'qualified semantic source not frozen')
    for name, identity in seal['files'].items():
        path = c.inside(runtime, name)
        good = (path.is_symlink() and str(path.readlink()) == identity['link']
                if 'link' in identity else c.sha(path) == identity['sha256'])
        require(good, 'qualification seal drift: ' + name)
    for path, identity in seal['external_evidence'].items():
        source = Path(path)
        if (source == HERE / 'candidate.sml.in' and
                c.sha(source) != identity):
            name = 'retained-sources-v2/candidate.sml.in'
            original = runtime / name
            require(seal['files'][name]['sha256'] == identity and
                    c.sha(original) == identity,
                    'original candidate template not frozen')
            text = original.read_text()
            for old, new in (
                ('Int.toString captures_preimport',
                 'IntInf.toString captures_preimport'),
                ('Int.toString (hhNBData.capture_count ())',
                 'IntInf.toString (hhNBData.capture_count ())')):
                require(text.count(old) == 1, 'counter format substitution')
                text = text.replace(old, new)
            current = source.read_text()
            require(c.sha(source) ==
                '21af38d2abd713616f5627b1462dd060af9633da353e31bdbf5b4d8d1ba0c662',
                'unqualified candidate driver formatting revision')
            begin = current.index('(* Bound escaping allocation')
            end = current.index('val _ = if learned then let', begin)
            current = current[:begin] + current[end:]
            current = current.replace('  in emit_snapshot current end',
                '  in emit (common "learned-state" @\n'
                '       [("snapshot",quote (snapshot current))]) end')
            require(current == text,
                    'candidate change exceeds counter/JSON formatting fix')
            source = original
        if source == HERE / 'controller.py':
            # The semantic seal predates controller-only integration fixes.
            # Verify its ORIGINAL controller bytes, not a false requirement
            # that the later launch controller equal the qualification tool.
            name = 'retained-sources-v2/controller.py'
            require(seal['files'][name]['sha256'] == identity,
                    'qualification controller source not frozen')
            source = runtime / name
        require(c.sha(source) == identity,
                'qualification evidence drift: ' + path)
    return seal


def semantic_receipt(qualification, fixture_path, runtime):
    fixture = c.load(fixture_path)
    prepared = s.verify_preparation(qualification)
    static = c.load(qualification / 'static.json')
    v.qualified(fixture, static['goals'])
    manifest_sha = c.sha(qualification / 'manifest.json')
    require(fixture['checker_sha256'] == c.sha(HERE / 'semantics.py') and
            fixture['preparation_sha256'] == manifest_sha and
            fixture['receipt_controls'] == prepared['native'],
            'semantic implementation/preparation identity')
    controls = fixture['receipt_controls']
    require(Path(controls['epoch']).resolve() == runtime,
            'fixture qualifies a different runtime')
    for name, identity in fixture['evidence'].items():
        require(c.sha(Path(name)) == identity,
                'qualified native evidence drift')
    oracle, candidate = Path(controls['oracle']), Path(controls['candidate'])
    # Independent read-only revalidation: no native selectors are replayed.
    s.check_native_receipts(qualification, oracle, candidate, runtime)
    rankings = s.check_oracle(qualification, oracle)
    verdict = s.check_candidate(qualification, oracle, candidate,
                                oracle_rankings=rankings)
    require(all(fixture.get(k) == value for k, value in verdict.items()),
            'qualified receipt verdict drift')
    require(fixture['rankings'] == rankings,
            'qualified rankings drift')
    require(fixture['snapshots'] == {state: s.snapshot_projection(projection)
            for state, projection in static['states'].items()},
            'qualified state projection drift')
    needed = {str((oracle / 'corpus.jsonl').resolve()),
              str((oracle / 'oracle.jsonl').resolve()),
              str((candidate / 'corpus.jsonl').resolve())}
    needed.update(str((candidate / (state + '-' + method + '.jsonl')).resolve())
                  for state in s.STATES for method in s.METHODS)
    require(needed <= set(fixture['evidence']), 'semantic evidence inventory')
    return fixture, prepared, static


def elf_dependencies(path):
    """Read system wrapper ELF64 metadata without launching ldd or a program."""
    data = Path(path).read_bytes()
    require(data[:6] == b'\x7fELF\x02\x01', 'expected little-endian ELF64')
    offset = struct.unpack_from('<Q', data, 32)[0]
    size, count = struct.unpack_from('<HH', data, 54)
    headers = [struct.unpack_from('<IIQQQQQQ', data, offset + i * size)
               for i in range(count)]
    interpreter, needed, strings = [], [], None
    for kind, _, pos, _, _, length, _, _ in headers:
        if kind == 3:  # PT_INTERP
            interpreter.append(data[pos:pos + length].rstrip(b'\0').decode())
        if kind == 2:  # PT_DYNAMIC
            for entry in range(pos, pos + length, 16):
                tag, value = struct.unpack_from('<qQ', data, entry)
                if tag == 0:
                    break
                if tag == 1:
                    needed.append(value)
                elif tag == 5:
                    strings = value
                require(tag not in (15, 29), 'wrapper RPATH/RUNPATH unsupported')
    if needed:
        table = next(pos + strings - address
                     for kind, _, pos, address, _, length, _, _ in headers
                     if kind == 1 and address <= strings < address + length)
        needed = [data[table + n:data.index(b'\0', table + n)].decode()
                  for n in needed]
    return interpreter, needed


def wrapper_libraries():
    multiarch = sysconfig.get_config_var('MULTIARCH')
    require(multiarch and '/' not in multiarch, 'missing host ELF architecture')
    directories = [Path('/lib') / multiarch, Path('/usr/lib') / multiarch,
                   Path('/lib'), Path('/usr/lib'), Path('/usr/local/lib')]
    pending = [Path('/bin/bash'), Path('/usr/bin/bwrap'), Path('/usr/bin/mkdir')]
    paths = set()
    while pending:
        path = pending.pop()
        if str(path) in paths:
            continue
        require(path.is_file(), 'missing wrapper ELF: ' + str(path))
        paths.update((str(path), str(path.resolve())))
        interpreters, needed = elf_dependencies(path)
        pending.extend(Path(name) for name in interpreters)
        for name in needed:
            require('/' not in name, 'non-system wrapper dependency')
            library = next((d / name for d in directories
                            if (d / name).is_file()), None)
            require(library is not None, 'missing wrapper library: ' + name)
            pending.append(library)
    return paths


def external_runtime(runtime):
    closure = c.load(runtime / 'runtime/closure.json')
    paths = {str(Path(sys.executable).resolve()), '/bin/bash', '/usr/bin/bwrap',
             '/usr/bin/mkdir'}
    paths.update(closure['elf_libraries'])
    paths.update(item['resolved'] for item in closure['elf_libraries'].values())
    # /proc is a read-only view of the interpreter's already loaded ELF
    # closure, including extension dependencies (crypto/zlib/bz2/lzma/etc.).
    for line in Path('/proc/self/maps').read_text().splitlines():
        parts = line.split(maxsplit=5)
        if len(parts) == 6 and parts[5].startswith('/'):
            path = Path(parts[5])
            if path.is_file():
                paths.add(str(path))
    # Freeze the independent Python implementation's interpreter/stdlib too.
    stdlib = Path(sysconfig.get_path('stdlib'))
    for directory, children, names in os.walk(stdlib):
        children[:] = [n for n in children if n not in
                       {'site-packages', 'dist-packages', '__pycache__'}]
        for name in names:
            path = Path(directory) / name
            if path.is_file() and path.suffix in ('.py', '.so'):
                paths.add(str(path))
    lib = Path(sysconfig.get_config_var('LIBDIR')) / sysconfig.get_config_var(
        'LDLIBRARY')
    if lib.is_file():
        paths.add(str(lib))
    # Include actual host-architecture wrapper dependencies transitively.
    # bwrap also consumes libselinux/pcre2 on this host, not only libcap.
    paths.update(wrapper_libraries())
    return {name: c.sha(name) for name in sorted(paths)}


def materialize(runtime, seal_path, qualification, fixture_path, out, epoch,
                qualification_seal_path, reuse_assets=None,
                candidate_revision=None):
    for path in (runtime, seal_path, qualification, fixture_path, out, epoch,
                 qualification_seal_path):
        under_agent(path)
    require(not out.exists() and not epoch.exists(),
            'materials/benchmark epoch must be new')
    require(out != epoch and not out.is_relative_to(epoch) and
            not epoch.is_relative_to(out), 'overlapping material/epoch roots')
    # All qualification checks precede the FIRST output creation.
    audited = revision(runtime)
    require(candidate_revision is None or candidate_revision == audited,
            'explicit audited revision disagrees with sealed runtime')
    seal = inventory_seal(runtime, seal_path)
    qualification_seal(runtime, qualification_seal_path, qualification,
                       fixture_path)
    c.preflight(out.parent, POLICY)
    external = external_runtime(runtime)
    fixture, prepared, static = semantic_receipt(qualification, fixture_path,
                                                runtime)
    source_inputs = Path(prepared['source']) / 'inputs'
    s.static_audit(source_inputs)
    reuse = None
    if reuse_assets is not None:
        reuse_assets = under_agent(reuse_assets)
        reuse = c.load(reuse_assets / 'preflight.json')
        require(c.sha(reuse_assets / 'config.json') ==
                reuse['config_sha256'], 'reuse material config drift')
    out.mkdir(parents=True, exist_ok=False)
    files = {}

    def asset(name, source=None, data=None):
        require(name not in files, 'duplicate material target')
        target = c.inside(out, name)
        target.parent.mkdir(parents=True, exist_ok=True)
        if source is None:
            with target.open('xb') as stream:
                stream.write(data)
        else:
            identity = c.sha(source)
            donor = None
            if reuse is not None and reuse['files'].get(name) == identity:
                donor = c.inside(reuse_assets, name)
                if donor.stat().st_mode != Path(source).stat().st_mode:
                    donor = None
            c.retain_asset(source, target, identity, donor)
        files[name] = dict(source=str(target), sha256=c.sha(target))
        return name

    def tree(prefix, source, sealed_prefix=None):
        names = []
        for path in sorted(source.rglob('*')):
            if not path.is_file():
                require(not path.is_symlink(), 'dangling/directory symlink')
                continue
            suffix = str(path.relative_to(source))
            if sealed_prefix is not None:
                require(sealed_prefix + '/' + suffix in seal['files'],
                        'unsealed runtime material: ' + suffix)
            names.append(asset(prefix + '/' + suffix, source=path))
        require(names, 'empty payload tree: ' + prefix)
        return names

    payload = {}
    for role, directory in [('candidate', 'work/candidate'),
                            ('ordinary', 'work/ordinary'),
                            ('reference-graph', 'work/reference-graph'),
                            ('runtime', 'runtime')]:
        payload[role] = tree('payload/' + role, runtime / directory, directory)
    payload['theories'] = tree('payload/theories', qualification / 'theories')
    fixed_inputs = [asset('inputs/' + name, source=source_inputs / name)
                    for name in s.HASHES]
    fixture_name = asset('qualification/fixture.json', source=fixture_path)
    evidence = [fixture_name,
        asset('qualification/manifest.json',
              source=qualification / 'manifest.json'),
        asset('qualification/runtime-seal.json', source=seal_path),
        asset('qualification/qualification-seal.json',
              source=qualification_seal_path),
        asset('qualification/semantics.qualified.py',
              source=HERE / 'semantics.py'),
        asset('qualification/controller.qualified.py',
              source=runtime / 'retained-sources-v2/controller.py'),
        asset('qualification/static.json',
              source=qualification / 'static.json')]
    original_template = runtime / 'retained-sources-v2/candidate.sml.in'
    if original_template.is_file():
        evidence.append(asset('qualification/candidate.original.sml.in',
                              source=original_template))
    for name in prepared['files']:
        if not name.startswith('theories/'):
            evidence.append(asset('qualification/prepared/' + name,
                                  source=qualification / name))
    controls = fixture['receipt_controls']
    reused = controls.get('oracle_reuse')
    if reused is not None:
        reuse_manifest = Path(reused['preparation']) / 'manifest.json'
        evidence.append(asset('qualification/oracle-reuse-manifest.json',
                              source=reuse_manifest))
    for arm, label in controls['labels'].items():
        receipt_runtime = runtime
        if arm == 'oracle' and reused is not None:
            # The n010 oracle label was never launched: qualification reused
            # the ORIGINAL successful n007 process, including its receipts.
            receipt_runtime = Path(reused['runtime'])
            label = c.load(reuse_manifest)['native']['labels']['oracle']
        receipt = receipt_runtime / 'qualification' / label
        for name in ('started.json', 'exit.json', 'output.log', 'time'):
            evidence.append(asset('qualification/receipts/' + arm + '/' + name,
                                  source=receipt / name))
    qualified_corpus = None
    for i, (path, identity) in enumerate(sorted(fixture['evidence'].items())):
        name = asset('qualification/native/%03d-%s' % (i, Path(path).name),
                     source=Path(path))
        require(files[name]['sha256'] == identity,
                'evidence changed while copying')
        evidence.append(name)
        if Path(path) == (Path(fixture['receipt_controls']['oracle']) /
                          'corpus.jsonl'):
            qualified_corpus = name
    require(qualified_corpus is not None, 'missing qualified reference corpus')
    # Preserve the exact qualified relocated-theory source, not a fresh graph.
    paths = asset('inputs/paths.txt', data=(str(epoch / 'payload/theories') +
                                           '\n').encode())
    reference_manifest = Path(prepared['source']) / 'manifest.json'
    reference_meta = c.load(reference_manifest)
    helper = Path(prepared['source']) / 'drivers/reference/Reference.sml'
    require(c.sha(helper) == reference_meta['retained'][
        'drivers/reference/Reference.sml'], 'pinned reference helper drift')
    evidence.extend([
        asset('qualification/reference-manifest.json', source=reference_manifest),
        asset('qualification/Reference.original.sml', source=helper)])
    original_adapter = helper.read_text()
    utilities = original_adapter.split('fun process_io ()')[0]
    exporter = 'fun dump path goals' + original_adapter.split(
        'fun dump path goals', 1)[1].split('fun run () = let', 1)[0]
    helper_text = utilities + exporter + 'end\n'
    require(helper_text.count('print ("HHREF "') == 1,
            'reference emitter substitution not unique')
    helper_text = helper_text.replace('print ("HHREF "', 'print ("REFRESH "')
    reference = (HERE / 'reference.sml.in').read_text()
    require(reference.count('@REFERENCE_STRUCTURE@') == 1,
            'reference placeholder')
    drivers = [asset('drivers/candidate.sml', source=HERE / 'candidate.sml.in'),
        asset('drivers/reference.sml', data=reference.replace(
            '@REFERENCE_STRUCTURE@', helper_text).encode())]
    for name in ('candidate', 'reference'):
        drivers.append(asset('drivers/.hol/objs/' + name + '.ui', data=b''))
        drivers.append(asset('drivers/.hol/objs/' + name + '.uo',
                             data=(str(epoch / 'drivers' / (name + '.sml')) +
                                   '\n').encode()))
    prep = c.load(runtime / 'preparation.json')
    wrapper = (HERE / 'screen.sh.in').read_text()
    for key, value in dict(EPOCH=shlex.quote(str(epoch)),
            RUNTIME=shlex.quote(str(runtime)),
            QUALIFICATION=shlex.quote(str(qualification)),
            ALIASES=' '.join(shlex.quote(a) for a in prep['aliases'])).items():
        wrapper = wrapper.replace('@' + key + '@', value)
    wrapper_name = asset('drivers/run.sh', data=wrapper.encode())
    external_name = asset('controls/external.json', data=c.encode(external))
    screen_controls = asset('controls/screen.json', data=c.encode(dict(
        schema='TASK18-screen-v1', candidate_revision=audited,
        runtime=str(runtime), runtime_seal_sha256=c.sha(seal_path),
        qualification=str(qualification), fixture_sha256=c.sha(fixture_path),
        qualification_seal_sha256=c.sha(qualification_seal_path),
        checker_sha256=fixture['checker_sha256'],
        qualified_corpus=qualified_corpus, resources=RESOURCES, policy=POLICY,
        sharing=False, physical_slots=57, default_bool_namespace_aliases=196)))
    # Freeze host programs/libraries as retained bytes AND original-path hashes;
    # controller.verify_frozen checks the actual originals on every restart.
    host = [asset('host/%04d-%s' % (i, Path(path).name), source=Path(path))
            for i, path in enumerate(external)]
    sources = {role: [name for name in names if
                      Path(name).suffix in ('.sml', '.sig')]
               for role, names in payload.items()}
    # Tools are added by controller.prepare, so identity closures use material
    # copies here; controller independently seals tools/ for instrumentation.
    tool_sources = [asset('implementation/' + name, source=HERE / name)
                    for name in c.TOOLS]
    common_source = drivers + tool_sources
    kernel = [name for name in payload['candidate'] if
              name.endswith(('/bin/hol.state', '/bin/hol.state0')) or
              '/src/0/' in name or '/src/1/' in name]
    require(kernel, 'kernel closure empty')
    rankings = v.qualified(fixture, static['goals'])
    oracles, controls = {}, {}
    for d in checker.schedule():
        role, method, state = d['role'], c.METHOD[d['method']], d['state']
        arm = role + '-' + method + '-' + state
        if arm in oracles:
            continue
        learned = role == 'candidate' and method in ('nb', 'mesh')
        oracles[arm] = asset('oracles/' + arm + '.json', data=c.encode(dict(
            rankings={g: rankings[state, method, g] for g in static['goals']},
            learned_snapshot=fixture['snapshots'][state] if learned else None,
            nb_captures=1 if learned else 0,
            independent_evidence={name: files[name]['sha256']
                                  for name in evidence})))
        controls[arm] = asset('controls/' + arm + '.json', data=c.encode(dict(
            role=role, method=method, state=state, n=128,
            checkpoint='inputs/' + state + '.delta', default_open='boolTheory',
            restore='file' if learned else 'none' if role == 'reference'
            else 'skipped')))
    launches = {}
    for i, d in enumerate(checker.schedule()):
        name = 'slot-%02d' % i
        role, method, state = d['role'], c.METHOD[d['method']], d['state']
        arm = role + '-' + method + '-' + state
        outputs = (['work/' + name + '/corpus.jsonl']
                   if role == 'reference' else [])
        env = dict(PATH='/usr/bin:/bin', LANG='C.UTF-8',
            PYTHONDONTWRITEBYTECODE='1',
            HHREF_CHECKPOINT='{root}/inputs/' + state + '.delta',
            HHREF_PATHS='{root}/' + paths,
            HHREF_THEORIES='{root}/inputs/theories.txt',
            HHREF_GOALS='{root}/inputs/goals.tsv',
            HHREF_MODULE_PATH=str(runtime / 'work/reference-graph'),
            HHREF_AUDIT='{root}/work/' + name + '/corpus.jsonl')
        launches[name] = dict(
            command=dict(argv=['/bin/bash', '{root}/' + wrapper_name, role],
                         cwd='{root}', env=env),
            validator=dict(argv=[str(Path(sys.executable).resolve()),
                                '-E', '-s', '-B',
                                '{root}/implementation/validator.py', '{root}'],
                           cwd='{root}', env=dict(PATH='/usr/bin:/bin',
                                LANG='C.UTF-8', PYTHONDONTWRITEBYTECODE='1')),
            oracle=oracles[arm], outputs=outputs,
            identity_files=dict(source=common_source + sources[
                'candidate' if role == 'candidate' else 'reference-graph'],
                runtime=host + payload['candidate'] + payload['runtime'] if
                    role == 'candidate' else host + payload['candidate'] +
                    payload['reference-graph'],
                kernel=kernel, inputs=fixed_inputs + [paths] +
                    payload['theories'] + payload['ordinary'],
                checkpoint=['inputs/' + state + '.delta'],
                controls=[screen_controls, external_name, controls[arm],
                          wrapper_name]))
    manifest = dict(schema_version=checker.SCHEMA, epoch=epoch.name,
        goals=static['goals'], reference_revision=checker.REFERENCE_REVISION,
        candidate_revision=audited, workload=checker.WORKLOAD,
        resources=RESOURCES)
    config = dict(manifest=manifest, files=files, policy=POLICY,
                  launch=launches)
    # Final source/dependency recheck catches a concurrent qualification writer.
    require(c.sha(fixture_path) == files[fixture_name]['sha256'],
            'fixture moved')
    inventory_seal(runtime, seal_path)
    require(c.sha(qualification_seal_path) == files[
        'qualification/qualification-seal.json']['sha256'],
        'qualification seal moved')
    qualification_seal(runtime, qualification_seal_path, qualification,
                       fixture_path)
    s.verify_preparation(qualification)
    receipt_controls = fixture['receipt_controls']
    s.check_native_receipts(qualification, Path(receipt_controls['oracle']),
                            Path(receipt_controls['candidate']), runtime)
    require(c.sha(HERE / 'semantics.py') == fixture['checker_sha256'],
            'semantics implementation moved')
    for name in c.TOOLS:
        require(c.sha(HERE / name) ==
                files['implementation/' + name]['sha256'],
                'implementation changed while copying: ' + name)
    c.put(out / 'config.json', config)
    c.put(out / 'preflight.json', dict(schema='TASK18-launch-preflight-v1',
        native_launched=False, semantics_valid=True, runtime_qualified=True,
        config_sha256=c.sha(out / 'config.json'), epoch=str(epoch),
        files={name: item['sha256'] for name, item in files.items()},
        runtime_seal_sha256=c.sha(seal_path),
        qualification_seal_sha256=c.sha(qualification_seal_path),
        checker_sha256=fixture['checker_sha256'],
        fixture_sha256=c.sha(fixture_path),
        commands=dict(prepare=[sys.executable, '-B',
                               str(HERE / 'controller.py'),
                               'prepare', str(out / 'config.json'), str(epoch)],
                      run=[sys.executable, '-B', str(HERE / 'controller.py'),
                           'run', str(epoch)])))
    return dict(materials=str(out), config=str(out / 'config.json'),
                physical_slots=57, native_launched=False)


def verify(out):
    receipt = c.load(out / 'preflight.json')
    require(receipt['schema'] == 'TASK18-launch-preflight-v1' and
            c.sha(out / 'config.json') == receipt['config_sha256'],
            'config seal')
    for name, identity in receipt['files'].items():
        require(c.sha(c.inside(out, name)) == identity,
                'material drift: ' + name)
    config = c.load(out / 'config.json')
    require(set(config['launch']) == {'slot-%02d' % i for i in range(57)},
            '57 physical slots required')
    for name in c.TOOLS:
        require(c.sha(HERE / name) ==
                receipt['files']['implementation/' + name],
                'executing tool drift: ' + name)
    for path, identity in c.load(out / 'controls/external.json').items():
        require(c.sha(path) == identity, 'external dependency drift')
    return dict(verified=True, native_launched=False, physical_slots=57)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='action', required=True)
    p = sub.add_parser('materialize')
    arguments = ('runtime', 'runtime-seal', 'qualification', 'fixture',
                 'out', 'epoch', 'qualification-seal')
    for name in arguments:
        p.add_argument('--' + name, type=Path, required=True)
    p.add_argument('--reuse-assets', type=Path)
    p.add_argument('--candidate-revision', required=True,
                   help='explicit full audited revision sealed by runtime')
    p = sub.add_parser('verify')
    p.add_argument('--materials', type=Path, required=True)
    args = parser.parse_args()
    try:
        if args.action == 'verify':
            result = verify(under_agent(args.materials))
        else:
            result = materialize(*(getattr(args, n.replace('-', '_')).resolve()
                                   for n in arguments),
                                 reuse_assets=args.reuse_assets,
                                 candidate_revision=args.candidate_revision)
        print(json.dumps(result, sort_keys=True))
        return 0
    except (OSError, ValueError, KeyError, TypeError,
            subprocess.CalledProcessError) as error:
        print(json.dumps(dict(valid=False, native_launched=False,
                              error=str(error))))
        return 2


if __name__ == '__main__':
    sys.exit(main())
