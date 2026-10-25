"""Formatting and public no-work guards; native coverage is retained separately."""
from pathlib import Path
import os
import tempfile
import unittest

import controller as c

HERE = Path(__file__).resolve().parent


class DriverTests(unittest.TestCase):
    def test_capture_counter_uses_actual_intinf_type(self):
        text = (HERE / 'candidate.sml.in').read_text()
        self.assertIn('IntInf.toString captures_preimport', text)
        self.assertIn('IntInf.toString (hhNBData.capture_count ())', text)
        self.assertNotIn('Int.toString captures_preimport', text)
        self.assertNotIn('Int.toString (hhNBData.capture_count ())', text)

    def test_public_calls_and_no_ordinary_diagnostic_acquisition(self):
        text = (HERE / 'candidate.sml.in').read_text()
        self.assertEqual(text.count('H.hh_learning_load requests checkpoint'), 1)
        self.assertEqual(text.count('H.select_current requests goal'), 1)
        self.assertIn('List.tabulate (20,fn i => i)', text)
        start = text.index('val _ = if learned then let')
        end = text.index('val clocks_end =', start)
        learned_only = text[start:end]
        for seam in ('H.hh_learning_info ()', 'H.hh_learning_state ()'):
            self.assertEqual(text.count(seam), 1)
            self.assertIn(seam, learned_only)
        self.assertNotIn('H.nb_library', text)
        self.assertNotIn('H.nb_model', text)
        self.assertIn('captures_before=0 andalso hhNBData.capture_count ()=0',
                      learned_only)
        self.assertIn('H.LearningSkipped => not learned', text)
        # No selector result cache, warm-up, hidden reset/save or GC call.
        for forbidden in ('PolyML.fullGC', 'H.hh_learning_save',
                          'H.hh_learning_reset', 'H.nb_set_delta'):
            self.assertNotIn(forbidden, text)

    def test_immutable_links_are_checked_never_live_inputs(self):
        with tempfile.TemporaryDirectory() as t:
            root = Path(t) / '.agent-files'
            root.mkdir()
            live, donor = root / 'live', root / 'immutable'
            live.write_bytes(b'fixed')
            donor.write_bytes(b'fixed')
            identity = c.sha(live)
            copy = root / 'copy'
            c.retain_asset(live, copy, identity)
            self.assertFalse(os.path.samefile(live, copy))
            linked = root / 'linked'
            c.retain_asset(live, linked, identity, donor)
            self.assertTrue(os.path.samefile(donor, linked))
            self.assertFalse(os.path.samefile(live, linked))
            donor.chmod(0o600)
            with self.assertRaises(ValueError):
                c.retain_asset(live, root / 'bad-mode', identity, donor)
            donor.chmod(live.stat().st_mode)
            donor.write_bytes(b'drift')
            with self.assertRaises(ValueError):
                c.retain_asset(live, root / 'bad-bytes', identity, donor)


if __name__ == '__main__':
    unittest.main()
