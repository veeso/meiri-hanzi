# SPDX-License-Identifier: MPL-2.0

# Preview unreleased Conventional Commits for a version.
[group('changelog')]
changelog_preview version:
  git-cliff --config cliff.toml --unreleased --tag "v{{ version }}" --strip all

# Generate CHANGELOG.md, ios/CHANGELOG.md and android/CHANGELOG.md through the requested version.
# The platform changelogs start after 0.3.0 and list the commits touching their app or the shared data.
# VERSION is included so that each release keeps its own section.
[group('changelog')]
changelog version:
  git-cliff --config cliff.toml --tag "v{{ version }}" --output CHANGELOG.md
  for app in ios android; do git-cliff --config cliff.toml --tag "v{{ version }}" --include-path VERSION --include-path "$app/**" --include-path "data/**" --output "$app/CHANGELOG.md" v0.3.0..HEAD || exit 1; done
  just fmt "CHANGELOG.md ios/CHANGELOG.md android/CHANGELOG.md"

# Tag a version and create a GitHub release with the global (not per-platform) changelog section as notes.
[group('changelog')]
gh_release version:
  test "$(cat VERSION)" = {{ quote(version) }} && just version_check && \
  notes="$(just changelog_preview {{ version }})" && \
  git tag "v{{ version }}" && \
  git push origin "v{{ version }}" && \
  echo "$notes" | gh release create "v{{ version }}" --title "v{{ version }}" --notes-file -
