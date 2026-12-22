#!/usr/bin/env python3
"""Rebuild the Midnight profession knowledge ID list in Rules.lua.

Offline maintenance tool. The addon, tools/validate.sh and CI never rebuild the
list; validation only runs this script's tests, on made-up tables.
See "Knowledge item IDs" in CONTRIBUTING.md for where the CSV files come from.

Method
    ItemSparse.ID -> ItemXItemEffect.ItemID
    ItemXItemEffect.ItemEffectID -> ItemEffect.ID
    ItemEffect.SpellID -> Spell.ID

    1. Keep items with a linked spell whose English description matches
       SPELL_PATTERN.
    2. Keep items from expansion EXPANSION_ID.
    3. Drop items that already have an explicit rule in Rules.lua (treatises).
    4. Drop items listed in EXCLUDED.

Each file name must carry its build, as wago.tools names them, for example
ItemSparse.12.1.7.71586.csv. All four builds must agree with each other and
with the Retail interface version in ItemFYI.toc unless overridden.
"""

from __future__ import annotations

import argparse
import csv
import re
import sys
from pathlib import Path

TABLES = ("ItemSparse", "ItemXItemEffect", "ItemEffect", "Spell")
SPELL_PATTERN = re.compile(r"study to increase your .*knowledge by", re.IGNORECASE)
EXPANSION_ID = "11"  # Midnight, in ItemSparse.ExpansionID

# Items the filters match that must stay out of the runtime list, with why.
# Remove an entry once the item is confirmed on live Retail.
UNCONFIRMED = "only in 12.2.0 data on 2026-12-22, not on live Retail"
EXCLUDED = {
    **{item_id: UNCONFIRMED for item_id in range(287339, 287350)},
    293417: UNCONFIRMED,
    293688: UNCONFIRMED,
}

BEGIN = "    -- BEGIN GENERATED: tools/knowledge_ids.py\n"
END = "    -- END GENERATED\n"


class GeneratorError(Exception):
    pass


def find_tables(folder: Path) -> dict[str, tuple[Path, str]]:
    found = {}
    for table in TABLES:
        matches = []
        for path in sorted(folder.glob(f"{table}.*csv")):
            build = re.fullmatch(rf"{table}\.(\d+\.\d+\.\d+\.\d+)\.csv", path.name)
            if not build:
                raise GeneratorError(
                    f"{path.name}: the file name must include its build, "
                    f"such as {table}.12.1.7.71586.csv"
                )
            matches.append((path, build.group(1)))
        if len(matches) != 1:
            raise GeneratorError(f"expected one {table} CSV in {folder}, found {len(matches)}")
        found[table] = matches[0]
    return found


def retail_version(root: Path) -> str:
    toc = (root / "ItemFYI.toc").read_text(encoding="utf-8")
    interface = re.search(r"^## Interface:\s*(\d+)", toc, re.MULTILINE)
    if not interface:
        raise GeneratorError("ItemFYI.toc has no Interface version")
    number = int(interface.group(1))
    return f"{number // 10000}.{number // 100 % 100}.{number % 100}"


def check_builds(builds: dict[str, str], retail: str, allow_mixed: bool, allow_other: bool) -> list[str]:
    """Return a warning for each override used; raise when one is needed."""
    warnings = []
    listing = ", ".join(f"{table} {build}" for table, build in builds.items())
    if len(set(builds.values())) > 1:
        message = f"the tables come from different builds: {listing}"
        if not allow_mixed:
            raise GeneratorError(f"{message} (override: --allow-mixed-builds)")
        warnings.append(message)
    if any(build.rsplit(".", 1)[0] != retail for build in builds.values()):
        message = f"ItemFYI.toc targets Retail {retail}, but the tables are: {listing}"
        if not allow_other:
            raise GeneratorError(f"{message} (override: --allow-other-build)")
        warnings.append(message)
    return warnings


def rows(path: Path, columns: tuple[str, ...]):
    with path.open(newline="", encoding="utf-8") as handle:
        reader = csv.DictReader(handle)
        missing = set(columns) - set(reader.fieldnames or ())
        if missing:
            raise GeneratorError(f"{path.name}: missing column {', '.join(sorted(missing))}")
        yield from reader


