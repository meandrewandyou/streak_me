import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ru'),
  ];

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @details.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @schedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get schedule;

  /// No description provided for @dates.
  ///
  /// In en, this message translates to:
  /// **'Dates'**
  String get dates;

  /// No description provided for @greetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get greetingMorning;

  /// No description provided for @greetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get greetingAfternoon;

  /// No description provided for @greetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get greetingEvening;

  /// No description provided for @greetingNight.
  ///
  /// In en, this message translates to:
  /// **'Good night'**
  String get greetingNight;

  /// No description provided for @lightTheme.
  ///
  /// In en, this message translates to:
  /// **'Light theme'**
  String get lightTheme;

  /// No description provided for @darkTheme.
  ///
  /// In en, this message translates to:
  /// **'Dark theme'**
  String get darkTheme;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @tabStreaks.
  ///
  /// In en, this message translates to:
  /// **'Streaks'**
  String get tabStreaks;

  /// No description provided for @tabActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get tabActive;

  /// No description provided for @tabHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get tabHistory;

  /// No description provided for @loadingStreaks.
  ///
  /// In en, this message translates to:
  /// **'Loading streaks'**
  String get loadingStreaks;

  /// No description provided for @loadFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get loadFailedTitle;

  /// No description provided for @loadFailedMessage.
  ///
  /// In en, this message translates to:
  /// **'The saved streaks could not be read.'**
  String get loadFailedMessage;

  /// No description provided for @settingsSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Settings could not be saved.'**
  String get settingsSaveFailed;

  /// No description provided for @settingsReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Settings could not be read.'**
  String get settingsReadFailed;

  /// No description provided for @streakSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'The streak could not be saved.'**
  String get streakSaveFailed;

  /// No description provided for @streakDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'The streak could not be deleted.'**
  String get streakDeleteFailed;

  /// No description provided for @noStreaksTitle.
  ///
  /// In en, this message translates to:
  /// **'No streaks yet'**
  String get noStreaksTitle;

  /// No description provided for @noStreaksMessage.
  ///
  /// In en, this message translates to:
  /// **'Tap + to set up your first one.'**
  String get noStreaksMessage;

  /// No description provided for @noActiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing running'**
  String get noActiveTitle;

  /// No description provided for @noActiveMessage.
  ///
  /// In en, this message translates to:
  /// **'Start one from Streaks and check in here every day.'**
  String get noActiveMessage;

  /// No description provided for @noHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing finished yet'**
  String get noHistoryTitle;

  /// No description provided for @noHistoryMessage.
  ///
  /// In en, this message translates to:
  /// **'Completed and stopped runs will be kept here.'**
  String get noHistoryMessage;

  /// No description provided for @openStreak.
  ///
  /// In en, this message translates to:
  /// **'Open streak'**
  String get openStreak;

  /// No description provided for @sprint.
  ///
  /// In en, this message translates to:
  /// **'Sprint'**
  String get sprint;

  /// No description provided for @inProgress.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get inProgress;

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// No description provided for @startsOn.
  ///
  /// In en, this message translates to:
  /// **'Starts {date}'**
  String startsOn(String date);

  /// No description provided for @dayNumber.
  ///
  /// In en, this message translates to:
  /// **'Day {current}'**
  String dayNumber(int current);

  /// No description provided for @dayNumberOf.
  ///
  /// In en, this message translates to:
  /// **'Day {current} of {total}'**
  String dayNumberOf(int current, int total);

  /// No description provided for @weekNumber.
  ///
  /// In en, this message translates to:
  /// **'Week {current}'**
  String weekNumber(int current);

  /// No description provided for @weekNumberOf.
  ///
  /// In en, this message translates to:
  /// **'Week {current} of {total}'**
  String weekNumberOf(int current, int total);

  /// No description provided for @factType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get factType;

  /// No description provided for @factStarted.
  ///
  /// In en, this message translates to:
  /// **'Started'**
  String get factStarted;

  /// No description provided for @factGoal.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get factGoal;

  /// No description provided for @factEnded.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get factEnded;

  /// No description provided for @kindOpen.
  ///
  /// In en, this message translates to:
  /// **'Open-ended'**
  String get kindOpen;

  /// No description provided for @kindFinite.
  ///
  /// In en, this message translates to:
  /// **'Fixed goal'**
  String get kindFinite;

  /// No description provided for @daysLabel.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Day} other{Days}}'**
  String daysLabel(int count);

  /// No description provided for @dayCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} day} other{{count} days}}'**
  String dayCount(int count);

  /// No description provided for @daysShort.
  ///
  /// In en, this message translates to:
  /// **'{count}d'**
  String daysShort(int count);

  /// No description provided for @checkIns.
  ///
  /// In en, this message translates to:
  /// **'Check-ins'**
  String get checkIns;

  /// No description provided for @checkInCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} check-in} other{{count} check-ins}}'**
  String checkInCount(int count);

  /// No description provided for @goalLength.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} day goal} other{{count} days goal}}'**
  String goalLength(int count);

  /// No description provided for @noCheckIns.
  ///
  /// In en, this message translates to:
  /// **'No check-ins yet.'**
  String get noCheckIns;

  /// No description provided for @valuePerDay.
  ///
  /// In en, this message translates to:
  /// **'{value} per day'**
  String valuePerDay(String value);

  /// No description provided for @seeYouOn.
  ///
  /// In en, this message translates to:
  /// **'See you on {weekday, select, monday{Monday} tuesday{Tuesday} wednesday{Wednesday} thursday{Thursday} friday{Friday} saturday{Saturday} other{Sunday}}'**
  String seeYouOn(String weekday);

  /// No description provided for @doneForToday.
  ///
  /// In en, this message translates to:
  /// **'Done for today'**
  String get doneForToday;

  /// No description provided for @doneForTodayCount.
  ///
  /// In en, this message translates to:
  /// **'Done for today ({count}/{count})'**
  String doneForTodayCount(int count);

  /// No description provided for @checkIn.
  ///
  /// In en, this message translates to:
  /// **'Check in'**
  String get checkIn;

  /// No description provided for @checkInProgress.
  ///
  /// In en, this message translates to:
  /// **'Check in ({logged}/{total})'**
  String checkInProgress(int logged, int total);

  /// No description provided for @outcomeCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get outcomeCompleted;

  /// No description provided for @outcomeMissed.
  ///
  /// In en, this message translates to:
  /// **'Missed'**
  String get outcomeMissed;

  /// No description provided for @progressSoFar.
  ///
  /// In en, this message translates to:
  /// **'Progress so far'**
  String get progressSoFar;

  /// No description provided for @progressAllTime.
  ///
  /// In en, this message translates to:
  /// **'All-time progress'**
  String get progressAllTime;

  /// No description provided for @progressReveal.
  ///
  /// In en, this message translates to:
  /// **'Reveal progress so far'**
  String get progressReveal;

  /// No description provided for @photoProgress.
  ///
  /// In en, this message translates to:
  /// **'Photo progress'**
  String get photoProgress;

  /// No description provided for @photoProgressCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current streak'**
  String get photoProgressCurrent;

  /// No description provided for @photoProgressAllTime.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get photoProgressAllTime;

  /// No description provided for @firstAndLatestPhoto.
  ///
  /// In en, this message translates to:
  /// **'First and latest photo'**
  String get firstAndLatestPhoto;

  /// No description provided for @firstAndLatestPhotoApart.
  ///
  /// In en, this message translates to:
  /// **'First and latest photo, {count, plural, one{{count} day} other{{count} days}} apart'**
  String firstAndLatestPhotoApart(int count);

  /// No description provided for @howItStarted.
  ///
  /// In en, this message translates to:
  /// **'How it\'s started'**
  String get howItStarted;

  /// No description provided for @howItsGoing.
  ///
  /// In en, this message translates to:
  /// **'How it\'s going'**
  String get howItsGoing;

  /// No description provided for @sameDay.
  ///
  /// In en, this message translates to:
  /// **'Same day'**
  String get sameDay;

  /// No description provided for @daysLater.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} day} other{{count} days}} later'**
  String daysLater(int count);

  /// No description provided for @checkInPhoto.
  ///
  /// In en, this message translates to:
  /// **'Check-in photo, {date}'**
  String checkInPhoto(String date);

  /// No description provided for @closePhoto.
  ///
  /// In en, this message translates to:
  /// **'Close photo'**
  String get closePhoto;

  /// No description provided for @checkInDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get checkInDone;

  /// No description provided for @chartTotal.
  ///
  /// In en, this message translates to:
  /// **'Total {amount}'**
  String chartTotal(String amount);

  /// No description provided for @runsStat.
  ///
  /// In en, this message translates to:
  /// **'Runs'**
  String get runsStat;

  /// No description provided for @bestStat.
  ///
  /// In en, this message translates to:
  /// **'Best'**
  String get bestStat;

  /// No description provided for @winsStat.
  ///
  /// In en, this message translates to:
  /// **'Wins'**
  String get winsStat;

  /// No description provided for @missesStat.
  ///
  /// In en, this message translates to:
  /// **'Misses'**
  String get missesStat;

  /// No description provided for @startedTimes.
  ///
  /// In en, this message translates to:
  /// **'Started {count, plural, one{{count} time} other{{count} times}}'**
  String startedTimes(int count);

  /// No description provided for @longestRun.
  ///
  /// In en, this message translates to:
  /// **'Longest run {count, plural, one{{count} day} other{{count} days}}'**
  String longestRun(int count);

  /// No description provided for @succeededTimes.
  ///
  /// In en, this message translates to:
  /// **'Succeeded {count, plural, one{{count} time} other{{count} times}}'**
  String succeededTimes(int count);

  /// No description provided for @missedTimes.
  ///
  /// In en, this message translates to:
  /// **'Missed {count, plural, one{{count} time} other{{count} times}}'**
  String missedTimes(int count);

  /// No description provided for @ringCheckIns.
  ///
  /// In en, this message translates to:
  /// **'{completed} of {goal, plural, one{{goal} check-in} other{{goal} check-ins}}'**
  String ringCheckIns(int completed, int goal);

  /// No description provided for @ringDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} successful day} other{{count} successful days}}'**
  String ringDays(int count);

  /// No description provided for @ringWeeks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} successful week} other{{count} successful weeks}}'**
  String ringWeeks(int count);

  /// No description provided for @ringDaysOf.
  ///
  /// In en, this message translates to:
  /// **'{completed} of {goal, plural, one{{goal} day} other{{goal} days}}'**
  String ringDaysOf(int completed, int goal);

  /// No description provided for @ringWeeksOf.
  ///
  /// In en, this message translates to:
  /// **'{completed} of {goal, plural, one{{goal} week} other{{goal} weeks}}'**
  String ringWeeksOf(int completed, int goal);

  /// No description provided for @daily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get daily;

  /// No description provided for @weekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get weekly;

  /// No description provided for @weeklyAnyDays.
  ///
  /// In en, this message translates to:
  /// **'Weekly, any days'**
  String get weeklyAnyDays;

  /// No description provided for @timesADay.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Once a day} =2{Twice a day} other{{count} times a day}}'**
  String timesADay(int count);

  /// No description provided for @timesAWeek.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Once a week} =2{Twice a week} other{{count} times a week}}'**
  String timesAWeek(int count);

  /// No description provided for @deleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this streak?'**
  String get deleteTitle;

  /// No description provided for @deleteMessage.
  ///
  /// In en, this message translates to:
  /// **'“{name}” will be removed from Streaks. This can\'t be undone, but its finished runs stay in History.'**
  String deleteMessage(String name);

  /// No description provided for @stopTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop this streak?'**
  String get stopTitle;

  /// No description provided for @stopOpenMessage.
  ///
  /// In en, this message translates to:
  /// **'The run ends today. Open-ended streaks can\'t fail, so this won\'t count against you. You can start it again from Streaks.'**
  String get stopOpenMessage;

  /// No description provided for @stopFiniteMessage.
  ///
  /// In en, this message translates to:
  /// **'Your goal is {date}. Stopping before then counts as missed. You can start it again from Streaks.'**
  String stopFiniteMessage(String date);

  /// No description provided for @newStreak.
  ///
  /// In en, this message translates to:
  /// **'New streak'**
  String get newStreak;

  /// No description provided for @editStreak.
  ///
  /// In en, this message translates to:
  /// **'Edit streak'**
  String get editStreak;

  /// No description provided for @startStreak.
  ///
  /// In en, this message translates to:
  /// **'Start streak'**
  String get startStreak;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get saveChanges;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @stepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {total} · {title}'**
  String stepOf(int step, int total, String title);

  /// No description provided for @nameHint.
  ///
  /// In en, this message translates to:
  /// **'Read 20 pages'**
  String get nameHint;

  /// No description provided for @valueNameLabel.
  ///
  /// In en, this message translates to:
  /// **'What do you count? (optional)'**
  String get valueNameLabel;

  /// No description provided for @valueNameHint.
  ///
  /// In en, this message translates to:
  /// **'push-ups, pages, minutes'**
  String get valueNameHint;

  /// No description provided for @valueNameHelp.
  ///
  /// In en, this message translates to:
  /// **'A name, not a goal. At each check-in you enter how many, like 25 push-ups, and see them on a chart.'**
  String get valueNameHelp;

  /// No description provided for @repeats.
  ///
  /// In en, this message translates to:
  /// **'Repeats'**
  String get repeats;

  /// No description provided for @anyDays.
  ///
  /// In en, this message translates to:
  /// **'Any days'**
  String get anyDays;

  /// No description provided for @specificDays.
  ///
  /// In en, this message translates to:
  /// **'Specific days'**
  String get specificDays;

  /// No description provided for @onTheseDays.
  ///
  /// In en, this message translates to:
  /// **'On these days'**
  String get onTheseDays;

  /// No description provided for @timesPerDay.
  ///
  /// In en, this message translates to:
  /// **'Times per day'**
  String get timesPerDay;

  /// No description provided for @timesPerWeek.
  ///
  /// In en, this message translates to:
  /// **'Times per week'**
  String get timesPerWeek;

  /// No description provided for @timesOn.
  ///
  /// In en, this message translates to:
  /// **'Times on {weekday}'**
  String timesOn(String weekday);

  /// No description provided for @decreaseCount.
  ///
  /// In en, this message translates to:
  /// **'Decrease {label}'**
  String decreaseCount(String label);

  /// No description provided for @increaseCount.
  ///
  /// In en, this message translates to:
  /// **'Increase {label}'**
  String increaseCount(String label);

  /// No description provided for @noBackingDown.
  ///
  /// In en, this message translates to:
  /// **'No backing down!'**
  String get noBackingDown;

  /// No description provided for @startDate.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get startDate;

  /// No description provided for @endDate.
  ///
  /// In en, this message translates to:
  /// **'End date'**
  String get endDate;

  /// No description provided for @endDateOptional.
  ///
  /// In en, this message translates to:
  /// **'End date (optional)'**
  String get endDateOptional;

  /// No description provided for @pickADay.
  ///
  /// In en, this message translates to:
  /// **'Pick a day'**
  String get pickADay;

  /// No description provided for @chooseStartDate.
  ///
  /// In en, this message translates to:
  /// **'Choose start date'**
  String get chooseStartDate;

  /// No description provided for @chooseEndDate.
  ///
  /// In en, this message translates to:
  /// **'Choose end date'**
  String get chooseEndDate;

  /// No description provided for @clearEndDate.
  ///
  /// In en, this message translates to:
  /// **'Clear end date'**
  String get clearEndDate;

  /// No description provided for @endDateHelp.
  ///
  /// In en, this message translates to:
  /// **'Leave it empty for an open streak. Otherwise each start is a sprint.'**
  String get endDateHelp;

  /// No description provided for @sprintEndHelp.
  ///
  /// In en, this message translates to:
  /// **'A sprint asks for an end each time you start.'**
  String get sprintEndHelp;

  /// No description provided for @reminderLabel.
  ///
  /// In en, this message translates to:
  /// **'Reminder (optional)'**
  String get reminderLabel;

  /// No description provided for @noReminder.
  ///
  /// In en, this message translates to:
  /// **'No reminder'**
  String get noReminder;

  /// No description provided for @reminderHelp.
  ///
  /// In en, this message translates to:
  /// **'A daily nudge so a check-in doesn\'t slip by. Needs notification access.'**
  String get reminderHelp;

  /// No description provided for @clearReminder.
  ///
  /// In en, this message translates to:
  /// **'Clear reminder'**
  String get clearReminder;

  /// No description provided for @chooseReminder.
  ///
  /// In en, this message translates to:
  /// **'Choose notification time'**
  String get chooseReminder;

  /// No description provided for @tracks.
  ///
  /// In en, this message translates to:
  /// **'Tracks'**
  String get tracks;

  /// No description provided for @scheduleLocked.
  ///
  /// In en, this message translates to:
  /// **'The schedule can\'t change while a run is active.'**
  String get scheduleLocked;

  /// No description provided for @errorEndBeforeStart.
  ///
  /// In en, this message translates to:
  /// **'The end date can\'t be before the start date.'**
  String get errorEndBeforeStart;

  /// No description provided for @errorNoEndDate.
  ///
  /// In en, this message translates to:
  /// **'Choose an end date.'**
  String get errorNoEndDate;

  /// No description provided for @errorNoStartDate.
  ///
  /// In en, this message translates to:
  /// **'Choose a start date.'**
  String get errorNoStartDate;

  /// No description provided for @errorEmptyName.
  ///
  /// In en, this message translates to:
  /// **'Enter a name.'**
  String get errorEmptyName;

  /// No description provided for @errorAtLeast.
  ///
  /// In en, this message translates to:
  /// **'Enter at least {count}.'**
  String errorAtLeast(int count);

  /// No description provided for @errorNoWeekdays.
  ///
  /// In en, this message translates to:
  /// **'Select at least one day.'**
  String get errorNoWeekdays;

  /// No description provided for @errorShapeChanged.
  ///
  /// In en, this message translates to:
  /// **'Keep the same schedule.'**
  String get errorShapeChanged;

  /// No description provided for @errorBelowBaseline.
  ///
  /// In en, this message translates to:
  /// **'Enter at least the starting number.'**
  String get errorBelowBaseline;

  /// No description provided for @errorFewerWeekdays.
  ///
  /// In en, this message translates to:
  /// **'Select at least the starting number of days.'**
  String get errorFewerWeekdays;

  /// No description provided for @errorValueNameIsNumber.
  ///
  /// In en, this message translates to:
  /// **'Name what you count, like push-ups. You enter the amount at each check-in.'**
  String get errorValueNameIsNumber;

  /// No description provided for @errorNotANumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a number.'**
  String get errorNotANumber;

  /// No description provided for @runStartsOn.
  ///
  /// In en, this message translates to:
  /// **'This run starts on {date}.'**
  String runStartsOn(String date);

  /// No description provided for @photoOptional.
  ///
  /// In en, this message translates to:
  /// **'Photo (optional)'**
  String get photoOptional;

  /// No description provided for @selectedPhoto.
  ///
  /// In en, this message translates to:
  /// **'Selected check-in photo'**
  String get selectedPhoto;

  /// No description provided for @camera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get camera;

  /// No description provided for @gallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get gallery;

  /// No description provided for @cameraDenied.
  ///
  /// In en, this message translates to:
  /// **'Allow camera access to add a photo.'**
  String get cameraDenied;

  /// No description provided for @photoFailed.
  ///
  /// In en, this message translates to:
  /// **'The photo could not be added.'**
  String get photoFailed;

  /// No description provided for @checkInSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'The check-in could not be saved.'**
  String get checkInSaveFailed;

  /// No description provided for @welcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Streakme'**
  String get welcomeTitle;

  /// No description provided for @welcomeQuestions.
  ///
  /// In en, this message translates to:
  /// **'Two quick questions, so reminders arrive at the right time.'**
  String get welcomeQuestions;

  /// No description provided for @bedtime.
  ///
  /// In en, this message translates to:
  /// **'Usual bedtime'**
  String get bedtime;

  /// No description provided for @bedtimeHelp.
  ///
  /// In en, this message translates to:
  /// **'When you usually go to bed, from the earliest to the latest. If a streak still needs today\'s check-in, a reminder comes 10 minutes before each time.'**
  String get bedtimeHelp;

  /// No description provided for @earliest.
  ///
  /// In en, this message translates to:
  /// **'Earliest'**
  String get earliest;

  /// No description provided for @latest.
  ///
  /// In en, this message translates to:
  /// **'Latest'**
  String get latest;

  /// No description provided for @earliestBedtime.
  ///
  /// In en, this message translates to:
  /// **'Earliest bedtime'**
  String get earliestBedtime;

  /// No description provided for @latestBedtime.
  ///
  /// In en, this message translates to:
  /// **'Latest bedtime'**
  String get latestBedtime;

  /// No description provided for @bedtimeOrderError.
  ///
  /// In en, this message translates to:
  /// **'The latest time must come after the earliest, on the same day.'**
  String get bedtimeOrderError;

  /// No description provided for @weekStartsOn.
  ///
  /// In en, this message translates to:
  /// **'Week starts on'**
  String get weekStartsOn;

  /// No description provided for @weekStartsOnHelp.
  ///
  /// In en, this message translates to:
  /// **'Used to count weekly streaks.'**
  String get weekStartsOnHelp;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageHelp.
  ///
  /// In en, this message translates to:
  /// **'For the app, its widgets and reminders.'**
  String get languageHelp;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get languageSystem;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @notificationsHelp.
  ///
  /// In en, this message translates to:
  /// **'Reminders and quick check-in questions. Turning them on also asks to allow alarms.'**
  String get notificationsHelp;

  /// No description provided for @notificationsReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Notifications could not be read.'**
  String get notificationsReadFailed;

  /// No description provided for @notificationsOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Notification settings could not be opened.'**
  String get notificationsOpenFailed;

  /// No description provided for @showWelcome.
  ///
  /// In en, this message translates to:
  /// **'Show welcome screen'**
  String get showWelcome;

  /// No description provided for @hi.
  ///
  /// In en, this message translates to:
  /// **'Hi!'**
  String get hi;

  /// No description provided for @welcomeOffline.
  ///
  /// In en, this message translates to:
  /// **'Streakme is a free app that works completely offline, with no account needed.'**
  String get welcomeOffline;

  /// No description provided for @welcomeTrack.
  ///
  /// In en, this message translates to:
  /// **'Keep track of whatever is on your mind, from habits to small daily promises, and watch your progress grow day by day.'**
  String get welcomeTrack;

  /// No description provided for @letsStart.
  ///
  /// In en, this message translates to:
  /// **'Let\'s start'**
  String get letsStart;

  /// No description provided for @reminderChannel.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get reminderChannel;

  /// No description provided for @reminderChannelHelp.
  ///
  /// In en, this message translates to:
  /// **'Check-in questions and bedtime reminders'**
  String get reminderChannelHelp;

  /// No description provided for @sleepReminderTitle.
  ///
  /// In en, this message translates to:
  /// **'Still open'**
  String get sleepReminderTitle;

  /// No description provided for @reminderQuestion.
  ///
  /// In en, this message translates to:
  /// **'Your {name} streak awaits a check-in. Proceed now?'**
  String reminderQuestion(String name);

  /// No description provided for @reminderYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get reminderYes;

  /// No description provided for @reminderNotYet.
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get reminderNotYet;

  /// No description provided for @unnamedStreak.
  ///
  /// In en, this message translates to:
  /// **'Streak'**
  String get unnamedStreak;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ru':
      return AppLocalizationsRu();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
