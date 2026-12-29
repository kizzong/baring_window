import 'package:baring_windows/theme/app_tokens.dart';
import 'package:flutter/material.dart';
import 'package:baring_windows/theme/app_colors.dart';

class OnboardingPage1 extends StatefulWidget {
  const OnboardingPage1({super.key});

  @override
  State<OnboardingPage1> createState() => _OnboardingPage1State();
}

class _OnboardingPage1State extends State<OnboardingPage1>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _bounceAnim;
  late Animation<double> _titleFade;
  late Animation<double> _subtitleFade;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );

    _bounceAnim = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.6, curve: Curves.elasticOut),
    );

    _titleFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.25, 0.55, curve: Curves.easeOut),
    );

    _subtitleFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.45, 0.75, curve: Curves.easeOut),
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: c.scaffoldBg,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Center(
            child: SingleChildScrollView(
              child: Column(
              children: [
                const SizedBox(height: 16),

                // Character image with bounce
                ScaleTransition(
                  scale: _bounceAnim,
                  child: Image.asset(
                    'assets/r-9. cheering2_face.png',
                    width: 120,
                    height: 120,
                  ),
                ),

                const SizedBox(height: 20),

                // Title fade-in
                FadeTransition(
                  opacity: _titleFade,
                  child: Text(
                    '반가워요!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: AppFont.display,
                      fontWeight: FontWeight.w900,
                      color: c.textPrimary,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                // Subtitle fade-in
                FadeTransition(
                  opacity: _subtitleFade,
                  child: Text(
                    '바링과 함께 목표를 향해\n한 걸음씩 나아가볼까요?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: AppFont.title,
                      height: 1.6,
                      color: c.subtle,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),

                const SizedBox(height: 28),
                FadeTransition(
                  opacity: _subtitleFade,
                  child: const _BenefitCard(
                    icon: Icons.flag_rounded,
                    title: 'D-Day 관리',
                    subtitle: '목표까지 남은 날을 한눈에',
                  ),
                ),
                const SizedBox(height: 12),
                FadeTransition(
                  opacity: _subtitleFade,
                  child: const _BenefitCard(
                    icon: Icons.check_circle_outline,
                    title: '할 일과 루틴',
                    subtitle: '매일 할 일을 빠짐없이',
                  ),
                ),
                const SizedBox(height: 12),
                FadeTransition(
                  opacity: _subtitleFade,
                  child: const _BenefitCard(
                    icon: Icons.widgets_rounded,
                    title: '홈 화면 위젯',
                    subtitle: '앱을 열지 않아도 바로 확인',
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
            ),
          ),
          ),
        ),
      );
  }
}

class _BenefitCard extends StatelessWidget {
  const _BenefitCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(
          color: c.borderColor,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: c.primary.withOpacity(0.18),
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Icon(icon, color: c.primary, size: 26),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: AppFont.body,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: c.subtle,
                    fontSize: AppFont.label,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
