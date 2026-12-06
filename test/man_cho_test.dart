// 1.7.3.9: màn chờ + ảnh nhẹ hơn
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dich_song_ngu/anh_mang.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/man_cho.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final goi = <String>[];
  setUp(() {
    goi.clear();
    ManChoK.epHien = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c.method);
      if (c.method == 'ytKhoiDong') await Future<void>.delayed(const Duration(milliseconds: 300));
      return true;
    });
  });
  tearDown(() => ManChoK.epHien = false);

  testWidgets('MC2 MC3 nối tiếp màn chờ hệ thống: 500ms rồi mờ 250ms, không chờ thư viện video', (t) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c.method);
      if (c.method == 'ytKhoiDong') await Future<void>.delayed(const Duration(seconds: 30)); // thư viện rất chậm
      if (c.method == 'tgMoApp') return 1234;
      return true;
    });
    await t.pumpWidget(const MaterialApp(home: Stack(children: [Text('trang chủ'), ManChoK()])));
    expect(find.byKey(const Key('manCho')), findsOneWidget);
    expect(goi, contains('ytKhoiDong'));
    expect(find.textContaining('tiếng Việt'), findsNothing); // không có câu giải thích
    expect(find.textContaining('YouTube'), findsNothing);
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('manCho')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 120));
    await t.pump(const Duration(milliseconds: 260));
    await t.pump();
    expect(find.byKey(const Key('manCho')), findsNothing, reason: 'tổng 750ms là vào app, không chờ thư viện 30 giây');
    expect(goi, contains('tgMoApp'));
    await t.pump(const Duration(seconds: 30));
  });

  test('MC2 logo màn app khớp biểu tượng màn chờ hệ thống (120)', () => expect(kCoLogo, 120));

  testWidgets('MC4 giảm chuyển động → không có vòng sóng', (t) async {
    await t.pumpWidget(const MaterialApp(home: MediaQuery(data: MediaQueryData(disableAnimations: true), child: ManChoK())));
    final vong = find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).shape == BoxShape.circle);
    expect(vong, findsNothing);
    await t.pump(const Duration(seconds: 3));
  });

  test('AM2 ô nhỏ dùng ảnh bìa nhỏ; ô lớn và link khác giữ nguyên', () {
    expect(anhVua('https://i.ytimg.com/vi/abcdefghijk/hqdefault.jpg', 300), 'https://i.ytimg.com/vi/abcdefghijk/mqdefault.jpg');
    expect(anhVua('https://i.ytimg.com/vi/abcdefghijk/hq720.jpg?sqp=x', 500), 'https://i.ytimg.com/vi/abcdefghijk/hq720.jpg?sqp=x');
    expect(anhVua('https://yt3.ggpht.com/abc=s88', 100), 'https://yt3.ggpht.com/abc=s88');
  });
}
