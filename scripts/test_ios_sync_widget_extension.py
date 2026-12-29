#!/usr/bin/env python3
"""Unit tests for scripts/ios_sync_widget_extension.py."""

from __future__ import annotations

from contextlib import redirect_stderr, redirect_stdout
import io
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys
import tempfile
import unittest

# Gene - Dec, 29, 2026: cover widget extension CI signing keep and fallback stripping
SCRIPTS_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPTS_DIR.parent
REAL_PBXPROJ = REPO_ROOT / "ios" / "Runner.xcodeproj" / "project.pbxproj"
REAL_ENTITLEMENTS = REPO_ROOT / "ios" / "Runner" / "Runner.entitlements"

if str(SCRIPTS_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPTS_DIR))

import ios_sync_widget_extension  # noqa: E402

MAIN_BUNDLE_ID = "dev.genexis.offlinebible"
WIDGET_BUNDLE_ID = "dev.genexis.offlinebible.VerseWidget"
APP_GROUP_ID = "group.dev.genexis.offlinebible"


def _write_plist(path: Path, data: dict) -> None:
    with path.open("wb") as fh:
        plistlib.dump(data, fh, fmt=plistlib.FMT_XML)


def _sample_export_options(include_widget: bool = False) -> dict:
    profiles = {
        MAIN_BUNDLE_ID: "Synthetic Main App Dist Profile",
    }
    if include_widget:
        profiles[WIDGET_BUNDLE_ID] = "Stale Widget Dist Profile"
    return {
        "method": "app-store-connect",
        "teamID": "FAKE123456",
        "signingStyle": "manual",
        "destination": "export",
        "provisioningProfiles": profiles,
        "manageAppVersionAndBuildNumber": False,
        "stripSwiftSymbols": True,
        "uploadSymbols": True,
    }


def _main_profile_plist(include_app_group: bool) -> dict:
    entitlements: dict[str, object] = {
        "application-identifier": f"FAKE123456.{MAIN_BUNDLE_ID}",
    }
    if include_app_group:
        entitlements["com.apple.security.application-groups"] = [APP_GROUP_ID]
    return {
        "Name": "Synthetic Main App Dist Profile",
        "TeamIdentifier": ["FAKE123456"],
        "Entitlements": entitlements,
    }


def _widget_profile_plist(bundle_id: str = WIDGET_BUNDLE_ID) -> dict:
    return {
        "Name": "Synthetic VerseWidget Dist Profile",
        "TeamIdentifier": ["FAKE123456"],
        "Entitlements": {
            "application-identifier": f"FAKE123456.{bundle_id}",
            "com.apple.security.application-groups": [APP_GROUP_ID],
        },
    }


