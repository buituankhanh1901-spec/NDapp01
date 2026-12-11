// 1.7.8: chặn hai lỗi trong phần Kotlin của live quay lại (phần này cần Android nên kiểm qua mã nguồn).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final s = File('android_native/kotlin/NgheLive.kt').readAsStringSync();

  test('lỗi 6: đọc nhật ký nguồn nghe qua hàm có khoá, không đọc thẳng danh sách', () {
    expect(s.contains('chuoi.suKien.'), isFalse);
    expect(s.contains('chuoi.suKienSau(0)'), isTrue);
  });

  test('lỗi 3: tách câu theo nguồn nghe của từng đoạn', () {
    expect(s.contains('td.xuLy(van, dauCau = NguonNghe.coDauCau(nguon))'), isTrue);
  });

  test('lỗi 4: Gemini báo khoá sai (mã 400) được tính là thiếu khoá', () {
    expect(s.contains('NguonNghe.theoMaLoi(ma, loi[0])'), isTrue);
  });
}
