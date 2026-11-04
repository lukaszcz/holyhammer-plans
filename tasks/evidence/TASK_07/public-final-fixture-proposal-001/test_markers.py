#!/usr/bin/env python3
import types
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
MARKERS = types.ModuleType('markers')
MARKERS.__file__ = str(HERE / 'markers.py')
exec(compile((HERE / 'markers.py').read_bytes(), MARKERS.__file__, 'exec'),
     MARKERS.__dict__)


class MarkerTests(unittest.TestCase):
    def test_required_markers_and_order(self):
        rows = [MARKERS.ZERO] + [f'TASK07 positive control: {key}'
                                for key in MARKERS.KEYS] + [MARKERS.DONE]
        MARKERS.validate('\n'.join(rows))
        for index in range(len(rows)):
            with self.subTest(missing=index), self.assertRaises(ValueError):
                MARKERS.validate('\n'.join(rows[:index] + rows[index + 1:]))
        with self.assertRaises(ValueError):
            MARKERS.validate('\n'.join(rows + [rows[1]]))
        with self.assertRaises(ValueError):
            MARKERS.validate('\n'.join(rows[1:] + rows[:1]))


if __name__ == '__main__':
    unittest.main()
