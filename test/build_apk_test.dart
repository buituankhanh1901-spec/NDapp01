// 1.7.8: bước soát lỗi Android (lint) của bản phát hành cần Java 21; chạy bằng Java 17 thì build APK hỏng.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('build APK trên GitHub dùng Java 21', () {
    final s = File('.github/workflows/build_apk.yml').readAsStringSync();
    expect(s.contains("java-version: '21'"), isTrue);
  });
}
