"""Small fixture-only closed-root ELF smoke; no HOL or timing credit."""
import hashlib
from pathlib import Path
import os
import re
import shutil
import subprocess
import tempfile
import unittest

import native_root as n


def launcher_fixture(old, r, q):
    # The common native launcher shape, without importing any archived epoch.
    return f'''#!/bin/bash
set -euo pipefail
E={old}
R={r}
Q={q}
role=${{1:?role}}
slot=${{HHREF_ROW:?slot}}
case "$role" in
  candidate) heap="$R/runtime/candidate-clock.state"; script=candidate ;;
  reference) heap="$R/work/candidate/bin/hol.state"; script=reference ;;
  *) exit 64 ;;
esac
S="$E/work/$slot"
/usr/bin/mkdir -p "$S"/{{tmp,cache,scratch}}
exec /usr/bin/bwrap --die-with-parent --ro-bind / / --dev /dev \\
  --bind "$S/tmp" /tmp \\
  --ro-bind "$E/payload/candidate" "$R/work/candidate" \\
  --ro-bind "$E/payload/runtime" "$R/runtime" \\
  --ro-bind "$E/payload/reference-graph" "$R/work/reference-graph" \\
  --ro-bind "$E/payload/theories" "$Q/theories" \\
  --bind "$S" "$S" \\
  --bind "$S/cache" /home/lukasz/.cache \\
  --bind "$S/scratch" /home/lukasz/.cache/hol4/scratch \\
  --chdir "$E/drivers" \\
  "$R/work/candidate/bin/hol" run "--holstate=$heap" \\
  --minheap=4096 --maxheap=4096 --gcthreads=1 "$script"
'''


class NamespaceTests(unittest.TestCase):
    @unittest.skipUnless(shutil.which('bwrap') and shutil.which('ldd'),
                         'requires bwrap and ldd for the small ELF fixture')
    def test_actual_launcher_closed_root_elf_aliases_and_isolation(self):
        with tempfile.TemporaryDirectory(dir='/dev/shm',
                                         prefix='task24-root-smoke-') as tmp:
            base = Path(tmp)
            stage, epoch = base/'stage', base/'epoch'
            stage.mkdir()
            epoch.mkdir()
            old, r, q = (base/name for name in ('old-epoch', 'context',
                                               'semantics'))
            alias = str(base/'legacy/benchmark-006/payload/theories')
            text = launcher_fixture(old, r, q)
            # Pin only the fixture shell, stat, env and ELF dependencies.
            deps = subprocess.run(['ldd', *n.PINS], check=True, text=True,
                                  stdout=subprocess.PIPE).stdout
            paths = set(n.PINS) | set(re.findall(r'(/[^\s():]+)', deps))
            external, files = {}, {}
            for index, original in enumerate(sorted(paths)):
                data = Path(original).read_bytes()
                identity = hashlib.sha256(data).hexdigest()
                external[original] = identity
                name = 'host/%04d-%s' % (index, Path(original).name)
                target = stage/name
                target.parent.mkdir(exist_ok=True)
                shutil.copy2(original, target)
                files[name] = dict(source=str(target), sha256=identity)
            mounts = [str(epoch), str(r/'work/candidate'), str(r/'runtime'),
                      str(r/'work/reference-graph'), str(q/'theories'), alias]
            layout = n._capture(stage, files, external, mounts,
                                os_data=('/etc/ld.so.cache',), trees=(),
                                arch=None)
            for name in layout['files']:
                target = epoch/name
                target.parent.mkdir(parents=True, exist_ok=True)
                os.link(stage/name, target)
            n.install(epoch, layout)
            self.assertTrue(n.verify(epoch, layout))
            for name in ('candidate', 'runtime', 'reference-graph',
                         'theories'):
                (epoch/'payload'/name).mkdir(parents=True)
            (epoch/'drivers').mkdir()
            (epoch/'drivers/probe').write_text('readonly')
            (epoch/'payload/candidate/bin').mkdir()
            shutil.copy2('/bin/sh', epoch/'payload/candidate/bin/probe')
            theory_rel = '.hol/objs/boolSupportTheory.ui'
            pinned = stage/'payload/theories'/theory_rel
            pinned.parent.mkdir(parents=True)
            pinned.write_bytes(b'pinned-fixture-theory-content\n')
            theory = epoch/'payload/theories'/theory_rel
            theory.parent.mkdir(parents=True)
            shutil.copy2(pinned, theory)
            libc = next(path for path in paths if path.endswith('/libc.so.6'))
            script = n.launcher(text, old, epoch, legacy_theory_alias=alias)
            pos = script.index('  "$R/work/candidate/bin/hol" run')
            # This sentinel is on the host but outside every bind source.
            with tempfile.NamedTemporaryFile(
                    prefix='task24-host-only-',
                    dir=Path(__file__).resolve().parent) as host:
                host.write(b'never visible in the closed root')
                host.flush()
                script = script[:pos] + (
                    '  "$R/work/candidate/bin/probe" -c \'\n'
                    'test -r "$1/drivers/probe" && test ! -e "$3" &&\n'
                    'test -r /proc/self/mountinfo && '
                    'test -r /sys/devices/system/cpu/online &&\n'
                    '[ "$(stat -c %d /)" = "$(stat -c %d "$1")" ] &&\n'
                    '[ "$(stat -c %d "$4")" = "$(stat -c %d /)" ] &&\n'
                    'IFS= read -r pinned < "$5" &&\n'
                    '[ "$pinned" = pinned-fixture-theory-content ] &&\n'
                    '[ "$(stat -c %d "$5")" = "$(stat -c %d /)" ] &&\n'
                    '! ( : > "$5" ) 2>/dev/null &&\n'
                    '/usr/bin/env -i PATH=/usr/bin:/bin /bin/sh -c '
                    '"echo actual-dash-ok" &&\n'
                    'echo ok > "$1/work/$2/probe" &&\n'
                    '! ( : > "$1/drivers/forbidden" ) 2>/dev/null\n'
                    "' sh \"$E\" \"$slot\" " + host.name + ' ' + libc +
                    ' ' + alias + '/' + theory_rel + '\n')
                path = epoch/'drivers/smoke.sh'
                path.write_text(script)
                for index, role in enumerate(('candidate', 'reference')):
                    slot = 'slot-%03d' % index
                    result = subprocess.run(['/bin/bash', str(path), role],
                        env=dict(os.environ, HHREF_ROW=slot),
                        stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                        timeout=30)
                    self.assertEqual(result.returncode, 0,
                                     result.stderr.decode())
                    self.assertEqual(result.stdout, b'actual-dash-ok\n')
                    self.assertEqual((epoch/'work'/slot/'probe').read_text(),
                                     'ok\n')
                self.assertEqual(theory.read_bytes(), pinned.read_bytes())
                self.assertFalse((epoch/'drivers/forbidden').exists())
                self.assertTrue(n.verify(epoch, layout))


if __name__ == '__main__':
    unittest.main()
