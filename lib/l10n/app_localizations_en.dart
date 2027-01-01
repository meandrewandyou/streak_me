// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get close => 'Close';

  @override
  String get back => 'Back';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get delete => 'Delete';

  @override
  String get stop => 'Stop';

  @override
  String get edit => 'Edit';

  @override
  String get details => 'Details';

  @override
  String get name => 'Name';

  @override
  String get schedule => 'Schedule';

  @override
  String get dates => 'Dates';

  @override
  String get greetingMorning => 'Good morning';

  @override
  String get greetingAfternoon => 'Good afternoon';

  @override
  String get greetingEvening => 'Good evening';

  @override
  String get greetingNight => 'Good night';

  @override
  String get lightTheme => 'Light theme';

  @override
  String get darkTheme => 'Dark theme';

  @override
  String get settings => 'Settings';

  @override
  String get tabStreaks => 'Streaks';

  @override
  String get tabActive => 'Active';

  @override
  String get tabHistory => 'History';

  @override
  String get loadingStreaks => 'Loading streaks';

  @override
  String get loadFailedTitle => 'Something went wrong';

  @override
  String get loadFailedMessage => 'The saved streaks could not be read.';

  @override
  String get settingsSaveFailed => 'Settings could not be saved.';

  @override
  String get settingsReadFailed => 'Settings could not be read.';

  @override
  String get streakSaveFailed => 'The streak could not be saved.';

  @override
  String get streakDeleteFailed => 'The streak could not be deleted.';

  @override
  String get noStreaksTitle => 'No streaks yet';

  @override
  String get noStreaksMessage => 'Tap + to set up your first one.';

  @override
  String get noActiveTitle => 'Nothing running';

  @override
  String get noActiveMessage =>
      'Start one from Streaks and check in here every day.';

  @override
  String get noHistoryTitle => 'Nothing finished yet';

  @override
  String get noHistoryMessage =>
      'Completed and stopped runs will be kept here.';

  @override
  String get openStreak => 'Open streak';

  @override
  String get sprint => 'Sprint';

  @override
  String get inProgress => 'In progress';

  @override
  String get start => 'Start';

  @override
  String startsOn(String date) {
    return 'Starts $date';
  }

  @override
  String dayNumber(int current) {
    return 'Day $current';
  }

  @override
  String dayNumberOf(int current, int total) {
    return 'Day $current of $total';
  }

  @override
  String weekNumber(int current) {
    return 'Week $current';
  }

  @override
  String weekNumberOf(int current, int total) {
    return 'Week $current of $total';
  }

  @override
  String get factType => 'Type';

  @override
  String get factStarted => 'Started';

  @override
  String get factGoal => 'Goal';

  @override
  String get factEnded => 'Ended';

  @override
  String get kindOpen => 'Open-ended';

  @override
  String get kindFinite => 'Fixed goal';

  @override
  String daysLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Days',
      one: 'Day',
    );
    return '$_temp0';
  }

  @override
  String dayCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '$count day',
    );
    return '$_temp0';
  }

  @override
  String daysShort(int count) {
    return '${count}d';
  }

  @override
  String get checkIns => 'Check-ins';

  @override
  String checkInCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count check-ins',
      one: '$count check-in',
    );
    return '$_temp0';
  }

  @override
  String goalLength(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days goal',
      one: '$count day goal',
    );
    return '$_temp0';
  }

  @override
  String get noCheckIns => 'No check-ins yet.';

  @override
  String valuePerDay(String value) {
    return '$value per day';
  }

  @override
  String seeYouOn(String weekday) {
    String _temp0 = intl.Intl.selectLogic(weekday, {
      'monday': 'Monday',
      'tuesday': 'Tuesday',
      'wednesday': 'Wednesday',
      'thursday': 'Thursday',
      'friday': 'Friday',
      'saturday': 'Saturday',
      'other': 'Sunday',
    });
    return 'See you on $_temp0';
  }

  @override
  String get doneForToday => 'Done for today';

  @override
  String doneForTodayCount(int count) {
    return 'Done for today ($count/$count)';
  }

  @override
  String get checkIn => 'Check in';

  @override
  String checkInProgress(int logged, int total) {
    return 'Check in ($logged/$total)';
  }

  @override
  String get outcomeCompleted => 'Completed';

  @override
  String get outcomeMissed => 'Missed';

  @override
  String get progressSoFar => 'Progress so far';

  @override
  String get progressAllTime => 'All-time progress';

  @override
  String get progressReveal => 'Reveal progress so far';

  @override
  String get photoProgress => 'Photo progress';

  @override
  String get photoProgressCurrent => 'Current streak';

  @override
  String get photoProgressAllTime => 'All time';

  @override
  String get firstAndLatestPhoto => 'First and latest photo';

  @override
  String firstAndLatestPhotoApart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '$count day',
    );
    return 'First and latest photo, $_temp0 apart';
  }

  @override
  String get howItStarted => 'How it\'s started';

  @override
  String get howItsGoing => 'How it\'s going';

  @override
  String get sameDay => 'Same day';

  @override
  String daysLater(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '$count day',
    );
    return '$_temp0 later';
  }

  @override
  String checkInPhoto(String date) {
    return 'Check-in photo, $date';
  }

  @override
  String get closePhoto => 'Close photo';

  @override
  String get checkInDone => 'Done';

  @override
  String chartTotal(String amount) {
    return 'Total $amount';
  }

  @override
  String get runsStat => 'Runs';

  @override
  String get bestStat => 'Best';

  @override
  String get winsStat => 'Wins';

  @override
  String get missesStat => 'Misses';

  @override
  String startedTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times',
      one: '$count time',
    );
    return 'Started $_temp0';
  }

  @override
  String longestRun(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '$count day',
    );
    return 'Longest run $_temp0';
  }

  @override
  String succeededTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times',
      one: '$count time',
    );
    return 'Succeeded $_temp0';
  }

  @override
  String missedTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times',
      one: '$count time',
    );
    return 'Missed $_temp0';
  }

  @override
  String ringCheckIns(int completed, int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$goal check-ins',
      one: '$goal check-in',
    );
    return '$completed of $_temp0';
  }

  @override
  String ringDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count successful days',
      one: '$count successful day',
    );
    return '$_temp0';
  }

  @override
  String ringWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count successful weeks',
      one: '$count successful week',
    );
    return '$_temp0';
  }

  @override
  String ringDaysOf(int completed, int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$goal days',
      one: '$goal day',
    );
    return '$completed of $_temp0';
  }

  @override
  String ringWeeksOf(int completed, int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$goal weeks',
      one: '$goal week',
    );
    return '$completed of $_temp0';
  }

  @override
  String get daily => 'Daily';

  @override
  String get weekly => 'Weekly';

  @override
  String get weeklyAnyDays => 'Weekly, any days';

  @override
  String timesADay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times a day',
      two: 'Twice a day',
      one: 'Once a day',
    );
    return '$_temp0';
  }

  @override
  String timesAWeek(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times a week',
      two: 'Twice a week',
      one: 'Once a week',
    );
    return '$_temp0';
  }

  @override
  String get deleteTitle => 'Delete this streak?';

  @override
  String deleteMessage(String name) {
    return '“$name” will be removed from Streaks. This can\'t be undone, but its finished runs stay in History.';
  }

  @override
  String get stopTitle => 'Stop this streak?';

  @override
  String get stopOpenMessage =>
      'The run ends today. Open-ended streaks can\'t fail, so this won\'t count against you. You can start it again from Streaks.';

  @override
  String stopFiniteMessage(String date) {
    return 'Your goal is $date. Stopping before then counts as missed. You can start it again from Streaks.';
  }

  @override
  String get newStreak => 'New streak';

  @override
  String get editStreak => 'Edit streak';

  @override
  String get startStreak => 'Start streak';

  @override
  String get saveChanges => 'Save changes';

  @override
  String get create => 'Create';

  @override
  String get next => 'Next';

  @override
  String stepOf(int step, int total, String title) {
    return 'Step $step of $total · $title';
  }

  @override
  String get nameHint => 'Read 20 pages';

  @override
  String get valueNameLabel => 'What do you count? (optional)';

  @override
  String get valueNameHint => 'push-ups, pages, minutes';

  @override
  String get valueNameHelp =>
      'A name, not a goal. At each check-in you enter how many, like 25 push-ups, and see them on a chart.';

  @override
  String get repeats => 'Repeats';

  @override
  String get anyDays => 'Any days';

  @override
  String get specificDays => 'Specific days';

  @override
  String get onTheseDays => 'On these days';

  @override
  String get timesPerDay => 'Times per day';

  @override
  String get timesPerWeek => 'Times per week';

  @override
  String timesOn(String weekday) {
    return 'Times on $weekday';
  }

  @override
  String decreaseCount(String label) {
    return 'Decrease $label';
  }

  @override
  String increaseCount(String label) {
    return 'Increase $label';
  }

  @override
  String get noBackingDown => 'No backing down!';

  @override
  String get startDate => 'Start date';

  @override
  String get endDate => 'End date';

  @override
  String get endDateOptional => 'End date (optional)';

  @override
  String get pickADay => 'Pick a day';

  @override
  String get chooseStartDate => 'Choose start date';

  @override
  String get chooseEndDate => 'Choose end date';

  @override
  String get clearEndDate => 'Clear end date';

  @override
  String get endDateHelp =>
      'Leave it empty for an open streak. Otherwise each start is a sprint.';

  @override
  String get sprintEndHelp => 'A sprint asks for an end each time you start.';

  @override
  String get reminderLabel => 'Reminder (optional)';

  @override
  String get noReminder => 'No reminder';

  @override
  String get reminderHelp =>
      'A daily nudge so a check-in doesn\'t slip by. Needs notification access.';

  @override
  String get clearReminder => 'Clear reminder';

  @override
  String get chooseReminder => 'Choose notification time';

  @override
  String get tracks => 'Tracks';

  @override
  String get scheduleLocked =>
      'The schedule can\'t change while a run is active.';

  @override
  String get errorEndBeforeStart =>
      'The end date can\'t be before the start date.';

  @override
  String get errorNoEndDate => 'Choose an end date.';

  @override
  String get errorNoStartDate => 'Choose a start date.';

  @override
  String get errorEmptyName => 'Enter a name.';

  @override
  String errorAtLeast(int count) {
    return 'Enter at least $count.';
  }

  @override
  String get errorNoWeekdays => 'Select at least one day.';

  @override
  String get errorShapeChanged => 'Keep the same schedule.';

  @override
  String get errorBelowBaseline => 'Enter at least the starting number.';

  @override
  String get errorFewerWeekdays =>
      'Select at least the starting number of days.';

  @override
  String get errorValueNameIsNumber =>
      'Name what you count, like push-ups. You enter the amount at each check-in.';

  @override
  String get errorNotANumber => 'Enter a number.';

  @override
  String runStartsOn(String date) {
    return 'This run starts on $date.';
  }

  @override
  String get photoOptional => 'Photo (optional)';

  @override
  String get selectedPhoto => 'Selected check-in photo';

  @override
  String get camera => 'Camera';

  @override
  String get gallery => 'Gallery';

  @override
  String get cameraDenied => 'Allow camera access to add a photo.';

  @override
  String get photoFailed => 'The photo could not be added.';

  @override
  String get checkInSaveFailed => 'The check-in could not be saved.';

  @override
  String get welcomeTitle => 'Welcome to Streakme';

  @override
  String get welcomeQuestions =>
      'Two quick questions, so reminders arrive at the right time.';

  @override
  String get bedtime => 'Usual bedtime';

  @override
  String get bedtimeHelp =>
      'When you usually go to bed, from the earliest to the latest. If a streak still needs today\'s check-in, a reminder comes 10 minutes before each time.';

  @override
  String get earliest => 'Earliest';

  @override
  String get latest => 'Latest';

  @override
  String get earliestBedtime => 'Earliest bedtime';

  @override
  String get latestBedtime => 'Latest bedtime';

  @override
  String get bedtimeOrderError =>
      'The latest time must come after the earliest, on the same day.';

  @override
  String get weekStartsOn => 'Week starts on';

  @override
  String get weekStartsOnHelp => 'Used to count weekly streaks.';

  @override
  String get language => 'Language';

  @override
  String get languageHelp => 'For the app, its widgets and reminders.';

  @override
  String get languageSystem => 'System';

  @override
  String get notifications => 'Notifications';

  @override
  String get notificationsHelp =>
      'Reminders and quick check-in questions. Turning them on also asks to allow alarms.';

  @override
  String get notificationsReadFailed => 'Notifications could not be read.';

  @override
  String get notificationsOpenFailed =>
      'Notification settings could not be opened.';

  @override
  String get showWelcome => 'Show welcome screen';

  @override
  String get hi => 'Hi!';

  @override
  String get welcomeOffline =>
      'Streakme is a free app that works completely offline, with no account needed.';

  @override
  String get welcomeTrack =>
      'Keep track of whatever is on your mind, from habits to small daily promises, and watch your progress grow day by day.';

  @override
  String get letsStart => 'Let\'s start';

  @override
  String get reminderChannel => 'Reminders';

  @override
  String get reminderChannelHelp => 'Check-in questions and bedtime reminders';

  @override
  String get sleepReminderTitle => 'Still open';

  @override
  String reminderQuestion(String name) {
    return 'Your $name streak awaits a check-in. Proceed now?';
  }

  @override
  String get reminderYes => 'Yes';

  @override
  String get reminderNotYet => 'Not yet';

  @override
  String get unnamedStreak => 'Streak';
}
