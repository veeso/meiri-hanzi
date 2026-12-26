# Contributing to Meiri Hanzi

You keep copyright in your contributions. We do not require a contributor
license agreement. Submit code under [MPL-2.0](LICENSE), original lesson
text under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
and documentation under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

## Submit a change

1. Read the [spec](docs/spec.md) and [AI policy](AI_POLICY.md). For new
   data, document its source, changes and reuse terms in [NOTICE.md](NOTICE.md).
   Do not assume an HSK mirror can grant rights to the official syllabus.
2. Add `SPDX-License-Identifier: MPL-2.0` in a comment on new code files.
   Run `just fmt` and `just check`. See the [README](README.md) for the Apple
   and Android setup.
3. Sign off each commit with `git commit -s` to certify the
   [Developer Certificate of Origin](https://developercertificate.org/).
   Submit a pull request using the repository template.

## Distribute a fork

Use your own name and replace the icon in
`ios/App/Assets.xcassets/AppIcon.appiconset/` with your own 1024 × 1024 PNG.
Change the signing team, bundle identifiers and App Group in `ios/project.yml`
and the matching group in `ios/Shared/Preferences/SchedulePreferences.swift`,
then run `just project`.

For Android, replace `android/app/src/main/res/drawable-nodpi/logo.png` and
change `applicationId` in `android/app/build.gradle.kts`.

Keep license and attribution notices. Give recipients access to the exact
MPL-covered source you distribute, including your changes, under MPL-2.0.
Update the source links in Settings to point to your release. Review the
[branding, data restrictions and App Store precautions](NOTICE.md) before
redistributing any resources.
