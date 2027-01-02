# Changelog

All notable changes to this project are documented in this file.

## 0.3.2

Released on 2027-01-02

### Added

- **ios:** request a StoreKit review after five launch days

> Limit repeat attempts to a new version after 120 days. Refs #69.

- **android:** request Google Play reviews on eligible launches

> Apply the five-day rule and 120-day version gate without blocking Today.

## 0.3.1

Released on 2026-12-29

### Added

- bring Meiri Hanzi to Android phones and tablets (#64)

> - feat: bring Meiri Hanzi to Android phones and tablets
>
> Share lessons and versions, match offline study and widgets, and prepare both store listings.

### Fixed

- **site:** update header to mention it's for iOS and Android
- show prefix matches after exact search results

> Find Hanzi and pinyin prefixes while keeping exact Hanzi submission. Refs #65.

### Performance

- **android:** improve lesson and widget responsiveness (#66)

> Reduce stroke lookup and widget refresh work, and shrink release builds. Keep settings, history playback, search, and reminders correct through the Android lifecycle.

## 0.3.0

Released on 2026-12-26

### Added

- **data:** add word lessons by HSK level (#55)

> Classify whole words using the November 2025 syllabus and account for every Common word with a lesson or a missing-character exclusion.

- practice writing Hanzi one stroke at a time (#56)

> Let learners trace the next stroke or hide the guide and write from memory in the lesson square. Check each stroke offline and give immediate feedback without moving the lesson.

- adopt MPL-2.0 and show release source and licenses in Settings (#57)

> Open the code from 0.3.0 while keeping lesson text, documentation, branding and third-party resources under separate terms. Document contributor sign-off without a CLA.

- include optional word lessons in daily learning (#58)

> Mix words into Today, History, widgets and reminders by default. Keep offline word exploration available on the original Hanzi schedule.
>
> Word lessons play the whole word with a Mandarin voice and can be saved alongside characters.

- **search:** find words by Hanzi or pinyin (#59)

> Match whole words offline with or without tones and open the selected word lesson. Keep individual character results.

### Changed

- **ios:** share lesson rules and group screens by feature

> Use one local Swift package for the app and widget. Run domain tests on the host and keep resource and interface checks in Xcode.

## 0.2.0

Released on 2026-12-24

### Added

- **site:** add the App Store badge to the homepage and README (#49)
- save Hanzi lessons for later (#51)

> Bookmark characters from Today or History and reopen them in Saved after collections or dates change.

- find a Hanzi lesson from Search (#52)

> Look up a single character offline across all collections. Open the shared lesson without changing Today or History and allow bookmarking from Search.

- find Hanzi by pinyin, with or without tones (#53)

> Search now takes one pinyin syllable as well as a single Hanzi, across all collections and offline. A syllable without a tone mark matches every tone, so fei finds fēi and féi. With a tone mark it matches that tone only. v stands for ü, as on Chinese keyboards.
>
> Each character appears once with only its matching readings, and opens its full lesson. The keyboard Search key opens a lesson only for a Hanzi.

### Fixed

- **history:** match lesson navigation to the calendar order (#50)

> The History calendar shows newer days on the left, but an opened lesson placed them on the right. Swiping right or tapping the left arrow now opens the next day, and swiping left or tapping the right arrow opens the previous day. The arrow pointing past either end of the 30 days is disabled.
>
> The pager also scrolls to the tapped day when it appears. On its own it showed the first page instead of the second, which the new order would have made yesterday.

## 0.1.0

Released on 2026-12-21

### Added

- add daily Hanzi lessons, a Lock Screen widget and the project website
- apply the Meiri Hanzi artwork and BiangBiang red
- **lesson:** show the direction of each handwriting stroke (#19)

> - feat(lesson): show the direction of each handwriting stroke
>
> The stroke player now draws each stroke from its start to its end
> along the Make Me a Hanzi median, clipped to the stroke outline. The
> importer keeps the medians in the app resource. Learners can pause,
> resume, step in both directions and replay on Today and History. Speed
> and automatic playback read the saved strokeSpeed and strokeAutoPlay
> preferences, and Reduce Motion uses whole-stroke steps.

- **lesson:** add the offline lesson format and content checks (#21)

> Each lesson now lists its readings with the primary one first, an ordered list of common words and an optional example sentence. The 120 starter lessons keep their order and wording, except that 冬 now keeps only “winter.” Today, History and the widget all read the primary reading through the same properties. Tests now flag duplicate characters, missing readings, meanings that are not one or two distinct short phrases, incomplete words and sentences, words missing the lesson character and broken stroke data.

- **everyday:** curate 3,000 characters for Everyday Chinese (#25)

> Everyday Chinese now has 3,000 common simplified characters, chosen from level 1 of the 2013 standard character list by how often they appear in wordfreq data. The 120 starter characters and anchor characters for everyday topics are always included, and literary or name-only characters are left out. Each character has a primary reading and short English meanings, a verified stroke diagram, and candidate words from CC-CEDICT or a recorded gap for #10. The new readings and meanings were drafted with AI and await review in #1. The app still shows the starter rotation until the versioned schedules in #3.

- **hsk:** build seven HSK 3.0 character collections (#27)
- **schedule:** keep daily selections stable across collection updates (#24)

> Each collection now has dated schedule versions in schedules.json, separate from the lesson catalog. Every date uses the latest version that has started, counts days from that version's start and wraps around its own length, so an update starts on its announced date and earlier dates keep their characters. Dates before the first version use it, and an unknown collection falls back to Everyday Chinese. The starter order is Everyday Chinese version 1 from January 1, 2026, so no date changes. Tests now check schedule dates, duplicates, missing lessons and sound-alike neighbors.

- **schedule:** ship shuffled daily orders for every collection (#28)

> Everyday Chinese now rotates all 3,000 characters in a shuffled order, replacing the 120-character starter order before release, and each of the seven HSK 3.0 collections has its own order. The orders come from a seed recorded in data/schedule/seeds.json, neighbors never share a syllable, a radical or a curated look-alike group, and a version is never rewritten once it starts. The app now bundles all 3,269 lessons and their stroke diagrams.

- **speech:** give each reading its own Mandarin pronunciation (#29)

> Each reading now has its own listen button. Alternative readings speak a same-sounding character stored in audioOverride, so 行 háng says háng instead of xíng. Starting a reading stops the previous one, and the missing-voice alert gives the Settings path to download a Mandarin voice. The content checks require an override on every alternative reading and reject overrides that are not Hanzi. 行 gains háng as the first alternative reading.

- **lessons:** add common words and example sentences to every lesson (#30)

> All 3,269 lessons now carry one to three common words and a short example sentence with pinyin and an English translation. The content was AI-drafted in 11 recorded batches from pinned CC-CEDICT candidates ranked by wordfreq, and awaits language review in #1. A new tool checks that every word and sentence spells the lesson character with a taught reading, and adds alternative readings where common words need them. Words are shared under CC BY-SA 4.0, whose license text and data export now ship in the Licenses sheet. The lesson screen shows them from #12.

- **lesson:** finish the shared lesson screen (#31)

> Today and History both show the lesson's common words after its readings and the translated example sentence after that. Each word is one VoiceOver element. The sections stay hidden when a lesson has none. Listen and stroke buttons now grow with Dynamic Type, the listen button moves under its pinyin at accessibility sizes, wrapped text stays centered and the content keeps a readable width on wide screens.
>
> The app now rotates to landscape. Whenever the lesson is wider than tall, such as a rotated iPhone or the open iPhone Duo, it splits into two columns: date and writing practice on the left, readings and examples on the right. The practice grid shrinks to the window height so the date and whole character stay on screen.

- **settings:** add settings for the collection, playback and appearance (#32)

> - feat(settings): add settings for the collection, playback and appearance
>
> Today opens a Settings sheet from its top right. Learners choose Everyday Chinese or an HSK 3.0 collection, stroke speed, automatic playback and appearance. The collection is saved in an App Group that the widget reads, Today and History recalculate at once and widget timelines reload. Credits, licenses, About and Privacy moved from the Today toolbar into Settings. AGENTS.md records the settings conventions.

- **settings:** let learners mix several collections (#35)

> Settings now selects one or more collections. Today, History and the Lock Screen widget mix the selected collections into one daily order that interleaves them in proportion to their size, avoids sound-alike neighbors and gives a shared character to its HSK level. A single collection keeps its shipped order. The lesson screen shows which collection each character came from.

- **history:** browse 30 days in a calendar grid and swipe between lessons (#42)

> - feat(history): browse 30 days in a calendar grid and swipe between lessons
>
> History now shows the last 30 days as five-column grids under month headings, newest first. Each cell is a calendar page with the weekday, the character and the day, without pinyin or meanings. Today's page is red and labeled Today. At accessibility text sizes the grid uses three columns. An opened lesson can be swiped to the following or previous day, or changed with the Previous day and Next day buttons, and stops at both ends of the window. Each change starts the new lesson fresh.

- **widget:** add a small Home Screen widget (#43)

> The daily widget now also comes in the small Home Screen size, in a rice paper and seal design with light and dark colors. It shows the same character, pinyin and meanings as Today and the Lock Screen, follows the selected collections and opens Today on tap. The character is drawn from Kaiti outlines written for the widget by just strokes, because iOS has no Simplified Chinese serif font.

- **reminder:** remind learners about today's Hanzi at 6 PM (#45)
- **site:** show daily lessons and widgets with app screenshots (#46)

> - feat(site): show daily lessons and widgets with app screenshots

### Fixed

- **site:** fill the viewport with the hero landscape
- **site:** use a full viewport minimum and refresh cached styles
- **lessons:** review readings, meanings, words and sentences (#34)

> All 3,269 lessons in the 11 batches were reviewed by AI against the #1 criteria and marked reviewed. Wrong pinyin, redundant or misleading meanings, unnatural words and sentences were corrected in the catalogs. Each batch record now lists the corrections the review could not settle, by character, and a check validates that list. The schedules are unchanged.

- add all orientation
- **site:** link the footer to a dedicated support page

> The footer's Support link jumped to a single line at the bottom of the
> FAQ, so clicking it barely scrolled. A dedicated support.html page also
> gives the App Store listing a support URL with contact details.
