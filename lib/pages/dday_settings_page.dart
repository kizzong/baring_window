import 'package:baring_windows/theme/app_tokens.dart';
import 'package:baring_windows/services/goal_store.dart';
import 'package:baring_windows/services/planner_store.dart';
import 'package:baring_windows/widgets/app_snackbar.dart';
import 'package:baring_windows/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 삭제한 목표. 홈에서 되돌리기를 보여줄 때 쓴다.
typedef DeletedGoal = ({int index, Goal goal});

class DDaySettingsPage extends StatefulWidget {
  final int? editingIndex; // null = 새 목표 추가
  const DDaySettingsPage({super.key, this.editingIndex});

  @override
  State<DDaySettingsPage> createState() => _DDaySettingsPageState();
}

class _DDaySettingsPageState extends State<DDaySettingsPage> {
  final _titleController = TextEditingController();
  String? _titleError;

  DateTime startDate = PlannerStore.today;
  DateTime targetDate = PlannerStore.today.add(const Duration(days: 30));

  int selectedPreset = 0;

  bool milestoneNotificationEnabled = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  // 저장된 데이터 불러오기 함수
  void _loadData() {
    final idx = widget.editingIndex;
    if (idx == null) return; // 새 목표: 기본값 유지

    final cards = GoalStore.all();
    if (idx >= cards.length) return;

    final eventData = cards[idx];
    setState(() {
      _titleController.text = eventData["title"] ?? "";
      startDate = DateTime.parse(eventData["startDate"]);
      targetDate = DateTime.parse(eventData["targetDate"]);
      final preset = eventData["selectedPreset"] ?? 0;
      selectedPreset = (preset >= 0 && preset < presets.length) ? preset : 0;

      // 알림 설정 로드
      milestoneNotificationEnabled = eventData["milestoneNotificationEnabled"] ?? false;
    });
  }

  /// 홈으로 돌아가면 되돌리기가 나온다.
  Future<void> _deleteCard() async {
    final index = widget.editingIndex!;
    final navigator = Navigator.of(context);
    final goal = await GoalStore.removeAt(index);
    if (!mounted) return;
    navigator.pop<DeletedGoal>(
      goal == null ? null : (index: index, goal: goal),
    );
  }

  Future<void> _save() async {
    final name = _titleController.text.trim();
    if (name.isEmpty) {
      setState(() => _titleError = '목표 이름을 입력해 주세요');
      return;
    }
    if (_dateOrderWrong) {
      showAppSnackBar(context, '목표일은 시작일과 같거나 뒤여야 해요', isError: true);
      return;
    }
    final navigator = Navigator.of(context);
    await GoalStore.save({
      "title": name,
      "startDate": startDate.toIso8601String(),
      "targetDate": targetDate.toIso8601String(),
      "selectedPreset": selectedPreset,
      "milestoneNotificationEnabled": milestoneNotificationEnabled,
      "milestoneNotificationHour": 9,
      "milestoneNotificationMinute": 0,
    }, index: widget.editingIndex);
    if (mounted) navigator.pop();
  }

