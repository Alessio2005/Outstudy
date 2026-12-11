#!/bin/bash
# Controleert de Family Controls-entitlements van een ondertekende app en zijn extensies (de widget zonder Family Controls).
# Gebruik (macOS, in CI): scripts/check_entitlements.sh <pad naar Focus.app> [distribution]
#   distribution: eist bovendien een distributieprofiel (get-task-allow false, geen ProvisionedDevices).
# Stopt met een fout als één van de vier bundels de entitlement mist; schrijft een tabel naar $GITHUB_STEP_SUMMARY.
set -euo pipefail
APP="$1"; MODE="${2:-any}"
GROUP="group.nl.focusapp.focus"
EXPECTED=(nl.focusapp.focus nl.focusapp.focus.ActivityMonitor nl.focusapp.focus.ShieldConfiguration nl.focusapp.focus.ShieldAction nl.focusapp.focus.OutstudyWidget)
# Widget: alleen de App Group, geen Family Controls.
WIDGET="nl.focusapp.focus.OutstudyWidget"
SUMMARY="${GITHUB_STEP_SUMMARY:-/dev/stdout}"
fail=0
echo "| Bundel | family-controls | App Group | Profiel | get-task-allow |" >> "$SUMMARY"
echo "|---|---|---|---|---|" >> "$SUMMARY"
found=()
for bundle in "$APP" "$APP"/PlugIns/*.appex; do
  id=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$bundle/Info.plist")
  found+=("$id")
  ent=$(mktemp)
  codesign -d --entitlements :- "$bundle" > "$ent" 2>/dev/null
  fc=$(/usr/libexec/PlistBuddy -c "Print :com.apple.developer.family-controls" "$ent" 2>/dev/null || echo ontbreekt)
  grp=$(/usr/libexec/PlistBuddy -c "Print :com.apple.security.application-groups:0" "$ent" 2>/dev/null || echo ontbreekt)
  gta=$(/usr/libexec/PlistBuddy -c "Print :get-task-allow" "$ent" 2>/dev/null || echo false)
  prof=$(mktemp)
  security cms -D -i "$bundle/embedded.mobileprovision" > "$prof" 2>/dev/null || true
  pname=$(/usr/libexec/PlistBuddy -c "Print :Name" "$prof" 2>/dev/null || echo "?")
  devices=$(/usr/libexec/PlistBuddy -c "Print :ProvisionedDevices" "$prof" >/dev/null 2>&1 && echo ja || echo nee)
  pfc=$(/usr/libexec/PlistBuddy -c "Print :Entitlements:com.apple.developer.family-controls" "$prof" 2>/dev/null || echo ontbreekt)
  echo "| \`$id\` | $fc (profiel: $pfc) | $grp | $pname | $gta |" >> "$SUMMARY"
  # De widgetextensie vraagt bewust GEEN Family Controls aan (zie check_project_entitlements.py).
  if [ "$id" = "$WIDGET" ]; then
    if [ "$fc" != "ontbreekt" ]; then echo "::error::$id mag geen Family Controls hebben"; fail=1; fi
  elif [ "$fc" != "true" ] || [ "$pfc" != "true" ]; then echo "::error::$id mist com.apple.developer.family-controls"; fail=1; fi
  if [ "$grp" != "$GROUP" ]; then echo "::error::$id mist App Group $GROUP"; fail=1; fi
  if [ "$MODE" = "distribution" ] && { [ "$gta" != "false" ] || [ "$devices" = "ja" ]; }; then
    echo "::error::$id is niet met een distributieprofiel ondertekend"; fail=1
  fi
  rm -f "$ent" "$prof"
done
for id in "${EXPECTED[@]}"; do
  if [[ ! " ${found[*]} " =~ " $id " ]]; then echo "::error::Bundel $id zit niet in de app"; fail=1; fi
done
[ "$fail" = 0 ] && echo "Alle bundels hebben de App Group; app en Schermtijd-extensies ook Family Controls." >> "$SUMMARY"
exit "$fail"
