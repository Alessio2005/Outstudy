#!/usr/bin/env python3
"""Gebruikersnaamfilter FocusBlok: één bron (supabase/filters/usernames.json), drie uitvoeringen.

  python3 scripts/username_filter.py generate [--migration PAD]   # schrijft SQL-migratie, Swift-data en SQL-test
  python3 scripts/username_filter.py check                        # faalt als gegenereerde bestanden verouderd zijn
  python3 scripts/username_filter.py test                         # draait de testset tegen deze Python-referentie

Werking (identiek in SQL, Swift en hier):
  1. naam = trim + kleine letters; vorm ^[a-z0-9][a-z0-9_.]{1,18}[a-z0-9_]$ zonder '..' (anders validation_failed).
     Alleen ASCII: Cyrillische/Griekse lookalikes, accenten, emoji en onzichtbare tekens vallen hier al af.
  2. 'demo_…' en 'review_…' zijn voor de App Review-accounts (alleen het seedscript mag ze maken).
  3. s = naam zonder '_' en '.', met l33t-cijfers vervangen (0→o 1→i 3→e 4→a 5→s 7→t 8→b 9→g).
  4. woorden uit 'allow' worden in s gemaskeerd (catering bevat tering, badminton bevat admin).
  5. elk woord wordt een patroon waarin elke letter 1+ keer mag voorkomen (kkkut), i en l hetzelfde zijn (s1ut), u ook v mag zijn (fvck),
     en m ook 'rn', w ook 'vv' mag zijn (focusbiok, adrnin). Contains/impersonation: ergens in s; exact/reserved: heel s.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "supabase/filters/usernames.json"
CASES = ROOT / "supabase/filters/username-cases.tsv"
SWIFT_OUT = ROOT / "Sources/FocusApp/Social/UsernameFilterData.swift"
SQL_TEST_OUT = ROOT / "supabase/tests/database/username_filter.test.sql"
SWIFT_TEST_OUT = ROOT / "Tests/FocusTests/UsernameCases.generated.swift"
DEFAULT_MIGRATION = ROOT / "supabase/migrations/20261205200000_username_filter_v2.sql"

FORMAT = re.compile(r"^[a-z0-9][a-z0-9_.]{1,18}[a-z0-9_]$")
PROTECTED = re.compile(r"^(demo|review)[._]")
LEET = str.maketrans("01345789", "oieastbg")
WORD = re.compile(r"^[a-z0-9]{2,30}$")


def load() -> dict:
    data = json.loads(SOURCE.read_text("utf-8"))
    contains = sorted({w for words in data["contains"].values() for w in words})
    lists = {
        "contains": contains,
        "exact": sorted(set(data["exact"])),
        "allow": sorted(set(data["allow"]), key=lambda w: (-len(w), w)),
        "reserved": sorted(set(data["reserved"])),
        "impersonation": sorted(set(data["impersonation"])),
    }
    for name, words in lists.items():
        bad = [w for w in words if not WORD.match(w)]
        if bad:
            sys.exit(f"{name}: ongeldige woorden (alleen a-z en 0-9, 2-30 tekens): {bad}")
    return lists


def pattern(word: str) -> str:
    out = []
    for ch in word.translate(LEET):
        if ch == "m":
            out.append("(?:m|rn)+")
        elif ch == "w":
            out.append("(?:w|vv)+")
        elif ch in "il":
            out.append("[il]+")
        elif ch == "u":
            out.append("[uv]+")
        else:
            out.append(ch + "+")
    return "".join(out)


class Filter:
    def __init__(self, lists: dict):
        c = lambda ws, anchored: [re.compile(("^%s$" if anchored else "%s") % pattern(w)) for w in ws]  # noqa: E731
        self.allow = c(lists["allow"], False)
        self.reserved = c(lists["reserved"], True)
        self.exact = c(lists["exact"], True)
        self.contains = c(lists["contains"], False)
        self.impersonation = c(lists["impersonation"], False)

    def problem(self, raw: str, seeding: bool = False) -> str | None:
        name = raw.strip().lower()
        if not FORMAT.match(name) or ".." in name:
            return "validation_failed"
        if PROTECTED.match(name) and not seeding:
            return "username_not_allowed"
        s = name.replace("_", "").replace(".", "").translate(LEET)
        for a in self.allow:
            s = a.sub("#", s)
        if any(p.match(s) for p in self.reserved + self.exact):
            return "username_not_allowed"
        if any(p.search(s) for p in self.contains + self.impersonation):
            return "username_not_allowed"
        return None


def read_cases() -> list[tuple[str, str, str]]:
    cases = []
    for line in CASES.read_text("utf-8").splitlines():
        if not line.strip() or line.startswith("#"):
            continue
        parts = line.split("\t")
        name, expected = parts[0], parts[1]
        note = parts[2] if len(parts) > 2 else ""
        assert expected in ("ok", "validation_failed", "username_not_allowed"), line
        cases.append((name, expected, note))
    return cases


def sql_str(s: str) -> str:
    return "'" + s.replace("'", "''") + "'"


def swift_str(s: str) -> str:
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def render_migration(lists: dict) -> str:
    def values(words, extra=""):
        return ",\n".join(f"  ({sql_str(w)}{extra})" for w in words)

    blocked = [(w, False) for w in lists["contains"]] + [(w, True) for w in lists["exact"]]
    blocked_values = ",\n".join(f"  ({sql_str(w)}, {str(e).lower()})" for w, e in blocked)
    return f"""-- FocusBlok: gebruikersnaamfilter v2 (fase 4, Apple-richtlijn 1.2).
