import 'definition.dart';
import 'run.dart';

/// What a notification answer should do.
sealed class NotificationAnswer {
  const NotificationAnswer();
}

/// The answer does not change a stored check-in.
final class AnswerIgnored extends NotificationAnswer {
  const AnswerIgnored();
}

/// Open the Active detail for [runId], where its check-in button is.
final class AnswerOpenStreak extends NotificationAnswer {
  const AnswerOpenStreak(this.runId);

  final String runId;
}

/// Open the check-in form for [runId].
final class AnswerOpenLog extends NotificationAnswer {
  const AnswerOpenLog(this.runId);

  final String runId;
}

/// Open the Active list.
final class AnswerOpenActive extends NotificationAnswer {
  const AnswerOpenActive();
}

/// The question sentence. [name] is the streak's definition name.
String questionMessage(String name) =>
    'Your $name streak awaits a check-in. Proceed now?';

/// The same sentence, with [name] in bold, for Android's HTML notification text.
String questionMessageHtml(String name) =>
    'Your <b>${_html(name)}</b> streak awaits a check-in. Proceed now?';

/// Applies a notification tap.
///
/// [actionId] is `yes`, `not_yet`, or null when the notification itself was
/// tapped. [payload] is `q|<run id>|<calendar day>` or `s|<run ids>`.
/// Yes on a question opens that streak. It does not log a check-in, because a
/// number or a later photo has to be entered in the app.
NotificationAnswer answerNotification({
  required String? actionId,
  required String? payload,
  required List<Definition> definitions,
  required List<Run> runs,
  required DateTime now,
}) {
  final parsed = _parse(payload);
  if (parsed == null) return const AnswerIgnored();
  if (actionId == 'not_yet') return const AnswerIgnored();

  final run = _run(runs, parsed.runId);
  final definition = run == null ? null : _definition(definitions, run);
  if (run == null || definition == null) {
    return parsed.others.isEmpty
        ? const AnswerIgnored()
        : const AnswerOpenActive();
  }

  if (parsed.questionDay != null) {
    if (parsed.questionDay != _calendarDay(now)) return const AnswerIgnored();
    if (run.status != RunStatus.active) return const AnswerIgnored();
    return AnswerOpenStreak(run.id);
  }

  if (actionId == 'yes') return const AnswerIgnored();
  if (parsed.others.isNotEmpty) return const AnswerOpenActive();
  return AnswerOpenLog(run.id);
}

String questionPayload(String runId, DateTime day) {
  final year = day.year.toString().padLeft(4, '0');
  final month = day.month.toString().padLeft(2, '0');
  final date = day.day.toString().padLeft(2, '0');
  return 'q|$runId|$year-$month-$date';
}

String sleepPayload(List<String> runIds) => 's|${runIds.join(',')}';

final class _Parsed {
  const _Parsed({
    required this.runId,
    this.questionDay,
    this.others = const [],
  });

  final String runId;
  final DateTime? questionDay;
  final List<String> others;
}

_Parsed? _parse(String? payload) {
  if (payload == null) return null;
  final parts = payload.split('|');
  if (parts.length != 3 && parts.length != 2) return null;
  if (parts[0] == 'q' && parts.length == 3) {
    final day = _date(parts[2]);
    if (parts[1].isEmpty || day == null) return null;
    return _Parsed(runId: parts[1], questionDay: day);
  }
  if (parts[0] == 's' && parts.length == 2) {
    final ids = [
      for (final id in parts[1].split(','))
        if (id.isNotEmpty) id,
    ];
    if (ids.isEmpty) return null;
    return _Parsed(runId: ids.first, others: ids.skip(1).toList());
  }
  return null;
}

DateTime? _date(String value) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
  if (match == null) return null;
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  final date = DateTime.utc(year, month, day);
  if (date.year != year || date.month != month || date.day != day) return null;
  return date;
}

Run? _run(List<Run> runs, String id) {
  for (final run in runs) {
    if (run.id == id) return run;
  }
  return null;
}

Definition? _definition(List<Definition> definitions, Run run) {
  for (final definition in definitions) {
    if (definition.id == run.definitionId) return definition;
  }
  return null;
}

String _html(String value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

DateTime _calendarDay(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);
