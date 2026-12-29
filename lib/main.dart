import 'package:baring_windows/theme/app_tokens.dart';
import 'dart:async';
import 'dart:io' show Platform;

import 'package:baring_windows/onboarding/on_boarding_service.dart';
import 'package:baring_windows/onboarding/onboarding_page.dart';
import 'package:baring_windows/services/widget_service.dart';
import 'package:baring_windows/pages/home_page.dart';
import 'package:baring_windows/pages/todo_page.dart';
import 'package:baring_windows/pages/analysis_page.dart';
import 'package:baring_windows/pages/profile_page.dart';
// import 'package:baring_windows/pages/dday_settings_page.dart';
import 'package:baring_windows/services/feedback_service.dart';
import 'package:baring_windows/services/notification_service.dart';
import 'package:baring_windows/services/planner_store.dart';
import 'package:baring_windows/services/profile_photo.dart';
import 'package:baring_windows/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hive_flutter/adapters.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/date_symbol_data_local.dart';

/// 위젯 인터랙션 백그라운드 콜백
@pragma("vm:entry-point")
Future<void> widgetInteractivityCallback(Uri? uri) async {
  await WidgetService.toggleWidgetItem(uri);
}

/// 전역 다크모드 상태
final ValueNotifier<bool> isDarkMode = ValueNotifier<bool>(false);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await initializeDateFormatting();
    await Hive.initFlutter();
    await Hive.openBox('baring');
    await ProfilePhoto.migrate();

    // iOS App Group 설정 (위젯과 앱 간 데이터 공유에 필수) ⭐
    if (Platform.isIOS) {
      await HomeWidget.setAppGroupId('group.baringWidget');
    }

    // 위젯 인터랙션 콜백 등록 (App Group 설정 후에 호출해야 함)
    HomeWidget.registerInteractivityCallback(widgetInteractivityCallback);

    // Hive에서 다크모드 설정 로드
    final box = Hive.box('baring');
    isDarkMode.value = box.get('isDarkMode', defaultValue: false);
  } catch (e) {
    debugPrint('main init error: $e');
  }

  runApp(MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
    // 첫 프레임 렌더링 후 초기화 → 시작 시 프레임 드랍/깜박임 방지
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initServices();
    });
  }

  Future<void> _initServices() async {
    try {
      await WidgetService.processPendingToggles();
      await WidgetService.saveLastAppOpen();
      FeedbackService.recordUsage(DateTime.now());
      await NotificationService.init();
      PlannerStore.resyncNotifications();
      // 무거운 작업은 병렬로 실행
      await Future.wait([
        WidgetService.updateWidget(),
        WidgetService.syncWidget(),
        NotificationService.refreshDailyNotifications(),
      ]);
    } catch (e) {
      debugPrint('initServices error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasSeenOnboarding = OnboardingService.hasSeenOnboarding();

    return ValueListenableBuilder<bool>(
      valueListenable: isDarkMode,
      builder: (context, dark, _) {
        final appColors = dark ? AppColors.dark : AppColors.light;

        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            brightness: dark ? Brightness.dark : Brightness.light,
            fontFamily: null,
            scaffoldBackgroundColor: appColors.scaffoldBg,
            colorScheme: ColorScheme.fromSeed(
              seedColor: appColors.primary,
              primary: appColors.primary,
              surface: appColors.scaffoldBg,
              onSurface: appColors.textPrimary,
              error: appColors.danger,
              brightness: appColors.brightness,
            ),
            extensions: [appColors],
          ),
          localizationsDelegates: [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: [const Locale('ko', 'KR')],
          home: hasSeenOnboarding
              ? const MainAppScreen()
              : const OnboardingPage(),
        );
      },
    );
  }
}

// 메인 앱 화면 (BottomNavigationBar 포함) - 기존 코드 그대로
class MainAppScreen extends StatefulWidget {
  const MainAppScreen({super.key});

  @override
  State<MainAppScreen> createState() => MainAppScreenState();
}

class MainAppScreenState extends State<MainAppScreen>
    with WidgetsBindingObserver {
  int _selectedIndex = 0;
  final PageController _pageController = PageController();
  Timer? _midnightTimer;

  void navigateToTab(int index) {
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  final List<Widget> _pages = [
    const HomePage(),
    const TodoPage(),
    const AnalysisPage(),
    const ProfilePage(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnightRefresh();
  }

  void _scheduleMidnightRefresh() {
    _midnightTimer?.cancel();
    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    final duration = nextMidnight.difference(now);
    _midnightTimer = Timer(duration, () {
      if (mounted) {
        setState(() {});
        WidgetService.dataVersion.value++; // 날짜가 바뀐 화면을 다시 그린다
        WidgetService.updateWidget();
      }
      _scheduleMidnightRefresh(); // 다음 자정 재등록
    });
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _handleResumed();
    }
  }

  Future<void> _handleResumed() async {
    // 위젯에서 처리된 pending 토글을 Hive에 먼저 반영
    await WidgetService.processPendingToggles();
    // 앱이 포그라운드로 돌아올 때 접속 시간 저장 + 위젯 동기화
    FeedbackService.recordUsage(DateTime.now());
    WidgetService.dataVersion.value++;
    WidgetService.saveLastAppOpen();
    WidgetService.updateWidget();
    WidgetService.syncWidget();
    NotificationService.refreshDailyNotifications();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Scaffold(
      body: PageView.builder(
        controller: _pageController,
        itemCount: _pages.length,
        onPageChanged: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        itemBuilder: (context, index) {
          return AnimatedBuilder(
            animation: _pageController,
            builder: (context, child) {
              double value = 1.0;
              if (_pageController.position.haveDimensions) {
                value = _pageController.page! - index;
                value = (1 - value.abs()).clamp(0.0, 1.0);
              } else {
                value = index == _selectedIndex ? 1.0 : 0.0;
              }
              final scale = 0.95 + (0.05 * value);
              final opacity = value.clamp(0.0, 1.0);
              return Opacity(
                opacity: opacity,
                child: Transform.scale(scale: scale, child: child),
              );
            },
            child: _pages[index],
          );
        },
      ),

      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        backgroundColor: c.bottomNavBg,
        selectedItemColor: c.primary,
        unselectedItemColor: c.textSecondary,
        selectedFontSize: AppFont.caption,
        unselectedFontSize: AppFont.caption,
        currentIndex: _selectedIndex,
        items: [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: '홈'),
          BottomNavigationBarItem(icon: Icon(Icons.calendar_month), label: '할 일'),
          BottomNavigationBarItem(icon: Icon(Icons.bar_chart), label: '분석'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: '프로필'),
        ],
        onTap: (index) {
          _pageController.animateToPage(
            index,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
          );
        },
      ),
    );
  }
}
