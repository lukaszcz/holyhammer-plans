from pathlib import Path
import unittest
import instrument

ROOT = Path(__file__).resolve().parents[3]
FIELDS = ('lookupVal', 'enterVal', 'allVal', 'lookupType', 'enterType',
          'allType', 'lookupFix', 'enterFix', 'allFix', 'lookupStruct',
          'enterStruct', 'allStruct', 'lookupSig', 'enterSig', 'allSig',
          'lookupFunct', 'enterFunct', 'allFunct')


class BulkInstrumentTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        sig, sml = instrument.quse(
            (ROOT / 'tools-poly/poly/quse.sig').read_text(),
            (ROOT / 'tools-poly/poly/quse.sml').read_text())
        cls.generated = {'quse.sig': sig, 'quse.sml': sml,
            'hhGlobalObserver.sml': instrument.observer(
                (ROOT / 'src/holyhammer/hhGlobalObserver.sml').read_text())}

    def test_chunk_and_retained_repl_callbacks_are_both_masked(self):
        q = self.generated['quse.sml']
        observer = self.generated['hhGlobalObserver.sml']
        self.assertIn('read_chunk=benchmark_mask (#read_chunk hooks)', q)
        self.assertNotIn('#read_char hooks', q)
        for callback in ('read_chunk', 'read_char'):
            self.assertIn('val ' + callback + ' = benchmark_track ' +
                          callback + '_impl', observer)
        self.assertIn('QUse.benchmark_charge', observer)
        self.assertIn('hhPostColdMonotonic.now ()', q)

    def test_every_namespace_callback_remains_masked_and_flushes_first(self):
        q = self.generated['quse.sml']
        for field in FIELDS:
            self.assertIn(field + '=benchmark_mask (#' + field + ' ns)', q)
            self.assertIn(field + '=before_callback (#' + field + ' ns)', q)
        self.assertIn('fun before_callback f x = (flush (); f x)', q)
        self.assertIn('PolyThread.Thread.benchmark_no_children ()', q)

    def test_new_callback_source_seam_fails_closed_if_changed(self):
        text = (ROOT / 'src/holyhammer/hhGlobalObserver.sml').read_text()
        with self.assertRaises(ValueError):
            instrument.observer(text.replace('fun read_chunk text =',
                                             'fun changed_chunk text ='))
        with self.assertRaises(ValueError):
            instrument.quse('unrecognized signature', 'unrecognized source')

    def test_open_failures_use_the_same_once_masked_operation_bundle(self):
        q = self.generated['quse.sml']
        self.assertEqual(q.count('val hooks = Option.map benchmark_observer'), 1)
        self.assertIn('fun reject_open (hooks : observer option)', q)
        self.assertNotIn('benchmark_mask violation ()', q)
        self.assertNotIn('end handle exn => reject_open', q)
        self.assertIn('fun fail () = uninterruptible', q)
        self.assertIn('if !reported then () else', q)
        self.assertIn('(fail () handle _ => ()); (cleanup () handle _ => ())', q)


if __name__ == '__main__':
    unittest.main()
