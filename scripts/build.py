#!/usr/bin/env python3
"""Build and verify a local Passmin app from public sources. Running scripts/build.py without arguments builds the Source edition."""
import argparse
import os
from pathlib import Path
import plistlib
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def build_app(source, edition):
    """Keep Xcode's modules and debug symbols out of the finished app folder."""
    project = source / "Passmin.xcodeproj"
    products = ROOT / ".build" / "Xcode" / edition
    products.mkdir(parents=True, exist_ok=True)
    configuration = "AppStore" if edition == "App Store" else "Release"
    flags = []
    if edition == "Unlocked":
        flags.append("SWIFT_ACTIVE_COMPILATION_CONDITIONS=PASSMIN_LOCAL_BUILD")
    os.environ.setdefault("DEVELOPER_DIR", "/Applications/Xcode.app/Contents/Developer")
    subprocess.run([
        "xcodebuild", "-quiet", "-project", str(project), "-scheme", "Passmin",
        "-configuration", configuration, "-destination", "generic/platform=macOS",
        "-derivedDataPath", str(products), f"CONFIGURATION_BUILD_DIR={products}/Products",
        "CODE_SIGN_IDENTITY=-", "CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO", *flags, "build",
    ], check=True)
    app = products / "Products/Passmin.app"
    subprocess.run(["codesign", "--verify", "--all-architectures", "--deep", "--strict", app], check=True)
    resources = app / "Contents/Resources"
    for original in [ROOT / "PRIVACY.md", ROOT / "Sources/PassminApp/Resources/PassminIcon.icns",
                     ROOT / "Sources/PassminApp/Resources/eff_large_wordlist.txt"]:
        subprocess.run(["cmp", original, resources / original.name], check=True)
    info = plistlib.loads((app / "Contents/Info.plist").read_bytes())
    if info["CFBundleIdentifier"] != "tools.min.passmin":
        raise ValueError("Unexpected Passmin bundle identifier")
    subprocess.run(["lipo", "-archs", app / "Contents/MacOS/PassminApp"], check=True)

    output = ROOT / "build" / edition / app.name
    output.parent.mkdir(parents=True, exist_ok=True)
    if output.is_symlink() or (output.exists() and not (output / "Contents/Info.plist").is_file()):
        raise ValueError(f"Refusing to replace a non-app at {output}")
    with tempfile.TemporaryDirectory(dir=products) as folder:
        previous = Path(folder) / app.name
        if output.exists():
            output.rename(previous)
        try:
            app.rename(output)
        except OSError:
            if previous.exists():
                previous.rename(output)
            raise
    # Mark the app and its parent folders with the build completion time.
    for item in (output, output.parent, output.parent.parent):
        item.touch()
    print(output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--app-store", action="store_true", help="build the local App Store edition from public sources")
    build_app(ROOT, "App Store" if parser.parse_args().app_store else "Source")
