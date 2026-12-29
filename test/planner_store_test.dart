import 'dart:convert';
import 'dart:io';

import 'package:baring_windows/services/feedback_service.dart';
import 'package:baring_windows/services/goal_store.dart';
import 'package:baring_windows/services/notification_service.dart';
import 'package:baring_windows/services/planner_store.dart';
import 'package:baring_windows/services/profile_photo.dart';
import 'package:baring_windows/services/widget_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'helpers.dart';

void main() {
  setUpAll(setUpApp);
  setUp(resetApp);

  final today = DateTime(2026, 12, 29);
  String key(int ago) => PlannerStore.dayKey(DateTime(2026, 12, 29 - ago));
  Item routine(Set<int> doneAgo, {String? id}) => {
        'id': id ?? 'old',
        'title': '운동',
        'type': 'daily',
        'completions': {for (final d in doneAgo) key(d): true},
      };

  group('연속 달성', () {
    test('오늘을 아직 못 끝내도 어제까지의 기록을 유지한다', () {
      final r = routine({1, 2, 3});
      expect(PlannerStore.dayStreak(today, {}, [r]), 3);
      expect(PlannerStore.routineStreak(r, today).current, 3);
    });
    test('오늘을 끝내면 하루 늘어난다', () {
      expect(PlannerStore.dayStreak(today, {}, [routine({0, 1, 2})]), 3);
    });
    test('중간에 빠진 날 이전 기록은 현재 연속에 넣지 않는다', () {
      final s = PlannerStore.routineStreak(routine({0, 2, 3, 4, 5}), today);
      expect(s.current, 1);
      expect(s.max, 4);
    });
    test('어제를 빠뜨리면 끊긴다', () {
      expect(PlannerStore.dayStreak(today, {}, [routine({2, 3})]), 0);
      expect(PlannerStore.routineStreak(routine({2, 3}), today).current, 0);
    });
    test('새 루틴을 추가해도 이전 기록이 끊기지 않는다', () {
      final fresh = routine({},
          id: '${DateTime(2026, 12, 29, 9).millisecondsSinceEpoch}');
      expect(
        PlannerStore.dayStreak(today, {}, [routine({1, 2}), fresh]),
        2,
      );
    });
  });

  group('알림', () {
    final day = DateTime(2090, 1, 2);
    Item alarm(String title) => {
          'title': title,
          'time': '10:00',
          'notifyBefore': 10,
        };

    test('루틴을 고치면 새 시간으로 바뀌고, 삭제하면 사라지고, 되돌리면 돌아온다', () async {
      PlannerStore.addRoutine({...alarm('물'), 'type': 'daily'});
      await PlannerStore.pendingNotifications;
      expect(scheduled.values.single, contains('10:00 물'));

      final id = PlannerStore.allRoutines().single['id'] as String;
      PlannerStore.editRoutine(id, {
        'time': '12:00',
        'type': 'weekly',
        'days': [1, 3],
      });
      await PlannerStore.pendingNotifications;
      expect(scheduled.length, 2);
      expect(scheduled.values, everyElement(contains('12:00 물')));

      final removed = PlannerStore.removeRoutine(id)!;
      await PlannerStore.pendingNotifications;
      expect(scheduled, isEmpty);

      PlannerStore.insertRoutine(removed.index, removed.routine);
      await PlannerStore.pendingNotifications;
      expect(scheduled.length, 2);
    });

    test('할 일을 삭제해도 다른 할 일의 알림은 남는다', () async {
      PlannerStore.addTodo(day, alarm('첫째'));
      PlannerStore.addTodo(day, alarm('둘째'));
      PlannerStore.removeTodo(day, 0);
      await PlannerStore.pendingNotifications;
      expect(scheduled.values.single, contains('둘째'));
      PlannerStore.toggleTodo(day, 0);
      await PlannerStore.pendingNotifications;
      expect(scheduled, isEmpty);
    });

    test('앱을 켜면 지운 항목의 알림은 없애고 저장된 항목은 다시 예약한다', () async {
      final day = DateTime(2090, 1, 2);
      await Hive.box('baring').put('todos', {
        PlannerStore.dayKey(day): [
          {...alarm('남은 할 일'), 'done': false},
        ],
      });
      await Hive.box('baring').put('routines', [
        {...alarm('남은 루틴'), 'id': '1', 'type': 'daily'},
      ]);
      await Hive.box('baring').put('eventCards', [
        {
          'title': '목표',
          'startDate': '2026-01-01',
          'targetDate': '2090-01-01',
          'milestoneNotificationEnabled': true,
        },
      ]);
      scheduled[777] = '루틴 알림|유령';
      scheduled[888] = '할 일 알림|유령';
      PlannerStore.resyncNotifications();
      await PlannerStore.pendingNotifications;
      final bodies = scheduled.values.join();
      expect(bodies, isNot(contains('유령')));
      expect(bodies, allOf(contains('남은 할 일'), contains('남은 루틴')));
      expect(scheduled.length, 2 + 7);
    });

    test('자정 직후 요일 루틴의 미리 알림은 전날 밤에 울린다', () async {
      await NotificationService.scheduleRoutineNotification(
        id: 1,
        title: '스트레칭',
        time: '00:10',
        notifyBefore: 30,
        type: 'weekly',
        weekday: DateTime.monday,
      );
      expect(scheduledAt[1]!.weekday, DateTime.sunday);
      expect([scheduledAt[1]!.hour, scheduledAt[1]!.minute], [23, 40]);
    });
  });

  group('아침/저녁 알림', () {
    // 오늘 아침 시간은 이미 지났고 저녁 시간은 아직이다
    Future<void> enable() => Hive.box('baring').putAll({
          'morningTodoAlert': true,
          'morningTimeHour': 0,
          'morningTimeMinute': 0,
          'eveningTodoAlert': true,
          'eveningTimeHour': 23,
          'eveningTimeMinute': 59,
        });
    final now = PlannerStore.today;
    DateTime after(int days) => DateTime(now.year, now.month, now.day + days);

    test('울리는 날의 목록을 보여준다', () async {
      await enable();
      for (int i = 0; i < 7; i++) {
        PlannerStore.addTodo(after(i), {'title': '$i일뒤'});
      }
      await PlannerStore.pendingNotifications;
      for (final e in scheduled.entries) {
        final at = scheduledAt[e.key]!;
        final days = DateTime.utc(at.year, at.month, at.day)
            .difference(DateTime.utc(now.year, now.month, now.day))
            .inDays;
        final morning = e.value.startsWith('오늘의');
        if (e.value.contains('확인해보세요')) {
          expect(days, morning ? 7 : 6);
        } else {
          expect(e.value, endsWith('${morning ? days : days + 1}일뒤'));
        }
      }
      expect(scheduled.length, 14);
    });

    test('끄면 모두 취소된다', () async {
      await enable();
      scheduled[999901] = '오늘의 할 일|예전 반복 알림';
      await NotificationService.refreshDailyNotifications();
      await Hive.box('baring').put('morningTodoAlert', false);
      await NotificationService.cancelMorningNotification();
      expect(scheduled.length, 7);
      expect(scheduled.values, everyElement(startsWith('내일의')));
    });
  });

  test('프로필 사진은 원본 파일이 지워져도 남는다', () async {
    final file = File('${Directory.systemTemp.createTempSync().path}/a.jpg')
      ..writeAsBytesSync([1, 2, 3]);
    await Hive.box('baring').put('profileImagePath', file.path);
    await ProfilePhoto.migrate();
    file.deleteSync();
    expect(ProfilePhoto.bytes, [1, 2, 3]);
    expect(Hive.box('baring').get('profileImagePath'), isNull);
    await ProfilePhoto.remove();
    expect(ProfilePhoto.bytes, isNull);
  });

  test('목표를 모두 지우면 위젯에서도 사라진다', () async {
    final saved = <String, Object?>{};
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channel = MethodChannel('home_widget');
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'saveWidgetData') {
        saved[call.arguments['id']] = call.arguments['data'];
      }
      return true;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(channel, (call) async => null),
    );
    await GoalStore.save({
      'title': '시험',
      'startDate': '2026-01-01',
      'targetDate': '2090-01-01',
    });
    await WidgetService.updateWidget();
    expect(saved['title_text'], '시험');
    await GoalStore.removeAt(0);
    await WidgetService.updateWidget();
    expect(saved['title_text'], '목표를 추가해 주세요');
    expect(saved['target_date'], '');
    expect(saved['all_goals_json'], '[]');
  });

  test('순서 바꾸기', () {
    for (final t in ['a', 'b', 'c']) {
      PlannerStore.addTodo(today, {'title': t});
    }
    PlannerStore.reorderTodo(today, 0, 3);
    expect(PlannerStore.todosFor(today).map((t) => t['title']), ['b', 'c', 'a']);
  });

  test('목표 삭제와 되돌리기에 알림이 따라온다', () async {
    Goal goal(String t) => {
          'title': t,
          'startDate': '2026-01-01T00:00:00.000',
          'targetDate': '2090-01-01T00:00:00.000',
          'milestoneNotificationEnabled': true,
        };
    await GoalStore.save(goal('가'));
    await GoalStore.save(goal('나'));
    expect(scheduled.length, 14);
    final removed = await GoalStore.removeAt(0);
    expect(scheduled.length, 7);
    expect(scheduled.values, everyElement(contains('나')));
    await GoalStore.insert(0, removed!);
    expect(GoalStore.all().map((g) => g['title']), ['가', '나']);
    expect(scheduled.length, 14);
  });

  test('리뷰 안내는 5일 사용한 뒤 한 번만 나온다', () {
    for (int d = 1; d <= 4; d++) {
      FeedbackService.recordUsage(DateTime(2026, 1, d));
      FeedbackService.recordUsage(DateTime(2026, 1, d, 20));
    }
    expect(FeedbackService.shouldAskReview, false);
    FeedbackService.recordUsage(DateTime(2026, 1, 5));
    expect(FeedbackService.shouldAskReview, true);
    FeedbackService.markReviewAsked();
    expect(FeedbackService.shouldAskReview, false);
    expect(Hive.box('baring').get('usageDays'), 5);
  });

  test('위젯에서 누른 완료는 누른 날짜에 저장된다', () async {
    final saved = <String, Object?>{
      'pending_widget_toggles': jsonEncode([
        {'type': 'todo', 'todoIndex': '1', 'date': key(1)},
        {'type': 'routine', 'routineId': 'old', 'date': key(1)},
      ]),
    };
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channel = MethodChannel('home_widget');
    messenger.setMockMethodCallHandler(channel, (call) async {
      final id = call.arguments is Map ? call.arguments['id'] : null;
      if (call.method == 'getWidgetData') return saved[id];
      if (call.method == 'saveWidgetData') saved[id] = call.arguments['data'];
      return true;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(channel, (call) async => null),
    );
    await Hive.box('baring').put('todos', {
      for (final d in [key(0), key(1)])
        d: [
          {'title': 'a', 'done': false},
          {'title': 'b', 'done': false},
        ],
    });
    await Hive.box('baring').put('routines', [routine({})]);

    await WidgetService.processPendingToggles();

    final todos = PlannerStore.allTodos();
    expect(todos[key(1)]!.map((t) => t['done']), [false, true]);
    expect(todos[key(0)]!.map((t) => t['done']), [false, false]);
    expect(PlannerStore.allRoutines().single['completions'], {key(1): true});
    expect(saved['pending_widget_toggles'], '[]');
  });
}