class SyncWidgetExtensionTests(unittest.TestCase):
    def test_keeps_widget_and_maps_both_profiles_when_app_group_supported(
        self,
    ) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            pbxproj = root / "project.pbxproj"
            export_options = root / "ExportOptions.plist"
            entitlements = root / "Runner.entitlements"
            main_plist = root / "main.plist"
            widget_plist = root / "widget.plist"

            shutil.copy2(REAL_PBXPROJ, pbxproj)
            shutil.copy2(REAL_ENTITLEMENTS, entitlements)
            original_pbx = pbxproj.read_text(encoding="utf-8")
            _write_plist(export_options, _sample_export_options())
            _write_plist(main_plist, _main_profile_plist(include_app_group=True))
            _write_plist(widget_plist, _widget_profile_plist())

            out = io.StringIO()
            with redirect_stdout(out):
                code = ios_sync_widget_extension.main([
                    "--pbxproj",
                    str(pbxproj),
                    "--export-options",
                    str(export_options),
                    "--entitlements",
                    str(entitlements),
                    "--main-profile-plist",
                    str(main_plist),
                    "--widget-profile-plist",
                    str(widget_plist),
                ])

            self.assertEqual(code, 0)
            stdout_text = out.getvalue()
            self.assertNotIn("::warning::", stdout_text)
            self.assertNotIn("FAKE123456", stdout_text)
            self.assertEqual(pbxproj.read_text(encoding="utf-8"), original_pbx)

            with export_options.open("rb") as fh:
                updated_export = plistlib.load(fh)
            self.assertEqual(
                updated_export["provisioningProfiles"],
                {
                    MAIN_BUNDLE_ID: "Synthetic Main App Dist Profile",
                    WIDGET_BUNDLE_ID: "Synthetic VerseWidget Dist Profile",
                },
            )

    def test_strips_widget_when_widget_profile_missing_or_empty(self) -> None:
        for use_empty_file in (False, True):
            with self.subTest(use_empty_file=use_empty_file):
                with tempfile.TemporaryDirectory() as tmp:
                    root = Path(tmp)
                    pbxproj = root / "project.pbxproj"
                    export_options = root / "ExportOptions.plist"
                    entitlements = root / "Runner.entitlements"
                    main_plist = root / "main.plist"

                    shutil.copy2(REAL_PBXPROJ, pbxproj)
                    shutil.copy2(REAL_ENTITLEMENTS, entitlements)
                    _write_plist(
                        export_options,
                        _sample_export_options(include_widget=True),
                    )
                    _write_plist(
                        main_plist,
                        _main_profile_plist(include_app_group=True),
                    )

                    argv = [
                        "--pbxproj",
                        str(pbxproj),
                        "--export-options",
                        str(export_options),
                        "--entitlements",
                        str(entitlements),
                        "--main-profile-plist",
                        str(main_plist),
                    ]
                    if use_empty_file:
                        empty_widget = root / "empty.mobileprovision"
                        empty_widget.write_bytes(b"")
                        argv.extend(["--widget-profile", str(empty_widget)])

                    out = io.StringIO()
                    with redirect_stdout(out):
                        code = ios_sync_widget_extension.main(argv)

                    self.assertEqual(code, 0)
                    stdout_text = out.getvalue()
                    self.assertIn("::warning::", stdout_text)
                    self.assertIn(
                        "BUILD_WIDGET_PROVISION_PROFILE_BASE64", stdout_text
                    )

                    stripped = pbxproj.read_text(encoding="utf-8")
                    self.assertNotIn(
                        "398CEC9B7DBB333DFB3BD679 /* Embed Foundation Extensions */,",
                        stripped,
                    )
                    self.assertNotIn(
                        "4F3E4069199883091B4BC299 /* PBXTargetDependency */,",
                        stripped,
                    )
                    # Main profile supports App Group, so Runner entitlements stay
                    self.assertIn(
                        "CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;",
                        stripped,
                    )

                    with export_options.open("rb") as fh:
                        updated_export = plistlib.load(fh)
                    self.assertEqual(
                        updated_export["provisioningProfiles"],
                        {MAIN_BUNDLE_ID: "Synthetic Main App Dist Profile"},
                    )

                    if shutil.which("plutil"):
                        lint = subprocess.run(
                            ["plutil", "-lint", str(pbxproj)],
                            capture_output=True,
                            text=True,
                            check=False,
                        )
                        self.assertEqual(
                            lint.returncode, 0, msg=lint.stdout + lint.stderr
                        )

    def test_strips_widget_and_runner_entitlements_when_main_profile_lacks_app_group(
        self,
    ) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            pbxproj = root / "project.pbxproj"
            export_options = root / "ExportOptions.plist"
            entitlements = root / "Runner.entitlements"
            main_plist = root / "main.plist"
            widget_plist = root / "widget.plist"

            shutil.copy2(REAL_PBXPROJ, pbxproj)
            shutil.copy2(REAL_ENTITLEMENTS, entitlements)
            _write_plist(
                export_options, _sample_export_options(include_widget=True)
            )
            _write_plist(main_plist, _main_profile_plist(include_app_group=False))
            _write_plist(widget_plist, _widget_profile_plist())

            out = io.StringIO()
            with redirect_stdout(out):
                code = ios_sync_widget_extension.main([
                    "--pbxproj",
                    str(pbxproj),
                    "--export-options",
                    str(export_options),
                    "--entitlements",
                    str(entitlements),
                    "--main-profile-plist",
                    str(main_plist),
                    "--widget-profile-plist",
                    str(widget_plist),
                ])

            self.assertEqual(code, 0)
            stdout_text = out.getvalue()
            self.assertIn("::warning::", stdout_text)
            self.assertIn(APP_GROUP_ID, stdout_text)
            self.assertIn("BUILD_PROVISION_PROFILE_BASE64", stdout_text)
            self.assertNotIn("FAKE123456", stdout_text)

            stripped = pbxproj.read_text(encoding="utf-8")
            self.assertNotIn(
                "398CEC9B7DBB333DFB3BD679 /* Embed Foundation Extensions */,",
                stripped,
            )
            self.assertNotIn(
                "4F3E4069199883091B4BC299 /* PBXTargetDependency */,",
                stripped,
            )
            self.assertNotIn(
                "CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;",
                stripped,
            )
            # Widget target entitlements setting stays intact in its own target block
            self.assertIn(
                "CODE_SIGN_ENTITLEMENTS = VerseWidgetExtension/VerseWidgetExtension.entitlements;",
                stripped,
            )

            with export_options.open("rb") as fh:
                updated_export = plistlib.load(fh)
            self.assertEqual(
                updated_export["provisioningProfiles"],
                {MAIN_BUNDLE_ID: "Synthetic Main App Dist Profile"},
            )

            if shutil.which("plutil"):
                lint = subprocess.run(
                    ["plutil", "-lint", str(pbxproj)],
                    capture_output=True,
                    text=True,
                    check=False,
                )
                self.assertEqual(
                    lint.returncode, 0, msg=lint.stdout + lint.stderr
                )

            # Second run is idempotent
            out_second = io.StringIO()
            with redirect_stdout(out_second):
                code_second = ios_sync_widget_extension.main([
                    "--pbxproj",
                    str(pbxproj),
                    "--export-options",
                    str(export_options),
                    "--entitlements",
                    str(entitlements),
                    "--main-profile-plist",
                    str(main_plist),
                    "--widget-profile-plist",
                    str(widget_plist),
                ])
            self.assertEqual(code_second, 0)
            self.assertEqual(pbxproj.read_text(encoding="utf-8"), stripped)

    def test_fails_when_widget_profile_bundle_id_does_not_match(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            pbxproj = root / "project.pbxproj"
            export_options = root / "ExportOptions.plist"
            entitlements = root / "Runner.entitlements"
            main_plist = root / "main.plist"
            widget_plist = root / "wrong_widget.plist"

            shutil.copy2(REAL_PBXPROJ, pbxproj)
            shutil.copy2(REAL_ENTITLEMENTS, entitlements)
            _write_plist(export_options, _sample_export_options())
            _write_plist(main_plist, _main_profile_plist(include_app_group=True))
            _write_plist(
                widget_plist, _widget_profile_plist(bundle_id=MAIN_BUNDLE_ID)
            )

            out = io.StringIO()
            err = io.StringIO()
            with redirect_stdout(out), redirect_stderr(err):
                code = ios_sync_widget_extension.main([
                    "--pbxproj",
                    str(pbxproj),
                    "--export-options",
                    str(export_options),
                    "--entitlements",
                    str(entitlements),
                    "--main-profile-plist",
                    str(main_plist),
                    "--widget-profile-plist",
                    str(widget_plist),
                ])

            self.assertNotEqual(code, 0)
            self.assertIn("does not match", err.getvalue())
            self.assertNotIn("FAKE123456", err.getvalue())


if __name__ == "__main__":
    unittest.main()
