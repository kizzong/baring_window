import 'dart:io';

import 'package:baring_windows/main.dart';
import 'package:baring_windows/services/goal_store.dart';
import 'package:baring_windows/services/planner_store.dart';
import 'package:baring_windows/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'helpers.dart';

/// SHOTS=폴더 를 주면 화면을 그림으로 저장한다.
final _shots = Platform.environment['SHOTS'];

Future<void> _shot(WidgetTester tester, String name) async {
  if (_shots == null) return;
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  debugDisableShadows = false;
  tester.binding.reassembleApplication();
  await tester.pump();
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile(Uri.file('$_shots/$name.png')),
  );
  debugDisableShadows = true;
}

void _seed() {
  final now = DateTime.now();
  DateTime ago(int d) => DateTime(now.year, now.month, now.day - d);
  Map<String, bool> done(Set<int> skip) => {
        for (int i = 1; i <= 40; i++)
          if (!skip.contains(i)) PlannerStore.dayKey(ago(i)): true,
      };
  Hive.box('baring')
    ..put('hasSeenOnboarding', true)
    ..put('userName', '지홍')
    ..put('eventCards', [
      {
        'title': '전기기사 합격',
        'startDate': ago(40).toIso8601String(),
        'targetDate': ago(-52).toIso8601String(),
        'selectedPreset': 0,
      },
    ])
    ..put('routines', [
      {
        'id': 'r1',
        'title': '물 2리터 마시기',
        'type': 'daily',
        'completions': {...done({8}), PlannerStore.dayKey(now): true},
      },
      {
        'id': 'r2',
        'title': '운동 30분',
        'type': 'daily',
        'time': '19:00',
        'notifyBefore': 10,
        'completions': done({8, 15, 16}),
      },
    ])
    ..put('todos', {
      PlannerStore.dayKey(now): [
        {'title': '영어 단어 30개 외우기', 'done': true},
        {
          'title': '회로이론 3강 듣기',
          'done': false,
          'time': '21:00',
          'notifyBefore': 60,
        },
      ],
    });
}

Future<void> _start(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1,
  bool dark = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  isDarkMode.value = dark;
  await tester.pumpWidget(MyApp(key: UniqueKey()));
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 25; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(finder);
    await tester.pump();
  }
  await tester.tap(finder.hitTestable());
  await _settle(tester);
}

Finder _tab(String label) => find.descendant(
      of: find.byType(BottomNavigationBar),
      matching: find.text(label),
    );

