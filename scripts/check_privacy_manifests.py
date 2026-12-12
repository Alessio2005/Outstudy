#!/usr/bin/env python3
"""Controle van de privacy manifests (PrivacyInfo.xcprivacy).

Verwacht:
  - app (Focus): eigen manifest met precies User ID, Contacts, Product Interaction en Other User Content,
    allemaal App Functionality, linked, geen tracking;
  - extensies en widget (ActivityMonitor, ShieldConfiguration, ShieldAction, OutstudyWidget): het lege gedeelde
    manifest, zonder verzamelde gegevens;
  - overal: geen tracking en Required Reason UserDefaults 1C8F.1 en CA92.1.

Gebruik:
  check_privacy_manifests.py            statisch: bronbestanden en project.yml (draait zonder Xcode)
  check_privacy_manifests.py <Focus.app> gebouwde app: het manifest in de bundel van de app en van elke .appex
"""
import plistlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP_TYPES = {
    "NSPrivacyCollectedDataTypeUserID",
    "NSPrivacyCollectedDataTypeContacts",
    "NSPrivacyCollectedDataTypeProductInteraction",
    "NSPrivacyCollectedDataTypeOtherUserContent",
}
PURPOSE = "NSPrivacyCollectedDataTypePurposeAppFunctionality"
EXTENSIONS = ["ActivityMonitor", "ShieldConfiguration", "ShieldAction", "OutstudyWidget"]
errors = []


def load(path, label):
    try:
        return plistlib.loads(Path(path).read_bytes())  # xml en binair
    except Exception as e:  # noqa: BLE001
        errors.append(f"{label}: geen geldige plist ({e})")
        return None


def check(plist, label, expect_app):
    if plist is None:
        return
    if plist.get("NSPrivacyTracking") is not False:
        errors.append(f"{label}: NSPrivacyTracking moet false zijn")
    if plist.get("NSPrivacyTrackingDomains"):
        errors.append(f"{label}: geen tracking-domeinen toegestaan")
    reasons = {r for api in plist.get("NSPrivacyAccessedAPITypes", [])
               if api.get("NSPrivacyAccessedAPIType") == "NSPrivacyAccessedAPICategoryUserDefaults"
               for r in api.get("NSPrivacyAccessedAPITypeReasons", [])}
    if not {"1C8F.1", "CA92.1"} <= reasons:
        errors.append(f"{label}: UserDefaults-redenen 1C8F.1 en CA92.1 ontbreken (gevonden: {sorted(reasons)})")
    collected = plist.get("NSPrivacyCollectedDataTypes", [])
    kinds = [c.get("NSPrivacyCollectedDataType") for c in collected]
    if not expect_app:
        if collected:
            errors.append(f"{label}: extensie/widget mag niets verzamelen, gevonden {kinds}")
        return
    if len(kinds) != len(set(kinds)) or set(kinds) != APP_TYPES:
        errors.append(f"{label}: verzamelde typen {sorted(kinds)} zijn niet gelijk aan {sorted(APP_TYPES)}")
    for c in collected:
        k = c.get("NSPrivacyCollectedDataType")
        if c.get("NSPrivacyCollectedDataTypeLinked") is not True:
            errors.append(f"{label}: {k} moet linked zijn")
        if c.get("NSPrivacyCollectedDataTypeTracking") is not False:
            errors.append(f"{label}: {k} mag niet voor tracking zijn")
        if c.get("NSPrivacyCollectedDataTypePurposes") != [PURPOSE]:
            errors.append(f"{label}: {k} moet precies App Functionality als doel hebben")


def static():
    shared = ROOT / "Sources/Shared/PrivacyInfo.xcprivacy"
    app = ROOT / "Sources/FocusApp/PrivacyInfo.xcprivacy"
    for p in (shared, app):
        if not p.is_file():
            errors.append(f"{p.relative_to(ROOT)} ontbreekt")
    if errors:
        return
    check(load(shared, "Sources/Shared"), "Sources/Shared/PrivacyInfo.xcprivacy", expect_app=False)
    check(load(app, "Sources/FocusApp"), "Sources/FocusApp/PrivacyInfo.xcprivacy", expect_app=True)

    text = (ROOT / "project.yml").read_text("utf-8").split("\ntargets:\n", 1)[1].split("\nschemes:", 1)[0]
    blocks = {b.split(":", 1)[0].strip(): b for b in re.split(r"\n  (?=[A-Za-z]+:\n)", text)}
    focus = blocks.get("Focus", "")
    src = re.search(r"\n    sources:\n((?:      .*\n)+)", focus + "\n")
    srcs = src.group(1) if src else ""
    if not re.search(r"- path: Sources/Shared\n\s+excludes:\n\s+- PrivacyInfo\.xcprivacy", srcs):
        errors.append("project.yml: Focus moet Sources/Shared met excludes PrivacyInfo.xcprivacy opnemen")
    if "Sources/FocusApp" not in srcs:
        errors.append("project.yml: Focus mist Sources/FocusApp (eigen manifest)")
    for name in EXTENSIONS:
        b = blocks.get(name, "")
        if not b:
            errors.append(f"project.yml: target {name} ontbreekt")
        elif not re.search(r"- Sources/Shared\n", b) or "PrivacyInfo" in b:
            errors.append(f"project.yml: {name} moet Sources/Shared ongewijzigd (zonder excludes) opnemen")


def built(app_dir):
    app = Path(app_dir)
    check(load(app / "PrivacyInfo.xcprivacy", "app") if (app / "PrivacyInfo.xcprivacy").is_file() else None,
          "Focus.app", expect_app=True)
    if not (app / "PrivacyInfo.xcprivacy").is_file():
        errors.append("Focus.app: PrivacyInfo.xcprivacy ontbreekt in de bundel")
    appexes = sorted((app / "PlugIns").glob("*.appex"))
    found = {a.stem for a in appexes}
    if found != set(EXTENSIONS):
        errors.append(f"PlugIns: verwacht {sorted(EXTENSIONS)}, gevonden {sorted(found)}")
    for a in appexes:
        m = a / "PrivacyInfo.xcprivacy"
        if not m.is_file():
            errors.append(f"{a.name}: PrivacyInfo.xcprivacy ontbreekt in de bundel")
            continue
        check(load(m, a.name), a.name, expect_app=False)
    # De app mag het lege gedeelde manifest niet hebben (dan zou het verkeerde manifest gebundeld zijn).
    empty = load(ROOT / "Sources/Shared/PrivacyInfo.xcprivacy", "Sources/Shared")
    if empty is not None and (app / "PrivacyInfo.xcprivacy").is_file() and \
            load(app / "PrivacyInfo.xcprivacy", "app") == empty:
        errors.append("Focus.app bundelt het lege gedeelde manifest in plaats van het eigen manifest")


if len(sys.argv) > 1:
    built(sys.argv[1])
else:
    static()
if errors:
    for e in errors:
        print(f"::error::{e}")
    sys.exit(1)
print("OK: privacy manifests kloppen" + (f" ({sys.argv[1]})" if len(sys.argv) > 1 else " (statisch)"))
