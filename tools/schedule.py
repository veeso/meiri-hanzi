# SPDX-License-Identifier: MPL-2.0

"""Build the shuffled daily orders and the bundled lesson catalog."""
from __future__ import annotations

import argparse
import datetime
import hashlib
import io
import sys
import unicodedata
import zipfile
from typing import Callable, Iterable

from tools import everyday

DATA = everyday.ROOT / "data" / "schedule"
RUNTIME = everyday.ROOT / "data" / "runtime"
HSK_LEVELS = ("1", "2", "3", "4", "5", "6", "7-9")
FIRST = ("想", "山", "写")
TONE_MARKS = {"̄", "́", "̌", "̀"}

Conflicts = Callable[[str, str], bool]


def toneless(pinyin: str) -> str:
    """The syllable without tone marks. ü stays distinct from u."""
    decomposed = unicodedata.normalize("NFD", pinyin.strip().lower())
    kept = "".join(c for c in decomposed if c not in TONE_MARKS)
    return unicodedata.normalize("NFC", kept)


def parse_radical(value: str) -> str:
    """The Kangxi radical of the first kRSUnicode value, without simplified marks."""
    return value.split()[0].split(".")[0].replace("'", "")


def make_conflicts(
    syllables: dict[str, str], radicals: dict[str, str], groups: list[str]
) -> Conflicts:
    """True for two characters that sound or look alike."""
    sounds = {character: toneless(pinyin) for character, pinyin in syllables.items()}

    def alike(a: str, b: str) -> bool:
        if a in sounds and b in sounds and sounds[a] == sounds[b]:
            return True
        if a in radicals and b in radicals and radicals[a] == radicals[b]:
            return True
        return any(a in group and b in group for group in groups)

    return alike


def shuffle(
    characters: Iterable[str], seed: str, collection: str, conflicts: Conflicts
) -> list[str]:
    """A fixed order from the seed alone, with no alike neighbors, wrap included."""
    pending = sorted(
        set(characters),
        key=lambda c: hashlib.sha256(f"{seed}\n{collection}\n{c}".encode()).hexdigest(),
    )
    order: list[str] = []
    while pending:
        previous = order[-1] if order else None
        closing = len(pending) == 1 and len(order) >= 2
        pick = next(
            (
                index
                for index, c in enumerate(pending)
                if not (previous and conflicts(previous, c))
                and not (closing and conflicts(c, order[0]))
            ),
            None,
        )
        if pick is not None:
            order.append(pending.pop(pick))
            continue
        c = pending.pop(0)
        slot = next(
            (
                i
                for i in range(1, len(order))
                if not conflicts(order[i - 1], c) and not conflicts(c, order[i])
            ),
            None,
        )
        if slot is None:
            raise ValueError(f"{collection}: cannot place {c} without a similar neighbor")
        order.insert(slot, c)
    if len(order) > 2 and conflicts(order[-1], order[0]):
        raise ValueError(
            f"{collection}: {order[-1]} and {order[0]} are alike next to each other"
        )
    return order


def build_schedules(
    bundled: dict[str, list[dict]],
    records: list[dict],
    members: dict[str, list[str]],
    conflicts: Conflicts,
    today: datetime.date,
) -> dict[str, list[dict]]:
    """Add the recorded versions. A version that has started is never rewritten."""
    built = {
        collection: [dict(version) for version in versions]
        for collection, versions in bundled.items()
    }
    wanted = sorted({c for record in records for c in record["collections"]})
    for record in records:
        for collection in record["collections"]:
            versions = built.setdefault(collection, [])
            current = next((v for v in versions if v["start"] == record["start"]), None)
            if current is not None and current["start"] <= today.isoformat():
                continue
            fresh = {
                "start": record["start"],
                "order": shuffle(members[collection], record["seed"], collection, conflicts),
            }
            if current is not None:
                versions[versions.index(current)] = fresh
            else:
                versions.append(fresh)
                versions.sort(key=lambda v: v["start"])
    return {collection: built[collection] for collection in wanted}


