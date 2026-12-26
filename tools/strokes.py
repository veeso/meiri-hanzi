# SPDX-License-Identifier: MPL-2.0

"""Rebuild the app's separate Arphic-licensed stroke resource."""
import hashlib
import json
from pathlib import Path
import sys
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
REVISION = "bddc96d41bef78427ed0e034e9f7e31d71fd1b92"
SOURCE = f"https://raw.githubusercontent.com/skishore/makemeahanzi/{REVISION}/graphics.txt"
SHA256 = "a28c478b5178e98f67f510b2d52fde08a69dc664654ef43498253b9b764d46ee"


def unique_lesson_fields(pairs):
    fields = {}
    for key, value in pairs:
        if key in fields:
            raise ValueError(f"lessons.json: duplicate JSON field {key!r}")
        fields[key] = value
    return fields


def main():
    if len(sys.argv) > 1:
        data = Path(sys.argv[1]).read_bytes()
    else:
        with urllib.request.urlopen(SOURCE, timeout=60) as response:
            data = response.read()
    if hashlib.sha256(data).hexdigest() != SHA256:
        raise ValueError("Unexpected graphics.txt digest")

    runtime = ROOT / "data/runtime"
    license_text = ROOT / "data/licenses/ARPHICPL.TXT"
    lessons = json.loads(
        (runtime / "lessons.json").read_text(encoding="utf-8"),
        object_pairs_hook=unique_lesson_fields,
    )
    characters = {lesson["character"] for lesson in lessons}
    if len(characters) != len(lessons):
        raise ValueError("Duplicate characters")
    strokes = {}
    medians = {}
    for line in data.splitlines():
        record = json.loads(line)
        character = record["character"]
        if character in characters and record["strokes"]:
            if len(record["medians"]) != len(record["strokes"]):
                raise ValueError(f"Median count mismatch for {character}")
            strokes[character] = record["strokes"]
            medians[character] = record["medians"]
    missing = characters - strokes.keys()
    if missing:
        raise ValueError(f"Missing stroke data for {missing}")

    samples = []
    for lesson in lessons[:3]:
        character = lesson["character"]
        readings = lesson.get("readings")
        primary = readings[0] if isinstance(readings, list) and readings else None
        pinyin = primary.get("pinyin") if isinstance(primary, dict) else None
        meanings = primary.get("meanings") if isinstance(primary, dict) else None
        if (
            not isinstance(pinyin, str)
            or not pinyin.strip()
            or not isinstance(meanings, list)
            or not 1 <= len(meanings) <= 2
            or not all(
                isinstance(meaning, str) and meaning.strip() for meaning in meanings
            )
        ):
            raise ValueError(
                f"{character}: missing or incomplete primary reading for website sample"
            )
        samples.append(
            {
                "character": character,
                "pinyin": pinyin,
                "meanings": meanings,
                "strokes": strokes[character],
            }
        )

    resource = {
        "notice": "2026-12-18 Meiri Hanzi selected lesson characters from Make Me a Hanzi and indexed outlines and medians by character. The widget outlines and website samples omit the medians. Copyright (C) 1999 Arphic Technology Co., Ltd. Redistributable under the Arphic Public License. See ARPHICPL.TXT.",
        "source": SOURCE,
        "strokes": strokes,
        "medians": medians,
    }
    (runtime / "strokes.json").write_text(
        json.dumps(resource, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )

    glyphs = "".join(
        f"{lesson['character']}\t" + "\t".join(strokes[lesson["character"]]) + "\n"
        for lesson in lessons
    )
    widget = ROOT / "ios/Widget"
    (widget / "glyphs.txt").write_text(
        f"# {resource['notice']}\n{glyphs}", encoding="utf-8", newline="\n"
    )
    (widget / "ARPHICPL.TXT").write_bytes(license_text.read_bytes())

    demo = {
        "notice": resource["notice"],
        "source": SOURCE,
        "samples": samples,
    }
    assets = ROOT / "site/assets"
    (assets / "samples.json").write_text(
        json.dumps(demo, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    (assets / "ARPHICPL.TXT").write_bytes(license_text.read_bytes())


if __name__ == "__main__":
    main()
