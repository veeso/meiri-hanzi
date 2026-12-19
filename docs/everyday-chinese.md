# Everyday Chinese data

Everyday Chinese is the default collection of 3,000 common simplified
characters ([#8][8]). This page records how the characters were chosen, where
the data comes from, who may reuse it and what still needs review.

The app rotates all 3,000 characters in a shuffled order ([#26][26]). The
catalog and its outlines ship with the app.

## Selection criteria

- Only the 3,500 level-1 characters of the 2013 Table of General Standard
  Chinese Characters are eligible, using the Unihan `kTGH` index.
- Characters rank by how often they appear in wordfreq's Chinese word list.
  A character scores the summed frequency of every word that contains it.
- The 120 starter characters are always included.
- Anchor characters for everyday topics are always included: numbers,
  family, food and drink, time, weather, body and health, transport, places,
  money and shopping, school, work, colours, home and nature. The list is in
  `data/everyday/curation.json`.
- Characters whose modern use is limited to classical or literary text,
  personal or place names, or one fixed idiom are excluded with a recorded
  reason. 50 characters are excluded so far.
- Every selected character needs a complete stroke diagram in the pinned
  Make Me a Hanzi file.
- The selection fills up to exactly 3,000 characters in frequency order.
- The catalog is ordered by `kTGH` index, not by frequency, so a future
  bundled catalog carries no wordfreq-derived order.

## Sources

| Source          | Version              | Used for                      |
| --------------- | -------------------- | ----------------------------- |
| wordfreq        | 3.1.1, `zh`, `large` | Frequency ranks               |
| Unihan          | 17.0.0               | Level-1 list, draft readings  |
| Make Me a Hanzi | revision `bddc96d`   | Stroke coverage check         |
| CC-CEDICT       | 2026-12-19T04:38:49Z | Candidate words for [#10][10] |

The pinned SHA-256 digests live in `tools/everyday.py` and
`tools/strokes.py`. The CC-CEDICT release has digest
`ecba87f22082508c3df08bfb74089b8691127fc8688cdf4ba0149af6870551a0`. MDBG
serves only the latest release, so the release is not archived here.

## Reuse terms

- wordfreq data is CC BY-SA 4.0 and includes SUBTLEX-CH by permission. Jun
  Da's frequency lists are not used because they need written permission
  for commercial use. `selection.json` carries the ranks and is shared
  under CC BY-SA 4.0.
- Unihan is under the Unicode License v3, kept unmodified in
  `data/everyday/LICENSE-Unicode.txt`.
- CC-CEDICT is CC BY-SA 4.0. `candidates.json` is adapted from it and shared
  under the same terms. It is not bundled in the app.
- The app code stays under the Elastic License 2.0. See [NOTICE](../NOTICE.md).

## Files

| File                  | Holds                                 |
| --------------------- | ------------------------------------- |
| `curation.json`       | Size, topic anchors and exclusions    |
| `selection.json`      | The 3,000 characters, ranks, Unihan   |
| `catalog.json`        | Lessons in `lessons.json` format      |
| `candidates.json`     | Candidate words per character, or gap |
| `LICENSE-Unicode.txt` | The Unicode License v3                |

## Review status

- The 120 starter lessons keep the wording they had before this catalog.
- The other 2,880 readings and meanings were drafted with AI from Unihan,
  the frequency data and the candidate words. They await language review in
  [#1][1].
- The words and example sentences were drafted with AI and await language
  review in [#1][1]. See [Words and sentences](examples.md). 96 characters
  have no candidate word.
- Each lesson has one primary reading. 行 also teaches háng, the first
  alternative reading, as the sample for [per-reading speech][11]. Other
  alternative readings were added where a common word needs one, as
  [Words and sentences](examples.md) records. Further ones belong to
  [#1][1].

## Regenerate

```sh
just everyday select
just everyday candidates path/to/cedict_1_0_ts_utf-8_mdbg.txt.gz
just everyday check
```

`select` keeps existing catalog entries, so edited readings survive a rerun.
`check` verifies the selection size, exclusions, anchors, catalog order,
stroke coverage and candidate words.

[1]: https://github.com/veeso-dev/meiri-hanzi/issues/1
[3]: https://github.com/veeso-dev/meiri-hanzi/issues/3
[26]: https://github.com/veeso-dev/meiri-hanzi/issues/26
[8]: https://github.com/veeso-dev/meiri-hanzi/issues/8
[10]: https://github.com/veeso-dev/meiri-hanzi/issues/10
[11]: https://github.com/veeso-dev/meiri-hanzi/issues/11
