# SPDX-License-Identifier: MPL-2.0

"""Tests for the words and sentences tool."""

import unittest

from tools import examples


def lesson(character, readings, words=(), sentence=None):
    value = {
        "character": character,
        "readings": [{"pinyin": p, "meanings": ["x"]} for p in readings],
        "words": [{"chinese": c, "pinyin": p, "english": "x"} for c, p in words],
    }
    if sentence:
        value["sentence"] = {"chinese": sentence[0], "pinyin": sentence[1], "english": "x"}
    return value


class AlignTests(unittest.TestCase):
    def test_align_splits_one_syllable_per_hanzi(self):
        for chinese, pinyin, expected in (
            ("学生", "xuésheng", ["xué", "sheng"]),
            ("西安", "Xī'ān", ["xī", "ān"]),
            ("方案", "fāng'àn", ["fāng", "àn"]),
            ("我想去中国。", "Wǒ xiǎng qù Zhōngguó.", ["wǒ", "xiǎng", "qù", "zhōng", "guó"]),
            ("你好吗？", "Nǐ hǎo ma?", ["nǐ", "hǎo", "ma"]),
        ):
            with self.subTest(chinese=chinese):
                self.assertEqual(examples.align(chinese, pinyin), expected)

    def test_align_handles_erhua(self):
        for chinese, pinyin, expected in (
            ("一点儿", "yīdiǎnr", ["yī", "diǎn", "r"]),
            ("哪儿", "nǎr", ["nǎ", "r"]),
            ("女儿", "nǚ'ér", ["nǚ", "ér"]),
        ):
            with self.subTest(chinese=chinese):
                self.assertEqual(examples.align(chinese, pinyin), expected)

    def test_align_rejects_mismatched_counts(self):
        for chinese, pinyin in (
            ("学生", "xué"),
            ("学生", "xuéshengxiào"),
            ("学生", "xyz"),
            ("我有2个。", "Wǒ yǒu liǎng gè."),
        ):
            with self.subTest(chinese=chinese, pinyin=pinyin):
                self.assertIsNone(examples.align(chinese, pinyin))


class ReadingTests(unittest.TestCase):
    def test_neutral_syllable_reads_as_its_toned_reading(self):
        self.assertTrue(examples.reads_as("sheng", "shēng"))
        self.assertTrue(examples.reads_as("le", "le"))
        self.assertTrue(examples.reads_as("xué", "xué"))
        self.assertFalse(examples.reads_as("xuě", "xué"))
        self.assertFalse(examples.reads_as("liǎo", "le"))
        self.assertFalse(examples.reads_as("lü", "lù"))

    def test_taught_readings_have_no_problems(self):
        xue = lesson(
            "学", ["xué"],
            [("学习", "xuéxí"), ("学生", "xuésheng"), ("学校", "xuéxiào")],
            ("我在学中文。", "Wǒ zài xué Zhōngwén."),
        )
        self.assertEqual(examples.reading_problems(xue), [])

    def test_word_with_untaught_reading_is_flagged(self):
        only_xing = lesson("行", ["xíng"], [("银行", "yínháng")])
        self.assertEqual(
            examples.reading_problems(only_xing),
            ["行: word 银行 reads 行 as háng, not a lesson reading"],
        )
        both = lesson("行", ["xíng", "háng"], [("银行", "yínháng")])
        self.assertEqual(examples.reading_problems(both), [])

    def test_every_occurrence_is_checked(self):
        xing = lesson("行", ["xíng"], sentence=("银行不行。", "Yínháng bù xíng."))
        self.assertEqual(
            examples.reading_problems(xing),
            ["行: sentence reads 行 as háng, not a lesson reading"],
        )

    def test_misaligned_pinyin_is_flagged(self):
        xue = lesson("学", ["xué"], [("学生", "xué")], ("我学。", "Wǒ xué xí."))
        self.assertEqual(examples.reading_problems(xue), [
            "学: word 学生 pinyin does not match its Hanzi",
            "学: sentence pinyin does not match its Hanzi",
        ])

    def test_sandhi_and_digits_are_flagged(self):
        bu = lesson("不", ["bù"], [("不是", "búshì")])
        self.assertEqual(
            examples.reading_problems(bu),
            ["不: word 不是 reads 不 as bú, not a lesson reading"],
        )
        ge = lesson("个", ["gè"], sentence=("我有2个。", "Wǒ yǒu liǎng gè."))
        self.assertEqual(
            examples.reading_problems(ge),
            ["个: sentence pinyin does not match its Hanzi"],
        )


