# Licenses and notices

Copyright 2026 veeso.dev di Christian Visintin and contributors.
Starting with 0.3.0, these terms apply to our work:

- The Swift and Kotlin sources, project and build files, tools, workflows and
  website code are subject to the [Mozilla Public License 2.0](LICENSE) (MPL-2.0).
- Original project documentation, including the README and `docs/`, is
  [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
- Original educational text, including readings, meanings, words, sentences
  and translations, is [CC BY-SA 4.0][cc]. Credit Meiri Hanzi and its
  contributors, link to the license and indicate changes.

No grant above covers third-party material, branding, artwork or official
HSK classifications. The following terms apply even when different sources
appear in the same file. Earlier releases retain the terms in their tags.

## Bundled content

### Stroke outlines

- Files: [app outlines][outlines], [widget outlines][widget-outlines] and
  [website samples][samples].
- Source: `graphics.txt` from [Make Me a Hanzi][mmah] at revision
  [`bddc96d`][revision], derived from fonts by Arphic Technology.
- Terms: Copyright (C) 1999 Arphic Technology Co., Ltd. Redistributable
  under the [Arphic Public License][apl], included unmodified in the app
  and on the website.
- Changes: Meiri Hanzi selected the lesson characters and indexed the data by
  character. The app retains both outlines and medians; only the widget
  outlines and the website samples omit medians. Each modified file carries a dated description of
  these changes.

### Lesson readings and meanings

- File: [lesson catalog][lessons].
- Source: written for Meiri Hanzi. They do not come from the Make Me a
  Hanzi `dictionary.txt`, which is LGPL-3.0-or-later and is not bundled.
- Terms: [CC BY-SA 4.0][cc] for our original text. The Unicode notice below
  also applies to material derived from Unihan.

### Everyday Chinese data

- Files: [selection][selection], [catalog][catalog] and [candidates][candidates]
  in `data/everyday`. The catalog is bundled in the app as part of
  `lessons.json`. The candidates are not bundled.
- Frequency ranks in `selection.json`: derived from wordfreq 3.1.1 data,
  CC BY-SA 4.0, shared under CC BY-SA 4.0. Credit: Robyn Speer, and the
  SUBTLEX-CH authors Cai and Brysbaert, whose freely available data
  wordfreq includes.
- Readings and definitions in `catalog.json` and `selection.json`: drafted
  from Unihan 17.0.0, Copyright Unicode, Inc., under the Unicode License v3
  (`data/everyday/LICENSE-Unicode.txt`), then edited for Meiri Hanzi.
- `candidates.json`: adapted from CC-CEDICT, release 2026-12-19T04:38:49Z
  (SHA-256 `ecba87f22082508c3df08bfb74089b8691127fc8688cdf4ba0149af6870551a0`),
  CC BY-SA 4.0, shared under CC BY-SA 4.0.
- Stroke coverage for all 3,000 characters is verified against the pinned
  Make Me a Hanzi file. The outlines are bundled in the app.
- Daily orders: `tools/schedule.py` reads the Kangxi radical (`kRSUnicode`)
  from Unihan 17.0.0 at build time to keep look-alike characters apart. The
  radicals are not bundled. Seeds are in `data/schedule/seeds.json`.
- Selection criteria and review status: [Everyday Chinese data][everyday].

### HSK 3.0 data

- Files: [levels][levels] and [catalog][hsk-catalog] in `data/hsk`. The
  catalog is bundled in the app as part of `lessons.json`, and the levels
  through `schedules.json`.
- Levels: from the recognition character list (认读字) of 《中文水平考试 HSK
  考试大纲》, published by the Center for Language Education and Cooperation
  in November 2025. Source: chinesetest.cn. Level assignments are quoted
  from the Chinese Test Service Website via the `ofou/hsk` mirror, MIT
  licensed (`data/hsk/LICENSE-ofou-hsk.txt`).
- Readings and meanings in `hsk-catalog.json`: drafted from Unihan 17.0.0,
  Copyright Unicode, Inc., under the Unicode License v3
  (`data/everyday/LICENSE-Unicode.txt`), then rewritten for Meiri Hanzi.
- Stroke coverage for all 3,088 characters is verified against the pinned
  Make Me a Hanzi file. The outlines are bundled in the app.
- The mirror's MIT license does not establish rights to the syllabus.
  No open license is granted here for the official character or vocabulary
  lists, including level assignments in catalogs and generated schedules.
  We treat level assignments as facts. [CTI's legal notice](https://www.chinesetest.cn/legal-notice)
  limits reproduction and does not grant general redistribution rights.
  The owner accepted this risk on 2026-12-19. Remove or replace the levels
  if CTI objects.
- Edition, level assignment and review status: [HSK 3.0 data][hsk].

### Common words and example sentences

- Files: the `words` and `sentence` fields of the [lesson catalog][lessons],
  [Everyday catalog][catalog] and [HSK catalog][hsk-catalog], prepared in the
  batches recorded in [`data/examples/batches.json`][batches], plus the HSK
  [candidates][hsk-candidates], which are not bundled.
- Words: adapted from CC-CEDICT (<https://cc-cedict.org>), maintained by MDBG
  and its contributors, release 2026-12-19T04:38:49Z (SHA-256
  `ecba87f22082508c3df08bfb74089b8691127fc8688cdf4ba0149af6870551a0`),
  licensed [CC BY-SA 4.0][cc]. Meiri Hanzi selected the words, rewrote the
  English meanings and converted numbered tones to tone marks. A few words
  were written for Meiri Hanzi where CC-CEDICT had none; each batch lists
  them. All words are shared under CC BY-SA 4.0. This does not license
  application code or HSK classifications.
- Ranking: wordfreq 3.1.1 data, CC BY-SA 4.0, as for Everyday Chinese.
- Sentences and their translations: written for Meiri Hanzi. Copyright
  2026 veeso.dev di Christian Visintin, under [CC BY-SA 4.0][cc].
- The app bundles the unmodified license as `CC-BY-SA-4.0.txt` and offers
  the catalog and license under **Settings**, then **Credits and licenses**.
- Batches, content rules and review status: [Words and sentences][examples].

### Word lesson catalog

- Files: `data/words/catalog.json`, bundled in the app, and
  `ios/Widget/word-summaries.json`, the same entries without sentences,
  bundled in the widget. See [Word lesson catalog](docs/words.md).
- Levels: derived from the November 2025 vocabulary list of the HSK exam
  syllabus. Source: chinesetest.cn. The source rights caveat above applies
  to this list as well. The `ofou/hsk` mirror is MIT licensed
  (`data/hsk/LICENSE-ofou-hsk.txt`). The index removes sense numbers and
  records the earliest level for each multi-character spelling.
- Word readings and meanings adapted from the existing Common words are
  shared under [CC BY-SA 4.0][cc]. New example sentences and translations
  are written for Meiri Hanzi under [CC BY-SA 4.0][cc].
- The app offers the catalog and the CC BY-SA 4.0 license under
  **Settings**, then **Credits and licenses**.

### Name and artwork

- Files: the logo, logotype, app icon, favicon, touch icon, social preview,
  screenshots and widget images in `assets/`, `site/assets/` and the app's
  asset catalog.
- Source: the project owner supplied the branding, which the Android app
  icon also uses. The social preview
  shows the website. App screenshots and widget renders show the bundled
  content under its respective licenses above.
- Terms: Copyright 2026 veeso.dev di Christian Visintin. All rights
  reserved for our artwork. You may identify Meiri Hanzi as the source.
  Use your own name, icon and artwork for a distributed fork. Do not imply
  endorsement or present a fork as an official release. This policy does
  not limit rights under applicable law or the licenses of embedded content.
- Apple's App Store badge (`site/assets/app_store.svg`) belongs to Apple.
  Follow [Apple's marketing guidelines](https://developer.apple.com/app-store/marketing/guidelines/).
- The Google Play badge (`site/assets/google_play.png`) is Google's, with its
  transparent margin trimmed. Google Play and the Google Play logo are
  trademarks of Google LLC. Follow the
  [badge guidelines](https://partnermarketinghub.withgoogle.com/brands/google-play/).

### Hero landscape

- File: `site/assets/mountains.webp`, used only on the website.
- Source: generated with an AI image tool by the project owner for Meiri
  Hanzi.
- Terms: cleared for this site only. No reuse rights are granted here.

### Speech

The apps use the speech synthesizer of the device and the website uses the
browser's speech service. None bundles voices or recordings.

## Development and website dependencies

- [SwiftUI Agent Skill](https://github.com/twostraws/SwiftUI-Agent-Skill)
  in `.agents/skills/swiftui-pro` is by Paul Hudson, under the
  [MIT license](licenses/SwiftUI-Agent-Skill.txt).
- `site/output.css` includes Tailwind CSS 3.4.17 by Tailwind Labs, Inc.,
  under the [MIT license](site/assets/LICENSE-Tailwind.txt).
- The Gradle wrapper in `android/` is Gradle's, under the Apache License 2.0.
- The Android app includes AndroidX, Jetpack Compose, Glance, WorkManager and
  DataStore by Google, and Kotlin with its coroutines and serialization
  libraries by JetBrains, all under the
  [Apache License 2.0](https://www.apache.org/licenses/LICENSE-2.0).
- The Android app asks for reviews with Google's Play In-App Review and Play
  Core Common libraries, under the
  [Play Core Software Development Kit Terms of Service][play-core], and the
  Google Play services libraries they need, under the
  [Android Software Development Kit License][android-sdk]. None of these is
  open source.

## Stroke data downloads

The modified outlines stay freely available with their license:

- [App outlines][outlines] and the [Arphic Public License][apl] in this
  repository.
- [Widget outlines][widget-outlines] and the [Arphic Public License][widget-apl]
  in this repository.
- [Website samples][site-samples] and the
  [Arphic Public License][site-apl] on the website.
- In the app, open **Settings**, then **Credits and licenses**, and choose
  **Share data and license**.

Run `just strokes` to rebuild these files from the pinned source. Update the
dated description in `tools/strokes.py` when the selection or the transform
changes.

## App Store distribution

The owner approved shipping the Arphic-licensed outlines on the App Store.
Commercial use is allowed, and the license's copyleft covers the outlines,
not the app's own code. Section 5 forbids further restrictions on
recipients, which may clash with App Store usage rules and DRM. Apple's
standard license makes an exception where open source component licenses
require otherwise. Apple has not confirmed compatibility, so this remains a
residual risk.

Keep these precautions for every release:

- Bundle the outlines as a separate file with the unmodified license.
- Show the license and the data export in the app's **Credits and
  licenses** page in Settings.
- State that the App Store terms do not restrict the outlines.
- Before distribution, publish the matching `v<marketing version>` tag and
  verify that the source and notices linked in Settings are accessible.
  Keep the exact outlines and lesson catalog downloadable without DRM.

The owner accepted on 2026-12-19 the same residual risk for the CC BY-SA 4.0
words. Review this risk for all CC BY-SA lesson text: the license forbids
technological measures that restrict its rights, and App Store distribution
applies DRM. Keep the unmodified license and both catalog exports in Settings.

Record the source, changes and reuse terms of any new content in this file
before bundling it. This covers HSK lists, dictionaries, new example
sources, recordings and graphics. The Make Me a Hanzi `dictionary.txt` is
LGPL-3.0-or-later and needs its own review before any import.

[apl]: data/licenses/ARPHICPL.TXT
[batches]: data/examples/batches.json
[candidates]: data/everyday/candidates.json
[catalog]: data/everyday/catalog.json
[cc]: https://creativecommons.org/licenses/by-sa/4.0/
[everyday]: docs/everyday-chinese.md
[examples]: docs/examples.md
[hsk]: docs/hsk.md
[hsk-candidates]: data/hsk/candidates.json
[hsk-catalog]: data/hsk/hsk-catalog.json
[lessons]: data/runtime/lessons.json
[levels]: data/hsk/levels.json
[mmah]: https://github.com/skishore/makemeahanzi
[outlines]: data/runtime/strokes.json
[widget-outlines]: ios/Widget/glyphs.txt
[widget-apl]: ios/Widget/ARPHICPL.TXT
[revision]: https://github.com/skishore/makemeahanzi/tree/bddc96d41bef78427ed0e034e9f7e31d71fd1b92
[samples]: site/assets/samples.json
[selection]: data/everyday/selection.json
[site-apl]: https://meiri-hanzi.veeso.dev/assets/ARPHICPL.TXT
[site-samples]: https://meiri-hanzi.veeso.dev/assets/samples.json
[android-sdk]: https://developer.android.com/studio/terms.html
[play-core]: https://developer.android.com/guide/playcore/license
