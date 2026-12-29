import 'dart:async';
import 'dart:convert';

import 'package:baring_windows/services/goal_store.dart';
import 'package:baring_windows/services/notification_service.dart';
import 'package:baring_windows/services/widget_service.dart';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:intl/intl.dart';

typedef Item = Map<String, dynamic>;

/// 할 일/루틴의 저장, 알림, 통계 계산을 한곳에서 처리한다.
/// 홈과 달력이 같은 코드를 쓰므로 어디서 바꿔도 알림과 위젯이 함께 갱신된다.
class PlannerStore {
  static Box get _box => Hive.box('baring');

  static const dayNames = ['월', '화', '수', '목', '금', '토', '일'];

  static String dayKey(DateTime day) => DateFormat('yyyy-MM-dd').format(day);

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime get today => dateOnly(DateTime.now());

  // ── 읽기 ──

  static Map<String, List<Item>> allTodos() {
    final raw = _box.get('todos');
    if (raw == null) return {};
    final Map decoded = raw is String ? jsonDecode(raw) : raw as Map;
    return decoded.map(
      (key, value) => MapEntry(
        key.toString(),
        (value as List).map((e) => Item.from(e)).toList(),
      ),
    );
  }

  static List<Item> todosFor(DateTime day) => allTodos()[dayKey(day)] ?? [];

  static List<Item> allRoutines() {
    final raw = _box.get('routines');
    if (raw == null) return [];
    return (raw as List).map((e) => Item.from(e)).toList();
  }

  static List<Item> routinesFor(DateTime day) =>
      allRoutines().where((r) => isRoutineOn(r, day)).toList();

  static bool isRoutineDone(Item routine, DateTime day) =>
      (routine['completions'] as Map?)?[dayKey(day)] == true;

  /// 루틴 id는 만든 시각(밀리초)이므로 만든 날짜를 알 수 있다.
  static DateTime? _createdDay(Item routine) {
    final ms = int.tryParse('${routine['id']}');
    if (ms == null || ms < 1500000000000 || ms > 4102444800000) return null;
    return dateOnly(DateTime.fromMillisecondsSinceEpoch(ms));
  }

  /// 해당 날짜에 해야 하는 루틴인지. 루틴을 만들기 전 날짜는 미완료로 세지 않는다.
  static bool isRoutineOn(Item routine, DateTime day) {
    final matches = routine['type'] == 'daily' ||
        (routine['type'] == 'weekly' &&
            List<int>.from(routine['days'] ?? []).contains(day.weekday));
    if (!matches) return false;
    final created = _createdDay(routine);
    return created == null ||
        !dateOnly(day).isBefore(created) ||
        isRoutineDone(routine, day);
  }

  static String routineSubtitle(Item routine) {
    final days = List<int>.from(routine['days'] ?? []);
    return [
      if (routine['type'] == 'daily')
        '매일'
      else
        days.map((d) => dayNames[d - 1]).join(', '),
      if (routine['time'] != null) routine['time'] as String,
    ].join(' · ');
  }

  // ── 통계 ──

  static ({int done, int total}) progressOf(
    DateTime day,
    Map<String, List<Item>> todos,
    List<Item> routines,
  ) {
    final dayTodos = todos[dayKey(day)] ?? const [];
    final dayRoutines = routines.where((r) => isRoutineOn(r, day));
    return (
      done: dayTodos.where((t) => t['done'] == true).length +
          dayRoutines.where((r) => isRoutineDone(r, day)).length,
      total: dayTodos.length + dayRoutines.length,
    );
  }

  /// 하루 할 일을 모두 끝낸 날이 며칠 이어졌는지.
  /// 오늘을 아직 못 끝냈다면 어제까지의 기록을 유지하고, 할 일이 없는 날은 건너뛴다.
  static int dayStreak(
    DateTime today,
    Map<String, List<Item>> todos,
    List<Item> routines,
  ) {
    int streak = 0;
    for (int i = 0; i < 365; i++) {
      final day = DateTime(today.year, today.month, today.day - i);
      final p = progressOf(day, todos, routines);
      if (p.total == 0) continue;
      if (p.done == p.total) {
        streak++;
      } else if (i > 0) {
        break;
      }
    }
    return streak;
  }

