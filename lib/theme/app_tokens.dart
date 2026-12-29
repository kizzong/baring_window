/// 글자 크기. 화면에서는 숫자를 직접 쓰지 않고 이 값만 사용한다.
abstract final class AppFont {
  static const double caption = 12;
  static const double label = 14;
  static const double body = 16;
  static const double title = 20;
  static const double display = 28;

  /// D-Day 숫자 전용
  static const double hero = 40;
}

/// 모서리 둥글기
abstract final class AppRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double pill = 999;
}

/// 손가락으로 누르는 요소의 최소 크기
const double kMinTouch = 48;
