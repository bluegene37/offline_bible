#!/usr/bin/env python3
"""Keep or strip VerseWidgetExtension based on CI provisioning profiles."""

from __future__ import annotations

import argparse
from pathlib import Path
import plistlib
import re
import subprocess
import sys
from typing import Any, Sequence

# Gene - Dec, 29, 2026: sync VerseWidgetExtension and App Group entitlements with CI profiles
DEFAULT_MAIN_BUNDLE_ID = "dev.genexis.offlinebible"
DEFAULT_WIDGET_BUNDLE_ID = "dev.genexis.offlinebible.VerseWidget"
EMBED_EXTENSIONS_PHASE_ID = "398CEC9B7DBB333DFB3BD679"
WIDGET_DEPENDENCY_ID = "4F3E4069199883091B4BC299"

_EMBED_PHASE_PATTERN = re.compile(
    rf"^[ \t]*{EMBED_EXTENSIONS_PHASE_ID}[ \t]*/\*[^*]*\*/,[ \t]*\r?\n",
    re.MULTILINE,
)
_WIDGET_DEPENDENCY_PATTERN = re.compile(
    rf"^[ \t]*{WIDGET_DEPENDENCY_ID}[ \t]*/\*[^*]*\*/,[ \t]*\r?\n",
    re.MULTILINE,
)
_RUNNER_ENTITLEMENTS_PATTERN = re.compile(
    r"^[ \t]*CODE_SIGN_ENTITLEMENTS[ \t]*=[ \t]*Runner/Runner\.entitlements;[ \t]*\r?\n",
    re.MULTILINE,
)


def _load_profile_plist(
    profile_path: Path | None,
    profile_plist_path: Path | None,
    label: str,
) -> dict[str, Any]:
    """Decode and parse a provisioning profile plist without logging secrets."""
    if profile_plist_path is not None:
        raw_bytes = profile_plist_path.read_bytes()
    else:
        assert profile_path is not None
        try:
            result = subprocess.run(
                ["security", "cms", "-D", "-i", str(profile_path)],
                capture_output=True,
                check=False,
            )
        except OSError as exc:
            raise RuntimeError(f"Failed to run security tool: {exc}") from exc
        if result.returncode != 0:
            raise RuntimeError(
                f"Failed to decode {label} provisioning profile (exit {result.returncode})."
            )
        raw_bytes = result.stdout

    try:
        parsed = plistlib.loads(raw_bytes)
    except Exception as exc:
        raise RuntimeError(
            f"Failed to parse {label} provisioning profile plist."
        ) from exc

    if not isinstance(parsed, dict):
        raise RuntimeError(
            f"{label.capitalize()} provisioning profile plist root is not a dict."
        )
    return parsed


def _extract_profile_name(
    profile: dict[str, Any],
    expected_bundle_id: str,
    label: str,
) -> str:
    """Return the profile Name after checking its application-identifier."""
    name = profile.get("Name")
    if not isinstance(name, str) or not name.strip():
        raise RuntimeError(
            f"{label.capitalize()} provisioning profile is missing a valid Name."
        )

    entitlements = profile.get("Entitlements")
    if isinstance(entitlements, dict):
        app_id = entitlements.get("application-identifier")
        if isinstance(app_id, str) and app_id:
            suffix = app_id.split(".", 1)[1] if "." in app_id else app_id
            if suffix != expected_bundle_id and suffix != "*":
                raise RuntimeError(
                    f"{label.capitalize()} provisioning profile application-identifier "
                    f"does not match {expected_bundle_id} (got {suffix})."
                )
    return name.strip()


def _read_required_app_groups(entitlements_path: Path) -> list[str]:
    """Read App Group IDs declared in Runner.entitlements."""
    if not entitlements_path.exists():
        return []
    with entitlements_path.open("rb") as fh:
        data = plistlib.load(fh)
    if not isinstance(data, dict):
        raise RuntimeError("Entitlements plist root is not a dict.")
    groups = data.get("com.apple.security.application-groups")
    if not isinstance(groups, list):
        return []
    return [g for g in groups if isinstance(g, str) and g.strip()]