  /// 루틴 하나의 현재/최대 연속 횟수. 오늘 아직 안 한 것은 끊긴 것으로 보지 않는다.
  static ({int current, int max}) routineStreak(Item routine, DateTime today) {
    int? current;
    int run = 0;
    int max = 0;
    for (int i = 0; i < 365; i++) {
      final day = DateTime(today.year, today.month, today.day - i);
      if (!isRoutineOn(routine, day)) continue;
      if (isRoutineDone(routine, day)) {
        run++;
        if (run > max) max = run;
      } else if (i > 0) {
        current ??= run;
        run = 0;
      }
    }
    return (current: current ?? run, max: max);
  }

  // ── 할 일 쓰기 ──

  static void _updateTodos(DateTime day, void Function(List<Item>) change) {
    final key = dayKey(day);
    final data = allTodos();
    final before = (data[key] ?? []).map(Item.from).toList();
    final list = data[key] ?? <Item>[];
    change(list);
    if (list.isEmpty) {
      data.remove(key);
    } else {
      data[key] = list;
    }
    _box.put('todos', data);
    WidgetService.syncWidget();

    // 알림 번호가 순서로 정해지므로, 순서가 바뀔 때마다 그날 알림을 다시 맞춘다.
    final after = list.map(Item.from).toList();
    _queue(() async {
      for (int i = 0; i < before.length; i++) {
        if (_hasAlarm(before[i])) {
          await NotificationService.cancelNotification(
            NotificationService.generateId(key, i),
          );
        }
      }
      for (int i = 0; i < after.length; i++) {
        await _scheduleTodo(day, i, after[i]);
      }
      await NotificationService.refreshDailyNotifications();
    });
  }

  static Future<void> _scheduleTodo(DateTime day, int index, Item todo) async {
    if (!_hasAlarm(todo) || todo['done'] == true) return;
    final parts = (todo['time'] as String).split(':');
    await NotificationService.scheduleNotification(
      id: NotificationService.generateId(dayKey(day), index),
      title: todo['title'] ?? '',
      time: todo['time'],
      notifyBefore: todo['notifyBefore'],
      scheduledTime: DateTime(
        day.year,
        day.month,
        day.day,
        int.parse(parts[0]),
        int.parse(parts[1]),
      ).subtract(Duration(minutes: todo['notifyBefore'] as int)),
    );
  }

  static void addTodo(DateTime day, Item todo) =>
      _updateTodos(day, (list) => list.add({...todo, 'done': false}));

  static void editTodo(DateTime day, int index, Item changes) =>
      _updateTodos(day, (list) {
        if (index < list.length) list[index].addAll(changes);
      });

  static void toggleTodo(DateTime day, int index) => _updateTodos(day, (list) {
        if (index < list.length) {
          list[index]['done'] = list[index]['done'] != true;
        }
      });

  /// 삭제한 할 일을 돌려준다. 되돌리기에는 [insertTodo]를 쓴다.
  static Item? removeTodo(DateTime day, int index) {
    Item? removed;
    _updateTodos(day, (list) {
      if (index < list.length) removed = list.removeAt(index);
    });
    return removed;
  }

  static void insertTodo(DateTime day, int index, Item todo) => _updateTodos(
        day,
        (list) => list.insert(index.clamp(0, list.length), todo),
      );

  static void reorderTodo(DateTime day, int oldIndex, int newIndex) {
    if (oldIndex < newIndex) newIndex--;
    if (oldIndex == newIndex) return;
    _updateTodos(
      day,
      (list) => list.insert(newIndex, list.removeAt(oldIndex)),
    );
  }

  // ── 루틴 쓰기 ──

  static void _saveRoutines(List<Item> routines) {
    _box.put('routines', routines);
    WidgetService.syncWidget();
    _queue(NotificationService.refreshDailyNotifications);
  }

  static void addRoutine(Item routine) {
    final created = {
      ...routine,
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'completions': <String, dynamic>{},
    };
    _saveRoutines(allRoutines()..add(created));
    _queue(() => _scheduleRoutine(created));
  }

  static void editRoutine(String id, Item changes) {
    final routines = allRoutines();
    final i = routines.indexWhere((r) => '${r['id']}' == id);
    if (i == -1) return;
    final before = routines[i];
    final after = Item.from({...before, ...changes});
    routines[i] = after;
    _saveRoutines(routines);
    _queue(() async {
      await _cancelRoutine(before);
      await _scheduleRoutine(after);
    });
  }

