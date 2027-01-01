import 'package:material_ui/material_ui.dart';
import 'package:streak_me/l10n/app_localizations.dart';
import 'package:streak_me/streak/settings.dart';

export 'package:streak_me/l10n/app_localizations.dart';

extension LocalizedContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// The app's locale for [language], or null to follow the device.
Locale? localeFor(AppLanguage? language) =>
    language == null ? null : Locale(language.name);

/// The texts for [language] outside the widget tree, as in a notification.
AppLocalizations localizationsFor(AppLanguage? language) =>
    lookupAppLocalizations(
      localeFor(language) ??
          basicLocaleListResolution(
            WidgetsBinding.instance.platformDispatcher.locales,
            AppLocalizations.supportedLocales,
          ),
    );
