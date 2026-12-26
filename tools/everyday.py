# SPDX-License-Identifier: MPL-2.0

"""Curate the Everyday Chinese collection: rank, select, draft and check."""
from __future__ import annotations

import argparse
import hashlib
import io
import json
from pathlib import Path
import re
import sys
import unicodedata
import urllib.request
import zipfile
from typing import Iterable

CEDICT_URL = "https://www.mdbg.net/chinese/export/cedict/cedict_1_0_ts_utf-8_mdbg.txt.gz"
CEDICT_DATE = "2026-12-19T04:38:49Z"
CEDICT_SHA256 = "ecba87f22082508c3df08bfb74089b8691127fc8688cdf4ba0149af6870551a0"
MIN_WORD_FREQUENCY = 1e-6
SKIPPED_SENSES = (
    "variant of", "old variant of", "surname", "see ", "used in", "cl:", "abbr. for",
)
ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data" / "everyday"
UNIHAN_URL = "https://www.unicode.org/Public/17.0.0/ucd/Unihan.zip"
UNIHAN_SHA256 = "f7a48b2b545acfaa77b2d607ae28747404ce02baefee16396c5d2d7a8ef34b5e"
LEVEL_ONE = 3500
VOWELS = "aeiouü"
TONE_MARKS = {1: "̄", 2: "́", 3: "̌", 4: "̀"}
SYLLABLE = re.compile(r"^([A-Za-z:]+)([1-5])$")


def numbered_to_marks(numbered: str) -> str:
    """Convert numbered pinyin such as "xue2 sheng5" to tone-marked pinyin."""
    syllables = numbered.split(" ")
    if not numbered or not all(syllables):
        raise ValueError(f"Invalid pinyin: {numbered!r}")
    result = ""
    for index, syllable in enumerate(syllables):
        match = SYLLABLE.match(syllable)
        if not match:
            raise ValueError(f"Invalid pinyin syllable: {syllable!r}")
        letters, tone = match.group(1), int(match.group(2))
        letters = letters.replace("u:", "ü").replace("U:", "Ü").replace("v", "ü")
        if ":" in letters:
            raise ValueError(f"Invalid pinyin syllable: {syllable!r}")
        capital = letters[0].isupper()
        letters = letters.lower()
        if tone != 5 and letters != "r":
            letters = _mark(letters, tone, syllable)
        if capital:
            letters = letters[0].upper() + letters[1:]
        if index and letters[0].lower() in "aoe":
            result += "'"
        result += letters
    return unicodedata.normalize("NFC", result)


def _mark(letters: str, tone: int, syllable: str) -> str:
    """Put the tone mark on a or e, else the o of ou, else the last vowel."""
    position = next((i for i, c in enumerate(letters) if c in "ae"), None)
    if position is None and "ou" in letters:
        position = letters.index("ou")
    if position is None:
        vowels = [i for i, c in enumerate(letters) if c in VOWELS]
        if vowels:
            position = vowels[-1]
        else:
            nasals = [i for i, c in enumerate(letters) if c in "mn"]
            if not nasals:
                raise ValueError(f"Invalid pinyin syllable: {syllable!r}")
            position = nasals[0]
    return letters[: position + 1] + TONE_MARKS[tone] + letters[position + 1 :]


def rank_characters(
    word_freqs: dict[str, float], tgh: dict[str, int]
) -> list[str]:
    """Rank level-1 characters by the summed frequency of the words using them."""
    totals = {c: 0.0 for c, index in tgh.items() if index <= LEVEL_ONE}
    for word, frequency in word_freqs.items():
        for character in word:
            if character in totals:
                totals[character] += frequency
    return sorted(totals, key=lambda c: (-totals[c], tgh[c]))


