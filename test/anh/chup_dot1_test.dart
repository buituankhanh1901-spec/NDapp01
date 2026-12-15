// 1.8.0 đợt 1: chụp các tờ mới trên nhiều cỡ màn (CHUP=1) — bắt tràn chữ, để soi màu bố cục.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/youtube.dart';
import '../trang_xem_k_test.dart' show KhungNet;
import '../trinh_phat_test.dart' show KhungGia, pdGia;
import 'chup_test.dart' show napPhong;

void main() {
  if (Platform.environment['CHUP'] != '1') return;
  setUpAll(napPhong);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CoDoNet.chon.value = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      switch (c.method) {
        case 'ytThongTin':
          return {'id': 'GJLlxj_dtq8', 'ten': 'Vì sao bầu trời có màu xanh?', 'kenh': 'Kênh khoa học', 'moTa': '', 'lienQuan': []};
        case 'mangDiDong':
          return true;
      }
      return null;
    });
  });

  const co = <(String, Size, double)>[('vua360', Size(360, 780), 1.0), ('nho320_chu13', Size(320, 568), 1.3)];
  for (final (ten, kt, chu) in co) {
    testWidgets('đợt 1 $ten', (t) async {
      const dpr = 2.75;
      t.view.devicePixelRatio = dpr;
      t.view.physicalSize = kt * dpr;
      t.view.padding = const FakeViewPadding(top: 30 * dpr, bottom: 48 * dpr);
      t.view.viewPadding = t.view.padding;
      t.platformDispatcher.textScaleFactorTestValue = chu;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      PhienPhat.ban.dong();
      await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, home: ManHinhPhat(pd: pdGia(12), video: const VideoYt(id: 'GJLlxj_dtq8', ten: 'Vì sao bầu trời có màu xanh?', kenh: 'Kênh khoa học'), taoKhung: KhungNet.tao)));
      await t.pumpAndSettle();
      final man = find.byType(MaterialApp);
      Future<void> dong() async {
        await t.tapAt(const Offset(5, 40));
        await t.pumpAndSettle();
      }
      // 4G hỏi khi video bắt đầu chạy
      KhungGia.cuoi!.vt.add(10500);
      await t.pumpAndSettle();
      if (find.byKey(const Key('nutVanXem')).evaluate().isNotEmpty) {
        // chỉ hỏi một lần mỗi lần mở app → chạy riêng từng cỡ để chụp
        await expectLater(man, matchesGoldenFile('d1_${ten}_4g.png'));
        await t.tap(find.byKey(const Key('nutVanXem')));
        await t.pumpAndSettle();
      }
      // bánh răng
      await t.tapAt(t.getCenter(find.byKey(const ValueKey('khungVideo'))));
      await t.pump(const Duration(milliseconds: 400));
      if (find.byKey(const Key('nutCaiDat')).hitTestable().evaluate().isEmpty) {
        await t.tapAt(t.getCenter(find.byKey(const ValueKey('khungVideo'))));
        await t.pump(const Duration(milliseconds: 400));
      }
      await expectLater(man, matchesGoldenFile('d1_${ten}_xem.png'));
      await t.tap(find.byKey(const Key('nutCaiDat')));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('ccChinhLech')), 200, scrollable: find.ancestor(of: find.byKey(const Key('ccBoIm')), matching: find.byType(Scrollable)).first);
      await t.pumpAndSettle();
      await expectLater(man, matchesGoldenFile('d1_${ten}_banhrang.png'));
      await t.tap(find.byKey(const Key('ccChinhLech')));
      await t.pumpAndSettle();
      await expectLater(man, matchesGoldenFile('d1_${ten}_lech.png'));
      await t.tap(find.byKey(const Key('nutKhopNhanh')));
      await t.pumpAndSettle();
      await expectLater(man, matchesGoldenFile('d1_${ten}_lech2.png'));
      Navigator.of(t.element(find.byKey(const Key('oKhopNhanh')))).pop();
      await t.pumpAndSettle();
      Navigator.of(t.element(find.byKey(const Key('ccBoIm')))).pop();
      await t.pumpAndSettle();
      // âm thanh
      await t.ensureVisible(find.byKey(const Key('nutAmLuongK')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('nutAmLuongK')));
      await t.pumpAndSettle();
      t.widget<Slider>(find.byKey(const Key('amLuongVideo'))).onChanged!(160);
      await t.pumpAndSettle();
      await expectLater(man, matchesGoldenFile('d1_${ten}_am.png'));
      await dong();
      await t.ensureVisible(find.byKey(const Key('nutChiaSeK')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('nutChiaSeK')), warnIfMissed: false);
      await t.pumpAndSettle();
      if (find.byKey(const Key('ccTuGiay')).evaluate().isNotEmpty) await expectLater(man, matchesGoldenFile('d1_${ten}_chiase.png'));
      await t.pumpWidget(const SizedBox());
      PhienPhat.ban.dong();
    });
  }
}