-- GEGENEREERD door scripts/username_filter.py uit supabase/filters/usernames.json. Niet met de hand wijzigen;
-- voor een nieuwe woordenlijst een nieuwe migratie genereren.
--
-- Verschil met v1: woorden worden patronen (elke letter mag herhaald worden, i=l=1, u=v, m=rn, w=vv, l33t), zodat
-- b00b, a55hole, s1ut, fvck, adm1n en focusbiok ook gevangen worden; een allowlist voorkomt vals alarm (catering,
-- badminton, torpedo, negeren); woorden in vijf talen; impersonatie (focusblok_support, official_x);
-- 'demo_' en 'review_' alleen voor de App Review-accounts (seedscript zet focusblok.seeding = on).

create or replace function private.username_leet(p text)
returns text
language sql
immutable
parallel safe
set search_path = ''
as $$
  select translate(p, '01345789', 'oieastbg');
$$;

create or replace function private.username_word_pattern(p_word text)
returns text
language plpgsql
immutable
parallel safe
set search_path = ''
as $$
declare
  v_out text := '';
  v_ch text;
begin
  foreach v_ch in array regexp_split_to_array(private.username_leet(p_word), '') loop
    v_out := v_out || case
      when v_ch = 'm' then '(?:m|rn)+'
      when v_ch = 'w' then '(?:w|vv)+'
      when v_ch in ('i', 'l') then '[il]+'
      when v_ch = 'u' then '[uv]+'
      else v_ch || '+'
    end;
  end loop;
  return v_out;
end;
$$;

revoke execute on function private.username_leet(text), private.username_word_pattern(text)
  from public, anon, authenticated;

alter table private.blocked_words
  add column if not exists pattern text generated always as (private.username_word_pattern(word)) stored;
alter table private.reserved_usernames
  add column if not exists pattern text generated always as (private.username_word_pattern(name)) stored;

create table if not exists private.username_allow_words (
  word text primary key,
  pattern text generated always as (private.username_word_pattern(word)) stored
);
create table if not exists private.username_impersonation_terms (
  term text primary key,
  pattern text generated always as (private.username_word_pattern(term)) stored
);
alter table private.username_allow_words enable row level security;
alter table private.username_impersonation_terms enable row level security;
revoke all on private.username_allow_words, private.username_impersonation_terms
  from public, anon, authenticated, service_role;

truncate private.blocked_words, private.reserved_usernames, private.username_allow_words,
  private.username_impersonation_terms;

insert into private.blocked_words (word, exact_only) values
{blocked_values};

insert into private.reserved_usernames (name) values
{values(lists["reserved"])};

insert into private.username_allow_words (word) values
{values(lists["allow"])};

insert into private.username_impersonation_terms (term) values
{values(lists["impersonation"])};

