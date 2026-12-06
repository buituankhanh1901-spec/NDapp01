// 1.6.6.2: chụp trang kênh (Trang chủ, Shorts, Danh sách phát, Giới thiệu), thẻ Tiếp theo đã cuộn, bảng cài đặt (CHUP=1).
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dich_bai.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/man_hinh_kenh.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/youtube.dart';
import '../dich_bai_test.dart' as d;
import '../kenh_test.dart' show kenhGia, vd;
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
      final a = (c.arguments as Map?) ?? const {};
      switch (c.method) {
        case 'ytKenh':
          return kenhGia;
        case 'ytTheKenh':
          return switch (a['ma']) {
            'kS' => {'muc': [for (var i = 0; i < 6; i++) vd('s000000000$i', ngan: true)], 'ds': [], 'tiep': null},
            'kP' => {
                'muc': [],
                'ds': [for (final x in ['TÓM TẮT', 'REVIEW PHIM', 'MEME ANIME']) {'url': 'https://www.youtube.com/playlist?list=$x', 'ten': x, 'kenh': 'Mèo Nghèo', 'so': 7, 'anh': ''}],
                'tiep': null
              },
            _ => {'muc': [for (var i = 0; i < 6; i++) vd('v000000000$i')], 'ds': [], 'tiep': null},
          };
        case 'ytThongTin':
          return {
            'id': 'TKXBAaQB03U', 'ten': 'How Film Editors Use Scene Transitions', 'kenh': 'Frame School', 'kenhUrl': 'https://youtube.com/channel/x', 'kenhAnh': '', 'kenhSub': 1270000,
            'lienQuan': [for (var i = 0; i < 8; i++) {'id': 'vid0000000$i', 'ten': 'Related video number $i about film editing', 'kenh': 'The Diary Of A CEO', 'xem': 3100000 - i * 300000, 'giay': 3600}]
          };
        case 'tienDoDichBai':
          return d.tienDoLoi;
        case 'layBanDich':
          return d.banDichLoi;
      }
      return null;
    });
  }

  testWidgets('kenh 1662', (t) async {
    SharedPreferences.setMockInitialValues({});
    PhienPhat.ban.datLai();
    gia();
    await may(t);
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: chuDe(Brightness.dark), home: const ManHinhKenh(kenh: KenhYt(url: 'https://www.youtube.com/channel/UCmeo', ten: 'Mèo Nghèo'))));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1662_kenh_trangchu.png'));
    for (final l in ['shorts', 'playlists', 'gioiThieu']) {
      await t.ensureVisible(find.byKey(Key('the_$l')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key('the_$l')));
      await t.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1662_kenh_$l.png'));
    }
  });

  testWidgets('tiep theo 1662', (t) async {
    SharedPreferences.setMockInitialValues({'kieuPhat': 'a'});
    PhienPhat.ban.datLai();
    taoKhungMacDinh = KhungGoc.taoGoc;
    gia();
    DichBai.ban.datLai();
    d.banDichLoi = d.banDich(2);
    await DichBai.ban.nap('TKXBAaQB03U', 'en', 'vi');
    await may(t);
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: chuDe(Brightness.dark), home: ManHinhPhat(pd: d.pd(), video: const VideoYt(id: 'TKXBAaQB03U', ten: 'How Film Editors Use Scene Transitions', kenh: 'Frame School', giay: 600))));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byKey(const Key('tabTiepTheo')));
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1662_tiep.png'));
    await t.drag(find.byKey(const Key('dsTiepTheo')), const Offset(0, -300));
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1662_tiep_cuon.png'));
    await t.pumpWidget(const SizedBox());
    PhienPhat.ban.datLai();
  });
}
