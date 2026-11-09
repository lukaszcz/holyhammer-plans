from pathlib import Path
import tempfile,json,os,shutil
M=Path('/home/lukasz/work/HOL/worktrees/holyhammer');A=M/'.agent-files/task18-lifecycle'; E=M/'.agent-files/task18-coarse-de95/.agent-files/coarse-de95-001'
S=Path(tempfile.mkdtemp(prefix='task18-coarse-de95-')); (E/'STAGE.txt').write_text(str(S)+'\n')
for p in (E/'private').glob('*'):
 if p.suffix in ('.sig','.sml'): (S/p.name).symlink_to(p)
for n in ['hhScreenRoles.sml','hhStartupBenchBridge.sml']:
 p=E/'materials'/n
 if n.startswith('hhScreen'):
  lines=p.read_text().splitlines(True);lines[0]='val _ = loadPath := '+json.dumps(str(S))+' :: !loadPath;\n';p.write_text(''.join(lines))
 (S/n).symlink_to(p)
(S/'Holmakefile').write_text('INCLUDES = '+str(A/'src/holyhammer')+' '+str(A/'src/AI/machine_learning')+' '+str(A/'src/AI/machine_learning/reference')+'\n')
print(S)
