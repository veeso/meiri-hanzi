# Changelog

All notable changes to this project are documented in this file.

## 0.3.2

Released on 2027-01-02

### Added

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

- show prefix matches after exact search results

> Find Hanzi and pinyin prefixes while keeping exact Hanzi submission. Refs #65.

### Performance

- **android:** improve lesson and widget responsiveness (#66)

> Reduce stroke lookup and widget refresh work, and shrink release builds. Keep settings, history playback, search, and reminders correct through the Android lifecycle.
