#!/usr/bin/env python3
"""Contract v1 arithmetic, independent of any replacement implementation."""
from decimal import Decimal, localcontext

CEILING = Decimal('1.10')


def summarize(values):
    xs = sorted(Decimal(str(v)) for v in values)
    if not xs or any(not x.is_finite() or x <= 0 for x in xs):
        raise ValueError('positive finite latency observations required')
    n = len(xs)
    with localcontext() as ctx:
        ctx.prec = 50
        median = (xs[(n-1)//2] + xs[n//2]) / 2
        # ceil(95*n/100), one-indexed, without float interpolation.
        p95 = xs[(95*n + 99)//100 - 1]
    return {'n': n, 'median': median, 'p95': p95}


def compare(reference, candidate):
    r, c = summarize(reference), summarize(candidate)
    with localcontext() as ctx:
        ctx.prec = 50
        return {k: {'reference': str(r[k]), 'candidate': str(c[k]),
                    'ratio': str(c[k] / r[k]),
                    'pass': c[k] <= CEILING * r[k]}
                for k in ('median', 'p95')}
