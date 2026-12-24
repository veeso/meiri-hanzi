# SPDX-License-Identifier: MPL-2.0

"""Tests for the HSK 3.0 collection tool."""

import unittest

from tools import hsk

EMPTY = {level: "" for level in hsk.LEVELS}


def rows(*pairs):
    return [
        {"No.": str(index + 1), "Level": level, "Character": character}
        for index, (level, character) in enumerate(pairs)
    ]


def consistent_fixture():
    return {
        "levels": {**EMPTY, "1": "人山", "7-9": "勺筷"},
        "everyday": {"人", "山", "水"},
        "catalog": [{"character": "勺"}, {"character": "筷"}],
        "has_strokes": {"人", "山", "勺", "筷"},
        "sizes": {**{level: 0 for level in hsk.LEVELS}, "1": 2, "7-9": 2},
    }


class LevelTests(unittest.TestCase):
    def test_levels_map_official_names_and_sort_by_code_point(self):
        levels = hsk.parse_levels(rows(("一级", "山"), ("一级", "人"), ("七-九级", "筷")))
        self.assertEqual(list(levels), list(hsk.LEVELS))
        self.assertEqual(levels, {**EMPTY, "1": "人山", "7-9": "筷"})

    def test_levels_keep_each_character_at_its_earliest_level(self):
        levels = hsk.parse_levels(rows(("三级", "勺"), ("一级", "勺")))
        self.assertEqual(levels, {**EMPTY, "1": "勺"})

    def test_levels_reject_unknown_levels_and_cells(self):
        for level, character in (("十级", "人"), ("一级", "人们"), ("一级", "a"), ("一级", "")):
            with self.subTest(level=level, character=character):
                with self.assertRaises(ValueError):
                    hsk.parse_levels(rows((level, character)))

    def test_draft_catalog_keeps_existing_and_orders_by_code_point(self):
        fields = {
            "筷": {"kMandarin": "kuài", "kDefinition": "chopsticks"},
            "勺": {"kMandarin": "sháo", "kDefinition": "spoon, ladle; unit of volume"},
        }
        edited = {"character": "勺", "readings": [
            {"pinyin": "sháo", "meanings": ["spoon"]}], "words": []}
        stale = {"character": "汝", "readings": [], "words": []}
        self.assertEqual(
            hsk.draft_catalog(["筷", "勺"], fields, [stale, edited]),
            [
                edited,
                {"character": "筷", "readings": [
                    {"pinyin": "kuài", "meanings": ["chopsticks"]}], "words": []},
            ],
        )


class ConsistencyTests(unittest.TestCase):
    def test_consistent_data_has_no_problems(self):
        self.assertEqual(hsk.consistency_problems(**consistent_fixture()), [])

    def test_consistency_problems_name_each_mismatch(self):
        for change, message in (
            (lambda f: f["sizes"].update({"1": 3}), "level 1: 2 characters, expected 3"),
            (lambda f: f["levels"].update({"6": "山"}), "山: in levels 1 and 6"),
            (lambda f: f["has_strokes"].discard("人"), "人: stroke data"),
            (lambda f: f["catalog"].pop(), "筷: no lesson"),
            (lambda f: f["catalog"].append({"character": "山"}), "山: also in the Everyday"),
            (lambda f: f["catalog"].append({"character": "汝"}), "汝: not an HSK character"),
            (lambda f: f["catalog"].reverse(), "catalog order"),
        ):
            with self.subTest(message=message):
                f = consistent_fixture()
                change(f)
                problems = hsk.consistency_problems(**f)
                self.assertTrue(any(message in p for p in problems), problems)


if __name__ == "__main__":
    unittest.main()