def _missing_app_groups(
    profile: dict[str, Any],
    required_groups: Sequence[str],
) -> list[str]:
    """Return App Group IDs required by the app but absent from the profile."""
    if not required_groups:
        return []
    entitlements = profile.get("Entitlements")
    if not isinstance(entitlements, dict):
        return list(required_groups)
    profile_groups = entitlements.get("com.apple.security.application-groups")
    if not isinstance(profile_groups, list):
        return list(required_groups)
    supported = {g for g in profile_groups if isinstance(g, str)}
    return [g for g in required_groups if g not in supported]


def _has_non_empty_file(path: Path | None) -> bool:
    """Return True when path exists and is a non-empty file."""
    if path is None:
        return False
    if not path.exists():
        raise RuntimeError(f"Widget provisioning profile not found at {path}.")
    if not path.is_file():
        return False
    return path.stat().st_size > 0


def _strip_widget_from_pbxproj(
    pbxproj_path: Path,
    strip_runner_entitlements: bool,
) -> bool:
    """Remove VerseWidgetExtension embedding/dependency (and Runner entitlements if needed)."""
    if not pbxproj_path.exists():
        raise RuntimeError(f"Xcode project file not found at {pbxproj_path}.")

    original = pbxproj_path.read_text(encoding="utf-8")
    updated = _EMBED_PHASE_PATTERN.sub("", original)
    updated = _WIDGET_DEPENDENCY_PATTERN.sub("", updated)
    if strip_runner_entitlements:
        updated = _RUNNER_ENTITLEMENTS_PATTERN.sub("", updated)

    if updated != original:
        pbxproj_path.write_text(updated, encoding="utf-8")
        return True
    return False


def _update_export_options(
    export_options_path: Path,
    main_bundle_id: str,
    main_profile_name: str,
    widget_bundle_id: str,
    widget_profile_name: str | None,
) -> None:
    """Ensure ExportOptions.plist maps main (and widget when kept) profiles."""
    if not export_options_path.exists():
        raise RuntimeError(
            f"ExportOptions.plist not found at {export_options_path}."
        )

    with export_options_path.open("rb") as fh:
        export_options = plistlib.load(fh)
    if not isinstance(export_options, dict):
        raise RuntimeError("ExportOptions.plist root is not a dict.")

    profiles = export_options.get("provisioningProfiles")
    if not isinstance(profiles, dict):
        profiles = {}
        export_options["provisioningProfiles"] = profiles

    changed = False
    if profiles.get(main_bundle_id) != main_profile_name:
        profiles[main_bundle_id] = main_profile_name
        changed = True

    if widget_profile_name is not None:
        if profiles.get(widget_bundle_id) != widget_profile_name:
            profiles[widget_bundle_id] = widget_profile_name
            changed = True
    else:
        if widget_bundle_id in profiles:
            del profiles[widget_bundle_id]
            changed = True

    if changed:
        with export_options_path.open("wb") as fh:
            plistlib.dump(export_options, fh, fmt=plistlib.FMT_XML)


