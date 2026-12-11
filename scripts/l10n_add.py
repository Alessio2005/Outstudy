#!/usr/bin/env python3
"""Voegt nieuwe teksten toe aan Sources/Shared/Localizable.xcstrings.

Gebruik:  python3 scripts/l10n_add.py scripts/l10n/<onderwerp>.json

Het JSON-bestand is een object: sleutel (de Nederlandse tekst, zoals in de code; `\\(x)` in Swift wordt
`%@` voor tekst en `%lld` voor een geheel getal) naar een object met alle 8 talen:
  {"Start studieblok": {"nl": "...", "en": "...", "de": "...", "fr": "...", "es": "...", "it": "...", "pt-BR": "...", "tr": "..."}}
Bestaande sleutels worden overschreven. Ontbrekende talen of afwijkende plaatshouders geven een fout,
net als LocalizationTests. De catalogus blijft byte-voor-byte in Xcode-opmaak (2 spaties, geen slot-newline).
"""
import json, re, sys

CATALOG = "Sources/Shared/Localizable.xcstrings"
LANGS = ["nl", "en", "de", "fr", "es", "it", "pt-BR", "tr"]
PLACEHOLDER = re.compile(r"%(?:\d+\$)?(?:lld|ld|d|@|lf|f|u|llu)")

def placeholders(text):
    return sorted(re.sub(r"%\d+\$", "%", m) for m in PLACEHOLDER.findall(text))

def main(paths):
    with open(CATALOG, encoding="utf-8") as f:
        catalog = json.load(f)
    errors = []
    for path in paths:
        with open(path, encoding="utf-8") as f:
            new = json.load(f)
        for key, langs in new.items():
            for lang in LANGS:
                if not langs.get(lang):
                    errors.append(f"{path}: '{key}' mist {lang}")
            base = placeholders(key)
            for lang in LANGS:
                if lang in langs and placeholders(langs[lang]) != base:
                    errors.append(f"{path}: '{key}' plaatshouders in {lang} wijken af")
            entry = {"localizations": {
                lang: {"stringUnit": {"state": "translated", "value": langs[lang]}} for lang in sorted(LANGS) if lang in langs
            }}
            if key in catalog["strings"]:
                catalog["strings"][key] = entry
            else:
                # Op alfabetische plek invoegen (zoals Xcode), zodat parallelle wijzigingen elkaar niet raken.
                items = list(catalog["strings"].items())
                at = next((i for i, (k, _) in enumerate(items) if k.lower() > key.lower()), len(items))
                items.insert(at, (key, entry))
                catalog["strings"] = dict(items)
    if errors:
        print("\n".join(errors)); sys.exit(1)
    with open(CATALOG, "w", encoding="utf-8") as f:
        f.write(json.dumps(catalog, ensure_ascii=False, indent=2, separators=(",", ": ")))
    print(f"ok: {sum(len(json.load(open(p, encoding='utf-8'))) for p in paths)} teksten verwerkt")

if __name__ == "__main__":
    main(sys.argv[1:])
