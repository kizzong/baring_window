import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:hive/hive.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tz;

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static Future<void> init() async {
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Seoul'));

    const androidSettings = AndroidInitializationSettings(
      'ic_notification',
    );
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(settings);
  }

  /// 알림 권한 요청 (온보딩에서 호출), 허용 시 true 반환
  static Future<bool> requestPermission() async {
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        final result = await android.requestNotificationsPermission();
        return result ?? false;
      }

      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (ios != null) {
        final result = await ios.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return result ?? false;
      }

      return false;
    } catch (_) {
      return false;
    }
  }

  /// 고유 알림 ID 생성: 날짜 키 + 인덱스 기반
  static int generateId(String dayKey, int index) {
    return dayKey.hashCode.abs() % 100000 * 10 + index;
  }

  /// 예약 알림 스케줄
  static Future<void> scheduleNotification({
    required int id,
    required String title,
    required String time,
    required int notifyBefore,
    required DateTime scheduledTime,
  }) async {
    final tzTime = tz.TZDateTime.from(scheduledTime, tz.local);

    // 과거 시간이면 스케줄하지 않음
    if (tzTime.isBefore(tz.TZDateTime.now(tz.local))) return;

    final notifyLabel = notifyBefore >= 60
        ? '${notifyBefore ~/ 60}시간 전입니다.'
        : '$notifyBefore분 전입니다.';
    final body = '$time $title\n$notifyLabel';

    const androidDetails = AndroidNotificationDetails(
      'todo_reminder',
      '할 일 알림',
      channelDescription: '할 일 시간 전 알림',
      importance: Importance.high,
      priority: Priority.high,
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _plugin.zonedSchedule(
      id,
      '할 일 알림',
      body,
      tzTime,
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: null,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  /// 알림 취소
  static Future<void> cancelNotification(int id) async {
    await _plugin.cancel(id);
  }

  // ── 매일 반복 알림 (할일 알림) ──

  // 알림 번호: 시작 번호 + 요일(1~7). 앞으로 7일치를 하루씩 예약한다.
  static const int _morningBaseId = 2000000;
  static const int _eveningBaseId = 2000010;

  // 예전 버전이 매일 반복으로 예약하던 번호. 같은 내용이 날마다 되풀이됐다.
  static const _oldDailyIds = {_morningBaseId: 999901, _eveningBaseId: 999902};

  /// 앞으로 7일의 알림을 그날의 목록으로 예약한다.
  /// 6일까지는 목록을 보여주고, 마지막 하나는 앱을 오래 열지 않은 사람에게
  /// 매주 보내는 일반 안내라서 틀린 목록이 나오지 않는다.
  static Future<void> _scheduleDaily({
    required int baseId,
    required String title,
    required int hour,
    required int minute,
    required int dayOffset, // 알림이 울리는 날 기준으로 보여줄 날
    required String emptyBody,
    required String generalBody,
  }) async {
    await _plugin.cancel(_oldDailyIds[baseId]!);

    final now = tz.TZDateTime.now(tz.local);
    final todayAt =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    final skip = todayAt.isAfter(now) ? 0 : 1;

    const androidDetails = AndroidNotificationDetails(
      'daily_todo_reminder',
      '할 일 일일 알림',
      channelDescription: '아침/저녁 할 일 알림',
      importance: Importance.high,
      priority: Priority.high,
      styleInformation: BigTextStyleInformation(''),
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    for (int i = 0; i < 7; i++) {
      final at = tz.TZDateTime(
        tz.local, now.year, now.month, now.day + skip + i, hour, minute,
      );
      final isLast = i == 6;
      final items = _getItemsForDay(
        DateTime(at.year, at.month, at.day + dayOffset),
      );
      await _plugin.zonedSchedule(
        baseId + at.weekday,
        title,
        isLast
            ? generalBody
            : items.isEmpty
            ? emptyBody
            : items.join('\n'),
        at,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents:
            isLast ? DateTimeComponents.dayOfWeekAndTime : null,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  static Future<void> _cancelDaily(int baseId) async {
    await _plugin.cancel(_oldDailyIds[baseId]!);
    for (int weekday = 1; weekday <= 7; weekday++) {
      await _plugin.cancel(baseId + weekday);
    }
  }

  /// 아침 알림 취소
  static Future<void> cancelMorningNotification() =>
      _daily(() => _cancelDaily(_morningBaseId));

  /// 저녁 알림 취소
  static Future<void> cancelEveningNotification() =>
      _daily(() => _cancelDaily(_eveningBaseId));

  static Future<void> _dailyQueue = Future.value();

  /// 예약과 취소가 섞이지 않도록 순서대로 실행한다.
  static Future<void> _daily(Future<void> Function() job) =>
      _dailyQueue = _dailyQueue.then((_) => job()).catchError((Object e) {
        debugPrint('아침/저녁 알림 갱신 오류: $e');
      });

  // ── 할일/루틴 리스트 기반 알림 갱신 ──

  static String _dayKey(DateTime day) {
    return DateFormat('yyyy-MM-dd').format(day);
  }

  static List<String> _getItemsForDay(DateTime day) {
    final box = Hive.box('baring');
    final items = <String>[];

    // 루틴
    final rawRoutines = box.get('routines');
    if (rawRoutines != null) {
      final routines = (rawRoutines as List).map((e) => Map<String, dynamic>.from(e)).toList();
      final weekday = day.weekday;
      for (final r in routines) {
        if (r['type'] == 'daily') {
          items.add('🔄 ${r['title']}');
        } else if (r['type'] == 'weekly') {
          final days = List<int>.from(r['days'] ?? []);
          if (days.contains(weekday)) {
            items.add('🔄 ${r['title']}');
          }
        }
      }
    }

    // 할일
    final rawTodos = box.get('todos');
    if (rawTodos != null) {
      final Map decoded = rawTodos is String ? {} : Map.from(rawTodos);
      final key = _dayKey(day);
      final todoList = decoded[key];
      if (todoList != null) {
        for (final t in (todoList as List)) {
          final todo = Map<String, dynamic>.from(t);
          final timeStr = todo['time'] as String?;
          if (timeStr != null) {
            items.add('📌 $timeStr ${todo['title']}');
          } else {
            items.add('📌 ${todo['title']}');
          }
        }
      }
    }

    return items;
  }

  /// 아침/저녁 알림 내용을 최신 데이터로 갱신.
  /// 앱 시작/복귀 때와 할 일이나 루틴이 바뀔 때마다 부른다.
  static Future<void> refreshDailyNotifications() => _daily(() async {
        final box = Hive.box('baring');

        if (box.get('morningTodoAlert', defaultValue: false)) {
          await _scheduleDaily(
            baseId: _morningBaseId,
            title: '오늘의 할 일',
            hour: box.get('morningTimeHour', defaultValue: 8),
            minute: box.get('morningTimeMinute', defaultValue: 0),
            dayOffset: 0,
            emptyBody: '오늘은 등록된 할 일이 없습니다.',
            generalBody: '오늘 할 일을 확인해보세요!',
          );
        }

        if (box.get('eveningTodoAlert', defaultValue: false)) {
          await _scheduleDaily(
            baseId: _eveningBaseId,
            title: '내일의 할 일',
            hour: box.get('eveningTimeHour', defaultValue: 21),
            minute: box.get('eveningTimeMinute', defaultValue: 0),
            dayOffset: 1,
            emptyBody: '내일은 등록된 할 일이 없습니다.',
            generalBody: '내일 할 일을 미리 확인해보세요!',
          );
        }
      });

  // ── 루틴 반복 알림 ──

  /// 루틴 고유 알림 ID 생성
  static int generateRoutineId(String routineId) {
    return routineId.hashCode.abs() % 900000 + 100000;
  }

  /// 루틴용 반복 알림 스케줄
  static Future<void> scheduleRoutineNotification({
    required int id,
    required String title,
    required String time,
    required int notifyBefore,
    required String type,
    int? weekday,
  }) async {
    final parts = time.split(':');
    final hour = int.parse(parts[0]);
    final minute = int.parse(parts[1]);

    final now = tz.TZDateTime.now(tz.local);
    // 요일은 루틴 시각으로 맞춘 뒤에 뺀다. (월요일 00:10의 30분 전은 일요일 23:40)
    late tz.TZDateTime scheduled;
    for (int i = 0; i <= 8; i++) {
      final at = tz.TZDateTime(
        tz.local, now.year, now.month, now.day + i, hour, minute,
      );
      scheduled = at.subtract(Duration(minutes: notifyBefore));
      final rightDay =
          type != 'weekly' || weekday == null || at.weekday == weekday;
      if (rightDay && !scheduled.isBefore(now)) break;
    }

    final notifyLabel = notifyBefore >= 60
        ? '${notifyBefore ~/ 60}시간 전입니다.'
        : '$notifyBefore분 전입니다.';
    final body = '$time $title\n$notifyLabel';

    const androidDetails = AndroidNotificationDetails(
      'routine_reminder',
      '루틴 알림',
      channelDescription: '루틴 시간 전 알림',
      importance: Importance.high,
      priority: Priority.high,
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    final matchComponents = type == 'weekly'
        ? DateTimeComponents.dayOfWeekAndTime
        : DateTimeComponents.time;

    await _plugin.zonedSchedule(
      id,
      '루틴 알림',
      body,
      scheduled,
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: matchComponents,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  /// 루틴 알림 취소
  static Future<void> cancelRoutineNotification(int id) async {
    await _plugin.cancel(id);
  }

  /// [keep]에 없는 할 일/루틴 알림을 취소 (삭제된 항목의 남은 알림 정리용)
  static Future<void> cancelStaleReminders(Set<int> keep) async {
    for (final request in await _plugin.pendingNotificationRequests()) {
      if (request.title != '루틴 알림' && request.title != '할 일 알림') continue;
      if (!keep.contains(request.id)) await _plugin.cancel(request.id);
    }
  }

  // ── D-Day 마일스톤 알림 ──

  /// D-Day 알림 ID 생성
  /// ID 범위: 1000000-1999999
  /// 공식: 1000000 + (cardIndex * 100) + milestoneIndex
  static int _generateDDayNotificationId(int cardIndex, int milestoneIndex) {
    return 1000000 + (cardIndex * 100) + milestoneIndex;
  }

  /// D-Day 마일스톤 알림 스케줄
  static Future<void> scheduleDDayMilestoneNotifications({
    required int cardIndex,
    required String title,
    required DateTime targetDate,
    required int hour,
    required int minute,
  }) async {
    final milestones = [100, 50, 30, 10, 3, 1, 0]; // 0 = D-Day

    for (int i = 0; i < milestones.length; i++) {
      final daysRemaining = milestones[i];
      final notificationDate = targetDate.subtract(Duration(days: daysRemaining));
      final scheduledTime = tz.TZDateTime(
        tz.local,
        notificationDate.year,
        notificationDate.month,
        notificationDate.day,
        hour,
        minute,
      );

      // 과거면 스킵
      if (scheduledTime.isBefore(tz.TZDateTime.now(tz.local))) continue;

      final id = _generateDDayNotificationId(cardIndex, i);
      final body = daysRemaining == 0
          ? '오늘은 $title 날입니다! 🎉'
          : '$title까지 $daysRemaining일 남았습니다!';

      await _plugin.zonedSchedule(
        id,
        '🎯 $title',
        body,
        scheduledTime,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'dday_milestone',
            'D-day 알림',
            channelDescription: 'D-day 이벤트 알림',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: null,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  /// D-Day 마일스톤 알림 취소
  static Future<void> cancelDDayMilestoneNotifications(int cardIndex) async {
    for (int i = 0; i < 7; i++) {
      await _plugin.cancel(_generateDDayNotificationId(cardIndex, i));
    }
  }

  /// D-Day 마일스톤 알림 재스케줄
  static Future<void> rescheduleDDayMilestoneNotifications({
    required int cardIndex,
    required String title,
    required DateTime targetDate,
    required int hour,
    required int minute,
  }) async {
    await cancelDDayMilestoneNotifications(cardIndex);
    await scheduleDDayMilestoneNotifications(
      cardIndex: cardIndex,
      title: title,
      targetDate: targetDate,
      hour: hour,
      minute: minute,
    );
  }
}
