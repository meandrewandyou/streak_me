# AGENTS.md

Instructions for AI coding agents working in this project.

Do not add AI attribution to commits or pull requests, including AI
`Co-Authored-By` trailers or generated-by signatures. Preserve genuine human
attribution.

## What this is

streak_me is a Flutter app for Android and iOS. Streakme is a local-first
streak tracker: people define personal streaks, run them, and look back at how
those runs went. The app code is still the Flutter counter scaffold.

## Proportional engineering

Build for established requirements, not hypothetical scale, threats, or future
flexibility. Reuse existing code, the standard library, native platform features,
and installed dependencies before adding machinery.

- Unknown scale or extensibility defaults to the smaller reversible design. Do
  not infer enterprise, multi-tenant, hostile-user, or compliance requirements.
- Derive trust and data-integrity boundaries from actual reachability: untrusted
  input, auth/session/ownership, shared persisted data, destructive operations,
  payments, secrets, and sensitive data.
- Ask only when an unknown materially changes behavior, architecture, persisted
  data, interoperability, a real security boundary, or cost. Otherwise choose the
  simplest repository-native implementation.
- Add an abstraction, dependency, service, configuration surface, compatibility
  layer, or security mechanism only for a current requirement.
- Simplicity never removes real trust-boundary validation, data-loss prevention,
  accessibility, explicit security requirements, configured tests, or project rules.
- Stack-specific template standards apply only when the project uses that stack.

## Coding conventions

- Dart SDK `^3.14.0`. Package manager is Flutter pub. `pubspec.lock` is committed.
- UI uses the `material_ui` package and `MaterialApp`. Entry point: `lib/main.dart`.
- App code lives in `lib/`. Tests live in `test/` and mirror `lib/`. Platform runners stay in `android/`, `ios/`, `linux/`, `macos/`, `web/`, and `windows/`.
- Names: snake_case files, PascalCase types, lowerCamelCase members and constants.
- Prefer `StatelessWidget` and `StatefulWidget`. Do not add a state-management or storage package until a feature needs it.
- Analyzer: `flutter analyze`, using `package:flutter_lints/flutter.yaml`. Format with `dart format .`.
- Look: grey paper background, pale green for success, pale orange for danger, slightly cartoon shapes, and strict plain type. It should feel like an open notebook without drawing one. The Flutter theme is not built yet, and exact color values are not chosen.
- Local storage and input validation are not implemented yet. Choose them with the feature that needs them.

## Commands

- Dev: `flutter run`
- Analyze: `flutter analyze`
- Format: `dart format .`
- Test: `flutter test`
- Android build: `flutter build apk`
- iOS build: `flutter build ios`

Web, Linux, macOS, and Windows builds use `flutter build <target>`.

## Testing

`flutter test` is the test gate for logic-bearing changes. The suite is the
scaffold widget smoke test in `test/widget_test.dart`.

Test schedule math, streak outcome rules, parsers, and validators. Do not build
a widget-layout suite. There is no browser-test command and no combined Verify
command. An empty suite should fail, not pass.
