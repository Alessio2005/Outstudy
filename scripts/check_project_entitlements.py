#!/usr/bin/env python3
"""Statische controle van project.yml: alle vier de targets (app + 3 extensies) vragen Family Controls en de
App Group aan en hebben de bundle-ID's die in het Apple Developer-portaal staan. Daarnaast Apple Health:
alleen de app leest (HealthKit-entitlement plus leestekst), niemand schrijft, en nergens iCloud
(App Review-richtlijn 5.1.3). Draait zonder Xcode."""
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
    if "NSHealthUpdateUsageDescription" in block:
        errors.append(f"{name}: Outstudy schrijft niet naar Apple Health; haal NSHealthUpdateUsageDescription weg")
    if re.search(r"com\.apple\.developer\.(icloud|ubiquity)", block):
        errors.append(f"{name}: geen iCloud-entitlement (gezondheidsgegevens mogen niet in iCloud, richtlijn 5.1.3(ii))")

for e in errors:
    print("FOUT:", e)
print("project.yml: " + ("niet in orde" if errors else "alle vier de targets hebben Family Controls, App Group en de juiste bundle-ID; Apple Health alleen-lezen in de app"))
sys.exit(1 if errors else 0)
