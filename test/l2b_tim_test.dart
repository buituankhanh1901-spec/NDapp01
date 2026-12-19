// LUỒNG 2B — T. Tìm kiếm + X27/X32 phần tìm.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/man_hinh_kenh.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/man_hinh_youtube.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'l2b_chung.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    caiMock();
    tra['ytTimLoc'] = (c) {
      final a = c.arguments as Map;
      final q = a['q'] as String;
      final trang = a['trang'] as String?;
      if (q == 'tuổi') return {'muc': [], 'kenh': [], 'ds': [], 'tiep': null, 'loi': 'chanTuoi'};
      final n = trang == null ? 0 : int.parse(trang);
      return {
        'muc': [for (var i = 0; i < 8; i++) vd('k${q.hashCode.abs() % 99}'.padRight(3, '0').substring(0, 3) + 'p${n}v$i'.padRight(8, 'x'), '$q trang $n video $i')],
        'kenh': n == 0 ? [{'url': 'https://www.youtube.com/channel/UCkenh00000000000000000', 'ten': 'Kênh $q', 'sub': 1200, 'so': 30}] : [],
        'ds': n == 0 ? [{'url': 'https://www.youtube.com/playlist?list=PL$q', 'ten': 'Danh sách $q', 'so': 5}] : [],
        'tiep': n < 2 ? '${n + 1}' : null,
      };
    };
  });

  Future<void> moTim(WidgetTester t, {String? tuKhoa}) async {
    await mo(t, ManHinhTim(tuKhoa: tuKhoa));
  }

  List<String> qDaGui() => [for (final c in lenh('ytTimLoc')) (c.arguments as Map)['q'] as String];

  testWidgets('T1a gõ + Enter → tìm; nút ✕ xoá chữ; tìm rỗng / toàn dấu cách → không gửi, không văng', (t) async {
    await moTim(t);
    await t.enterText(find.byKey(const Key('oTim')), 'mèo con');
    await t.pump();
    final xoa = find.byTooltip('Xoá chữ');
    bamDuoc(xoa);
    await t.tap(xoa);
    await t.pump();
    expect(t.widget<TextField>(find.byKey(const Key('oTim'))).controller!.text, '');
    await t.enterText(find.byKey(const Key('oTim')), '    ');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    expect(qDaGui(), isEmpty);
    await t.enterText(find.byKey(const Key('oTim')), 'Mèo con');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    expect(qDaGui(), ['Mèo con']);
    expect(find.textContaining('Mèo con trang 0 video 0'), findsOneWidget);
    khongVang(t);
  });

  testWidgets('T1b tìm không dấu, tìm rất dài (600 ký tự), bấm Enter 3 lần liền → không văng, không nhân đôi kết quả', (t) async {
    await moTim(t);
    await t.enterText(find.byKey(const Key('oTim')), 'meo con');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    expect(qDaGui().last, 'meo con');
    final dai = 'a' * 600;
    await t.enterText(find.byKey(const Key('oTim')), dai);
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    khongVang(t);
    await t.enterText(find.byKey(const Key('oTim')), 'chó');
    for (var i = 0; i < 3; i++) {
      await t.testTextInput.receiveAction(TextInputAction.search);
      await t.pump(const Duration(milliseconds: 20));
    }
    await t.pumpAndSettle();
    expect(find.textContaining('chó trang 0 video 0'), findsOneWidget, reason: 'Enter 3 lần nhân đôi kết quả');
    expect((await LichSu.docTim()).where((s) => s == 'chó').length, 1);
    khongVang(t);
  });

  testWidgets('T2 bộ lọc: chọn từng mục (gửi đúng), Đặt lại, Áp dụng; bỏ từng nhãn lọc → tìm lại', (t) async {
    await moTim(t, tuKhoa: 'mèo');
    await t.pumpAndSettle();
    Future<void> moBang() async {
      await bam(t, find.byKey(const Key('nutLocTim')));
      expect(find.byKey(const Key('bangLocTim')), findsOneWidget);
    }

    await moBang();
    for (final (k, n) in [('loai', 4), ('dai', 4), ('ngay', 5), ('uu', 4)]) {
      for (var i = 0; i < n; i++) {
        await t.ensureVisible(find.byKey(Key('loc_${k}_$i')));
        await t.pumpAndSettle();
        bamDuoc(find.byKey(Key('loc_${k}_$i')), ly: 'loc_${k}_$i');
        await t.tap(find.byKey(Key('loc_${k}_$i')));
        await t.pump();
      }
    }
    for (final (k, _) in LocTimK.tenDac) {
      await t.ensureVisible(find.byKey(Key('loc_dac_$k')));
      await t.pumpAndSettle();
      bamDuoc(find.byKey(Key('loc_dac_$k')), ly: 'loc_dac_$k');
      await t.tap(find.byKey(Key('loc_dac_$k')));
      await t.pump();
    }
    bamDuoc(find.byKey(const Key('locDatLai')));
    bamDuoc(find.byKey(const Key('locApDung')));
    await t.tap(find.byKey(const Key('locApDung')));
    await t.pumpAndSettle();
    final loc = (lenh('ytTimLoc').last.arguments as Map)['loc'] as Map;
    expect(loc['loai'], 3);
    expect(loc['dai'], 3);
    expect(loc['ngay'], 4);
    expect(loc['uu'], 3);
    expect((loc['dac'] as List).length, 10);
    // bỏ nhãn "Trên 20 phút"
    await bam(t, find.descendant(of: find.byKey(const Key('locDang_dai')), matching: find.byType(Icon)).last);
    expect(((lenh('ytTimLoc').last.arguments as Map)['loc'] as Map)['dai'], 0);
    // Đặt lại rồi Áp dụng → không còn lọc
    await moBang();
    await bam(t, find.byKey(const Key('locDatLai')));
    await bam(t, find.byKey(const Key('locApDung')));
    // (không lọc → dùng kết quả nhớ tạm 10 phút, không gọi lại lõi)
    expect(find.byKey(const Key('locDang_loai')), findsNothing);
    expect(find.byKey(const Key('locDang_dac_4k')), findsNothing);
    expect(find.textContaining('mèo trang 0 video 0'), findsOneWidget);
    // mở bảng rồi đóng không Áp dụng → không đổi
    final truoc = lenh('ytTimLoc').length;
    await moBang();
    await t.tap(find.byKey(const Key('loc_loai_1')));
    await t.pump();
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    expect(lenh('ytTimLoc').length, truoc);
    expect(find.byKey(const Key('locDang_loai')), findsNothing);
  });

  testWidgets('T3 tìm bằng giọng nói: lõi báo lỗi (chưa có quyền mic) → báo chữ; nghe được → tìm', (t) async {
    await moTim(t);
    tra['ngheGiong'] = {'loi': 'Chưa cho phép dùng micro'};
    await bam(t, find.byKey(const Key('nutGiong')));
    expect(find.text('Chưa cho phép dùng micro'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    tra['ngheGiong'] = {'chu': 'nhạc thư giãn'};
    await bam(t, find.byKey(const Key('nutGiong')));
    expect(qDaGui().last, 'nhạc thư giãn');
    tra['ngheGiong'] = null; // lõi không trả gì
    await bam(t, find.byKey(const Key('nutGiong')));
    khongVang(t);
  });

  testWidgets('T4 lịch sử tìm: chạm → tìm lại; nút ↖ đưa lên ô; xoá một; Xoá hết → Huỷ giữ nguyên, Xoá hết thì mất', (t) async {
    caiMock(prefs: {'lichSuTim': ['mèo', 'chó', 'cá']});
    tra['ytTimLoc'] = {'muc': [vd('vua00000001', 'Video vừa')], 'kenh': [], 'ds': [], 'tiep': null};
    await moTim(t);
    await bam(t, find.byKey(const Key('xoaTim_chó')));
    expect(await LichSu.docTim(), ['mèo', 'cá']);
    await bam(t, find.byKey(const Key('xoaHetTim')));
    await bam(t, find.text('Huỷ'));
    expect(await LichSu.docTim(), ['mèo', 'cá']);
    await bam(t, find.descendant(of: find.byKey(const Key('daTim_cá')), matching: find.byTooltip('Đưa lên ô tìm')));
    expect(t.widget<TextField>(find.byKey(const Key('oTim'))).controller!.text, 'cá');
    await t.enterText(find.byKey(const Key('oTim')), '');
    await t.pump();
    await bam(t, find.byKey(const Key('daTim_mèo')));
    expect(qDaGui().last, 'mèo');
    await t.enterText(find.byKey(const Key('oTim')), '');
    await t.pumpAndSettle();
    await bam(t, find.byKey(const Key('xoaHetTim')));
    await bam(t, find.byKey(const Key('dongYXoaTim')));
    expect(await LichSu.docTim(), isEmpty);
  });

  testWidgets('T5a kết quả: chạm video → màn phát đúng video; kênh → trang kênh; danh sách → trang danh sách', (t) async {
    await moTim(t, tuKhoa: 'mèo');
    await t.pumpAndSettle();
    await bam(t, find.byKey(const Key('kqKenh_https://www.youtube.com/channel/UCkenh00000000000000000')));
    expect(find.byType(ManHinhKenh), findsOneWidget);
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    await bam(t, find.byKey(const Key('ds_https://www.youtube.com/playlist?list=PLmèo')));
    expect(find.byType(ManHinhDsPhat), findsOneWidget);
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    await bam(t, find.textContaining('mèo trang 0 video 2'));
    expect(find.byType(ManHinhPhat), findsOneWidget);
    expect(PhienPhat.ban.video?.ten, 'mèo trang 0 video 2');
  });

  testWidgets('T5b cuộn tới cuối → tải trang sau đúng một lần mỗi trang, không trùng', (t) async {
    await moTim(t, tuKhoa: 'mèo');
    await t.pumpAndSettle();
    for (var i = 0; i < 6; i++) {
      await t.fling(find.byKey(const Key('dsKetQua')), const Offset(0, -3000), 4000);
      await t.pumpAndSettle();
    }
    final trang = [for (final c in lenh('ytTimLoc')) (c.arguments as Map)['trang']];
    expect(trang, [null, '1', '2']);
    expect(find.textContaining('mèo trang 2 video 7'), findsOneWidget);
  });

  testWidgets('T5c YouTube đòi xác nhận tuổi → báo đúng + Thử lại; dán link video → mở thẳng video, không tìm', (t) async {
    await moTim(t, tuKhoa: 'tuổi');
    await t.pumpAndSettle();
    expect(find.textContaining('xác nhận tuổi'), findsOneWidget);
    bamDuoc(find.text('Thử lại'));
    await t.enterText(find.byKey(const Key('oTim')), 'https://youtu.be/dQw4w9WgXcQ?t=42');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    expect(PhienPhat.ban.video?.id, 'dQw4w9WgXcQ');
    expect(qDaGui(), ['tuổi']);
  });

  testWidgets('X32a mạng chậm: tìm "mèo" (5 giây chưa về) rồi đổi ý tìm "chó" → phải ra kết quả "chó"', (t) async {
    final cu = tra['ytTimLoc'] as Function;
    tra['ytTimLoc'] = (c) async {
      if ((c.arguments as Map)['q'] == 'mèo') await Future<void>.delayed(const Duration(seconds: 5));
      return cu(c);
    };
    await moTim(t);
    await t.enterText(find.byKey(const Key('oTim')), 'mèo');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pump(const Duration(milliseconds: 500));
    await t.enterText(find.byKey(const Key('oTim')), 'chó');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    expect(find.textContaining('chó trang 0'), findsWidgets, reason: 'ô tìm ghi "chó" mà kết quả là của "mèo" (lần tìm thứ hai bị bỏ qua vì lần đầu chưa xong)');
    expect(find.textContaining('mèo trang 0'), findsNothing);
  });

  testWidgets('X32b mất mạng khi tìm → báo + Thử lại; có mạng lại bấm Thử lại → ra kết quả', (t) async {
    final cu = tra['ytTimLoc'] as Function;
    tra['ytTimLoc'] = {'loi': 'IOException'};
    await moTim(t, tuKhoa: 'mèo');
    await t.pumpAndSettle();
    expect(find.text('Không tải được. Kéo xuống để thử lại.'), findsOneWidget);
    tra['ytTimLoc'] = cu;
    await bam(t, find.text('Thử lại'));
    expect(find.textContaining('mèo trang 0 video 0'), findsOneWidget);
  });

  testWidgets('X31 xoay ngang màn tìm (có nhãn lọc + kết quả): không tràn', (t) async {
    await moTim(t, tuKhoa: 'mèo');
    await t.pumpAndSettle();
    xoay(t, true);
    await t.pumpAndSettle();
    khongVang(t);
    bamDuoc(find.byKey(const Key('nutLocTim')));
    bamDuoc(find.byKey(const Key('nutGiong')));
    xoay(t, false);
    await t.pumpAndSettle();
    khongVang(t);
  });

  test('T1c lịch sử tìm có giới hạn, không trùng (có dấu khác không dấu là hai mục)', () async {
    SharedPreferences.setMockInitialValues({});
    for (var i = 0; i < 40; i++) {
      await LichSu.ghiTim('từ $i');
    }
    await LichSu.ghiTim('từ 5');
    final d = await LichSu.docTim();
    expect(d.first, 'từ 5');
    expect(d.toSet().length, d.length);
  });
}
