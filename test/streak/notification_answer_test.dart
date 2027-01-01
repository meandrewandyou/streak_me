import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:streak_me/l10n/app_localizations.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/notification_answer.dart';
import 'package:streak_me/streak/run.dart';

void main() {
  final definition = _definition();
  final valued = _definition(id: 'pages', name: 'Pages', valueName: 'pages');
  final run = _run();
  final valuedRun = _run(id: 'pages-run', definitionId: 'pages');

  NotificationAnswer answer({
    String? actionId = 'yes',
    String? payload,
    List<Definition>? definitions,
    List<Run>? runs,
    DateTime? now,
  }) {
    return answerNotification(
      actionId: actionId,
      payload: payload ?? questionPayload('run', DateTime.utc(2026, 12, 11)),
      definitions: definitions ?? [definition],
      runs: runs ?? [run],
      now: now ?? DateTime(2026, 12, 11, 9),
    );
  }

  test('the question names the streak', () {
    final en = lookupAppLocalizations(const Locale('en'));
    final ru = lookupAppLocalizations(const Locale('ru'));
    expect(
      questionMessageHtml(en, 'Reading'),
      'Your <b>Reading</b> streak awaits a check-in. Proceed now?',
    );
    expect(
      questionMessageHtml(en, 'A & B'),
      'Your <b>A &amp; B</b> streak awaits a check-in. Proceed now?',
    );
    expect(
      questionMessageHtml(ru, 'Чтение'),
      'Серия «<b>Чтение</b>» ждёт отметки. Перейти сейчас?',
    );
  });

  test('Yes opens that streak and does not log', () {
    final result = answer();

    expect(result, isA<AnswerOpenStreak>());
    expect((result as AnswerOpenStreak).runId, 'run');
  });

  test('Yes on a valued streak opens that streak and does not log', () {
    final result = answer(
      payload: questionPayload('pages-run', DateTime.utc(2026, 12, 11)),
      definitions: [valued],
      runs: [valuedRun],
    );

    expect(result, isA<AnswerOpenStreak>());
    expect((result as AnswerOpenStreak).runId, 'pages-run');
  });

  test('Not yet stores nothing', () {
    expect(answer(actionId: 'not_yet'), isA<AnswerIgnored>());
  });

  test('Yes does nothing when the question day is no longer today', () {
    expect(answer(now: DateTime(2026, 12, 12, 9)), isA<AnswerIgnored>());
    expect(
      answer(
        now: DateTime(2026, 12, 12, 9),
        payload: questionPayload('pages-run', DateTime.utc(2026, 12, 11)),
        definitions: [valued],
        runs: [valuedRun],
      ),
      isA<AnswerIgnored>(),
    );
  });

  test('Yes does nothing when the run has ended', () {
    expect(
      answer(
        runs: [
          _run(
            status: 'ended',
            outcome: 'succeeded',
            endedAt: '2026-12-11T00:00:00.000Z',
            endedOn: '2026-12-11',
          ),
        ],
      ),
      isA<AnswerIgnored>(),
    );
  });

  test('tapping the question opens that streak', () {
    final result = answer(actionId: null);

    expect(result, isA<AnswerOpenStreak>());
    expect((result as AnswerOpenStreak).runId, 'run');
  });

  test('tapping one sleep reminder opens that run', () {
    final result = answer(actionId: null, payload: sleepPayload(['run']));

    expect(result, isA<AnswerOpenLog>());
    expect((result as AnswerOpenLog).runId, 'run');
  });

  test('tapping several sleep reminders opens Active', () {
    expect(
      answer(actionId: null, payload: sleepPayload(['run', 'pages-run'])),
      isA<AnswerOpenActive>(),
    );
  });
}

Definition _definition({
  String id = 'read',
  String name = 'Read',
  String? valueName,
}) {
  final result = Definition.create(
    name: name,
    schedule: const DailySchedule(1),
    valueName: valueName,
    now: () => DateTime.utc(2026, 12, 1),
    newId: () => id,
  );
  if (result is! DefinitionCreated) {
    throw StateError('definition was not created');
  }
  return result.definition;
}

Run _run({
  String id = 'run',
  String definitionId = 'read',
  String status = 'active',
  String? outcome,
  String? endedAt,
  String? endedOn,
}) {
  return Run.fromJson({
    'id': id,
    'createdAt': '2026-12-01T00:00:00.000Z',
    'updatedAt': '2026-12-01T00:00:00.000Z',
    'definitionId': definitionId,
    'startDate': '2026-12-01',
    'notificationTime': '09:00',
    'status': status,
    'outcome': ?outcome,
    'endedAt': ?endedAt,
    'endedOn': ?endedOn,
  });
}
