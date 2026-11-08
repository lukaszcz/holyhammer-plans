from pathlib import Path
import sys
import unittest

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE / 'instrumentation'))
import instrument

FIELDS = ('lookupVal', 'enterVal', 'allVal', 'lookupType', 'enterType',
          'allType', 'lookupFix', 'enterFix', 'allFix', 'lookupStruct',
          'enterStruct', 'allStruct', 'lookupSig', 'enterSig', 'allSig',
          'lookupFunct', 'enterFunct', 'allFunct')


class CallbackFailureTests(unittest.TestCase):
    def test_callbacks_are_gated_and_compile_and_thunk_are_checked(self):
        _, sml = instrument.quse(
            (ROOT / 'tools-poly/poly/quse.sig').read_text(),
            (ROOT / 'tools-poly/poly/quse.sml').read_text())
        self.assertIn('in callback read_chunk text end', sml)
        self.assertIn('NONE => read | SOME _ => callback read', sml)
        self.assertIn('fun before_callback f x = (flush (); callback f x)', sml)
        self.assertIn('| SOME _ => checked declaration end', sml)
        self.assertIn('checked work', sml)
        self.assertIn('SOME exn => PolyML.Exception.reraise exn', sml)
        for name in FIELDS:
            self.assertIn(name+'=before_callback (#'+name+' ns)', sml)
            self.assertIn(name+'=benchmark_mask (#'+name+' ns)', sml)
        self.assertIn('read_chunk=benchmark_mask (#read_chunk hooks)', sml)

    def test_real_reader_namespace_and_cleanup_regressions_remain(self):
        old = (HERE / 'quse-bulk-selftest.failed-002.sml').read_text()
        new = (ROOT / 'src/holyhammer/quse-bulk-selftest.sml').read_text()
        old_names = [line for line in old.splitlines() if 'val _ = check ' in line]
        self.assertEqual(len(old_names), 13)
        for line in old_names:
            self.assertIn(line, new)
        self.assertEqual(new.count('val _ = check '), 17)
        self.assertIn('!callbacks_after_failure=0', new)
        self.assertIn('failing_namespace false Interrupt', new)
        self.assertIn('failing_namespace true Interrupt', new)
        self.assertIn('val quse_bulk_fault_first = 17 and ', new)


if __name__ == '__main__':
    unittest.main()
