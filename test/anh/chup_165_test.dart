// 1.6.5: chụp trang chủ YouTube, Đã dịch, màn phát có hàng nút, xem ngang (chỉ chạy khi CHUP=1).
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dich_bai.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/man_hinh_youtube.dart';
import 'package:dich_song_ngu/youtube.dart';
import '../dich_bai_test.dart' as d;
import '../trinh_phat_test.dart' show KhungGia;
import 'chup_test.dart' show napPhong, chuDe;

void main() {
  if (Platform.environment['CHUP'] != '1') return;
  setUpAll(napPhong);
  Future<void> may(WidgetTester t, {bool ngang = false}) async {
    const dpr = 2.75;
    t.view.devicePixelRatio = dpr;
    t.view.physicalSize = (ngang ? const Size(850, 392) : const Size(392, 850)) * dpr;
    t.view.padding = ngang ? const FakeViewPadding(left: 30 * dpr) : const FakeViewPadding(top: 30 * dpr, bottom: 48 * dpr);
    t.view.viewPadding = t.view.padding;
    addTearDown(t.view.reset);
  }

  void giaYt() {
    d.giaLap();
    final cu = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    cu.setMockMethodCallHandler(DongCo.kenh, (c) async {
      switch (c.method) {
        case 'ytThinhHanh':
          return {
            'muc': [
              for (final (i, ten) in ['How Film Editors Use Scene Transitions to Tell a Story', 'Tối ưu pin điện thoại Android 2026', 'The Habit That Changed My Business Forever'].indexed)
                {'id': 'vid0000000$i', 'ten': ten, 'kenh': ['Frame School', 'Công Nghệ Gọn', 'The Long Talk'][i], 'xem': 1200000 - i * 300000, 'luc': '${i + 2} ngày trước', 'giay': 1066 + i * 900, 'anh': ''}
            ]
          };
        case 'dsBanDich':
          return [
            {'ten': 'vid00000000_en_vi.json', 'id': 'vid00000000', 'byte': 70000, 'sua': 2},
            {'ten': 'vid00000002_en_vi.json', 'id': 'vid00000002', 'byte': 610000, 'sua': 1},
          ];
      }
      return null;
    });
  }

  testWidgets('yt trang chu', (t) async {
    SharedPreferences.setMockInitialValues({});
    await LichSu.ghi(const VideoYt(id: 'vid00000000', ten: 'How Film Editors Use Scene Transitions to Tell a Story', kenh: 'Frame School', giay: 1066), 600000);
    giaYt();
    await may(t);
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: chuDe(Brightness.dark), home: const ManHinhYoutube()));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('yt_trang_chu.png'));
    await t.tap(find.byKey(const Key('tab_daDich')));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('yt_da_dich.png'));
  });

  for (final b in Brightness.values) {
    testWidgets('phat hang nut ${b.name}', (t) async {
      SharedPreferences.setMockInitialValues({'kieuPhat': 'a'});
      d.giaLap();
      DichBai.ban.datLai();
      d.banDichLoi = d.banDich(2);
      d.tienDoLoi = {'dang': true, 'id': 'TKXBAaQB03U', 'giaiDoan': 'dich', 'xong': 2, 'tong': 3, 'nha': 'Gemini'};
      await DichBai.ban.nap('TKXBAaQB03U', 'en', 'vi');
      await may(t);
      await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: chuDe(b), home: ManHinhPhat(pd: d.pd(), taoKhung: KhungGia.tao)));
      await t.pumpAndSettle();
      KhungGia.cuoi!.vt.add(5500);
      await t.pump(const Duration(milliseconds: 200));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('phat_hang_nut_${b.name}.png'));
      d.tienDoLoi = {'dang': false};
      DichBai.ban.datLai();
    });
  }

  testWidgets('phat ngang 2 dong', (t) async {
    SharedPreferences.setMockInitialValues({'phuDeHaiDong': true});
    d.giaLap();
    DichBai.ban.datLai();
    d.banDichLoi = d.banDich(3);
    await DichBai.ban.nap('TKXBAaQB03U', 'en', 'vi');
    await may(t, ngang: true);
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: chuDe(Brightness.dark), home: ManHinhPhat(pd: d.pd(), taoKhung: KhungGia.tao)));
    await t.pumpAndSettle();
    KhungGia.cuoi!.vt.add(5500);
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('phat_ngang.png'));
  });
}
