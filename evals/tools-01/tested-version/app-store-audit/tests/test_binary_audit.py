import plistlib
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'scripts'))
import binary_audit


class BinaryAuditTests(unittest.TestCase):
    def audit(self, references, info=None, manifest=None):
        with tempfile.TemporaryDirectory() as temp:
            app = Path(temp) / 'A.app'
            app.mkdir()
            base = {'CFBundleExecutable': 'A', 'UILaunchScreen': {}, 'CFBundleIcons': {},
                    'UIApplicationSceneManifest': {}, 'ITSAppUsesNonExemptEncryption': False}
            (app / 'Info.plist').write_bytes(plistlib.dumps({**base, **(info or {})}))
            (app / 'A').write_bytes(b'')
            if manifest is not None:
                (app / 'PrivacyInfo.xcprivacy').write_bytes(plistlib.dumps({'NSPrivacyAccessedAPITypes': manifest}))
            with mock.patch.object(binary_audit, 'references', return_value=set(references)):
                return [(f['severity'], f['item']) for f in binary_audit.audit(app)['findings']]

    def test_declared_api_and_usage_string_pass(self):
        manifest = [{'NSPrivacyAccessedAPIType': binary_audit.PREFIX + 'UserDefaults',
                     'NSPrivacyAccessedAPITypeReasons': ['CA92.1']}]
        self.assertEqual(self.audit(['OBJC_CLASS_$_NSUserDefaults', 'requestWhenInUseAuthorization'],
                                    {'NSLocationWhenInUseUsageDescription': 'Find shops.'}, manifest), [])

    def test_undeclared_api_and_missing_string(self):
        found = self.audit(['systemUptime', 'evaluatePolicy:localizedReason:reply:'])
        self.assertIn(('error', binary_audit.PREFIX + 'SystemBootTime'), found)
        self.assertIn(('error', 'NSFaceIDUsageDescription'), found)

    def test_wrong_reason_code(self):
        manifest = [{'NSPrivacyAccessedAPIType': binary_audit.PREFIX + 'DiskSpace',
                     'NSPrivacyAccessedAPITypeReasons': ['CA92.1']}]
        self.assertEqual(self.audit([], manifest=manifest), [('error', binary_audit.PREFIX + 'DiskSpace')])


if __name__ == '__main__':
    unittest.main()
