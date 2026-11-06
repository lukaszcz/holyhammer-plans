import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import time
import trial

post = 'PUBLIC_POSTTHEORY\n'
first = "PUBLIC_FIRST_RESOLVED\tintegral/gauge'\n"
oracle = 'PUBLIC_POST_ORACLE_OK\n'
resources = ''.join('PUBLIC_RESOURCE\t%s 1\n' % key for key in
                    ['VmHWM:', 'VmRSS:', 'rchar:', 'wchar:',
                     'read_bytes:', 'write_bytes:']) + 'PUBLIC_CPU\tuser_ticks\t2\nPUBLIC_CPU\tsystem_ticks\t1\n'
namespace = os.readlink('/proc/self/ns/time')
implementation = time.get_clock_info('monotonic').implementation
pre = 'PUBLIC_BEFORE_HOL_EXEC_NS\t15\t1\t%s\t%s\n' % (namespace, implementation)
resource_lines = [(x+'\n',40) for x in resources.splitlines()]
def marker(lines, ns=namespace, clock=implementation):
    m = trial.Markers()
    for line, timestamp in lines:
        m.feed(line, timestamp)
    return m.valid(10, 50, ns, clock)
valid = [(pre,16),(post,20),(first,30),(oracle,35)] + resource_lines
assert marker(valid)
assert not marker(valid[1:])
assert not marker([(pre,16)] + valid)
assert not marker([(pre,14)] + valid[1:])
assert not marker([(pre,21)] + valid[1:])
assert not marker(valid, ns='time:[different]')
assert not marker(valid, clock='different')
assert not marker([(post,20),(pre,21),(first,30),(oracle,35)] + resource_lines)
assert not marker([(pre,16),(post,20),(oracle,25),(first,30)] + resource_lines)
for bad in [pre.rstrip('\n'), pre.replace('\t15\t', '\t015\t'),
            pre.replace('\t15\t', '\t-1\t'), 'PUBLIC_BEFORE_HOL_EXEC_NS\tbad\n']:
    try:
        trial.Markers().feed(bad, 16)
    except ValueError:
        pass
    else:
        raise AssertionError('malformed marker accepted')

