// 1.9.0: chụp các màn mới trên nhiều cỡ màn (CHUP=1) — bắt tràn chữ, để soi màu bố cục.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/man_hinh_youtube.dart' show chuDeToi;
import 'package:dich_song_ngu/man_thu_vien.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/youtube.dart';
import '../trang_xem_k_test.dart' show KhungNet;
import '../trinh_phat_test.dart' show KhungGia, pdGia;
import 'chup_test.dart' show napPhong;

void main() {
  if (Platform.environment['CHUP'] != '1') return;
  setUpAll(napPhong);
  final tra = <String, Object?>{
    'tvCoQuyen': true,
    'tvThuMuc': {
      'tong': 244,
      'ds': [
        for (final (i, t, so, kt) in [(1, 'Camera', 132, 3100000000), (2, 'Download', 18, 2400000000), (3, 'Zalo', 46, 640000000), (4, 'Phim', 12, 14200000000), (5, 'Ghi màn hình', 9, 420000000)])
          {'id': '$i', 'ten': t, 'so': so, 'kt': kt, 'anh': ''}
      ]
    },
    'omDs': [
      {'ten': 'NAS-NhaToi', 'host': '192.168.1.10', 'user': 'a'}
    ],
    'omQuet': [
      {'host': '192.168.1.31', 'ten': 'DESKTOP-KHANH'}
    ],
    'riengCoPin': true,
    'riengCoVanTay': true,
    'riengVanTay': 'huy',
    'tvDs': [
      {'ma': 'cast:1', 'ten': 'Phòng khách', 'loai': 'cast'},
      {'ma': 'dlna:2', 'ten': '[TV] Samsung 7 Series', 'loai': 'dlna'}
    ],
    'tvPhat': 'ok',
    'tvTrangThai': {'dang': true, 'ms': 12000, 'chay': true},
    'pgKhaNang': {'hdr10': true, 'hlg': true, 'hdr10p': false, 'dv': false, 'atmos': true, 'dolby': true, 'dts': false},
  };
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CoDoNet.chon.value = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async => tra[c.method]);
  });

  const co = <(String, Size, double)>[('vua360', Size(360, 780), 1.0), ('nho320_chu13', Size(320, 568), 1.3)];
  for (final (ten, kt, chu) in co) {
    testWidgets('1.9.0 $ten', (t) async {
      const dpr = 2.75;
      t.view.devicePixelRatio = dpr;
      t.view.physicalSize = kt * dpr;
      t.view.padding = const FakeViewPadding(top: 30 * dpr, bottom: 48 * dpr);
      t.view.viewPadding = t.view.padding;
      t.platformDispatcher.textScaleFactorTestValue = chu;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final man = find.byType(MaterialApp);
      Future<void> chup(Widget w, String ma) async {
        await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: chuDeToi(), home: Scaffold(backgroundColor: const Color(0xFF141416), body: w)));
        await t.pumpAndSettle();
        await expectLater(man, matchesGoldenFile('b190_${ten}_$ma.png'));
      }

      await chup(const SingleChildScrollView(child: Padding(padding: EdgeInsets.only(top: 40), child: OThuVien())), 'thuvien');
      await chup(const ManTrongMay(), 'trongmay');
      await chup(const ManMayTinh(), 'maytinh');
      await chup(const ManRiengTu(), 'pin');
      // màn phát file: TV + bánh răng
      PhienPhat.ban.dong();
      await t.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          home: ManHinhPhat(
              pd: const PhuDeVideo(id: 'tep_0123456789abcdef', ten: 'Interstellar.mkv', ma: 'auto'),
              video: const VideoYt(id: 'tep_0123456789abcdef', ten: 'Interstellar (2014) 1080p BluRay x265.mkv', kenh: 'Trong máy · Phim'),
              taoKhung: KhungNet.tao)));
      await t.pumpAndSettle();
      if (find.byKey(const Key('nutTv')).hitTestable().evaluate().isEmpty) {
        await t.tapAt(t.getCenter(find.byKey(const ValueKey('khungVideo'))));
        await t.pump(const Duration(milliseconds: 400));
      }
      await t.tap(find.byKey(const Key('nutTv')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 800));
      await t.pump(const Duration(milliseconds: 300));
      await expectLater(man, matchesGoldenFile('b190_${ten}_tvchon.png'));
      await t.tap(find.byKey(const Key('tv_cast:1')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 1200));
      await expectLater(man, matchesGoldenFile('b190_${ten}_tvdang.png'));
      await t.tap(find.byKey(const Key('nutNgatTv')), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 300));
      if (find.byKey(const Key('nutCaiDat')).hitTestable().evaluate().isEmpty) {
        await t.tapAt(t.getCenter(find.byKey(const ValueKey('khungVideo'))));
        await t.pump(const Duration(milliseconds: 400));
      }
      await t.tap(find.byKey(const Key('nutCaiDat')));
      await t.pumpAndSettle();
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('ccHdr')), 200, scrollable: find.ancestor(of: find.byKey(const Key('ccHdr')), matching: find.byType(Scrollable)).first);
      await t.pumpAndSettle();
      await expectLater(man, matchesGoldenFile('b190_${ten}_giaima.png'));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 2));
      PhienPhat.ban.dong();
      // 1.9.1: phụ đề trên hình ở màn dọc
      await PhienPhat.ban.datPdTrenHinh(true);
      await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, home: ManHinhPhat(pd: pdGia(12), video: const VideoYt(id: 'GJLlxj_dtq8', ten: 'Vì sao bầu trời có màu xanh?', kenh: 'Kênh khoa học'), taoKhung: KhungNet.tao)));
      await t.pumpAndSettle();
      KhungGia.cuoi!.vt.add(10500);
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
      for (var i = 0; i < 3 && find.byKey(const Key('cuChiPhuDeDoc')).evaluate().isEmpty; i++) {
        await t.tapAt(t.getTopRight(find.byKey(const ValueKey('khungVideo'))) + Offset(-20, t.getSize(find.byKey(const ValueKey('khungVideo'))).height * 0.45));
        await t.pump(const Duration(milliseconds: 600));
      }
      await t.pump(const Duration(milliseconds: 300));
      await expectLater(man, matchesGoldenFile('b190_${ten}_pdtren.png'));
      await PhienPhat.ban.datPdTrenHinh(false);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 2));
      PhienPhat.ban.dong();
    });
  }
}
