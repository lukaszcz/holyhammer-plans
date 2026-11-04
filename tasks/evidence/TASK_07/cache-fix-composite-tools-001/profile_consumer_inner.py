#!/usr/bin/env python3
"""Run a small private-path loader probe; callback authentication is separate."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    if len(sys.argv) != 21:
        raise SystemExit('invalid full-profile owner arguments')
    runtime, merged, out = map(Path, sys.argv[1:4])
    lock = int(sys.argv[4])
    profile, ph, integration, ih, checker, ch, heap_sha, hol_sha = sys.argv[5:13]
    consumer, consumer_sha, plan, plan_sha, result, work, adapter, arm = sys.argv[13:21]
    checker, consumer, plan = Path(checker), Path(consumer), Path(plan)
    heap, hol = runtime / 'bin/hol.state.min', runtime / 'bin/hol'
    if sha(checker) != ch:
        raise ValueError('checker differs')
    bootstrap = ('import hashlib,pathlib,sys; p=pathlib.Path(sys.argv[1]); '
                 'b=p.read_bytes(); hashlib.sha256(b).hexdigest()==sys.argv[2] '
                 'or sys.exit("source differs"); sys.argv=[str(p)]+sys.argv[3:]; '
                 'exec(compile(b,str(p),"exec"),{"__name__":"__main__",'
                 '"__file__":str(p)})')
    common = ['/usr/bin/bwrap', '--die-with-parent', '--sync-fd', str(lock), '--unshare-pid',
              '--ro-bind', '/', '/', '--ro-bind', str(merged), str(runtime),
              '--bind', str(out / 'tmp'), '/tmp', '--bind', str(out), str(out),
              '--proc', '/proc', '--dev-bind', '/dev/null', '/dev/null',
              '--dev-bind', '/dev/urandom', '/dev/urandom']
    env = {'PATH': '/usr/local/bin:/usr/bin:/bin', 'LC_ALL': 'C', 'TZ': 'UTC',
           'HOME': str(out), 'TMPDIR': '/tmp', 'HOLDIR': str(runtime),
           'GIT_CONFIG_NOSYSTEM': '1', 'GIT_CONFIG_GLOBAL': '/dev/null',
           'GIT_OPTIONAL_LOCKS': '0'}

    def run(argv, name):
        with (out / (name + '.log')).open('x') as stream:
            result = subprocess.run(argv, cwd=str(runtime), env=env, stdout=stream,
                                    stderr=subprocess.STDOUT, pass_fds=(lock,))
        if result.returncode:
            raise ValueError('phase failed: ' + name)

    def graph(name):
        run(common + ['--chdir', str(runtime), '/usr/bin/python3', '-B', '-c', bootstrap,
                      str(checker), ch, str(runtime), profile, ph, integration, ih,
                      str(out / (name + '.json'))], name)

    def runtime_check(name):
        code = ('import hashlib,pathlib,sys; '
                'pairs=list(zip(sys.argv[1::2],sys.argv[2::2])); '
                'all(hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()==h '
                'for p,h in pairs) or sys.exit("runtime differs")')
        run(common + ['--chdir', str(runtime), '/usr/bin/python3', '-B', '-c', code,
                      str(heap), heap_sha, str(hol), hol_sha], name)

    runtime_check('runtime-before')
    graph('before')
    if sha(consumer) != consumer_sha or sha(plan) != plan_sha:
        raise ValueError('consumer inputs differ')
    if arm not in ('reference', 'candidate'):
        raise ValueError('consumer arm differs')
    binds = ['--bind', result, result, '--bind', work, work]
    if arm == 'candidate':
        binds += ['--ro-bind', adapter, str(runtime / 'src/holyhammer/reference-direct')]
    argv = common + binds + ['--chdir', str(runtime), '/usr/bin/python3', '-B', '-c',
                             bootstrap, str(consumer), consumer_sha, str(plan), plan_sha]
    (out / 'CONSUMER-COMMAND.json').write_text(json.dumps({'argv': argv, 'env': env}, indent=2) + '\n')
    run(argv, 'consumer')
    graph('after')
    runtime_check('runtime-after')
    if sha(checker) != ch or sha(consumer) != consumer_sha or sha(plan) != plan_sha:
        raise ValueError('consumer inputs changed')


if __name__ == '__main__':
    main()
