# Streakme — Product Concept

A local-first mobile app for Android and iOS. People define personal streaks, run them, and look back at how those runs went.

A streak is any commitment the user cares about: days without smoking, reading, sport, coding, or anything else they name. The app does not ship a fixed catalog of habits.

## Platform

One codebase for Android and iOS.

The stack is not chosen yet. Flutter and React Native are the starting options. A cross-platform approach that is easier to maintain, or that is the stronger default when implementation starts, is welcome.

Whatever is chosen has to support:

- A maintained UI kit with light, dark, and system themes
- Local notifications, including actions and a path into the app when a number must be entered
- Pinch-zoom charts
- Local storage as stable, sync-friendly records

## Two objects

The app keeps a **streak definition** separate from a **run**.

A definition is the reusable commitment: name, schedule, kind, and optional tracked value. The user creates it once and can start it again later.

A run is one live attempt of that definition. It has a start date, a series of check-ins, and an outcome. Only one run of a given definition can be active at a time.

Definitions live on My Streaks. Runs live on Active and Finished.

## Schedule

The clock unit is the calendar day in the user's local timezone. A day ends at midnight, not 24 hours after the run started. If the start date is today, the first day is short: everything due today is due before midnight.

The smallest schedule step is one calendar day. The user cannot define an hourly or minute-based streak. Several check-ins inside the same day are allowed; they still belong to that one day.

When creating a run, the user sets:

- The start date
- The time of day when the app asks whether today's action is already done

A definition uses one of these schedules:

- **Every day, N times.** N is at least 1. "Read three times a day" is a daily streak with three check-ins due before midnight.
- **Chosen weekdays.** The user picks the days, for example Monday, Wednesday, and Friday. Each chosen day has its own required count (usually one). "Three times a week" is expressed by picking exact three days or any three days. Reminders are sent only on those days if specific days are picked. If any days picked - reminder will be sent X days before week ends. For example, if it's Friday and 3 check-ins during week required and none were made - user will get notification. If one check-in was made - then notification will come on Saturday etc.

Creating streak flow: should be dialoque with user, where he asked:
- how he wants to name the streak
- how often he wants to do something. From dropdown he can choose daily or weekly.
- depending on what he chose - If daily - then he asked how many times per day. If weekly - how many times per week and if specific days should be chosen or any days. If strict days are chosen - they could be later edited to be any days and vice-versa.
- end date of the streak. It's optional. 

A day that is not scheduled needs nothing, and it does not break the run.

## Making a streak stricter

After a definition is saved, it can be edited only in a stricter direction. Relaxing it would abandon the original commitment, so the app rejects that edit. The same rule applies while a run is active. Finished runs keep the schedule they were actually completed under.

Stricter means the new schedule demands at least as much as the old one, and more in at least one way:

- More often. Once a week can become once every 5 days. It cannot become once every 10 days.
- More check-ins on a due day. Once a day can become twice a day. It cannot become "most days."
- More due days. Monday and Friday can gain Wednesday. Dropping Friday is rejected.
- A longer finite goal. A 7-day goal can become 14 days. Shortening it is rejected.

The name, notes, and tracked-value label can be clarified. The meaning of the tracked number stays the same, so a run's chart remains one series.

## Three kinds of streak

### Open

Tracks how long the user can keep the commitment. There is no end date and no failure outcome.

The run continues while every due check-in is completed. It ends when the user stops it, or when a due day passes with a missed check-in. Either ending is recorded as an ended open run. It updates the longest-run stat and does not increment the failed count. The user can start the definition again.

### Finite

A commitment for a set length, such as a morning run every scheduled day for one week.

- Every required check-in is completed through the goal end date: the run succeeds.
- A required check-in is still open when that day ends, or the user abandons the run before the goal is met: the run fails.

On Finished, a success is green and a failure is red.

### Extendable

Same rules as a finite streak until the original goal is met.

