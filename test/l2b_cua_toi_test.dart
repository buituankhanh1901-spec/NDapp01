// LUỒNG 2B — M. Của tôi + M2 xoá nhầm + X23, X25, X28.
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/k_dich_vu.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart' show taoKhungMacDinh;
import 'package:dich_song_ngu/menu_video.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/trang_k.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'l2b_chung.dart';
import 'phien_phat_test.dart' show KhungGoc;

const v1 = VideoYt(id: 'xs000000001', ten: 'Xem sau 1');
const v2 = VideoYt(id: 'xs000000002', ten: 'Xem sau 2');
const v3 = VideoYt(id: 'xs000000003', ten: 'Xem sau 3');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    caiMock();
    TaiVeK.ban.daTai = [];
    TaiVeK.ban.dangTai = [];
  });

  Future<void> moCuaToi(WidgetTester t) async {
    await mo(t, const TrangK(tabDau: 3));
  }

  Future<void> cuon(WidgetTester t, Finder f) async {
    await t.scrollUntilVisible(f, 200, scrollable: find.descendant(of: find.byKey(const Key('dsCuaToi')), matching: find.byType(Scrollable)).first);
    await t.pumpAndSettle();
  }

  testWidgets('M1a Xem sau: hiện video; nhãn "N video" bên phải trông như nút mà bấm không được; không có Phát tất cả / trang Xem sau', (t) async {
    await KhoRieng.doiXemSau(v1);
    await KhoRieng.doiXemSau(v2);
    await moCuaToi(t);
    await cuon(t, find.byKey(const Key('hangXemSau')));
    expect(find.byKey(const Key('oK_xs000000001')), findsOneWidget);
    final nut = find.descendant(of: find.byKey(const Key('hangXemSau')), matching: find.byType(TextButton));
    expect(nut, findsOneWidget);
    expect(t.widget<TextButton>(nut).onPressed, isNotNull, reason: 'nút "2 video" của Xem sau là nút chết — không mở được trang Xem sau (Phát tất cả, xoá từng bài)');
  });

  testWidgets('M1b Xem sau: chạm video → mở đúng video; bỏ khỏi Xem sau qua menu ⋮', (t) async {
    await KhoRieng.doiXemSau(v1);
    await moCuaToi(t);
    await cuon(t, find.byKey(const Key('oK_xs000000001')));
    await bam(t, find.byKey(const Key('nutMenu_xs000000001')));
    expect(find.text('Bỏ khỏi Xem sau'), findsOneWidget);
    await bam(t, find.byKey(const Key('menu_xemSau')));
    expect(await KhoRieng.xemSau(), isEmpty);
  });

  testWidgets('M1c danh sách tự tạo: mở, Phát tất cả, Trộn bài, bỏ bài, xoá danh sách (có hỏi lại không?)', (t) async {
    await KhoRieng.themVaoDs('Nhạc', v1);
    await KhoRieng.themVaoDs('Nhạc', v2);
    await KhoRieng.themVaoDs('Nhạc', v3);
    await moCuaToi(t);
    await cuon(t, find.byKey(const Key('dsPhat_Nhạc')));
    await bam(t, find.byKey(const Key('dsPhat_Nhạc')));
    expect(find.byType(ManHinhDanhSach), findsOneWidget);
    await bam(t, find.byKey(const Key('phatTatCa')));
    final pp = PhienPhat.ban;
    expect(pp.video?.id, v1.id);
    expect(pp.hangCho.map((v) => v.id), [v2.id, v3.id]);
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    await bam(t, find.byKey(const Key('tronBai')));
    expect({pp.video!.id, ...pp.hangCho.map((v) => v.id)}.length, 3);
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    await bam(t, find.descendant(of: find.byKey(Key('dong_${v2.id}')), matching: find.byTooltip('Bỏ khỏi danh sách')));
    expect((await KhoRieng.danhSach())['Nhạc']!.map((v) => v.id), [v1.id, v3.id]);
    // xoá cả danh sách
    await bam(t, find.byTooltip('Xoá danh sách'));
    final conDs = (await KhoRieng.danhSach()).containsKey('Nhạc');
    expect(conDs || find.byType(AlertDialog).evaluate().isNotEmpty || find.text('Hoàn tác').evaluate().isNotEmpty, isTrue,
        reason: 'bấm thùng rác là xoá luôn cả danh sách, không hỏi lại, không Hoàn tác');
  });

  testWidgets('M1d lịch sử: "Tất cả" mở trang; xoá một (có Hoàn tác?), vuốt xoá, Xoá toàn bộ → Huỷ giữ nguyên, Xoá → hết', (t) async {
    for (var i = 1; i <= 4; i++) {
      await LichSu.ghi(VideoYt(id: 'ls00000000$i', ten: 'LS $i'), 5000);
    }
    await moCuaToi(t);
    await cuon(t, find.byKey(const Key('hangLichSu')));
    await bam(t, find.descendant(of: find.byKey(const Key('hangLichSu')), matching: find.text('Tất cả')));
    expect(find.byType(TrangLichSuK), findsOneWidget);
    await bam(t, find.byKey(const Key('xoaLs_ls000000002')));
    final coHoanTac = find.text('Hoàn tác').evaluate().isNotEmpty;
    await t.drag(find.byKey(const Key('dongK_ls000000003')), const Offset(-500, 0));
    await t.pumpAndSettle();
    expect((await LichSu.doc()).map((m) => m.v.id), ['ls000000004', 'ls000000001']);
    await bam(t, find.byKey(const Key('xoaHetXem')));
    await bam(t, find.text('Huỷ'));
    expect((await LichSu.doc()).length, 2);
    await bam(t, find.byKey(const Key('xoaHetXem')));
    await bam(t, find.byKey(const Key('dongYXoaXem')));
    expect(await LichSu.doc(), isEmpty);
    expect(coHoanTac, isTrue, reason: 'xoá một video khỏi lịch sử (nút ✕ hoặc vuốt) không hỏi, không Hoàn tác');
  });

  testWidgets('M1e Tạm dừng ghi → xem video không ghi; bật lại → ghi', (t) async {
    await mo(t, const TrangLichSuK(goc: 'en', dich: 'vi'));
    await bam(t, find.byKey(const Key('dungGhiLs')));
    expect((await SharedPreferences.getInstance()).getBool('dungGhiLichSu'), isTrue);
    await LichSu.ghi(v1, 9000);
    expect(await LichSu.doc(), isEmpty);
    await bam(t, find.byKey(const Key('dungGhiLs')));
    await LichSu.ghi(v1, 9000);
    expect((await LichSu.doc()).single.v.id, v1.id);
  });

  testWidgets('M1f hàng Lịch sử ở Của tôi cập nhật khi xem xong video rồi quay lại thẻ Của tôi', (t) async {
    await moCuaToi(t);
    await t.tap(find.byKey(const Key('theK_0')));
    await t.pumpAndSettle();
    await LichSu.ghi(const VideoYt(id: 'moi00000001', ten: 'Vừa xem'), 60000); // như xem một video ở Trang chủ
    await t.tap(find.byKey(const Key('theK_3')));
    await t.pumpAndSettle();
    await cuon(t, find.byKey(const Key('hangLichSu')));
    expect(find.byKey(const Key('oK_moi00000001')), findsOneWidget, reason: 'xem video xong quay lại Của tôi: Lịch sử vẫn trống tới khi kéo làm mới');
  });

  testWidgets('M1g file đã tải: chạm → phát; Xoá → hỏi lại, Huỷ giữ, Xoá thì mất; đang tải → Huỷ tải', (t) async {
    TaiVeK.ban.daTai = [const MucTai(ma: 'm1', id: 'tai00000001', loai: 'amThanh', ten: 'Bài đã tải', uri: 'content://1', xong: true)];
    await moCuaToi(t);
    // (luồng 1 sửa, 1.9.11) file đã tải nằm trong Thư viện → ô "Đã tải" → trang Đã tải
    await cuon(t, find.byKey(const Key('oDaTai')));
    expect(find.descendant(of: find.byKey(const Key('oDaTai')), matching: find.text('1 file')), findsOneWidget);
    await bam(t, find.byKey(const Key('oDaTai')));
    await bam(t, find.byKey(const Key('daTai_m1')));
    expect((lenh('phatTep').single.arguments as Map)['uri'], 'content://1');
    await t.pump(const Duration(seconds: 4));
    await bam(t, find.descendant(of: find.byKey(const Key('daTai_m1')), matching: find.byTooltip('Xoá file')));
    expect(find.byType(AlertDialog), findsOneWidget);
    await bam(t, find.text('Huỷ'));
    expect(TaiVeK.ban.daTai.length, 1);
    await bam(t, find.descendant(of: find.byKey(const Key('daTai_m1')), matching: find.byTooltip('Xoá file')));
    await bam(t, find.descendant(of: find.byType(AlertDialog), matching: find.text('Xoá')));
    expect(TaiVeK.ban.daTai, isEmpty);
    expect(lenh('taiXoa'), hasLength(1));
    tra['taiTienDo'] = [
      {'ma': 'm2', 'id': 'tai00000002', 'loai': 'video', 'ten': 'Đang tải', 'pt': 40}
    ];
    await TaiVeK.ban.hoi();
    await t.pump(const Duration(milliseconds: 300));
    final huy = find.descendant(of: find.byKey(const Key('dangTai_m2')), matching: find.byTooltip('Huỷ tải'));
    await t.ensureVisible(huy);
    await t.pump(const Duration(milliseconds: 300));
    bamDuoc(huy);
    await t.tap(huy);
    await t.pump(const Duration(milliseconds: 300));
    expect((lenh('taiHuy').single.arguments as Map)['ma'], 'm2');
    tra['taiTienDo'] = <Object?>[];
    await TaiVeK.ban.hoi();
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('M1h Bản đã dịch: Giữ lại ↔ Bỏ giữ lại đổi ngay và nhớ', (t) async {
    tra['dsBanDich'] = [
      {'id': 'bd000000001', 'ten': 'a', 'byte': 2048, 'sua': 1}
    ];
    await moCuaToi(t);
    await cuon(t, find.byKey(const Key('moDaDich')));
    await bam(t, find.byKey(const Key('moDaDich')));
    await bam(t, find.byKey(const Key('giu_bd000000001')));
    expect(await LichSu.docGiu(), contains('bd000000001'));
    await bam(t, find.byKey(const Key('giu_bd000000001')));
    expect(await LichSu.docGiu(), isNot(contains('bd000000001')));
  });

  testWidgets('M1i Sổ tay câu: mở, chạm câu mở video đúng giây; vuốt xoá (có Hoàn tác?)', (t) async {
    await SoTay.them(const CauLuu(id: 'st000000001', ten: 'Video', en: 'Hello', vi: 'Xin chào', ms: 42000));
    await moCuaToi(t);
    await cuon(t, find.byKey(const Key('luu_soTay')));
    await bam(t, find.byKey(const Key('luu_soTay')));
    await t.drag(find.text('Xin chào'), const Offset(-500, 0));
    await t.pumpAndSettle();
    expect(await SoTay.doc(), isEmpty);
    expect(find.text('Hoàn tác'), findsOneWidget, reason: 'vuốt nhầm là mất câu đã lưu, không Hoàn tác');
  });

  testWidgets('M1j sổ từ: xoá một từ (có Hoàn tác?)', (t) async {
    await SoTuK.them((tu: 'serendipity', nghia: 'tình cờ may mắn', cau: ''));
    await moCuaToi(t);
    await cuon(t, find.byKey(const Key('tu_serendipity')));
    await bam(t, find.descendant(of: find.byKey(const Key('tu_serendipity')), matching: find.byTooltip('Xoá')));
    expect(await SoTuK.doc(), isEmpty);
    expect(find.text('Hoàn tác'), findsOneWidget, reason: 'xoá từ trong sổ từ: không hỏi, không Hoàn tác');
  });

  testWidgets('M1k Đề xuất sạch bật → về Trang chủ phải ẩn Shorts / tiêu đề giật tít ngay', (t) async {
    tra['ytThinhHanh'] = {
      'muc': [vd('th000000000', 'Video đầu'), vd('gt000000001', 'SỐC!!! KHÔNG THỂ TIN NỔI điều này xảy ra'), vd('th000000002', 'Video ba')],
      'tiep': null
    };
    await mo(t, const TrangK());
    expect(find.byKey(const Key('oK_gt000000001'), skipOffstage: false), findsOneWidget);
    await t.tap(find.byKey(const Key('theK_3')));
    await t.pumpAndSettle();
    await cuon(t, find.byKey(const Key('deXuatSach')));
    await bam(t, find.byKey(const Key('deXuatSach')));
    expect((await SharedPreferences.getInstance()).getBool('deXuatSach'), isTrue);
    await t.tap(find.byKey(const Key('theK_0')));
    await t.pumpAndSettle();
    expect(laGiatTit('SỐC!!! KHÔNG THỂ TIN NỔI điều này xảy ra'), isTrue);
    expect(find.byKey(const Key('oK_gt000000001'), skipOffstage: false), findsNothing, reason: 'bật Đề xuất sạch xong quay về Trang chủ vẫn còn video giật tít (phải kéo làm mới)');
  });

  testWidgets('M1l Dịch tiêu đề (Của tôi) tắt → nhớ; tiêu đề đã dịch trước đó không còn hiện bản dịch', (t) async {
    tra['dichTieuDe'] = (c) => {'ds': [for (final _ in ((c.arguments as Map)['ds'] as List)) 'TIÊU ĐỀ ĐÃ DỊCH']};
    LocVideo.dichTieuDe = true;
    await LocVideo.lamDep([const VideoYt(id: 'dt000000001', ten: 'English title')]);
    LocVideo.dichTieuDe = false;
    expect(LocVideo.daLam(const VideoYt(id: 'dt000000001', ten: 'English title')).ten, 'English title', reason: 'tắt dịch tiêu đề mà Tìm kiếm / trang kênh vẫn hiện tiêu đề đã dịch (bộ nhớ daLam)');
  });

  testWidgets('M1m Hộp đen: mở, Copy → có trong bộ nhớ tạm', (t) async {
    String? daChep;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') daChep = (c.arguments as Map)['text'] as String?;
      return null;
    });
    await moCuaToi(t);
    await cuon(t, find.text('Hộp đen'));
    await bam(t, find.text('Hộp đen'));
    await bam(t, find.text('Copy nhật ký'));
    expect(daChep, isNotNull);
    expect(daChep!.length, greaterThan(20));
  });

  testWidgets('X23 đang phát danh sách "Nhạc" (bài 1, chờ bài 2, 3) → bỏ bài 2 khỏi danh sách → hàng chờ phải bỏ bài 2', (t) async {
    await KhoRieng.themVaoDs('Nhạc', v1);
    await KhoRieng.themVaoDs('Nhạc', v2);
    await KhoRieng.themVaoDs('Nhạc', v3);
    await mo(t, const ManHinhDanhSach(ten: 'Nhạc'));
    await bam(t, find.byKey(const Key('phatTatCa')));
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    await bam(t, find.descendant(of: find.byKey(Key('dong_${v2.id}')), matching: find.byTooltip('Bỏ khỏi danh sách')));
    expect(PhienPhat.ban.hangCho.map((v) => v.id), isNot(contains(v2.id)), reason: 'đã bỏ bài khỏi danh sách mà lát nữa nó vẫn tự phát');
  });

  testWidgets('X25a tạm dừng ghi lịch sử + tự phát tiếp từ hàng chờ (ở thanh nhỏ) → không ghi lén', (t) async {
    caiMock(prefs: {'dungGhiLichSu': true});
    await mo(t, const SizedBox());
    final pp = PhienPhat.ban;
    pp.vaoMan();
    pp.moKhung(v1, 0, taoKhungMacDinh);
    pp.hangCho.add(v2);
    pp.roiMan(pp.khung!);
    final k = KhungGoc.cuoiGoc!;
    k.vt.add(90000);
    await t.pump();
    k.het = true;
    k.vt.add(100000);
    await t.pumpAndSettle();
    expect(pp.video?.id, v2.id, reason: 'hết bài ở thanh nhỏ mà không tự sang bài chờ');
    expect(await LichSu.doc(), isEmpty);
  });

  testWidgets('X25b app đang chạy nền (màn phát còn mở) hết bài → trình phát tự sang bài chờ ngay (không đợi mở app)', (t) async {
    await mo(t, const SizedBox());
    final cu = PhienPhat.dangChayNen;
    PhienPhat.dangChayNen = () => true;
    addTearDown(() => PhienPhat.dangChayNen = cu);
    final pp = PhienPhat.ban;
    pp.vaoMan();
    pp.moKhung(v1, 0, taoKhungMacDinh);
    var doiMan = 0;
    pp.moTiepTrenMan = (_) => doiMan++;
    pp.hangCho.add(v2);
    final k = KhungGoc.cuoiGoc!;
    k.het = true;
    k.vt.add(100000);
    await t.pump();
    expect(pp.video?.id, v2.id);
    expect(doiMan, 0, reason: 'lúc nền không được đổi màn (máy không vẽ)');
    expect(KhungGoc.cuoiGoc, isNot(k));
    pp.roiMan(pp.khung!);
  });

  testWidgets('X25c chạy nền, hàng chờ rỗng, video liên quan có → 5 giây sau tự phát (Phát nền giữ nguyên)', (t) async {
    await mo(t, const SizedBox());
    final cu = PhienPhat.dangChayNen;
    PhienPhat.dangChayNen = () => true;
    addTearDown(() => PhienPhat.dangChayNen = cu);
    final pp = PhienPhat.ban;
    pp.vaoMan();
    pp.moKhung(v1, 0, taoKhungMacDinh);
    final k = KhungGoc.cuoiGoc!;
    await k.datNen(true);
    pp.moTiepTrenMan = (_) {};
    pp.lienQuan = const [VideoYt(id: 'lq000000001', ten: 'Liên quan')];
    k.het = true;
    k.vt.add(100000);
    await t.pump();
    await t.pump(const Duration(seconds: 6));
    expect(pp.video?.id, 'lq000000001', reason: 'phát nền: hết video không tự sang video liên quan');
    expect(KhungGoc.cuoiGoc!.nenCo, isTrue, reason: 'bài mới không giữ chế độ Phát nền');
    pp.roiMan(pp.khung!);
  });

  testWidgets('X30 tạo danh sách mới: bấm "Tạo" 2 lần nhanh → không đóng nhầm màn, không tạo 2 danh sách', (t) async {
    await mo(t, Builder(builder: (c) => Scaffold(body: Center(child: TextButton(key: const Key('moDs'), onPressed: () => chonDanhSach(c, v1), child: const Text('mở'))))));
    await bam(t, find.byKey(const Key('moDs')));
    await bam(t, find.byKey(const Key('taoDsMoi')));
    await t.enterText(find.byKey(const Key('oTenDs')), 'Mới');
    await t.tap(find.byKey(const Key('nutTaoDs')));
    await t.pump(const Duration(milliseconds: 40));
    await t.tap(find.byKey(const Key('nutTaoDs')), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('moDs')), findsOneWidget, reason: 'bấm Tạo 2 lần làm đóng luôn màn bên dưới');
    expect((await KhoRieng.danhSach()).keys.where((k) => k == 'Mới').length, 1);
  });

  testWidgets('X30b trùng tên khác hoa/thường/dấu cách: "Nhạc" và " nhạc " → bao nhiêu danh sách?', (t) async {
    await KhoRieng.themVaoDs('Nhạc', v1);
    await KhoRieng.themVaoDs(' nhạc ', v2);
    final keys = (await KhoRieng.danhSach()).keys.toList();
    expect(keys.length, 1, reason: 'tạo ra 2 danh sách gần như trùng tên: $keys');
  });

  testWidgets('X31 xoay ngang Của tôi / lịch sử: không tràn', (t) async {
    for (var i = 1; i <= 3; i++) {
      await LichSu.ghi(VideoYt(id: 'ls00000000$i', ten: 'LS $i ${'rất dài ' * 10}'), 5000);
    }
    await moCuaToi(t);
    xoay(t, true);
    await t.pumpAndSettle();
    khongVang(t);
    await t.drag(find.byKey(const Key('dsCuaToi')), const Offset(0, -2000));
    await t.pumpAndSettle();
    khongVang(t);
    xoay(t, false);
    await t.pumpAndSettle();
    khongVang(t);
  });

  test('M2 dữ liệu hỏng không văng', () async {
    SharedPreferences.setMockInitialValues({'xemSau': '{hỏng', 'danhSachPhat': '[1,2', 'lichSuXem': jsonEncode('x')});
    expect(await KhoRieng.xemSau(), isEmpty);
    expect(await KhoRieng.danhSach(), isEmpty);
    expect(await LichSu.doc(), isEmpty);
  });
}
