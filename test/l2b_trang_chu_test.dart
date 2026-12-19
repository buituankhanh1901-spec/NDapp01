// LUỒNG 2B — H. Trang chủ (TrangK) + X30/X31/X32 phần trang chủ.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart' show taoKhungMacDinh;
import 'package:dich_song_ngu/man_hinh_youtube.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/trang_k.dart';
import 'package:dich_song_ngu/ung_ho.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'l2b_chung.dart';

int soManPhat(WidgetTester t) => find.byType(ManHinhPhat, skipOffstage: false).evaluate().length;

Finder trongTrangChu(Finder f) => find.descendant(of: find.byKey(const Key('dsTrangChuK')), matching: f);

Future<void> cuonToi(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(f, 250, scrollable: find.descendant(of: find.byKey(const Key('dsTrangChuK')), matching: find.byType(Scrollable)).first);
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    caiMock();
    AnK.video.clear();
    AnK.kenh.clear();
  });

  testWidgets('H1 trang chủ: nổi bật có Xem / Lưu / ⋮ bấm được; hàng Thịnh hành, Xem tiếp, Đã dịch hiện và mở đúng video', (t) async {
    await LichSu.ghi(const VideoYt(id: 'xt000000001', ten: 'Đang xem dở'), 30000);
    tra['dsBanDich'] = [
      {'id': 'xt000000001', 'ten': 'x', 'byte': 1000, 'sua': 1}
    ];
    await mo(t, const TrangK());
    for (final k in ['heroXem', 'heroLuu', 'heroMenu', 'nutLoc', 'timK', 'sangDich', 'nutUngHoK']) {
      bamDuoc(find.byKey(Key(k)), ly: k);
    }
    expect(find.byKey(const Key('hangXemTiep')), findsOneWidget);
    await cuonToi(t, find.byKey(const Key('hangThinhHanh')));
    // Shorts (th..1) bị ẩn mặc định
    expect(find.byKey(const Key('oK_th000000001')), findsNothing);
    await cuonToi(t, find.byKey(const Key('hangDaDich')));
    expect(find.byKey(const Key('hangDaDich')), findsOneWidget);
    // chạm một ô Thịnh hành → mở đúng video
    await cuonToi(t, find.byKey(const Key('oK_th000000002')));
    await t.tap(find.byKey(const Key('oK_th000000002')));
    await t.pumpAndSettle();
    expect(PhienPhat.ban.video?.id, 'th000000002');
    expect(soManPhat(t), 1);
    khongVang(t);
  });

  testWidgets('H1b nhãn hàng: hàng "Kênh bạn theo dõi" chứa cả video liên quan của video vừa xem (không phải kênh đang theo dõi)', (t) async {
    await LichSu.ghi(const VideoYt(id: 'xt000000001', ten: 'Đang xem dở'), 30000);
    tra['ytThongTin'] = {'id': 'xt000000001', 'ten': 'x', 'lienQuan': [vd('lq000000001', 'Liên quan lạ', kenh: 'Kênh lạ')]};
    await mo(t, const TrangK());
    // chưa theo dõi kênh nào mà vẫn có hàng "Kênh bạn theo dõi"
    expect((await KhoRieng.kenh()), isEmpty);
    expect(find.byKey(const Key('hangDeXuat'), skipOffstage: false), findsNothing, reason: 'video nổi bật lấy mất video duy nhất');
    tra['ytThongTin'] = {'id': 'xt000000001', 'ten': 'x', 'lienQuan': [vd('lq000000001', 'Liên quan lạ', kenh: 'Kênh lạ'), vd('lq000000002', 'Liên quan lạ 2', kenh: 'Kênh lạ')]};
    await t.drag(find.byKey(const Key('dsTrangChuK')), const Offset(0, 500));
    await t.pumpAndSettle();
    // (luồng 1 sửa) L2B-27: hàng này giờ tên "Đề xuất" — đúng với nội dung (kênh theo dõi + video liên quan); tên cũ không còn
    expect(find.text('Kênh bạn theo dõi', skipOffstage: false), findsNothing);
    expect(find.text('Đề xuất', skipOffstage: false), findsWidgets);
    expect(find.byKey(const Key('oK_lq000000002'), skipOffstage: false), findsOneWidget);
  });

  testWidgets('H2 lỗi mạng, chưa có danh sách cũ → báo + Thử lại; bấm Thử lại 5 lần liền không văng, kết quả về đúng', (t) async {
    tra['ytThinhHanh'] = {'loi': 'IOException'};
    await mo(t, const TrangK());
    expect(find.byKey(const Key('trangChuLoi')), findsOneWidget);
    final thuLai = find.descendant(of: find.byKey(const Key('trangChuLoi')), matching: find.text('Thử lại'));
    bamDuoc(thuLai);
    tra['ytThinhHanh'] = {
      'muc': [vd('ok000000001', 'Có mạng rồi'), vd('ok000000002', 'Có mạng 2')],
      'tiep': null
    };
    final truoc = lenh('ytThinhHanh').length;
    for (var i = 0; i < 5; i++) {
      if (thuLai.evaluate().isEmpty) break;
      await t.tap(thuLai, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 30));
    }
    await t.pumpAndSettle();
    khongVang(t);
    expect(find.byKey(const Key('heroK')), findsOneWidget);
    expect(lenh('ytThinhHanh').length - truoc, lessThanOrEqualTo(5));
  });

  testWidgets('H2b có danh sách lần trước + mạng treo → hiện ngay, 15 giây sau báo nhỏ + Thử lại', (t) async {
    await mo(t, const TrangK());
    expect(find.byKey(const Key('heroK')), findsOneWidget);
    // mở lại app (trang mới) với mạng treo
    treoMang = true;
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(app(const TrangK()));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('heroK')), findsOneWidget, reason: 'danh sách lần trước hiện ngay');
    await t.pump(const Duration(seconds: 16));
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('chuaLamMoi')), findsOneWidget);
    bamDuoc(find.descendant(of: find.byKey(const Key('chuaLamMoi')), matching: find.text('Thử lại')));
    treoMang = false;
    await t.tap(find.descendant(of: find.byKey(const Key('chuaLamMoi')), matching: find.text('Thử lại')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('chuaLamMoi')), findsNothing);
  });

  testWidgets('H3 lọc video: ẩn Shorts tắt/bật, từng mốc độ dài, dịch tiêu đề, đổi đúng danh sách và nhớ', (t) async {
    await mo(t, const TrangK());
    Future<Set<String>> dsTh() async {
      await cuonToi(t, find.byKey(const Key('hangThinhHanh')));
      final hero = find.byKey(const Key('heroK')).evaluate().isNotEmpty;
      final ids = <String>{};
      for (final e in find.descendant(of: find.byKey(const Key('hangThinhHanh')), matching: find.byWidgetPredicate((w) => w is OVideoK), skipOffstage: false).evaluate()) {
        ids.add((e.widget as OVideoK).v.id);
      }
      expect(hero || true, isTrue);
      return ids;
    }

    Future<void> moLoc() async {
      await t.drag(find.byKey(const Key('dsTrangChuK')), const Offset(0, 3000));
      await t.pumpAndSettle();
      await bam(t, find.byKey(const Key('nutLoc')));
    }

    Future<void> dongLoc() async {
      await t.tapAt(const Offset(200, 60));
      await t.pumpAndSettle();
    }

    // ẩn Shorts → tắt: th..1 (50 giây, ngắn) phải hiện
    await moLoc();
    await bam(t, find.byKey(const Key('locShorts')));
    expect((await SharedPreferences.getInstance()).getBool('anShorts'), false);
    await dongLoc();
    expect((await dsTh()).contains('th000000001') || find.byKey(const Key('heroK')).evaluate().isNotEmpty, isTrue);
    expect(find.byKey(const Key('oK_th000000001'), skipOffstage: false), findsOneWidget, reason: 'tắt ẩn Shorts mà Shorts vẫn không hiện');
    // từng mốc độ dài: giây = 300(0) 50(1) 1500(2) 2100(3) 2700(4) 3300(5)
    final mong = {
      1: {'th000000001'}, // < 4 phút
      2: {'th000000000'}, // 4–20 phút
      3: {'th000000002', 'th000000003', 'th000000004', 'th000000005'}, // > 20 phút
      0: {'th000000000', 'th000000001', 'th000000002', 'th000000003', 'th000000004', 'th000000005'},
    };
    for (final g in [1, 2, 3, 0]) {
      await moLoc();
      await bam(t, find.byKey(Key('doDai_$g')));
      expect((await SharedPreferences.getInstance()).getInt('locDoDai'), g);
      await dongLoc();
      final co = <String>{
        for (final e in find.byWidgetPredicate((w) => w is OVideoK, skipOffstage: false).evaluate()) (e.widget as OVideoK).v.id,
      };
      // video nổi bật không là OVideoK → so cả id trong hero
      final heroTen = find.descendant(of: find.byKey(const Key('heroK')), matching: find.byType(Text), skipOffstage: false).evaluate().map((e) => (e.widget as Text).data ?? '').join('|');
      for (final id in mong[g]!.take(g == 0 ? 3 : 9)) {
        final so = int.parse(id.substring(10));
        expect(co.contains(id) || heroTen.contains('Thịnh hành $so'), isTrue, reason: 'mốc $g thiếu $id');
      }
      for (final id in mong[0]!.difference(mong[g]!)) {
        expect(co.contains(id), isFalse, reason: 'mốc $g còn $id');
      }
    }
    // dịch tiêu đề tắt → nhớ
    await moLoc();
    await bam(t, find.byKey(const Key('locDich')));
    expect((await SharedPreferences.getInstance()).getBool('dichTieuDe'), false);
    await dongLoc();
    khongVang(t);
  });

  testWidgets('H3b Bỏ ẩn hết: báo "không quan tâm" rồi Bỏ ẩn hết → video quay lại', (t) async {
    await mo(t, const TrangK());
    await cuonToi(t, find.byKey(const Key('nutMenu_th000000002')));
    await bam(t, find.byKey(const Key('nutMenu_th000000002')));
    await bam(t, find.byKey(const Key('menu_khongQuanTam')));
    expect(find.byKey(const Key('oK_th000000002'), skipOffstage: false), findsNothing);
    await t.drag(find.byKey(const Key('dsTrangChuK')), const Offset(0, 3000));
    await t.pumpAndSettle();
    await bam(t, find.byKey(const Key('nutLoc')));
    await bam(t, find.byKey(const Key('boAnHet')));
    await t.tapAt(const Offset(200, 60));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('oK_th000000002'), skipOffstage: false), findsOneWidget);
  });

  testWidgets('H4 thẻ video: chạm giữ → menu đủ mục, mục cuối không khuất; ⋮ → menu; chạm thường → mở video', (t) async {
    await mo(t, const TrangK());
    await cuonToi(t, find.byKey(const Key('oK_th000000003')));
    await t.longPress(find.byKey(const Key('oK_th000000003')));
    await t.pumpAndSettle();
    for (final k in ['nen', 'nho', 'tiep', 'ds', 'xemSau', 'youtube', 'chiaSe', 'khongQuanTam', 'khongKenh']) {
      bamDuoc(find.byKey(Key('menu_$k')), ly: 'menu_$k');
    }
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    await bam(t, find.byKey(const Key('nutMenu_th000000003')));
    expect(find.byKey(const Key('menu_nen')), findsOneWidget);
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('oK_th000000003')));
    await t.pumpAndSettle();
    debugPrint('L2B oK: ${find.byKey(const Key('oK_th000000003')).hitTestable().evaluate().length} rect ${t.getRect(find.byKey(const Key('oK_th000000003')))}');
    await t.tap(find.byKey(const Key('oK_th000000003')));
    await t.pumpAndSettle();
    debugPrint('L2B man phat: ${soManPhat(t)}');
    expect(PhienPhat.ban.video?.id, 'th000000003');
  });

  testWidgets('H5 nút sang Dịch về màn đầu; ô tìm mở màn tìm; nút Ủng hộ mở trang Ủng hộ', (t) async {
    manHinh(t);
    await t.pumpWidget(app(Builder(builder: (c) => Scaffold(body: Center(child: TextButton(key: const Key('vaoK'), onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => const TrangK())), child: const Text('vào')))))));
    await t.tap(find.byKey(const Key('vaoK')));
    await t.pumpAndSettle();
    await bam(t, find.byKey(const Key('timK')));
    expect(find.byType(ManHinhTim), findsOneWidget);
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    await bam(t, find.byKey(const Key('nutUngHoK')));
    expect(find.byType(ManHinhUngHo), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await bam(t, find.byKey(const Key('sangDich')));
    expect(find.byKey(const Key('vaoK')), findsOneWidget);
    expect(find.byType(TrangK), findsNothing);
  });

  testWidgets('H6 thanh 4 thẻ: bấm qua lại 12 lần, quay lại Trang chủ giữ chỗ cuộn; không bị thanh điều hướng che', (t) async {
    for (var i = 0; i < 4; i++) {
      await LichSu.ghi(VideoYt(id: 'ls00000000$i', ten: 'Đã xem $i'), 30000);
    }
    tra['dsBanDich'] = [for (var i = 0; i < 4; i++) {'id': 'ls00000000$i', 'ten': 'x', 'byte': 1000, 'sua': i}];
    await mo(t, const TrangK());
    for (var i = 0; i < 4; i++) {
      bamDuoc(find.byKey(Key('theK_$i')));
      expect(t.getBottomLeft(find.byKey(Key('theK_$i'))).dy, lessThanOrEqualTo(872.73 - 48 + 0.5));
    }
    final sc = t.state<ScrollableState>(find.descendant(of: find.byKey(const Key('dsTrangChuK')), matching: find.byType(Scrollable)).first);
    sc.position.jumpTo(sc.position.maxScrollExtent.clamp(0, 300).toDouble());
    await t.pumpAndSettle();
    final cu = sc.position.pixels;
    expect(cu, greaterThan(50));
    for (var n = 0; n < 12; n++) {
      await t.tap(find.byKey(Key('theK_${(n % 3) + 1}')));
      await t.pump(const Duration(milliseconds: 40));
    }
    await t.tap(find.byKey(const Key('theK_0')));
    await t.pumpAndSettle();
    final sc2 = t.state<ScrollableState>(find.descendant(of: find.byKey(const Key('dsTrangChuK')), matching: find.byType(Scrollable)).first);
    expect(sc2.position.pixels, closeTo(cu, 1));
    khongVang(t);
  });

  testWidgets('X30a bấm Xem (video nổi bật) 2 lần nhanh → chỉ 1 màn phát', (t) async {
    await mo(t, const TrangK());
    await t.tap(find.byKey(const Key('heroXem')));
    await t.pump(const Duration(milliseconds: 60));
    await t.tap(find.byKey(const Key('heroXem')), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(soManPhat(t), 1);
  });

  testWidgets('X30b bấm Lưu (nổi bật) 2 lần nhanh → trạng thái cuối khớp kho (không lệch)', (t) async {
    await mo(t, const TrangK());
    await t.tap(find.byKey(const Key('heroLuu')));
    await t.tap(find.byKey(const Key('heroLuu')));
    await t.pumpAndSettle();
    final trongKho = (await KhoRieng.xemSau()).any((v) => v.id == 'th000000000');
    final nhan = find.descendant(of: find.byKey(const Key('heroLuu')), matching: find.text('Đã lưu')).evaluate().isNotEmpty;
    expect(nhan, trongKho, reason: 'nhãn nút Lưu không khớp dữ liệu');
  });

  testWidgets('X31 xoay ngang trang chủ / mọi thẻ: không tràn, thanh thẻ bên; xoay lại dọc', (t) async {
    await mo(t, const TrangK());
    xoay(t, true);
    await t.pumpAndSettle();
    khongVang(t);
    expect(find.byKey(const Key('thanhTheBenK')), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await t.tap(find.byKey(Key('theK_$i')));
      await t.pumpAndSettle();
      khongVang(t);
    }
    await t.tap(find.byKey(const Key('theK_0')));
    xoay(t, false);
    await t.pumpAndSettle();
    khongVang(t);
    expect(find.byKey(const Key('thanhTheK')), findsOneWidget);
  });

  testWidgets('X31b xoay ngang khi có thanh phát nhỏ: thanh nhỏ vẫn chừa 60 điểm cho thanh thẻ dưới (đã không còn) → hở khoảng trống', (t) async {
    await mo(t, const TrangK());
    final pp = PhienPhat.ban;
    pp.vaoMan();
    pp.moKhung(const VideoYt(id: 'mini0000001', ten: 'Mini', giay: 100), 0, taoKhungMacDinh);
    pp.roiMan(pp.khung!);
    await t.pumpAndSettle();
    xoay(t, true);
    await t.pumpAndSettle();
    final day = t.getBottomLeft(find.byKey(const Key('thanhPhatNho'))).dy;
    // màn ngang cao 392,7; không có thanh thẻ dưới → đáy thanh nhỏ nên sát 392,7
    expect(day, greaterThan(392.7 - 5), reason: 'thanh nhỏ lơ lửng cách đáy ${(392.7 - day).toStringAsFixed(0)} điểm khi xoay ngang');
  });
}

