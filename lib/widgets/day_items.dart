import 'package:baring_windows/services/planner_store.dart';
import 'package:baring_windows/theme/app_colors.dart';
import 'package:baring_windows/theme/app_tokens.dart';
import 'package:baring_windows/widgets/app_snackbar.dart';
import 'package:baring_windows/widgets/item_editor_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 하루의 루틴과 할 일 목록. 홈(오늘)과 달력(선택한 날)이 함께 쓴다.
/// 지난 날짜는 완료 체크와 할 일 삭제만 할 수 있다. 루틴 삭제는 모든 날짜에서
/// 사라지는 일이라 지난 날짜에서는 보여주지 않는다.
class DayItems extends StatelessWidget {
  final DateTime day;

  /// 완료 상태를 바꾼 뒤 호출된다.
  final VoidCallback? onToggled;

  const DayItems({super.key, required this.day, this.onToggled});

  @override
  Widget build(BuildContext context) {
    final routines = PlannerStore.routinesFor(day);
    final todos = PlannerStore.todosFor(day);
    final isPast = PlannerStore.dateOnly(day).isBefore(PlannerStore.today);

    if (routines.isEmpty && todos.isEmpty) {
      return _Empty(day: day, isPast: isPast);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (routines.isNotEmpty) ...[
          _Header(
            icon: Icons.repeat_rounded,
            color: context.colors.success,
            title: '루틴',
            done: routines
                .where((r) => PlannerStore.isRoutineDone(r, day))
                .length,
            total: routines.length,
          ),
          _list(
            count: routines.length,
            isPast: isPast,
            onReorder: (a, b) => PlannerStore.reorderRoutine(day, a, b),
            itemBuilder: (i) {
              final routine = routines[i];
              final id = '${routine['id']}';
              return _ItemRow(
                key: ValueKey('routine_$id'),
                title: routine['title'] ?? '',
                subtitle: PlannerStore.routineSubtitle(routine),
                notifyBefore: routine['notifyBefore'] as int?,
                done: PlannerStore.isRoutineDone(routine, day),
                onToggle: () {
                  PlannerStore.toggleRoutine(id, day);
                  _afterToggle();
                },
                onEdit: isPast
                    ? null
                    : () => showItemEditor(context, day: day, routine: routine),
                onDelete: isPast
                    ? null
                    : () {
                        final removed = PlannerStore.removeRoutine(id);
                        if (removed == null) return;
                        showAppSnackBar(
                          context,
                          '"${routine['title']}" 루틴을 삭제했어요',
                          onUndo: () => PlannerStore.insertRoutine(
                            removed.index,
                            removed.routine,
                          ),
                        );
                      },
              );
            },
          ),
          if (todos.isNotEmpty) const SizedBox(height: 16),
        ],
        if (todos.isNotEmpty) ...[
          _Header(
            icon: Icons.task_alt_rounded,
            color: context.colors.primary,
            title: '할 일',
            done: todos.where((t) => t['done'] == true).length,
            total: todos.length,
          ),
          _list(
            count: todos.length,
            isPast: isPast,
            onReorder: (a, b) => PlannerStore.reorderTodo(day, a, b),
            itemBuilder: (i) {
              final todo = todos[i];
              return _ItemRow(
                key: ValueKey('todo_${todo['title']}_$i'),
                title: todo['title'] ?? '',
                subtitle: todo['time'] as String?,
                notifyBefore: todo['notifyBefore'] as int?,
                done: todo['done'] == true,
                onToggle: () {
                  PlannerStore.toggleTodo(day, i);
                  _afterToggle();
                },
                onEdit: isPast
                    ? null
                    : () => showItemEditor(context, day: day, todoIndex: i),
                onDelete: () {
                  final removed = PlannerStore.removeTodo(day, i);
                  if (removed == null) return;
                  showAppSnackBar(
                    context,
                    '"${todo['title']}" 할 일을 삭제했어요',
                    onUndo: () => PlannerStore.insertTodo(day, i, removed),
                  );
                },
              );
            },
          ),
        ],
      ],
    );
  }

  void _afterToggle() {
    HapticFeedback.lightImpact();
    onToggled?.call();
  }

  Widget _list({
    required int count,
    required bool isPast,
    required ReorderCallback onReorder,
    required Widget Function(int) itemBuilder,
  }) {
    if (isPast) {
      return Column(children: [for (int i = 0; i < count; i++) itemBuilder(i)]);
    }
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: count,
      onReorder: onReorder,
      proxyDecorator: (child, _, _) =>
          Material(color: Colors.transparent, child: child),
      itemBuilder: (_, i) => itemBuilder(i),
    );
  }
}

class _Header extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final int done;
  final int total;

  const _Header({
    required this.icon,
    required this.color,
    required this.title,
    required this.done,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              color: c.textPrimary,
              fontSize: AppFont.body,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$done/$total',
            style: TextStyle(
              color: c.textSecondary,
              fontSize: AppFont.label,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final int? notifyBefore;
  final bool done;
  final VoidCallback onToggle;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const _ItemRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.notifyBefore,
    required this.done,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.lg);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: c.borderColor),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onEdit,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Row(
              children: [
                _Check(label: title, done: done, onTap: onToggle),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: done ? c.textSecondary : c.textPrimary,
                            fontSize: AppFont.body,
                            fontWeight: FontWeight.w700,
                            decoration: done
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  subtitle!,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: c.textSecondary,
                                    fontSize: AppFont.caption,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (notifyBefore != null) ...[
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.notifications_active_outlined,
                                  size: 14,
                                  color: c.textSecondary,
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  notifyBefore! >= 60
                                      ? '${notifyBefore! ~/ 60}시간 전'
                                      : '$notifyBefore분 전',
                                  style: TextStyle(
                                    color: c.textSecondary,
                                    fontSize: AppFont.caption,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (onDelete == null)
                  const SizedBox(width: 16)
                else
                  IconButton(
                    tooltip: '삭제',
                    onPressed: onDelete,
                    constraints: const BoxConstraints(
                      minWidth: kMinTouch,
                      minHeight: kMinTouch,
                    ),
                    icon: Icon(Icons.close, size: 20, color: c.subtle),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Check extends StatelessWidget {
  final String label;
  final bool done;
  final VoidCallback onTap;

  const _Check({required this.label, required this.done, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      checked: done,
      label: '$label 완료',
      child: InkResponse(
        onTap: onTap,
        radius: kMinTouch / 2,
        child: SizedBox(
          width: kMinTouch + 4,
          height: kMinTouch,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: done ? c.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(
                  color: done
                      ? Colors.transparent
                      : c.subtle.withValues(alpha: 0.8),
                  width: 1.6,
                ),
              ),
              child: done
                  ? const Icon(Icons.check, size: 18, color: Colors.white)
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final DateTime day;
  final bool isPast;

  const _Empty({required this.day, required this.isPast});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: c.borderColor),
      ),
      child: Column(
        children: [
          Text(
            isPast ? '이날은 기록이 없어요' : '아직 할 일이 없어요',
            style: TextStyle(
              color: c.textSecondary,
              fontSize: AppFont.label,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (!isPast) ...[
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => showItemEditor(context, day: day),
              child: Text(
                '할 일이나 루틴 추가하기',
                style: TextStyle(
                  color: c.primary,
                  fontSize: AppFont.body,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
