# Meiri Hanzi 每日汉字

![Meiri Hanzi wordmark](site/assets/logotype.png)

[Meiri Hanzi](https://meiri-hanzi.veeso.dev/) is a free app for iPhone, iPad and
Android phones and tablets. Learn a simplified Chinese character or a word each
day, starting from your widgets.
Starting with 0.3.0, Meiri Hanzi is open source under the [MPL-2.0 license](LICENSE).

[![Download on the App Store](site/assets/app_store.svg)][app-store]
<a href="https://play.google.com/store/apps/details?id=dev.veeso.meirihanzi">
<img src="site/assets/google_play.png" alt="Get it on Google Play"
    height="40"></a>

[app-store]: https://apps.apple.com/app/id6850231375

## New in 0.3.0

Practice writing 行 one stroke at a time. Trace the guide or hide it to
write from memory. The app checks each stroke offline and lets you retry
before moving on.

Tap 银行 (yínháng, bank) to hear the whole word, read it in a sentence
and explore 银 and 行 separately. Search for `yinhang` without tone marks
to find the lesson again, or bookmark it in Saved. Daily lessons now include
words by default. Turn off **Include words in daily lessons** in Settings
to keep a character-only schedule.

<img src="site/assets/writing.webp" alt="Practicing the strokes of 行 with guides" width="220">
<img src="site/assets/word-lesson.webp" alt="The word lesson for 银行 with a translated example" width="220">

## Daily study

- The rectangular widget shows a Hanzi or a word with its pinyin and meaning.
- A small Home Screen widget shows the same lesson on rice paper with the
  每日汉字 seal.
- Settings picks one or more collections (Everyday Chinese and HSK levels in
  any mix), stroke playback and appearance. Lessons mix the selected
  collections and name the one each lesson came from.
- Open a common word from a character lesson to see its meaning, HSK level
  and a translated example, even when daily words are off.
- Tap to open Today, hear the Mandarin readings and follow each stroke.
  See the character in common words and an example sentence.
- History keeps the last 30 calendar days available, including today.
- Bookmark a character or word from its lesson to keep it in Saved, even after
  the date leaves History or you change collections. Saved lists the newest
  bookmark first, and removing one leaves History as it was.
- Search lists the characters and words whose Hanzi or pinyin starts with what
  you type, exact matches first, so `pingg` already finds 苹果. Tone marks narrow
  pinyin to those tones, and the Search key opens only the exact Hanzi. It
  covers the whole bundled catalog offline, even outside your collections and
  the last 30 days, and opens the full lesson to study or bookmark.
- An optional reminder at 6 PM shows the day's Hanzi or word on days you have
  not opened the app. The first launch asks to allow notifications, and
  Settings turns the reminder on or off.
- Opening the app on a fifth day asks the App Store or Google Play to show its
  review prompt. Later requests need a new version and 120 days. The store
  decides whether the prompt appears.

The apps and widgets use the same local calendar date and a curated set of 3,000
Everyday Chinese characters in a shuffled order. Lessons, diagrams and 7,297
word lessons ship with the app, including those for the seven HSK collections
you can choose in Settings. Speech uses a Mandarin voice on the device. No
account or server is required.

![Meiri Hanzi website with an interactive sample lesson](site/assets/preview.jpg)

## Lessons and collections

The seven HSK 3.0 collections cover levels 1 through 9 and follow the
November 2025 exam syllabus.

The [website screenshots](https://meiri-hanzi.veeso.dev/#features) show
how [common words](docs/spec.md#common-words) illustrate different
readings of 行 in 旅行 (lǚxíng, to travel) and 银行 (yínháng, bank).

Settings links to the [app privacy policy](site/privacy.html). The
[website privacy policy](site/website-privacy.html) covers the online demo.

Follow the [implementation order](docs/spec.md#implementation-order) for
the six stages and their linked [GitHub issues][issues].

## Android

The Android app has the same lessons, pronunciation, writing practice, search,
bookmarks, History, settings and reminder. Both apps read one set of files in
`data/runtime/`, so matching dates and settings give the same lesson.

- Home Screen widgets come in a square and a wide size. Some devices also
  place them on the lock screen.
- Speech uses a Mandarin voice installed for the device's text-to-speech
  engine. Without one, the app explains how to add it.
- Android may delay the 6 PM reminder to save battery.

### Build the Android app

Install the Android SDK with platform 37 and set `ANDROID_HOME`, or point
`android/local.properties` at it. Gradle downloads JDK 17 for itself; any JDK
17 or later can start it.

```sh
just build_android
just test_android
just test_android_ui
```

`just test_android_ui` runs on a connected emulator or device and clears the
app's data. `android/core` holds the schedule, search and reminder rules as a
plain Kotlin library; `android/app` holds the screens, widgets and storage.
`just assets_android` captures the Google Play images, as
[Google Play assets](docs/android-assets.md) describes.

## Run on iPhone Simulator

Use macOS, Xcode 16 or newer and an installed iPhone simulator with iOS 17
or newer. Open `ios/Meiri Hanzi.xcodeproj`, select the **Meiri Hanzi** scheme
and run it. For a physical device, choose a signing team for both targets.
The device also needs the `group.dev.veeso.meirihanzi` App Group, which
automatic signing registers.

The checked-in project builds without XcodeGen. Regenerate it with
`just project` after changing target membership or `ios/project.yml`.

Lesson models, schedules and search live in the local Swift package
`ios/Packages/MeiriHanziCore`, which the app and the widget share. The
[iOS guide](ios/AGENTS.md) describes where code belongs.

## Development

Install Node.js, Python 3 and the development tools. If your active developer
directory points at Command Line Tools, set `DEVELOPER_DIR` as shown.

```sh
brew install just dprint swiftformat git-cliff zizmor trufflehog xcodegen
uv tool install fmt-md-tables
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
just build
just test
```

The test recipe defaults to iPhone 17. Override it with a simulator from
`xcrun simctl list devices available`.

```sh
IOS_DESTINATION='platform=iOS Simulator,name=iPhone 16' just test
```

- `just` lists the recipes. `just fmt` applies dprint and SwiftFormat.
- `just check` checks formatting, workflows and versions, then runs the
  Android JVM tests, Android lint and the Apple tests.
- `just bump 0.4.0` sets the version and build number of both apps.
  `just version_check` verifies them without changing anything.
- `just test_core` runs the `MeiriHanziCore` tests on your Mac, without a
  simulator. `just test` runs them before the simulator tests.
- `just everyday check` validates the Everyday Chinese data. See
  [docs/everyday-chinese.md](docs/everyday-chinese.md).
- `just hsk check` validates the HSK 3.0 data. See [docs/hsk.md](docs/hsk.md).
- `just schedule build` regenerates the daily orders and `lessons.json`.
  `just schedule check` flags look-alike neighbors. See
  [docs/spec.md](docs/spec.md#daily-selection).
- `just scan_secrets` scans the checkout with TruffleHog.
- `just build_site` compiles Tailwind CSS. Commit the updated `site/output.css`.
- `python3 -m http.server --directory site` serves the interactive preview.
- `just changelog_preview 0.1.0` previews release notes from Conventional Commits.
  `just changelog 0.1.0` writes the project, iOS and Android changelogs.

GitHub Actions runs SwiftFormat, the Swift package and simulator tests, the
Android JVM tests, lint, builds and instrumented tests on API 29 and 37, and
checks that both apps carry the same version. The website workflow checks CSS and publishes the contents of `site/` to GitHub
Pages from `main`.

## Character data

The readings, meanings, words and sentences were reviewed by AI, not by a
native speaker. [Words and sentences](docs/examples.md) lists the remaining
corrections.
Stroke outlines come from [Make Me a Hanzi][source]. The selected outlines
remain under the [Arphic Public License][apl]. Use `just strokes` to rebuild
them and the website samples from the pinned graphics file.

Each entry in `data/runtime/lessons.json` lists its readings, primary first,
each with pinyin, one or two English meanings and optional `audioOverride`
Hanzi text that the voice speaks in place of the character. Every alternative
reading needs one. The ordered `words` list is required; a missing key fails
decoding, but an empty list is allowed. Each word has `chinese`, `pinyin` and
`english`, as does the optional `sentence`. `just test` flags duplicate
characters, missing or incomplete readings, missing or non-Hanzi audio
overrides, invalid word entries and broken stroke data.
It checks the sentence only when present. Keep reading meanings to 24
characters or fewer, including surrounding whitespace, and word meanings to
48 characters or fewer after trimming. To test website sample generation
without downloading the graphics, run `python3 -m unittest tools.test_strokes`.

Words and sentences are prepared in the batches recorded in
`data/examples/batches.json`. `just examples check` verifies the record and
that every word and sentence uses a reading its lesson teaches. Run
`python3 -m unittest tools.test_examples` for the tool's unit tests. See
[docs/examples.md](docs/examples.md).

The [word catalog](docs/words.md) records whole-word HSK levels and accounts
for every distinct Common word with a lesson or an exclusion. The app bundles
it as its word lessons. `python3 -m tools.words bundle` writes the dated word
orders and the widget's summaries, and `python3 -m tools.words check`
validates the catalog and fails when those files are stale.

`just schedule build` generates `data/runtime/lessons.json` from the two data
catalogs and writes `data/runtime/schedules.json` from the seeds recorded in
`data/schedule/seeds.json`. Each collection's dated orders live there. A
change in membership or order adds a version with a future start date
instead of editing a past one, and `just test` checks the schedules.

Read the [implementation spec](docs/spec.md) before changing lessons, date
selection, targets or release settings.

## License

The [Mozilla Public License 2.0](LICENSE) covers the app, widgets, tools and
website code. Releases before 0.3.0 keep the terms in their release tags.
See [Contributing](CONTRIBUTING.md) to submit changes or build a fork.

Our original lesson text is [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
and our documentation is [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
The name, artwork and HSK classifications are excluded. [Licenses and notices](NOTICE.md)
explains the separate terms for these and other resources.

[source]: https://github.com/skishore/makemeahanzi
[apl]: data/licenses/ARPHICPL.TXT
[issues]: https://github.com/veeso-dev/meiri-hanzi/issues
