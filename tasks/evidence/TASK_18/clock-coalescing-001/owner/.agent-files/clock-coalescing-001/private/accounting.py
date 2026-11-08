"""Post-cold accounting. All arithmetic uses Decimal50; never join clocks."""
from decimal import Decimal, InvalidOperation, localcontext


DOMAIN = 'linux-clock-monotonic-polyml-foreign-v1'
SCOPE_COUNTS = {'reference': 280, 'candidate': 279}
REFERENCE_LEDGER = {'preparation': 'EnumType',
                    'preparation_scopes': 1, 'theory_scopes': 279}


def number(value):
    if isinstance(value, bool) or not isinstance(value, (str, int, Decimal)):
        raise ValueError('invalid clock type')
    try:
        result = Decimal(value)
    except InvalidOperation as error:
        raise ValueError('invalid clock') from error
    if not result.is_finite() or result < 0:
        raise ValueError('negative/nonfinite clock')
    return result


def union(events):
    """Synthetic executable model of the SML transition accumulator.

    Nested ordinary scopes form a union, while any charged scope masks the
    entire union. Unbalanced, concurrent-owner or exceptional events reject.
    Native receipts retain accumulated durations and balance counters rather
    than millions of per-character callback events.
    """
    last = Decimal(0)
    ordinary = charged = 0
    excluded = Decimal(0)
    owner = None
    for event in events:
        if set(event) != {'at', 'kind', 'owner'}:
            raise ValueError('invalid transition')
        at = number(event['at'])
        if at < last:
            raise ValueError('nonmonotonic clock')
        if owner is None:
            owner = event['owner']
        if event['owner'] != owner:
            raise ValueError('concurrent/nonmain owner')
        with localcontext() as context:
            context.prec = 50
            if ordinary and not charged:
                excluded += at - last
        kind = event['kind']
        if kind == 'ordinary-begin':
            ordinary += 1
        elif kind == 'ordinary-end' and ordinary:
            ordinary -= 1
        elif kind == 'charge-begin':
            charged += 1
        elif kind == 'charge-end' and charged:
            charged -= 1
        elif kind != 'snapshot':
            raise ValueError('unbalanced/exceptional transition')
        last = at
    if ordinary or charged:
        raise ValueError('outstanding operation')
    return excluded


def boundaries(start_ns, entry_ns, first_ns, finished_ns, preload, clock, *, role):
    """Parent receipt prefix + independent child duration − ordinary union.

    No parent timestamp is subtracted from a child timestamp. The child's
    start precedes entry emission; its end follows first-result flush. Thus
    parent prefix and child duration may overlap, conservatively. Preload is
    the retained pre-process work and remains charged at both boundaries.
    """
    for value in (start_ns, entry_ns, first_ns, finished_ns):
        if type(value) is not int:
            raise ValueError('noninteger parent monotonic timestamp')
    if not 0 <= start_ns < entry_ns <= first_ns <= finished_ns:
        raise ValueError('missing/nonmonotonic entry or first receipt')
    expected = {'domain', 'elapsed_seconds', 'excluded_seconds',
                'ordinary_seconds', 'ordinary_begins', 'ordinary_ends',
                'charge_begins', 'charge_ends', 'active', 'valid',
                'threads_total', 'signal_wait_threads', 'main_thread',
                'pools_empty'}
    if role not in SCOPE_COUNTS:
        raise ValueError('unknown ordinary scope role')
    if role == 'reference':
        expected.add('ordinary_ledger')
    if set(clock) != expected or clock['domain'] != DOMAIN:
        raise ValueError('missing fields/wrong clock domain')
    if role == 'reference':
        ledger = clock['ordinary_ledger']
        if (not isinstance(ledger, dict) or set(ledger) != set(REFERENCE_LEDGER) or
                any(type(ledger[key]) is not type(value) or ledger[key] != value
                    for key, value in REFERENCE_LEDGER.items())):
            raise ValueError('invalid reference ordinary preparation ledger')
    for key in ('ordinary_begins', 'ordinary_ends', 'charge_begins',
                'charge_ends', 'active', 'threads_total', 'signal_wait_threads'):
        if type(clock[key]) is not int or clock[key] < 0:
            raise ValueError('noninteger accounting counter')
    if (clock['valid'] is not True or clock['main_thread'] is not True or
            clock['pools_empty'] is not True or clock['threads_total'] != 2 or
            clock['signal_wait_threads'] != 1):
        raise ValueError('invalid accounting/thread/pool guard')
    if (clock['active'] != 0 or clock['ordinary_begins'] != SCOPE_COUNTS[role] or
            clock['ordinary_begins'] != clock['ordinary_ends'] or
            clock['charge_begins'] <= 0 or
            clock['charge_begins'] != clock['charge_ends']):
        raise ValueError('unbalanced accounting')
    elapsed = number(clock['elapsed_seconds'])
    excluded = number(clock['excluded_seconds'])
    ordinary = number(clock['ordinary_seconds'])
    pre = number(preload)
    with localcontext() as context:
        context.prec = 50
        parent = Decimal(first_ns - start_ns) / 10**9 + pre
        prefix = Decimal(entry_ns - start_ns) / 10**9
        process = Decimal(finished_ns - start_ns) / 10**9
        if not 0 < excluded <= ordinary <= elapsed <= process:
            raise ValueError('negative/overlapping/impossible child intervals')
        post = prefix + elapsed - excluded + pre
        if post <= 0:
            raise ValueError('nonpositive post-cold')
        return parent, post
