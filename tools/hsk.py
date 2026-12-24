# SPDX-License-Identifier: MPL-2.0

"""Build the HSK 3.0 collections: levels, lessons and checks."""
from __future__ import annotations

import argparse
import csv
import io
import sys
import unicodedata
from typing import Iterable

from tools import everyday

CHARACTERS_URL = "https://github.com/ofou/hsk/releases/download/data-2026-11/characters.csv"
CHARACTERS_SHA256 = "ad710d426c05b9c7e8e716266b3d1972dcd81714a8a74ef1109747a7dc0d63bb"
DATA = everyday.ROOT / "data" / "hsk"

LEVELS = ("1", "2", "3", "4", "5", "6", "7-9")
LEVEL_NAMES = {
    "一级": "1",
    "二级": "2",
    "三级": "3",
    "四级": "4",
    "五级": "5",
    "六级": "6",
    "七-九级": "7-9",
}
OFFICIAL_SIZES = {
    "1": 246,
    "2": 125,
    "3": 284,
    "4": 441,
    "5": 431,
    "6": 413,
    "7-9": 1148,
}


def parse_levels(rows: Iterable[dict[str, str]]) -> dict[str, str]:
    """Group characters by level, each at its earliest level, in code-point order."""
    found: dict[str, str] = {}
    for row in rows:
        level = LEVEL_NAMES.get(row["Level"])
        character = row["Character"]
        if level is None:
            raise ValueError(f"Unknown level: {row['Level']!r}")
        if len(character) != 1 or not unicodedata.name(character, "").startswith(
            "CJK UNIFIED IDEOGRAPH"
        ):
            raise ValueError(f"Not a single Chinese character: {character!r}")
        if character not in found or LEVELS.index(level) < LEVELS.index(found[character]):
            found[character] = level
    return {
        level: "".join(sorted(c for c, value in found.items() if value == level))
        for level in LEVELS
    }


def draft_catalog(
    characters: Iterable[str],
    fields: dict[str, dict[str, str]],
    existing: list[dict],
) -> list[dict]:
    """One lesson per character in code-point order, keeping edited entries."""
    kept = {lesson["character"]: lesson for lesson in existing}
    lessons = []
    for character in sorted(set(characters)):
        if character in kept:
            lessons.append(kept[character])
        else:
            values = fields.get(character, {})
            lessons.append(everyday.draft_lesson(
                character, values.get("kMandarin", ""), values.get("kDefinition", "")
            ))
    return lessons


def consistency_problems(
    levels: dict[str, str],
    everyday: set[str],
    catalog: list[dict],
    has_strokes: set[str],
    sizes: dict[str, int] = OFFICIAL_SIZES,
) -> list[str]:
    """One message per problem across the HSK data. Empty means consistent."""
    problems = []
    seen: dict[str, str] = {}
    for level in LEVELS:
        characters = levels.get(level, "")
        if len(characters) != sizes[level]:
            problems.append(
                f"level {level}: {len(characters)} characters, expected {sizes[level]}"
            )
        for character in characters:
            if character in seen:
                problems.append(f"{character}: in levels {seen[character]} and {level}")
            else:
                seen[character] = level
    extra = [lesson["character"] for lesson in catalog]
    for character in seen:
        if character not in has_strokes:
            problems.append(f"{character}: stroke data is missing or broken")
        if character not in everyday and character not in extra:
            problems.append(f"{character}: no lesson")
    for character in extra:
        if character not in seen:
            problems.append(f"{character}: not an HSK character")
        elif character in everyday:
            problems.append(f"{character}: also in the Everyday Chinese catalog")
    if extra != sorted(extra):
        problems.append("catalog order: lessons must follow code-point order")
    return problems


def run_select(args: argparse.Namespace) -> None:
    data = everyday._fetch(CHARACTERS_URL, CHARACTERS_SHA256, args.characters)
    levels = parse_levels(csv.DictReader(io.StringIO(data.decode("utf-8"))))
    characters = "".join(levels.values())
    has_strokes = everyday.load_strokes(args.graphics)
    broken = [c for c in characters if c not in has_strokes]
    if broken:
        raise ValueError(f"No complete stroke diagram: {''.join(broken)}")
    fields = everyday.load_unihan(args.unihan)
    everyday_characters = {
        lesson["character"] for lesson in everyday._read_json(everyday.DATA / "catalog.json")
    }
    catalog_path = DATA / "hsk-catalog.json"
    existing = everyday._read_json(catalog_path) if catalog_path.exists() else []
    only_hsk = [c for c in characters if c not in everyday_characters]
    everyday._write_json(DATA / "levels.json", {
        "notice": (
            "Levels from the 认读字 list of 《中文水平考试 HSK 考试大纲》 "
            "(CLEC, released 2025-11). Source: chinesetest.cn. Each character "
            "appears once, at its earliest level, sorted by code point. "
            "See docs/hsk.md and NOTICE.md."
        ),
        "source": {
            "edition": (
                "《中文水平考试 HSK 考试大纲》, Center for Language Education "
                "and Cooperation, released 2025-11, in force 2026-07"
            ),
            "list": "认读字 (recognition characters)",
            "official": "https://www.chinesetest.cn/syllabus",
            "mirror": CHARACTERS_URL,
            "mirror_sha256": CHARACTERS_SHA256,
            "mirror_license": "MIT, data/hsk/LICENSE-ofou-hsk.txt",
        },
        "levels": levels,
    })
    everyday._write_json(catalog_path, draft_catalog(only_hsk, fields, existing))
    print(", ".join(f"{level}: {len(levels[level])}" for level in LEVELS))
    print(f"{len(only_hsk)} characters outside Everyday Chinese")


def run_check(args: argparse.Namespace) -> None:
    problems = consistency_problems(
        everyday._read_json(DATA / "levels.json")["levels"],
        {lesson["character"] for lesson in everyday._read_json(everyday.DATA / "catalog.json")},
        everyday._read_json(DATA / "hsk-catalog.json"),
        everyday.load_strokes(args.graphics),
    )
    for problem in problems:
        print(problem)
    if problems:
        sys.exit(1)


def run_candidates(args: argparse.Namespace) -> None:
    catalog = everyday._read_json(DATA / "hsk-catalog.json")
    everyday.write_candidates(DATA / "candidates.json", [l["character"] for l in catalog], args.cedict)


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(prog="tools.hsk")
    commands = parser.add_subparsers(dest="command", required=True)
    select_parser = commands.add_parser("select")
    select_parser.add_argument("--characters")
    select_parser.add_argument("--unihan")
    select_parser.add_argument("--graphics")
    select_parser.set_defaults(run=run_select)
    candidates_parser = commands.add_parser("candidates")
    candidates_parser.add_argument("cedict", help="path to the CC-CEDICT .gz file")
    candidates_parser.set_defaults(run=run_candidates)
    check_parser = commands.add_parser("check")
    check_parser.add_argument("--graphics")
    check_parser.set_defaults(run=run_check)
    args = parser.parse_args(argv)
    args.run(args)


if __name__ == "__main__":
    main()
