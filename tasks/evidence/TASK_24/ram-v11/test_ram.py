"""RAM materialization/scheduling tests; no native timing samples."""
from pathlib import Path
import sys
import os
import subprocess
import shutil
import tempfile
import unittest

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / 'storage-v2/driver'))
import controller as c
import admission
import ram_materialize
import retained
import validator
import report_cold
from test_retest import observation, POLICY


class RamTests(unittest.TestCase):
    def test_identical_bytes_mode_share_only_new_donor_inode(self):
        with tempfile.TemporaryDirectory() as t:
            root = Path(t)
            source, stage = root/'source', root/'stage'
            (source/'inputs').mkdir(parents=True)
            stage.mkdir()
            files = {}
            for name in ('inputs/a', 'inputs/b'):
                (source/name).write_bytes(b'unchanged immutable input')
                files[name] = dict(source=str(source/name),
                                   sha256=c.sha(source/name))
            result = ram_materialize.materialize(source, stage, files)
            self.assertEqual(result['unique_hash_modes'], 1)
            self.assertEqual((stage/'inputs/a').stat().st_ino,
                             (stage/'inputs/b').stat().st_ino)
            self.assertNotEqual((stage/'inputs/a').stat().st_ino,
                                (source/'inputs/a').stat().st_ino)
            ram_materialize.replace_asset(stage, files, 'inputs/a', b'new')
            self.assertEqual((stage/'inputs/b').read_bytes(),
                             b'unchanged immutable input')
            self.assertEqual((source/'inputs/a').read_bytes(),
                             b'unchanged immutable input')

    def test_archived_validator_json_keeps_original_bound_identity(self):
        with tempfile.TemporaryDirectory() as t:
            root = Path(t)
            (root/'oracles').mkdir()
            path = root/'oracles/probe.json'
            data = {'exact': [1, 2, 'unchanged']}
            c.put(path, data)
            frozen = {'files': {'oracles/probe.json': c.sha(path)}}
            retained.archive(path)
            self.assertFalse(path.exists())
            self.assertEqual(validator.load(validator.bound(
                root, frozen, 'oracles/probe.json')), data)

    def test_ram_launcher_visible_after_dev_replacement_and_readonly(self):
        agent = HERE.parents[3]
        old = agent/'artifacts/task31/task24-certification-storage-v2-replacement'
        text = (old/'drivers/run.sh').read_text()
        with tempfile.TemporaryDirectory(prefix='task24-smoke-',
                                         dir='/dev/shm') as t:
            epoch = Path(t)/'epoch'
            for name in ('candidate', 'ordinary', 'runtime', 'reference-graph',
                         'theories'):
                (epoch/'payload'/name).mkdir(parents=True)
            (epoch/'drivers').mkdir()
            (epoch/'drivers/probe').write_text('readonly')
            (epoch/'payload/candidate/bin').mkdir()
            shutil.copy2('/bin/sh', epoch/'payload/candidate/bin/probe')
            libc = next(Path(p).resolve() for p in c.load(
                old/'controls/external.json') if Path(p).name == 'libc.so.6')
            (epoch/'host').mkdir()
            shutil.copy2(libc, epoch/'host/libc')
            launcher = ram_materialize.launcher(text, old, epoch, [
                dict(source='host/libc', target=str(libc),
                     sha256=c.sha(epoch/'host/libc'))])
            pos = launcher.index('  "$R/work/candidate/bin/hol" run')
            launcher = launcher[:pos] + (
                '  "$R/work/candidate/bin/probe" -c '
                '\'test -r "$1/drivers/probe" && '
                'echo ok > "$1/work/$2/probe" && '
                '[ "$(stat -c %d "$3")" = "$(stat -c %d "$1")" ] && '
                '! touch "$1/drivers/forbidden" 2>/dev/null\' '
                'sh "$E" "$slot" ' + str(libc) + '\n')
            script = epoch/'drivers/probe.sh'
            script.write_text(launcher)
            result = subprocess.run(['/bin/bash', str(script), 'candidate'],
                env=dict(os.environ, HHREF_ROW='slot-000'),
                stdout=subprocess.PIPE, stderr=subprocess.PIPE)
            self.assertEqual(result.returncode, 0, result.stderr.decode())
            self.assertEqual((epoch/'work/slot-000/probe').read_text(), 'ok\n')
            self.assertFalse((epoch/'drivers/forbidden').exists())

    def test_report_accepts_external_ram_epoch_location(self):
        external = Path('/dev/shm/.agent-files/task24-certification-ram-v11')
        self.assertEqual(report_cold.location(external), str(external))
        self.assertEqual(report_cold.location(report_cold.AGENT/'artifacts/x'),
                         'artifacts/x')

    def test_host_bindings_canonical_aliases_and_python_exclusion(self):
        with tempfile.TemporaryDirectory() as t:
            root = Path(t)
            lib = root/'libnative.so'
            lib.write_bytes(b'fixed native runtime')
            alias = root/'libalias.so'
            alias.symlink_to(lib)
            external = {str(lib): c.sha(lib), str(alias): c.sha(alias),
                        str(root/'python3.12/code.py'): 'not-needed-here'}
            staging = root/'stage'
            (staging/'host').mkdir(parents=True)
            for index, (source, expected) in enumerate(sorted(external.items())):
                if source.endswith('code.py'):
                    continue
                shutil.copy2(source, staging/('host/%04d-%s' %
                                             (index, Path(source).name)))
            bindings = ram_materialize.native_bindings(staging, external)
            self.assertEqual(len(bindings), 1)
            self.assertEqual(bindings[0]['target'], str(lib))
            self.assertEqual(bindings[0]['sha256'], c.sha(lib))
            (staging/bindings[0]['source']).write_bytes(b'drift')
            with self.assertRaisesRegex(ValueError, 'snapshot drift'):
                ram_materialize.native_bindings(staging, external)

    def test_bad_source_hash_fails_before_copy(self):
        with tempfile.TemporaryDirectory() as t:
            source, stage = Path(t)/'source', Path(t)/'stage'
            (source/'inputs').mkdir(parents=True)
            stage.mkdir()
            (source/'inputs/a').write_bytes(b'bad')
            with self.assertRaisesRegex(ValueError, 'source drift'):
                ram_materialize.materialize(source, stage, {
                    'inputs/a': dict(source='', sha256='0'*64)})
            self.assertFalse((stage/'inputs/a').exists())

    def test_global_io_load_diagnostic_not_ram_readiness_proxy(self):
        obs = observation(load='90')
        obs['usage']['/sys/fs/cgroup/io.pressure'] = 'some avg10=70.0'
        ready, metrics = admission.assess(obs, POLICY)
        self.assertTrue(ready)
        self.assertEqual(metrics['io_avg10'], '0.0')
        self.assertEqual(metrics['root_io_avg10'], '70.0')
        obs['usage']['/sys/fs/cgroup/scope/io.pressure'] = 'some avg10=1.01'
        self.assertFalse(admission.assess(obs, POLICY)[0])

    def test_missing_scope_metric_never_falls_back_to_root(self):
        obs = observation()
        del obs['usage']['/sys/fs/cgroup/scope/io.pressure']
        with self.assertRaisesRegex(ValueError, 'unavailable'):
            admission.assess(obs, POLICY)


if __name__ == '__main__':
    unittest.main()
