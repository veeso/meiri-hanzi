# SPDX-License-Identifier: MPL-2.0

"""Build and check the standalone word lesson data."""
from __future__ import annotations

import argparse
from collections import Counter, defaultdict
import csv
import datetime
import hashlib
import io
import json
import re
import sys
from typing import Iterable
import unicodedata

from tools import everyday, examples, hsk, schedule

DATA = everyday.ROOT / "data" / "words"
SUMMARIES = everyday.ROOT / "ios" / "Widget" / "word-summaries.json"
ORDERS = everyday.ROOT / "data" / "runtime" / "word-orders.json"
EPOCH = "2026-01-01"
LEVELS_URL = "https://github.com/ofou/hsk/releases/download/data-2026-11/vocabulary.csv"
LEVELS_SHA256 = "e46f4c700a2a2634e669ae39349898767220a460100a8f81d689de7fa0c22e84"
INDEX_SHA256 = "3e5079c513f259c22648ffc8105200d869d2cf83adba366fc042c51f34eeda9b"
PRIMARY_SIZES = dict(zip(hsk.LEVELS, (300, 200, 500, 1000, 1600, 1800, 5600)))


def parse_levels(rows: Iterable[dict[str, str]]) -> dict[str, str]:
    """Map multi-character headwords to their earliest syllabus level."""
    found = {}
    for row in rows:
        label = row["Level"]
        parts = re.fullmatch(r"([^（）]+)((?:（[^（）]+）)*)", label)
        if not parts:
            raise ValueError(f"Invalid level label: {label!r}")
        primary, later = parts.groups()
        labels = [primary, *re.findall(r"（([^（）]+)）", later)]
        if any(name not in hsk.LEVEL_NAMES for name in labels):
            raise ValueError(f"Unknown level label: {label!r}")
        level = hsk.LEVEL_NAMES[primary]
        word = re.sub(r"[0-9]+$", "", row["Word"])
        if not word or not all(map(examples._is_hanzi, word)):
            raise ValueError(f"Invalid vocabulary headword: {row['Word']!r}")
        if len(word) > 1 and (
            word not in found or hsk.LEVELS.index(level) < hsk.LEVELS.index(found[word])
        ):
            found[word] = level
    return dict(sorted(found.items()))


def build_levels(path: str) -> None:
    data = everyday._fetch(LEVELS_URL, LEVELS_SHA256, path)
    rows = list(csv.DictReader(io.StringIO(data.decode("utf-8-sig"))))
    levels = parse_levels(rows)
    counts = Counter(hsk.LEVEL_NAMES[row["Level"].split("（")[0]] for row in rows)
    if counts != PRIMARY_SIZES:
        raise ValueError(f"Unexpected primary level counts: {dict(counts)}")
    DATA.mkdir(parents=True, exist_ok=True)
    everyday._write_json(DATA / "levels.json", levels)


def read_levels() -> dict[str, str]:
    levels = everyday._read_json(DATA / "levels.json")
    canonical = json.dumps(levels, sort_keys=True, ensure_ascii=False, separators=(",", ":"))
    if hashlib.sha256(canonical.encode("utf-8")).hexdigest() != INDEX_SHA256:
        raise ValueError("Unexpected word level index; regenerate from the pinned vocabulary CSV")
    return levels


def common_words() -> tuple[dict[str, list[dict]], set[str]]:
    runtime = everyday.ROOT / "data" / "runtime"
    lessons = everyday._read_json(runtime / "lessons.json")
    diagrams = everyday._read_json(runtime / "strokes.json")
    variants = defaultdict(list)
    supported = set()
    for lesson in lessons:
        character = lesson["character"]
        if diagrams["strokes"].get(character) and diagrams["medians"].get(character):
            supported.add(character)
        for entry in lesson["words"]:
            variants[entry["chinese"]].append({"character": character, **entry})
    return variants, supported


def has_text(value: object) -> bool:
    return isinstance(value, str) and bool(value.strip())