  bool get _dateOrderWrong => PlannerStore.dateOnly(targetDate)
      .isBefore(PlannerStore.dateOnly(startDate));

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // 목표일은 시작일보다 앞선 날짜를 고를 수 없다.
    final first = isStart ? DateTime(2000) : PlannerStore.dateOnly(startDate);
    final current = isStart ? startDate : targetDate;
    final initial = current.isBefore(first) ? first : current;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: DateTime(2100),
      locale: const Locale('ko', 'KR'),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: isDark
                ? ColorScheme.dark(primary: c.primary, surface: c.scaffoldBg)
                : ColorScheme.light(primary: c.primary, surface: c.scaffoldBg),
          ),
          child: child!,
        );
      },
    );

    if (picked == null) return;

    setState(() {
      if (isStart) {
        startDate = picked;
        if (_dateOrderWrong) targetDate = picked;
      } else {
        targetDate = picked;
      }
    });
  }

  Future<void> _showDDayAlertInfo() async {
    final c = context.colors;
    await showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: c.scaffoldBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.xl),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.notifications_active_rounded,
                  color: c.primary,
                  size: 48,
                ),
                const SizedBox(height: 20),
                Text(
                  'D-day 알림',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: AppFont.title,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  '특정 D-day마다 알림을 받습니다',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: AppFont.body,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: c.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(
                      color: c.primary.withOpacity(0.3),
                    ),
                  ),
                  child: Text(
                    '"시험까지 10일 남았습니다!"',
                    style: TextStyle(
                      color: c.primary,
                      fontSize: AppFont.body,
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: TextButton.styleFrom(
                      backgroundColor: c.primary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                      ),
                    ),
                    child: Text(
                      '확인',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: AppFont.body,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final card = c.cardBg;

    final selected = presets[selectedPreset].colors;

    return Scaffold(
      backgroundColor: c.scaffoldBg,
      appBar: AppBar(
        backgroundColor: c.scaffoldBg,
        centerTitle: true,

        leading: IconButton(
          onPressed: () {
            Navigator.pop(context);
          },
          icon: Icon(Icons.chevron_left),
          color: c.primary,
        ),

        title: Text(
          widget.editingIndex == null ? '목표 추가' : '목표 수정',
          style: TextStyle(
            color: c.textPrimary,
            fontSize: AppFont.title,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _save,
            child: Text(
              "저장",
              style: TextStyle(
                color: c.primary,
                fontSize: AppFont.body,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),

      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        behavior: HitTestBehavior.translucent,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 18),

                // Event Details
                _SectionTitle(icon: Icons.calendar_today_rounded, title: '목표'),

                const SizedBox(height: 12),
                _GlassCard(
                  color: card,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _Label('목표 이름'),
                      const SizedBox(height: 8),
                      _InputBox(
                        child: TextField(
                          controller: _titleController,
                          maxLength: 30,
                          onChanged: (_) => setState(() => _titleError = null),
                          onTapOutside: (_) =>
                              FocusScope.of(context).unfocus(),
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: AppFont.body,
                          ),
                          decoration: InputDecoration(
                            hintText: '예: 자격증 합격',
                            hintStyle: TextStyle(color: c.subtle),
                            counterStyle: TextStyle(color: c.subtle),
                            errorText: _titleError,
                            errorStyle: TextStyle(color: c.danger),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const _Label('시작일'),
                                const SizedBox(height: 8),
                                _InputBox(
                                  onTap: () => _pickDate(isStart: true),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                        fmtDate(startDate),
                                        style: TextStyle(
                                          color: c.textPrimary,
                                          fontSize: AppFont.body,
                                        ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.calendar_month_rounded,
                                        color: c.subtle,
                                        size: 20,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const _Label('목표일'),
                                const SizedBox(height: 8),
                                _InputBox(
                                  onTap: () => _pickDate(isStart: false),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                        fmtDate(targetDate),
                                        style: TextStyle(
                                          color: c.textPrimary,
                                          fontSize: AppFont.body,
                                        ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.calendar_month_rounded,
                                        color: c.subtle,
                                        size: 20,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // D-day 알림
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'D-day 알림',
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: AppFont.body,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Switch(
                            value: milestoneNotificationEnabled,
                            onChanged: (v) async {
                              if (v) {
                                await _showDDayAlertInfo();
                                setState(() => milestoneNotificationEnabled = true);
                              } else {
                                setState(() => milestoneNotificationEnabled = false);
                              }
                            },
                            activeColor: Colors.white,
                            activeTrackColor: c.primary,
                            inactiveThumbColor: c.textPrimary.withOpacity(0.9),
                            inactiveTrackColor: c.textPrimary.withOpacity(0.20),
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),
                    ],
                  ),
                ),

                const SizedBox(height: 26),

                Row(
                  children: [
                    _SectionTitle(icon: Icons.palette_rounded, title: '색상'),
                    SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: c.textPrimary.withOpacity(0.05),
                        // color: colo,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Text(
                        'Premium',
                        style: TextStyle(
                          color: c.primary,
                          fontSize: AppFont.label,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ],
                ),

                // Card Design
                const SizedBox(height: 12),
                EventCard(
                  title: _titleController.text,
                  startDate: startDate,
                  targetDate: targetDate,
                  gradient: selected,
                ),
                const SizedBox(height: 18),
                const _Label('색상 선택'),
                const SizedBox(height: 10),

                SizedBox(
                  height: 100,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (int i = 0; i < presets.length; i++) ...[
                        _PresetTile(
                          name: presets[i].name,
                          colors: presets[i].colors,
                          selected: selectedPreset == i,
                          onTap: () => setState(() => selectedPreset = i),
                        ),
                        const SizedBox(width: 14),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                // Delete button
                if (widget.editingIndex != null)
                  _DangerButton(text: '목표 삭제', onTap: _deleteCard),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final presets = const [
  _Preset('하늘', [Color(0xFF2D86FF), Color(0xFF1B5CFF)]),
  _Preset('Deep Sea', [Color(0xFF0E2A68), Color(0xFF245BFF)]),
  _Preset('빨강', [Color(0xFFFF512F), Color(0xFFDD2476)]),
  _Preset('핑크', [Color(0xFFFF7EB3), Color(0xFFFF758C)]),
  _Preset('Aurora', [Color(0xFF8A2BE2), Color(0xFFFF3D8D)]),
  _Preset('Sunset', [Color(0xFFFF8A00), Color(0xFFFF3D5A)]),
  _Preset('오렌지', [Color(0xFFFF9A5A), Color(0xFFFF5E62)]),
  _Preset('초록', [Color(0xFF34D399), Color(0xFF059669)]),
  _Preset('검정', [Color(0xFF2C2F4A), Color(0xFF1A1C2C)]),
  _Preset('Midnight', [Color(0xFF1B2430), Color(0xFF0F141B)]),
];

// 날짜 커스텀 포맷
String fmtDate(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}/${two(d.month)}/${two(d.day)}';
}

class _Preset {
  final String name;
  final List<Color> colors;
  const _Preset(this.name, this.colors);
}

class _SectionTitle extends StatelessWidget {
  final IconData icon;
  final String title;
  const _SectionTitle({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        Icon(icon, color: c.primary, size: 22),
        const SizedBox(width: 10),
        Text(
          title,
          style: TextStyle(
            color: c.textPrimary,
            fontSize: AppFont.title,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Text(
      text,
      style: TextStyle(
        color: c.subtle,
        fontSize: AppFont.caption,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
      ),
    );
  }
}

class _GlassCard extends StatelessWidget {
  final Widget child;
  final Color color;
  const _GlassCard({required this.child, required this.color});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.cardBg.withOpacity(0.92),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: c.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 28,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: child,
    );
  }
}

// 입력창 디자인
class _InputBox extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  const _InputBox({required this.child, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: c.inputBg,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: c.borderColor),
        ),
        child: child,
      ),
    );
  }
}

// 색상 선택창 디자인
class _PresetTile extends StatelessWidget {
  final String name;
  final List<Color> colors;
  final bool selected;
  final VoidCallback onTap;

  const _PresetTile({
    required this.name,
    required this.colors,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Column(
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: colors,
              ),
              border: Border.all(
                color: selected ? c.primary : Colors.transparent,
                width: 2.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 18,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: selected
                ? const Center(
                    child: Icon(Icons.check, color: Colors.white, size: 24),
                  )
                : null,
          ),
          const SizedBox(height: 8),
          Text(
            name,
            style: TextStyle(
              color: selected ? c.primary : c.subtle,
              fontSize: AppFont.caption,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// 빨간 버튼 디자인
class _DangerButton extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  const _DangerButton({required this.text, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Container(
        height: 58,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          color: c.inputBg,
          border: Border.all(color: c.danger.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.delete_outline_rounded, color: c.danger),
            SizedBox(width: 10),
            Text(
              text,
              style: TextStyle(
                color: c.danger,
                fontSize: AppFont.body,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// 이벤트 카드 디자인
class EventCard extends StatefulWidget {
  final String title; // "전기기사"
  final DateTime startDate; // "2024-02-03"
  final DateTime targetDate; // "2024-12-25"
  final List<Color> gradient; // [Color(0xFF667EEA), Color(0xFF64B6FF)]  / 색상 선택
  final VoidCallback? onMoreTap;

  const EventCard({
    super.key,
    required this.title,
    required this.startDate,
    required this.targetDate,
    required this.gradient,
    this.onMoreTap,
  });

  @override
  State<EventCard> createState() => _EventCardState();
}

class _EventCardState extends State<EventCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _progressAnim;

  @override
  void initState() {
    super.initState();
    final total = widget.targetDate.difference(widget.startDate).inDays;
    final done = DateTime.now().difference(widget.startDate).inDays;
    final target = total <= 0 ? 0.0 : (done / total).clamp(0.0, 1.0);

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _progressAnim = Tween<double>(begin: 0.0, end: target).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
    _animController.forward();
  }

  @override
  void didUpdateWidget(covariant EventCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.startDate != widget.startDate ||
        oldWidget.targetDate != widget.targetDate) {
      final total = widget.targetDate.difference(widget.startDate).inDays;
      final done = DateTime.now().difference(widget.startDate).inDays;
      final newTarget = total <= 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
      final oldValue = _progressAnim.value;
      _progressAnim = Tween<double>(begin: oldValue, end: newTarget).animate(
        CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
      );
      _animController
        ..reset()
        ..forward();
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String dDayText(DateTime targetDate) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final target = DateTime(
        targetDate.year,
        targetDate.month,
        targetDate.day,
      );

      final diff = target.difference(today).inDays;

      if (diff > 0) return 'D-$diff';
      if (diff == 0) return 'D-DAY';
      return '완료';
    }

    return GestureDetector(
      onTap: widget.onMoreTap,
      child: Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: widget.gradient,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 12),
          ),
        ],
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  widget.title.isEmpty ? '목표' : widget.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: AppFont.title,
                    fontWeight: FontWeight.w900,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                dDayText(widget.targetDate),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: AppFont.hero,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AnimatedBuilder(
            animation: _progressAnim,
            builder: (context, child) {
              final animPercent = (_progressAnim.value * 100).round();
              return Column(
                children: [
                  Row(
                    children: [
                      const Spacer(),
                      Text(
                        '$animPercent%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: AppFont.label,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: LinearProgressIndicator(
                      value: _progressAnim.value,
                      minHeight: 8,
                      backgroundColor: Colors.white.withOpacity(0.25),
                      valueColor: const AlwaysStoppedAnimation(Colors.white),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                fmtDate(widget.startDate),
                style: const TextStyle(color: Colors.white),
              ),
              const Spacer(),
              Text(
                fmtDate(widget.targetDate),
                style: const TextStyle(color: Colors.white),
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }
}
