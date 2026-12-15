// Kiểm tra bố cục trên nhiều cỡ màn (CHUP=1): bắt tràn chữ / tràn khung, chụp ảnh từng cỡ.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dich_song_ngu/logo.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/man_hinh_youtube.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import '../phien_phat_test.dart' show KhungGoc;
import '../trinh_phat_test.dart' show pdGia;
import 'chup_test.dart' show napPhong;

Map vd(int i) => {'id': 'vid${'$i'.padLeft(8, '0')}', 'ten': 'Video số $i: tiêu đề khá dài để xem xuống dòng thế nào', 'kenh': 'Kênh khoa học', 'xem': 1200000 + i, 'luc': '${i + 1} ngày trước', 'giay': 600 + i * 47, 'anh': ''};

void main() {
  if (Platform.environment['CHUP'] != '1') return;
  setUpAll(napPhong);
  setUp(() {
    taoKhungMacDinh = KhungGoc.taoGoc;
    SharedPreferences.setMockInitialValues({'kenhTheoDoi': '[{"url":"https://yt/A","ten":"Kênh khoa học","anh":""},{"url":"https://yt/B","ten":"Tin tiếng Anh","anh":""}]'});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      switch (c.method) {
        case 'ytThinhHanh':
        case 'ytTim':
          return {'muc': [for (var i = 0; i < 8; i++) vd(i)], 'tiep': null};
        case 'ytKenh':
          return {'url': 'https://yt/A', 'ten': 'Kênh', 'muc': [for (var i = 0; i < 3; i++) vd(i + 10)], 'tiep': null, 'the': []};
        case 'ytThongTin':
          return {'id': 'GJLlxj_dtq8', 'ten': 'Vì sao bầu trời có màu xanh?', 'kenh': 'Kênh khoa học', 'moTa': 'Mô tả', 'luc': '3 ngày trước', 'chuong': [], 'the': [], 'thich': 1200, 'lienQuan': [for (var i = 0; i < 4; i++) vd(i + 20)]};
        case 'dsBanDich':
        case 'taiTienDo':
          return <Object?>[];
      }
      return null;
    });
  });

  const co = <(String, Size, double)>[
    ('nho320', Size(320, 568), 1.0),
    ('nho320_chu13', Size(320, 568), 1.3),
    ('vua360', Size(360, 780), 1.0),
    ('lon412_chu13', Size(412, 915), 1.3),
    ('gap673', Size(673, 841), 1.0),
    ('bang800', Size(800, 1280), 1.0),
    ('ngang915', Size(915, 412), 1.0),
    ('bangngang1280', Size(1280, 800), 1.0),
  ];
  for (final (ten, kt, chu) in co) {
    testWidgets('cỡ $ten', (t) async {
      const dpr = 2.75;
      t.view.devicePixelRatio = dpr;
      t.view.physicalSize = kt * dpr;
      t.view.padding = const FakeViewPadding(top: 30 * dpr, bottom: 48 * dpr);
      t.view.viewPadding = t.view.padding;
      t.platformDispatcher.textScaleFactorTestValue = chu;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      PhienPhat.ban.dong();
      await t.pumpWidget(const MaterialApp(debugShowCheckedModeBanner: false, home: ManHinhYoutube()));
      await t.pumpAndSettle();
      await t.runAsync(() => precacheImage(const AssetImage(kLogo), t.element(find.byType(ManHinhYoutube)))); // 1.7.6: logo đầu trang
      await t.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('co_${ten}_chu.png'));
      for (final (i, tab) in [(2, 'kenh'), (3, 'toi')]) {
        await t.tap(find.byKey(Key('theK_$i')));
        await t.pumpAndSettle();
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('co_${ten}_$tab.png'));
      }
      await t.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          home: ManHinhPhat(pd: pdGia(12), video: const VideoYt(id: 'GJLlxj_dtq8', ten: 'Vì sao bầu trời có màu xanh?', kenh: 'Kênh khoa học', xem: 1200000), taoKhung: KhungGoc.taoGoc)));
      await t.pumpAndSettle();
      PhienPhat.ban.daQua.add(const VideoYt(id: 'TRUOC000001', ten: 'Video trước', kenh: 'K')); // 1.7.9: có video trước → hiện nút
      final kv = find.byKey(const ValueKey('khungVideo'));
      if (kv.evaluate().isNotEmpty) await t.tapAt(t.getTopLeft(kv) + const Offset(90, 100));
      await t.pump(const Duration(milliseconds: 400));
      if (kv.evaluate().isNotEmpty && find.byKey(const Key('nutVideoTruoc')).evaluate().isEmpty) {
        await t.tapAt(t.getTopLeft(find.byKey(const ValueKey('khungVideo'))) + const Offset(90, 100));
        await t.pump(const Duration(milliseconds: 400));
      }
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('co_${ten}_xem.png'));
      await t.pumpWidget(const SizedBox());
      PhienPhat.ban.dong();
    });
  }
}