def aligned_pinyin(chinese: str, pinyin: str) -> list[str] | None:
    text = unicodedata.normalize("NFD", pinyin.lower())
    if not re.fullmatch(r"[a-z\u0300\u0301\u0302\u0304\u0308\u030c '\"’.,!?;:()\-]*", text):
        return None
    syllables = examples.align(chinese, pinyin)
    if syllables is None:
        return None
    for character, syllable in zip(filter(examples._is_hanzi, chinese), syllables):
        base = schedule.toneless(syllable)
        marks = [c for c in unicodedata.normalize("NFD", syllable) if c in schedule.TONE_MARKS]
        if base in examples.CONSONANT_ONLY.split() and character not in "嗯唔哼呣呒噷":
            return None
        if len(marks) > 1:
            return None
        if marks:
            tone = next(tone for tone, mark in everyday.TONE_MARKS.items() if mark == marks[0])
            stressed = unicodedata.normalize("NFC", everyday._mark(base, tone, syllable))
            if stressed != syllable:
                return None
    return syllables


def uses_word(chinese: str, pinyin: str, word: str, syllables: list[str]) -> bool:
    # Spaces can separate components of a word, but a match cannot start or
    # end inside an unbroken pinyin word such as dàxuéshēng for 学生.
    pinyin = unicodedata.normalize("NFC", pinyin.lower())
    target = "[ '’-]*".join(map(re.escape, syllables))
    for match in re.finditer(rf"(?<![\w'’-]){target}(?![\w'’-])", pinyin):
        for occurrence in re.finditer(f"(?={word})", chinese):
            if aligned_pinyin(chinese[:occurrence.start()], pinyin[:match.start()].strip()) is not None:
                return True
    return False


def problems(
    rows: list[dict], excluded: dict[str, str], common: set[str],
    levels: dict[str, str], supported: set[str], *, require_complete: bool = True,
) -> list[str]:
    """Check lesson data and account for all Common words spellings."""
    if not isinstance(rows, list) or not isinstance(excluded, dict):
        return ["Expected an array of lessons and an object of exclusions"]
    issues = []
    seen = set()
    for row in rows:
        word = row.get("chinese") if isinstance(row, dict) else None
        if not isinstance(word, str) or len(word) < 2 or not all(map(examples._is_hanzi, word)):
            issues.append(f"{word!r}: chinese must be a multi-Hanzi word")
            continue
        if word in seen:
            issues.append(f"{word}: duplicate lesson")
        seen.add(word)
        missing = "".join(sorted(set(word) - supported))
        if missing:
            issues.append(f"{word}: no Hanzi lesson or stroke data for {missing}")
        if "hsk" not in row or row["hsk"] != levels.get(word):
            issues.append(f"{word}: hsk must be {levels.get(word)!r}")
        if not has_text(row.get("english")):
            issues.append(f"{word}: missing English meaning")
        pinyin = row.get("pinyin")
        syllables = aligned_pinyin(word, pinyin) if has_text(pinyin) else None
        if not syllables:
            issues.append(f"{word}: invalid word pinyin")
        sentence = row.get("sentence")
        if not isinstance(sentence, dict) or not all(
            has_text(sentence.get(key)) for key in ("chinese", "pinyin", "english")
        ):
            issues.append(f"{word}: sentence needs Chinese, pinyin and English")
            continue
        chinese = sentence["chinese"]
        if aligned_pinyin(chinese, sentence["pinyin"]) is None:
            issues.append(f"{word}: sentence pinyin does not align")
        elif syllables and not uses_word(chinese, sentence["pinyin"], word, syllables):
            issues.append(f"{word}: sentence lacks the whole word with matching pinyin")

    for word, reason in excluded.items():
        if word not in common or word in seen:
            issues.append(f"{word}: exclusion must refer to an uncataloged Common word")
        if not has_text(reason):
            issues.append(f"{word}: exclusion needs a reason")
        elif reason.startswith("Missing a Hanzi lesson or stroke data: "):
            missing = set(word) - supported
            if not missing or set(reason.split(": ", 1)[1]) != missing:
                issues.append(f"{word}: missing-character reason does not match the Hanzi data")
    if require_complete:
        pending = sorted(common - seen - excluded.keys())
        if pending:
            issues.append(f"{len(pending)} Common words still need lessons or exclusions "
                          f"(first: {', '.join(pending[:5])})")
    return issues


