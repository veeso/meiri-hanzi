# SPDX-License-Identifier: MPL-2.0

"""Prepare and check common words and example sentences (#10)."""
from __future__ import annotations

import argparse
from functools import lru_cache
import sys
import unicodedata
from typing import Optional

from tools import everyday, schedule

DATA = everyday.ROOT / "data" / "examples"
HSK_CATALOG = everyday.ROOT / "data" / "hsk" / "hsk-catalog.json"
STATUSES = ("pending", "drafted", "reviewed")
MAX_SYLLABLE = 6
CONSONANT_ONLY = "m n ng hm hng"

# Toneless Hanyu Pinyin syllables, as in ios/Tests/LessonCheck.swift, plus interjections.
SYLLABLES = frozenset(
    ("""
a ai an ang ao e ei en eng er ê o ou
ba bai ban bang bao bei ben beng bi bian biao bie bin bing bo bu
pa pai pan pang pao pei pen peng pi pian piao pie pin ping po pou pu
ma mai man mang mao me mei men meng mi mian miao mie min ming miu mo mou mu
fa fan fang fei fen feng fo fou fu
da dai dan dang dao de dei den deng di dia dian diao die ding diu dong dou du duan dui dun duo
ta tai tan tang tao te teng ti tian tiao tie ting tong tou tu tuan tui tun tuo
na nai nan nang nao ne nei nen neng ni nia nian niang niao nie nin ning niu nong nou nu nuan nun nuo nü nüe
la lai lan lang lao le lei leng li lia lian liang liao lie lin ling liu lo long lou lu luan lun luo lü lüe
ga gai gan gang gao ge gei gen geng gong gou gu gua guai guan guang gui gun guo
ka kai kan kang kao ke ken keng kong kou ku kua kuai kuan kuang kui kun kuo
ha hai han hang hao he hei hen heng hong hou hu hua huai huan huang hui hun huo
ji jia jian jiang jiao jie jin jing jiong jiu ju juan jue jun
qi qia qian qiang qiao qie qin qing qiong qiu qu quan que qun
xi xia xian xiang xiao xie xin xing xiong xiu xu xuan xue xun
zha zhai zhan zhang zhao zhe zhei zhen zheng zhi zhong zhou zhu zhua zhuai zhuan zhuang zhui zhun zhuo
cha chai chan chang chao che chen cheng chi chong chou chu chua chuai chuan chuang chui chun chuo
sha shai shan shang shao she shei shen sheng shi shou shu shua shuai shuan shuang shui shun shuo
ran rang rao re ren reng ri rong rou ru rua ruan rui run ruo
za zai zan zang zao ze zei zen zeng zi zong zou zu zuan zui zun zuo
ca cai can cang cao ce cen ceng ci cong cou cu cuan cui cun cuo
sa sai san sang sao se sei sen seng si song sou su suan sui sun suo
ya yan yang yao ye yi yin ying yo yong you yu yuan yue yun
wa wai wan wang wei wen weng wo wu
""" + CONSONANT_ONLY).split()
)

SOURCES = [
    f"CC-CEDICT release {everyday.CEDICT_DATE}, SHA-256 {everyday.CEDICT_SHA256}",
    "wordfreq 3.1.1, zh, large",
]
CREDITS = (
    "CC-CEDICT (https://cc-cedict.org), maintained by MDBG and its contributors. "
    "wordfreq by Robyn Speer, including SUBTLEX-CH by Cai and Brysbaert."
)
TERMS = (
    "Words: adapted from CC-CEDICT, shared under CC BY-SA 4.0 "
    "(https://creativecommons.org/licenses/by-sa/4.0/). Sentences: written for "
    "Meiri Hanzi, Copyright 2026 veeso.dev di Christian Visintin, CC BY-SA 4.0."
)
NOTICE = (
    "Batch records for the common words and example sentences of #10. "
    "See docs/examples.md and NOTICE.md."
)


def _is_hanzi(character: str) -> bool:
    return unicodedata.name(character, "").startswith("CJK UNIFIED IDEOGRAPH")


def _clusters(token: str) -> list[str]:
    """Letters of an NFD token, each with its combining marks."""
    result: list[str] = []
    for character in token:
        if unicodedata.category(character).startswith("M") and result:
            result[-1] += character
        else:
            result.append(character)
    return result


def _tokens(pinyin: str) -> Optional[list[list[str]]]:
    """Runs of letters between separators, or None when the text holds a digit."""
    text = unicodedata.normalize("NFD", pinyin.lower())
    if any(c.isdigit() for c in text):
        return None
    tokens: list[str] = []
    current = ""
    for character in text:
        if character.isalpha() or unicodedata.category(character).startswith("M"):
            current += character
        elif current:
            tokens.append(current)
            current = ""
    if current:
        tokens.append(current)
    return [_clusters(token) for token in tokens]


