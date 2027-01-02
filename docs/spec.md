# Meiri Hanzi implementation spec

## Goal and scope

Give a learner one useful simplified Chinese character each day with
minimal effort. The app is free and English-language, for iPhone and iPad on
iOS 17 or later and for phones and tablets on Android 10 or later.
Lessons, writing diagrams and installed Mandarin voices
work offline. Keep the widget readable at a glance.

Leave accounts, cloud sync, installation seeds, streaks, remote push notifications,
quizzes, spaced repetition, runtime AI generation, ads and subscriptions
out of this release.

## Current build and release target

The current build rotates 3,000 Everyday Chinese characters and bundles the
HSK lessons. Settings picks one or more collections, stroke playback and
appearance. An optional 6 PM reminder shows the day's Hanzi. The current
iPhone and iPad build includes up to two English meanings per reading,
alternative readings where applicable, directional stroke
playback, a History grid, a rectangular Lock Screen widget and a small Home
Screen widget. Today, History, Saved and Search share the lesson view.
Learners bookmark characters and words to reopen them from [Saved](#saved) and
look up any bundled character or word in [Search](#search).
Each lesson also bundles an example sentence and, unless a gap is recorded,
one to three common words. The lesson screen shows them from [#12][12].
The site pairs an interactive sample with app screenshots and both
widgets. Its support link opens the contact page, `support.html`.
Settings and the App Store listing use `privacy.html` for the app and
widgets. `website-privacy.html` covers the site and interactive demo.

**Include words in daily lessons**, on by default, mixes
[daily words](#daily-words) into Today, History, the widgets and the reminder.

The sections below describe the approved release. Track progress in the
[GitHub issues][issues]. A linked issue describes work to verify or complete.
Check the code and issue status before starting a session.

## Android

The Android app follows this spec unless this section says otherwise. Both
apps build from the files in `data/runtime/`, `data/words/catalog.json` and
the license texts. `android/core` implements the schedule, search and reminder
rules of the Swift core; `android/app` owns screens, storage and widgets.

- Android 10 (API 29) is the minimum; the app targets API 37. Preferences and
  bookmarks stay out of cloud backup.
- Settings is one sheet with the same sections. The lesson date reads like
  "January 1, 2026". The bookmark is labeled **Save lesson** or **Remove
  bookmark**.
- Speech uses an installed, offline zh-CN voice of the device's
  text-to-speech engine, and explains how to add one when there is none.
- Animations follow Android's **Remove animations** setting, which makes
  stroke playback discrete.
- The reminder is inexact: one pending background job aims at 18:00 and
  Android may run it later. It is checked again at delivery and never shows an
  earlier day's lesson. Before Android 13 there is no prompt, and the
  reminder follows the app's notification setting.
- Two resizable Home Screen widgets, a square and a wide one, redraw on
  changes, shortly after local midnight or a new font size and every few
  hours. Their text follows the font size setting as far as it fits. Lock
  screen placement depends on the device.
- Hanzi always use their simplified Chinese shapes, whatever the device's
  languages.
- The build cuts `strokes.json` into small files for the lesson lookup, each
  with the Arphic notice. The whole file ships too, for the export.
- A choice that cannot be saved keeps its old value, and the app says so.
  When the saved choices cannot be read, the app offers a retry instead of
  falling back to the defaults.
- R8 shrinks release builds. Check the lessons, both widgets and the reminder
  on a release build after changing dependencies or `proguard-rules.pro`.

## Implementation order

1. **Data.** Start with [#7, lesson format and checks][7]. Review each
   batch in [#1][1]. Source [3,000 everyday characters][8] and
   [HSK 3.0 collections][9] in parallel with [license review][16].
   Implement [versioned schedules][3] before replacing the starter order.
2. **Learning.** Prepare [words and examples][10] in reviewable batches.
   Use [#1][1] for language review as each batch lands. Develop
   [per-reading speech][11] and [directional strokes][2] against a small
   representative set while the rest of the content is prepared.
3. **Interface.** Build [the shared lesson design][12] against the lesson
   format. Connect [History and swiping][13] to the schedule. Add
   [Settings and shared preferences][14] for collection and playback.
4. **Widgets.** Use the shared selection in the [Lock Screen widget][4]
   and [small Home Screen widget][15]. Both depend on [#3][3] and [#14][14].
5. **Quality.** Check [accessibility][5] across the new screens. Use a
   signed test build from [#6][6] for [physical device checks][17].
6. **Release.** Finish [#6, TestFlight and App Store materials][6] after
   the content review, rights checks and device checks. Update the website
   once the listing is public.

## Collections

Everyday Chinese is the default for new and existing installations.
Select 3,000 common simplified characters, giving just over eight years
before repetition. Document the frequency source, selection criteria and
review status in [Everyday Chinese data](everyday-chinese.md). Check each
character for useful word examples as part of [#8][8]. Keep spelling,
readings, common words and sentences in one catalog shared across
collections.

Offer seven optional HSK 3.0 collections covering levels 1 through 9: one
for each of levels 1 to 6 and one for levels 7–9, which share a single
syllabus list. Include characters introduced at the chosen level only.
Treat levels 7–9 as one level throughout. For a vocabulary-based source,
document how simplified words are split into characters, then assign each
character to its earliest attested level. Deduplicate across levels. Overlap
with Everyday Chinese is intentional. Include lessons for HSK characters
outside the default set.

The HSK collections use the recognition character list of the exam syllabus
published in November 2025, not GF0025-2021. Each character belongs to one
level in that list. [HSK 3.0 data](hsk.md) records the source, level sizes,
reuse terms and review status. Make Me a Hanzi supplies no HSK field. Keep
unavailable levels out of the picker during development. Do not infer levels
from frequency or silently switch exam editions.

## Lesson data

Use a stable character identifier independent of collection position.
Each lesson has one primary reading and any useful alternatives. Each
reading carries tone-marked pinyin, one or two short English meanings and
an optional `audioOverride`: Hanzi text the voice speaks instead of the
character, such as 航 for 行 háng. Every alternative reading needs one, as
[per-reading speech][11] speaks the bare character with its primary reading.
For example, 行 can show xíng for “go” or “okay” and háng for “row” or
“profession”. Avoid padding a single clear meaning with a synonym, as in
“winter” and “wintertime”. Each reading meaning can be at most 24 characters
(Unicode grapheme clusters), including any surrounding whitespace.

Give each character a short, ordered list of [common words](#common-words)
that contain it. Store the simplified spelling, tone-marked pinyin for
the whole word and a short English meaning for each entry. A word meaning
can be at most 48 characters after trimming surrounding whitespace. This
limit does not apply to sentence translations.

Use a pinned [CC-CEDICT release][cedict] to find candidate words during
content preparation. The [dictionary format][cedict-format] has no usage
ranking. Use word frequency and editorial review to select everyday words
that illustrate a reading taught in the lesson. Convert numbered tones
to marks, leaving neutral syllables unmarked, as in 学生 (xuésheng).
Review the English meaning in context before bundling each batch.

Include one short, natural example sentence per character with simplified
Chinese, tone-marked pinyin and an English translation. For example, the
lesson for 想 could pair 想法 (xiǎngfa, idea) with 我想去中国。
(Wǒ xiǎng qù Zhōngguó. I want to go to China.)

Keep a lightweight primary reading and gloss for widgets. Bundle words,
sentences, stroke diagrams and any audio assets in the app.
`data/runtime/lessons.json` stores this format, and the simulator tests run
the content checks below. Test migration from the current data. Validate
unique characters, complete references, readings, gloss counts, stroke
coverage and sentence fields when a sentence is present. The `words` key
is required, but the list can be empty. Flag incomplete word entries. Word
spellings must use only Unicode unified ideographs (Hanzi), with no spaces,
punctuation or mixed script, and must include the lesson character. Editorial
review verifies that the spelling is simplified and that it is a real word.

The pinyin check rejects blank text, numbered tones and malformed notation.
It accepts capitalization, apostrophes and hyphens. Sentence pinyin also
accepts ordinary punctuation, including double quotes and parentheses.
Leave neutral syllables unmarked, including in entirely neutral
entries. Valid unmarked notation cannot distinguish a neutral syllable from
one missing its tone mark. Editorial review must check where syllables divide
and which tones to mark, as well as natural language and pronunciation.
Track corrections by character. Keep the website samples in sync.

`just examples check` verifies that every word and sentence spells the
lesson character with a reading the lesson teaches, and that every lesson
belongs to one recorded batch.

Editorial corrections can update wording without changing the schedule.

The [word catalog](words.md) supplies the offline [word lessons](#word-lessons).
It assigns HSK levels from the November 2025 vocabulary list by whole word.
It does not change the bundled Hanzi lessons, their strokes or the Hanzi
order.

## Daily selection

Use the local Gregorian calendar even when the device displays a different
calendar. Everyone on the same local date with the same selection and
schedule versions sees the same Hanzi. Include today and the previous 29
dates from first launch. Store preferences only. History is calculated
from calendar dates and does not track which lessons the user opened.

`data/runtime/schedules.json` maps each collection ID to its versions, oldest
first. Each version has a `start` date written `YYYY-MM-DD` and an `order`
of characters. Every collection (`everyday`, `hsk1` to `hsk6` and `hsk7-9`) has one version
starting on January 1, 2026. Everyday Chinese covers all 3,000 characters,
and the 120-character starter order was retired before release.
`data/schedule/seeds.json` records each seed, and `just schedule build`
never rewrites a version that has started. Expanding a catalog adds a
version with a future start date. Neighbors, including the wrap from the
last entry to the first, may not share a toneless syllable, a `kRSUnicode`
radical or a curated look-alike group. `just schedule check` checks radicals
and groups. The tests flag invalid or out-of-order start dates, duplicates,
characters without a lesson and neighbors with the same toneless primary
syllable, and check that each collection ships its whole set.

For each collection, bundle a fixed shuffled order of unique character
identifiers and an effective local date per schedule version. Review the
order for runs of similar characters. For each requested date choose the
latest applicable version, count signed calendar days from its start and
use positive modulo by that version's length. Use the earliest version
for dates before its start so a new collection has a full archive.
Never derive the index from elapsed seconds or shuffle randomly on the device.

A content correction can update wording in place. A membership or order
change gets a new schedule with a future start date. Keep the previous
order and its lessons available for past dates. Test an archive spanning
the cutover. Simply appending to the indexed array changes its divisor.

A selection of several collections shares one order that the device builds
from the shipped orders. It is a pure function of the shipped orders, the
selection and the date, so it never shuffles randomly.

1. Order the selection as the Settings menu does, whatever order it was saved
   in. For each collection, pick its version for the date as above.
2. A character in several selected collections belongs to the last of them in
   menu order, so an HSK level wins over Everyday Chinese. Walk the selection
   from last to first. Each collection keeps only the characters that no
   later collection kept, in its own relative order.
3. Give entry `j` of a collection with `n` kept characters the key
   `(2j + 1) / (2n)`. Repeatedly take the head with the smallest key,
   breaking ties by menu order. This interleaves the collections in
   proportion to their sizes.
4. Skip rule: walk the heads in key order and take the first whose toneless
   primary syllable differs from the previous pick. When every head clashes,
   take the smallest key.
5. Count signed days from the latest start among the picked versions and use
   positive modulo by the mixed length.

A single collection keeps its shipped order exactly. A mix guarantees only
the sound rule. `kRSUnicode` radicals and look-alike groups are not in the
app, so only `just schedule check` enforces them, for each shipped order.
The tests check that every one of the 255 possible selections shows each
character once per cycle without neighbors that share a toneless syllable.

### Daily words

**Include words in daily lessons** is on unless the App Group holds a Boolean
`false` under `includeWordsInDailyLessons`. A missing or invalid value
includes words. Off gives exactly the Hanzi order above.

`python3 -m tools.words bundle` writes `data/runtime/word-orders.json`, each
collection's dated word order, and `ios/Widget/word-summaries.json`, the
catalog without sentences for the widget. The first version starts on January
1, 2026 and sorts words by the SHA-256 of their spelling. The command never
changes a version that has started, and `python3 -m tools.words check` fails
when either file is stale. A change in membership or order needs a new version
with a future start date, which the command does not write yet.

With words on, the word orders of the selected collections interleave in
proportion to their sizes, ties following menu order. That word stream then
interleaves with the Hanzi order in the same way, Hanzi first on ties. Words
have no sound rule. Each Hanzi and word appears once per cycle, counted from
the latest start among the picked Hanzi and word versions.

Switching collections intentionally recalculates Today and all 30 dates
immediately. Returning to the original selection restores its assignments.
Test switching, relaunch, cycle boundaries, dates before the epoch,
daylight saving transitions, travel and agreement between both widgets
and the app.

## Today and lesson design

`ios/App/Application/HomeView.swift` owns the Today, Saved, History and Search
tabs, in that order. Refresh on activation and significant time changes. Drop a
selected date when it leaves the window. All tabs use
`ios/App/Features/Lesson/LessonView.swift`.

Lead with the date, complete character on a practice grid, the name of the
collection that supplied the character, primary pinyin, speech and meanings.
Include the stroke count and writing controls. Separate alternative readings
and their meanings. Stop playback when leaving a lesson or moving to a
different character.

In landscape, such as a rotated iPhone or the open iPhone Duo, show the
date and writing practice in the left half and the readings, Common words
and example sentence in the right half. A window is landscape when it is
wider than tall. Size the practice grid so the date and the whole grid fit
on screen. The app supports portrait and both landscape orientations.

Use warm ivory in light mode, near-black in dark mode and BiangBiang red
`#de2910` for accents. Use serif headings and pinyin, generous spacing,
subtle practice grids and restrained ink landscape details where useful.
Evaluate BiangBiangUI for compatible components before adding a dependency.
Keep the native SwiftUI layout usable at large text sizes.

### Common words

In every lesson, show **Common words** after the readings and
meanings, before the example sentence. List the words in lesson order.
Show each Chinese word on its own line with its pinyin and English
meaning together underneath. Allow the text to wrap at larger sizes. Hide
Common words or the example sentence when a lesson has none.

The lesson for 学 (xué, to study or to learn) illustrates the layout.

```text
Common words

学习
xuéxí  to study

学生
xuésheng  student

学校
xuéxiào  school
```

Each word with an entry in the word catalog opens its
[word lesson](#word-lessons), whether or not daily words are on. Other words
stay as text.

### Word lessons

A word lesson shows the whole word, its collection or HSK level, pinyin,
English meaning and an example sentence with pinyin and translation. Its
characters sit side by side under the word. Tap one or swipe its card to select
it while the word stays on screen, then tap the card to open the full Hanzi
lesson. Swiping the card never turns a History page. In landscape the word and
characters take the left half and the details the right. Word lessons speak the
whole word and can be [saved](#saved), and have no writing practice. Opening a
word from a lesson works offline and never changes Today.

### Pronunciation

Use iOS text to speech with a Mandarin zh-CN voice. Each reading gets a
separate play control, and each word lesson has one that speaks the whole
word as written. Compare the sound with its pinyin on iPhone.
For a misread or alternative reading, store a same-sounding character in
`audioOverride` and verify it by ear on iPhone. The app bundles no
recordings. Stop any previous utterance first. Explain
how to obtain a missing voice. Check pronunciation in airplane mode.

### Stroke animation

Start with the complete character unless automatic playback is enabled.
Retain upstream stroke medians as well as outlines. In SwiftUI Canvas,
reveal each outline along its median from start to finish, clipped to
that stroke. Use red for the active stroke, dark ink for completed strokes
in light mode, contrasting ink in dark mode and faint guides for future
strokes. Finish without a highlighted stroke. Avoid a web view.

Play, pause, resume, replay and step in either direction. Pause holds the
current drawing position. Manual steps pause playback at a stroke boundary.
Honor the selected speed on both routes. Reduce Motion takes precedence
over automatic playback and uses discrete steps.

**Practice writing**, a separate row below the playback controls, pauses
playback and turns the same square into a writing surface. The controls
below become the stroke count, a **Show guides** switch, **Restart** and
**Done**. The learner draws one stroke at a time, and drawing in the square
never scrolls or pages the lesson. On lift, the app compares the trace with
the next stroke's median by start, end, direction, length, average distance
and turns, offline. The limits allow for a fingertip. A trace that follows
another stroke of the character clearly better is rejected. A match snaps to
ink. A miss fades with a light haptic and the same stroke
stays next. The last stroke shows a checkmark and a brief border pulse.
Reduce Motion removes the fade and the pulse.

Guides start on for each attempt and outline only the next stroke.
Restart clears the strokes and keeps the guide choice. Done returns to the
paused playback. Rotating keeps the written strokes. Attempts and the guide
choice are not saved.

## History

Show a five-column grid at normal text sizes, newest first, grouped under month
and year headings. Each cell shows the Hanzi or word and day of month. Hide pinyin and
glosses until the learner opens the lesson. Highlight today in red with an
additional accessible marker. Adapt the grid for larger text. Each cell is a
calendar page: the abbreviated weekday in a band, the Hanzi or word and the day
of month below. Today's band reads Today. Use three columns at accessibility
text sizes.

Tapping a cell opens the shared lesson. Swipe between adjacent dates
within the 30-day window, including across month boundaries. Stop at
the ends. Pages follow the grid, with the newer day on the left. Swipe right
for the following day and left for the day before. In the navigation bar, the
left arrow is Next day and the right arrow is Previous day. They do the same
without swiping and are disabled at the ends. Reset speech and writing state
on each change. Keep back navigation and accessible controls available.

## Saved

A bookmark button in the navigation bar saves or removes the character or word
of the lesson on screen. It sits left of the Settings gear on Today and left of
the day arrows in History, where it follows the visible day. Lessons opened
from Saved, Search and Common words show it on its own. A tap gives one light
haptic and changes nothing else on screen.

Saved lists each bookmarked character and word once, in one list, newest first.
A character shows its primary reading and meanings, a word its pinyin and
meaning. Tapping a row opens the full lesson without a date. A character lesson
names no collection, and a word lesson still shows its collection or HSK level.
Removing a bookmark there updates the list and leaves the lesson open. Saving
it again moves it to the top. An empty list explains how to add a lesson.

The app stores only the spellings, comma-separated in its standard defaults,
and looks each one up in the bundled catalogs. Bookmarks survive relaunches,
collection and daily words changes and the 30-day window, and never change
Today, History or the widgets. Spellings without a lesson and repeats are
ignored.

## Search

Search is the fourth tab. Learners type or paste simplified Hanzi, or pinyin
with or without tone marks, to find character and word lessons offline,
whatever their collections, the daily words switch and the 30-day window. The
app trims surrounding whitespace. It reads the field once the keyboard commits
its text, so the letters a Chinese keyboard composes raise no error and show no
result.

Matching starts at the beginning of the Hanzi spelling or of the pinyin, never
in the middle. Exact matches come first, then those that only start with the
query. Both groups keep catalog order, characters before words.

For Hanzi, the exact match is the character lesson of one ideograph or the word
with that spelling. Words whose spelling starts with the query follow, so 苹
lists 苹 and then 苹果. A character row shows its primary reading, as in Saved.

Pinyin takes the letters a to z and ü in either case, plus tone marks. v stands
for ü, as on Chinese keyboards. It matches the start of a reading, so pingg
finds 苹果 (píngguǒ) and guo does not. Without a tone mark it matches every
tone, neutral included, so fei finds fēi and féi. With one, the pinyin must
start with the query as typed, so fēi leaves out féi, and a word needs the mark
on every toned vowel typed so far. ü stays distinct from u, so nü and nv find
nǚ and nu does not.

A word's pinyin matches typed joined, as in yige, or with the spaces, hyphens
and apostrophes where the word lesson prints them, as in yī ge or shàng'àn.
Straight and curly apostrophes are the same. Tone numbers, other accents,
separators anywhere else and mixed Hanzi and letters are invalid.

A character appears once, with only the readings that match and their
meanings, in lesson order. It counts as exact when any of them does. So hang
lists 行 with háng alone among the exact matches, and its lesson still leads
with xíng. A word shows its spelling, pinyin and English meaning. jie lists the
characters read jie and the word 饥饿 (jī'è) before words such as 介意.

Tapping a row opens the full character or word lesson titled Search, with the
bookmark button and no date. A character lesson names no collection, and a word
lesson keeps its own. Pressing Search on the keyboard opens the lesson only for
the exact Hanzi spelling, never for a suggestion. Otherwise, and for pinyin, it
hides the keyboard and keeps the list, even with one row. Back keeps the query
and results. When nothing is listed, the space below the field explains what to
do:

| Text                                           | Headline                 | Explanation                                              |
| ---------------------------------------------- | ------------------------ | -------------------------------------------------------- |
| Nothing                                        | Find a character or word | Enter simplified Hanzi or pinyin, with or without tones. |
| One Hanzi without a lesson that starts no word | No lesson for “龘”       | Try another simplified Hanzi.                            |
| Nothing matches                                | No results for “xyz”     | Try another character, word or pinyin spelling.          |
| Anything else                                  | Enter Hanzi or pinyin    | Try 学, 学生 or xuesheng.                                |

Clear empties the field and keeps editing. Switching tabs keeps the query and
the open lesson. The widget link and a reminder tap reset both. The app stores
no query or search history, and a lookup never changes Today, History or the
widgets.

## Daily reminder

The first launch shows the iOS notification prompt once, with no screen of
our own before it. Allowing it turns the reminder on. Refusing leaves it
off, and Settings can turn it on later.

At 18:00 local time, send one local notification with the day's Hanzi to
learners who turned on the reminder and have not opened the app that day. Its
title reads "想 is today's Hanzi". Its body gives the primary pinyin and
meanings and the first common word, as in "xiǎng, ‘think; want to’. You'll see
it in 想要, to want." A lesson without common words reads "It's read xiǎng and
means ‘think; want to’." On a word's day the title reads "学生 is today's word"
and the body "xuéshēng, ‘student’." A reminder is scheduled for every day by
default, and opening the app in any way, including from a widget or a reminder,
cancels that day's. The app keeps one dated reminder for each of the next 30
days, starting tomorrow, and replaces them on every activation, collection
change, daily words change and significant time change.

Reminders store no visit record. They follow the device's time zone and stop
after 30 days without opening the app. Tapping a reminder opens Today as the
widget link does.

## Review prompts

Invite a review with the store's own prompt once Today is on screen: StoreKit
on iPhone and iPad, Google Play In-App Review on Android. The store decides
whether it appears and does not say whether it did or whether the learner
reviewed the app. Add no dialog of our own and no link to the store.

- A launch counts once per local date. Returning from the background, a widget
  or reminder link into a running app, and rotation are not launches. A cold
  launch from a widget or reminder is.
- The first request is due on the fifth counted date, which need not be
  consecutive. Learners who upgrade start from zero.
- A later request needs both another marketing version and 120 calendar days
  since the last one, shown or not.
- Never show it over the first-run notification prompt. Leaving Today cancels
  a request.

Keep only a count up to five with its latest date, then the date and version
of the last request, in the app's own preferences. The widgets and reminders
do not read them.

## Settings

Open a sheet from the top right of Today. Settings is not a tab.

- Collections default to Everyday Chinese. Offer HSK 1 through 6
  and a combined HSK 7–9, labeled without "3.0" as learners know them.
  Learners select one or more in any mix, and the last selected collection
  cannot be deselected.
- **Include words in daily lessons** sits below the collections, defaults to
  on and applies to all of them. Changing it keeps the selection, refreshes
  Today, History and the pending reminders and reloads both widgets.
- Stroke speed defaults to Normal. Automatic playback defaults to off.
- Appearance defaults to System and also offers Light and Dark. It applies
  to the open Settings sheet at once.
- Daily reminder turns on when the learner allows notifications at the first
  launch, and stays off when they refuse. The row turns it on or off later. It
  asks iOS for permission when iOS has not been asked. When permission is
  denied, the row explains how to allow it in iOS Settings.
- Include About, data sources, licenses and privacy. Preserve access to
  the stroke data export with its license.

Persist the selection as a comma-separated list of collection IDs under one
key in a shared App Group available to the signed app and widget extension.
Register the group and configure both targets. Use the default collection
for missing or obsolete preferences and ignore unknown or repeated IDs.
Refresh Today and History immediately and ask WidgetKit to reload both
timelines after a selection change. Persist playback and appearance across
launches.

## Widgets

- `ios/Widget/DailyWidget.swift` currently supports the rectangular
  accessory below the clock. Stack the bold character or word, regular
  pinyin and secondary English meanings. Respect the system tint.
  Check the longest text against light and dark wallpapers.
- The small Home Screen widget shows the same information on rice paper with
  the 每日汉字 seal, in light and dark. It draws the character from
  `ios/Widget/glyphs.txt`, Kaiti outlines without medians written by
  `just strokes`, and falls back to text when an outline is missing. A word is
  set in text and shrinks to fit beside the seal. Tinted
  and clear Home Screens drop the paper and tint the seal. Both families use the
  saved selection in `ios/Shared` and the calendar logic in
  `ios/Packages/MeiriHanziCore`.
- Both widgets follow the daily words switch.
- Supply today and seven future local midnights. Request a new timeline at
  the end. WidgetKit controls the actual refresh time.
- Both widgets open `meirihanzi://today`. Dismiss sheets, reset History,
  Saved and Search navigation and empty the Search field. Verify cold launch and an already open app. Smoke test the
  route after installing on a booted simulator.

```sh
xcrun simctl openurl booted meirihanzi://today
```

## Accessibility

Check VoiceOver reading order, Mandarin character pronunciation, dates,
current stroke announcements, contrast and large text on small iPhones.
Check that VoiceOver reads each common word, its pinyin and its meaning
together before moving to the next word. A Search match reads as one element
with its character or word, then each matching reading and its meanings. A word
lesson's character buttons announce their position and selection, and its card
reads the character, pinyin and meaning. Cover
Settings, every lesson route and both widgets. Keep controls reachable and offer
a way to move between dates without swiping.
Respect Reduce Motion and avoid relying on color alone.

## Licensing

From 0.3.0, application source is open source under [MPL-2.0][license].
Original lesson text uses [CC BY-SA 4.0][cc] and project documentation uses
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
External content keeps its own terms. [NOTICE.md][notice] records the
source, modifications and reuse rights of every bundled item. Add HSK data,
readings, examples, recordings and graphics there before bundling them.
Link to the license and notices from the website and **Credits and licenses**
in Settings. Link the app to the matching source tag `v<marketing version>`.
Bundle the Unicode and HSK mirror notices with the app.
Follow the notice's App Store precautions for every release.

The notice records the [CC-CEDICT][cedict] release, attribution and changes
for the bundled words. The words are shared under [CC BY-SA 4.0][cc], and
its terms stay distinct from the app license. The license text ships in the
app, and **Credits and licenses** in Settings offers the catalog and the license
for export.
Frequency data keeps the terms recorded in the notice. [Words and
sentences](examples.md) records the batches, sources and review status.

[Make Me a Hanzi][source] provides simplified and traditional characters
with PRC stroke order. The [upstream terms][terms] separate two datasets.

- `dictionary.txt` is LGPL-3.0-or-later. The starter readings and meanings
  are independently written. Review terms before importing any dictionary.
- `graphics.txt` comes from Arphic fonts. Preserve the unmodified
  [Arphic Public License][apl] in the app and website. Keep modified
  outlines freely available under that license with a prominent dated
  description in each modified file. Retain the public downloads for
  [app outlines][outlines] and [web samples][samples].

### Regeneration

1. Edit lessons in `data/everyday/catalog.json` or
   `data/hsk/hsk-catalog.json`, then run `just schedule build`. It rebuilds
   `data/runtime/lessons.json` with 想, 山 and 写 first. The importer rejects
   duplicate JSON fields and reads those first three entries for the
   website. The samples are independent of any schedule and must keep
   matching fallback text.
2. Run `just strokes`. The current importer verifies SHA-256 against a
   pinned revision before selecting characters. It keeps the medians for the
   app and leaves them out of the widget outlines in `ios/Widget/glyphs.txt`
   and the website samples. For offline regeneration
   run `python3 tools/strokes.py /path/to/graphics.txt`.
3. If the selection or transform changes, update the dated notice in
   `tools/strokes.py`. Check the revision, hash, license and command set
   when upgrading upstream. Commit the generated resources.
4. Run `just check`. Compare one simple and one complex character visually
   with the source. Check the site's interactive demo.

`StrokeBook.swift` parses absolute M, L, Q, C and Z commands. Coordinates
use a 1024-unit square. Convert each source point to (x, 900 − y) before
scaling. Render each stroke in source order. A bad outline must fall back
to readable text. Missing lesson data falls back to 想. Tests must catch
either condition before shipping.

## Release checks

- See the [README](../README.md) for tooling. Edit `ios/project.yml` for
  target settings and run `just project` with XcodeGen 2.49.1. Commit
  the generated project and property lists.
- Verify device signing for `dev.veeso.meirihanzi`, the `.widget` extension
  and their shared App Group. Test a signed build on an iPhone, including
  next-day refresh, the reminder at 6 PM (skipped after opening the app or
  a widget, and after a time zone change), time zone changes, collection changes, offline use,
  missing voices, both widget galleries and upgrades. Record the device,
  system version and results. Simulator tests cannot certify these cases.
- The supplied sources were `~/Downloads/logo.png` (1024 square) and
  `~/Downloads/logotype.png` (1024 by 256). Use the copies in `site/assets`.
  Keep the icon identical to the square logo. Update favicon, touch icon
  and social card when branding changes.
- Prepare TestFlight, screenshots and a free App Store listing. Check the
  privacy statement and content rights. Keep store submission and public
  release separate from development. Publish the store link only when live.
- Serve [the website][site] from GitHub Pages using Actions. The intended
  DNS target is `veeso-dev.github.io`. Keep the Pages domain, `site/CNAME`,
  canonical links, social metadata, structured data and sitemap aligned.
  Keep the hero at least `100vh` tall. Verify HTTPS and both pages.
  Update the README and website counts, widget descriptions and preview
  as the shipped capabilities change.

[cedict]: https://www.mdbg.net/chinese/dictionary?page=cedict
[cedict-format]: https://cc-cedict.org/wiki/syntax_v2
[cc]: https://creativecommons.org/licenses/by-sa/4.0/
[source]: https://github.com/skishore/makemeahanzi
[terms]: https://github.com/skishore/makemeahanzi/blob/master/COPYING
[apl]: ../data/licenses/ARPHICPL.TXT
[license]: ../LICENSE
[notice]: ../NOTICE.md
[outlines]: ../data/runtime/strokes.json
[samples]: ../site/assets/samples.json
[site]: https://meiri-hanzi.veeso.dev/
[issues]: https://github.com/veeso-dev/meiri-hanzi/issues
[1]: https://github.com/veeso-dev/meiri-hanzi/issues/1
[2]: https://github.com/veeso-dev/meiri-hanzi/issues/2
[3]: https://github.com/veeso-dev/meiri-hanzi/issues/3
[4]: https://github.com/veeso-dev/meiri-hanzi/issues/4
[5]: https://github.com/veeso-dev/meiri-hanzi/issues/5
[6]: https://github.com/veeso-dev/meiri-hanzi/issues/6
[7]: https://github.com/veeso-dev/meiri-hanzi/issues/7
[8]: https://github.com/veeso-dev/meiri-hanzi/issues/8
[9]: https://github.com/veeso-dev/meiri-hanzi/issues/9
[10]: https://github.com/veeso-dev/meiri-hanzi/issues/10
[11]: https://github.com/veeso-dev/meiri-hanzi/issues/11
[12]: https://github.com/veeso-dev/meiri-hanzi/issues/12
[13]: https://github.com/veeso-dev/meiri-hanzi/issues/13
[14]: https://github.com/veeso-dev/meiri-hanzi/issues/14
[15]: https://github.com/veeso-dev/meiri-hanzi/issues/15
[16]: https://github.com/veeso-dev/meiri-hanzi/issues/16
[17]: https://github.com/veeso-dev/meiri-hanzi/issues/17
