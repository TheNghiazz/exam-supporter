import importlib.util
import pathlib
import unittest
from datetime import datetime, timedelta

ROOT = pathlib.Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("prepare_signing", ROOT / "scripts" / "prepare-signing.py")
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)

class SigningProfileTests(unittest.TestCase):
    def profile(self):
        return {"UUID": "test-profile", "Name": "Personal", "TeamIdentifier": ["TEAM123"],
                "ExpirationDate": datetime.now() + timedelta(days=10),
                "Entitlements": {"application-identifier": "TEAM123.vn.personal.headphoneai", "get-task-allow": False},
                "ProvisionedDevices": ["test-device"]}

    def test_ad_hoc_derives_bundle_and_team(self):
        result = module.metadata(self.profile())
        self.assertEqual(result["bundle_id"], "vn.personal.headphoneai")
        self.assertEqual(result["team"], "TEAM123")
        self.assertEqual(result["method"], "release-testing")

    def test_development_profile_changes_export_method(self):
        profile = self.profile()
        profile["Entitlements"]["get-task-allow"] = True
        self.assertEqual(module.metadata(profile)["method"], "debugging")

    def test_expired_profile_rejected(self):
        profile = self.profile()
        profile["ExpirationDate"] = datetime.now() - timedelta(days=1)
        with self.assertRaises(ValueError):
            module.metadata(profile)

    def test_wildcard_requires_explicit_bundle(self):
        profile = self.profile()
        profile["Entitlements"]["application-identifier"] = "TEAM123.*"
        with self.assertRaises(ValueError):
            module.metadata(profile)
        self.assertEqual(module.metadata(profile, "vn.personal.headphoneai")["bundle_id"], "vn.personal.headphoneai")

    def test_mismatched_bundle_rejected(self):
        with self.assertRaises(ValueError):
            module.metadata(self.profile(), "vn.other.app")

    def test_enterprise_and_app_store_are_distinguished(self):
        profile = self.profile()
        del profile["ProvisionedDevices"]
        profile["ProvisionsAllDevices"] = True
        self.assertEqual(module.metadata(profile)["method"], "enterprise")
        del profile["ProvisionsAllDevices"]
        self.assertEqual(module.metadata(profile)["method"], "app-store-connect")

if __name__ == "__main__":
    unittest.main()
