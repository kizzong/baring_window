import 'dart:math';

import 'package:baring_windows/main.dart';
import 'package:baring_windows/pages/dday_settings_page.dart';
import 'package:baring_windows/services/feedback_service.dart';
import 'package:baring_windows/services/goal_store.dart';
import 'package:baring_windows/services/planner_store.dart';
import 'package:baring_windows/services/profile_photo.dart';
import 'package:baring_windows/services/widget_service.dart';
import 'package:baring_windows/theme/app_colors.dart';
import 'package:baring_windows/theme/app_tokens.dart';
import 'package:baring_windows/widgets/add_item_button.dart';
import 'package:baring_windows/widgets/app_snackbar.dart';
import 'package:baring_windows/widgets/day_items.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final Box _box = Hive.box('baring');
  late final Listenable _data = Listenable.merge([
    _box.listenable(
      keys: [
        'todos',
        'routines',
        'eventCards',
        'userName',
        ProfilePhoto.key,
        'reviewAsked',
        'usageDays',
      ],
    ),
    WidgetService.dataVersion,
  ]);

  @override
  void initState() {
    super.initState();
    GoalStore.migrate();
  }

  void _celebrateIfAllDone() {
    final today = PlannerStore.today;
    final p = PlannerStore.progressOf(
      today,
      PlannerStore.allTodos(),
      PlannerStore.allRoutines(),
    );
    if (p.total == 0 || p.done != p.total) return;

    final key = PlannerStore.dayKey(today);
    if (_box.get('lastCelebratedDate') == key) return;
    _box.put('lastCelebratedDate', key);

    HapticFeedback.mediumImpact();
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: '닫기',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (_, _, _) => _CelebrationDialog(colors: context.colors),
    );
  }

  Future<void> _openGoal({int? index}) async {
    final deleted = await Navigator.push<DeletedGoal>(
      context,
      PageRouteBuilder(
        pageBuilder: (_, _, _) => DDaySettingsPage(editingIndex: index),
        transitionsBuilder: (_, animation, _, child) => SlideTransition(
          position: animation.drive(
            Tween(
              begin: const Offset(0, 0.15),
              end: Offset.zero,
            ).chain(CurveTween(curve: Curves.easeOutCubic)),
          ),
          child: FadeTransition(opacity: animation, child: child),
        ),
        transitionDuration: const Duration(milliseconds: 350),
        reverseTransitionDuration: const Duration(milliseconds: 300),
      ),
    );
    if (deleted == null || !mounted) return;
    final title = deleted.goal['title'] as String? ?? '';
    showAppSnackBar(
      context,
      title.isEmpty ? '목표를 삭제했어요' : '"$title" 목표를 삭제했어요',
      onUndo: () => GoalStore.insert(deleted.index, deleted.goal),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.scaffoldBg,
      floatingActionButton: AddItemButton(day: () => PlannerStore.today),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _data,
          builder: (context, _) {
            final goals = GoalStore.all();
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _header(c),
                  const SizedBox(height: 16),
                  _TodayCard(
                    onTap: () => context
                        .findAncestorStateOfType<MainAppScreenState>()
                        ?.navigateToTab(2),
                  ),
                  const SizedBox(height: 12),
                  if (goals.isNotEmpty) _goalList(goals),
                  if (goals.length < GoalStore.maxGoals) _addGoalButton(c),
                  const SizedBox(height: 24),
                  Text(
                    '오늘 할 일',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: AppFont.title,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DayItems(
                    day: PlannerStore.today,
                    onToggled: _celebrateIfAllDone,
                  ),
                  if (FeedbackService.shouldAskReview) ...[
                    const SizedBox(height: 24),
                    const _ReviewCard(),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _header(AppColors c) {
    final name = _box.get('userName', defaultValue: '바링');
    final photo = ProfilePhoto.bytes;
    final placeholder = ColoredBox(
      color: c.borderColor,
      child: Icon(Icons.person, color: c.textSecondary, size: 24),
    );
    return Row(
      children: [
        ClipOval(
          child: SizedBox(
            width: 48,
            height: 48,
            child: photo == null
                ? placeholder
                : Image.memory(
                    photo,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => placeholder,
                  ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                DateFormat('M월 d일 EEEE', 'ko').format(DateTime.now()),
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: AppFont.label,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '$name 님',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: AppFont.title,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _goalList(List<Goal> goals) {
    return ReorderableListView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      onReorder: GoalStore.reorder,
      proxyDecorator: (child, _, _) =>
          Material(color: Colors.transparent, child: child),
      children: [
        for (final (i, goal) in goals.indexed)
          Padding(
            key: ValueKey('goal_$i'),
            padding: const EdgeInsets.only(bottom: 12),
            child: EventCard(
              title: goal['title'] ?? '',
              startDate: DateTime.parse(goal['startDate']),
              targetDate: DateTime.parse(goal['targetDate']),
              gradient: presets[((goal['selectedPreset'] ?? 0) as int).clamp(
                0,
                presets.length - 1,
              )].colors,
              onMoreTap: () => _openGoal(index: i),
            ),
          ),
      ],
    );
  }

  Widget _addGoalButton(AppColors c) {
    return OutlinedButton.icon(
      onPressed: _openGoal,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        foregroundColor: c.primary,
        backgroundColor: c.cardBg,
        side: BorderSide(color: c.borderColor),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
      icon: const Icon(Icons.flag_outlined, size: 20),
      label: const Text(
        '목표 추가',
        style: TextStyle(fontSize: AppFont.body, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// 오늘 진행도와 연속 달성을 한 줄로 보여주는 카드
class _TodayCard extends StatelessWidget {
  final VoidCallback onTap;
  const _TodayCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final todos = PlannerStore.allTodos();
    final routines = PlannerStore.allRoutines();
    final today = PlannerStore.today;
    final p = PlannerStore.progressOf(today, todos, routines);
    final streak = PlannerStore.dayStreak(today, todos, routines);
    final allDone = p.total > 0 && p.done == p.total;
    final radius = BorderRadius.circular(AppRadius.lg);

    return Material(
      color: c.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: c.borderColor),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(
                  begin: 0,
                  end: p.total == 0 ? 0 : p.done / p.total,
                ),
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeOutCubic,
                builder: (_, value, _) => SizedBox(
                  width: 56,
                  height: 56,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: value,
                        strokeWidth: 6,
                        color: c.success,
                        backgroundColor: c.success.withValues(alpha: 0.15),
                      ),
                      Center(
                        child: Text(
                          '${(value * 100).round()}%',
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: AppFont.label,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.total == 0
                          ? '오늘은 비어 있어요'
                          : allDone
                          ? '오늘 할 일 완료!'
                          : '${p.total}개 중 ${p.done}개 완료',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: AppFont.body,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.local_fire_department,
                          size: 18,
                          color: streak > 0 ? c.streak : c.subtle,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            streak == 0
                                ? '오늘부터 연속 달성을 시작해요'
                                : allDone || p.total == 0
                                ? '$streak일 연속 달성 중'
                                : '$streak일 연속, 오늘도 이어가요',
                            style: TextStyle(
                              color: streak > 0 ? c.streak : c.textSecondary,
                              fontSize: AppFont.label,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: c.subtle,
                semanticLabel: '분석 보기',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 며칠 써 본 뒤에 한 번만 나오는 리뷰 안내
class _ReviewCard extends StatelessWidget {
  const _ReviewCard();

  Future<void> _open(
    BuildContext context,
    Future<bool> Function() open,
  ) async {
    final opened = await open();
    if (!context.mounted) return;
    if (opened) {
      FeedbackService.markReviewAsked();
    } else {
      showAppSnackBar(context, '페이지를 열 수 없어요', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: c.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '바링을 써 보니 어떠세요?',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: AppFont.body,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: '닫기',
                onPressed: FeedbackService.markReviewAsked,
                icon: Icon(Icons.close, size: 20, color: c.subtle),
              ),
            ],
          ),
          Wrap(
            children: [
              TextButton(
                onPressed: () =>
                    _open(context, FeedbackService.openStoreReview),
                child: Text('리뷰 남기기', style: TextStyle(color: c.primary)),
              ),
              TextButton(
                onPressed: () => _open(context, FeedbackService.openKakaoChat),
                child: Text('의견 보내기', style: TextStyle(color: c.primary)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── 축하 다이얼로그 (애니메이션 + 컨페티) ──

class _CelebrationDialog extends StatefulWidget {
  final AppColors colors;
  const _CelebrationDialog({required this.colors});

  @override
  State<_CelebrationDialog> createState() => _CelebrationDialogState();
}

class _CelebrationDialogState extends State<_CelebrationDialog>
    with TickerProviderStateMixin {
  late AnimationController _entryController;
  late AnimationController _confettiController;
  late AnimationController _pulseController;
  late Animation<double> _scaleAnim;
  late Animation<double> _pulseAnim;
  late List<_ConfettiParticle> _particles;

  @override
  void initState() {
    super.initState();

    // 다이얼로그 바운스 등장
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _scaleAnim = CurvedAnimation(
      parent: _entryController,
      curve: Curves.elasticOut,
    );

    // 컨페티 애니메이션
    _confettiController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3500),
    );

    // 이미지 펄스
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _pulseAnim = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    final rng = Random();
    _particles = List.generate(60, (_) => _ConfettiParticle(rng));

    _entryController.forward();
    _confettiController.forward();
    _pulseController.repeat(reverse: true);
  }

  @override
  void dispose() {
    _entryController.dispose();
    _confettiController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          // 바깥 터치 시 닫기
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: const SizedBox.expand(),
          ),
          // 다이얼로그 카드
          Center(
            child: ScaleTransition(
              scale: _scaleAnim,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 40),
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 20),
                decoration: BoxDecoration(
                  color: c.dialogBg,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 펄스 이미지
                    ScaleTransition(
                      scale: _pulseAnim,
                      child: Image.asset(
                        'assets/r-4.happy_face.png',
                        width: 150,
                        height: 150,
                      ),
                    ),
                    const SizedBox(height: 20),
                    // 텍스트 페이드인 (순차)
                    FadeTransition(
                      opacity: CurvedAnimation(
                        parent: _entryController,
                        curve: const Interval(0.3, 0.7, curve: Curves.easeIn),
                      ),
                      child: Text(
                        '오늘 할 일을 모두 완료했어요!',
                        style: TextStyle(
                          color: c.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: AppFont.title,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 8),
                    FadeTransition(
                      opacity: CurvedAnimation(
                        parent: _entryController,
                        curve: const Interval(0.5, 0.9, curve: Curves.easeIn),
                      ),
                      child: Text(
                        '대단해요! 내일도 함께 해요',
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: AppFont.label,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 24),
                    // 버튼 페이드인
                    FadeTransition(
                      opacity: CurvedAnimation(
                        parent: _entryController,
                        curve: const Interval(0.6, 1.0, curve: Curves.easeIn),
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        child: TextButton(
                          onPressed: () => Navigator.pop(context),
                          style: TextButton.styleFrom(
                            backgroundColor: c.primary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppRadius.md),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: const Text(
                            '확인',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: AppFont.body,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // 컨페티 (다이얼로그 위에 표시, 터치 통과)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _confettiController,
                builder: (context, _) => CustomPaint(
                  painter: _ConfettiPainter(
                    particles: _particles,
                    progress: _confettiController.value,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── 컨페티 파티클 데이터 ──

class _ConfettiParticle {
  final double x;
  final double delay;
  final double speed;
  final double size;
  final Color color;
  final double drift;
  final double rotationSpeed;
  final int shape;

  _ConfettiParticle(Random rng)
      : x = rng.nextDouble(),
        delay = rng.nextDouble() * 0.25,
        speed = 0.5 + rng.nextDouble() * 0.5,
        size = 5 + rng.nextDouble() * 7,
        color = _colors[rng.nextInt(_colors.length)],
        drift = (rng.nextDouble() - 0.5) * 80,
        rotationSpeed = (rng.nextDouble() - 0.5) * 8,
        shape = rng.nextInt(3);

  static const _colors = [
    Color(0xFFFF6B6B),
    Color(0xFFFFD93D),
    Color(0xFF6BCB77),
    Color(0xFF4D96FF),
    Color(0xFFFF6FB7),
    Color(0xFFA66CFF),
    Color(0xFFFF9F43),
  ];
}

// ── 컨페티 페인터 ──

class _ConfettiPainter extends CustomPainter {
  final List<_ConfettiParticle> particles;
  final double progress;

  _ConfettiPainter({required this.particles, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final t = ((progress - p.delay) / (1.0 - p.delay)).clamp(0.0, 1.0);
      if (t <= 0) continue;

      final opacity = t < 0.7 ? 1.0 : ((1.0 - t) / 0.3);
      final x = p.x * size.width + sin(t * pi * 3) * p.drift;
      final y = -20 + t * (size.height + 40) * p.speed;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.rotationSpeed * t * pi);

      final paint = Paint()
        ..color = p.color.withOpacity(opacity.clamp(0.0, 1.0))
        ..style = PaintingStyle.fill;

      switch (p.shape) {
        case 0:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: p.size,
                height: p.size * 0.6,
              ),
              const Radius.circular(AppRadius.pill),
            ),
            paint,
          );
          break;
        case 1:
          canvas.drawCircle(Offset.zero, p.size * 0.4, paint);
          break;
        case 2:
          final path = Path()
            ..moveTo(0, -p.size * 0.4)
            ..lineTo(p.size * 0.35, p.size * 0.3)
            ..lineTo(-p.size * 0.35, p.size * 0.3)
            ..close();
          canvas.drawPath(path, paint);
          break;
      }

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) =>
      old.progress != progress;
}
