"""Validate the actual packaged app rather than the source plist."""
import pathlib
import plistlib
import sys
import zipfile

def validate(path):
    with zipfile.ZipFile(path) as ipa:
        info_path = next(n for n in ipa.namelist() if n.startswith("Payload/") and n.endswith(".app/Info.plist"))
        info = plistlib.loads(ipa.read(info_path))
        for key in ("CFBundleDisplayName", "NSMicrophoneUsageDescription", "NSSpeechRecognitionUsageDescription"):
            if not info.get(key):
                raise ValueError(f"Packaged app is missing required metadata {key}")
        if info.get("DTPlatformName") != "iphoneos":
            raise ValueError("Expected iPhone device build")
        binary_path = info_path.rsplit("/", 1)[0] + "/" + info["CFBundleExecutable"]
        binary = ipa.read(binary_path)
        if binary[:4] not in (bytes.fromhex("cffaedfe"), bytes.fromhex("cafebabe")):
            raise ValueError("App executable is not Mach-O")
        return info

if __name__ == "__main__":
    info = validate(pathlib.Path(sys.argv[1]))
    print("IPA validated with microphone and Speech privacy declarations for", info["CFBundleDisplayName"])
