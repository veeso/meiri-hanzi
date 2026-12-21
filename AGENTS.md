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
- In `ios/project.yml`, set `CURRENT_PROJECT_VERSION` for the app and widget
  by removing the dots from `MARKETING_VERSION`, then dropping leading zeros.
  Examples: `1.0.0` becomes `100`, `0.0.1` becomes `1`, `0.1.0` becomes `10`
  and `0.2.0` becomes `20`.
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
  two tabs. Add preferences as rows in `ios/App/SettingsView.swift`.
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
