# iOS architecture

Use `structuring-mobile-apps` when available for feature and module changes.
Follow these local boundaries even when the skill is absent.

- Put models, catalog lookup, search and schedule rules in the local
  `Packages/MeiriHanziCore` library. Pass inputs explicitly. Keep platform
  storage, UI and widget APIs out. Expose only what consumers use.
- `Shared` compiles into both Apple targets. Keep App Group preferences,
  bundle selection, common styling and deep links here. Preserve the app's
  full word catalog and the widget's summaries. Keep timelines in `Widget`.
- `App/Application` owns navigation and lifecycle. Group screens and state
  under `App/Features` by feature. All lesson entry points share Lesson.
  Keep strokes and writing there. Put preference rows in
  `App/Features/Settings/SettingsView.swift`.
- Keep local state in the owning view. Extract an observable model when
  several actions coordinate state. Keep feature-only views local. Use
  `App/Components` for UI reused across features and `App/Services` for
  speech and notifications.
- Edit `project.yml` for target membership. From the repository root run
  `just project` after file changes. Run `just test_core` for pure rules.
  Keep bundle and UI tests in Xcode. Run `just fmt` and `just check` before
  handoff. Keep both test groups in CI.
