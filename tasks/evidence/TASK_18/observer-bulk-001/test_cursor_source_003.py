from pathlib import Path
import unittest
import cursor_instrument as instrument

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
FIELDS = ('lookupVal', 'enterVal', 'allVal', 'lookupType', 'enterType',
          'allType', 'lookupFix', 'enterFix', 'allFix', 'lookupStruct',
          'enterStruct', 'allStruct', 'lookupSig', 'enterSig', 'allSig',
          'lookupFunct', 'enterFunct', 'allFunct')


class CursorSourceTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.product = (ROOT / 'tools-poly/poly/quse.sml').read_text()
        cls.holsource = (ROOT / 'tools/parsing/HOLSource.sml').read_text()
        cls.sig, cls.quse = instrument.quse(
            (ROOT / 'tools-poly/poly/quse.sig').read_text(), cls.product)

    def test_normal_char_body_is_identical_and_cursor_has_no_per_char_work(self):
        baseline = (HERE / 'cursor-base-HOLSource.sml').read_text()
        def char_body(text):
            return text.split('  fun doit () =', 1)[1].split('  fun eof ()', 1)[0]
        self.assertEqual(char_body(self.holsource), char_body(baseline))
        self.assertNotIn('work', char_body(self.holsource))
        branch = self.product.split('Cursor {attach,drain,...}', 1)[1]
        branch = branch.split('| Plain _ =>', 1)[0]
        self.assertIn('(infn,drain)', branch)
        self.assertNotIn('Array', branch)
        self.assertNotIn('raw_callback infn', branch)

    def test_all_observer_adapter_allocations_and_callbacks_have_coarse_seams(self):
        for name in ('source_setup', 'source_work', 'source_fallback'):
            self.assertIn('fun '+name+' f x = benchmark_charge (fn () => f x)',
                          self.quse)
        self.assertIn('source_setup make_observed h', self.product)
        self.assertIn('val unit_work = source_work invoke_work', self.product)
        self.assertIn('fun invoke x = (drain (); raw_callback f x)', self.product)
        self.assertIn('in source_work invoke end', self.product)
        for field in FIELDS:
            self.assertIn(field+'=before_callback (#'+field+' ns)', self.quse)
        self.assertIn('val mark = source_work mark', self.product)
        self.assertIn('val finish = source_work finish', self.product)
        self.assertIn('source_work violation ()', self.product)
        self.assertNotIn('benchmark_observer', self.quse)
        self.assertNotIn('benchmark_namespace', self.quse)
        self.assertIn('val advance = fn () => work advance', self.holsource)
        self.assertIn('before_advance:=advance', self.holsource)
        self.assertIn('val drain = fn () => work drain_current', self.holsource)
        self.assertIn('on_drain:=drain', self.holsource)

    def test_parser_compiler_stay_ordinary_and_fallback_is_wholly_conservative(self):
        self.assertIn('source_work Result (f ())', self.product)
        self.assertIn('source_work release_checked result', self.product)
        self.assertNotIn('source_work (fn () => compiler', self.product)
        self.assertIn('source_fallback (fn () => use_reader_core', self.product)
        self.assertIn('HOLSource.fileToSourceReader', self.product)
        self.assertIn('HOLSource.streamToSourceReader', self.product)
        self.assertNotIn('HOLSource.fileToReader', self.product)
        self.assertNotIn('HOLSource.streamToReader', self.product)
        self.assertIn('let val next=read ()', self.holsource)
        self.assertIn('fun change_span () = (commit_span (); consumed:=0)', self.holsource)
        self.assertIn('fun advance () = (drain_current (); protect change_span)', self.holsource)
        self.assertIn('handle exn => (busy:=false; raise exn))', self.holsource)
        self.assertIn('on_error:=report', self.holsource)
        self.assertIn('poisoned:=SOME exn', self.holsource)
        observer = instrument.base.observer(
            (ROOT / 'src/holyhammer/hhGlobalObserver.sml').read_text())
        for name in ('read_char', 'read_chunk'):
            self.assertIn('val '+name+' = benchmark_track '+name+'_impl', observer)

    def test_first_cause_and_native_regressions_remain_and_seam_drift_fails_closed(self):
        self.assertIn('SOME exn => PolyML.Exception.reraise exn', self.product)
        self.assertIn('in checked declaration end', self.product)
        self.assertIn('val drained = (Result (drain ()) handle exn => Raised exn)', self.product)
        self.assertIn('Result (#end_command h primary)', self.product)
        self.assertIn('protect=source_transition', self.product)
        self.assertIn('fun invoke_work f = raw_callback f ()', self.product)
        tests = (ROOT / 'src/holyhammer/quse-bulk-selftest.sml').read_text()
        self.assertEqual(tests.count('val _ = check '), 17)
        self.assertIn('!callbacks_after_failure=0', tests)
        self.assertIn('failing_namespace true Interrupt', tests)
        with self.assertRaises(ValueError):
            instrument.quse((ROOT / 'tools-poly/poly/quse.sig').read_text(),
                self.product.replace('fun source_setup f x = f x',
                                     'fun changed_setup f x = f x'))


if __name__ == '__main__':
    unittest.main()
