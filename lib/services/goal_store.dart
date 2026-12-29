import 'package:baring_windows/services/notification_service.dart';
import 'package:baring_windows/services/widget_service.dart';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

typedef Goal = Map<String, dynamic>;

/// D-Day 목표 카드(eventCards)의 저장과 알림을 처리한다.
class GoalStore {
  static const maxGoals = 3;

  static Box get _box => Hive.box('baring');

  static List<Goal> all() {
    final raw = _box.get('eventCards');
    if (raw == null) return [];
    return (raw as List).map((e) => Goal.from(e)).toList();
  }

  /// eventCard(단일) → eventCards(리스트) 마이그레이션
  static void migrate() {
    final old = _box.get('eventCard');
    if (old != null && _box.get('eventCards') == null) {
      _box.put('eventCards', [Goal.from(old)]);
      _box.delete('eventCard');
    }
  }

  static Future<void> save(Goal goal, {int? index}) => _update((goals) {
        if (index != null && index < goals.length) {
          goals[index] = goal;
        } else {
          goals.add(goal);
        }
      });

  static Future<Goal?> removeAt(int index) async {
    Goal? removed;
    await _update((goals) {
      if (index < goals.length) removed = goals.removeAt(index);
    });
    return removed;
  }

  static Future<void> insert(int index, Goal goal) =>
      _update((goals) => goals.insert(index.clamp(0, goals.length), goal));

  static Future<void> reorder(int oldIndex, int newIndex) => _update((goals) {
        if (newIndex > oldIndex) newIndex--;
        goals.insert(newIndex, goals.removeAt(oldIndex));
      });

  static Future<void> _update(void Function(List<Goal>) change) async {
    final goals = all();
    final countBefore = goals.length;
    change(goals);
    await _box.put('eventCards', goals);
    WidgetService.updateWidget();

    // 알림 번호가 카드 순서로 정해지므로 모든 카드를 다시 맞춘다.
    try {
      for (int i = 0; i < countBefore || i < goals.length; i++) {
        await NotificationService.cancelDDayMilestoneNotifications(i);
        if (i >= goals.length) continue;
        await _schedule(i, goals[i]);
      }
    } catch (e) {
      debugPrint('D-Day 알림 갱신 오류: $e');
    }
  }

  static Future<void> _schedule(int index, Goal goal) async {
    if (goal['milestoneNotificationEnabled'] != true) return;
    await NotificationService.scheduleDDayMilestoneNotifications(
      cardIndex: index,
      title: goal['title'] ?? '',
      targetDate: DateTime.parse(goal['targetDate']),
      hour: goal['milestoneNotificationHour'] ?? 9,
      minute: goal['milestoneNotificationMinute'] ?? 0,
    );
  }

  /// 저장된 목표의 알림을 모두 다시 예약한다.
  static Future<void> scheduleAll() async {
    for (final (i, goal) in all().indexed) {
      await _schedule(i, goal);
    }
  }
}
