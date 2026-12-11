// 1.7.8 sửa lỗi 1: phần Android của trình phát nhúng (third_party/youtube_player_android/android)
// từng bị .gitignore bỏ sót nên không lên GitHub → build APK không có trình phát.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  const goc = 'third_party/youtube_player_android/android';
  const host = '$goc/src/main/kotlin/np/com/sarbagyastha/youtube_player_android/PlayerHost.kt';

  test('phần Android của trình phát có đủ file', () {
    for (final f in [
      '$goc/build.gradle.kts',
      '$goc/settings.gradle.kts',
      '$goc/src/main/AndroidManifest.xml',
      host,
    ]) {
      expect(File(f).existsSync(), isTrue, reason: 'thiếu $f');
    }
  });

  test('.gitignore chỉ bỏ thư mục android ở gốc, không bỏ của trình phát', () {
    final dong = File('.gitignore').readAsLinesSync().map((s) => s.trim());
    expect(dong.contains('android/'), isFalse);
    expect(dong.contains('/android/'), isTrue);
  });

  test('trình phát giữ cookie (sửa đổi ghi trong SUA_DOI.md)', () {
    final s = File(host).readAsStringSync();
    expect(s.contains('setAcceptThirdPartyCookies'), isTrue);
    expect(s.contains('CookieManager.getInstance().flush()'), isTrue);
  });
}
