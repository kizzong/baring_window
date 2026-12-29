import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

/// 프로필 사진. 파일은 임시 폴더에 있어 사라질 수 있으므로 내용을 Hive에 저장한다.
class ProfilePhoto {
  static const key = 'profileImage';
  static const _oldPathKey = 'profileImagePath';

  static Box get _box => Hive.box('baring');

  static Uint8List? get bytes => _box.get(key) as Uint8List?;

  static Future<void> saveFile(String path) async =>
      _box.put(key, await File(path).readAsBytes());

  static Future<void> remove() => _box.delete(key);

  /// 예전 버전은 파일 경로만 저장했다. 파일이 아직 남아 있으면 옮긴다.
  static Future<void> migrate() async {
    final path = _box.get(_oldPathKey) as String?;
    if (path == null) return;
    try {
      if (bytes == null && File(path).existsSync()) await saveFile(path);
      await _box.delete(_oldPathKey);
    } catch (e) {
      debugPrint('프로필 사진 옮기기 오류: $e');
    }
  }
}