When the original goal is met, the user can finish or continue. Continuing keeps the run active. The badge counts extra full copies of the original goal length that were completed after the first success: +1, +2, and so on. A week-long goal extended and completed for another week shows +1. Extra days that do not complete another full copy of that goal do not increase the badge.

If the original goal was met, the run stays a success even if a later extension is left incomplete. The badge includes only fully completed extensions. If a required check-in is missed before the original goal is met, the run fails, is shown in red, and has no badge.

## Check-ins and notifications

On a due day, at the time set for that run, the app asks whether the action is already done.

- **Yes.** The check-in is logged. If the streak tracks a value, Yes opens the app so the user can enter the number. Or, if possible - value could be entered directly in dialogue notification. The check-in is complete only after that number is saved.
- **Not yet.** The check-in stays open.

A day with several required check-ins stays open until that count is reached. Each Yes logs one of them.

Profile settings include the usual sleep window, for example 22:00–23:00. User should be reminded that app tracks days by midnight point, so user can't specify sleep time after midnight. The app uses it for two end-of-day reminder:

- Ten minutes before the window starts (21:50 in the example)
- Ten minutes before the window ends (22:50), only if something is still open

Each of those fires once, not once per streak. It fires only when at least one required check-in is still open. The reminder is omitted on days when nothing is due, and it is omitted when everything due is already logged.

If the day ends at midnight with a required check-in still open, that day is missed and the run resolves by its kind: an open run ends, a finite or extendable run that has not yet cleared its original goal fails, and an extendable run that already cleared its original goal closes as a success with the badge it has earned.

Also when the week start for user should be specified. Monday or Sunday. That's for weekly streaks.

## Tabs

### My Streaks

The library of definitions. This tab does not list active runs or finished runs.

Each tile shows the description and the stats of that definition:

- Times started
- Longest run
- Times succeeded
- Times failed

Open runs contribute to times started and longest run. They do not increase the failed count. Finite and extendable runs contribute to succeeded or failed.

If that definition has no active run, the tile can start one. Starting asks for the start date and the daily question time. The schedule, kind, and tracked value come from the definition.

### Active

Runs in progress. Tapping a run opens its detail: schedule, kind, start date, goal end date when it has one, extension badge when it has one, check-ins so far, and the chart when a tracked value exists.

The user can log a check-in from here. Logging is **Done**, or a number plus confirmation when the run tracks a value. The user can also tighten the schedule from here, within the stricter-only rule.

### Finished

Runs in the order they ended, newest first.

- Succeeded: green
- Failed: red
- Ended open run: neutral, with the length that was reached

Extendable successes show the +N badge. Tapping a row opens the detail that was recorded for that run, including its chart when it has values.

## Charts

A chart is available on a run when the definition has a tracked value. The user sets that optionally at creation time:

- **Value name**, shown as the Y axis label, for example `reps`
- The number itself, entered each time a check-in is logged

X is always time. The smallest step is one day. Each successful due day is one point. If several logs fall on that day, the point is their sum. Days with no logged value are gaps, not zeros, so a missed day is not drawn as a real measurement of zero.

The chart is drawn with a chart library and zooms and pans with pinch gestures.

## Appearance

Colorful and calm. The palette itself is still open.

Three theme settings: light, dark, and follow the system. The UI is built on a maintained component library for the stack that gets chosen, including a chart library that supports pinch-zoom.

## What is stored on the device

All user data and settings stay on the device. There is no account in the first version. Records are stored so a later account sync can upload them without reinventing the model. Each record has a stable id and an `updatedAt` time. Stats on My Streaks are derived from runs, not stored as a second source of truth.

- **Settings.** Theme, sleep window, notification permission state, when week starts.
- **Definition.** Name, notes, kind, schedule, optional value name, created time.
- **Run.** Definition id, start date, planned end date, extension count, status, outcome, ended time.
- **Check-in.** Run id, calendar day, index within that day, logged time, optional number.

Deleting the app deletes this data. Export and sync are out of scope until accounts exist; the shape above is what makes that addition straightforward.