def select(
    ranked: list[str],
    starters: list[str],
    anchors: dict[str, str],
    exclude: dict[str, str],
    has_strokes: set[str],
    size: int = 3000,
) -> list[dict]:
    """Pick `size` characters: starters and anchors first, then by rank."""
    positions = {c: i + 1 for i, c in enumerate(ranked)}
    sources: dict[str, str] = {}
    for source, characters in (
        ("anchor", [c for chars in anchors.values() for c in chars]),
        ("starter", starters),
    ):
        for character in characters:
            if character in exclude:
                raise ValueError(f"{character}: required but excluded")
            if character not in positions:
                raise ValueError(f"{character}: required but not ranked")
            if character not in has_strokes:
                raise ValueError(f"{character}: required but has no stroke data")
            sources[character] = source
    if len(sources) > size:
        raise ValueError("More required characters than the selection size")
    for character in ranked:
        if len(sources) >= size:
            break
        if character not in sources and character not in exclude and character in has_strokes:
            sources[character] = "frequency"
    if len(sources) < size:
        raise ValueError(f"Only {len(sources)} usable characters for size {size}")
    return [
        {"character": c, "rank": positions[c], "source": sources[c]}
        for c in sorted(sources, key=positions.__getitem__)
    ]


def draft_lesson(character: str, mandarin: str, definition: str) -> dict:
    """Draft one lesson: first Unihan reading, first two senses, no words."""
    senses = [s.strip() for s in definition.split(";") if s.strip()]
    return {
        "character": character,
        "readings": [{
            "pinyin": mandarin.split()[0] if mandarin else "",
            "meanings": senses[:2],
        }],
        "words": [],
    }


def draft_lessons(
    selection: list[dict], existing: list[dict], starters: list[dict]
) -> list[dict]:
    """Build the catalog in `kTGH` order, keeping starter and edited entries."""
    kept = {lesson["character"]: lesson for lesson in existing}
    kept.update({lesson["character"]: lesson for lesson in starters})
    lessons = []
    for entry in sorted(selection, key=lambda e: e["tgh"]):
        character = entry["character"]
        if character in kept:
            lessons.append(kept[character])
            continue
        lessons.append(draft_lesson(character, entry["mandarin"], entry["definition"]))
    return lessons


def consistency_problems(
    curation: dict,
    selection: list[dict],
    catalog: list[dict],
    candidates: dict | None,
    has_strokes: set[str],
) -> list[str]:
    """One message per problem across the curation data. Empty means consistent."""
    problems = []
    chosen = [entry["character"] for entry in selection]
    if len(chosen) != curation["size"]:
        problems.append(f"size: {len(chosen)} selected, expected {curation['size']}")
    if len(set(chosen)) != len(chosen):
        problems.append("size: duplicate characters in the selection")
    selected = set(chosen)
    for item in curation["exclude"]:
        if item["character"] in selected:
            problems.append(f"{item['character']}: excluded but selected")
    for topic, characters in curation["anchors"].items():
        for character in characters:
            if character not in selected:
                problems.append(f"{character}: anchor for {topic} is not selected")
    for entry in selection:
        if entry["tgh"] > LEVEL_ONE:
            problems.append(f"{entry['character']}: outside level 1")
    expected = [e["character"] for e in sorted(selection, key=lambda e: e["tgh"])]
    if [lesson["character"] for lesson in catalog] != expected:
        problems.append("catalog order: catalog must match the selection by kTGH index")
    for character in chosen:
        if character not in has_strokes:
            problems.append(f"{character}: stroke data is missing or broken")
        if candidates is not None:
            entry = candidates.get(character)
            if not entry or not (entry.get("words") or str(entry.get("gap", "")).strip()):
                problems.append(f"{character}: no candidate words or recorded gap")
    return problems


def parse_cedict(
    lines: Iterable[str],
) -> tuple[str, list[tuple[str, str, list[str]]]]:
    """Read the release date and (simplified, numbered pinyin, senses) entries."""
    date = ""
    entries = []
    for line in lines:
        line = line.rstrip("\n")
        if line.startswith("#! date="):
            date = line[len("#! date="):]
        elif line and not line.startswith("#"):
            match = re.match(r"^\S+ (\S+) \[([^\]]*)\] /(.*)/$", line)
            if match:
                entries.append((
                    match.group(1), match.group(2), match.group(3).split("/")
                ))
    return date, entries


