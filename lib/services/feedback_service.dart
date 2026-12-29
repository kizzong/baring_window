import 'dart:io' show Platform;

import 'package:hive/hive.dart';
import 'package:url_launcher/url_launcher.dart';

/// 스토어 리뷰, 의견 보내기, 리뷰 안내 시점을 처리한다.
class FeedbackService {
  static const _daysBeforeAsking = 5;

  static Box get _box => Hive.box('baring');

  /// 앱을 쓴 날을 센다. 하루에 여러 번 열어도 1일로 센다.
  static void recordUsage(DateTime now) {
    final day = '${now.year}-${now.month}-${now.day}';
    if (_box.get('lastUsageDay') == day) return;
    _box.put('lastUsageDay', day);
    _box.put('usageDays', (_box.get('usageDays', defaultValue: 0) as int) + 1);
  }

  static bool get shouldAskReview =>
      _box.get('reviewAsked', defaultValue: false) != true &&
      (_box.get('usageDays', defaultValue: 0) as int) >= _daysBeforeAsking;

  static void markReviewAsked() => _box.put('reviewAsked', true);

  static Future<bool> openStoreReview() => _open(
        Platform.isAndroid
            ? 'market://details?id=com.baring'
            : 'https://apps.apple.com/app/id6743991553?action=write-review',
      );

  static Future<bool> openKakaoChat() =>
      _open('https://open.kakao.com/o/sdDlLufi');

  static Future<bool> _open(String url) async {
    try {
      return await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }
}