def sync_widget_extension(
    pbxproj_path: Path,
    export_options_path: Path,
    entitlements_path: Path | None = None,
    main_bundle_id: str = DEFAULT_MAIN_BUNDLE_ID,
    widget_bundle_id: str = DEFAULT_WIDGET_BUNDLE_ID,
    main_profile_path: Path | None = None,
    main_profile_plist_path: Path | None = None,
    widget_profile_path: Path | None = None,
    widget_profile_plist_path: Path | None = None,
) -> str:
    """Keep VerseWidgetExtension when both profiles support it, else strip it."""
    if entitlements_path is None:
        entitlements_path = (
            pbxproj_path.parent.parent / "Runner" / "Runner.entitlements"
        )

    main_profile = _load_profile_plist(
        main_profile_path, main_profile_plist_path, label="main"
    )
    main_profile_name = _extract_profile_name(
        main_profile, main_bundle_id, label="main"
    )
    required_groups = _read_required_app_groups(entitlements_path)
    missing_groups = _missing_app_groups(main_profile, required_groups)
    main_supports_app_groups = len(missing_groups) == 0

    widget_profile_name: str | None = None
    if _has_non_empty_file(widget_profile_plist_path):
        widget_profile = _load_profile_plist(
            None, widget_profile_plist_path, label="widget"
        )
        widget_profile_name = _extract_profile_name(
            widget_profile, widget_bundle_id, label="widget"
        )
    elif _has_non_empty_file(widget_profile_path):
        widget_profile = _load_profile_plist(
            widget_profile_path, None, label="widget"
        )
        widget_profile_name = _extract_profile_name(
            widget_profile, widget_bundle_id, label="widget"
        )

    if widget_profile_name is not None and main_supports_app_groups:
        _update_export_options(
            export_options_path=export_options_path,
            main_bundle_id=main_bundle_id,
            main_profile_name=main_profile_name,
            widget_bundle_id=widget_bundle_id,
            widget_profile_name=widget_profile_name,
        )
        print(
            "Keeping VerseWidgetExtension for CI signing "
            f"({widget_bundle_id})."
        )
        return "kept"

    _strip_widget_from_pbxproj(
        pbxproj_path=pbxproj_path,
        strip_runner_entitlements=not main_supports_app_groups,
    )
    _update_export_options(
        export_options_path=export_options_path,
        main_bundle_id=main_bundle_id,
        main_profile_name=main_profile_name,
        widget_bundle_id=widget_bundle_id,
        widget_profile_name=None,
    )

    reasons: list[str] = []
    actions: list[str] = []
    if widget_profile_name is None:
        reasons.append(
            "BUILD_WIDGET_PROVISION_PROFILE_BASE64 is missing or empty"
        )
        actions.append(
            f"add BUILD_WIDGET_PROVISION_PROFILE_BASE64 for {widget_bundle_id}"
        )
    if not main_supports_app_groups:
        groups_text = ", ".join(missing_groups)
        reasons.append(
            f"main provisioning profile lacks App Group entitlement ({groups_text})"
        )
        actions.append(
            f"enable App Groups ({groups_text}) on {main_bundle_id} and update "
            "BUILD_PROVISION_PROFILE_BASE64"
        )

    print(
        f"::warning::{'; '.join(reasons)}; stripped VerseWidgetExtension for "
        "this CI build so Runner signs cleanly. To include the widget in CI, "
        f"{' and '.join(actions)}."
    )
    return "stripped"


def _optional_path(raw: str) -> Path | None:
    stripped = raw.strip()
    return Path(stripped) if stripped else None


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description=(
            "Configure ExportOptions.plist for VerseWidgetExtension or strip the "
            "widget target and unsupported Runner App Group entitlement in CI."
        )
    )
    parser.add_argument(
        "--pbxproj",
        type=Path,
        required=True,
        help="Path to ios/Runner.xcodeproj/project.pbxproj.",
    )
    parser.add_argument(
        "--export-options",
        type=Path,
        required=True,
        help="Path to ios/ExportOptions.plist.",
    )
    parser.add_argument(
        "--entitlements",
        type=Path,
        default=None,
        help="Path to ios/Runner/Runner.entitlements.",
    )
    parser.add_argument(
        "--main-bundle-id",
        default=DEFAULT_MAIN_BUNDLE_ID,
        help="Bundle identifier of the main Runner app.",
    )
    parser.add_argument(
        "--widget-bundle-id",
        default=DEFAULT_WIDGET_BUNDLE_ID,
        help="Bundle identifier of VerseWidgetExtension.",
    )
    main_source = parser.add_mutually_exclusive_group(required=True)
    main_source.add_argument(
        "--main-profile",
        type=Path,
        help="Path to the decoded main app .mobileprovision file.",
    )
    main_source.add_argument(
        "--main-profile-plist",
        type=Path,
        help="Path to an already decoded main app provisioning profile plist.",
    )
    widget_source = parser.add_mutually_exclusive_group(required=False)
    widget_source.add_argument(
        "--widget-profile",
        type=_optional_path,
        default=None,
        help="Optional path to the decoded widget .mobileprovision file.",
    )
    widget_source.add_argument(
        "--widget-profile-plist",
        type=_optional_path,
        default=None,
        help="Optional path to an already decoded widget provisioning profile plist.",
    )
    return parser


def main(argv: Sequence[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    try:
        sync_widget_extension(
            pbxproj_path=args.pbxproj,
            export_options_path=args.export_options,
            entitlements_path=args.entitlements,
            main_bundle_id=args.main_bundle_id,
            widget_bundle_id=args.widget_bundle_id,
            main_profile_path=args.main_profile,
            main_profile_plist_path=args.main_profile_plist,
            widget_profile_path=args.widget_profile,
            widget_profile_plist_path=args.widget_profile_plist,
        )
    except Exception as exc:
        print(f"::error::{exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
