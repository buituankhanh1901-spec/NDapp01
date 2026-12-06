import 'package:dich_song_ngu/chu.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/ung_ho.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final goi = <MethodCall>[];
  setUp(() {
    goi.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c);
      return c.method == 'luuAnh' ? 'ok' : null;
    });
  });

  test('U2 nhắc sau phiên ≥ 3 phút, tối đa 1 lần / 7 ngày', () {
    const ngay = 86400000;
    expect(nenNhacUngHo(lanCuoiMs: null, bayGioMs: 0, phienMs: 179999), false);
    expect(nenNhacUngHo(lanCuoiMs: null, bayGioMs: 0, phienMs: 180000), true);
    expect(nenNhacUngHo(lanCuoiMs: 0, bayGioMs: 6 * ngay, phienMs: 600000), false);
    expect(nenNhacUngHo(lanCuoiMs: 0, bayGioMs: 7 * ngay, phienMs: 600000), true);
  });

  test('U2 sauPhien ghi lần nhắc, lần sau trong tuần không nhắc nữa', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await UngHo.sauPhien(const Duration(minutes: 1)), false);
    expect(await UngHo.sauPhien(const Duration(minutes: 18)), true);
    expect(await UngHo.sauPhien(const Duration(minutes: 30)), false);
  });

  testWidgets('U1 thẻ ủng hộ mở trang; U3 có đủ 2 ảnh QR và lưu được ảnh', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: Padding(padding: EdgeInsets.all(16), child: TheUngHo()))));
    expect(find.text(Chu.ungHoLoiMoi), findsOneWidget);
    await t.tap(find.byKey(const Key('nutUngHoThe')));
    await t.pumpAndSettle();
    expect(find.byType(ManHinhUngHo), findsOneWidget);
    expect(find.byKey(const Key('qr_MoMo')), findsOneWidget);
    expect(find.byKey(const Key('qr_ZaloPay')), findsOneWidget);
    await t.runAsync(() async {
      for (final a in [kQrMomo, kQrZalo]) {
        expect((await rootBundle.load(a)).lengthInBytes, greaterThan(1000), reason: '$a phải có trong assets');
      }
    });
    await t.tap(find.byKey(const Key('luu_MoMo')));
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
    await t.pumpAndSettle();
    expect(goi.where((c) => c.method == 'luuAnh').length, 1);
    expect((goi.firstWhere((c) => c.method == 'luuAnh').arguments as Map)['ten'], 'ung-ho-momo.png');
    final gui = (goi.firstWhere((c) => c.method == 'luuAnh').arguments as Map)['byte'] as List<int>;
    final that = await t.runAsync(() => rootBundle.load(kQrMomo));
    expect(gui.length, that!.lengthInBytes, reason: 'gửi đúng số byte của ảnh, không thừa không thiếu');
  });

  testWidgets('U2 lời nhắn hiện số phút, bấm Ủng hộ thì đóng lời nhắn và mở trang', (t) async {
    var daDong = false;
    await t.pumpWidget(MaterialApp(
        home: Scaffold(body: NhacUngHo(phien: const Duration(minutes: 18), dong: () => daDong = true))));
    expect(find.textContaining('18 phút'), findsOneWidget);
    await t.tap(find.byKey(const Key('nutUngHoNhac')));
    await t.pumpAndSettle();
    expect(daDong, true);
    expect(find.byType(ManHinhUngHo), findsOneWidget);
  });
}
