from pathlib import Path
import shutil, json
M=Path('/home/lukasz/work/HOL/worktrees/holyhammer'); A=M/'.agent-files/task18-lifecycle'
W=M/'.agent-files/task18-coarse-ecb'; E=W/'.agent-files/coarse-ecb-001'
R=M/'.agent-files/tasks/evidence/TASK_18/coarse-de95-001'
mods=['holyHammer','hhDeltaIO','hhLearnDelta','hhNBData','hhNB','hhMash','mlFeature','hhMesh','hhMePo','hhDirectKnn','mlThmData']
for sub in ['baseline','private','materials']:(E/sub).mkdir(exist_ok=True)
for n in mods:
 for ext in ['sig','sml']:
  p=A/('src/AI/machine_learning' if n.startswith('ml') else 'src/holyhammer')/(n+'.'+ext)
  for sub in ['baseline','private']:shutil.copyfile(p,E/sub/p.name)
# Reuse the established injection recipe with only current-name adaptations.
s=(R/'recipe/prepare-coarse-de95.py').read_text()
s=s.replace("E=M/'.agent-files/task18-coarse-de95/.agent-files/coarse-de95-001'", "E=M/'.agent-files/task18-coarse-ecb/.agent-files/coarse-ecb-001'")
s=s.replace("s=s.replace(\"('val source_keys", "s=s.replace(\"('val source_keys",1)
s=s.replace('def put(p,t):', '''s=s.replace('val proofs = new_v2_certificates current ctx prepared','val proofs = new_v2_certificates_source source prepared').replace('fn () => new_v2_certificates current ctx prepared','fn () => new_v2_certificates_source source prepared')
def put(p,t):''')
s=s.replace('task18-final-candidate-002','task18-final-candidate-004')
exec(compile(s,'retained-prepare','exec'))
print(E)
