// LUỒNG 2B — phần dùng chung cho các bài l2b_*_test.dart (khách khó tính, máy 1080×2400, mật độ 2.75).
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/thanh_phat_nho.dart';
import 'package:dich_song_ngu/tim_kenh.dart';
import 'package:dich_song_ngu/trang_k.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'phien_phat_test.dart' show KhungGoc;

final goi = <MethodCall>[];
final tra = <String, Object?>{};
bool treoMang = false;

Map vd(String id, String ten, {int giay = 600, bool ngan = false, String kenh = 'Kênh', String kenhUrl = ''}) =>
    {'id': id, 'ten': ten, 'kenh': kenh, 'xem': 1000, 'luc': '1 ngày trước', 'giay': giay, 'anh': '', if (ngan) 'ngan': true, if (kenhUrl.isNotEmpty) 'kenhUrl': kenhUrl};

List<MethodCall> lenh(String m) => goi.where((c) => c.method == m).toList();

void caiMock({Map<String, Object> prefs = const {}}) {
  SharedPreferences.setMockInitialValues(prefs);
  goi.clear();
  tra.clear();
  treoMang = false;
  PhienPhat.ban.datLai();
  NguonYt.xoaNhoTim();
  TimKenh.xoaNho();
  DeXuatSach.bat = false;
  DongCo.dangThuNho.value = false;
  ThanhPhatNho.noi.value = false;
  ThanhPhatNho.viTri.value = null;
  taoKhungMacDinh = KhungGoc.taoGoc;
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
    goi.add(c);
    if (tra.containsKey(c.method)) {
      final v = tra[c.method];
      return v is Function ? await v(c) : v;
    }
    if (treoMang && c.method.startsWith('yt')) return Completer<Object?>().future;
    switch (c.method) {
      case 'ytThinhHanh':
        return {
          'muc': [for (var i = 0; i < 6; i++) vd('th00000000$i', 'Thịnh hành $i', ngan: i == 1, giay: i == 1 ? 50 : 300 + i * 600)],
          'tiep': null
        };
      case 'ytTim':
        return {'muc': [vd('ngan0000001', 'Video ngắn', giay: 120, kenhUrl: 'https://www.youtube.com/channel/UCkenhA000000000000000000'), vd('vua00000001', 'Video vừa', giay: 600)], 'tiep': null};
      case 'ytTimLoc':
        return {'muc': [vd('vua00000001', 'Video vừa', giay: 600)], 'kenh': [], 'ds': [], 'tiep': null};
      case 'dsBanDich':
      case 'taiTienDo':
        return <Object?>[];
      case 'ytKenh':
        final u = (c.arguments as Map)['url'] as String;
        return {'url': u, 'ten': 'Kênh', 'muc': [vd('kv000000001', 'Video kênh 1')], 'the': [{'loai': 'videos', 'ma': 'v1'}, {'loai': 'shorts', 'ma': 's_$u'}]};
      case 'ytTheKenh':
        final ma = (c.arguments as Map)['ma'] as String;
        return {'muc': [for (var i = 0; i < 3; i++) {'id': '${ma.hashCode.abs() % 1000}'.padLeft(4, '0') + 'clip00$i', 'ten': 'Clip $ma $i', 'giay': 0, 'ngan': true}], 'tiep': null};
    }
    return null;
  });
}

/// Máy 1080×2400, mật độ 2.75 (392,7 × 872,7 điểm), thanh trạng thái 32, thanh điều hướng 3 nút 48.
void manHinh(WidgetTester t, {bool ngang = false}) {
  t.view.devicePixelRatio = 2.75;
  t.view.physicalSize = ngang ? const Size(2400, 1080) : const Size(1080, 2400);
  t.view.padding = ngang ? const FakeViewPadding(left: 32 * 2.75, right: 48 * 2.75) : const FakeViewPadding(top: 32 * 2.75, bottom: 48 * 2.75);
  addTearDown(t.view.reset);
}

void xoay(WidgetTester t, bool ngang) {
  t.view.physicalSize = ngang ? const Size(2400, 1080) : const Size(1080, 2400);
  t.view.padding = ngang ? const FakeViewPadding(left: 32 * 2.75, right: 48 * 2.75) : const FakeViewPadding(top: 32 * 2.75, bottom: 48 * 2.75);
}

/// App giống main.dart: có khoaDieuHuong + thanh phát nhỏ phủ trên mọi màn.
Widget app(Widget home) => MaterialApp(
      navigatorKey: khoaDieuHuong,
      builder: (_, child) => Stack(children: [child ?? const SizedBox.shrink(), const ThanhPhatNho()]),
      home: home,
    );

Future<void> mo(WidgetTester t, Widget home, {bool ngang = false}) async {
  manHinh(t, ngang: ngang);
  await t.pumpWidget(app(home));
  await t.pumpAndSettle();
}

/// Nút phải bấm được thật (không bị che, nằm trong màn).
void bamDuoc(Finder f, {String ly = ''}) => expect(f.hitTestable(), findsOneWidget, reason: 'nút bị che/khuất $ly');

Future<void> bam(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  bamDuoc(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

/// Không có lỗi tràn / văng trong lúc vẽ.
void khongVang(WidgetTester t) => expect(t.takeException(), isNull);
