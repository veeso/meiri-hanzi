# SPDX-License-Identifier: MPL-2.0

"""Tests for the Everyday Chinese curation tool."""

import unittest

from tools import everyday

RANKED = list("的是在了我有")

ENTRIES = [
    ("学生", "xue2 sheng5", ["student", "schoolchild"]),
    ("学习", "xue2 xi2", ["to learn", "to study"]),
    ("学校", "xue2 xiao4", ["school", "CL:所[suo3]"]),
    ("学", "xue2", ["to learn"]),
    ("学而", "Xue2 er2", ["Xue'er, chapter of the Analects"]),
    ("斈学", "xue2 xue2", ["variant of 學學"]),
    ("学 习", "xue2 xi2", ["spaced"]),
    ("学者", "xue2 zhe3", ["scholar"]),
]
FREQS = {"学生": 3e-4, "学习": 3e-4, "学校": 1e-4, "学者": 5e-7,
         "学而": 1e-3, "斈学": 1e-3, "学 习": 1e-3}


def consistent_fixture():
    return {
        "curation": {
            "size": 2,
            "anchors": {"food": "茶"},
            "exclude": [{"character": "汝", "reason": "literary"}],
        },
        "selection": [
            {"character": "茶", "tgh": 3},
            {"character": "山", "tgh": 1},
        ],
        "catalog": [{"character": "山"}, {"character": "茶"}],
        "candidates": {
            "山": {"words": [{"chinese": "山上"}]},
            "茶": {"words": [], "gap": "no common word"},
        },
        "has_strokes": {"山", "茶"},
    }


class EverydayTests(unittest.TestCase):
    def test_numbered_pinyin_becomes_tone_marks(self):
        for numbered, marked in (
            ("xue2 sheng5", "xuésheng"),
            ("nu:3 er2", "nǚ'ér"),
            ("Xi1 an1", "Xī'ān"),
            ("liu2 shui3", "liúshuǐ"),
            ("gui4", "guì"),
            ("gou3", "gǒu"),
            ("lu:e4", "lüè"),
            ("hua1 r5", "huār"),
        ):
            with self.subTest(numbered=numbered):
                self.assertEqual(everyday.numbered_to_marks(numbered), marked)

    def test_numbered_pinyin_rejects_bad_tones(self):
        for numbered in ("xue6", "xue", ""):
            with self.subTest(numbered=numbered):
                with self.assertRaises(ValueError):
                    everyday.numbered_to_marks(numbered)

    def test_rank_sums_word_frequencies_within_level_one(self):
        freqs = {"学生": 0.5, "学": 0.2, "生": 0.1, "龘": 9.0, "人": 0.0}
        tgh = {"学": 10, "生": 5, "人": 7, "龘": 4000, "口": 3}
        self.assertEqual(
            everyday.rank_characters(freqs, tgh), ["学", "生", "口", "人"]
        )

    def test_select_forces_required_and_skips_exclusions(self):
        chosen = everyday.select(
            RANKED, ["有"], {"food": "了"}, {"是": "literary"},
            set(RANKED), size=3,
        )
        self.assertEqual(chosen, [
            {"character": "的", "rank": 1, "source": "frequency"},
            {"character": "了", "rank": 4, "source": "anchor"},
            {"character": "有", "rank": 6, "source": "starter"},
        ])

    def test_select_skips_frequency_characters_without_strokes(self):
        chosen = everyday.select(RANKED, [], {}, {}, set(RANKED) - {"的"}, 2)
        self.assertEqual([c["character"] for c in chosen], ["是", "在"])

    def test_select_rejects_unusable_required_characters(self):
        for starters, anchors, exclude, strokes in (
            (["是"], {}, {"是": "literary"}, set(RANKED)),
            ([], {"food": "饺"}, {}, set(RANKED)),
            (["有"], {}, {}, set(RANKED) - {"有"}),
        ):
            with self.subTest(starters=starters, anchors=anchors):
                with self.assertRaises(ValueError):
                    everyday.select(RANKED, starters, anchors, exclude, strokes, 3)

    def test_select_fails_when_too_few_characters_remain(self):
        with self.assertRaises(ValueError):
            everyday.select(RANKED, [], {}, {}, set(RANKED), size=7)

    def test_draft_keeps_starters_and_existing_entries(self):
        selection = [
            {"character": "你", "tgh": 9, "mandarin": "nǐ",
             "definition": "you; second person pronoun; thou"},
            {"character": "想", "tgh": 2, "mandarin": "xiǎng",
             "definition": "think, speculate"},
            {"character": "们", "tgh": 5, "mandarin": "men mén",
             "definition": "adjunct pronoun indicate plural"},
        ]
        starter = {"character": "想", "readings": [
            {"pinyin": "xiǎng", "meanings": ["think", "want to"]}], "words": []}
        edited = {"character": "们", "readings": [
            {"pinyin": "men", "meanings": ["plural suffix"]}], "words": []}
        stale = {"character": "汝", "readings": [], "words": []}
        self.assertEqual(
            everyday.draft_lessons(selection, [edited, stale], [starter]),
            [
                starter,
                edited,
                {"character": "你", "readings": [{"pinyin": "nǐ",
                  "meanings": ["you", "second person pronoun"]}], "words": []},
            ],
        )

    def test_consistent_data_has_no_problems(self):
        f = consistent_fixture()
        self.assertEqual(everyday.consistency_problems(**f), [])
        self.assertEqual(
            everyday.consistency_problems(**{**f, "candidates": None}), []
        )

    def test_consistency_problems_name_each_mismatch(self):
        for change, message in (
            (lambda f: f["catalog"].reverse(), "catalog order"),
            (lambda f: f["has_strokes"].discard("山"), "山: stroke data"),
            (lambda f: f["candidates"]["茶"].pop("gap"), "茶: no candidate words"),
            (lambda f: f["candidates"].pop("山"), "山: no candidate words"),
            (lambda f: f["selection"].append({"character": "汝", "tgh": 9}),
             "汝: excluded"),
            (lambda f: f["curation"]["anchors"].update(food="饺"), "饺: anchor"),
            (lambda f: f["curation"].update(size=3), "size"),
        ):
            with self.subTest(message=message):
                f = consistent_fixture()
                change(f)
                problems = everyday.consistency_problems(**f)
                self.assertTrue(any(message in p for p in problems), problems)

    def test_build_candidates_records_gaps(self):
        built = everyday.build_candidates("学龘", ENTRIES, FREQS)
        self.assertEqual([w["chinese"] for w in built["学"]["words"]], ["学习", "学生", "学校"])
        self.assertNotIn("gap", built["学"])
        self.assertEqual(built["龘"], {
            "words": [],
            "gap": "no CC-CEDICT word with frequency of at least one per million",
        })

    def test_candidates_rank_common_words(self):
        self.assertEqual(everyday.candidate_words("学", ENTRIES, FREQS), [
            {"chinese": "学习", "pinyin": "xuéxí", "english": "to learn"},
            {"chinese": "学生", "pinyin": "xuésheng", "english": "student"},
            {"chinese": "学校", "pinyin": "xuéxiào", "english": "school"},
        ])

    def test_parse_cedict_reads_date_and_entries(self):
        lines = ["#! date=2026-12-19T04:38:49Z",
                 "學生 学生 [xue2 sheng5] /student/schoolchild/"]
        self.assertEqual(everyday.parse_cedict(lines), (
            "2026-12-19T04:38:49Z",
            [("学生", "xue2 sheng5", ["student", "schoolchild"])],
        ))


if __name__ == "__main__":
    unittest.main()
