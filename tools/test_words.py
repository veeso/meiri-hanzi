# SPDX-License-Identifier: MPL-2.0

from contextlib import redirect_stderr, redirect_stdout
import io
from pathlib import Path
import tempfile
import unittest
from unittest import mock

from tools import words


class WordTests(unittest.TestCase):
    def test_vocabulary_headwords(self):
        rows = [('过去2', '三级'), ('过去1', '二级'), ('学生', '一级'),
                ('银行', '三级'), ('半', '一级（四级）'),
                ('甲乙', '四级（五级）（七-九级）'), ('乙丙', '七-九级')]
        self.assertEqual(words.parse_levels(
            [{'Word': w, 'Level': n} for w, n in rows]),
            {'过去': '2', '学生': '1', '银行': '3', '甲乙': '4', '乙丙': '7-9'})

    def test_bad_source(self):
        for w, n in [('', '一级'), ('A股', '一级'), ('过1去', '二级'),
                     ('过去', '十级'), ('过去', '一级（未知）')]:
            with self.subTest(w=w, n=n), self.assertRaises(ValueError):
                words.parse_levels([{'Word': w, 'Level': n}])

    def test_catalog_contract(self):
        student = dict(chinese='学生', pinyin='xuéshēng', english='student',
                       hsk='1', sentence=dict(chinese='我是学生。',
                       pinyin='Wǒ shì xuéshēng.', english='I am a student.'))
        extra = dict(chinese='手机壳', pinyin='shǒujīké', english='phone case',
                     hsk=None, sentence=dict(chinese='这是手机壳。',
                     pinyin='Zhè shì shǒujīké.', english='This is a phone case.'))
        omit = {'唢呐': 'Missing Hanzi lesson: 唢'}

        def check(rows, exclusions=omit, supported='学生手机壳'):
            return words.problems(rows, exclusions, {'学生', '唢呐'},
                                  {'学生': '1'}, set(supported))

        self.assertEqual(check([student, extra]), [])
        for rows, exclusions, supported in [
            ([student, student], omit, '学生'), ([student], {}, '学生'),
            ([student], {'唢呐': ' '}, '学生'), ([student], omit, '学'),
            ([student], dict(omit, 学生='duplicate'), '学生'),
            ([student], dict(omit, 无关='stale'), '学生'),
        ]:
            with self.subTest(rows=rows, exclusions=exclusions, chars=supported):
                self.assertTrue(check(rows, exclusions, supported))

        self.assertTrue(check([student, dict(extra, hsk='2')]))
        self.assertTrue(check([student, {k: v for k, v in extra.items() if k != 'hsk'}]))
        self.assertTrue(check([student], {'唢呐': 'Missing a Hanzi lesson or stroke data: 唢'},
                              supported='学生唢呐'))

        for patch in [dict(hsk=None), dict(hsk='7'), dict(english=' '),
                      dict(pinyin='xue2sheng1'),
                      dict(sentence=None), *[dict(sentence={**student['sentence'], **s})
                      for s in [dict(chinese='我在学习。', pinyin='Wǒ zài xuéxí.'),
                                dict(chinese='我是大学生。', pinyin='Wǒ shì dàxuéshēng.'),
                                dict(pinyin='Wǒ shì xuéshèng.'), dict(english='')]]]:
            with self.subTest(patch=patch):
                self.assertTrue(check([{**student, **patch}]))

    def test_example_notation_and_boundaries(self):
        taxi = dict(chinese='出租车', pinyin='chūzūchē', english='taxi', hsk='1',
                    sentence=dict(chinese='门口有一辆出租车。',
                                  pinyin='Ménkǒu yǒu yī liàng chūzūchē.',
                                  english='There is a taxi by the entrance.'))

        def check(row):
            return words.problems([row], {}, {'出租车'}, {'出租车': '1'}, set('出租车'))

        self.assertEqual(check(taxi), [])
        for text in ('Ménkǒu yī liàng chūzūchē.',
                     'Ménkǒu yǒu yī liàng chūzūchē̄.', 'Ménkǒu yǒu yī liàng chū#zūchē.'):
            with self.subTest(pinyin=text):
                self.assertTrue(check({**taxi, 'sentence': {**taxi['sentence'], 'pinyin': text}}))

    def test_widget_projection_and_frozen_order(self):
        rows = words.everyday._read_json(words.DATA / 'catalog.json')
        summaries, orders = words.resources(rows)
        self.assertEqual(summaries, [{k: v for k, v in row.items()
                                      if k != 'sentence'} for row in rows])
        self.assertEqual(orders['hsk1'][0]['order'][:2], ['汉字', '好吃'])
        self.assertEqual(orders['everyday'][0]['order'][:2], ['吭声', '扰攘'])
        self.assertEqual(words.resources(list(reversed(rows))), (summaries, orders))
        for key, versions in orders.items():
            expected = [r['chinese'] for r in rows
                        if ('hsk' + r['hsk'] if r['hsk'] else 'everyday') == key]
            self.assertEqual(versions[0]['start'], '2026-01-01')
            self.assertCountEqual(versions[0]['order'], expected)

    def test_bundle_keeps_started_orders_and_check_rejects_stale_files(self):
        with tempfile.TemporaryDirectory() as directory:
            orders = Path(directory) / 'orders.json'
            summaries = Path(directory) / 'summaries.json'
            with mock.patch.multiple(words, ORDERS=orders, SUMMARIES=summaries), \
                    redirect_stdout(io.StringIO()), redirect_stderr(io.StringIO()):
                self.assertEqual(words.main(['check']), 1)
                self.assertEqual(words.main(['bundle']), 0)
                self.assertEqual(words.main(['check']), 0)
                shipped = words.everyday._read_json(orders)
                shipped['hsk1'][0]['order'].reverse()
                words.everyday._write_json(orders, shipped)
                self.assertEqual(words.main(['check']), 1)
                self.assertEqual(words.main(['bundle']), 1)
                self.assertEqual(words.everyday._read_json(orders), shipped)

    def test_neutral_tones_can_be_unmarked(self):
        row = dict(chinese='着呢', pinyin='zhene', english='still; emphatic particle',
                   hsk=None, sentence=dict(chinese='外面冷着呢。',
                   pinyin='Wàimian lěng zhene.', english="It's cold outside."))
        self.assertEqual(words.problems([row], {}, {'着呢'}, {}, set('着呢')), [])

    def test_real_catalog(self):
        import json
        from pathlib import Path

        data = Path('data/words')
        rows = json.loads((data / 'catalog.json').read_text(encoding='utf-8'))
        by_word = {r['chinese']: r for r in rows}
        for word, level in [('学生', '1'), ('银行', '3'), ('包子', '1'), ('手机壳', None)]:
            self.assertEqual(by_word[word]['hsk'], level)
        with redirect_stdout(io.StringIO()):
            self.assertEqual(words.check(), 0)
