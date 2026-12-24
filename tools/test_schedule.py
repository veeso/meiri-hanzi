# SPDX-License-Identifier: MPL-2.0

"""Tests for the daily order tool."""

import datetime
import unittest

from tools import schedule

SYLLABLES = {"买": "mǎi", "卖": "mài", "绿": "lǜ", "律": "lǜ", "路": "lù",
             "人": "rén", "入": "rù", "山": "shān", "河": "hé", "海": "hǎi"}
RADICALS = {"河": "85", "海": "85", "山": "46"}


class ConflictTests(unittest.TestCase):
    def setUp(self):
        self.alike = schedule.make_conflicts(SYLLABLES, RADICALS, ["人入"])

    def test_sound_alike_ignores_tones_but_keeps_umlaut(self):
        self.assertTrue(self.alike("买", "卖"))
        self.assertTrue(self.alike("绿", "律"))
        self.assertFalse(self.alike("绿", "路"))

    def test_same_radical_or_group_looks_alike(self):
        self.assertTrue(self.alike("河", "海"))
        self.assertTrue(self.alike("入", "人"))
        self.assertFalse(self.alike("人", "山"))
        self.assertFalse(self.alike("买", "山"))  # 买 has no radical: no clash

    def test_parse_radical_takes_first_value_without_simplified_marks(self):
        self.assertEqual(schedule.parse_radical("120'.3 120.6"), "120")
        self.assertEqual(schedule.parse_radical("9.5"), "9")
        self.assertEqual(schedule.parse_radical("196''.0"), "196")


WATER = "江河湖海洋"   # radical 85
HAND = "打把找拉推"    # radical 64
CROWDED = {**{c: "85" for c in WATER}, **{c: "64" for c in HAND}}


def distinct(characters):
    return {c: f"s{i}" for i, c in enumerate(characters)}


def clashes(order, alike):
    pairs = list(zip(order, order[1:])) + ([(order[-1], order[0])] if len(order) > 2 else [])
    return [pair for pair in pairs if alike(*pair)]


class ShuffleTests(unittest.TestCase):
    def setUp(self):
        self.alike = schedule.make_conflicts(distinct(WATER + HAND), CROWDED, [])

    def test_same_seed_gives_same_order(self):
        first = schedule.shuffle(WATER + HAND, "seed", "everyday", self.alike)
        again = schedule.shuffle(reversed(WATER + HAND), "seed", "everyday", self.alike)
        self.assertEqual(first, again)

    def test_seed_and_collection_change_the_order(self):
        characters = "一二三四五六七八九十百千"
        never = lambda a, b: False
        base = schedule.shuffle(characters, "seed", "hsk1", never)
        self.assertNotEqual(base, schedule.shuffle(characters, "other", "hsk1", never))
        self.assertNotEqual(base, schedule.shuffle(characters, "seed", "hsk2", never))

    def test_shuffle_alternates_crowded_radicals(self):
        order = schedule.shuffle(WATER + HAND, "seed", "everyday", self.alike)
        self.assertEqual(sorted(order), sorted(WATER + HAND))
        self.assertEqual(clashes(order, self.alike), [])

    def test_shuffle_raises_when_impossible(self):
        with self.assertRaisesRegex(ValueError, "hsk2"):
            schedule.shuffle("江河湖", "seed", "hsk2", self.alike)


class BuildTests(unittest.TestCase):
    never = staticmethod(lambda a, b: False)

    def test_build_generates_missing_versions(self):
        record = {"start": "2026-01-01", "seed": "s", "collections": ["hsk1", "everyday"]}
        members = {"everyday": list("山水火木土"), "hsk1": list("木土")}
        old = {"everyday": [{"start": "2026-01-01", "order": ["想"]}], "retired": []}
        built = schedule.build_schedules({"hsk1": []}, [record], members,
                                         self.never, datetime.date(2026, 12, 19))
        self.assertEqual(list(built), ["everyday", "hsk1"])
        self.assertEqual([v["start"] for v in built["everyday"]], ["2026-01-01"])
        self.assertEqual(sorted(built["everyday"][0]["order"]), sorted("山水火木土"))
        self.assertEqual(sorted(built["hsk1"][0]["order"]), ["土", "木"])
        self.assertNotIn("retired", schedule.build_schedules(old, [record], members,
                                                             self.never, datetime.date(2026, 12, 19)))

    def test_build_keeps_started_versions(self):
        started = {"start": "2026-01-01", "order": ["水", "山"]}
        later = {"start": "2027-02-01", "seed": "s", "collections": ["everyday"]}
        records = [{"start": "2026-01-01", "seed": "s", "collections": ["everyday"]}, later]
        built = schedule.build_schedules({"everyday": [started]}, records,
                                         {"everyday": list("山水火木")}, self.never,
                                         datetime.date(2027, 1, 15))
        self.assertEqual(built["everyday"][0], started)
        self.assertEqual([v["start"] for v in built["everyday"]], ["2026-01-01", "2027-02-01"])
        self.assertEqual(sorted(built["everyday"][1]["order"]), sorted("山水火木"))

    def test_bundle_lessons_puts_the_samples_first(self):
        everyday = [{"character": c} for c in "一写山水想"]
        lessons = schedule.bundle_lessons(everyday, [{"character": "丙"}])
        self.assertEqual([l["character"] for l in lessons], ["想", "山", "写", "一", "水", "丙"])
        with self.assertRaises(ValueError):
            schedule.bundle_lessons(everyday, [{"character": "山"}])
        with self.assertRaises(ValueError):
            schedule.bundle_lessons(everyday[:2], [])


class CheckTests(unittest.TestCase):
    def test_neighbor_problems_reports_pairs_wrap_and_missing(self):
        alike = lambda a, b: {a, b} in ({"买", "卖"}, {"火", "灯"}, {"山", "峰"})
        record = {"start": "2026-01-01", "seed": "s", "collections": ["everyday", "hsk1"]}
        bundled = {"everyday": [{"start": "2026-01-01", "order": ["峰", "买", "卖", "火", "山"]}]}
        self.assertEqual(schedule.neighbor_problems(bundled, [record], alike), [
            "everyday 2026-01-01: 买 and 卖 are alike next to each other",
            "everyday 2026-01-01: 山 and 峰 are alike next to each other",
            "hsk1 2026-01-01: missing",
        ])


if __name__ == "__main__":
    unittest.main()
