# Meiri Hanzi development

Read the [implementation spec](docs/spec.md) and [README](README.md) first.
The spec distinguishes the starter build from the approved release scope.
Follow the [implementation order](docs/spec.md#implementation-order) for
dependencies and use the [open issues][issues] for current progress.
Start with [the lesson format][first] for the data work.

- Match the issue to its spec section and check existing behavior first.
- Use the shared schedule and lesson view for all entry points.
- In landscape (wider than tall, such as a rotated iPhone or the open iPhone
  Duo), split screens with a primary visual into two equal columns: the
  visual on the left, its details on the right. Decide from the view's size,
  not size class.
- `VERSION` holds the version of both apps. Change it only with
  `just bump <version>` and check it with `just version_check`. The build
  number is the version without its dots and leading zeros: `0.3.0` is `30`.
- Run `just project` after version, target or file changes.
- Run `just strokes` after lesson edits. Review the effect on past dates.
- Run `just build_site` after site edits and commit the compiled CSS.
- Use `just fmt` and `just check` before handoff.
- Keep generated stroke data with its notices and Arphic license.
- Keep session logs and review artifacts outside the checkout.
- Keep the spec and README in sync with shipped behavior. Record remaining
  device checks or dependencies at handoff.

## Settings

- Settings is a sheet opened from the gear at the top right of Today. Keep
  two tabs. Add preferences as rows in
  `ios/App/Features/Settings/SettingsView.swift`.
- Store values a widget reads in the App Group through
  `Schedule.preferences`. Keep app-only values in standard defaults with
  `@AppStorage`. Define each key as a constant on the type that owns it.
- Read saved values through a function that falls back to the default for
  missing or obsolete values, as `Schedule.selection(saved:)` does.
- Reload widget timelines after changing anything a widget shows.
- About, credits, licenses, data exports and privacy live only in Settings.
  Record new bundled content in **Credits and licenses** and in NOTICE.md.
- Settings UI tests start from defaults with `UITEST_SETTINGS=clear` and
  reset the same way in teardown.

## Branch Naming

Always use a branch with a name with the following schema:

`<type>/{issue-number}-{issue-title-slug}`

for example:

`feat/76-add-new-feature`

or

`fix/77-fix-bug-in-feature`

## Pull request screenshots

Every pull request that changes how the app or a widget looks or behaves on
screen must include screenshots of the affected screens. Put them under
**Screenshots** in the [pull request template][pr-template]. For changes with
no visible effect, such as docs, tooling or refactors, write "No visible
changes" there.

- Show before and after when changing an existing screen. Include light and
  dark mode when colors or layout change.
- Build and run the branch on an iPhone simulator. If `simctl` is missing,
  set `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` for the
  command. Leave simulators that were already booted alone.
- Capture launch screens with `xcrun simctl io <udid> screenshot <file>`.
- For screens that need taps, save an `XCTAttachment` with the `.keepAlways`
  lifetime from a UI test. Export it with
  `xcrun xcresulttool export attachments`. Do not commit a test that exists
  only to take screenshots.
- Open each image and check that it shows the change before uploading it.
- Upload with `gh pr create --attach '<file>#<alt text>'`, or `gh pr edit`
  for an open pull request. Do not commit the images.
- If a screen cannot be captured, say which one and why in the pull request.

[issues]: https://github.com/veeso-dev/meiri-hanzi/issues
[first]: https://github.com/veeso-dev/meiri-hanzi/issues/7
[pr-template]: PULL_REQUEST_TEMPLATE.md

## Release assets

By default, generate both App Store and Google Play assets under `assets/`.
For a platform-specific request, regenerate only that platform. Keep website
assets in `site/assets/`. Commit release assets only when explicitly requested.

Before generating Apple assets, check Apple's latest
[screenshot specifications][apple-screenshots] and
[creative asset specifications][apple-creative-assets].

### Directory structure

- `assets/AppIcon.png`: original application icon.
- `assets/Application/`: raw simulator screenshots without decorations.
- `assets/Store/`: promotional screenshots ready for App Store Connect.
- `assets/Widgets/`: standalone widget renders.
- `assets/Creative/`: product page header and search results artwork.

Keep raw screenshots separate from promotional screenshots so that the
marketing layout can be changed without capturing the application again.

### App Store screenshot dimensions

All dimensions are width by height in pixels.

| Device                   | Filename prefix         | Width | Height |
| ------------------------ | ----------------------- | ----- | ------ |
| iPhone 18 Pro (6.3")     | iPhone18Pro             | 1206  | 2622   |
| iPhone Duo outer         | iPhoneDuo               | 1398  | 2034   |
| iPhone Duo inner rotated | iPhoneDuoInnerLandscape | 2853  | 2007   |
| iPad Pro 13"             | iPadPro13-inch          | 2064  | 2752   |

- Always generate the iPhone 18 Pro set at 1206 × 2622. This is the
  medium Dynamic Island display slot in App Store Connect.
- For Apple devices, generate only these four sets, including for the website.
  Never generate iPhone Pro Max or iPhone Duo inner portrait screenshots.
- Capture each device using its corresponding simulator whenever possible.
- Never stretch screenshots to fit another aspect ratio.
- Do not confuse screenshot dimensions with app preview video dimensions.

### Application screenshots

Build and launch the current application on the iOS Simulator. Use actual
application screens, never AI-generated approximations of the interface.

Use the following filename convention:

`assets/Application/<Device>-<Screen>.png`

Capture these screens:

- `Lesson`: today's lesson with the complete character and readings.
- `Strokes`: stroke playback paused partway through the character.
- `Words`: common words, alternative readings and an example sentence.
- `History`: the populated 30-day history grid.
- `Collections`: the collection selection screen in Settings.

Use the same lesson across devices where possible. Prefer 行, which
demonstrates the alternative readings xíng and háng through 旅行 and 银行.
Use the existing UI test date override to select the lesson rather than
changing production data.

Use light mode, default text size, a clean status bar at 09:41 and a full
battery. Dismiss permission prompts and remove all test-only controls.

For screens requiring interaction, use temporary UI tests and export
screenshots from XCTest attachments. Do not commit screenshot-only tests.

### App Store promotional screenshots

Use the following filename convention:

`assets/Store/<Device>-<Number>-<Screen>.png`

Keep the following upload order and copy unless the application changes:

1. `01-Lesson`
   - Headline: One Hanzi a day
   - Caption: Hear how to say it in Mandarin
2. `02-Widgets`
   - Headline: Today's Hanzi at a glance
   - Caption: Tap either widget to open the lesson
3. `03-Strokes`
   - Headline: Follow each stroke
   - Caption: Replay it or step through at your pace
4. `04-Words`
   - Headline: One character, two sounds
   - Caption: See how words change the reading
5. `05-History`
   - Headline: Revisit the last 30 days
   - Caption: Tap a date to review its lesson
6. `06-Collections`
   - Headline: Choose what you study
   - Caption: Mix everyday Chinese and HSK levels

Omit the dedicated Words screenshot on iPad or other devices where the
complete content is already visible in the Lesson screenshot. Preserve
the numbering of the remaining screenshots.

Match the existing promotional assets:

- Use the brand vermilion background (`#DE2910`).
- Use white Avenir Next typography with bold headlines.
- Place the original Meiri Hanzi wordmark at the top.
- Use `site/assets/logotype.png` rather than recreating the wordmark.
- Center the application screenshot inside a realistic device frame.
- Preserve the screen aspect ratio, rounded corners and subtle shadow.
- Keep the headline above the device and the caption below it.
- Adapt the composition for landscape and tablet displays.
- Use the existing Chinese mountain artwork for the widget composition.
- Keep all text readable and prevent clipping or overlapping elements.
- Do not advertise functionality that is unavailable in the release.

### Widgets and application icon

| Asset              | Width | Height |
| ------------------ | ----- | ------ |
| `AppIcon.png`      | 1024  | 1024   |
| `Widgets/Home.png` | 1020  | 1020   |
| `Widgets/Lock.png` | 960   | 432    |

Use the original application icon from `site/assets/logo.png`.
Do not apply rounded corners to the application icon.

Render widgets using the actual WidgetKit views and match their appearance
on the device. These standalone widget dimensions are project conventions,
not App Store screenshot upload sizes.

The Widgets promotional screenshot must include both the Home Screen and
Lock Screen widgets with the same character as the application screenshots.

### Header and search results

Generate the following creative assets under `assets/Creative/`.

| Asset                     | Width | Height |
| ------------------------- | ----- | ------ |
| `Header.png`              | 3840  | 1646   |
| `Universal.png`           | 5244  | 2950   |
| `SearchResults.png`       | 3840  | 2560   |
| `SearchResults-Small.png` | 1920  | 1280   |

Prefer the Universal asset when using the same artwork for the product
page header and search results. Dedicated search results artwork is
optional.

Keep the main subject inside Apple's art safe areas. Coordinates are
measured from the top-left corner of the image.

| Asset          | X    | Y   | Width | Height |
| -------------- | ---- | --- | ----- | ------ |
| Header         | 1097 | 493 | 1646  | 661    |
| Universal      | 1921 | 660 | 1402  | 962    |
| Search results | 836  | 765 | 2168  | 1030   |

The search results safe area above applies to the 3840 × 2560 canvas.
Scale it proportionally for smaller exports.

Preserve the existing creative direction:

- Traditional Chinese ink and wash landscape painting.
- Warm ivory rice paper texture.
- Misty mountains, pine trees and subtle water reflections.
- A vermilion sun with a central black calligraphic character.
- Prefer 山 (shān, mountain) to match the landscape.
- Verify that the Chinese character is written correctly.
- Keep the composition simple and the main subject clearly identifiable.
- Avoid marketing copy, device frames, badges and additional logos.
- Extend the background across the entire canvas.

Reuse approved artwork whenever possible. Do not regenerate it for every
release unless a visual change is requested.

### Google Play assets

- Run `just assets_android` with the standard Pixel 10 (`Pixel10`) in
  portrait and Pixel Tablet (`PixelTablet`) in landscape. Use the emulator
  profiles and upload order in [Google Play assets](docs/android-assets.md).
- Keep native captures, widget crops, eight store images per device and
  shared artwork under `assets/Android/`. Review both contact sheets in
  `android/build/assets/` and keep them out of the release archive.

### Export and validation

Before delivering assets:

- Export App Store images as 8-bit RGB PNG files in sRGB.
- Remove alpha from store screenshots. Keep the Play icon in 32-bit RGBA.
- Verify the actual pixel dimensions of every exported file.
- Check the display slot against App Store Connect's accepted dimensions.
- Open every image and inspect the text, character, device frame and layout.
- Generate a contact sheet for each device for visual review.
- Check that creative artwork remains visible within Apple's safe areas.
- Ensure screenshots represent the current release.
- Package the complete `assets/` directory as a ZIP archive.
- Provide separate ZIP archives per device when requested.
- Keep contact sheets, temporary scripts and simulator build products
  outside the release archive.
- Get explicit approval before uploading to App Store Connect or Google Play.

[apple-screenshots]: https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/
[apple-creative-assets]: https://developer.apple.com/help/app-store-connect/reference/app-information/creative-assets-specifications/
