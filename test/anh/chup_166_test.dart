// 1.6.6: chụp màn phát (dòng kênh, thẻ, nút CC/bánh răng), bảng cài đặt, menu ⋮, thanh phát nhỏ (chỉ chạy khi CHUP=1).
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dich_bai.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/man_hinh_youtube.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/thanh_phat_nho.dart';
import 'package:dich_song_ngu/youtube.dart';
import '../dich_bai_test.dart' as d;
import '../phien_phat_test.dart' show KhungGoc;
import 'chup_test.dart' show napPhong, chuDe;

void main() {
  if (Platform.environment['CHUP'] != '1') return;
  setUpAll(napPhong);
  Future<void> may(WidgetTester t) async {
    const dpr = 2.75;
    t.view.devicePixelRatio = dpr;
    t.view.physicalSize = const Size(392, 850) * dpr;
    t.view.padding = const FakeViewPadding(top: 30 * dpr, bottom: 48 * dpr);
    t.view.viewPadding = t.view.padding;
    addTearDown(t.view.reset);
  }

  void gia() {
    d.giaLap();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      switch (c.method) {
        case 'ytThongTin':
          return {
            'id': 'TKXBAaQB03U', 'ten': 'How Film Editors Use Scene Transitions', 'kenh': 'Frame School', 'kenhUrl': 'https://youtube.com/channel/x', 'kenhAnh': '', 'kenhSub': 1270000,
            'lienQuan': [
              for (var i = 0; i < 4; i++) {'id': 'vid0000000$i', 'ten': ['Are we Creating Alien Beings? - Geoffrey Hinton', 'Palmer Luckey on War 2.0', 'The Power of Now', 'Lighting for Beginners'][i], 'kenh': 'The Diary Of A CEO', 'xem': 3100000 - i * 700000, 'giay': 3600}
            ]
          };
        case 'ytTaiTro_boDi':
          return {'ds': [[60000, 75000]]};
        case 'tienDoDichBai':
          return d.tienDoLoi;
        case 'layBanDich':
          return d.banDichLoi;
      }
      return null;
    });
  }

  for (final b in Brightness.values) {
    testWidgets('phat 166 ${b.name}', (t) async {
      SharedPreferences.setMockInitialValues({'kieuPhat': 'a'});
      PhienPhat.ban.datLai();
      taoKhungMacDinh = KhungGoc.taoGoc;
      gia();
      DichBai.ban.datLai();
      d.banDichLoi = d.banDich(2);
      await DichBai.ban.nap('TKXBAaQB03U', 'en', 'vi');
      await may(t);
      await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: chuDe(b), home: ManHinhPhat(pd: d.pd(), video: const VideoYt(id: 'TKXBAaQB03U', ten: 'How Film Editors Use Scene Transitions', kenh: 'Frame School', giay: 600))));
      await t.pump(const Duration(milliseconds: 300));
      KhungGoc.cuoiGoc!.vt.add(5500);
      await t.pump(const Duration(milliseconds: 300));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('p166_phat_${b.name}.png'));
      await t.tap(find.byKey(const Key('tabTiepTheo')));
      await t.pump(const Duration(milliseconds: 300));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('p166_tiep_${b.name}.png'));
      await t.tap(find.byKey(const Key('nutCaiDat')).hitTestable().evaluate().isEmpty ? find.byKey(const Key('khungGia')) : find.byKey(const Key('nutCaiDat')));
      await t.pump(const Duration(milliseconds: 300));
      if (find.byKey(const Key('tocDo_1.5')).evaluate().isEmpty) {
        await t.tap(find.byKey(const Key('nutCaiDat')));
        await t.pump(const Duration(milliseconds: 500));
      }
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('p166_caidat_${b.name}.png'));
      await t.pumpWidget(const SizedBox());
      PhienPhat.ban.datLai();
    });
  }

  testWidgets('mini va menu', (t) async {
    SharedPreferences.setMockInitialValues({});
    PhienPhat.ban.datLai();
    gia();
    await may(t);
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: chuDe(Brightness.dark),
      navigatorKey: khoaDieuHuong,
      builder: (_, c) => Stack(children: [c!, const ThanhPhatNho()]),
      home: const ManHinhYoutube(),
    ));
    await t.pump(const Duration(milliseconds: 300));
    PhienPhat.ban.moKhung(const VideoYt(id: 'TKXBAaQB03U', ten: 'How Film Editors Use Scene Transitions', kenh: 'Frame School', giay: 600), 0, KhungGoc.taoGoc);
    PhienPhat.ban.ms = 200000;
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p166_mini.png'));
    PhienPhat.ban.datLai();
  });

  testWidgets('6661 hoc, caidat, loc', (t) async {
    SharedPreferences.setMockInitialValues({'kieuPhat': 'a'});
    PhienPhat.ban.datLai();
    taoKhungMacDinh = KhungGoc.taoGoc;
    gia();
    DichBai.ban.datLai();
    d.banDichLoi = d.banDich(3);
    await DichBai.ban.nap('TKXBAaQB03U', 'en', 'vi');
    await PhienPhat.ban.datHocTap(true);
    await may(t);
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: chuDe(Brightness.dark), home: ManHinhPhat(pd: d.pd(), video: const VideoYt(id: 'TKXBAaQB03U', ten: 'How Film Editors Use Scene Transitions', kenh: 'Frame School', giay: 600))));
    await t.pump(const Duration(milliseconds: 300));
    KhungGoc.cuoiGoc!.vt.add(5500);
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p6661_hoc.png'));
    await t.tap(find.byKey(const Key('nutCaiDat')));
    await t.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p6661_caidat.png'));
    await t.pumpWidget(const SizedBox());
    PhienPhat.ban.datLai();
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: chuDe(Brightness.dark), home: const ManHinhYoutube()));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const Key('nutLoc')));
    await t.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p6661_loc.png'));
  });
}
