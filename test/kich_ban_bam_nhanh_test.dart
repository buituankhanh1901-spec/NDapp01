// LUỒNG 1 (19/12/2026) — X30: khách bấm cùng một chỗ hai lần thật nhanh.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/man_hinh_youtube.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/trang_k.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'phien_phat_test.dart' show KhungGoc;
import 'quet_chung.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    NguonYt.xoaNhoTim();
    DeXuatSach.bat = false;
    DongCo.dangThuNho.value = false;
    taoKhungMacDinh = KhungGoc.taoGoc;
    PhienPhat.ban.datLai();
    datGiaChung();
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('X30a chạm một video 2 lần thật nhanh ở Trang chủ → chỉ MỘT màn phát', (t) async {
    manHinhMay(t);
    await t.pumpWidget(MaterialApp(navigatorKey: khoaDieuHuong, home: const ManHinhYoutube()));
    await choXong(t);
    final f = find.byKey(const Key('oK_th000000001'));
    await t.tap(f);
    await t.pump(const Duration(milliseconds: 60)); // khoảng cách hai lần chạm của ngón tay nhanh
    await t.tap(f, warnIfMissed: false);
    await t.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
    expect(find.byType(ManHinhPhat, skipOffstage: false), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
    PhienPhat.ban.dong();
  });

  testWidgets('X30b bấm nút ⋮ của video 2 lần nhanh → chỉ MỘT bảng menu', (t) async {
    manHinhMay(t);
    await t.pumpWidget(MaterialApp(navigatorKey: khoaDieuHuong, home: const ManHinhYoutube()));
    await choXong(t);
    final f = find.byKey(const Key('nutMenu_th000000001'));
    await t.tap(f);
    await t.pump(const Duration(milliseconds: 60)); // khoảng cách hai lần chạm của ngón tay nhanh
    await t.tap(f, warnIfMissed: false);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('menu_nen')), findsOneWidget);
  });
}
