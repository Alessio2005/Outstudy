#!/usr/bin/env python3
"""Valideert de App Store-metadata in docs/aso-strategy.md tegen Apples limieten.

Gebruik:
    python3 scripts/aso_check.py                 # controleer en print een tabel
    python3 scripts/aso_check.py --write-counts  # ververs ook de telling-tabel in het document
    python3 scripts/aso_check.py --doc pad/naar/ander.md

Het document bevat per taal een codeblok met info-string `aso locale=<code>`. In zo'n blok begint elk
veld met een kopregel tussen blokhaken ([name], [subtitle], [promo], [keywords], [description],
[whats_new]); alles daaronder tot de volgende kopregel is de waarde (opgeknipt aan begin en eind).

Limieten (Apple, gecontroleerd 12 december 2026):
  name 30 tekens (min. 2) · subtitle 30 tekens · promo 170 tekens · description 4000 tekens ·
  whats_new 4000 tekens · keywords 100 BYTES (UTF-8, dus é, ü, ş, ı tellen dubbel).
  https://developer.apple.com/help/app-store-connect/reference/app-information/app-information
  https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information

Stopt met exitcode 1 bij een fout (te lang, ontbrekend veld, ontbrekende taal, verboden term,
spatie na een komma in trefwoorden, trefwoord korter dan 3 tekens). Waarschuwingen (woord staat
al in naam of ondertitel, dubbel trefwoord) geven geen foutcode.
"""
from __future__ import annotations

import argparse
import re
import sys
import unicodedata
from pathlib import Path

LIMITS = {  # veld -> (maximum, eenheid)
    "name": (30, "chars"),
    "subtitle": (30, "chars"),
    "promo": (170, "chars"),
    "keywords": (100, "bytes"),
    "description": (4000, "chars"),
    "whats_new": (4000, "chars"),
}
FIELDS = list(LIMITS)
# De app ondersteunt precies deze talen (CFBundleLocalizations in project.yml en docs/localization.md).
# en-GB is een extra App Store-lokalisatie (zelfde Engelse tekst, andere trefwoorden), zie de strategie.
REQUIRED_LOCALES = ["nl", "en", "de", "fr", "es", "it", "pt-BR", "tr"]
OPTIONAL_LOCALES = ["en-GB"]
# Namen van anderen mogen nergens in naam, ondertitel of trefwoorden staan (richtlijn 2.3.7).
FORBIDDEN = [
    "forest", "opal", "freedom", "study bunny", "studybunny", "flora", "flipd", "focus friend",
    "focusfriend", "brick", "one sec", "onesec", "screenzen", "appblock", "toggl", "notion",
    "tiktok", "instagram", "youtube", "snapchat", "android",
]
# Prijzen horen niet in naam, ondertitel of trefwoorden (richtlijn 2.3.7).
PRICE_RE = re.compile(r"[€$£]|\b(gratis|free|kostenlos|gratuit|gratuito|grátis|ücretsiz|sale|korting|discount)\b", re.I)

BLOCK_RE = re.compile(r"```aso locale=(?P<loc>[A-Za-z-]+)\n(?P<body>.*?)\n```", re.S)
FIELD_RE = re.compile(r"^\[(?P<f>[a-z_]+)\]\s*$", re.M)
COUNTS_RE = re.compile(r"(<!-- aso-counts:start -->)(.*?)(<!-- aso-counts:end -->)", re.S)


def parse(text: str) -> dict[str, dict[str, str]]:
    result: dict[str, dict[str, str]] = {}
    for m in BLOCK_RE.finditer(text):
        loc, body = m["loc"], m["body"]
        heads = list(FIELD_RE.finditer(body))
        fields: dict[str, str] = {}
        for i, h in enumerate(heads):
            end = heads[i + 1].start() if i + 1 < len(heads) else len(body)
            fields[h["f"]] = body[h.end():end].strip("\n").strip()
        result[loc] = fields
    return result


def measure(field: str, value: str) -> int:
    value = unicodedata.normalize("NFC", value)
    return len(value.encode("utf-8")) if LIMITS[field][1] == "bytes" else len(value)


def words(s: str) -> set[str]:
    return {w for w in re.findall(r"[^\W\d_]{3,}", s.lower())}


