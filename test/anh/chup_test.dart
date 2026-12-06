// Chụp ảnh màn hình bằng phông thật để kiểm duyệt màu và bố cục (không chạy trên GitHub Actions: chỉ chạy khi có biến CHUP=1).
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/cau_hinh.dart';
import 'package:dich_song_ngu/dich_bai.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/man_hinh_video.dart';
import 'package:dich_song_ngu/man_hinh_ai.dart';
import 'package:dich_song_ngu/cai_dat_ai.dart';
import '../dich_bai_test.dart' as d;
import '../trinh_phat_test.dart' show KhungGia;

Future<void> napPhong() async {
  final goc = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  final r = FontLoader('Roboto');
  for (final f in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']) {
    r.addFont(Future.value(ByteData.view(File('$goc/$f').readAsBytesSync().buffer)));
  }
  await r.load();
  final ic = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.view(File('$goc/MaterialIcons-Regular.otf').readAsBytesSync().buffer)));
  await ic.load();
}

ThemeData chuDe(Brightness b) => ThemeData(useMaterial3: true, brightness: b, fontFamily: 'Roboto', colorScheme: ColorScheme.fromSeed(seedColor: Mau.nhan, brightness: b));

void main() {
  if (Platform.environment['CHUP'] != '1') return;
  setUpAll(napPhong);
  setUp(() {
    d.goi.clear();
    d.traBatDau = 'ok';
    d.banDichLoi = null;
    d.tienDoLoi = {'dang': false};
    DichBai.ban.datLai();
    DichBai.nhip = const Duration(milliseconds: 100);
    d.giaLap();
  });

  Future<void> may(WidgetTester t) async {
    const dpr = 2.75;
    t.view.devicePixelRatio = dpr;
    t.view.physicalSize = const Size(392, 850) * dpr;
    t.view.padding = const FakeViewPadding(top: 30 * dpr, bottom: 48 * dpr);
    t.view.viewPadding = const FakeViewPadding(top: 30 * dpr, bottom: 48 * dpr);
    addTearDown(t.view.reset);
  }

  for (final b in Brightness.values) {
    final ten = b == Brightness.dark ? 'toi' : 'sang';
    testWidgets('video dang dich $ten', (t) async {
      SharedPreferences.setMockInitialValues({'aiKhoa_gemini': 'x'});
      await may(t);
      await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: chuDe(b), home: ManHinhVideo(goc: 'en', link: 'https://youtu.be/TKXBAaQB03U', taoKhung: KhungGia.tao)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('nutDichBai')));
      d.tienDoLoi = {'dang': true, 'id': 'TKXBAaQB03U', 'giaiDoan': 'dich', 'xong': 2, 'tong': 3, 'nha': 'Gemini'};
      d.banDichLoi = d.banDich(2);
      await t.pump(const Duration(milliseconds: 150));
      await t.pump();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('video_dang_dich_$ten.png'));
      DichBai.ban.datLai();
    });
    testWidgets('video chua khoa $ten', (t) async {
      SharedPreferences.setMockInitialValues({});
      d.traBatDau = 'banViecKhac';
      await may(t);
      await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: chuDe(b), home: ManHinhVideo(goc: 'en', link: 'https://youtu.be/TKXBAaQB03U', taoKhung: KhungGia.tao)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('nutDichBai')));
      await t.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('video_loi_$ten.png'));
    });
    for (final k in ['a', 'b', 'c']) {
      testWidgets('phat $k $ten', (t) async {
        SharedPreferences.setMockInitialValues({'kieuPhat': k});
        await may(t);
        d.banDichLoi = d.banDich(3);
        await DichBai.ban.nap('TKXBAaQB03U', 'en', 'vi');
        await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: chuDe(b), home: ManHinhPhat(pd: d.pd(), taoKhung: KhungGia.tao)));
        await t.pumpAndSettle();
        KhungGia.cuoi!.vt.add(5500);
        await t.pumpAndSettle();
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('phat_${k}_$ten.png'));
      });
    }
    testWidgets('cong ai mistral $ten', (t) async {
      SharedPreferences.setMockInitialValues({'aiNhaCC': 'mistral', 'aiKhoa_mistral': 'm'});
      await may(t);
      await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: chuDe(b), home: ManHinhAi(caiDat: await CaiDatAi.doc(), goc: 'en', dich: 'vi')));
      await t.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('cong_ai_mistral_$ten.png'));
    });
  }
}