void main() {
  setUpAll(() async {
    await setUpApp();
    final font = Platform.environment['SHOT_FONT'];
    if (font == null) return;
    for (final (name, path) in [
      ('Roboto', font),
      ('MaterialIcons', Platform.environment['ICON_FONT']!),
    ]) {
      final bytes = File(path).readAsBytesSync();
      await (FontLoader(name)..addFont(Future.value(bytes.buffer.asByteData())))
          .load();
    }
  });
  setUp(() async {
    await resetApp();
    _seed();
  });

  for (final (name, size, scale, dark) in [
    ('light', const Size(390, 844), 1.0, false),
    ('dark', const Size(390, 844), 1.0, true),
    // 기본 테스트 글꼴은 모든 글자가 정사각형이라 실제보다 훨씬 넓다.
    // 큰 글씨 확인은 SHOT_FONT로 실제 글꼴을 줄 때만 한다.
    (
      'small',
      const Size(320, 568),
      Platform.environment['SHOT_FONT'] == null ? 0.8 : 1.3,
      false,
    ),
  ]) {
    testWidgets('모든 탭과 창이 넘치지 않고 열린다 ($name)', (tester) async {
      await _start(tester, size: size, textScale: scale, dark: dark);
      await _shot(tester, '${name}_1_home');
      await _tap(tester, find.byType(FloatingActionButton));
      await _tap(tester, find.text('루틴 (반복)'));
      await _tap(tester, find.text('특정 요일'));
      await _tap(tester, find.text('루틴 추가'));
      expect(find.text('루틴 이름을 입력해 주세요'), findsOneWidget);
      await _shot(tester, '${name}_2_editor');
      await _tap(tester, find.byTooltip('닫기'));
      await _tap(tester, find.text('전기기사 합격'));
      await _shot(tester, '${name}_3_goal');
      await _tap(tester, find.byIcon(Icons.chevron_left));
      await _tap(tester, _tab('할 일'));
      await _shot(tester, '${name}_4_calendar');
      await _tap(tester, _tab('분석'));
      await _shot(tester, '${name}_5_analysis');
      await _tap(tester, find.text('운동 30분'));
      await _shot(tester, '${name}_6_history');
      await tester.tapAt(const Offset(10, 10));
      await _settle(tester);
      await _tap(tester, _tab('프로필'));
      await _shot(tester, '${name}_7_profile');
    });

    testWidgets('첫 실행 안내 4단계 ($name)', (tester) async {
      await Hive.box('baring').clear();
      await _start(tester, size: size, textScale: scale, dark: dark);
      await _shot(tester, '${name}_on1');
      await _tap(tester, find.text('시작하기'));
      await _tap(tester, find.text('다음'));
      expect(find.text('목표 이름을 입력해 주세요'), findsOneWidget);
      await _shot(tester, '${name}_on2');
      await tester.enterText(find.byType(TextField), '합격');
      await _tap(tester, find.text('다음'));
      await _shot(tester, '${name}_on3');
      await _tap(tester, find.text('다음'));
      await _shot(tester, '${name}_on4');
      await _tap(tester, find.text('나중에 받기'));
      expect(find.text('바링 님'), findsOneWidget);
      expect(GoalStore.all().single['title'], '합격');
    });
  }

  testWidgets('홈에서 추가, 완료, 삭제, 되돌리기', (tester) async {
    await _start(tester);
    expect(find.text('4개 중 2개 완료'), findsOneWidget);
    await _tap(tester, find.byType(FloatingActionButton));
    await tester.enterText(find.byType(TextField), '새 할 일');
    await _tap(tester, find.text('할 일 추가'));
    expect(find.text('5개 중 2개 완료'), findsOneWidget);

    await _tap(tester, find.bySemanticsLabel('새 할 일 완료'));
    expect(find.text('5개 중 3개 완료'), findsOneWidget);

    await _tap(tester, find.byTooltip('삭제').hitTestable().last);
    expect(find.text('새 할 일'), findsNothing);
    await _shot(tester, 'undo');
    await tester.tap(find.text('되돌리기'));
    await _settle(tester);
    expect(find.text('새 할 일'), findsOneWidget);
  });

  testWidgets('목표를 삭제하면 홈에서 되돌릴 수 있다', (tester) async {
    await _start(tester);
    await _tap(tester, find.text('전기기사 합격'));
    await _tap(tester, find.text('목표 삭제'));
    expect(GoalStore.all(), isEmpty);
    await tester.tap(find.text('되돌리기'));
    await _settle(tester);
    expect(find.text('전기기사 합격'), findsOneWidget);
  });

  testWidgets('목표일이 시작일보다 빠르면 저장되지 않는다', (tester) async {
    await GoalStore.save({
      'title': '거꾸로',
      'startDate': '2027-03-01T00:00:00.000',
      'targetDate': '2027-02-01T00:00:00.000',
    }, index: 0);
    await _start(tester);
    await _tap(tester, find.text('거꾸로'));
    await tester.enterText(find.byType(TextField), '바뀐 이름');
    await _tap(tester, find.text('저장'));
    expect(find.text('목표일은 시작일과 같거나 뒤여야 해요'), findsOneWidget);
    expect(GoalStore.all().single['title'], '거꾸로');
  });

  testWidgets('이름 없는 목표는 저장되지 않는다', (tester) async {
    await _start(tester);
    await _tap(tester, find.text('목표 추가'));
    await _tap(tester, find.text('저장'));
    expect(find.text('목표 이름을 입력해 주세요'), findsOneWidget);
    expect(GoalStore.all().length, 1);
    await tester.enterText(find.byType(TextField), '여행');
    await _tap(tester, find.text('저장'));
    expect(GoalStore.all().last['title'], '여행');
  });

  testWidgets('지난 날도 완료 체크와 할 일 삭제가 된다', (tester) async {
    await _start(tester);
    final now = DateTime.now();
    final past = DateTime(now.year, now.month - 1, 15);
    final box = Hive.box('baring');
    await box.put('todos', {
      PlannerStore.dayKey(past): [
        {'title': '지난 일', 'done': false},
      ],
    });
    await box.put('routines', [
      {'id': 'r', 'title': '지난 루틴', 'type': 'daily', 'completions': {}},
    ]);
    await _tap(tester, _tab('할 일'));
    await _tap(tester, find.byTooltip('이전 달'));
    await _tap(tester, find.text('15'));
    expect(find.text('지난 날은 완료 체크와 할 일 삭제만 할 수 있어요'), findsOneWidget);
    expect(find.byType(FloatingActionButton).hitTestable(), findsNothing);

    await _tap(tester, find.bySemanticsLabel('지난 일 완료'));
    expect(PlannerStore.todosFor(past).single['done'], true);
    await _tap(tester, find.bySemanticsLabel('지난 루틴 완료'));
    expect(PlannerStore.isRoutineDone(PlannerStore.allRoutines().single, past),
        true);

    // 루틴 삭제는 모든 날짜에서 사라지므로 지난 날에는 할 일에만 있다.
    await _tap(tester, find.byTooltip('삭제').hitTestable());
    expect(PlannerStore.todosFor(past), isEmpty);
    expect(PlannerStore.allRoutines(), hasLength(1));
    await _tap(tester, find.text('되돌리기'));
    expect(PlannerStore.todosFor(past).single['title'], '지난 일');

    await _tap(tester, find.text('오늘'));
    expect(find.byType(FloatingActionButton).hitTestable(), findsOneWidget);
  });

  testWidgets('안내 메시지는 저절로 사라진다', (tester) async {
    await _start(tester);
    showAppSnackBar(
      tester.element(find.byType(SafeArea).first),
      '테스트',
      onUndo: () {},
    );
    await _settle(tester);
    expect(find.text('테스트'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await _settle(tester);
    expect(find.text('테스트'), findsNothing);
  });
}
