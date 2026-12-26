# Google Play assets

`just assets_android` captures the debug app on two Pixel emulators and
composes the Google Play listing images. The Apple sets and their rules in
[AGENTS.md](../AGENTS.md) are separate and unchanged.

Check Google's [preview asset requirements][play] before a release.

## Emulators

Create both from their device profiles with Google Play ARM64 images. The
command refuses any other name, screen size or density.

| Variable        | Virtual device | Android       | Screen      | Density |
| --------------- | -------------- | ------------- | ----------- | ------- |
| `PIXEL_SERIAL`  | `Pixel_10_Pro` | 17 (API 37.2) | 1280 × 2856 | 480 dpi |
| `TABLET_SERIAL` | `Pixel_Tablet` | 16 (API 36)   | 2560 × 1600 | 320 dpi |

## Capture

It needs Google Chrome and ImageMagick (`magick`). Start both emulators, set
to English, then run:

```sh
emulator -avd Pixel_10_Pro -port 5556 -no-snapshot-save &
emulator -avd Pixel_Tablet -port 5558 -no-snapshot-save &
PIXEL_SERIAL=emulator-5556 TABLET_SERIAL=emulator-5558 just assets_android
```

The run reinstalls the app, sets the clock to 09:41 on March 14, 2027 in
Europe/Rome and shows a clean status bar, so every screen uses the lesson for
行. It restores the clock and uninstalls the app when it finishes. It replaces
`assets/Android/`, which Git ignores; commit nothing from it without approval.

A debug-only activity, `PinWidgetActivity`, places the two widgets. Release
builds do not contain it.

## Output

| Path                          | Contents                              |
| ----------------------------- | ------------------------------------- |
| `assets/Android/Application/` | Native screen captures                |
| `assets/Android/Widgets/`     | Both Glance widgets as the host draws |
| `assets/Android/Store/`       | Eight composed screenshots per device |
| `assets/Android/Creative/`    | Play icon and feature graphic         |
| `android/build/assets/`       | Contact sheets and a ZIP of `assets/` |

Screenshots are 24-bit sRGB PNG without alpha: 1440 × 2560 for the phone and
2560 × 1440 for the tablet. The icon is a 512 × 512 PNG with an alpha channel
and the feature graphic 1024 × 500. Both reuse the approved artwork.

Upload order: Lesson, Widgets, Strokes, Writing, WordLesson, History, Search,
Saved. Open every image and both contact sheets before uploading.

The widgets are shown on the Home Screen only. Lock screen placement depends
on the device, so no screenshot claims it.

[play]: https://support.google.com/googleplay/android-developer/answer/9866151