def find_knowledge_items(tables: dict[str, Path]) -> dict[int, str]:
    """Midnight items with a knowledge spell, as ID -> English name."""
    spells = {
        row["ID"]
        for row in rows(tables["Spell"], ("ID", "Description_lang"))
        if SPELL_PATTERN.search(row["Description_lang"])
    }
    effects = {
        row["ID"] for row in rows(tables["ItemEffect"], ("ID", "SpellID")) if row["SpellID"] in spells
    }
    items = {
        row["ItemID"]
        for row in rows(tables["ItemXItemEffect"], ("ItemEffectID", "ItemID"))
        if row["ItemEffectID"] in effects
    }
    return {
        int(row["ID"]): row["Display_lang"]
        for row in rows(tables["ItemSparse"], ("ID", "Display_lang", "ExpansionID"))
        if row["ID"] in items and row["ExpansionID"] == EXPANSION_ID
    }


def split_rules(source: str) -> tuple[str, str, str]:
    if source.count(BEGIN) != 1 or source.count(END) != 1:
        raise GeneratorError("Rules.lua must contain one generated knowledge ID block")
    before, rest = source.split(BEGIN)
    block, after = rest.split(END)
    return before, block, after


def current_ids(block: str) -> set[int]:
    return {
        item_id
        for first, last in re.findall(r"\{ (\d+), (\d+) \}", block)
        for item_id in range(int(first), int(last) + 1)
    }


def explicit_rule_ids(source: str) -> set[int]:
    return {
        int(first or second)
        for first, second in re.findall(r"^\s*\[(\d+)\]\s*=|^AddTreatise\((\d+),", source, re.MULTILINE)
    }


def format_block(item_ids: set[int], builds: dict[str, str]) -> str:
    ranges: list[list[int]] = []
    for item_id in sorted(item_ids):
        if ranges and ranges[-1][1] == item_id - 1:
            ranges[-1][1] = item_id
        else:
            ranges.append([item_id, item_id])
    if len(set(builds.values())) == 1:
        source = f"build {next(iter(builds.values()))}"
    else:
        source = ", ".join(f"{table} {build}" for table, build in builds.items())
    lines = [f"    -- {len(item_ids)} items from {source}\n"]
    for start in range(0, len(ranges), 4):
        cells = " ".join(f"{{ {first}, {last} }}," for first, last in ranges[start:start + 4])
        lines.append(f"    {cells}\n")
    return "".join(lines)


def main(arguments: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    parser.add_argument("folder", type=Path, help="folder with the four CSV exports")
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1],
                        help=argparse.SUPPRESS)
    parser.add_argument("--write", action="store_true", help="update Rules.lua")
    parser.add_argument("--allow-mixed-builds", action="store_true",
                        help="accept tables from different builds")
    parser.add_argument("--allow-other-build", action="store_true",
                        help="accept a build other than the TOC's Retail version")
    options = parser.parse_args(arguments)

    try:
        tables = find_tables(options.folder)
        builds = {table: build for table, (_, build) in tables.items()}
        for warning in check_builds(builds, retail_version(options.root),
                                    options.allow_mixed_builds, options.allow_other_build):
            print(f"warning: {warning}", file=sys.stderr)

        rules = options.root / "Rules.lua"
        before, block, after = split_rules(rules.read_text(encoding="utf-8"))
        names = find_knowledge_items({table: path for table, (path, _) in tables.items()})
        matched = set(names)
        ruled = matched & explicit_rule_ids(before + after)
        excluded = (matched - ruled) & set(EXCLUDED)
        result = matched - ruled - excluded
        if not result:
            raise GeneratorError("no knowledge items matched; check the CSV files")
        current = current_ids(block)
    except (GeneratorError, OSError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 2

    print(f"{len(matched)} matched, {len(ruled)} with explicit rules, "
          f"{len(excluded)} excluded, {len(result)} in the list")
    for item_id in sorted(excluded):
        print(f"  excluded {item_id} {names[item_id]}: {EXCLUDED[item_id]}")
    for item_id in sorted(result - current):
        print(f"  + {item_id} {names[item_id]}")
    for item_id in sorted(current - result):
        print(f"  - {item_id} {names.get(item_id, '(not matched in these tables)')}")
    if result == current:
        print("Rules.lua already has these IDs")
    if options.write:
        rules.write_text(before + BEGIN + format_block(result, builds) + END + after, encoding="utf-8")
        print("Rules.lua updated")
    return 0 if options.write or result == current else 1


if __name__ == "__main__":
    raise SystemExit(main())