-- Geeft null als de naam mag, anders 'validation_failed' of 'username_not_allowed'.
create or replace function private.username_problem(p_username text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_s text;
  v_allow record;
begin
  if p_username is null
     or p_username !~ '^[a-z0-9][a-z0-9_.]{{1,18}}[a-z0-9_]$'
     or position('..' in p_username) > 0 then
    return 'validation_failed';
  end if;
  if p_username ~ '^(demo|review)[._]' and coalesce(current_setting('focusblok.seeding', true), '') <> 'on' then
    return 'username_not_allowed';
  end if;
  v_s := private.username_leet(replace(replace(p_username, '_', ''), '.', ''));
  for v_allow in
    select a.pattern from private.username_allow_words a order by char_length(a.word) desc, a.word
  loop
    v_s := regexp_replace(v_s, v_allow.pattern, '#', 'g');
  end loop;
  if exists (select 1 from private.reserved_usernames r where v_s ~ ('^' || r.pattern || '$'))
     or exists (
       select 1 from private.blocked_words w
       where (w.exact_only and v_s ~ ('^' || w.pattern || '$')) or (not w.exact_only and v_s ~ w.pattern))
     or exists (select 1 from private.username_impersonation_terms t where v_s ~ t.pattern) then
    return 'username_not_allowed';
  end if;
  return null;
end;
$$;

revoke execute on function private.username_problem(text) from public, anon, authenticated;
"""


def render_swift(lists: dict) -> str:
    def arr(name, words):
        body = "".join(f"\n        {swift_str(w)}," for w in words)
        return f"    static let {name}: [String] = [{body}\n    ]\n"

    return (
        "// GEGENEREERD door scripts/username_filter.py uit supabase/filters/usernames.json. Niet met de hand wijzigen.\n"
        "// Zelfde lijsten als de server (private.username_problem); de server beslist, de app waarschuwt alvast.\n\n"
        "enum UsernameFilterData {\n"
        + arr("contains", lists["contains"])
        + arr("exact", lists["exact"])
        + arr("allow", lists["allow"])
        + arr("reserved", lists["reserved"])
        + arr("impersonation", lists["impersonation"])
        + "}\n"
    )


def render_sql_test(cases) -> str:
    lines = [
        "-- GEGENEREERD door scripts/username_filter.py uit supabase/filters/username-cases.tsv. Draaien: `supabase test db`.",
        "begin;",
        "create extension if not exists pgtap with schema extensions;",
        "set search_path = public, extensions;",
        f"select plan({len(cases) + 1});",
        "",
    ]
    for name, expected, note in cases:
        exp = "null" if expected == "ok" else sql_str(expected)
        label = f"{name} -> {expected}" + (f" ({note})" if note else "")
        # username_problem krijgt al genormaliseerde invoer (de Edge Function doet trim + lowercase)
        lines.append(
            f"select is(private.username_problem(lower(btrim({sql_str(name)}))), {exp}::text, {sql_str(label)});"
        )
    lines += [
        "",
        "set local focusblok.seeding = 'on';",
        "select is(private.username_problem('review_demo'), null::text, 'review_demo mag alleen tijdens seeden');",
        "select * from finish();",
        "rollback;",
        "",
    ]
    return "\n".join(lines)


def render_swift_tests(cases) -> str:
    rows = "".join(
        f"\n        ({swift_str(n)}, {swift_str(e)}),"
        for n, e, _ in cases
    )
    return (
        "// GEGENEREERD door scripts/username_filter.py uit supabase/filters/username-cases.tsv. Niet met de hand wijzigen.\n\n"
        "enum UsernameCases {\n"
        "    /// (invoer, verwachting): \"ok\", \"validation_failed\" of \"username_not_allowed\"; zelfde set als de server-test.\n"
        f"    static let all: [(String, String)] = [{rows}\n    ]\n"
        "}\n"
    )


def outputs(migration: Path) -> dict[Path, str]:
    lists = load()
    cases = read_cases()
    return {
        migration: render_migration(lists),
        SWIFT_OUT: render_swift(lists),
        SQL_TEST_OUT: render_sql_test(cases),
        SWIFT_TEST_OUT: render_swift_tests(cases),
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("command", choices=["generate", "check", "test"])
    ap.add_argument("--migration", type=Path, default=DEFAULT_MIGRATION)
    args = ap.parse_args()

    if args.command == "test":
        f = Filter(load())
        failures = 0
        for name, expected, note in read_cases():
            got = f.problem(name) or "ok"
            if got != expected:
                failures += 1
                print(f"FOUT {name!r}: verwacht {expected}, kreeg {got} {note}")
        if f.problem("review_demo", seeding=True) is not None:
            failures += 1
            print("FOUT review_demo tijdens seeden")
        print(f"{len(read_cases()) + 1 - failures} geslaagd, {failures} fout")
        return 1 if failures else 0

    files = outputs(args.migration.resolve())
    if args.command == "generate":
        for path, text in files.items():
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text, "utf-8")
            print("geschreven:", path.relative_to(ROOT))
        return 0
    stale = [p for p, t in files.items() if not p.exists() or p.read_text("utf-8") != t]
    for p in stale:
        print("verouderd:", p.relative_to(ROOT))
    if stale:
        print("Draai: python3 scripts/username_filter.py generate")
    return 1 if stale else 0


if __name__ == "__main__":
    sys.exit(main())
