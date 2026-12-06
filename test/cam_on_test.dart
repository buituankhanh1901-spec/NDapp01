// 1.6.13: hoạt ảnh cảm ơn (CO1–CO7).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/cam_on.dart';
import 'package:dich_song_ngu/chu.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/ung_ho.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final goi = <MethodCall>[];
  var ketQuaLuu = 'ok';
  setUp(() {
    goi.clear();
    ketQuaLuu = 'ok';
    datLaiCamOn();
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c);
      switch (c.method) {
        case 'luuAnh':
          return ketQuaLuu;
        case 'phatAm':
          return 'ok';
        case 'dungAm':
          return true;
      }
      return null;
    });
  });

  Future<void> moTrang(WidgetTester t) async {
    t.view.physicalSize = const Size(392, 850) * 3;
    t.view.devicePixelRatio = 3;
    t.view.padding = const FakeViewPadding(top: 30 * 3, bottom: 48 * 3);
    t.view.viewPadding = t.view.padding;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: ManHinhUngHo()));
    await t.pumpAndSettle();
  }

  Future<void> luu(WidgetTester t) async {
    await t.tap(find.byKey(const Key('luu_MoMo')));
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
  }

  testWidgets('CO1 lưu QR thành công → hiện hoạt ảnh và phát tiếng cảm ơn (mp3)', (t) async {
    await moTrang(t);
    await luu(t);
    expect(find.byKey(const Key('camOn')), findsOneWidget);
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
    await t.pump(kThoiLuongCamOn);
    expect(goi.where((c) => c.method == 'phatAm').length, 1);
    expect(((goi.firstWhere((c) => c.method == 'phatAm').arguments as Map)['byte'] as List).length, greaterThan(1000));
    expect(find.byKey(const Key('anhCamOn')), findsOneWidget);
    expect(find.text('Cảm ơn bạn!'), findsOneWidget);
    expect(find.text(Chu.camOnHuongDan), findsOneWidget);
  });

  testWidgets('CO2 lưu lỗi → không hiện hoạt ảnh', (t) async {
    ketQuaLuu = 'loi';
    await moTrang(t);
    await luu(t);
    await t.pump(kThoiLuongCamOn);
    expect(find.byKey(const Key('camOn')), findsNothing);
    expect(goi.where((c) => c.method == 'phatAm'), isEmpty);
  });

  testWidgets('CO3 bấm Đóng → tắt tiếng, đóng; CO7 nút Đóng không nằm dưới thanh điều hướng', (t) async {
    await moTrang(t);
    await luu(t);
    await t.pump(kThoiLuongCamOn);
    final r = t.getRect(find.byKey(const Key('dongCamOn')));
    expect(r.bottom <= 850 - 48, isTrue, reason: 'nút Đóng phải nằm trên thanh điều hướng');
    await t.tap(find.byKey(const Key('dongCamOn')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('camOn')), findsNothing);
    expect(goi.where((c) => c.method == 'dungAm'), isNotEmpty);
    expect(find.byType(ManHinhUngHo), findsOneWidget);
  });

  testWidgets('CO3 nút Quay lại của máy → tắt tiếng, đóng', (t) async {
    await moTrang(t);
    await luu(t);
    await t.pump(kThoiLuongCamOn);
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    await nav.maybePop();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('camOn')), findsNothing);
    expect(goi.where((c) => c.method == 'dungAm'), isNotEmpty);
  });

  testWidgets('CO5 gọi mở 2 lần liền → chỉ 1 lớp hoạt ảnh', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox())));
    final ctx = t.element(find.byType(Scaffold));
    moCamOn(ctx);
    moCamOn(ctx);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('camOn')), findsOneWidget);
    await t.pump(kThoiLuongCamOn);
    await t.tap(find.byKey(const Key('dongCamOn')));
    await t.pumpAndSettle();
  });

  testWidgets('CO4 kênh tiếng lỗi → hoạt ảnh vẫn chạy, không văng', (t) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      if (c.method == 'phatAm' || c.method == 'dungAm') throw PlatformException(code: 'x');
      return null;
    });
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox())));
    moCamOn(t.element(find.byType(Scaffold)));
    await t.pump();
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
    await t.pump(kThoiLuongCamOn);
    expect(find.byKey(const Key('dongCamOn')), findsOneWidget);
    await t.tap(find.byKey(const Key('dongCamOn')));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('CO10 đóng ngay lúc vừa mở → không phát tiếng sót', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox())));
    moCamOn(t.element(find.byType(Scaffold)));
    await t.pump();
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await t.pumpAndSettle();
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await t.pump();
    // hoặc chưa kịp gửi lệnh phát, hoặc lệnh dừng phải đến SAU lệnh phát (Kotlin huỷ lượt đó)
    final phat = goi.lastIndexWhere((c) => c.method == 'phatAm');
    final dung = goi.lastIndexWhere((c) => c.method == 'dungAm');
    expect(dung, greaterThan(phat));
  });

  test('noiSuy đúng mốc đầu, cuối và giữa', () {
    expect(noiSuy(0, [0, .5, 1], [2, 0, 1]), 2);
    expect(noiSuy(.5, [0, .5, 1], [2, 0, 1]), 0);
    expect(noiSuy(1, [0, .5, 1], [2, 0, 1]), 1);
    expect(noiSuy(1.2, [0, .5, 1], [2, 0, 1]), 1);
  });
}
