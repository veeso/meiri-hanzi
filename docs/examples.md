# Words and sentences

Every lesson carries one to three common words and one short example
sentence ([#10][10]). The lesson screen shows them from [#12][12]. This page
records the rules the content follows, the batches it was prepared in, the
sources, the reuse terms and what still needs review.

## Content rules

Words:

- One to three simplified words per lesson, most common and useful first,
  each two to four Hanzi and containing the lesson character.
- Everyday words a learner meets early, not technical, literary or
  political vocabulary. 学 lists 学习, 学生 and 学校. 想 includes 想法.
- Pinyin is one run per word with tone marks and no spaces (`xuésheng`), an
  apostrophe before a, o or e inside the word (`nǚ'ér`) and citation tones
  (`yī`, `bù`, never `yí` or `bú`). Neutral syllables carry no mark. Only a
  proper noun is capitalized.
- Each meaning has at most 48 characters, in lowercase with verbs as `to
  study`, and carries no CC-CEDICT markup.
- A word that CC-CEDICT does not list, or a proper noun such as 浙江, is used
  only when CC-CEDICT offers no usable word. The batch record names each.
- A lesson with no fitting word has no words and a recorded gap.

Sentences:

- One natural sentence of 4 to 15 Hanzi, in simpler vocabulary than the
  character, with full-width punctuation and no numerals, Latin letters,
  real people's names or political, religious or adult themes.
- Pinyin has spaces between words, a capital first letter and ASCII
  punctuation. The English translation is natural, not word for word.

Readings:

- Every word and sentence spells the lesson character with a reading the
  lesson teaches, or its neutral form. When everyday words need another
  reading, as 银行 needs háng for 行, the lesson gets that alternative
  reading. The first reading and its meanings never change.
- Each alternative reading carries an `audioOverride`, a same-sounding Hanzi
  that the voice speaks, as 航 does for 行 háng. The overrides for the 35
  readings added here are unverified by ear and need a check on iPhone
  during the review in [#1][1].
- `just examples check` enforces this by aligning each pinyin syllable to
  its Hanzi.

## Batches

The lessons are prepared in 11 batches. Batches 1 to 10 hold 300 Everyday
characters each, in frequency order. Batch 11 holds the 269 HSK-only
characters.

| Batch | Set      | Characters | Status  | Gaps | Written | Proper | Readings |
| ----- | -------- | ---------- | ------- | ---- | ------- | ------ | -------- |
| 1     | Everyday | 300        | drafted | 0    | 0       | 0      | 2        |
| 2     | Everyday | 300        | drafted | 2    | 0       | 6      | 6        |
| 3     | Everyday | 300        | drafted | 0    | 1       | 4      | 6        |
| 4     | Everyday | 300        | drafted | 3    | 0       | 0      | 3        |
| 5     | Everyday | 300        | drafted | 0    | 0       | 3      | 1        |
| 6     | Everyday | 300        | drafted | 0    | 0       | 11     | 8        |
| 7     | Everyday | 300        | drafted | 1    | 2       | 5      | 4        |
| 8     | Everyday | 300        | drafted | 0    | 0       | 7      | 1        |
| 9     | Everyday | 300        | drafted | 1    | 0       | 8      | 2        |
| 10    | Everyday | 300        | drafted | 0    | 0       | 2      | 1        |
| 11    | HSK-only | 269        | drafted | 2    | 6       | 0      | 1        |

**Written** counts words written without CC-CEDICT, **Proper** counts proper
nouns and **Readings** counts lessons that gained an alternative reading. In
total, 9 lessons record a gap, so the other 3,260 list one to three words.

Each record in `data/examples/batches.json` lists the characters, the status,
the sources, the credits, the reuse terms, the changes made and the gaps.

## Sources

| Source    | Version              | Used for                |
| --------- | -------------------- | ----------------------- |
| CC-CEDICT | 2026-12-19T04:38:49Z | Candidate words, pinyin |
| wordfreq  | 3.1.1, `zh`, `large` | Word frequency ranks    |

The CC-CEDICT release has digest
`ecba87f22082508c3df08bfb74089b8691127fc8688cdf4ba0149af6870551a0`. MDBG
serves only the latest release, so the release is not archived here.

## Reuse terms

- Words are adapted from CC-CEDICT and shared under [CC BY-SA 4.0][cc],
  including the few written for Meiri Hanzi. They stay inside
  `lessons.json`, and [NOTICE](../NOTICE.md) scopes the license to those
  fields.
- Sentences and translations are written for Meiri Hanzi, under the same
  terms as the readings: Elastic License 2.0.
- The app bundles the unmodified CC BY-SA 4.0 text. **Settings**, then **Credits and licenses** offers the
  catalog and the license for export, and each release tag keeps the data
  downloadable.
- The owner accepted the App Store risk of CC BY-SA 4.0's ban on technical
  restrictions on 2026-12-19, with the precautions listed in the notice.

## Files

| File                            | Holds                             |
| ------------------------------- | --------------------------------- |
| `data/examples/batches.json`    | The 11 batch records              |
| `data/everyday/candidates.json` | Candidate words, Everyday lessons |
| `data/hsk/candidates.json`      | Candidate words, HSK-only lessons |
| `tools/examples.py`             | Batch record, pre-fill and checks |

The candidates are not bundled in the app.

## Review status

- All 11 batches are drafted. The words and sentences were written with AI
  from the CC-CEDICT candidates and wordfreq, then checked by
  `just examples check`. They await language review in [#1][1], batch by
  batch. The check cannot judge naturalness, tone choice or meaning.
- Review the proper nouns, the words written without CC-CEDICT and the
  alternative readings first. Each batch record names them under `changes`.
- Sentences for characters tied to sensitive themes, such as 肛, 尸, 淫, 妓
  and 毙, are deliberately plain. Reviewers may prefer to replace them.
- Words follow CC-CEDICT's neutral tones, with one exception: 想法 is
  `xiǎngfa` as the issue spells it.

## Regenerate

```sh
just everyday candidates path/to/cedict_1_0_ts_utf-8_mdbg.txt.gz
just hsk candidates path/to/cedict_1_0_ts_utf-8_mdbg.txt.gz
just examples draft 1
just examples check
just schedule build
```

`draft` pre-fills the words of a batch from its candidates and keeps words
already written. `check` verifies the batch record and the readings.
`schedule build` rebuilds `lessons.json` and must leave `schedules.json`
unchanged.

[1]: https://github.com/veeso-dev/meiri-hanzi/issues/1
[10]: https://github.com/veeso-dev/meiri-hanzi/issues/10
[12]: https://github.com/veeso-dev/meiri-hanzi/issues/12
[cc]: https://creativecommons.org/licenses/by-sa/4.0/
