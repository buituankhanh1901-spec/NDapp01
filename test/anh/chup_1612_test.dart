// 1.6.12: chụp dải kênh, thẻ Kênh, nút Lưu + bảng Lưu ở màn phát, logo màn chính + trang Ủng hộ (CHUP=1).
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dich_bai.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/logo.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/man_hinh_youtube.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/ung_ho.dart';
import 'package:dich_song_ngu/youtube.dart';
import '../dich_bai_test.dart' as d;
import '../phien_phat_test.dart' show KhungGoc;
import 'chup_test.dart' show napPhong, chuDe;

const _ten = ['The Diary Of A CEO', 'Lex Fridman', 'Veritasium', 'Kurzgesagt', 'MKBHD', 'Huberman Lab', 'TED', 'Ali Abdaal', 'Fireship', '3Blue1Brown', 'Vsauce', 'Mark Rober'];
String _u(String t) => 'https://yt/${t.replaceAll(' ', '')}';
Map _v(String id, String kenh) => {'id': id, 'ten': 'Tập mới nhất của $kenh: cuộc trò chuyện dài về công việc', 'kenh': kenh, 'xem': 1200000, 'luc': '2 giờ trước', 'giay': 3600, 'anh': ''};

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
        case 'ytThinhHanh':
          return {'muc': [_v('th000000001', 'TED')], 'tiep': null};
        case 'ytKenh':
          final u = a['url'] as String;
          final t = _ten.firstWhere((x) => _u(x) == u, orElse: () => 'X');
          return {'url': u, 'ten': t, 'muc': [for (var i = 0; i < 3; i++) _v('${t.hashCode.abs()}'.padRight(10, '0').substring(0, 10) + '$i', t)], 'tiep': null, 'the': []};
        case 'dsBanDich':
          return [];
        case 'ytThongTin':
          return {
            'id': 'TKXBAaQB03U', 'ten': 'How Film Editors Use Scene Transitions', 'kenh': 'Frame School', 'kenhUrl': 'https://youtube.com/channel/x', 'kenhAnh': '', 'kenhSub': 1270000,
            'lienQuan': [for (var i = 0; i < 4; i++) {'id': 'vid0000000$i', 'ten': 'Related video $i', 'kenh': 'TED', 'xem': 3100000, 'giay': 3600}]
          };
        case 'tienDoDichBai':
          return d.tienDoLoi;
        case 'layBanDich':
          return d.banDichLoi;
      }
      return null;
    });
  }

  testWidgets('kenh 1612', (t) async {
    // 3 kênh đầu "đã thấy" 1 video cũ → có video mới
    SharedPreferences.setMockInitialValues({
      'kenhTheoDoi': jsonEncode([for (final x in _ten) KenhYt(url: _u(x), ten: x).map()]),
      'kenhDaThay': jsonEncode({for (final x in _ten.take(6)) if (_ten.indexOf(x).isEven) _u(x): ['cu']}),
    });
    PhienPhat.ban.datLai();
    gia();
    await may(t);
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: chuDe(Brightness.dark), home: const ManHinhYoutube()));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1612_dexuat.png'));
    await t.tap(find.byKey(const Key('tab_kenh')));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1612_kenh.png'));
    await t.tap(find.byKey(Key('boKenh_${_u('Lex Fridman')}')));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1612_kenh_bo.png'));
  });

  testWidgets('luu 1612', (t) async {
    SharedPreferences.setMockInitialValues({'kieuPhat': 'a', 'danhSachPhat': jsonEncode({'Học tiếng Anh': [], 'Khoa học': [], 'Phỏng vấn hay': []})});
    PhienPhat.ban.datLai();
    taoKhungMacDinh = KhungGoc.taoGoc;
    gia();
    DichBai.ban.datLai();
    d.banDichLoi = d.banDich(2);
    await DichBai.ban.nap('TKXBAaQB03U', 'en', 'vi');
    await may(t);
    for (final b in Brightness.values) {
      final ten = b == Brightness.dark ? 'toi' : 'sang';
      await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: chuDe(b), home: ManHinhPhat(pd: d.pd(), video: const VideoYt(id: 'TKXBAaQB03U', ten: 'How Film Editors Use Scene Transitions', kenh: 'Frame School', giay: 600))));
      await t.pump(const Duration(milliseconds: 400));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1612_phat_$ten.png'));
      if (b == Brightness.dark) {
        await t.tap(find.byKey(const Key('nutLuu')));
        for (var i = 0; i < 10; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        await t.tap(find.byKey(const Key('luuO_xemSau')));
        await t.pump(const Duration(milliseconds: 300));
        await t.tap(find.byKey(const Key('luuO_Học tiếng Anh')));
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 100)); // chờ dấu tích chạy xong hoạt hình
        }
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1612_bang_luu.png'));
        Navigator.of(t.element(find.text('Lưu video vào'))).pop();
        for (var i = 0; i < 10; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1612_phat_da_luu.png'));
      }
      await t.pumpWidget(const SizedBox());
      PhienPhat.ban.datLai();
    }
  });

  testWidgets('logo 1612', (t) async {
    await may(t);
    for (final b in Brightness.values) {
      final ten = b == Brightness.dark ? 'toi' : 'sang';
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: chuDe(b),
        home: Scaffold(
          appBar: AppBar(title: const Row(mainAxisSize: MainAxisSize.min, children: [LogoVet(co: 30), SizedBox(width: 10), Flexible(child: Text('Nghe Dịch 01', overflow: TextOverflow.ellipsis))])),
          body: const Padding(padding: EdgeInsets.all(16), child: TheUngHo()),
        ),
      ));
      await t.runAsync(() => precacheImage(const AssetImage(kLogo), t.element(find.byType(Scaffold))));
      await t.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1612_chinh_$ten.png'));
      await t.tap(find.byKey(const Key('nutUngHoThe')));
      await t.pumpAndSettle();
      await t.runAsync(() async {
        final e = t.element(find.byType(ManHinhUngHo));
        for (final a in [kLogo, kQrMomo, kQrZalo]) {
          await precacheImage(AssetImage(a), e);
        }
      });
      await t.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1612_ungho_$ten.png'));
    }
  });
}
