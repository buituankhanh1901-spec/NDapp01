// 1.6.11: chụp thẻ Ủng hộ, lời nhắn sau phiên, trang Ủng hộ (CHUP=1).
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dich_song_ngu/ung_ho.dart';
import 'chup_test.dart' show napPhong, chuDe;

void main() {
  testWidgets('chụp ủng hộ', (t) async {
    await napPhong();
    const dpr = 2.75;
    t.view.devicePixelRatio = dpr;
    t.view.physicalSize = const Size(392, 850) * dpr;
    for (final b in Brightness.values) {
      final ten = b == Brightness.dark ? 'toi' : 'sang';
      await t.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: chuDe(b),
        home: Scaffold(
          appBar: AppBar(title: const Text('Dịch Song Ngữ')),
          body: const Padding(padding: EdgeInsets.all(16), child: TheUngHo()),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                NhacUngHo(phien: const Duration(minutes: 18), dong: () {}),
                const SizedBox(height: 8),
                FilledButton.icon(onPressed: () {}, icon: const Icon(Icons.play_arrow), label: const Text('Bắt đầu dịch'), style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52))),
              ]),
            ),
          ),
        ),
      ));
      await t.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1611_the_$ten.png'));
      await t.tap(find.byKey(const Key('nutUngHoThe')));
      await t.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1611_trang_$ten.png'));
    }
  }, skip: Platform.environment['CHUP'] != '1');
}
