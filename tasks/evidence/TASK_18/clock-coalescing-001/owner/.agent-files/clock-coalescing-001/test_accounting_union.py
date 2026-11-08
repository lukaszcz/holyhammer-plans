from decimal import Decimal
from pathlib import Path
import sys
import unittest
sys.path.insert(0, str(Path(__file__).resolve().parent / "private"))
import accounting as a

def event(at, kind, owner='main'):
    return dict(at=str(at), kind=kind, owner=owner)

class UnionTests(unittest.TestCase):
    def test_nested_ordinary_is_union_and_nested_masks_stay_charged(self):
        events = [event(1, 'ordinary-begin'), event(2, 'ordinary-begin'),
                  event(3, 'charge-begin'), event(4, 'ordinary-begin'),
                  event(5, 'charge-begin'), event(6, 'charge-end'),
                  event(7, 'ordinary-end'), event(8, 'charge-end'),
                  event(9, 'ordinary-end'), event(10, 'ordinary-end')]
        self.assertEqual(a.union(events), Decimal(4))

    def test_learning_restore_inside_import_hook_remains_charged(self):
        events = [event(0, 'ordinary-begin'), event(5, 'charge-begin'),
                  event(15, 'charge-end'), event(20, 'ordinary-end')]
        # 10s of ordinary import excluded, all 10s of restore retained.
        self.assertEqual(a.union(events), Decimal(10))
        # Method setup outside the import isn't even an ordinary event.
        events += [event(30, 'snapshot')]
        self.assertEqual(a.union(events), Decimal(10))

    def test_unbalanced_missing_nonmonotonic_and_concurrent_reject(self):
        for events in ([event(0, 'ordinary-end')],
                       [event(0, 'ordinary-begin')],
                       [event(0, 'charge-begin')],
                       [event(1, 'ordinary-begin'),
                        event(0, 'ordinary-end')],
                       [event(0, 'ordinary-begin'),
                        event(1, 'ordinary-end', 'worker')],
                       [event(0, 'exception')],
                       [event('NaN', 'snapshot')]):
            with self.subTest(events=events), self.assertRaises(ValueError):
                a.union(events)
