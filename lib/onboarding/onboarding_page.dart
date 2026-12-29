import 'package:baring_windows/main.dart';
import 'package:baring_windows/onboarding/on_boarding1.dart';
import 'package:baring_windows/onboarding/on_boarding4.dart';
import 'package:baring_windows/onboarding/on_boarding5.dart';
import 'package:baring_windows/onboarding/on_boarding6.dart';
import 'package:baring_windows/onboarding/on_boarding_service.dart';
import 'package:baring_windows/services/goal_store.dart';
import 'package:baring_windows/services/notification_service.dart';
import 'package:baring_windows/services/widget_service.dart';
import 'package:baring_windows/theme/app_colors.dart';
import 'package:baring_windows/theme/app_tokens.dart';
import 'package:flutter/material.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

/// 첫 실행 안내 4단계: 소개 → 첫 목표 → 이름 → 알림
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  static const _pageCount = 4;

  final _controller = PageController();
  final _goalKey = GlobalKey<OnboardingPage4State>();
  final _profileKey = GlobalKey<OnboardingPage5State>();
  int _page = 0;
  bool _finishing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    FocusScope.of(context).unfocus();
    _controller.animateToPage(
      page,
      duration: const Duration(milliseconds: 400),
      curve: Curves.ease,
    );
  }

  void _next() => _goTo(_page + 1);

  void _onPrimary() {
    switch (_page) {
      case 0:
        _next();
      case 1:
        _goalKey.currentState?.saveGoal(); // 저장되면 다음으로 넘어간다
      case 2:
        _profileKey.currentState?.saveProfile();
      case 3:
        _finish(askNotification: true);
    }
  }

  Future<void> _finish({required bool askNotification}) async {
    if (_finishing) return;
    setState(() => _finishing = true);
    // 방금 만든 첫 목표를 위젯에도 바로 보여준다
    GoalStore.migrate();
    WidgetService.updateWidget();
    // 권한 팝업이 겹치지 않도록 순서대로 요청
    if (askNotification) await NotificationService.requestPermission();
    await WidgetService.requestLocationPermission();
    await OnboardingService.completeOnboarding();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder(
        pageBuilder: (_, _, _) => const MainAppScreen(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 500),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final skip = switch (_page) {
      1 => ('나중에 만들기', _next),
      3 => ('나중에 받기', () => _finish(askNotification: false)),
      _ => null,
    };

    return Scaffold(
      backgroundColor: c.scaffoldBg,
      body: Column(
        children: [
          Expanded(
            child: PageView(
              controller: _controller,
              // 입력을 건너뛰지 않도록 버튼으로만 이동
              physics: const NeverScrollableScrollPhysics(),
              onPageChanged: (index) => setState(() => _page = index),
              children: [
                const OnboardingPage1(),
                OnboardingPage4(key: _goalKey, onGoalSaved: _next),
                OnboardingPage5(key: _profileKey, onProfileSaved: _next),
                const OnboardingPage6(),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 8),
              child: Column(
                children: [
                  SmoothPageIndicator(
                    controller: _controller,
                    count: _pageCount,
                    effect: WormEffect(
                      dotHeight: 8,
                      dotWidth: 8,
                      spacing: 12,
                      dotColor: c.subtle.withValues(alpha: 0.35),
                      activeDotColor: c.primary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      if (_page > 0) ...[
                        IconButton.filledTonal(
                          tooltip: '이전',
                          onPressed: _finishing ? null : () => _goTo(_page - 1),
                          style: IconButton.styleFrom(
                            fixedSize: const Size.square(56),
                            backgroundColor: c.subtle.withValues(alpha: 0.15),
                            foregroundColor: c.textPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppRadius.lg),
                            ),
                          ),
                          icon: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: FilledButton(
                          onPressed: _finishing ? null : _onPrimary,
                          style: FilledButton.styleFrom(
                            backgroundColor: c.primary,
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(56),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppRadius.lg),
                            ),
                          ),
                          child: Text(
                            switch (_page) {
                              0 => '시작하기',
                              3 => '알림 받기',
                              _ => '다음',
                            },
                            style: const TextStyle(
                              fontSize: AppFont.title,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  // 자리를 항상 비워 두어 버튼 위치가 흔들리지 않게 한다.
                  SizedBox(
                    height: kMinTouch,
                    child: skip == null
                        ? null
                        : TextButton(
                            onPressed: _finishing ? null : skip.$2,
                            child: Text(
                              skip.$1,
                              style: TextStyle(
                                color: c.textSecondary,
                                fontSize: AppFont.label,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
