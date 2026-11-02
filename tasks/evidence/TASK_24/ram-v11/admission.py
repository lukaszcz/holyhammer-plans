"""Observable admission and early reference guards; never alter timed work."""
from decimal import Decimal
import itertools
from pathlib import Path
import re
import time

import checker
import controller as c
import resources


class Paused(ValueError):
    pass


def pressure(observation, kind, scope=False):
    group = observation['cgroup'].split('::', 1)[1] if scope else ''
    key = '/sys/fs/cgroup' + group + '/' + kind + '.pressure'
    text = observation['usage'].get(key, '')
    match = re.search(r'^some avg10=([0-9.]+)', text, re.MULTILINE)
    c.require(match is not None, 'admission pressure metric unavailable: ' + key)
    return Decimal(match.group(1))


def assess(observation, policy):
    metrics = dict(io_avg10=str(pressure(observation, 'io', scope=True)),
                   root_io_avg10=str(pressure(observation, 'io')),
                   cpu_avg10=str(pressure(observation, 'cpu')),
                   load_one=observation['loadavg'].split()[0],
                   free_disk_bytes=observation['free_disk_bytes'])
    ok = (Decimal(metrics['io_avg10']) <= Decimal(policy['io_avg10_max']) and
          Decimal(metrics['cpu_avg10']) <= Decimal(policy['cpu_avg10_max']) and
          metrics['free_disk_bytes'] >= policy['admission_free_bytes'])
    return ok, metrics


def wait(root, slot_id, policy, deadline_ns, record,
         observe=resources.observe, clock=time.monotonic_ns, sleep=time.sleep):
    """Wait BEFORE .started. A pause cannot discard a timed observation."""
    expected = c.load(root / 'controls/resource-identity.json')
    expires = min(deadline_ns, clock() + policy['max_wait_seconds'] * 10**9)
    streak = 0
    while True:
        observation = observe(root)
        c.require(resources.identity(observation) == expected,
                  'effective resource identity drift')
        ok, metrics = assess(observation, policy)
        try:
            resources.check(observation, expected)
        except ValueError as error:
            metrics['resource_rejection'] = str(error)
            ok = False
        streak = streak + 1 if ok else 0
        record(dict(event='admission', slot_id=slot_id, ns=clock(),
                    acceptable=ok, consecutive=streak, metrics=metrics))
        if clock() >= expires:
            raise Paused('admission deadline expired before ' + slot_id)
        if streak >= policy['consecutive_observations']:
            return
        if clock() + policy['poll_seconds'] * 10**9 >= expires:
            raise Paused('admission wait exhausted before ' + slot_id)
        sleep(policy['poll_seconds'])


def guards(rows):
    """Extra early-abort diagnostics, never a substitute for final controls.

    All final thresholds/arithmetic still come from the unchanged checker.
    A noisy first block is stopped rather than followed by six hours of work.
    """
    completed = sorted({r['block'] for r in rows})
    c.require(all(sum(r['block'] == b for r in rows) == 8 for b in completed),
              'guard requires whole reference blocks')
    decisions = []
    if completed == [0]:
        for boundary in ('parent', 'postload'):
            xs = [checker.seconds(r[boundary + '_seconds']) for r in rows]
            result = checker.compare([min(xs)], [max(xs)])['p95']
            decisions.append(dict(scope='initial_block_range',
                                  boundary=boundary, **result))
    for left, right in itertools.combinations(completed, 2):
        boundaries = [('parent', None), ('postload', None)] + [
            ('warm', goal) for goal in rows[0]['warm_seconds']]
        for boundary, goal in boundaries:
            groups = [[r for r in rows if r['block'] == b]
                      for b in (left, right)]
            summaries = [checker.summarize(checker._values(g, boundary, goal))
                         for g in groups]
            for statistic in ('median', 'p95'):
                low, high = sorted(s[statistic] for s in summaries)
                ceiling = Decimal('1.05' if statistic == 'median' else '1.10')
                result = checker.compare([low], [high], ceiling)[statistic]
                decisions.append(dict(scope='block_pair', blocks=[left, right],
                    boundary=boundary, goal=goal, statistic=statistic, **result))
        for rotation in range(8):
            for boundary in ('parent', 'postload'):
                xs = [checker.seconds(r[boundary + '_seconds']) for r in rows
                      if r['rotation'] == rotation and r['block'] in
                      (left, right)]
                result = checker.compare([min(xs)], [max(xs)])['p95']
                decisions.append(dict(scope='first_goal_pair',
                    blocks=[left, right], rotation=rotation,
                    boundary=boundary, **result))
    return dict(blocks=completed, pass_all=all(d['pass'] for d in decisions),
                decisions=decisions)