def candidate_words(
    character: str,
    entries: list[tuple[str, str, list[str]]],
    word_freqs: dict[str, float],
    limit: int = 5,
) -> list[dict]:
    """Common two to four character words containing `character`."""
    found: dict[str, dict] = {}
    for word, numbered, senses in entries:
        if character not in word or word in found or not 2 <= len(word) <= 4:
            continue
        if not re.fullmatch(r"[\u4e00-\u9fff]+", word):
            continue
        if any(syllable[:1].isupper() for syllable in numbered.split(" ")):
            continue
        if word_freqs.get(word, 0.0) < MIN_WORD_FREQUENCY:
            continue
        meanings = [
            re.sub(r"\s*\(CL:[^)]*\)", "", sense).strip()
            for sense in senses
            if not sense.lower().startswith(SKIPPED_SENSES)
        ]
        meanings = [m for m in meanings if m]
        if not meanings:
            continue
        found[word] = {
            "chinese": word,
            "pinyin": numbered_to_marks(numbered),
            "english": meanings[0],
        }
    ranked = sorted(found, key=lambda w: (-word_freqs[w], w))
    return [found[word] for word in ranked[:limit]]


def _read_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def _write_json(path: Path, value) -> None:
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def _fetch(url: str, sha256: str, path: str | None) -> bytes:
    if path:
        data = Path(path).read_bytes()
    else:
        with urllib.request.urlopen(url, timeout=120) as response:
            data = response.read()
    if hashlib.sha256(data).hexdigest() != sha256:
        raise ValueError(f"Unexpected digest for {url}")
    return data


def load_unihan(path: str | None) -> dict[str, dict[str, str]]:
    """Read kTGH (level 1 only), kMandarin, kHanyuPinlu and kDefinition."""
    data = _fetch(UNIHAN_URL, UNIHAN_SHA256, path)
    wanted = {"kTGH", "kMandarin", "kHanyuPinlu", "kDefinition"}
    fields: dict[str, dict[str, str]] = {}
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        for name in ("Unihan_OtherMappings.txt", "Unihan_Readings.txt"):
            for line in archive.read(name).decode("utf-8").splitlines():
                if line.startswith("#") or not line:
                    continue
                code, key, value = line.split("\t", 2)
                if key in wanted:
                    character = chr(int(code[2:], 16))
                    fields.setdefault(character, {})[key] = value
    return fields


def load_strokes(path: str | None) -> set[str]:
    """Characters with a complete Make Me a Hanzi stroke diagram."""
    from tools import strokes

    data = _fetch(strokes.SOURCE, strokes.SHA256, path)
    complete = set()
    for line in data.splitlines():
        record = json.loads(line)
        if record["strokes"] and len(record["medians"]) == len(record["strokes"]):
            complete.add(record["character"])
    return complete


def _tgh_index(fields: dict[str, dict[str, str]]) -> dict[str, int]:
    index = {}
    for character, values in fields.items():
        value = values.get("kTGH", "")
        if value.startswith("2013:"):
            index[character] = int(value[5:])
    return index


