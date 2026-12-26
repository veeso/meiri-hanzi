# SPDX-License-Identifier: MPL-2.0

# Set the version and build number of both apps, such as `just bump 0.4.0`.
[group('version')]
bump version:
  python3 -m tools.version bump {{ quote(version) }}

# Check that both apps carry the version in VERSION. Changes nothing.
[group('version')]
version_check:
  python3 -m tools.version check
  android/gradlew -p android -q :app:checkVersion \
    -PexpectedVersionName="$(cat VERSION)" -PexpectedVersionCode="$(python3 -m tools.version code)"