def batch(id, collection, characters, status="pending", changes="", gaps=None, corrections=None):
    return {
        "id": id, "collection": collection, "characters": characters,
        "status": status, "sources": ["s"], "credits": "c", "terms": "t",
        "changes": changes, "gaps": gaps or {}, "corrections": corrections or {},
    }


class BatchTests(unittest.TestCase):
    def test_plan_batches_chunks_everyday_then_hsk(self):
        planned = examples.plan_batches(list("的是一在"), list("丙侃"), size=3)
        self.assertEqual(
            [(b["id"], b["collection"], b["characters"], b["status"]) for b in planned],
            [(1, "everyday", "的是一", "pending"), (2, "everyday", "在", "pending"),
             (3, "hsk", "丙侃", "pending")],
        )
        self.assertTrue(all(b["sources"] and b["credits"] and b["terms"] for b in planned))
        self.assertEqual(planned[0]["changes"], "")
        self.assertEqual(planned[0]["gaps"], {})
        self.assertEqual(planned[0]["corrections"], {})

    def test_consistent_manifest_has_no_problems(self):
        everyday = [lesson("山", ["shān"]), lesson("水", ["shuǐ"])]
        hsk = [lesson("丙", ["bǐng"])]
        manifest = {"batches": [batch(1, "everyday", "山水"), batch(2, "hsk", "丙")]}
        self.assertEqual(examples.manifest_problems(manifest, everyday, hsk), [])

    def test_manifest_problems_name_each_mismatch(self):
        everyday = [lesson("山", ["shān"]), lesson("水", ["shuǐ"])]
        hsk = [lesson("丙", ["bǐng"])]
        manifest = {"batches": [
            batch(1, "everyday", "山山丙", status="drafted"),
            batch(3, "hsk", "龘", status="done"),
        ]}
        self.assertEqual(examples.manifest_problems(manifest, everyday, hsk), [
            "batch 1: drafted without changes",
            "山: in batches 1 and 1",
            "丙: batch 1 has no everyday lesson for it",
            "batch 3: id must be 2",
            "batch 3: unknown status done",
            "龘: batch 3 has no hsk lesson for it",
            "水: in no batch",
        ])

    def test_gap_problems(self):
        everyday = [lesson("很", ["hěn"]), lesson("山", ["shān"], [("山上", "shānshang")])]
        manifest = {"batches": [batch(1, "everyday", "很山", gaps={
            "很": " ", "山": "no common word", "水": "none",
        })]}
        self.assertEqual(examples.manifest_problems(manifest, everyday, []), [
            "很: gap needs a reason",
            "山: gap recorded but the lesson has words",
            "水: gap recorded outside batch 1",
        ])

    def test_correction_problems(self):
        everyday = [lesson("很", ["hěn"]), lesson("山", ["shān"])]
        record = batch(2, "everyday", "山", corrections={"很": "x", "山": " "})
        missing = batch(1, "everyday", "很")
        del missing["corrections"]
        manifest = {"batches": [missing, record]}
        self.assertEqual(examples.manifest_problems(manifest, everyday, []), [
            "batch 1: missing corrections",
            "很: correction recorded outside batch 2",
            "山: correction needs a note",
        ])

    def test_manifest_includes_reading_problems(self):
        everyday = [lesson("行", ["xíng"], [("银行", "yínháng")])]
        manifest = {"batches": [batch(1, "everyday", "行")]}
        self.assertEqual(
            examples.manifest_problems(manifest, everyday, []),
            ["行: word 银行 reads 行 as háng, not a lesson reading"],
        )


class PrefillTests(unittest.TestCase):
    CANDIDATES = [
        {"chinese": "进行", "pinyin": "jìnxíng", "english": "to proceed"},
        {"chinese": "银行", "pinyin": "yínháng", "english": "bank"},
        {"chinese": "行为", "pinyin": "xíngwéi", "english": "action"},
        {"chinese": "行动", "pinyin": "xíngdòng", "english": "operation"},
        {"chinese": "举行", "pinyin": "jǔxíng", "english": "to hold"},
    ]

    def test_prefill_keeps_taught_readings_in_order(self):
        words = examples.prefill(lesson("行", ["xíng"]), self.CANDIDATES)
        self.assertEqual([w["chinese"] for w in words], ["进行", "行为", "行动"])

    def test_prefill_keeps_existing_words(self):
        drafted = lesson("行", ["xíng"], [("步行", "bùxíng")])
        self.assertEqual(examples.prefill(drafted, self.CANDIDATES), drafted["words"])


if __name__ == "__main__":
    unittest.main()
