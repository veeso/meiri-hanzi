# SPDX-License-Identifier: MPL-2.0

ios_project := "ios/Meiri Hanzi.xcodeproj"
ios_scheme := "Meiri Hanzi"
ios_destination := env("IOS_DESTINATION", "platform=iOS Simulator,name=iPhone 17")

# Build for the iOS Simulator.
[group('build')]
build_ios args="":
  xcodebuild -project {{ quote(ios_project) }} -scheme {{ quote(ios_scheme) }} -destination "generic/platform=iOS Simulator" build {{ args }}

# Run Swift Testing on the selected iPhone simulator.
[group('build')]
test_ios args="":
  xcodebuild test -project {{ quote(ios_project) }} -scheme {{ quote(ios_scheme) }} -destination {{ quote(ios_destination) }} {{ args }}

# Run the MeiriHanziCore tests on this Mac.
[group('build')]
test_core:
  swift test --package-path ios/Packages/MeiriHanziCore

# Regenerate the checked-in Xcode project after target or file changes.
[group('build')]
project:
  python3 -m tools.version sync
  xcodegen generate --spec ios/project.yml

# Build the static site CSS.
[group('build')]
build_site:
  npx --yes tailwindcss@3.4.17 -i ./site/input.css -o ./site/output.css --minify

# Refresh the stroke outlines from the pinned upstream file.
[group('build')]
strokes:
  python3 tools/strokes.py

# Curate the Everyday Chinese data (select, candidates or check).
[group('build')]
everyday *args:
  uv run --no-project --with wordfreq==3.1.1 python3 -m tools.everyday {{ args }}

# Build or check the HSK 3.0 collections (select, candidates or check).
[group('build')]
hsk *args:
  uv run --no-project --with wordfreq==3.1.1 python3 -m tools.hsk {{ args }}

# Build or check the daily orders and the bundled catalog (build or check).
[group('build')]
schedule *args:
  python3 -m tools.schedule {{ args }}

# Plan, pre-fill or check the common words and example sentences (batches, draft or check).
[group('build')]
examples *args:
  python3 -m tools.examples {{ args }}

# Assemble the Android debug app.
[group('build')]
build_android:
  android/gradlew -p android :app:assembleDebug

# Run the Android JVM tests.
[group('build')]
test_android:
  android/gradlew -p android :core:test :app:testDebugUnitTest

# Run the instrumented tests on the connected emulator or device.
[group('build')]
test_android_ui:
  android/gradlew -p android :app:connectedDebugAndroidTest

# Capture and compose the Google Play assets on the two Pixel emulators.
[group('build')]
assets_android:
  python3 -m tools.android_assets

[group('build')]
build: build_ios

[group('build')]
test: test_core test_ios