def resources(rows: list[dict]) -> tuple[list[dict], dict[str, list[dict]]]:
    """The widget summaries and the first dated order of each collection."""
    rows = sorted(rows, key=lambda row: row["chinese"])
    summaries = [{k: v for k, v in row.items() if k != "sentence"} for row in rows]
    members = defaultdict(list)
    for row in rows:
        members[f"hsk{row['hsk']}" if row["hsk"] else "everyday"].append(row["chinese"])
    orders = {
        collection: [{"start": EPOCH, "order": sorted(
            spellings, key=lambda word: (hashlib.sha256(word.encode("utf-8")).digest(), word))}]
        for collection, spellings in sorted(members.items())
    }
    return summaries, orders


def stale_resources(rows: list[dict]) -> list[str]:
    """Shipped word resources that no longer match the catalog."""
    return [
        f"{path.name}: missing or stale; run python3 -m tools.words bundle"
        for path, value in zip((SUMMARIES, ORDERS), resources(rows))
        if not path.exists() or everyday._read_json(path) != value
    ]


def bundle() -> None:
    """Write the resources the app ships. A started order is never rewritten."""
    summaries, orders = resources(everyday._read_json(DATA / "catalog.json"))
    if ORDERS.exists():
        today = datetime.date.today().isoformat()
        for collection, versions in everyday._read_json(ORDERS).items():
            for version in versions:
                if version["start"] <= today and version not in orders.get(collection, []):
                    raise ValueError(f"{collection} {version['start']}: this started order would "
                                     "change; add a new dated version instead")
    everyday._write_json(SUMMARIES, summaries)
    everyday._write_json(ORDERS, orders)


def check(*, require_complete: bool = True, shipped: bool = True) -> int:
    levels = read_levels()
    variants, supported = common_words()
    common = set(variants)
    rows = everyday._read_json(DATA / "catalog.json")
    excluded = everyday._read_json(DATA / "exclusions.json")
    issues = problems(rows, excluded, common, levels, supported, require_complete=False)
    if not issues and require_complete and shipped:
        issues = stale_resources(rows)
    if issues:
        print(*issues, sep="\n", file=sys.stderr)
        return 1
    included = [row["chinese"] for row in rows]
    if included != sorted(included):
        print("Word lessons must be sorted by spelling", file=sys.stderr)
        return 1
    groups = [set(included) & common, set(included) - common, set(excluded),
              common - set(included) - excluded.keys()]
    totals = [Counter(levels.get(word) for word in group) for group in groups]
    print("Collection  Existing  Added  Lessons  Excluded  Pending")
    for level in (None, *hsk.LEVELS):
        existing, added, omitted, pending = (group[level] for group in totals)
        collection = "everyday" if level is None else f"hsk{level}"
        print(f"{collection:10} {existing:8} {added:6} {existing + added:8} {omitted:9} {pending:8}")
    existing, added, omitted, pending = map(len, groups)
    print(f"{'Total':10} {existing:8} {added:6} {existing + added:8} {omitted:9} {pending:8}")
    if require_complete and pending:
        print(f"{pending} Common words still need lessons or exclusions", file=sys.stderr)
        return 1
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    levels = commands.add_parser("levels", help="Import the pinned vocabulary CSV")
    levels.add_argument("file")
    audits = commands.add_parser("check", help="Validate word lessons and report coverage")
    audits.add_argument("--allow-pending", action="store_true", help="Check entries before coverage is complete")
    commands.add_parser("pending", help="Print the remaining Common words and source variants")
    commands.add_parser("bundle", help="Write the word resources the app ships")
    args = parser.parse_args(argv)
    try:
        if args.command == "levels":
            build_levels(args.file)
        elif args.command == "check":
            return check(require_complete=not args.allow_pending)
        elif args.command == "bundle":
            if check(shipped=False):
                return 1
            bundle()
        else:
            levels = read_levels()
            variants, _ = common_words()
            covered = {row["chinese"] for row in everyday._read_json(DATA / "catalog.json")}
            excluded = everyday._read_json(DATA / "exclusions.json")
            print(json.dumps({word: {"hsk": levels.get(word), "variants": variants[word]}
                              for word in sorted(variants.keys() - covered - excluded.keys())},
                             ensure_ascii=False, indent=2))
    except (OSError, ValueError) as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