def bundle_lessons(everyday_lessons: list[dict], hsk: list[dict]) -> list[dict]:
    """Everyday and HSK lessons with the website samples first."""
    lessons = {}
    for lesson in everyday_lessons + hsk:
        if lesson["character"] in lessons:
            raise ValueError(f"{lesson['character']}: appears in more than one catalog")
        lessons[lesson["character"]] = lesson
    missing = [c for c in FIRST if c not in lessons]
    if missing:
        raise ValueError(f"Missing sample lessons: {''.join(missing)}")
    rest = [lesson for lesson in everyday_lessons + hsk if lesson["character"] not in FIRST]
    return [lessons[c] for c in FIRST] + rest


def neighbor_problems(
    bundled: dict[str, list[dict]], records: list[dict], conflicts: Conflicts
) -> list[str]:
    """One message per missing version or alike neighbors, wrap included."""
    problems = []
    for record in records:
        start = record["start"]
        for collection in record["collections"]:
            version = next((v for v in bundled.get(collection, []) if v["start"] == start), None)
            if version is None:
                problems.append(f"{collection} {start}: missing")
                continue
            order = version["order"]
            pairs = list(zip(order, order[1:]))
            if len(order) > 2:
                pairs.append((order[-1], order[0]))
            for a, b in pairs:
                if conflicts(a, b):
                    problems.append(
                        f"{collection} {start}: {a} and {b} are alike next to each other"
                    )
    return problems


def load_radicals(path: str | None) -> dict[str, str]:
    """The Kangxi radical of every character, from kRSUnicode."""
    data = everyday._fetch(everyday.UNIHAN_URL, everyday.UNIHAN_SHA256, path)
    radicals: dict[str, str] = {}
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        for name in archive.namelist():
            if not (name.startswith("Unihan_") and name.endswith(".txt")):
                continue
            for line in archive.read(name).decode("utf-8").splitlines():
                if line.startswith("#") or not line:
                    continue
                code, key, value = line.split("\t", 2)
                if key == "kRSUnicode":
                    radicals[chr(int(code[2:], 16))] = parse_radical(value)
    return radicals


def _load(args: argparse.Namespace):
    seeds = everyday._read_json(DATA / "seeds.json")
    catalog = everyday._read_json(everyday.DATA / "catalog.json")
    hsk_catalog = everyday._read_json(everyday.ROOT / "data" / "hsk" / "hsk-catalog.json")
    levels = everyday._read_json(everyday.ROOT / "data" / "hsk" / "levels.json")["levels"]
    for group in seeds["lookalikes"]:
        for character in group:
            if not unicodedata.name(character, "").startswith("CJK UNIFIED IDEOGRAPH"):
                raise ValueError(f"Not a single Chinese character in a group: {character!r}")
    members = {"everyday": [lesson["character"] for lesson in catalog]}
    for level in HSK_LEVELS:
        members[f"hsk{level}"] = list(levels[level])
    syllables = {
        lesson["character"]: lesson["readings"][0]["pinyin"] for lesson in catalog + hsk_catalog
    }
    conflicts = make_conflicts(syllables, load_radicals(args.unihan), seeds["lookalikes"])
    return seeds, catalog, hsk_catalog, members, conflicts


def run_build(args: argparse.Namespace) -> None:
    seeds, catalog, hsk_catalog, members, conflicts = _load(args)
    today = datetime.date.fromisoformat(args.today) if args.today else datetime.date.today()
    path = RUNTIME / "schedules.json"
    built = build_schedules(
        everyday._read_json(path), seeds["versions"], members, conflicts, today
    )
    everyday._write_json(path, built)
    everyday._write_json(RUNTIME / "lessons.json", bundle_lessons(catalog, hsk_catalog))
    for collection, versions in built.items():
        print(f"{collection}: {len(versions)} version(s), {len(versions[-1]['order'])} characters")


def run_check(args: argparse.Namespace) -> None:
    seeds, _, _, _, conflicts = _load(args)
    problems = neighbor_problems(
        everyday._read_json(RUNTIME / "schedules.json"), seeds["versions"], conflicts
    )
    for problem in problems:
        print(problem)
    if problems:
        sys.exit(1)


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(prog="tools.schedule")
    commands = parser.add_subparsers(dest="command", required=True)
    build_parser = commands.add_parser("build")
    build_parser.add_argument("--unihan")
    build_parser.add_argument("--today")
    build_parser.set_defaults(run=run_build)
    check_parser = commands.add_parser("check")
    check_parser.add_argument("--unihan")
    check_parser.set_defaults(run=run_check)
    args = parser.parse_args(argv)
    args.run(args)


if __name__ == "__main__":
    main()
