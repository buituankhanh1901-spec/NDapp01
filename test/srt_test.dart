// 1.9.11: tải phụ đề .srt — bản đã dịch (lời Việt đã dịch xong) và bản gốc (nguyên phụ đề video).
import 'package:dich_song_ngu/srt.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final ds = [(bd: 0, kt: 1500, chu: 'Hello'), (bd: 2000, kt: 0, chu: 'Not yet'), (bd: 3723456, kt: 3725000, chu: 'Bye')];
  final vi = ['Xin chào', '', 'Tạm biệt'];

  test('bản đã dịch: chỉ lời tiếng Việt, câu chưa dịch thì bỏ, đánh số liền', () {
    expect(dungSrt(ds, (i) => vi[i], dich: true), '1\n00:00:00,000 --> 00:00:01,500\nXin chào\n\n2\n01:02:03,456 --> 01:02:05,000\nTạm biệt\n\n');
  });

  test('bản gốc: nguyên phụ đề video, câu thiếu giờ kết thúc kéo dài 2 giây', () {
    final s = dungSrt(ds, (i) => vi[i], dich: false);
    expect(s, startsWith('1\n00:00:00,000 --> 00:00:01,500\nHello\n\n2\n00:00:02,000 --> 00:00:04,000\nNot yet\n\n3\n'));
    expect(s, isNot(contains('Xin chào')));
  });

  test('chưa dịch câu nào → bản đã dịch rỗng', () {
    expect(dungSrt(ds, (_) => '', dich: true), isEmpty);
  });
}
