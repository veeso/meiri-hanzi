# SPDX-License-Identifier: MPL-2.0

"""Regression tests for the stroke and website sample generator."""

import hashlib
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from tools import strokes

SAMPLES = (
    {
        "character": "行",
        "pinyin": "xíng",
        "meanings": ["go", "okay"],
        "strokes": ["M 0 0 L 1 1"],
    },
    {
        "character": "山",
        "pinyin": "shān",
        "meanings": ["mountain"],
        "strokes": ["M 0 0 L 2 2"],
    },
    {
        "character": "月",
        "pinyin": "yuè",
        "meanings": ["moon"],
        "strokes": ["M 0 0 L 3 3"],
    },
    {
        "character": "水",
        "pinyin": "shuǐ",
        "meanings": ["water"],
        "strokes": ["M 0 0 L 4 4"],
    },
)


class StrokeGenerationTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        root = Path(temporary.name)
        ios = root / "ios"
        runtime = root / "data/runtime"
        licenses = root / "data/licenses"
        assets = root / "site/assets"
        for directory in (runtime, licenses, ios / "Widget", assets):
            directory.mkdir(parents=True)
        self.catalog = runtime / "lessons.json"
        self.outputs = (
            runtime / "strokes.json",
            assets / "samples.json",
            assets / "ARPHICPL.TXT",
            ios / "Widget/glyphs.txt",
            ios / "Widget/ARPHICPL.TXT",
        )
        (licenses / "ARPHICPL.TXT").write_bytes(b"source license")
        for path in self.outputs:
            path.write_bytes(b"previous output")
        graphics = root / "graphics.txt"
        data = "\n".join(
            json.dumps(
                {
                    "character": sample["character"],
                    "strokes": sample["strokes"],
                    "medians": [[[0, 0], [end, end]]],
                }
            )
            for end, sample in enumerate(SAMPLES, start=1)
        ).encode()
        self.lessons = [
            {
                "character": sample["character"],
                "readings": [
                    {"pinyin": sample["pinyin"], "meanings": sample["meanings"]}
                ],
                "words": [],
            }
            for sample in SAMPLES
        ]
        self.lessons[0]["readings"].append({"pinyin": "háng", "meanings": ["row"]})
        graphics.write_bytes(data)
        for patcher in (
            patch.multiple(strokes, ROOT=root, SHA256=hashlib.sha256(data).hexdigest()),
            patch.object(sys, "argv", ["strokes.py", str(graphics)]),
        ):
            patcher.start()
            self.addCleanup(patcher.stop)

    def write_catalog(self, lessons):
        self.catalog.write_text(json.dumps(lessons), encoding="utf-8")

    def test_first_three_samples_follow_lesson_order(self):
        for lessons, expected in (
            (self.lessons, [SAMPLES[0], SAMPLES[1], SAMPLES[2]]),
            (self.lessons[::-1], [SAMPLES[3], SAMPLES[2], SAMPLES[1]]),
        ):
            with self.subTest(first_character=expected[0]["character"]):
                self.write_catalog(lessons)
                strokes.main()
                samples = json.loads(self.outputs[1].read_text(encoding="utf-8"))[
                    "samples"
                ]
                self.assertEqual(samples, expected)

    def test_widget_outlines_follow_lesson_order_without_medians(self):
        self.write_catalog(self.lessons[::-1])
        strokes.main()
        lines = self.outputs[3].read_text(encoding="utf-8").split("\n")
        self.assertTrue(lines[0].startswith("# ") and "omit the medians" in lines[0])
        self.assertEqual(
            lines[1:],
            [f"{s['character']}\t" + "\t".join(s["strokes"]) for s in SAMPLES[::-1]]
            + [""],
        )
        self.assertEqual(self.outputs[4].read_bytes(), b"source license")

    def test_invalid_sample_reading_leaves_all_outputs_unchanged(self):
        for fields in (
            {},
            {"readings": []},
            {"readings": [{"pinyin": "xíng"}]},
            {"readings": [{"pinyin": " ", "meanings": ["go"]}]},
            {"readings": [{"pinyin": "xíng", "meanings": []}]},
            {"readings": [{"pinyin": "xíng", "meanings": ["go", " "]}]},
            {"readings": [{"pinyin": "xíng", "meanings": ["go", 49]}]},
            {"readings": [{"pinyin": "xíng", "meanings": ["go", "okay", "fine"]}]},
        ):
            with self.subTest(fields=fields):
                self.write_catalog(
                    [
                        self.lessons[1],
                        {"character": "行", "words": [], **fields},
                        *self.lessons[2:],
                    ]
                )
                try:
                    with self.assertRaisesRegex(ValueError, "行: .*primary reading"):
                        strokes.main()
                finally:
                    self.assertEqual(
                        [path.read_bytes() for path in self.outputs],
                        [b"previous output"] * len(self.outputs),
                    )

    def test_duplicate_reading_key_leaves_all_outputs_unchanged(self):
        self.write_catalog(self.lessons)
        catalog = self.catalog.read_text(encoding="utf-8")
        self.catalog.write_text(
            catalog.replace('"pinyin":', '"pinyin": "háng", "pinyin":', 1),
            encoding="utf-8",
        )
        try:
            with self.assertRaisesRegex(
                ValueError, r"lessons\.json: .*duplicate.*'pinyin'"
            ):
                strokes.main()
        finally:
            self.assertEqual(
                [path.read_bytes() for path in self.outputs],
                [b"previous output"] * len(self.outputs),
            )
