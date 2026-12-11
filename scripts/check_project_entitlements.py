#!/usr/bin/env python3
"""Statische controle van project.yml: alle vier de targets (app + 3 extensies) vragen Family Controls en de
App Group aan en hebben de bundle-ID's die in het Apple Developer-portaal staan. De widgetextensie heeft
alleen de App Group en bewust GEEN Family Controls (daarvoor zou Apple de extensie apart moeten goedkeuren).
Daarnaast Apple Health: alleen de app leest (HealthKit-entitlement plus leestekst), de app vraagt nooit schrijftoestemming, en nergens
iCloud (App Review-richtlijn 5.1.3). Draait zonder Xcode."""
import re
import sys
from pathlib import Path

EXPECTED = {
    "Focus": "nl.focusapp.focus",
    "ActivityMonitor": "nl.focusapp.focus.ActivityMonitor",
    "ShieldConfiguration": "nl.focusapp.focus.ShieldConfiguration",
    "ShieldAction": "nl.focusapp.focus.ShieldAction",
}
GROUP = "group.nl.focusapp.focus"

text = (Path(__file__).resolve().parent.parent / "project.yml").read_text("utf-8")
targets = re.split(r"\n  (?=[A-Za-z]+:\n)", text.split("\ntargets:\n", 1)[1].split("\nschemes:", 1)[0])
blocks = {t.split(":", 1)[0].strip(): t for t in targets}
errors = []
for name, bundle_id in EXPECTED.items():
    block = blocks.get(name)
    if block is None:
        errors.append(f"target {name} ontbreekt")
        continue
    if f"PRODUCT_BUNDLE_IDENTIFIER: {bundle_id}\n" not in block + "\n":
        errors.append(f"{name}: bundle-ID is niet {bundle_id}")
    if "com.apple.developer.family-controls: true" not in block:
        errors.append(f"{name}: com.apple.developer.family-controls ontbreekt")
    if f"com.apple.security.application-groups: [{GROUP}]" not in block:
        errors.append(f"{name}: App Group {GROUP} ontbreekt")

# Inloggen met Apple (richtlijn 4.8): alleen de app heeft de entitlement, de extensies niet.
for name, block in blocks.items():
    has_siwa = "com.apple.developer.applesignin" in block
    if name == "Focus" and not has_siwa:
        errors.append("Focus: com.apple.developer.applesignin ontbreekt (Doorgaan met Apple)")
    elif name != "Focus" and has_siwa:
        errors.append(f"{name}: extensies hebben Sign in with Apple niet nodig")

# Apple Health: alleen lezen, alleen in de app.
for name, block in blocks.items():
    has_healthkit = "com.apple.developer.healthkit: true" in block
    if name == "Focus":
        if not has_healthkit:
            errors.append("Focus: com.apple.developer.healthkit ontbreekt")
        if "NSHealthShareUsageDescription:" not in block:
            errors.append("Focus: NSHealthShareUsageDescription (leestekst Apple Health) ontbreekt")
    elif has_healthkit:
        errors.append(f"{name}: extensies hebben geen Apple Health nodig")
    # NSHealthUpdateUsageDescription is verplicht voor de upload (App Store Connect), ook als de app
    # niets schrijft. Dat de app geen schrijftoestemming vraagt, controleert de code (alleen toShare: []).
    if name == "Focus" and "NSHealthUpdateUsageDescription:" not in block:
        errors.append("Focus: NSHealthUpdateUsageDescription ontbreekt (App Store Connect weigert de upload zonder)")
    if re.search(r"com\.apple\.developer\.(icloud|ubiquity)", block):
        errors.append(f"{name}: geen iCloud-entitlement (gezondheidsgegevens mogen niet in iCloud, richtlijn 5.1.3(ii))")

WIDGET = ("OutstudyWidget", "nl.focusapp.focus.OutstudyWidget")
block = blocks.get(WIDGET[0])
if block is None:
    errors.append(f"target {WIDGET[0]} ontbreekt")
else:
    if f"PRODUCT_BUNDLE_IDENTIFIER: {WIDGET[1]}\n" not in block + "\n":
        errors.append(f"{WIDGET[0]}: bundle-ID is niet {WIDGET[1]}")
    if f"com.apple.security.application-groups: [{GROUP}]" not in block:
        errors.append(f"{WIDGET[0]}: App Group {GROUP} ontbreekt")
    if "family-controls" in block:
        errors.append(f"{WIDGET[0]}: mag geen Family Controls aanvragen")
for e in errors:
    print("FOUT:", e)
print("project.yml: " + ("niet in orde" if errors else "alle targets hebben de juiste entitlements en bundle-ID"))
sys.exit(1 if errors else 0)
