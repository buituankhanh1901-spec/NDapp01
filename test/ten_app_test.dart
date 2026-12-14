// 1.7.8: app tên "Nghe Dịch 01" thì mã app, file tải về và thư mục lưu trên máy cũng mang tên đó,
// không còn tên cũ "Dịch Song Ngữ" lộ ra với người dùng.
import 'dart:io';

import 'package:dich_song_ngu/chu.dart';
import 'package:flutter_test/flutter_test.dart';

String doc(String p) => File(p).readAsStringSync();

void main() {
  test('mã app mới, tên hiện trên máy là Nghe Dịch 01', () {
    final s = doc('tools/chinh_android.py');
    expect(s.contains("MA_APP = 'com.nghedich01.nghe_dich_01'"), isTrue);
    expect(s.contains("TEN_APP = 'Nghe Dịch 01'"), isTrue);
  });

  test('file tải về từ GitHub mang tên Nghe Dịch 01', () {
    final s = doc('.github/workflows/build_apk.yml');
    expect(s.contains('name: nghe-dich-01-apk'), isTrue);
    expect(s.contains('dich-song-ngu'), isFalse);
    expect(s.contains('NgheDich01-'), isTrue);
  });

  test('thư mục lưu ảnh và phụ đề trên máy mang tên mới', () {
    expect(Chu.daLuuQr.contains('Pictures/NgheDich01'), isTrue);
    expect(Chu.luuSrtGhiChu.contains('Download/NgheDich01'), isTrue);
    for (final f in ['android_native/kotlin/MainActivity.kt', 'android_native/kotlin/LuuPhuDe.kt']) {
      final s = doc(f);
      expect(s.contains('"Pictures/DichSongNgu"') || s.contains('"/DichSongNgu"') || s.contains('"DichSongNgu"'),
          isFalse, reason: f);
    }
  });
}