def check(data: dict[str, dict[str, str]]) -> tuple[list[str], list[str], list[list[str]]]:
    errors: list[str] = []
    warnings: list[str] = []
    rows: list[list[str]] = []
    for loc in REQUIRED_LOCALES:
        if loc not in data:
            errors.append(f"[{loc}] ontbreekt (de app ondersteunt deze taal)")
    for loc, f in data.items():
        if loc not in REQUIRED_LOCALES + OPTIONAL_LOCALES:
            errors.append(f"[{loc}] is geen ondersteunde taal van de app")
        row = [loc]
        for field in FIELDS:
            limit, unit = LIMITS[field]
            value = f.get(field)
            if not value:
                errors.append(f"[{loc}] veld '{field}' ontbreekt of is leeg")
                row.append("–")
                continue
            n = measure(field, value)
            row.append(f"{n}/{limit}")
            if n > limit:
                errors.append(f"[{loc}] {field}: {n} {unit}, maximaal {limit}")
            if field == "name" and n < 2:
                errors.append(f"[{loc}] name: minstens 2 tekens")
            if "\t" in value and field != "description":
                errors.append(f"[{loc}] {field}: bevat een tab")
            if field in {"name", "subtitle", "promo", "keywords"} and "\n" in value:
                errors.append(f"[{loc}] {field}: moet op één regel staan")
        for field in ("name", "subtitle", "keywords"):
            v = f.get(field, "").lower()
            for bad in FORBIDDEN:
                if re.search(rf"(?<![^\W\d_]){re.escape(bad)}(?![^\W\d_])", v):
                    errors.append(f"[{loc}] {field}: bevat de naam van een ander merk of platform ('{bad}')")
            if PRICE_RE.search(v):
                errors.append(f"[{loc}] {field}: bevat een prijs of prijsterm (richtlijn 2.3.7)")
        kw = f.get("keywords", "")
        if kw:
            if ", " in kw or " ," in kw:
                errors.append(f"[{loc}] keywords: geen spatie rond komma's (verspilt bytes)")
            items = [k for k in kw.split(",") if k]
            for k in items:
                if len(k.strip()) < 3:
                    errors.append(f"[{loc}] keywords: '{k}' is korter dan 3 tekens")
            seen: set[str] = set()
            for k in items:
                if k.lower() in seen:
                    warnings.append(f"[{loc}] keywords: '{k}' staat er dubbel in")
                seen.add(k.lower())
            overlap = words(kw) & (words(f.get("name", "")) | words(f.get("subtitle", "")))
            if overlap:
                warnings.append(f"[{loc}] keywords herhalen woorden uit naam/ondertitel: {', '.join(sorted(overlap))}")
        shared = words(f.get("name", "")) & words(f.get("subtitle", ""))
        shared.discard("outstudy")
        if shared:
            warnings.append(f"[{loc}] naam en ondertitel delen woorden: {', '.join(sorted(shared))}")
        desc = f.get("description", "")
        if desc and "voorwaarden" not in desc.lower() and "terms" not in desc.lower() and "/voorwaarden" not in desc:
            warnings.append(f"[{loc}] description: geen link naar de voorwaarden gevonden (richtlijn 3.1.2)")
        rows.append(row)
    return errors, warnings, rows


def table(rows: list[list[str]]) -> str:
    head = ["taal"] + FIELDS
    lines = ["| " + " | ".join(head) + " |", "|" + "|".join(["---"] * len(head)) + "|"]
    order = {l: i for i, l in enumerate(REQUIRED_LOCALES + OPTIONAL_LOCALES)}
    for r in sorted(rows, key=lambda r: order.get(r[0], 99)):
        lines.append("| " + " | ".join(r) + " |")
    return "\n".join(lines)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--doc", default=str(Path(__file__).resolve().parent.parent / "docs" / "aso-strategy.md"))
    ap.add_argument("--write-counts", action="store_true", help="ververs de telling-tabel tussen de aso-counts-markeringen")
    args = ap.parse_args()

    path = Path(args.doc)
    text = path.read_text(encoding="utf-8")
    data = parse(text)
    errors, warnings, rows = check(data)
    t = table(rows)
    print(t)
    print("\n(keywords tellen in bytes, de rest in tekens)")
    for w in warnings:
        print("WAARSCHUWING", w)
    for e in errors:
        print("FOUT", e)

    if args.write_counts:
        new = COUNTS_RE.sub(lambda m: f"{m[1]}\n\n{t}\n\n{m[3]}", text)
        if new != text:
            path.write_text(new, encoding="utf-8")
            print("Telling-tabel bijgewerkt in", path)
    if errors:
        print(f"\n{len(errors)} fout(en).")
        return 1
    print(f"\nOK: {len(rows)} talen gevalideerd, {len(warnings)} waarschuwing(en).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
