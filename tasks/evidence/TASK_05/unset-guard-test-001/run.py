import os,subprocess
from pathlib import Path
script=Path('.agent-files/tasks/evidence/TASK_05/unset-guard-test-001/fixture.sml').resolve()
for env,expected in [({},''),({'HHCONFIG_TEST_ROOT':'fixture'},'CALLED:fixture'),
 ({'HHCONFIG_TEST_ROOT':'fixture','HHCONFIG_TEST_UNSET_OS_HOLDIR':'0'},'CALLED:fixture'),
 ({'HHCONFIG_TEST_ROOT':'fixture','HHCONFIG_TEST_UNSET_OS_HOLDIR':'1'},'')]:
 p=subprocess.run(['/usr/local/bin/poly','--script',str(script)],env=env,
                  capture_output=True,text=True,check=True,timeout=10)
 assert p.stdout.strip()==expected,(env,p.stdout,p.stderr)
print('PASS: normal fixture runs, unset fixture skips fake-root corpus')
