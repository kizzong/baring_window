import 'package:baring_windows/services/widget_service.dart';
import 'package:baring_windows/theme/app_tokens.dart';
import 'package:baring_windows/services/planner_store.dart';
import 'package:baring_windows/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';

class AnalysisPage extends StatefulWidget {
  const AnalysisPage({super.key});

  @override
  State<AnalysisPage> createState() => _AnalysisPageState();
}

class _AnalysisPageState extends State<AnalysisPage>
    with SingleTickerProviderStateMixin {
  Box baringBox = Hive.box("baring");

  late final AnimationController _animController;
  late final Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _anim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _animController.forward();
    });
    // 옆 탭에서 완료 표시를 바꿔도 통계가 바로 맞도록 한다.
    _data.addListener(_onDataChanged);
  }

  late final Listenable _data = Listenable.merge([
    baringBox.listenable(keys: ['todos', 'routines']),
    WidgetService.dataVersion,
  ]);

  void _onDataChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _data.removeListener(_onDataChanged);
    _animController.dispose();
    super.dispose();
  }

  // ── 데이터 로드 ──

  Map<String, List<Item>> _getAllTodos() => PlannerStore.allTodos();

  List<Item> _getAllRoutines() => PlannerStore.allRoutines();

  String _dateKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  // ── 주간/월간 범위 ──

  List<DateTime> _weekDays(DateTime anchor) {
    final monday = anchor.subtract(Duration(days: anchor.weekday - 1));
    return List.generate(7, (i) => monday.add(Duration(days: i)));
  }

  // ── 주간/월간 바 차트 데이터 ──

  List<_BarData> _weeklyBarData() {
    final todos = _getAllTodos();
    final routines = _getAllRoutines();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = _weekDays(today);
    const labels = ['월', '화', '수', '목', '금', '토', '일'];

    return List.generate(7, (i) {
      final d = days[i];
      final p = PlannerStore.progressOf(d, todos, routines);
      return _BarData(
        label: labels[i],
        value: p.done.toDouble(),
        maxValue: p.total.toDouble(),
        isToday: _dateKey(d) == _dateKey(today),
      );
    });
  }

  // ── 스트릭 계산 ──

  List<_StreakData> _streakData() {
    final routines = _getAllRoutines();
    if (routines.isEmpty) return [];

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return routines.map((r) {
      final streak = PlannerStore.routineStreak(r, today);
      return _StreakData(
        title: r['title'] ?? '',
        current: streak.current,
        max: streak.max,
        completedKeys: {
          for (final e in Map.from(r['completions'] ?? {}).entries)
            if (e.value == true) e.key.toString(),
        },
        isActiveOn: (day) => PlannerStore.isRoutineOn(r, day),
      );
    }).toList()..sort((a, b) => b.current.compareTo(a.current));
  }

  // ── 빌드 ──

  DateTime _selectedMonth = DateTime.now();
  int _monthSlideDirection = 1; // 1: 오른쪽→왼쪽(다음달), -1: 왼쪽→오른쪽(이전달)

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final todos = _getAllTodos();
    final routines = _getAllRoutines();
    final hasData = todos.isNotEmpty || routines.isNotEmpty;

    return Scaffold(
      backgroundColor: c.scaffoldBg,
      body: SafeArea(
        child: hasData
            ? AnimatedBuilder(
                animation: _anim,
                builder: (context, _) {
                  final av = _anim.value;
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 12),
                        // 타이틀
                        Row(
                          children: [
                            Icon(
                              Icons.bar_chart,
                              color: c.textPrimary,
                              size: 24,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '분석',
                              style: TextStyle(
                                fontSize: AppFont.display,
                                fontWeight: FontWeight.w800,
                                color: c.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        // 1. 월별 통계 (히트맵)
                        _buildMonthlyHeatmap(c),
                        const SizedBox(height: 24),

                        // 2. 루틴 연속 기록
                        _buildStreaks(c),
                        const SizedBox(height: 24),

                        // 3. 이번 주 통계
                        _buildWeeklyStats(c, av),
                        const SizedBox(height: 40),
                      ],
                    ),
                  );
                },
              )
            : _buildEmptyState(c),
      ),
    );
  }

  // ── 빈 상태 ──

  Widget _buildEmptyState(AppColors c) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.bar_chart, size: 64, color: c.subtle.withOpacity(0.4)),
          const SizedBox(height: 16),
          Text(
            '아직 데이터가 없어요',
            style: TextStyle(
              fontSize: AppFont.title,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '할 일이나 루틴을 추가하면\n분석 결과를 볼 수 있어요',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: AppFont.label, color: c.textSecondary),
          ),
        ],
      ),
    );
  }

  // ── 3. 이번 주 통계 ──

  Widget _buildWeeklyStats(AppColors c, double animValue) {
    final bars = _weeklyBarData();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(c, '이번 주 통계'),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: c.cardBg,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: c.borderColor),
          ),
          child: _BarChart(
            key: const ValueKey('weekly'),
            bars: bars,
            colors: c,
            animValue: animValue,
          ),
        ),
      ],
    );
  }

  // ── 4. 연속 기록 ──

  Widget _buildStreaks(AppColors c) {
    final streaks = _streakData();
    if (streaks.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(c, '연속 기록'),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: c.cardBg,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: c.borderColor),
          ),
          child: Column(
            children: streaks.asMap().entries.map((entry) {
              final s = entry.value;
              final isLast = entry.key == streaks.length - 1;
              return Padding(
                padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
                child: GestureDetector(
                  onTap: () => _showRoutineHistorySheet(s),
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.local_fire_department,
                        size: 22,
                        color: s.current > 0
                            ? c.streak
                            : c.subtle,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          s.title,
                          style: TextStyle(
                            fontSize: AppFont.label,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${s.current}일 연속',
                            style: TextStyle(
                              fontSize: AppFont.label,
                              fontWeight: FontWeight.w800,
                              color: s.current > 0
                                  ? c.streak
                                  : c.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '최대 ${s.max}일',
                            style: TextStyle(
                              fontSize: AppFont.caption,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 6),
                      Icon(Icons.chevron_right, size: 18, color: c.subtle),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  void _showRoutineHistorySheet(_StreakData s) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final sheetC = ctx.colors;

        // 최근 30일
        final days = List.generate(
          30,
          (i) => today.subtract(Duration(days: 29 - i)),
        );

        // 30일 중 활성 날짜만 기준으로 달성률 계산
        final activeDays = days
            .where(s.isActiveOn)
            .toList();
        final doneDays = activeDays
            .where((d) => s.completedKeys.contains(_dateKey(d)))
            .length;
        final rate = activeDays.isEmpty ? 0.0 : doneDays / activeDays.length;
        final percent = (rate * 100).round();

        // 달성률에 따른 색상
        Color rateColor;
        if (percent >= 80) {
          rateColor = sheetC.success;
        } else if (percent >= 50) {
          rateColor = sheetC.warning;
        } else if (percent > 0) {
          rateColor = sheetC.streak;
        } else {
          rateColor = sheetC.subtle;
        }

        // 주 단위로 묶기 (월요일 시작)
        final startDay = days.first;
        final int padFront = (startDay.weekday - 1) % 7;
        final List<DateTime?> cells = [...List.filled(padFront, null), ...days];
        while (cells.length % 7 != 0) {
          cells.add(null);
        }

        final weeks = <List<DateTime?>>[];
        for (int i = 0; i < cells.length; i += 7) {
          weeks.add(cells.sublist(i, i + 7));
        }

        final dayLabels = ['월', '화', '수', '목', '금', '토', '일'];

        return Container(
          decoration: BoxDecoration(
            color: sheetC.cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 핸들
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: sheetC.subtle.withOpacity(0.4),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // 제목
              Row(
                children: [
                  Icon(
                    Icons.local_fire_department,
                    size: 22,
                    color: s.current > 0
                        ? sheetC.streak
                        : sheetC.subtle,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.title,
                      style: TextStyle(
                        fontSize: AppFont.body,
                        fontWeight: FontWeight.w800,
                        color: sheetC.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // 칩 통계
              Row(
                children: [
                  _chipStat(
                    sheetC,
                    '현재',
                    '${s.current}일 연속',
                    s.current > 0
                        ? sheetC.streak
                        : sheetC.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  _chipStat(sheetC, '최대', '${s.max}일', sheetC.primary),
                ],
              ),
              const SizedBox(height: 16),
              // 30일 달성률 카드
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: sheetC.scaffoldBg,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '최근 30일',
                          style: TextStyle(
                            fontSize: AppFont.caption,
                            color: sheetC.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '$doneDays',
                          style: TextStyle(
                            fontSize: AppFont.display,
                            fontWeight: FontWeight.w900,
                            color: rateColor,
                          ),
                        ),
                        Text(
                          ' / ${activeDays.length}일',
                          style: TextStyle(
                            fontSize: AppFont.body,
                            fontWeight: FontWeight.w600,
                            color: sheetC.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '$percent%',
                          style: TextStyle(
                            fontSize: AppFont.body,
                            fontWeight: FontWeight.w800,
                            color: rateColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: LinearProgressIndicator(
                        value: rate,
                        minHeight: 8,
                        backgroundColor: sheetC.borderColor,
                        valueColor: AlwaysStoppedAnimation(rateColor),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // 요일 헤더
              Row(
                children: dayLabels
                    .map(
                      (d) => Expanded(
                        child: Center(
                          child: Text(
                            d,
                            style: TextStyle(
                              fontSize: AppFont.caption,
                              fontWeight: FontWeight.w600,
                              color: sheetC.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 6),
              // 달력 그리드
              ...weeks.map(
                (week) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: week.map((day) {
                      if (day == null) {
                        return const Expanded(child: SizedBox(height: 34));
                      }
                      final key = _dateKey(day);
                      final isActive = s.isActiveOn(day);
                      final isDone = s.completedKeys.contains(key);
                      final isToday = day == today;

                      Color bgColor;
                      Color textColor;
                      if (isDone) {
                        bgColor = sheetC.streak;
                        textColor = Colors.white;
                      } else if (isActive) {
                        bgColor = sheetC.borderColor;
                        textColor = sheetC.textSecondary;
                      } else {
                        bgColor = Colors.transparent;
                        textColor = sheetC.subtle.withOpacity(0.3);
                      }

                      return Expanded(
                        child: Container(
                          height: 34,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: bgColor,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            border: isToday
                                ? Border.all(color: sheetC.primary, width: 1.5)
                                : null,
                          ),
                          child: Center(
                            child: Text(
                              '${day.day}',
                              style: TextStyle(
                                fontSize: AppFont.caption,
                                fontWeight: isDone
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: textColor,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // 범례
              Row(
                children: [
                  _legendDot(sheetC.streak),
                  const SizedBox(width: 4),
                  Text(
                    '완료',
                    style: TextStyle(fontSize: AppFont.caption, color: sheetC.textSecondary),
                  ),
                  const SizedBox(width: 12),
                  _legendDot(sheetC.borderColor),
                  const SizedBox(width: 4),
                  Text(
                    '미완료',
                    style: TextStyle(fontSize: AppFont.caption, color: sheetC.textSecondary),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _chipStat(AppColors c, String label, String value, Color valueColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: c.scaffoldBg,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: TextStyle(fontSize: AppFont.caption, color: c.textSecondary)),
          const SizedBox(width: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: AppFont.label,
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, {Color? border}) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: border != null ? Border.all(color: border) : null,
      ),
    );
  }

  // ── 4. 월별 통계 (히트맵) ──

  void _moveMonth(int offset) {
    setState(() {
      _monthSlideDirection = offset;
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + offset,
      );
    });
  }

  Widget _buildMonthlyHeatmap(AppColors c) {
    final todos = _getAllTodos();
    final routines = _getAllRoutines();

    final lastDay = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final isThisMonth =
        _selectedMonth.year == now.year && _selectedMonth.month == now.month;

    // 월의 모든 날짜 데이터 생성
    final List<Map<String, dynamic>> dayData = [];
    for (int day = 1; day <= lastDay.day; day++) {
      final date = DateTime(_selectedMonth.year, _selectedMonth.month, day);
      final isFuture = date.isAfter(today);

      if (isFuture) {
        dayData.add({
          'day': day,
          'rate': 0.0,
          'completed': 0,
          'total': 0,
          'isFuture': true,
          'isToday': false,
        });
      } else {
        final (done: completed, :total) =
            PlannerStore.progressOf(date, todos, routines);
        final rate = total > 0 ? completed / total : 0.0;

        dayData.add({
          'day': day,
          'rate': rate,
          'completed': completed,
          'total': total,
          'isFuture': false,
          'isToday': _dateKey(date) == _dateKey(today),
        });
      }
    }

    // 월 통계
    int monthCompleted = 0;
    int monthTotal = 0;
    for (final d in dayData) {
      if (!d['isFuture']) {
        monthCompleted += d['completed'] as int;
        monthTotal += d['total'] as int;
      }
    }
    final monthRate = monthTotal > 0
        ? (monthCompleted / monthTotal * 100).round()
        : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _sectionTitle(c, '월별 통계'),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: '이전 달',
                  onPressed: () => _moveMonth(-1),
                  color: c.textPrimary,
                  icon: const Icon(Icons.chevron_left),
                ),
                Text(
                  '${_selectedMonth.year}년 ${_selectedMonth.month}월',
                  style: TextStyle(
                    fontSize: AppFont.body,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                  ),
                ),
                IconButton(
                  tooltip: '다음 달',
                  onPressed: isThisMonth ? null : () => _moveMonth(1),
                  color: c.textPrimary,
                  disabledColor: c.subtle.withValues(alpha: 0.4),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 4),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) {
            final isNewChild =
                child.key ==
                ValueKey('${_selectedMonth.year}-${_selectedMonth.month}');
            final offset = Tween<Offset>(
              begin: Offset(
                isNewChild
                    ? _monthSlideDirection * 0.15
                    : -_monthSlideDirection * 0.15,
                0,
              ),
              end: Offset.zero,
            ).animate(animation);
            return SlideTransition(
              position: offset,
              child: FadeTransition(opacity: animation, child: child),
            );
          },
          child: Container(
            key: ValueKey('${_selectedMonth.year}-${_selectedMonth.month}'),
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: c.cardBg,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: c.borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 월 요약
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: c.scaffoldBg,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(
                        children: [
                          Text(
                            '$monthRate%',
                            style: TextStyle(
                              fontSize: AppFont.display,
                              fontWeight: FontWeight.w900,
                              color: monthRate >= 70
                                  ? c.success
                                  : monthRate >= 40
                                  ? c.warning
                                  : c.danger,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '완료율',
                            style: TextStyle(
                              fontSize: AppFont.caption,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      Container(width: 1, height: 40, color: c.borderColor),
                      Column(
                        children: [
                          Text(
                            '$monthCompleted',
                            style: TextStyle(
                              fontSize: AppFont.display,
                              fontWeight: FontWeight.w900,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '완료',
                            style: TextStyle(
                              fontSize: AppFont.caption,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      Container(width: 1, height: 40, color: c.borderColor),
                      Column(
                        children: [
                          Text(
                            '$monthTotal',
                            style: TextStyle(
                              fontSize: AppFont.display,
                              fontWeight: FontWeight.w900,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '전체',
                            style: TextStyle(
                              fontSize: AppFont.caption,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                // 히트맵 그리드
                _buildHeatmapGrid(c, dayData),
                const SizedBox(height: 12),
                // 범례
                _buildHeatmapLegend(c),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeatmapGrid(AppColors c, List<Map<String, dynamic>> dayData) {
    // 월요일부터 시작하는 주 단위로 맞춘다.
    final cells = <Map<String, dynamic>?>[
      ...List.filled(
        DateTime(_selectedMonth.year, _selectedMonth.month).weekday - 1,
        null,
      ),
      ...dayData,
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    return Column(
      children: [
        Row(
          children: [
            for (final name in PlannerStore.dayNames)
              Expanded(
                child: Center(
                  child: Text(
                    name,
                    style: TextStyle(
                      fontSize: AppFont.caption,
                      fontWeight: FontWeight.w600,
                      color: c.textSecondary,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (int i = 0; i < cells.length; i += 7)
          Row(
            children: [
              for (final d in cells.sublist(i, i + 7))
                Expanded(
                  child: d == null
                      ? const SizedBox.shrink()
                      : _heatmapCell(c, d),
                ),
            ],
          ),
      ],
    );
  }

  static const _heatmapLevels = [0.15, 0.3, 0.5, 0.75, 1.0];

  Widget _heatmapCell(AppColors c, Map<String, dynamic> d) {
    final rate = d['rate'] as double;
    final isToday = d['isToday'] as bool;
    final noItems = d['isFuture'] as bool || d['total'] == 0;

    final Color cell;
    if (noItems) {
      cell = c.subtle.withValues(alpha: 0.08);
    } else if (rate == 0) {
      cell = c.subtle.withValues(alpha: 0.3);
    } else {
      final level = rate >= 0.9
          ? 4
          : rate >= 0.7
          ? 3
          : rate >= 0.5
          ? 2
          : rate >= 0.3
          ? 1
          : 0;
      cell = c.success.withValues(alpha: _heatmapLevels[level]);
    }
    final painted = Color.alphaBlend(cell, c.cardBg);

    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: painted,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: isToday ? Border.all(color: c.primary, width: 2) : null,
        ),
        alignment: Alignment.center,
        child: Text(
          '${d['day']}',
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: AppFont.caption,
            fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
            color: noItems
                ? c.subtle
                : painted.computeLuminance() > 0.18
                ? const Color(0xFF0B1623)
                : Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildHeatmapLegend(AppColors c) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text('적음', style: TextStyle(fontSize: AppFont.caption, color: c.textSecondary)),
        const SizedBox(width: 6),
        for (final level in _heatmapLevels)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1.5),
            child: _heatmapLegendBox(c, c.success.withValues(alpha: level)),
          ),
        const SizedBox(width: 6),
        Text('많음', style: TextStyle(fontSize: AppFont.caption, color: c.textSecondary)),
      ],
    );
  }

  Widget _heatmapLegendBox(AppColors c, Color color) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
    );
  }

  // ── 공통 위젯 ──

  static const _helpTexts = {
    '연속 기록':
        '각 루틴의 연속 완료 기록을 보여줘요.\n\n'
        '현재 연속: 끊기지 않고 완료한 일수예요. 오늘 아직 안 했어도 어제까지의 기록은 유지돼요.\n\n'
        '최대 연속: 최근 1년 내 가장 긴 연속 완료 기록이에요.\n\n'
        '주간 루틴은 해당 요일만 카운트해요.\n\n'
        '🔥 아이콘은 현재 연속 중인 루틴을 나타내요.',
    '이번 주 통계':
        '이번 주 월~일, 요일별 완료 수를 바 차트로 보여줘요.\n\n'
        '오늘은 파란색으로 강조돼요.\n\n'
        '예) 화요일에 할 일 2개 + 루틴 1개 = 전체 3개\n'
        '그중 1개 완료 → 숫자 "1", 바가 1/3만큼 채워져요.\n\n'
        '회색 바 = 전체 수 (할 일+루틴)\n'
        '파란 바 = 완료 수',
    '월별 통계':
        '선택한 달의 일별 완료 현황을 히트맵으로 보여줘요.\n\n'
        '각 칸은 하루를 나타내고, 색이 진할수록 완료율이 높아요.\n\n'
        '색상 기준:\n'
        '• 진한 초록 (90%+)\n'
        '• 중간 초록 (70%+)\n'
        '• 연한 초록 (50%+)\n'
        '• 아주 연한 초록 (30%+)\n'
        '• 거의 없음 (30% 미만)\n'
        '• 회색 (0% 완료)\n\n'
        '좌우 화살표로 월을 변경할 수 있어요.',
  };

  void _showHelpDialog(AppColors c, String title) {
    final description = _helpTexts[title] ?? '';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.dialogBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
        title: Row(
          children: [
            Icon(Icons.help_outline, size: 22, color: c.primary),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                color: c.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: AppFont.title,
              ),
            ),
          ],
        ),
        content: Text(
          description,
          style: TextStyle(color: c.textSecondary, fontSize: AppFont.label, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              '확인',
              style: TextStyle(color: c.primary, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(AppColors c, String title) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: AppFont.title,
            fontWeight: FontWeight.w800,
            color: c.textPrimary,
          ),
        ),
        const SizedBox(width: 6),
        GestureDetector(
          onTap: () => _showHelpDialog(c, title),
          child: Icon(Icons.help_outline, size: 18, color: c.subtle),
        ),
      ],
    );
  }
}

// ── 커스텀 바 차트 위젯 ──

class _BarChart extends StatelessWidget {
  final List<_BarData> bars;
  final AppColors colors;
  final double animValue;

  const _BarChart({
    super.key,
    required this.bars,
    required this.colors,
    this.animValue = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final maxVal = bars.fold<double>(
      0,
      (prev, b) => b.maxValue > prev ? b.maxValue : prev,
    );
    if (maxVal == 0) {
      return SizedBox(
        height: 140,
        child: Center(
          child: Text(
            '데이터가 없어요',
            style: TextStyle(color: colors.textSecondary, fontSize: AppFont.label),
          ),
        ),
      );
    }

    return SizedBox(
      height: 180,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: bars.map((b) {
          final totalHeight = maxVal > 0
              ? (b.maxValue / maxVal) * 100 * animValue
              : 0.0;
          final filledHeight = b.maxValue > 0
              ? (b.value / b.maxValue) * totalHeight
              : 0.0;

          return Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  '${b.value.toInt()}',
                  style: TextStyle(
                    fontSize: AppFont.caption,
                    fontWeight: FontWeight.w700,
                    color: b.isToday ? colors.primary : colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  height: totalHeight.clamp(4.0, 100.0),
                  width: 28,
                  decoration: BoxDecoration(
                    color: colors.textPrimary.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    height: filledHeight.clamp(0.0, 100.0),
                    width: 28,
                    decoration: BoxDecoration(
                      color: b.isToday
                          ? colors.primary
                          : colors.primary.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  b.label,
                  style: TextStyle(
                    fontSize: AppFont.caption,
                    fontWeight: b.isToday ? FontWeight.w800 : FontWeight.w600,
                    color: b.isToday ? colors.primary : colors.textSecondary,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ── 데이터 모델 ──

class _BarData {
  final String label;
  final double value;
  final double maxValue;
  final bool isToday;

  _BarData({
    required this.label,
    required this.value,
    required this.maxValue,
    this.isToday = false,
  });
}

class _StreakData {
  final String title;
  final int current;
  final int max;
  final Set<String> completedKeys; // 'yyyy-MM-dd' 형식
  final bool Function(DateTime day) isActiveOn; // 그날 해야 하는 루틴인지

  _StreakData({
    required this.title,
    required this.current,
    required this.max,
    required this.completedKeys,
    required this.isActiveOn,
  });
}
