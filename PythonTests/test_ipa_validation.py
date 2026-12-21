import importlib.util
import pathlib
import plistlib
import tempfile
import unittest
import zipfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("validate_ipa", ROOT / "scripts" / "validate-ipa.py")
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)

class IPAValidationTests(unittest.TestCase):
    def info(self):
        return {"CFBundleDisplayName": "Headphone AI", "CFBundleExecutable": "HeadphoneAI",
                "NSMicrophoneUsageDescription": "Record a question", "NSSpeechRecognitionUsageDescription": "Transcribe a question",
                "DTPlatformName": "iphoneos"}

    def artifact(self, path, info):
        with zipfile.ZipFile(path, "w") as archive:
            archive.writestr("Payload/HeadphoneAI.app/Info.plist", plistlib.dumps(info))
            archive.writestr("Payload/HeadphoneAI.app/HeadphoneAI", bytes.fromhex("cffaedfe") + b"fixture")

    def test_missing_microphone_permission_is_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            info = self.info()
            del info["NSMicrophoneUsageDescription"]
            path = pathlib.Path(directory) / "app.ipa"
            self.artifact(path, info)
            with self.assertRaisesRegex(ValueError, "NSMicrophoneUsageDescription"):
                module.validate(path)

    def test_missing_speech_permission_is_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            info = self.info()
            del info["NSSpeechRecognitionUsageDescription"]
            path = pathlib.Path(directory) / "app.ipa"
            self.artifact(path, info)
            with self.assertRaisesRegex(ValueError, "NSSpeechRecognitionUsageDescription"):
                module.validate(path)

    def test_valid_metadata_is_preserved(self):
        with tempfile.TemporaryDirectory() as directory:
            path = pathlib.Path(directory) / "app.ipa"
            self.artifact(path, self.info())
            self.assertEqual(module.validate(path)["CFBundleDisplayName"], "Headphone AI")

    def test_simulator_build_is_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            info = self.info()
            info["DTPlatformName"] = "iphonesimulator"
            path = pathlib.Path(directory) / "app.ipa"
            self.artifact(path, info)
            with self.assertRaisesRegex(ValueError, "iPhone device"):
                module.validate(path)
