# Word lesson catalog

Issue [#39][issue] prepares an offline catalog for word lessons and search.
The catalog accounts for every distinct Common word from Everyday Chinese
through HSK 7–9. The data is in `data/words/`. The app bundles
`catalog.json` as its word lessons.

## Files and format

- `catalog.json` has one entry per simplified spelling, in code-point order.
  Each entry has `chinese`, `pinyin`, `english`, `hsk` and `sentence`.
  `sentence` has `chinese`, `pinyin` and `english` and uses the whole word
  in the stated sense. `hsk` is `"1"` through `"6"`, `"7-9"`, or `null`
  for Everyday Chinese.
- `levels.json` maps each multi-Hanzi syllabus spelling to its HSK level.
  It includes words for which no lesson exists. A spelling absent from the
  index has no HSK level. Never infer a word's level from its characters.
- `exclusions.json` maps excluded Common words to spelling-specific reasons,
  such as a character without a Hanzi lesson or stroke data.

Use `chinese` as the stable lookup key. Read its characters in order to
retrieve lessons and strokes, including any repeated characters. Search
can normalize `pinyin` separately. Do not expose index-only spellings as
word lessons.

## Level source

Use the November 2025 HSK exam syllabus vocabulary list, not its recognition
character list or the 2021 proficiency standard. The [ofou/hsk release][csv]
provides `vocabulary.csv`, with 11,000 rows across the seven level bands.
Source: chinesetest.cn. The importer pins the following SHA-256 digest:

```text
e46f4c700a2a2634e669ae39349898767220a460100a8f81d689de7fa0c22e84
```

The importer validates the primary and parenthesized level labels, strips
trailing sense numbers and keeps the earliest introduction per spelling.
Single Hanzi stay in the character catalog. This yields 9,393 multi-Hanzi
headwords. For example, 过去 is level 2 for the verb, and the word lesson
teaches that sense rather than the later level 3 noun. 学生 is level 1 and
uses the syllabus reading xuéshēng; 银行 is level 3 and uses yínháng.
一下 teaches a single action at level 1, rather than “for a moment,” which
is listed later. 挫折 teaches the literary verb “to dampen,” which fits the
syllabus's level 6 verb entry. The catalog uses citation tones for 一 and 不,
neutral final syllables for 吩咐 and 嘱咐, and dàdōu for the adverb 大都.

[NOTICE](../NOTICE.md) records the mirror and reuse terms. The official
list has no open license; see [HSK data](hsk.md) for the source caveat.

## Coverage and review

The catalog covers 7,257 existing Common words and 40 additional spellings.
It excludes 82 words with missing Hanzi or strokes. The additional lessons
include the remaining supported HSK 1 headwords and useful words from every
other collection. This is not an exhaustive lesson set for the full HSK
syllabus.

```text
Collection  Existing  Added  Lessons  Excluded  Pending
everyday       3022      3     3025        82        0
hsk1            132     31      163         0        0
hsk2             86      1       87         0        0
hsk3            271      1      272         0        0
hsk4            556      1      557         0        0
hsk5            744      1      745         0        0
hsk6            662      1      663         0        0
hsk7-9         1784      1     1785         0        0
Total          7257     40     7297        82        0
```

Existing counts only lessons for spellings in the Hanzi examples. Added
counts lessons for spellings outside those examples. Existing, excluded and
pending together account for 7,339 Common words.

The editorial passes compared each spelling with its Common word variants
and, where listed, the syllabus reading and part of speech. They checked that
the sentence demonstrates the selected sense, with matching pinyin and an
English translation. No native-speaker review has been completed.

When adding Common words, use `pending` to export uncovered spellings, their
HSK levels and their variants from the Hanzi lessons. Choose one sense and
reading, then review the sentence and translation before adding the lesson.

## Regenerate and check

Download `vocabulary.csv` from the pinned [release][csv] and run:

```sh
python3 -m tools.words levels path/to/vocabulary.csv
python3 -m unittest tools.test_words
python3 -m tools.words bundle
python3 -m tools.words check
python3 -m tools.words pending
```

`bundle` writes `ios/Widget/word-summaries.json`, the catalog without
sentences for the widget, and `data/runtime/word-orders.json`, the dated daily
order of each collection. It refuses to change an order that has started. See
[daily words](spec.md#daily-words). `levels.json` and `exclusions.json` are
not bundled.

The strict check fails if either file is stale or if any Common word lacks both
a lesson and an exclusion. It verifies the index, required fields, pinyin
syllable counts, the presence of the spelling and matching pinyin in the
example, and Hanzi stroke coverage. Correct readings, word boundaries, meaning
and natural phrasing still need editorial review.

[issue]: https://github.com/veeso/meiri-hanzi/issues/39
[csv]: https://github.com/ofou/hsk/releases/tag/data-2026-11
