# HSK 3.0 data

Meiri Hanzi has seven HSK 3.0 character collections: levels 1 to 6 and a
combined 7–9 ([#9][9]). This page records which edition they follow, how
levels were assigned, where the data comes from, who may reuse it and what
still needs review.

The app bundles these lessons and outlines and ships a shuffled order for each
collection ([#26][26]). It does not show them yet: the picker is [#14][14].

## Edition

The levels come from the 《中文水平考试 HSK 考试大纲》 (Syllabus for the
Chinese Proficiency Test), published by the Center for Language Education and
Cooperation (中外语言交流合作中心). It was released in November 2025 and
takes effect in July 2026. It is the exam edition in force, so it is used
instead of the 2021 proficiency standard GF0025-2021.

The collections use the syllabus's official recognition character list
(认读字). They do not use the vocabulary list or the handwriting list (书写字).

## How levels were assigned

- The official list already assigns each character to one level, so no
  vocabulary is split into characters and nothing is inferred from
  frequency.
- Levels 7–9 are one list in the syllabus and stay one collection.
- If a character were ever listed at two levels, it would keep its earliest
  level. The tool enforces this and the check fails on any duplicate.
- Each level is stored in code-point order. The syllabus's own arrangement
  is not kept. The daily order comes from `data/schedule/seeds.json`.

| Level | Characters | Also in Everyday Chinese | Own lesson |
| ----- | ---------- | ------------------------ | ---------- |
| 1     | 246        | 246                      | 0          |
| 2     | 125        | 125                      | 0          |
| 3     | 284        | 282                      | 2          |
| 4     | 441        | 440                      | 1          |
| 5     | 431        | 431                      | 0          |
| 6     | 413        | 408                      | 5          |
| 7–9   | 1,148      | 887                      | 261        |
| Total | 3,088      | 2,819                    | 269        |

## Lessons

- 2,819 characters are already in the Everyday Chinese catalog and share that
  lesson. A character never has two lessons.
- The other 269 have lessons in `data/hsk/hsk-catalog.json`, ordered by code
  point.
- All 3,088 characters have a complete stroke diagram in the pinned Make Me a
  Hanzi file.

## Sources

| Source          | Version                       | Used for                |
| --------------- | ----------------------------- | ----------------------- |
| HSK syllabus    | November 2025, chinesetest.cn | Official level lists    |
| `ofou/hsk`      | release `data-2026-11`        | Machine-readable levels |
| Unihan          | 17.0.0                        | Draft readings          |
| Make Me a Hanzi | revision `bddc96d`            | Stroke coverage check   |
| CC-CEDICT       | 2026-12-19T04:38:49Z          | Candidate words         |
| wordfreq        | 3.1.1, `zh`, `large`          | Word frequency          |

The official list is at <https://www.chinesetest.cn/syllabus>. The tool reads
`characters.csv` from the `ofou/hsk` release, an MIT-licensed mirror of that
query system. Its SHA-256 digest is
`ad710d426c05b9c7e8e716266b3d1972dcd81714a8a74ef1109747a7dc0d63bb`. The file
matches the syllabus PDF and the independent CC BY 4.0
`itsyujay/hsk3-vocabulary` copy character for character. The other digests
live in `tools/everyday.py` and `tools/strokes.py`.

## Reuse terms

- CTI (汉考国际) claims copyright over the content of chinesetest.cn and
  permits reproduction for free informational use with the credit "Source:
  chinesetest.cn". No source grants an open license for the official list.
- The owner treats the level assignments as factual data, credits
  chinesetest.cn and accepts the remaining risk. [NOTICE](../NOTICE.md)
  records it. CTI has not been asked for written permission.
- The mirror is under the MIT license, kept unmodified in
  `data/hsk/LICENSE-ofou-hsk.txt`.
- Unihan is under the Unicode License v3, kept unmodified in
  `data/everyday/LICENSE-Unicode.txt`.
- CC-CEDICT and wordfreq data are CC BY-SA 4.0. `candidates.json` is adapted
  from them and shared under the same terms. It is not bundled in the app.

## Files

| File                   | Holds                                      |
| ---------------------- | ------------------------------------------ |
| `levels.json`          | Source record and the seven level strings  |
| `hsk-catalog.json`     | Lessons for HSK characters not in Everyday |
| `candidates.json`      | Candidate words per character, or gap      |
| `LICENSE-ofou-hsk.txt` | The mirror's MIT license                   |

The unit-test target bundles the first two. The app does not.

## Review status

- The 269 readings and meanings were drafted with AI from Unihan and the
  syllabus words, then rewritten to the rules in [#7][7]. They were reviewed
  by AI in [#1][1], with no native-speaker review.
- Characters that Everyday Chinese leaves out as name-only or classical, such
  as 郑 and 曰, are HSK 7–9 characters. Their meanings gloss the modern sense
  found in common words, and none uses "surname".
- 嗯 is an interjection read ǹg in the syllabus, not ēn.
- The words and example sentences were drafted with AI and reviewed by AI in
  [#1][1]. See [Words and sentences](examples.md) for the remaining
  corrections.
- Each lesson has one primary reading. Alternative readings were added where
  a common word needs one, as [Words and sentences](examples.md) records.
  Further ones are listed there as remaining corrections.

## Regenerate

```sh
just hsk select
just hsk candidates path/to/cedict_1_0_ts_utf-8_mdbg.txt.gz
just hsk check
```

`select` keeps existing lesson entries, so edited readings survive a rerun.
`check` verifies the level sizes, duplicates, lesson coverage, catalog order
and stroke coverage.

[1]: https://github.com/veeso-dev/meiri-hanzi/issues/1
[3]: https://github.com/veeso-dev/meiri-hanzi/issues/3
[7]: https://github.com/veeso-dev/meiri-hanzi/issues/7
[9]: https://github.com/veeso-dev/meiri-hanzi/issues/9
[14]: https://github.com/veeso-dev/meiri-hanzi/issues/14
[26]: https://github.com/veeso-dev/meiri-hanzi/issues/26