def align(chinese: str, pinyin: str) -> Optional[list[str]]:
    """One lowercase syllable per Hanzi of `chinese`, or None when none fits."""
    hanzi = [c for c in chinese if _is_hanzi(c)]
    tokens = _tokens(pinyin)
    if tokens is None or any(c.isdigit() for c in chinese):
        return None

    def written(clusters: list[str]) -> str:
        return unicodedata.normalize("NFC", "".join(clusters))

    @lru_cache(maxsize=None)
    def solve(token: int, start: int, index: int) -> Optional[tuple[str, ...]]:
        if token == len(tokens):
            return () if index == len(hanzi) else None
        clusters = tokens[token]
        if start == len(clusters):
            return solve(token + 1, 0, index)
        if index == len(hanzi) or (start > 0 and clusters[start][0] in "aoe"):
            return None
        for end in range(min(start + MAX_SYLLABLE + 1, len(clusters)), start, -1):
            piece = clusters[start:end]
            toneless = schedule.toneless(written(piece))
            if toneless in SYLLABLES:
                rest = solve(token, end, index + 1)
                if rest is not None:
                    return (written(piece),) + rest
            stem = piece[:-1]
            if (
                piece[-1] == "r"
                and toneless != "er"
                and schedule.toneless(written(stem)) in SYLLABLES
                and index + 1 < len(hanzi)
                and hanzi[index + 1] == "儿"
            ):
                rest = solve(token, end, index + 2)
                if rest is not None:
                    return (written(stem), "r") + rest
        return None

    result = solve(0, 0, 0)
    return None if result is None else list(result)


def _tones(syllable: str) -> set[str]:
    return {c for c in unicodedata.normalize("NFD", syllable) if c in schedule.TONE_MARKS}


def reads_as(syllable: str, reading: str) -> bool:
    """True when `syllable` spells `reading`, or its neutral form without a tone mark."""
    if schedule.toneless(syllable) != schedule.toneless(reading):
        return False
    return not _tones(syllable) or _tones(syllable) == _tones(reading)


def _spelled_reading(character: str, syllable: str, readings: list[str]) -> bool:
    if character == "儿" and syllable == "r":
        return any(schedule.toneless(r) == "er" for r in readings)
    return any(reads_as(syllable, r) for r in readings)


def reading_problems(lesson: dict) -> list[str]:
    """One message per word or sentence that misspells or misreads the lesson character."""
    character = lesson["character"]
    readings = [r["pinyin"] for r in lesson["readings"]]
    entries = [(f"word {w['chinese']}", w) for w in lesson.get("words", [])]
    if lesson.get("sentence"):
        entries.append(("sentence", lesson["sentence"]))
    problems = []
    for label, entry in entries:
        syllables = align(entry["chinese"], entry["pinyin"])
        if syllables is None:
            problems.append(f"{character}: {label} pinyin does not match its Hanzi")
            continue
        hanzi = [c for c in entry["chinese"] if _is_hanzi(c)]
        for c, syllable in zip(hanzi, syllables):
            if c == character and not _spelled_reading(character, syllable, readings):
                problems.append(
                    f"{character}: {label} reads {character} as {syllable}, not a lesson reading"
                )
                break
    return problems


def prefill(lesson: dict, candidates: list[dict], limit: int = 3) -> list[dict]:
    """The lesson's words, or the first candidates that use a taught reading."""
    if lesson.get("words"):
        return lesson["words"]
    kept = []
    for candidate in candidates:
        probe = {**lesson, "words": [candidate], "sentence": None}
        if not reading_problems(probe):
            kept.append(dict(candidate))
        if len(kept) == limit:
            break
    return kept


def plan_batches(everyday_characters: list[str], hsk_only: list[str], size: int = 300) -> list[dict]:
    """Pending batches: Everyday characters in the given order, then the HSK-only ones."""
    planned = []
    for collection, characters in (("everyday", everyday_characters), ("hsk", hsk_only)):
        for start in range(0, len(characters), size):
            planned.append({
                "id": len(planned) + 1,
                "collection": collection,
                "characters": "".join(characters[start:start + size]),
                "status": "pending",
                "sources": list(SOURCES),
                "credits": CREDITS,
                "terms": TERMS,
                "changes": "",
                "gaps": {},
                "corrections": {},
            })
    return planned


def _blank(value: object) -> bool:
    return not str(value).strip()


