// 1.7.7: chụp màn xem live ở nhiều cỡ (CHUP=1) — bắt tràn chữ, ảnh để kiểm duyệt màu và bố cục.
import 'dart:io';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/man_hinh_live.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'chup_test.dart' show napPhong;

void main() {
  if (Platform.environment['CHUP'] != '1') return;
  setUpAll(napPhong);
  late Map<String, Object?> tt;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      switch (c.method) {
        case 'pgMo':
          return {'ok': true, 'live': true, 'hls': 'h', 'tex': null};
        case 'liveTrangThai':
          return tt;
        case 'liveBat':
          return 'nghe';
        default:
          return true;
      }
    });
  });
  const v = VideoYt(id: 'abcdefghijk', ten: 'Họp báo trực tiếp: kế hoạch phóng tàu tháng 12', kenh: 'Space Today', xem: 12408, kenhUrl: 'https://yt/c', live: true);
  const cau = {'bd': 1, 'kt': 2, 'goc': 'We will land on the moon before the end of this year.', 'dich': 'Chúng ta sẽ hạ cánh xuống mặt trăng trước cuối năm nay.'};
  final trangThai = {
    'xem': {'tt': 'nghe', 'tre': 30000, 'gio': 1, 'chay': true, 'cau': cau, 'cauMoi': cau},
    'khoa': {'tt': 'khoa', 'tre': 30000, 'gio': 1, 'chay': true},
    'dem': {'tt': 'nghe', 'tre': 9000, 'gio': 1, 'chay': false},
    'het': {'tt': 'het', 'hetLive': true, 'tre': 30000, 'gio': 1},
    // 1.7.8
    'gemini': {'tt': 'nghe', 'tre': 30000, 'gio': 1, 'chay': true, 'cau': cau, 'nguon': 'gemini'},
    'may': {'tt': 'nghe', 'tre': 30000, 'gio': 1, 'chay': true, 'cau': {...cau, 'dich': 'chúng ta sẽ hạ cánh xuống mặt trăng trước cuối năm nay', 'goc': 'we will land on the moon before the end of this year'}, 'nguon': 'may'},
    'tai': {'tt': 'tai', 'tre': 30000, 'gio': 1, 'chay': true},
    'to': {'tt': 'nghe', 'tre': 30000, 'gio': 1, 'chay': true, 'cau': cau, 'nguon': 'gemini', 'nguonTt': {'groq': 'het', 'gemini': 'ok', 'may': 'tai'}},
  };
  for (final (ten, co) in [('nho320', const Size(320, 640)), ('vua360', const Size(360, 780)), ('to412', const Size(412, 915))]) {
    for (final e in trangThai.entries) {
      testWidgets('live $ten ${e.key}', (t) async {
        tt = e.value;
        await t.binding.setSurfaceSize(co);
        t.view.devicePixelRatio = 2.75;
        await t.pumpWidget(const MaterialApp(debugShowCheckedModeBanner: false, home: ManHinhLive(video: v)));
        for (var i = 0; i < 4; i++) {
          await t.pump(const Duration(milliseconds: 300));
        }
        if (e.key == 'to') {
          await t.ensureVisible(find.byKey(const Key('nutNguonLive')));
          await t.pump(const Duration(milliseconds: 100));
          await t.tap(find.byKey(const Key('nutNguonLive')));
          for (var i = 0; i < 4; i++) {
            await t.pump(const Duration(milliseconds: 250));
          }
        }
        expect(t.takeException(), isNull, reason: 'tràn khung ở $ten');
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('live_${ten}_${e.key}.png'));
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 1));
        t.view.resetDevicePixelRatio();
      });
    }
  }
}