  static void toggleRoutine(String id, DateTime day) {
    final routines = allRoutines();
    final i = routines.indexWhere((r) => '${r['id']}' == id);
    if (i == -1) return;
    routines[i]['completions'] = Item.from(routines[i]['completions'] ?? {})
      ..[dayKey(day)] = !isRoutineDone(routines[i], day);
    _saveRoutines(routines);
  }

  static ({int index, Item routine})? removeRoutine(String id) {
    final routines = allRoutines();
    final i = routines.indexWhere((r) => '${r['id']}' == id);
    if (i == -1) return null;
    final removed = routines.removeAt(i);
    _saveRoutines(routines);
    _queue(() => _cancelRoutine(removed));
    return (index: i, routine: removed);
  }

  static void insertRoutine(int index, Item routine) {
    final routines = allRoutines();
    routines.insert(index.clamp(0, routines.length), routine);
    _saveRoutines(routines);
    _queue(() => _scheduleRoutine(routine));
  }

  static void reorderRoutine(DateTime day, int oldIndex, int newIndex) {
    if (oldIndex < newIndex) newIndex--;
    if (oldIndex == newIndex) return;
    final shown = routinesFor(day);
    if (oldIndex >= shown.length || newIndex >= shown.length) return;
    final routines = allRoutines();
    final from = routines.indexWhere((r) => r['id'] == shown[oldIndex]['id']);
    final to = routines.indexWhere((r) => r['id'] == shown[newIndex]['id']);
    routines.insert(to, routines.removeAt(from));
    _saveRoutines(routines);
  }

  // ── 알림 ──

  static bool _hasAlarm(Item item) =>
      item['time'] != null && item['notifyBefore'] != null;

  static Future<void> _pending = Future.value();

  /// 취소와 예약이 섞이지 않도록 순서대로 실행한다.
  static void _queue(Future<void> Function() job) {
    _pending = _pending.then((_) => job()).catchError((Object e) {
      debugPrint('알림 갱신 오류: $e');
    });
  }

  @visibleForTesting
  static Future<void> get pendingNotifications => _pending;

  static Future<void> _scheduleRoutine(Item routine) async {
    if (!_hasAlarm(routine)) return;
    final id = '${routine['id']}';
    final daily = routine['type'] == 'daily';
    final weekdays =
        daily ? <int?>[null] : List<int?>.from(routine['days'] ?? []);
    for (final weekday in weekdays) {
      await NotificationService.scheduleRoutineNotification(
        id: NotificationService.generateRoutineId(
          weekday == null ? id : '${id}_$weekday',
        ),
        title: routine['title'] ?? '',
        time: routine['time'],
        notifyBefore: routine['notifyBefore'],
        type: daily ? 'daily' : 'weekly',
        weekday: weekday,
      );
    }
  }

  static List<String> _routineAlarmKeys(Item routine) =>
      routine['type'] == 'daily'
          ? ['${routine['id']}']
          : [for (final d in routine['days'] ?? []) '${routine['id']}_$d'];

  static Future<void> _cancelRoutine(Item routine) async {
    if (!_hasAlarm(routine)) return;
    for (final key in _routineAlarmKeys(routine)) {
      await NotificationService.cancelRoutineNotification(
        NotificationService.generateRoutineId(key),
      );
    }
  }

  /// 앱을 켤 때 예약된 알림을 저장된 내용과 맞춘다.
  /// 지운 항목의 남은 알림을 없애고, 예전 버전에서 예약하지 못한 알림을 다시 예약한다.
  static void resyncNotifications() => _queue(() async {
        final todos = allTodos();
        final routines = allRoutines();
        await NotificationService.cancelStaleReminders({
          for (final e in todos.entries)
            for (int i = 0; i < e.value.length; i++)
              if (_hasAlarm(e.value[i]) && e.value[i]['done'] != true)
                NotificationService.generateId(e.key, i),
          for (final r in routines)
            if (_hasAlarm(r))
              for (final key in _routineAlarmKeys(r))
                NotificationService.generateRoutineId(key),
        });
        for (final e in todos.entries) {
          if (e.key.compareTo(dayKey(today)) < 0) continue;
          for (int i = 0; i < e.value.length; i++) {
            await _scheduleTodo(DateTime.parse(e.key), i, e.value[i]);
          }
        }
        for (final routine in routines) {
          await _scheduleRoutine(routine);
        }
        await GoalStore.scheduleAll();
      });
}
