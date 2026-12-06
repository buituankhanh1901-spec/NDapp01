import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dich_song_ngu/cau_hinh.dart';

String h(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
Color tron(Color a, double al, Color b) => Color.lerp(b, a, al)!;
void main() {
  if (Platform.environment['CHUP'] != '1') return;
  test('mau', () {
    final ds = <String>[];
    for (final b in Brightness.values) {
      final s = ColorScheme.fromSeed(seedColor: Mau.nhan, brightness: b);
      final chon = tron(s.primary, 0.10, s.surface);
      final loi = b == Brightness.light ? Mau.loiChuSang : Mau.loi;
      final ok = b == Brightness.light ? Mau.okChuSang : Mau.ok;
      ds.addAll([h(s.onSurface), h(s.surface), h(s.onSurfaceVariant), h(s.surface), h(s.onSurface), h(chon), h(s.onSurfaceVariant), h(chon),
        h(s.primary), h(s.surface), h(loi), h(s.surface), h(ok), h(s.surface), h(s.primary), h(s.surfaceContainerHighest), h(s.onSurfaceVariant), h(s.surfaceContainerLowest)]);
    }
    ds.addAll([h(MauRap.phuDe), h(MauRap.nen), h(MauRap.chuPhu), h(MauRap.nen), '#FFFFFF', h(Mau.nenNutDung)]);
    File('/tmp/cap_mau.txt').writeAsStringSync(ds.join(' '));
  });
}
