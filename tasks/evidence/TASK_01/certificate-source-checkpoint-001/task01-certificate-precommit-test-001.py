import ast,os
p='/tmp/task01-certificate-checkpoint-execute-001.py';tree=ast.parse(open(p).read());main=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=='main');body=next(n for n in main.body if isinstance(n,ast.Try)).body;start=next(i for i,n in enumerate(body) if isinstance(n,ast.Assign) and any(isinstance(t,ast.Name) and t.id=='final_staged' for t in n.targets));test=compile(ast.fix_missing_locations(ast.Module(body=body[start:start+3],type_ignores=[])),'synthetic','exec');paths=['a','b'];rows=[b'100644 abc 0\ta',b'100644 def 0\tb'];base=b'base'
def run(drift):
 def git(*args):
  if args[:2]==('ls-files','--stage'):return b'\0'.join(rows if drift!='stage' else rows[:1])+b'\0'
  if args[:3]==('diff','--cached','--name-only'):
   return {'extra':b'a\0b\0c\0','missing':b'a\0','duplicate':b'a\0a\0'}.get(drift,b'a\0b\0')
  if args[:2]==('diff','--name-only'):return b'x\0' if drift=='unstaged' else b''
  if args[:2]==('ls-files','--others'):return b'u\0' if drift=='untracked' else b''
  if args[:2]==('rev-parse','HEAD'):return base if drift!='head' else b'other'
  if args[:2]==('symbolic-ref','HEAD'):return b'refs/heads/task25-certificate-witness-fix' if drift!='branch' else b'refs/heads/other'
  raise AssertionError(args)
 scope={'git':git,'paths':paths,'stage_rows':rows,'BASE':base,'os':os}
 try:exec(test,scope)
 except RuntimeError:
  if drift is None:raise
 else:
  if drift is not None:raise AssertionError('accepted '+drift)
for d in (None,'stage','unstaged','untracked','head','branch','extra','missing','duplicate'):run(d)
print('final precommit check accepts matching state and rejects eight drift cases')
