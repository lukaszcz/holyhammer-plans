from pathlib import Path
import unittest

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]


class SharedGuardTests(unittest.TestCase):
    def test_guard_is_shared_and_uses_the_unchanged_attribute_implementation(self):
        source = (ROOT / 'tools-poly/poly/quse.sml').read_text()
        baseline = (HERE / 'quse.sml.failed-002').read_text()
        def guard(text):
            return text.split("datatype 'a result =", 1)[1].split(
                'type passive_state =', 1)[0]
        self.assertEqual(guard(source), guard(baseline))
        self.assertIn('in uninterruptible transaction end', source)
        self.assertNotIn('fun bookkeeping', source)
        self.assertNotIn('transaction (fn f => f ())', source)
        self.assertIn('val _ = (beginPassive (); begun:=true)', source)
        self.assertIn('if !begun then (endPassive (); begun:=false)', source)

    def test_none_regressions_and_bounded_normal_harness_are_prepared(self):
        tests = (ROOT / 'src/holyhammer/quse-passive-selftest.sml').read_text()
        for mode in ('InterruptSynch', 'InterruptAsynch', 'InterruptAsynchOnce',
                     'InterruptDefer'):
            self.assertIn('PolyThread.Thread.' + mode, tests)
        self.assertIn('["normal","failure","interrupt","nested"]', tests)
        self.assertIn('same_passive initial following', tests)
        self.assertIn('same_passive successor_before successor_after', tests)
        self.assertIn('PolyThread.Thread.getAttributes ()=attributes', tests)
        hmake = (ROOT / 'src/holyhammer/Holmakefile').read_text()
        self.assertIn('ifdef POLY\nselftest.log: selftest.exe', hmake)
        recipe = hmake.split(
            'selftest.log: selftest.exe', 1)[1].split(
            '# Keep the large selector fixtures', 1)[0]
        poly_recipe, other_recipe = recipe.split('else\n', 1)
        legacy = (HERE / 'cursor-001-Holmakefile').read_text().split(
            'selftest.log: selftest.exe\n', 1)[1].split(
            '# Keep the large selector fixtures', 1)[0]
        self.assertEqual(other_recipe.split('endif', 1)[0].split(
            'selftest.log: selftest.exe\n', 1)[1], legacy.rstrip('\n')+'\n')
        self.assertIn('--gcthreads=1 --maxheap=4096 run', poly_recipe)
        self.assertIn('--holstate=$(protect $(HOLDIR)/bin/hol.state) selftest', poly_recipe)
        self.assertNotIn('./selftest.exe >', poly_recipe)


if __name__ == '__main__':
    unittest.main()
