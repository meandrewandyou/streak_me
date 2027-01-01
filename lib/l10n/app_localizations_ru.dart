// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get close => 'Закрыть';

  @override
  String get back => 'Назад';

  @override
  String get cancel => 'Отмена';

  @override
  String get save => 'Сохранить';

  @override
  String get delete => 'Удалить';

  @override
  String get stop => 'Остановить';

  @override
  String get edit => 'Изменить';

  @override
  String get details => 'Подробнее';

  @override
  String get name => 'Название';

  @override
  String get schedule => 'Расписание';

  @override
  String get dates => 'Даты';

  @override
  String get greetingMorning => 'Доброе утро';

  @override
  String get greetingAfternoon => 'Добрый день';

  @override
  String get greetingEvening => 'Добрый вечер';

  @override
  String get greetingNight => 'Доброй ночи';

  @override
  String get lightTheme => 'Светлая тема';

  @override
  String get darkTheme => 'Тёмная тема';

  @override
  String get settings => 'Настройки';

  @override
  String get tabStreaks => 'Серии';

  @override
  String get tabActive => 'Активные';

  @override
  String get tabHistory => 'История';

  @override
  String get loadingStreaks => 'Загружаем серии';

  @override
  String get loadFailedTitle => 'Что-то пошло не так';

  @override
  String get loadFailedMessage => 'Не удалось прочитать сохранённые серии.';

  @override
  String get settingsSaveFailed => 'Не удалось сохранить настройки.';

  @override
  String get settingsReadFailed => 'Не удалось прочитать настройки.';

  @override
  String get streakSaveFailed => 'Не удалось сохранить серию.';

  @override
  String get streakDeleteFailed => 'Не удалось удалить серию.';

  @override
  String get noStreaksTitle => 'Серий пока нет';

  @override
  String get noStreaksMessage => 'Нажмите +, чтобы создать первую.';

  @override
  String get noActiveTitle => 'Нет активных серий';

  @override
  String get noActiveMessage =>
      'Запустите серию на вкладке «Серии» и отмечайтесь здесь каждый день.';

  @override
  String get noHistoryTitle => 'Пока ничего не завершено';

  @override
  String get noHistoryMessage =>
      'Здесь будут завершённые и остановленные серии.';

  @override
  String get openStreak => 'Бессрочная';

  @override
  String get sprint => 'Спринт';

  @override
  String get inProgress => 'В процессе';

  @override
  String get start => 'Начать';

  @override
  String startsOn(String date) {
    return 'Начнётся $date';
  }

  @override
  String dayNumber(int current) {
    return 'День $current';
  }

  @override
  String dayNumberOf(int current, int total) {
    return 'День $current из $total';
  }

  @override
  String weekNumber(int current) {
    return 'Неделя $current';
  }

  @override
  String weekNumberOf(int current, int total) {
    return 'Неделя $current из $total';
  }

  @override
  String get factType => 'Тип';

  @override
  String get factStarted => 'Начало';

  @override
  String get factGoal => 'Цель';

  @override
  String get factEnded => 'Конец';

  @override
  String get kindOpen => 'Бессрочная';

  @override
  String get kindFinite => 'До даты';

  @override
  String daysLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Дня',
      many: 'Дней',
      few: 'Дня',
      one: 'День',
    );
    return '$_temp0';
  }

  @override
  String dayCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дня',
      many: '$count дней',
      few: '$count дня',
      one: '$count день',
    );
    return '$_temp0';
  }

  @override
  String daysShort(int count) {
    return '$count д';
  }

  @override
  String get checkIns => 'Отметки';

  @override
  String checkInCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count отметки',
      many: '$count отметок',
      few: '$count отметки',
      one: '$count отметка',
    );
    return '$_temp0';
  }

  @override
  String goalLength(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Цель: $count дня',
      many: 'Цель: $count дней',
      few: 'Цель: $count дня',
      one: 'Цель: $count день',
    );
    return '$_temp0';
  }

  @override
  String get noCheckIns => 'Отметок пока нет.';

  @override
  String valuePerDay(String value) {
    return '$value: по дням';
  }

  @override
  String seeYouOn(String weekday) {
    String _temp0 = intl.Intl.selectLogic(weekday, {
      'monday': 'в понедельник',
      'tuesday': 'во вторник',
      'wednesday': 'в среду',
      'thursday': 'в четверг',
      'friday': 'в пятницу',
      'saturday': 'в субботу',
      'other': 'в воскресенье',
    });
    return 'До встречи $_temp0';
  }

  @override
  String get doneForToday => 'На сегодня всё';

  @override
  String doneForTodayCount(int count) {
    return 'На сегодня всё ($count/$count)';
  }

  @override
  String get checkIn => 'Отметиться';

  @override
  String checkInProgress(int logged, int total) {
    return 'Отметиться ($logged/$total)';
  }

  @override
  String get outcomeCompleted => 'Завершена';

  @override
  String get outcomeMissed => 'Сорвана';

  @override
  String get progressSoFar => 'Текущий прогресс';

  @override
  String get progressAllTime => 'Прогресс за всё время';

  @override
  String get progressReveal => 'Показать текущий прогресс';

  @override
  String get photoProgress => 'Прогресс в фото';

  @override
  String get photoProgressCurrent => 'Текущая серия';

  @override
  String get photoProgressAllTime => 'За всё время';

  @override
  String get firstAndLatestPhoto => 'Первое и последнее фото';

  @override
  String firstAndLatestPhotoApart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дня',
      many: '$count дней',
      few: '$count дня',
      one: '$count день',
    );
    return 'Первое и последнее фото, между ними $_temp0';
  }

  @override
  String get howItStarted => 'Как было';

  @override
  String get howItsGoing => 'Как сейчас';

  @override
  String get sameDay => 'В тот же день';

  @override
  String daysLater(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Через $count дня',
      many: 'Через $count дней',
      few: 'Через $count дня',
      one: 'Через $count день',
    );
    return '$_temp0';
  }

  @override
  String checkInPhoto(String date) {
    return 'Фото отметки, $date';
  }

  @override
  String get closePhoto => 'Закрыть фото';

  @override
  String get checkInDone => 'Готово';

  @override
  String chartTotal(String amount) {
    return 'Всего $amount';
  }

  @override
  String get runsStat => 'Запуски';

  @override
  String get bestStat => 'Рекорд';

  @override
  String get winsStat => 'Победы';

  @override
  String get missesStat => 'Срывы';

  @override
  String startedTimes(int count) {
    return 'Запусков: $count';
  }

  @override
  String longestRun(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дня',
      many: '$count дней',
      few: '$count дня',
      one: '$count день',
    );
    return 'Самая длинная серия: $_temp0';
  }

  @override
  String succeededTimes(int count) {
    return 'Побед: $count';
  }

  @override
  String missedTimes(int count) {
    return 'Срывов: $count';
  }

  @override
  String ringCheckIns(int completed, int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$goal отметок',
      one: '$goal отметки',
    );
    return '$completed из $_temp0';
  }

  @override
  String ringDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count успешного дня',
      many: '$count успешных дней',
      few: '$count успешных дня',
      one: '$count успешный день',
    );
    return '$_temp0';
  }

  @override
  String ringWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count успешной недели',
      many: '$count успешных недель',
      few: '$count успешные недели',
      one: '$count успешная неделя',
    );
    return '$_temp0';
  }

  @override
  String ringDaysOf(int completed, int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$goal дней',
      one: '$goal дня',
    );
    return '$completed из $_temp0';
  }

  @override
  String ringWeeksOf(int completed, int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$goal недель',
      one: '$goal недели',
    );
    return '$completed из $_temp0';
  }

  @override
  String get daily => 'Ежедневно';

  @override
  String get weekly => 'Еженедельно';

  @override
  String get weeklyAnyDays => 'Еженедельно, в любые дни';

  @override
  String timesADay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count раза в день',
      many: '$count раз в день',
      few: '$count раза в день',
      one: '$count раз в день',
    );
    return '$_temp0';
  }

  @override
  String timesAWeek(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count раза в неделю',
      many: '$count раз в неделю',
      few: '$count раза в неделю',
      one: '$count раз в неделю',
    );
    return '$_temp0';
  }

  @override
  String get deleteTitle => 'Удалить серию?';

  @override
  String deleteMessage(String name) {
    return '«$name» исчезнет со вкладки «Серии». Отменить это нельзя, но завершённые запуски останутся в истории.';
  }

  @override
  String get stopTitle => 'Остановить серию?';

  @override
  String get stopOpenMessage =>
      'Серия закончится сегодня. Бессрочную серию нельзя сорвать, так что это не поражение. Её можно снова начать на вкладке «Серии».';

  @override
  String stopFiniteMessage(String date) {
    return 'Если остановиться раньше цели ($date), серия будет сорвана. Её можно снова начать на вкладке «Серии».';
  }

  @override
  String get newStreak => 'Новая серия';

  @override
  String get editStreak => 'Изменить серию';

  @override
  String get startStreak => 'Начать серию';

  @override
  String get saveChanges => 'Сохранить изменения';

  @override
  String get create => 'Создать';

  @override
  String get next => 'Далее';

  @override
  String stepOf(int step, int total, String title) {
    return 'Шаг $step из $total · $title';
  }

  @override
  String get nameHint => 'Читать 20 страниц';

  @override
  String get valueNameLabel => 'Что считаем? (необязательно)';

  @override
  String get valueNameHint => 'отжимания, страницы, минуты';

  @override
  String get valueNameHelp =>
      'Название, а не цель. При каждой отметке вы вводите количество, например 25 отжиманий, и видите его на графике.';

  @override
  String get repeats => 'Повтор';

  @override
  String get anyDays => 'Любые дни';

  @override
  String get specificDays => 'По дням';

  @override
  String get onTheseDays => 'В эти дни';

  @override
  String get timesPerDay => 'Раз в день';

  @override
  String get timesPerWeek => 'Раз в неделю';

  @override
  String timesOn(String weekday) {
    return 'Сколько раз: $weekday';
  }

  @override
  String decreaseCount(String label) {
    return 'Уменьшить: $label';
  }

  @override
  String increaseCount(String label) {
    return 'Увеличить: $label';
  }

  @override
  String get noBackingDown => 'Назад пути нет!';

  @override
  String get startDate => 'Дата начала';

  @override
  String get endDate => 'Дата окончания';

  @override
  String get endDateOptional => 'Дата окончания (необяз.)';

  @override
  String get pickADay => 'Выберите день';

  @override
  String get chooseStartDate => 'Выбрать дату начала';

  @override
  String get chooseEndDate => 'Выбрать дату окончания';

  @override
  String get clearEndDate => 'Убрать дату окончания';

  @override
  String get endDateHelp =>
      'Оставьте пустым для бессрочной серии. Иначе каждый запуск будет спринтом.';

  @override
  String get sprintEndHelp =>
      'Для спринта нужна дата окончания при каждом запуске.';

  @override
  String get reminderLabel => 'Напоминание (необяз.)';

  @override
  String get noReminder => 'Без напоминания';

  @override
  String get reminderHelp =>
      'Поможет не забыть об отметке. Нужен доступ к уведомлениям.';

  @override
  String get clearReminder => 'Убрать напоминание';

  @override
  String get chooseReminder => 'Выбрать время уведомления';

  @override
  String get tracks => 'Считаем';

  @override
  String get scheduleLocked => 'Расписание нельзя менять, пока серия активна.';

  @override
  String get errorEndBeforeStart =>
      'Дата окончания не может быть раньше даты начала.';

  @override
  String get errorNoEndDate => 'Выберите дату окончания.';

  @override
  String get errorNoStartDate => 'Выберите дату начала.';

  @override
  String get errorEmptyName => 'Введите название.';

  @override
  String errorAtLeast(int count) {
    return 'Введите не меньше $count.';
  }

  @override
  String get errorNoWeekdays => 'Выберите хотя бы один день.';

  @override
  String get errorShapeChanged => 'Не меняйте тип расписания.';

  @override
  String get errorBelowBaseline => 'Введите не меньше начального числа.';

  @override
  String get errorFewerWeekdays => 'Выберите не меньше дней, чем было вначале.';

  @override
  String get errorValueNameIsNumber =>
      'Укажите, что вы считаете, например отжимания. Количество вводится при каждой отметке.';

  @override
  String get errorNotANumber => 'Введите число.';

  @override
  String runStartsOn(String date) {
    return 'Начало серии: $date';
  }

  @override
  String get photoOptional => 'Фото (необязательно)';

  @override
  String get selectedPhoto => 'Выбранное фото отметки';

  @override
  String get camera => 'Камера';

  @override
  String get gallery => 'Галерея';

  @override
  String get cameraDenied => 'Разрешите доступ к камере, чтобы добавить фото.';

  @override
  String get photoFailed => 'Не удалось добавить фото.';

  @override
  String get checkInSaveFailed => 'Не удалось сохранить отметку.';

  @override
  String get welcomeTitle => 'Добро пожаловать в Streakme';

  @override
  String get welcomeQuestions =>
      'Два коротких вопроса, чтобы напоминания приходили вовремя.';

  @override
  String get bedtime => 'Когда вы ложитесь спать';

  @override
  String get bedtimeHelp =>
      'Обычное время отхода ко сну, от самого раннего до самого позднего. Если сегодня ещё нужна отметка, напоминание придёт за 10 минут до каждого времени.';

  @override
  String get earliest => 'Самое раннее';

  @override
  String get latest => 'Самое позднее';

  @override
  String get earliestBedtime => 'Самое раннее время сна';

  @override
  String get latestBedtime => 'Самое позднее время сна';

  @override
  String get bedtimeOrderError =>
      'Позднее время должно быть после раннего, в тот же день.';

  @override
  String get weekStartsOn => 'Начало недели';

  @override
  String get weekStartsOnHelp => 'Нужно для подсчёта недельных серий.';

  @override
  String get language => 'Язык';

  @override
  String get languageHelp => 'Для приложения, виджетов и напоминаний.';

  @override
  String get languageSystem => 'Авто';

  @override
  String get notifications => 'Уведомления';

  @override
  String get notificationsHelp =>
      'Напоминания и быстрые вопросы об отметках. При включении также нужно разрешить будильники.';

  @override
  String get notificationsReadFailed => 'Не удалось проверить уведомления.';

  @override
  String get notificationsOpenFailed =>
      'Не удалось открыть настройки уведомлений.';

  @override
  String get showWelcome => 'Показать приветствие';

  @override
  String get hi => 'Привет!';

  @override
  String get welcomeOffline =>
      'Streakme — бесплатное приложение, которое работает полностью офлайн и без регистрации.';

  @override
  String get welcomeTrack =>
      'Следите за чем угодно, от привычек до маленьких ежедневных обещаний, и смотрите, как прогресс растёт день за днём.';

  @override
  String get letsStart => 'Начнём';

  @override
  String get reminderChannel => 'Напоминания';

  @override
  String get reminderChannelHelp =>
      'Вопросы об отметках и напоминания перед сном';

  @override
  String get sleepReminderTitle => 'Ещё не отмечено';

  @override
  String reminderQuestion(String name) {
    return 'Серия «$name» ждёт отметки. Перейти сейчас?';
  }

  @override
  String get reminderYes => 'Да';

  @override
  String get reminderNotYet => 'Ещё нет';

  @override
  String get unnamedStreak => 'Серия';
}
