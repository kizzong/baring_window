import 'package:baring_windows/services/planner_store.dart';
import 'package:baring_windows/services/widget_service.dart';
import 'package:baring_windows/theme/app_colors.dart';
import 'package:baring_windows/theme/app_tokens.dart';
import 'package:baring_windows/widgets/add_item_button.dart';
import 'package:baring_windows/widgets/day_items.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

class TodoPage extends StatefulWidget {
  const TodoPage({super.key});

  @override
  State<TodoPage> createState() => _TodoPageState();
}

class _TodoPageState extends State<TodoPage> {
  static final _firstDay = DateTime.utc(2020, 1, 1);
  static final _lastDay = DateTime.utc(2100, 12, 31);

  late final Listenable _data = Listenable.merge([
    Hive.box('baring').listenable(keys: ['todos', 'routines']),
    WidgetService.dataVersion,
  ]);

  DateTime _focusedDay = PlannerStore.today;
  DateTime _selectedDay = PlannerStore.today;

  void _moveMonth(int offset) {
    final next = DateTime(_focusedDay.year, _focusedDay.month + offset);
    if (next.year < _firstDay.year || next.year > _lastDay.year) return;
    setState(() => _focusedDay = next);
  }

  void _goToday() => setState(() {
        _focusedDay = PlannerStore.today;
        _selectedDay = PlannerStore.today;
      });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final today = PlannerStore.today;
    final isPast = _selectedDay.isBefore(today);
    final onToday =
        isSameDay(_selectedDay, today) &&
        _focusedDay.year == today.year &&
        _focusedDay.month == today.month;

    return Scaffold(
      backgroundColor: c.scaffoldBg,
      floatingActionButton:
          isPast ? null : AddItemButton(day: () => _selectedDay),
      appBar: AppBar(
        backgroundColor: c.scaffoldBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        titleSpacing: 4,
        title: Row(
          children: [
            IconButton(
              tooltip: '이전 달',
              onPressed: () => _moveMonth(-1),
              icon: Icon(Icons.chevron_left, color: c.textPrimary, size: 28),
            ),
            Flexible(
              child: Text(
                DateFormat('yyyy년 M월').format(_focusedDay),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: AppFont.title,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            IconButton(
              tooltip: '다음 달',
              onPressed: () => _moveMonth(1),
              icon: Icon(Icons.chevron_right, color: c.textPrimary, size: 28),
            ),
          ],
        ),
        actions: [
          if (!onToday)
            TextButton(
              onPressed: _goToday,
              child: Text(
                '오늘',
                style: TextStyle(
                  color: c.primary,
                  fontSize: AppFont.body,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListenableBuilder(
        listenable: _data,
        builder: (context, _) {
          final todos = PlannerStore.allTodos();
          final routines = PlannerStore.allRoutines();
          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 96),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: _calendar(c, todos, routines),
                ),
                Divider(color: c.borderColor, height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DateFormat('M월 d일 (E)', 'ko').format(_selectedDay),
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: AppFont.title,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (isPast)
                        Text(
                          '지난 날은 완료 체크와 할 일 삭제만 할 수 있어요',
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: AppFont.caption,
                          ),
                        ),
                      const SizedBox(height: 12),
                      DayItems(day: _selectedDay),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _calendar(
    AppColors c,
    Map<String, List<Item>> todos,
    List<Item> routines,
  ) {
    Widget cell(BuildContext _, DateTime day, DateTime _) => _DayCell(
          day: day,
          selected: isSameDay(day, _selectedDay),
          today: isSameDay(day, PlannerStore.today),
          hasRoutine: routines.any((r) => PlannerStore.isRoutineOn(r, day)),
          hasTodo: todos[PlannerStore.dayKey(day)]?.isNotEmpty ?? false,
        );
    final weekday = TextStyle(
      color: c.textSecondary,
      fontSize: AppFont.caption,
      fontWeight: FontWeight.w600,
    );
    return TableCalendar(
      locale: 'ko_KR',
      headerVisible: false,
      rowHeight: 48,
      daysOfWeekHeight: 28,
      availableGestures: AvailableGestures.horizontalSwipe,
      firstDay: _firstDay,
      lastDay: _lastDay,
      focusedDay: _focusedDay,
      selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
      onDaySelected: (selected, focused) => setState(() {
        _selectedDay = PlannerStore.dateOnly(selected);
        _focusedDay = focused;
      }),
      onPageChanged: (focused) => setState(() => _focusedDay = focused),
      calendarStyle: const CalendarStyle(outsideDaysVisible: false),
      daysOfWeekStyle: DaysOfWeekStyle(
        weekdayStyle: weekday,
        weekendStyle: weekday,
      ),
      calendarBuilders: CalendarBuilders(
        defaultBuilder: cell,
        todayBuilder: cell,
        selectedBuilder: cell,
      ),
    );
  }
}

/// 날짜와 점만 보여주는 달력 칸. 초록 점은 루틴, 파란 점은 할 일.
class _DayCell extends StatelessWidget {
  final DateTime day;
  final bool selected;
  final bool today;
  final bool hasRoutine;
  final bool hasTodo;

  const _DayCell({
    required this.day,
    required this.selected,
    required this.today,
    required this.hasRoutine,
    required this.hasTodo,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final weekend = day.weekday >= DateTime.saturday;
    return Semantics(
      button: true,
      selected: selected,
      label: [
        DateFormat('M월 d일').format(day),
        if (today) '오늘',
        if (hasRoutine) '루틴 있음',
        if (hasTodo) '할 일 있음',
      ].join(', '),
      excludeSemantics: true,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected
                  ? c.primary
                  : today
                  ? c.primary.withValues(alpha: 0.15)
                  : null,
            ),
            child: Text(
              '${day.day}',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: selected
                    ? Colors.white
                    : today
                    ? c.primary
                    : weekend
                    ? c.textSecondary
                    : c.textPrimary,
                fontSize: AppFont.label,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 3),
          SizedBox(
            height: 6,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (hasRoutine) _dot(c.success),
                if (hasTodo) _dot(c.primary),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dot(Color color) => Container(
        width: 6,
        height: 6,
        margin: const EdgeInsets.symmetric(horizontal: 1.5),
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}
