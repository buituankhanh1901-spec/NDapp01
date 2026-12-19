// 1.9.11: số phiên bản hiện trong app phải khớp pubspec (trước màn chờ vẫn ghi 1.7.3 khi app đã 1.9.10).
import 'dart:io';
import 'package:dich_song_ngu/man_cho.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('kPhienBan khớp version trong pubspec.yaml', () {
    final v = RegExp(r'^version:\s*([0-9.]+)\+', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);
    expect(kPhienBan, v);
  });
}
