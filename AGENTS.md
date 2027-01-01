# AGENTS.md

Instructions for AI coding agents working in this project.

Do not add AI attribution to commits or pull requests, including AI
`Co-Authored-By` trailers or generated-by signatures. Preserve genuine human
attribution.

## What this is

streak_me is a Flutter app for Android. Streakme is a local-first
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
- App code lives in `lib/`. Tests live in `test/` and mirror `lib/`. The only platform runner is `android/`.
- Names: snake_case files, PascalCase types, lowerCamelCase members and constants.
- Prefer `StatelessWidget` and `StatefulWidget`. Do not add a state-management or storage package until a feature needs it.
- Analyzer: `flutter analyze`, using `package:flutter_lints/flutter.yaml`. Format with `dart format .`.
- User-facing text lives in `lib/l10n/app_en.arb` and `app_ru.arb`, read through `context.l10n`. Add every new text to both, then run `flutter gen-l10n`. The home-screen widgets use `values/strings.xml` and `values-ru/strings.xml`.
- Look: frosted glass cards over a soft colored backdrop, in light and dark themes. Green accent for success, coral for danger, rounded shapes, and Plus Jakarta Sans type. Colors live in `StreakPalette` and shared glass widgets in `lib/theme.dart`.
- Local storage and input validation are not implemented yet. Choose them with the feature that needs them.

## Commands

- Dev: `flutter run`
- Analyze: `flutter analyze`
- Format: `dart format .`
- Test: `flutter test`
- Android build: `flutter build apk`

## Testing

`flutter test` is the test gate for logic-bearing changes. The suite is the
scaffold widget smoke test in `test/widget_test.dart`.

Test schedule math, streak outcome rules, parsers, and validators. Do not build
a widget-layout suite. There is no browser-test command and no combined Verify
command. An empty suite should fail, not pass.
