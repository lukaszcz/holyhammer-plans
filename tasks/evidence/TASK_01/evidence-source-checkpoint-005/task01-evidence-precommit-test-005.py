#!/usr/bin/env python3
"""Synthetic AST guard test; no real Git command is executed."""
import ast
import os

path='/tmp/task01-evidence-checkpoint-execute-005.py'
tree=ast.parse(open(path).read())
main=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=='main')
body=next(n for n in main.body if isinstance(n,ast.Try)).body
start=next(i for i,n in enumerate(body) if isinstance(n,ast.Assign) and
           any(isinstance(t,ast.Name) and t.id=='final_rows' for t in n.targets))
guard=compile(ast.fix_missing_locations(ast.Module(body=body[start:start+3],
                                                   type_ignores=[])),path,'exec')
paths=['a','b'];rows=[b'100644 abc 0\ta',b'100644 def 0\tb'];base=b'base';branch=b'branch';diff=b'diff'
def run(drift):
 def git(*args):
  if args[:2]==('ls-files','--stage'):return b'\0'.join(rows if drift!='stage' else rows[:1])+b'\0'
  if args[:3]==('diff','--cached','--name-only'):
   return {'extra':b'a\0b\0c\0','missing':b'a\0','duplicate':b'a\0a\0'}.get(drift,b'a\0b\0')
  if args[:2]==('rev-parse','HEAD'):return base if drift!='head' else b'other'
  if args[:2]==('symbolic-ref','HEAD'):return branch if drift!='branch' else b'other'
  raise AssertionError(args)
 scope={'git':git,'paths':paths,'rows':rows,'BASE':base,'BRANCH':branch,
        'diff':diff,'unrelated':lambda: b'changed' if drift=='unrelated' else diff,'os':os}
 try:exec(guard,scope)
 except RuntimeError:
  if drift is None:raise
 else:
  if drift is not None:raise AssertionError('accepted '+drift)
for drift in (None,'stage','extra','missing','duplicate','head','branch','unrelated'):
 run(drift)
print('synthetic guard accepts matching state and rejects seven drift cases')
