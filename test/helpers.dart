import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_local_notifications_platform_interface/flutter_local_notifications_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// 예약된 알림 번호 → 제목/내용. 실제 기기 대신 기억해 둔다.
final scheduled = <int, String>{};
final scheduledAt = <int, DateTime>{};

Future<void> setUpApp() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  tz.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('Asia/Seoul'));
  Hive.init(Directory.systemTemp.createTempSync('baring').path);
  await Hive.openBox('baring', bytes: Uint8List(0));

  FlutterLocalNotificationsPlatform.instance =
      AndroidFlutterLocalNotificationsPlugin();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    const MethodChannel('dexterous.com/flutter/local_notifications'),
    (call) async {
      final args = call.arguments;
      switch (call.method) {
        case 'zonedSchedule':
          scheduled[args['id']] = '${args['title']}|${args['body']}';
          scheduledAt[args['id']] = DateTime.parse(args['scheduledDateTime']);
        case 'cancel':
          scheduled.remove(args['id']);
        case 'pendingNotificationRequests':
          return [
            for (final e in scheduled.entries)
              {'id': e.key, 'title': e.value.split('|').first},
          ];
      }
      return null;
    },
  );
  messenger.setMockMethodCallHandler(
    const MethodChannel('home_widget'),
    (call) async => null,
  );
}

Future<void> resetApp() async {
  scheduled.clear();
  scheduledAt.clear();
  await Hive.box('baring').clear();
}
