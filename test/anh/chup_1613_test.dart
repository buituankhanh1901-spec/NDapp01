// 1.6.13: chụp hoạt ảnh cảm ơn ở vài thời điểm (CHUP=1).
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dich_song_ngu/cam_on.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'chup_test.dart' show napPhong, chuDe;

void main() {
  if (Platform.environment['CHUP'] != '1') return;
  setUpAll(napPhong);
  testWidgets('cam on 1613', (t) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async => 'ok');
    const dpr = 2.75;
    t.view.devicePixelRatio = dpr;
    t.view.physicalSize = const Size(392, 850) * dpr;
    t.view.padding = const FakeViewPadding(top: 30 * dpr, bottom: 48 * dpr);
    t.view.viewPadding = t.view.padding;
    addTearDown(t.view.reset);
    datLaiCamOn();
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: chuDe(Brightness.dark), home: const Scaffold(body: Center(child: Text('Ủng hộ')))));
    await t.runAsync(() => precacheImage(const AssetImage(kAnhCamOn), t.element(find.byType(Scaffold))));
    moCamOn(t.element(find.byType(Scaffold)));
    await t.pump();
    var da = 0;
    for (final ms in [300, 650, 1150, 3200]) {
      await t.pump(Duration(milliseconds: ms - da));
      da = ms;
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1613_camon_$ms.png'));
    }
    await t.tap(find.byKey(const Key('dongCamOn')));
    await t.pumpAndSettle();
  });
}
