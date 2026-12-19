// LUỒNG 2B — C. Clip + X21 (đang phát ở thanh nhỏ mà mở Clip).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart' show taoKhungMacDinh;
import 'package:dich_song_ngu/man_hinh_kenh.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/trang_k.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'l2b_chung.dart';
import 'phien_phat_test.dart' show KhungGoc;

Future<void> bamNgay(WidgetTester t, Finder f) async {
  bamDuoc(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => caiMock());

  Future<void> moClip(WidgetTester t) async {
    await mo(t, const TrangK());
    await t.tap(find.byKey(const Key('theK_1')));
    await t.pumpAndSettle();
  }

  testWidgets('C1a mở thẻ Clip là phát; mọi nút bấm được, không bị thanh thẻ che', (t) async {
    await moClip(t);
    final pp = PhienPhat.ban;
    expect(pp.video, isNotNull);
    expect(pp.clip, isTrue);
    final id = pp.video!.id;
    expect(KhungGoc.cuoiGoc!.chayCo, isTrue);
    for (final k in ['clipXem_$id', 'clipLuu_$id', 'clipKhongChu_$id', 'clipMenu_$id']) {
      bamDuoc(find.byKey(Key(k)), ly: k);
      expect(t.getBottomLeft(find.byKey(Key(k))).dy, lessThan(872.73 - 48 - 60 + 1), reason: '$k nằm dưới thanh thẻ');
    }
    bamDuoc(find.byKey(const Key('tuaClip')));
    khongVang(t);
  });

  testWidgets('C1b vuốt lên → clip kế, vuốt xuống → clip trước; mỗi lúc chỉ một trình phát mở', (t) async {
    await moClip(t);
    final pp = PhienPhat.ban;
    final dau = pp.video!.id;
    await t.fling(find.byKey(const Key('dsClip')), const Offset(0, -500), 1500);
    await t.pumpAndSettle();
    final ke = pp.video!.id;
    expect(ke, isNot(dau));
    await t.fling(find.byKey(const Key('dsClip')), const Offset(0, 500), 1500);
    await t.pumpAndSettle();
    expect(pp.video!.id, dau);
    expect(pp.clip, isTrue);
  });

  testWidgets('C1c giữ tay → 2x, thả → 1x; chạm → tạm dừng / chạy tiếp', (t) async {
    await moClip(t);
    final g = await t.startGesture(t.getCenter(find.byKey(const Key('clipPhat'))));
    await t.pump(const Duration(milliseconds: 700));
    expect(KhungGoc.cuoiGoc!.toc, 2);
    expect(find.byKey(const Key('clip2x')), findsOneWidget);
    await g.up();
    await t.pumpAndSettle();
    expect(KhungGoc.cuoiGoc!.toc, 1);
    await t.tap(find.byKey(const Key('clipPhat')));
    await t.pump();
    expect(KhungGoc.cuoiGoc!.chayCo, isFalse);
    expect(find.byKey(const Key('clipDung')), findsOneWidget);
    await t.tap(find.byKey(const Key('clipPhat')));
    await t.pump();
    expect(KhungGoc.cuoiGoc!.chayCo, isTrue);
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('C1d kéo thanh tua → trình phát tua tới đúng chỗ', (t) async {
    await moClip(t);
    final pp = PhienPhat.ban;
    final s = find.byKey(const Key('tuaClip'));
    final r = t.getRect(s);
    await t.tapAt(Offset(r.left + r.width * 0.5, r.center.dy));
    await t.pump();
    final tua = KhungGoc.cuoiGoc!.daTua;
    expect(tua, isNotEmpty, reason: 'kéo/chạm thanh tua không tua (video dài ${pp.video!.giay}s)');
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('C1e Không chữ ↔ Hiện chữ; Lưu mở bảng Lưu; ⋮ mở menu', (t) async {
    await moClip(t);
    final id = PhienPhat.ban.video!.id;
    await bamNgay(t, find.byKey(Key('clipKhongChu_$id')));
    expect(find.byKey(Key('clipXem_$id')), findsNothing);
    bamDuoc(find.byKey(const Key('clipHienChu')));
    await t.tap(find.byKey(const Key('clipHienChu')));
    await t.pumpAndSettle();
    expect(find.byKey(Key('clipXem_$id')), findsOneWidget);
    await bamNgay(t, find.byKey(Key('clipLuu_$id')));
    expect(find.byKey(const Key('luuO_xemSau')), findsOneWidget);
    await t.tap(find.byKey(const Key('luuO_xemSau')));
    await t.pumpAndSettle();
    expect((await KhoRieng.xemSau()).any((v) => v.id == id), isTrue);
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    await bamNgay(t, find.byKey(Key('clipMenu_$id')));
    expect(find.byKey(const Key('menu_xemSau')), findsOneWidget);
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('C1f Xem đầy đủ → trang xem đúng video, đúng giây; quay lại thẻ Clip vẫn là clip', (t) async {
    await moClip(t);
    final pp = PhienPhat.ban;
    final id = pp.video!.id;
    pp.ms = 7000;
    await bamNgay(t, find.byKey(Key('clipXem_$id')));
    final mp = t.widget<ManHinhPhat>(find.byType(ManHinhPhat));
    expect(mp.video?.id, id);
    expect(mp.batDauMs, 7000);
    expect(pp.clip, isFalse);
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    expect(pp.clip, isTrue);
  });

  testWidgets('C1g chạm tên kênh → trang kênh, clip tạm dừng; quay lại → chạy tiếp', (t) async {
    await moClip(t);
    final pp = PhienPhat.ban;
    // clip đầu là video tìm được (có kenhUrl)
    final v = pp.video!;
    final f = find.byKey(Key('clipKenh_${v.id}'));
    if (v.kenhUrl.isEmpty) {
      expect(f.evaluate().isEmpty || t.widget<InkWell>(f).onTap == null, isTrue);
      return;
    }
    await bamNgay(t, f);
    expect(find.byType(ManHinhKenh), findsOneWidget);
    expect(KhungGoc.cuoiGoc!.chayCo, isFalse);
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    expect(KhungGoc.cuoiGoc!.chayCo, isTrue);
  });

  testWidgets('C2 clip trống → báo + Thử lại; rời thẻ Clip → tắt hẳn; quay lại → chỉ một clip phát', (t) async {
    tra['ytTim'] = {'muc': [], 'tiep': null};
    await moClip(t);
    expect(find.byKey(const Key('clipTrong')), findsOneWidget);
    final thu = find.descendant(of: find.byKey(const Key('clipTrong')), matching: find.text('Thử lại'));
    bamDuoc(thu);
    tra.remove('ytTim');
    await t.tap(thu);
    await t.pumpAndSettle();
    final pp = PhienPhat.ban;
    expect(pp.video, isNotNull);
    final k1 = KhungGoc.cuoiGoc!;
    await t.tap(find.byKey(const Key('theK_0')));
    await t.pumpAndSettle();
    expect(pp.video, isNull, reason: 'rời Clip mà clip vẫn phát');
    expect(k1.daDong, isTrue);
    expect(find.byKey(const Key('thanhPhatNho')), findsNothing);
    await t.tap(find.byKey(const Key('theK_1')));
    await t.pumpAndSettle();
    expect(pp.video, isNotNull);
    expect(KhungGoc.cuoiGoc, isNot(k1));
    expect(k1.daDong, isTrue);
  });

  // (luồng 1) chủ app chốt 19/12: bấm thẻ Clip thì BỎ phần còn lại của album; chỗ đang nghe vẫn phải ghi lịch sử
  testWidgets('X21/C3 đang nghe album ở thanh nhỏ (đã 60 giây, còn 3 bài chờ) → bấm thẻ Clip: không 2 tiếng; bài đang nghe có được giữ không?', (t) async {
    await mo(t, const TrangK());
    final pp = PhienPhat.ban;
    pp.vaoMan();
    pp.moKhung(const VideoYt(id: 'album000001', ten: 'Bài 1 album', giay: 300), 0, taoKhungMacDinh);
    final kAlbum = KhungGoc.cuoiGoc!;
    pp.hangCho.addAll(const [VideoYt(id: 'album000002', ten: 'Bài 2'), VideoYt(id: 'album000003', ten: 'Bài 3'), VideoYt(id: 'album000004', ten: 'Bài 4')]);
    pp.hangChoTuDs = true;
    kAlbum.vt.add(60000);
    await t.pump();
    pp.roiMan(pp.khung!);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('thanhPhatNho')), findsOneWidget);
    await t.tap(find.byKey(const Key('theK_1')));
    await t.pumpAndSettle();
    expect(kAlbum.daDong, isTrue, reason: 'hai tiếng chồng nhau');
    final ls = await LichSu.doc();
    final daGhi = ls.where((m) => m.v.id == 'album000001').firstOrNull;
    await t.tap(find.byKey(const Key('theK_0')));
    await t.pumpAndSettle();
    expect(daGhi?.ms, 60000, reason: 'mở Clip làm mất chỗ đang nghe của bài ở thanh nhỏ (không ghi lịch sử/Xem tiếp)');
    expect(pp.hangCho, isEmpty, reason: 'chủ app chốt: vào Clip thì bỏ album');
  });
}