def run_select(args: argparse.Namespace) -> None:
    import wordfreq

    fields = load_unihan(args.unihan)
    tgh = {c: i for c, i in _tgh_index(fields).items() if i <= LEVEL_ONE}
    has_strokes = load_strokes(args.graphics)
    curation = _read_json(DATA / "curation.json")
    starters = _read_json(ROOT / "data" / "runtime" / "lessons.json")
    ranked = rank_characters(wordfreq.get_frequency_dict("zh", "large"), tgh)
    chosen = select(
        ranked,
        [lesson["character"] for lesson in starters],
        curation["anchors"],
        {item["character"]: item["reason"] for item in curation["exclude"]},
        has_strokes,
        curation["size"],
    )
    characters = []
    for entry in chosen:
        values = fields[entry["character"]]
        characters.append({
            **entry,
            "tgh": tgh[entry["character"]],
            "mandarin": values.get("kMandarin", ""),
            "pinlu": values.get("kHanyuPinlu", ""),
            "definition": values.get("kDefinition", ""),
        })
    _write_json(DATA / "selection.json", {
        "notice": (
            "Ranks derive from wordfreq 3.1.1 data (CC BY-SA 4.0, includes "
            "SUBTLEX-CH). Readings and definitions come from Unihan 17.0.0 "
            "(Unicode License v3). See NOTICE.md."
        ),
        "sources": {
            "frequency": "wordfreq 3.1.1, zh, large",
            "unihan": UNIHAN_URL,
            "unihan_sha256": UNIHAN_SHA256,
        },
        "characters": characters,
    })
    catalog_path = DATA / "catalog.json"
    existing = _read_json(catalog_path) if catalog_path.exists() else []
    _write_json(catalog_path, draft_lessons(characters, existing, starters))
    print(f"Selected {len(characters)} characters")


def run_check(args: argparse.Namespace) -> None:
    candidates_path = DATA / "candidates.json"
    candidates = _read_json(candidates_path)["characters"] if candidates_path.exists() else None
    problems = consistency_problems(
        _read_json(DATA / "curation.json"),
        _read_json(DATA / "selection.json")["characters"],
        _read_json(DATA / "catalog.json"),
        candidates,
        load_strokes(args.graphics),
    )
    for problem in problems:
        print(problem)
    if problems:
        sys.exit(1)


def build_candidates(
    characters: Iterable[str],
    entries: list[tuple[str, str, list[str]]],
    word_freqs: dict[str, float],
) -> dict[str, dict]:
    """Candidate words per character, or a recorded gap when none is common."""
    built = {}
    for character in characters:
        words = candidate_words(character, entries, word_freqs)
        built[character] = (
            {"words": words}
            if words
            else {
                "words": [],
                "gap": "no CC-CEDICT word with frequency of at least one per million",
            }
        )
    return built


def write_candidates(path: Path, characters: Iterable[str], cedict: str) -> None:
    """Write candidate words for `characters` from the pinned CC-CEDICT file."""
    import gzip

    import wordfreq

    data = Path(cedict).read_bytes()
    if hashlib.sha256(data).hexdigest() != CEDICT_SHA256:
        raise ValueError("Unexpected CC-CEDICT digest")
    date, entries = parse_cedict(gzip.decompress(data).decode("utf-8").splitlines())
    if date != CEDICT_DATE:
        raise ValueError(f"Unexpected CC-CEDICT date {date}")
    word_freqs = wordfreq.get_frequency_dict("zh", "large")
    built = build_candidates(characters, entries, word_freqs)
    _write_json(path, {
        "notice": (
            "Adapted from CC-CEDICT (CC BY-SA 4.0), ranked with wordfreq 3.1.1 "
            "data (CC BY-SA 4.0). Unreviewed candidates for #10. See NOTICE.md."
        ),
        "source": {
            "url": CEDICT_URL,
            "date": CEDICT_DATE,
            "sha256": CEDICT_SHA256,
            "license": "CC BY-SA 4.0",
        },
        "characters": built,
    })
    gaps = sum(1 for value in built.values() if "gap" in value)
    print(f"Wrote candidates for {len(built)} characters, {gaps} gaps")


def run_candidates(args: argparse.Namespace) -> None:
    selection = _read_json(DATA / "selection.json")["characters"]
    write_candidates(DATA / "candidates.json", [e["character"] for e in selection], args.cedict)


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(prog="tools.everyday")
    commands = parser.add_subparsers(dest="command", required=True)
    select_parser = commands.add_parser("select")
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