def manifest_problems(manifest: dict, everyday_lessons: list[dict], hsk_lessons: list[dict]) -> list[str]:
    """One message per problem in the batch record and in the lessons it covers."""
    lessons = {"everyday": {}, "hsk": {}}
    for collection, found in (("everyday", everyday_lessons), ("hsk", hsk_lessons)):
        for lesson in found:
            lessons[collection][lesson["character"]] = lesson
    problems = []
    first_batch: dict[str, int] = {}
    for position, entry in enumerate(manifest["batches"], start=1):
        number = entry["id"]
        if number != position:
            problems.append(f"batch {number}: id must be {position}")
        if entry["status"] not in STATUSES:
            problems.append(f"batch {number}: unknown status {entry['status']}")
        for field in ("sources", "credits", "terms"):
            value = entry[field]
            if not value or (isinstance(value, str) and _blank(value)):
                problems.append(f"batch {number}: missing {field}")
        if entry["status"] in ("drafted", "reviewed") and _blank(entry["changes"]):
            problems.append(f"batch {number}: drafted without changes")
        collection = entry["collection"]
        for character in entry["characters"]:
            if character in first_batch:
                problems.append(f"{character}: in batches {first_batch[character]} and {number}")
            else:
                first_batch[character] = number
            if character not in lessons[collection]:
                problems.append(f"{character}: batch {number} has no {collection} lesson for it")
        for character, reason in entry["gaps"].items():
            if character not in entry["characters"]:
                problems.append(f"{character}: gap recorded outside batch {number}")
                continue
            if _blank(reason):
                problems.append(f"{character}: gap needs a reason")
            if lessons[collection].get(character, {}).get("words"):
                problems.append(f"{character}: gap recorded but the lesson has words")
        if "corrections" not in entry:
            problems.append(f"batch {number}: missing corrections")
            continue
        for character, note in entry["corrections"].items():
            if character not in entry["characters"]:
                problems.append(f"{character}: correction recorded outside batch {number}")
            elif _blank(note):
                problems.append(f"{character}: correction needs a note")
    ordered = list(lessons["everyday"].values()) + list(lessons["hsk"].values())
    for lesson in ordered:
        if lesson["character"] not in first_batch:
            problems.append(f"{lesson['character']}: in no batch")
    for lesson in ordered:
        problems.extend(reading_problems(lesson))
    return problems


def run_batches(args: argparse.Namespace) -> None:
    path = DATA / "batches.json"
    if path.exists():
        raise SystemExit("data/examples/batches.json exists")
    selection = everyday._read_json(everyday.DATA / "selection.json")["characters"]
    ranked = [e["character"] for e in sorted(selection, key=lambda e: e["rank"])]
    hsk = [l["character"] for l in everyday._read_json(HSK_CATALOG)]
    batches = plan_batches(ranked, hsk)
    DATA.mkdir(parents=True, exist_ok=True)
    everyday._write_json(path, {"notice": NOTICE, "batches": batches})
    print(f"Wrote {len(batches)} batches")


def run_draft(args: argparse.Namespace) -> None:
    batches = everyday._read_json(DATA / "batches.json")["batches"]
    batch = next((b for b in batches if b["id"] == args.id), None)
    if batch is None:
        raise SystemExit(f"No batch {args.id}")
    catalog_path, candidates_path = (
        (everyday.DATA / "catalog.json", everyday.DATA / "candidates.json")
        if batch["collection"] == "everyday"
        else (HSK_CATALOG, HSK_CATALOG.parent / "candidates.json")
    )
    catalog = everyday._read_json(catalog_path)
    candidates = everyday._read_json(candidates_path)["characters"]
    missing = []
    count = 0
    for lesson in catalog:
        if lesson["character"] not in batch["characters"]:
            continue
        lesson["words"] = prefill(lesson, candidates.get(lesson["character"], {}).get("words", []))
        count += 1
        if not lesson["words"]:
            missing.append(lesson["character"])
    everyday._write_json(catalog_path, catalog)
    print(f"Pre-filled {count} lessons; no candidate: {''.join(missing)}")


def run_check(args: argparse.Namespace) -> None:
    problems = manifest_problems(
        everyday._read_json(DATA / "batches.json"),
        everyday._read_json(everyday.DATA / "catalog.json"),
        everyday._read_json(HSK_CATALOG),
    )
    for problem in problems:
        print(problem)
    if problems:
        sys.exit(1)


def main(argv: Optional[list[str]] = None) -> None:
    parser = argparse.ArgumentParser(prog="tools.examples")
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("batches").set_defaults(run=run_batches)
    draft_parser = commands.add_parser("draft")
    draft_parser.add_argument("id", type=int)
    draft_parser.set_defaults(run=run_draft)
    commands.add_parser("check").set_defaults(run=run_check)
    args = parser.parse_args(argv)
    args.run(args)


if __name__ == "__main__":
    main()