with tempfile.TemporaryDirectory(prefix='task16-runner-test-') as tmp:
    base=Path(tmp)
    def verify(label,path):
        path.write_text(label+'\n')
    prefix_code = ('import os,sys,time; print("PUBLIC_BEFORE_HOL_EXEC_NS\\t%d\\t%d\\t%s\\t%s" % (time.monotonic_ns(),os.getpid(),os.readlink("/proc/self/ns/time"),time.get_clock_info("monotonic").implementation),flush=True); ')
    good_code=prefix_code+'sys.stdout.write('+repr(post+first+oracle+resources)+'); sys.stdout.flush()'
    good=trial.execute([sys.executable,'-c',good_code],base/'good',verify,5)
    assert good['ok'] and good['cleanup_verified'] and good['resources'] is not None
    assert good['input_after'] and good['hol_proc_resources']['read_bytes:']==1
    assert good['charged_postload_upper_ns'] == good['first_resolved_ns'] - good['preexec_ns']
    assert good['preexec_ns'] <= good['preexec_receipt_ns']
    helper = str(Path(__file__).parent/'pre-exec.py')
    payload = 'import os,sys; print("PUBLIC_TEST_PID\\t%d" % os.getpid(),flush=True); sys.stdout.write(' + repr(post+first+oracle+resources) + '); sys.stdout.flush()'
    sandbox = trial.execute(['/usr/bin/bwrap','--die-with-parent','--unshare-pid',
        '--ro-bind','/','/','--proc','/proc','/usr/bin/python3','-B',helper,
        '/usr/bin/python3','-B','-c',payload],base/'sandbox',verify,5)
    assert sandbox['ok'], sandbox
    assert sandbox['cleanup_verified'] and not sandbox['group_remains_after_grace']
    assert sandbox['preexec_namespace'] == namespace
    assert ('PUBLIC_TEST_PID\t%d\n' % sandbox['preexec_pid']) in (base/'sandbox/output.log').read_text()
    print('integrated bwrap:', json.dumps(sandbox, sort_keys=True))
    def bad_before(label,path):
        if label == 'before':
            raise OSError('injected pre-check failure')
        path.write_text(label+'\n')
    before=trial.execute([sys.executable,'-c',good_code],base/'bad-before',bad_before,5)
    assert not before['ok'] and before['input_after'] and before['error']
    missing_oracle_code=prefix_code+'sys.stdout.write('+repr(post+first+resources)+'); sys.stdout.flush()'
    missing_oracle=trial.execute([sys.executable,'-c',missing_oracle_code],
                                 base/'missing-oracle',verify,5)
    assert not missing_oracle['ok'] and missing_oracle['exit']==0 and missing_oracle['input_after']
    missing=trial.execute(['/definitely/not/a/program'],base/'missing',verify,5)
    assert not missing['ok'] and missing['input_after'] and missing['error']
    assert json.loads((base/'missing/result.json').read_text())['input_after']
    timeout=trial.execute([sys.executable,'-c','import time; time.sleep(30)'],
                          base/'timeout',verify,0.15)
    assert not timeout['ok'] and timeout['timed_out'] and timeout['cleanup_verified']
    try:
        trial.execute([sys.executable,'-c',
          'import os,signal,time; os.kill(os.getppid(),signal.SIGINT); time.sleep(30)'],
          base/'interrupt',verify,5)
        raise AssertionError('interrupt swallowed')
    except KeyboardInterrupt:
        pass
    interrupted=json.loads((base/'interrupt/result.json').read_text())
    assert interrupted['input_after'] and interrupted['cleanup_verified']
    child_code = ('import subprocess,sys; '
      'subprocess.Popen([sys.executable,"-c","import time; time.sleep(30)"],'
      'stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)')
    descendants=trial.execute([sys.executable,'-c',child_code],
                              base/'descendants',verify,5)
    assert descendants['group_remains_after_grace'] and descendants['cleanup_verified']
    assert not descendants['ok'] and descendants['input_after']
    def bad_after(label,path):
        if label == 'after':
            raise OSError('injected after-check failure')
        path.write_text(label+'\n')
    after=trial.execute([sys.executable,'-c',good_code],base/'bad-after',bad_after,5)
    assert not after['ok'] and 'OSError' in after['input_after_error']
    original_cleanup=trial.clean_group
    try:
        def broken_cleanup(_):
            raise OSError('injected cleanup failure')
        trial.clean_group=broken_cleanup
        cleanup=trial.execute([sys.executable,'-c',good_code],
                              base/'bad-cleanup',verify,5)
    finally:
        trial.clean_group=original_cleanup
    assert not cleanup['ok'] and cleanup['input_after'] and 'OSError' in cleanup['error']
    oversized=trial.execute([sys.executable,'-c',
      'import sys; sys.stdout.write("x"*70000); sys.stdout.flush()'],
      base/'oversized',verify,5)
    assert not oversized['ok'] and oversized['input_after'] and oversized['stream_error']
    bad_utf=trial.execute([sys.executable,'-c',
      'import os; os.write(1,b"\\xff\\n")'],base/'bad-utf',verify,5)
    assert bad_utf['input_after'] and bad_utf['stream_error'] is None
    summary = {
      'good': {k: good[k] for k in ('ok','input_after','cleanup_verified','resources')},
      'precheck_failure': {k: before[k] for k in ('ok','input_after','error')},
      'missing_oracle': {k: missing_oracle[k] for k in ('ok','exit','input_after','markers')},
      'popen_failure': {k: missing[k] for k in ('ok','input_after','error')},
      'timeout': {k: timeout[k] for k in ('ok','timed_out','input_after','cleanup_verified')},
      'interrupt': {k: interrupted[k] for k in ('ok','input_after','cleanup_verified','error')},
      'descendants': {k: descendants[k] for k in ('ok','input_after','group_remains_after_grace','cleanup_verified')},
      'after_failure': {k: after[k] for k in ('ok','input_after_error')},
      'cleanup_failure': {k: cleanup[k] for k in ('ok','input_after','error')},
      'oversized_stream': {k: oversized[k] for k in ('ok','input_after','stream_error')},
      'invalid_utf8': {k: bad_utf[k] for k in ('ok','input_after','stream_error')},
    }
    print(json.dumps(summary,indent=2,sort_keys=True))
    print('runner markers, resources, descendant cleanup and failures: PASS')
