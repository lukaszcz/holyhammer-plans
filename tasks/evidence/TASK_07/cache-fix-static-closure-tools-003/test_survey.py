import tempfile
import unittest
from pathlib import Path
import survey

class SurveyTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        root = Path(self.tmp.name).resolve()
        self.runtime, self.module, self.qualifier = (root / p for p in ('runtime', 'module', 'qualifier'))
        for p in (self.runtime, self.module, self.qualifier):
            (p / '.hol/objs').mkdir(parents=True)
        self.adapter = self.runtime / 'src/holyhammer/reference-direct'
        (self.adapter / '.hol/objs').mkdir(parents=True)
        hh = self.runtime / 'src/holyhammer'
        (hh / '.hol/objs').mkdir(parents=True)
        for name in ('hhSlice', 'hhDirectKnn'):
            self.make(hh, name)
        self.make(self.adapter, 'DirectReference')
        for name in ('mlFeature', 'mlThmData', 'mlNearestNeighbor'):
            self.make(self.module, name)
        for name in ('RunSelftest', 'Qualification', 'testutils', 'numLib'):
            self.make(self.qualifier, name)
        self.request = {'runtime': str(self.runtime), 'module_dir': str(self.module),
                        'qualifier_dir': str(self.qualifier), 'paths': [str(self.qualifier)],
                        'initial_loaded': [], 'callbacks': [str(self.module / 'mlFeature.sml')],
                        'adapter_target': str(self.adapter),
                        'dynamic_roots': [str(hh / 'hhSlice'), str(hh / 'hhDirectKnn'),
                                          str(self.adapter / 'DirectReference')]}
    def tearDown(self):
        self.tmp.cleanup()
    def make(self, directory, name):
        (directory / (name + '.sml')).write_text('source')
        (directory / '.hol/objs' / (name + '.ui')).write_text('')
        (directory / '.hol/objs' / (name + '.uo')).write_text(str(directory / (name + '.sml')) + '\n')
    def test_phases_and_callback(self):
        result = survey.survey(self.request)
        self.assertEqual(len(result['phases']), 8)
        self.assertIn(str(self.adapter / 'DirectReference.sml'), result['sources'])
        self.assertEqual(result['callbacks'][self.request['callbacks'][0]]['path'], self.request['callbacks'][0])
        self.assertIn(str(self.qualifier / 'numLib.sml'), result['sources'])
    def test_missing_ui_and_preloaded(self):
        (self.module / '.hol/objs/mlFeature.ui').unlink()
        with self.assertRaisesRegex(ValueError, 'missing descriptor'):
            survey.survey(self.request)
        self.make(self.module, 'mlFeature')
        self.request['initial_loaded'] = ['mlFeature']
        with self.assertRaisesRegex(ValueError, 'initially loaded'):
            survey.survey(self.request)
    def test_callback_and_symlink_escape(self):
        self.request['callbacks'] = [str(self.module / 'unseen.sml')]
        with self.assertRaisesRegex(ValueError, 'callback not in'):
            survey.survey(self.request)
        self.request['callbacks'] = []
        path = self.module / 'mlFeature.sml'
        path.unlink()
        path.symlink_to('/etc/passwd')
        with self.assertRaisesRegex(ValueError, 'outside roots'):
            survey.survey(self.request)
    def test_dynamic_uses_loaded_private_reference(self):
        path = self.runtime / 'src/holyhammer/.hol/objs/hhDirectKnn.uo'
        path.write_text(path.read_text() + str(self.runtime / 'missing/Reference') + '\n')
        result = survey.survey(self.request)
        self.assertEqual(result['phases'][-1]['name'], 'DirectReference')

    def test_ui_dependency_is_traversed(self):
        (self.module / '.hol/objs/mlFeature.ui').write_text('missingModule\n')
        with self.assertRaisesRegex(ValueError, 'missing descriptor'):
            survey.survey(self.request)
    def test_dynamic_root_and_preloaded_rejected(self):
        self.request['dynamic_roots'][0] = str(self.runtime / 'other' / 'hhSlice')
        with self.assertRaisesRegex(ValueError, 'dynamic roots'):
            survey.survey(self.request)
        self.request['dynamic_roots'][0] = str(self.runtime / 'src/holyhammer/hhSlice')
        self.request['adapter_target'] = str(self.module)
        with self.assertRaisesRegex(ValueError, 'adapter target'):
            survey.survey(self.request)
        self.request['adapter_target'] = str(self.adapter)
        self.request['initial_loaded'] = ['hhDirectKnn']
        with self.assertRaisesRegex(ValueError, 'initially loaded'):
            survey.survey(self.request)

    def test_wrong_path_and_overlap(self):
        self.request['paths'] = [str(self.runtime)]
        with self.assertRaisesRegex(ValueError, 'provider path'):
            survey.survey(self.request)
        self.request['paths'] = [str(self.qualifier)]
        self.request['module_dir'] = str(self.runtime)
        with self.assertRaisesRegex(ValueError, 'overlap'):
            survey.survey(self.request)

if __name__ == '__main__':
    unittest.main()
