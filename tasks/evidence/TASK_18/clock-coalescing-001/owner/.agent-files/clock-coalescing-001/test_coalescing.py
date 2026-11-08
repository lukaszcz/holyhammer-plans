"""Pure accounting equivalence; native helper tests are prepared separately."""
from decimal import Decimal
from pathlib import Path
import sys
import unittest

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / 'private'))
import accounting


def event(at, kind, owner='main'):
    return dict(at=str(at), kind=kind, owner=owner)


def coalesced(events):
    ordinary = mask = 0
    last = excluded = total = Decimal(0)
    samples = begins = ends = charges = releases = 0
    for item in events:
        if item['owner'] != 'main':
            raise ValueError('nonmain boundary')
        kind = item['kind']
        sample = (kind.startswith('ordinary-') or kind == 'snapshot' or
                  kind == 'charge-begin' and mask == 0 or
                  kind == 'charge-end' and mask == 1)
        if sample:
            at = accounting.number(item['at'])
            if at < last:
                raise ValueError('nonmonotonic sample')
            if ordinary:
                total += at - last
                if not mask:
                    excluded += at - last
            last = at
            samples += 1
        if kind == 'ordinary-begin':
            ordinary += 1
            begins += 1
        elif kind == 'ordinary-end' and ordinary:
            ordinary -= 1
            ends += 1
        elif kind == 'charge-begin':
            mask += 1
            charges += 1
        elif kind == 'charge-end' and mask:
            mask -= 1
            releases += 1
        elif kind != 'snapshot':
            raise ValueError('unbalanced transition')
    if ordinary or mask:
        raise ValueError('outstanding scope')
    return excluded, total, (begins, ends, charges, releases), samples


class CoalescingTests(unittest.TestCase):
    def compare(self, kinds):
        events = [event(n, kind) for n, kind in enumerate(kinds)]
        events.append(event(len(events), 'snapshot'))
        excluded, ordinary, counts, samples = coalesced(events)
        self.assertEqual(excluded, accounting.union(events))
        plain = [e for e in events if not e['kind'].startswith('charge-')]
        self.assertEqual(ordinary, accounting.union(plain))
        self.assertEqual(counts, tuple(kinds.count(k) for k in
                         ('ordinary-begin', 'ordinary-end',
                          'charge-begin', 'charge-end')))
        return samples

    def test_nested_masks_reduce_samples_preserve_all_scope_counts(self):
        kinds = ['ordinary-begin', 'charge-begin', 'charge-begin',
                 'charge-end', 'charge-end', 'ordinary-end']
        self.assertEqual(self.compare(kinds), 5)

    def test_ordinary_transitions_inside_masks_are_always_sampled(self):
        kinds = ['charge-begin', 'ordinary-begin', 'charge-begin',
                 'ordinary-begin', 'ordinary-end', 'charge-end',
                 'ordinary-end', 'charge-end']
        self.assertEqual(self.compare(kinds), 7)

    def test_mask_outside_ordinary_and_nested_plain_ordinary(self):
        self.assertEqual(self.compare(['charge-begin', 'charge-begin',
                                      'charge-end', 'charge-end']), 3)
        self.assertEqual(self.compare(['ordinary-begin', 'ordinary-begin',
                                      'ordinary-end', 'ordinary-end']), 5)

    def test_all_balanced_interleavings_to_eight_transitions(self):
        cases = 0
        def walk(prefix, ordinary, mask):
            nonlocal cases
            if not ordinary and not mask:
                self.compare(prefix)
                cases += 1
            if len(prefix) == 8:
                return
            if ordinary < 3:
                walk(prefix + ['ordinary-begin'], ordinary + 1, mask)
            if mask < 3:
                walk(prefix + ['charge-begin'], ordinary, mask + 1)
            if ordinary:
                walk(prefix + ['ordinary-end'], ordinary - 1, mask)
            if mask:
                walk(prefix + ['charge-end'], ordinary, mask - 1)
        walk([], 0, 0)
        self.assertEqual(cases, 669)

    def test_nonmain_rejected_even_at_unsampled_nested_boundary(self):
        events = [event(0, 'charge-begin'),
                  event(1, 'charge-begin', 'worker')]
        with self.assertRaises(ValueError):
            coalesced(events)

    def test_actual_helper_and_private_generator_use_exact_changed_clock(self):
        import cursor_instrument
        root = Path('/home/lukasz/work/HOL/worktrees/holyhammer/'
                    '.agent-files/task18-lifecycle')
        actual = (HERE / 'private/instrumentation/clock.sml').read_text()
        helper = (HERE / 'selftest.sml').read_text()
        self.assertIn(actual, helper)
        self.assertIn((HERE / 'test-common-guard.sml').read_text(), helper)
        generated = cursor_instrument.generate(root)
        self.assertIn(actual, generated['quse.sml'])
        self.assertEqual(len(generated), 13)

    def test_change_is_only_entry_exit_sampling_and_main_guard(self):
        actual = (HERE / 'private/instrumentation/clock.sml').read_text()
        helper = '''(* A positive mask stays charged across nested charge boundaries. Check
   ownership there without sampling an unchanged accounting predicate. *)
fun benchmark_require_main () =
  if benchmark_is_main () then ()
  else (benchmark_valid := false;
        raise Fail "concurrent/nonmonotonic benchmark clock")
'''
        old = actual.replace(helper, '')
        old = old.replace(
            '    val _ = if ordinary orelse !benchmark_mask=0 then benchmark_tick ()\n'
            '            else benchmark_require_main ()\n',
            '    val _ = benchmark_tick ()\n')
        old = old.replace(
            '    val closed = (Result\n'
            '      (if ordinary orelse !benchmark_mask=1 then finish_tick ()\n'
            '       else benchmark_require_main ()) handle exn =>\n',
            '    val closed = (Result (finish_tick ()) handle exn =>\n')
        self.assertEqual(old, (HERE / 'base-clock.sml').read_text())


if __name__ == '__main__':
    unittest.main()
