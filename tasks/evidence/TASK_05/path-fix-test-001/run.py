import os,subprocess,tempfile
from pathlib import Path
with tempfile.TemporaryDirectory() as tmp:
 root=Path(tmp); (root/'bin').mkdir()
 for p in (root/'bin/tool',root/'present'):
  p.write_text('#!/bin/sh\nexit 0\n'); p.chmod(0o700)
 env={'PATH':str(root/'bin'),'TASK05_PATH_ROOT':str(root),'LC_ALL':'C'}
 subprocess.run(['/usr/local/bin/poly','--script',str(Path('.agent-files/tasks/evidence/TASK_05/path-fix-test-001/fixture.sml').resolve())],env=env,check=True,timeout=10)
