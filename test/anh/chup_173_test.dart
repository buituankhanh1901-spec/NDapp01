// 1.7.3: chụp trang K (CHUP=1) cho cổng chuan-mau-bo-cuc.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/man_hinh_youtube.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/cai_dat_ai.dart';
import 'package:dich_song_ngu/man_hinh_ai.dart';
import 'package:dich_song_ngu/man_hinh_kenh.dart';
import 'package:dich_song_ngu/man_cho.dart';
import 'package:dich_song_ngu/thanh_phat_nho.dart';
import '../phien_phat_test.dart' show KhungGoc;
import '../trinh_phat_test.dart' show pdGia;
import 'chup_test.dart' show napPhong;

Map vd(int i, String ten) => {'id': 'vid${'$i'.padLeft(8, '0')}', 'ten': ten, 'kenh': 'Kênh khoa học', 'xem': 1200000 + i * 3100, 'luc': '${i + 1} ngày trước', 'giay': 600 + i * 47, 'anh': ''};

void main() {
  if (Platform.environment['CHUP'] != '1') return;
  setUpAll(napPhong);
  const ten = [
    'Vì sao bầu trời có màu xanh? Giải thích dễ hiểu',
    'Học tiếng Anh qua tin tức: 10 phút mỗi ngày',
    'Lịch sử con đường tơ lụa',
    'Cách não bộ ghi nhớ một từ mới',
    'Kinh tế học cho người mới bắt đầu',
    'Thiên văn: một ngày trên sao Hỏa',
  ];
  setUp(() {
    taoKhungMacDinh = KhungGoc.taoGoc; // ảnh chụp không dùng trình phát YouTube thật
    SharedPreferences.setMockInitialValues({
      'kenhTheoDoi': '[{"url":"https://yt/A","ten":"Kênh khoa học","anh":""},{"url":"https://yt/B","ten":"Tin tiếng Anh","anh":""}]',
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      switch (c.method) {
        case 'ytTimLoc':
          return {'muc': [for (var i = 0; i < 6; i++) vd(i, ten[i])], 'kenh': [{'url': 'https://yt/A', 'ten': 'Kênh khoa học', 'sub': 1250000, 'so': 412}], 'ds': [], 'tiep': null};
        case 'ytThinhHanh':
        case 'ytTim':
          return {'muc': [for (var i = 0; i < 6; i++) vd(i, ten[i])], 'tiep': null};
        case 'ytKenh':
          return {'url': 'https://yt/A', 'ten': 'Lofi Cinema', 'muc': [for (var i = 0; i < 3; i++) vd(i + 10, ten[i])], 'tiep': null, 'the': [{'loai': 'shorts', 'ma': 's1'}]};
        case 'dsBanDich':
          return <Object?>[];
        case 'taiTienDo':
          return <Object?>[];
        case 'ytThongTin':
          return {
            'id': 'GJLlxj_dtq8',
            'ten': 'Vì sao bầu trời có màu xanh?',
            'kenh': 'Kênh khoa học',
            'moTa': 'Ánh sáng mặt trời gồm nhiều màu.\n00:30 Tán xạ Rayleigh\n02:10 Hoàng hôn',
            'luc': '3 ngày trước',
            'chuong': [
              {'ms': 0, 'ten': 'Mở đầu'},
              {'ms': 14000, 'ten': 'Tán xạ'}
            ],
            'the': ['khoahoc'],
            'thich': 1200,
            'lienQuan': [],
          };
        case 'dichChu':
          return {'kq': (c.arguments as Map)['chu']};
        case 'ytTheKenh':
          return {'muc': [for (var i = 0; i < 3; i++) {'id': 'clip0000${i}aa', 'ten': 'Kể chuyện trong khoảng trống #làm phim', 'giay': 0, 'ngan': true}], 'tiep': null};
      }
      return null;
    });
  });

  Future<void> may(WidgetTester t, {Size co = const Size(392, 850), double chu = 1}) async {
    const dpr = 2.75;
    t.view.devicePixelRatio = dpr;
    t.view.physicalSize = co * dpr;
    t.view.padding = const FakeViewPadding(top: 30 * dpr, bottom: 48 * dpr);
    t.view.viewPadding = t.view.padding;
    t.platformDispatcher.textScaleFactorTestValue = chu;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  }

  testWidgets('trang K', (t) async {
    await may(t);
    await t.pumpWidget(const MaterialApp(debugShowCheckedModeBanner: false, home: ManHinhYoutube()));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p173_trangchu.png'));
    for (final (i, ten) in [(1, 'clip'), (2, 'kenh'), (3, 'toi')]) {
      await t.tap(find.byKey(Key('theK_$i')));
      await t.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('p173_$ten.png'));
    }
  });

  testWidgets('trang K máy nhỏ chữ to', (t) async {
    await may(t, co: const Size(320, 640), chu: 1.3);
    await t.pumpWidget(const MaterialApp(debugShowCheckedModeBanner: false, home: ManHinhYoutube()));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p173_nho_trangchu.png'));
  });

  testWidgets('trang xem K', (t) async {
    await may(t);
    PhienPhat.ban.dong();
    await t.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        home: ManHinhPhat(pd: pdGia(12), video: const VideoYt(id: 'GJLlxj_dtq8', ten: 'Vì sao bầu trời có màu xanh?', kenh: 'Kênh khoa học', xem: 1200000), taoKhung: KhungGoc.taoGoc)));
    await t.pumpAndSettle();
    KhungGoc.cuoiGoc!.vt.add(14200);
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p173_xem.png'));
    await t.ensureVisible(find.byKey(const Key('oMoTa')));
    await t.tap(find.byKey(const Key('oMoTa')));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p173_xem_mota.png'));
    await t.ensureVisible(find.byKey(const Key('theK_tomtat')));
    await t.tap(find.byKey(const Key('theK_tomtat')));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p173_xem_tomtat.png'));
    await t.ensureVisible(find.byKey(const Key('theK_chuong')));
    await t.tap(find.byKey(const Key('theK_chuong')));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p173_xem_chuong.png'));
    await t.drag(find.byKey(const Key('dsCauPhat')), const Offset(0, 2000));
    await t.pumpAndSettle();
    if (find.byKey(const Key('nutCaiDat')).hitTestable().evaluate().isEmpty) {
      await t.tapAt(t.getTopLeft(find.byKey(const ValueKey('khungVideo'))) + const Offset(90, 120));
      await t.pump(const Duration(milliseconds: 400));
    }
    await t.tap(find.byKey(const Key('nutCaiDat')));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p173_xem_caidat.png'));
  });

  testWidgets('tìm Ctrl+F + 3 kiểu', (t) async {
    await may(t);
    PhienPhat.ban.dong();
    await t.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        home: ManHinhPhat(pd: pdGia(12), video: const VideoYt(id: 'GJLlxj_dtq8', ten: 'Vì sao bầu trời có màu xanh?', kenh: 'Kênh khoa học'), taoKhung: KhungGoc.taoGoc)));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('oTimLoi')));
    await t.enterText(find.byKey(const Key('oTimLoi')), 'number 1');
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1732_tim.png'));
    await t.drag(find.byKey(const Key('dsCauPhat')), const Offset(0, 5000));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('timDong')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('kieuK_c')));
    await t.tap(find.byKey(const Key('kieuK_c')));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1732_kieuC.png'));
    await t.tap(find.byKey(const Key('kieuK_b')));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1732_kieuB.png'));
  });

  testWidgets('cổng AI nhiều nhà', (t) async {
    await may(t);
    SharedPreferences.setMockInitialValues({'aiNhaCC': 'groq', 'aiKhoa_groq': 'g', 'aiKhoa_gemini': 'k', 'dichBai_gemini': true});
    final c = await CaiDatAi.doc();
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(brightness: Brightness.dark, useMaterial3: true, fontFamily: 'Roboto'), home: ManHinhAi(caiDat: c, goc: 'en', dich: 'vi')));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1733_congai.png'));
  });

  testWidgets('clip bố cục mới', (t) async {
    await may(t);
    PhienPhat.ban.dong();
    taoKhungMacDinh = KhungGoc.taoGoc;
    await t.pumpWidget(const MaterialApp(debugShowCheckedModeBanner: false, home: ManHinhYoutube()));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('theK_1')));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1734_clip.png'));
    await t.tap(find.byKey(const Key('theK_0')));
    await t.pumpAndSettle();
  });

  testWidgets('1.7.3.8 mục 1-16', (t) async {
    await may(t);
    PhienPhat.ban.dong();
    // 1-6: bộ lọc tìm kiếm + giọng nói
    await t.pumpWidget(const MaterialApp(debugShowCheckedModeBanner: false, home: ManHinhTim(tuKhoa: 'bầu trời')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('nutLocTim')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('loc_dai_3')));
    await t.tap(find.byKey(const Key('loc_ngay_4')));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1738_loc.png'));
    await t.tap(find.byKey(const Key('locApDung')));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1738_kq.png'));
    // 9: clip không chữ
    taoKhungMacDinh = KhungGoc.taoGoc;
    await t.pumpWidget(const MaterialApp(debugShowCheckedModeBanner: false, home: ManHinhYoutube()));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('theK_1')));
    await t.pumpAndSettle();
    await t.tap(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('clipKhongChu_')).first);
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1738_clipkhongchu.png'));
    await t.tap(find.byKey(const Key('theK_0')));
    await t.pumpAndSettle();
    // 12: tìm trong kênh
    await t.pumpWidget(const MaterialApp(debugShowCheckedModeBanner: false, home: TimTrongKenh(kenh: KenhYt(url: 'https://yt/A', ten: 'Kênh khoa học'), goc: 'en', dich: 'vi')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('oTimKenh')), 'bầu trời');
    await t.tap(find.byKey(const Key('nutTimKenh')));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1738_timkenh.png'));
    // 11: khung nổi
    await t.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        navigatorKey: khoaDieuHuong,
        builder: (_, c) => Stack(children: [c!, const ThanhPhatNho()]),
        home: const ManHinhYoutube()));
    await t.pumpAndSettle();
    khoaDieuHuong.currentState!.push(MaterialPageRoute(builder: (_) => ManHinhPhat(pd: pdGia(12), video: const VideoYt(id: 'GJLlxj_dtq8', ten: 'Vì sao bầu trời có màu xanh?', kenh: 'Kênh khoa học'), taoKhung: KhungGoc.taoGoc)));
    await t.pumpAndSettle();
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('miniNoi')));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1738_khungnoi.png'));
    ThanhPhatNho.noi.value = false;
    PhienPhat.ban.dong();
    await t.pumpAndSettle();
  });

  testWidgets('1.7.3.9 màn chờ', (t) async {
    await may(t);
    ManChoK.epHien = true;
    await t.pumpWidget(const MaterialApp(debugShowCheckedModeBanner: false, home: ManChoK()));
    await t.runAsync(() => precacheImage(const AssetImage('assets/logo/vet.png'), t.element(find.byType(ManChoK))));
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1739_mancho.png'));
    await t.pump(const Duration(seconds: 3));
    ManChoK.epHien = false;
  });
}
