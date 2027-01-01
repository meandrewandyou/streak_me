import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:streak_me/l10n/app_localizations.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/ui/calendar_text.dart';
import 'package:streak_me/ui/streak_copy.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final ru = lookupAppLocalizations(const Locale('ru'));

  setUpAll(initializeDateFormatting);

  test('Russian has every English text', () {
    Set<String> keys(String language) {
      final file = File('lib/l10n/app_$language.arb');
      final texts = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      return {...texts.keys.where((key) => !key.startsWith('@'))};
    }

    expect(keys('ru'), keys('en'));
  });

  test('a count picks its word form', () {
    expect([1, 2].map(en.dayCount), ['1 day', '2 days']);
    expect([1, 3, 5, 11, 21, 22].map(ru.dayCount), [
      '1 день',
      '3 дня',
      '5 дней',
      '11 дней',
      '21 день',
      '22 дня',
    ]);
  });

  test('a schedule reads naturally in both languages', () {
    String both(Schedule schedule) =>
        '${describeSchedule(en, schedule)} / ${describeSchedule(ru, schedule)}';

    expect(both(const DailySchedule(1)), 'Once a day / 1 раз в день');
    expect(both(const DailySchedule(2)), 'Twice a day / 2 раза в день');
    expect(
      both(const WeeklyAnyDaysSchedule(5)),
      '5 times a week / 5 раз в неделю',
    );
    expect(
      both(
        WeeklySpecificDaysSchedule(const [
          WeekdayCount(weekday: Weekday.monday, requiredCount: 1),
          WeekdayCount(weekday: Weekday.sunday, requiredCount: 2),
        ]),
      ),
      'Mon, Sun ×2 / пн, вс ×2',
    );
  });

  test('dates follow the language', () {
    final day = DateTime.utc(2026, 3, 4);
    expect(formatDate(en, day), 'Mar 4, 2026');
    expect(formatLongDay(en, day), 'Wed, Mar 4, 2026');
    expect(formatToday(en, day), 'Wednesday, March 4');
    expect(shortDay(en, day), 'Mar 4');
    expect(formatToday(ru, day), 'среда, 4 марта');
    expect(ru.seeYouOn(Weekday.tuesday.name), 'До встречи во вторник');
  });
}
