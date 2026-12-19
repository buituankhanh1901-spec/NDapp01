// 1.6.6: phiên phát chung + thanh phát nhỏ (S…, T…), kho riêng (K…), menu ⋮ (N…), phụ đề/tốc độ/hẹn giờ (M7…).
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart' as mhp;
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/thanh_phat_nho.dart';
import 'package:dich_song_ngu/trinh_phat.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'trinh_phat_test.dart' show KhungGia, pdGia;

/// Khung giả có đủ việc thêm (như trình phát không quảng cáo).
class KhungGoc extends KhungGia implements KhungPhatThem {
  static KhungGoc? cuoiGoc;
  bool chayCo = true, nenCo = false, het = false;
  double toc = 1;
  KhungGoc(super.id, super.bd) {
    cuoiGoc = this;
  }
  static KhungPhat taoGoc(String id, int bd) => KhungGoc(id, bd);
  @override
  bool get laGoc => true;
  @override
  bool get dangChay => chayCo;
  @override
  bool get nen => nenCo;
  @override
  Size get coHinh => const Size(1280, 720);
  @override
  void chay(bool co) => chayCo = co;
  @override
  Future<bool> datNen(bool co) async => nenCo = co;
  @override
  Future<String> thuNho() async => 'ok';
  @override
  bool get daHet => het;
  @override
  void tocDo(double t) => toc = t;
}

class KhungChinhThuc extends KhungGoc {
  KhungChinhThuc(super.id, super.bd);
  static KhungPhat tao(String id, int bd) => KhungChinhThuc(id, bd);
  @override
  bool get laGoc => false;
}

const vA = VideoYt(id: 'aaaaaaaaaaa', ten: 'Video A', kenh: 'Kênh A', giay: 100);
const vB = VideoYt(id: 'bbbbbbbbbbb', ten: 'Video B', kenh: 'Kênh B', giay: 100);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final goi = <MethodCall>[];
  List taiTro = [];
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    goi.clear();
    taiTro = [];
    PhienPhat.ban.datLai();
    taoKhungMacDinh = KhungGoc.taoGoc;
    DongCo.dangThuNho.value = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c);
      if (c.method == 'ytTaiTro') return {'ds': taiTro};
      return null;
    });
  });

  test('LT1 bật lồng tiếng → gửi cấu hình + bật đúng video; mở video khác vẫn lồng tiếng; tắt → ltTat', () async {
    final p = PhienPhat.ban;
    p.moKhung(vA, 0, KhungGoc.taoGoc);
    await p.datLongTieng(true);
    final bat = goi.where((c) => c.method == 'ltBat').toList();
    expect(bat.single.arguments, {'id': vA.id, 'goc': 'en', 'dich': 'vi'});
    expect(goi.any((c) => c.method == 'ltCauHinh'), true);
    goi.clear();
    p.moKhung(vB, 0, KhungGoc.taoGoc);
    expect(goi.where((c) => c.method == 'ltBat').single.arguments['id'], vB.id, reason: 'nhớ bật cho video sau');
    await p.datLongTieng(false);
    expect(goi.any((c) => c.method == 'ltTat'), true);
    expect((await SharedPreferences.getInstance()).getBool('longTieng'), false);
  });

  test('LT2 trình phát chính thức (dự phòng) → báo, không bật lồng tiếng', () async {
    final p = PhienPhat.ban;
    final sk = <String>[];
    final n = p.suKien.listen((e) => sk.add(e.chu));
    p.moKhung(vA, 0, KhungChinhThuc.tao);
    await p.datLongTieng(true);
    await Future.delayed(Duration.zero);
    expect(goi.where((c) => c.method == 'ltBat'), isEmpty);
    expect(sk.single, contains('trình phát không quảng cáo'));
    n.cancel();
    await p.datLongTieng(false);
  });

  test('LT3 đổi giọng / tự động / tốc độ / tiếng gốc → gửi xuống máy và nhớ', () async {
    final p = PhienPhat.ban;
    await p.datGiongLt(giong: 'gem:Puck', tuDong: false, toc: 1.1, goc: 0.2);
    final c = goi.lastWhere((c) => c.method == 'ltCauHinh').arguments as Map;
    expect((c['giong'], c['tuOnDinh'], c['toc'], c['gocNoi']), ('gem:Puck', false, 1.1, 0.2));
    final sp = await SharedPreferences.getInstance();
    expect((sp.getString('giongLt'), sp.getBool('tuOnDinh'), sp.getDouble('tocGiong')), ('gem:Puck', false, 1.1));
    await p.datGiongLt(giong: 'may:0', tuDong: true, toc: 1, goc: 0.15);
  });

  test('LT4 vòng giọng giống VongGiong.kt; tên giọng', () {
    expect(vongGiongLt('gem:Kore', 5, true), ['gem:Kore', 'gem:Aoede', 'gem:Leda', 'may:0']);
    expect(vongGiongLt('gem:Puck', 5, true), ['gem:Puck', 'gem:Charon', 'gem:Fenrir', 'may:0']);
    expect(vongGiongLt('may:2', 5, true), ['may:2', 'may:3']);
    expect(vongGiongLt('may:4', 5, true), ['may:4', 'may:0']);
    expect(vongGiongLt('may:0', 1, true), ['may:0']);
    expect(vongGiongLt('gem:Kore', 5, false), ['gem:Kore']);
    expect(vongGiongLt('rac', 5, false), ['may:0']);
    expect((tenGiongLt('may:0'), tenGiongLt('gem:Kore')), ('Giọng máy 1', 'Kore'));
  });

  test('LT5 cài đặt cũ Nữ/Nam → giọng máy 1/2; khoá Gemini gửi xuống máy', () async {
    SharedPreferences.setMockInitialValues({'giongNam': true, 'aiKhoa_gemini': 'k123'});
    final p = PhienPhat.ban;
    await p.napCaiDat();
    expect(p.giongLt, 'may:1');
    expect(p.coKhoaGem, true);
    final c = goi.lastWhere((c) => c.method == 'ltCauHinh').arguments as Map;
    expect((c['giong'], c['khoaGem']), ('may:1', 'k123'));
    await p.datGiongLt(giong: 'may:0');
  });

  test('S1 mở lại đúng video đang phát → dùng lại trình phát', () {
    final p = PhienPhat.ban;
    final k1 = p.moKhung(vA, 0, KhungGoc.taoGoc);
    p.ms = 42000;
    final k2 = p.moKhung(vA, 0, KhungGoc.taoGoc);
    expect(identical(k1, k2), true);
    expect(p.ms, 42000);
  });

  test('S2 mở video khác → đóng trình phát cũ', () {
    final p = PhienPhat.ban;
    final k1 = p.moKhung(vA, 0, KhungGoc.taoGoc) as KhungGoc;
    p.moKhung(vB, 0, KhungGoc.taoGoc);
    expect(k1.daDong, true);
    expect(p.id, vB.id);
  });

  test('S3 rời màn: trình phát chính thức → đóng; không quảng cáo → còn ở thanh nhỏ', () {
    final p = PhienPhat.ban;
    final k = p.moKhung(vA, 0, KhungGia.tao);
    p.vaoMan();
    p.roiMan(k);
    expect(p.khung, isNull);
    final g = p.moKhung(vB, 0, KhungGoc.taoGoc);
    p.vaoMan();
    p.roiMan(g);
    expect(p.coMini, true);
  });

  test('S4 hết video → phát video kế trong hàng chờ; hẹn "hết video" → dừng', () async {
    final p = PhienPhat.ban;
    final g = p.moKhung(vA, 0, KhungGoc.taoGoc) as KhungGoc;
    p.themHangCho(vB);
    g.het = true;
    g.vt.add(100000);
    await Future.delayed(Duration.zero);
    expect(p.id, vB.id);
    expect(p.hangCho, isEmpty);
    final g2 = KhungGoc.cuoiGoc!;
    p.themHangCho(vA);
    p.datHenGio(-1);
    g2.het = true;
    g2.vt.add(100000);
    await Future.delayed(Duration.zero);
    expect(p.id, vB.id, reason: 'hẹn hết video thì không phát tiếp');
    expect(p.henGio, 0);
  });

  testWidgets('S5 hẹn giờ tắt tới giờ → tạm dừng; đổi hẹn → huỷ hẹn cũ', (t) async {
    final p = PhienPhat.ban;
    final g = p.moKhung(vA, 0, KhungGoc.taoGoc) as KhungGoc;
    p.datHenGio(15);
    await t.pump(const Duration(minutes: 10));
    p.datHenGio(30);
    await t.pump(const Duration(minutes: 10));
    expect(g.chayCo, true);
    await t.pump(const Duration(minutes: 21));
    expect(g.chayCo, false);
    expect(p.henGio, 0);
    p.datLai();
  });

  const vC = VideoYt(id: 'ccccccccccc', ten: 'Video C', kenh: 'Kênh C', giay: 100);

  testWidgets('S8 hết video, hàng chờ trống → đếm 5 giây rồi tự phát video liên quan', (t) async {
    final p = PhienPhat.ban;
    final g = p.moKhung(vA, 0, KhungGoc.taoGoc) as KhungGoc;
    p.lienQuan = const [vA, vC];
    final sk = <String>[];
    final nghe = p.suKien.listen((e) => sk.add(e.chu));
    g.het = true;
    g.vt.add(100000);
    await t.pump();
    expect(sk.single, contains('Video C'));
    expect(p.id, vA.id, reason: 'chưa đủ 5 giây');
    g.vt.add(100000);
    await t.pump(const Duration(seconds: 5));
    expect(p.id, vC.id, reason: 'bỏ qua chính video đang xem, phát video liên quan đầu tiên');
    expect(sk.length, 1, reason: 'mỗi lần hết chỉ báo một lần');
    nghe.cancel();
    PhienPhat.ban.datLai();
  });

  testWidgets('S8b bấm Huỷ hoặc tắt tự phát tiếp → không phát', (t) async {
    final p = PhienPhat.ban;
    var g = p.moKhung(vA, 0, KhungGoc.taoGoc) as KhungGoc;
    p.lienQuan = const [vC];
    final sk = <({String chu, String? nutChu, VoidCallback? nut})>[];
    final nghe = p.suKien.listen(sk.add);
    g.het = true;
    g.vt.add(100000);
    await t.pump();
    sk.single.nut!();
    await t.pump(const Duration(seconds: 6));
    expect(p.id, vA.id, reason: 'Huỷ');
    await p.datTuPhatTiep(false);
    g = p.moKhung(vB, 0, KhungGoc.taoGoc) as KhungGoc;
    p.lienQuan = const [vC];
    g.het = true;
    g.vt.add(100000);
    await t.pump(const Duration(seconds: 6));
    expect(p.id, vB.id, reason: 'đã tắt tự phát tiếp');
    nghe.cancel();
    PhienPhat.ban.datLai();
  });

  test('S7 tốc độ, phụ đề nhớ lại; tốc độ áp vào video mới', () async {
    final p = PhienPhat.ban;
    await p.datTocDo(1.5);
    await p.datPhuDe(false);
    p.datLai();
    await p.napCaiDat();
    expect((p.tocDo, p.phuDeBat), (1.5, false));
    final g = p.moKhung(vA, 0, KhungGoc.taoGoc) as KhungGoc;
    expect(g.toc, 1.5);
    expect(goi.where((c) => c.method == 'ytTaiTro'), isEmpty, reason: '1.6.11: không còn SponsorBlock');
  });

  testWidgets('T1 thanh nhỏ chỉ hiện khi có video và không có màn phát; chạm ✕ thì tắt', (t) async {
    await t.pumpWidget(MaterialApp(
      navigatorKey: khoaDieuHuong,
      builder: (_, c) => Stack(children: [c!, const ThanhPhatNho()]),
      home: const Scaffold(body: Text('trang chủ')),
    ));
    expect(find.byKey(const Key('thanhPhatNho')), findsNothing);
    khoaDieuHuong.currentState!.push(MaterialPageRoute(builder: (_) => ManHinhPhat(pd: pdGia(3), video: vA)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('thanhPhatNho')), findsNothing, reason: 'đang mở màn phát');
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('thanhPhatNho')), findsOneWidget);
    await t.tap(find.byKey(const Key('miniTat')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('thanhPhatNho')), findsNothing);
    expect(KhungGoc.cuoiGoc!.daDong, true);
  });

  testWidgets('T5 T6 T7 khung nổi: kéo đi không lọt khỏi màn, kéo góc đổi cỡ 140–340, về lại dạng thanh', (t) async {
    addTearDown(() {
      ThanhPhatNho.noi.value = false;
      ThanhPhatNho.viTri.value = null;
      ThanhPhatNho.rong.value = 200;
    });
    await t.pumpWidget(MaterialApp(
      navigatorKey: khoaDieuHuong,
      builder: (_, c) => Stack(children: [c!, const ThanhPhatNho()]),
      home: const Scaffold(body: Text('trang chủ')),
    ));
    khoaDieuHuong.currentState!.push(MaterialPageRoute(builder: (_) => ManHinhPhat(pd: pdGia(3), video: vA)));
    await t.pumpAndSettle();
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('miniNoi')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('khungNoi')), findsOneWidget);
    final man = t.view.physicalSize / t.view.devicePixelRatio;
    await t.drag(find.byKey(const Key('khungNoi')), const Offset(-5000, -5000));
    await t.pumpAndSettle();
    final r = t.getRect(find.byKey(const Key('khungNoi')));
    expect(r.left, greaterThanOrEqualTo(8));
    expect(r.top, greaterThanOrEqualTo(8));
    expect(r.right, lessThanOrEqualTo(man.width));
    await t.drag(find.byKey(const Key('noiDoiCo')), const Offset(3000, 0));
    await t.pumpAndSettle();
    expect(t.getSize(find.byKey(const Key('khungNoi'))).width, 340);
    expect(t.getSize(find.byKey(const Key('khungNoi'))).height, closeTo(340 * 9 / 16, 0.1));
    await t.drag(find.byKey(const Key('noiDoiCo')), const Offset(-3000, 0));
    await t.pumpAndSettle();
    expect(t.getSize(find.byKey(const Key('khungNoi'))).width, 140);
    await t.tap(find.byKey(const Key('noiVeThanh')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('thanhPhatNho')), findsOneWidget);
    await t.tap(find.byKey(const Key('miniTat')));
    await t.pumpAndSettle();
  });

  testWidgets('L7 lặp lại video: bật trong bánh răng; hết video → phát lại từ đầu; video khác thì tự tắt', (t) async {
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pdGia(3), video: vA)));
    await t.pumpAndSettle();
    expect(PhienPhat.ban.lapLai, false);
    await t.tap(find.byKey(const Key('nutCaiDat')).first);
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('lapVideo')));
    await t.tap(find.byKey(const Key('lapVideo')));
    await t.pumpAndSettle();
    expect(PhienPhat.ban.lapLai, true);
    await t.pumpWidget(const SizedBox());
    PhienPhat.ban.dong();
  });

  testWidgets('M7 tắt phụ đề → danh sách câu ẩn, có nút Bật', (t) async {
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pdGia(3), video: vA)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('goc_0')), findsOneWidget); // 1.7.3 trang K: câu nằm trong danh sách trang
    await PhienPhat.ban.datPhuDe(false);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('goc_0')), findsNothing);
    await t.tap(find.byKey(const Key('batLaiPhuDe')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('goc_0')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  test('K1 K2 K3 kho riêng: theo dõi, Xem sau, danh sách phát', () async {
    await KhoRieng.theoDoi(const KenhYt(url: 'u1', ten: 'A'), true);
    await KhoRieng.theoDoi(const KenhYt(url: 'u1', ten: 'A'), true);
    expect((await KhoRieng.kenh()).length, 1);
    expect(await KhoRieng.doiXemSau(vA), true);
    expect(await KhoRieng.doiXemSau(vA), false);
    expect(await KhoRieng.themVaoDs('Phim', vA), true);
    expect(await KhoRieng.themVaoDs(' Phim ', vA), false, reason: 'đã có');
    await KhoRieng.themVaoDs('Phim', vB);
    expect((await KhoRieng.danhSach())['Phim']!.length, 2);
    SharedPreferences.setMockInitialValues({'kenhTheoDoi': '{hỏng', 'danhSachPhat': '[1]'});
    expect(await KhoRieng.kenh(), isEmpty);
    expect(await KhoRieng.danhSach(), isEmpty);
  });

  testWidgets('N1 N4 menu ⋮ ở màn phát: Xem sau, Phát tiếp theo vào hàng chờ; bánh răng đổi tốc độ', (t) async {
    const v = VideoYt(id: 'GJLlxj_dtq8', ten: 'Video gốc', giay: 100);
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pdGia(3), video: v)));
    await t.pump();
    await t.tap(find.byKey(const Key('nutCaiDat')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tocDo_1.5')));
    await t.pumpAndSettle();
    expect(PhienPhat.ban.tocDo, 1.5);
    expect(KhungGoc.cuoiGoc!.toc, 1.5);
    await t.tapAt(const Offset(400, 20));
    await t.pumpAndSettle();
    // 1.7.3 trang K: nút ⋮ nằm trên video, hiện khi chạm video
    Future<void> moMenu() async {
      if (find.byKey(const Key('menuDangXem')).evaluate().isEmpty) {
        await t.tap(find.byKey(const Key('khungGia')));
        await t.pump(const Duration(milliseconds: 350));
      }
      await t.tap(find.byKey(const Key('menuDangXem')));
    }
    await moMenu();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('menu_xemSau')));
    await t.pumpAndSettle();
    expect((await KhoRieng.xemSau()).single.id, v.id);
    await moMenu();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('menu_tiep')));
    await t.pumpAndSettle();
    // 1.9.9 MN4: menu của chính video đang phát → không xếp nó vào hàng chờ của nó (trước đây xếp → hết bài phát lại bài cũ)
    expect(PhienPhat.ban.hangCho, isEmpty);
    expect(find.text('Video này đang phát'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('M11 chạm 2 lần nửa phải tới 5 giây, nửa trái lùi 5 giây, không lùi quá 0', (t) async {
    const v = VideoYt(id: 'GJLlxj_dtq8', ten: 'Video gốc', giay: 100);
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pdGia(3), video: v)));
    await t.pump();
    final g = KhungGoc.cuoiGoc!;
    g.vt.add(20000);
    await t.pump();
    final o = t.getRect(find.byKey(const Key('khungGia')));
    Future<void> hai(Offset p) async {
      await t.tapAt(p);
      await t.pump(const Duration(milliseconds: 50));
      await t.tapAt(p);
      await t.pump(const Duration(milliseconds: 50));
    }
    await hai(Offset(o.right - 30, o.center.dy));
    expect(g.daTua.last, 25000);
    expect(find.byKey(const Key('lopNhay')), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    await hai(Offset(o.left + 30, o.center.dy));
    expect(g.daTua.last, 20000);
    g.vt.add(2000);
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    await hai(Offset(o.left + 30, o.center.dy));
    expect(g.daTua.last, 0);
    await t.pump(const Duration(seconds: 4));
    await t.pumpWidget(const SizedBox());
  });

  // ---------- 1.6.6.1 ----------
  testWidgets('M12 giữ tay → 2x, thả → về tốc độ đang chọn', (t) async {
    const v = VideoYt(id: 'GJLlxj_dtq8', ten: 'Video gốc', giay: 100);
    await PhienPhat.ban.datTocDo(1.25);
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pdGia(3), video: v)));
    await t.pump();
    final g = KhungGoc.cuoiGoc!;
    final o = t.getCenter(find.byKey(const Key('khungGia')));
    final cu = await t.startGesture(o + const Offset(-60, 0));
    await t.pump(const Duration(milliseconds: 700));
    expect(g.toc, 2);
    expect(find.byKey(const Key('lop2x')), findsOneWidget);
    await cu.up();
    await t.pump();
    expect(g.toc, 1.25);
    await t.pump(const Duration(seconds: 4));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('M14 khoá màn: chặn chạm, chạm thì hiện Mở khoá', (t) async {
    const v = VideoYt(id: 'GJLlxj_dtq8', ten: 'Video gốc', giay: 100);
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pdGia(3), video: v)));
    await t.pump();
    await t.tap(find.byKey(const Key('nutKhoa')));
    await t.pump();
    expect(find.byKey(const Key('lopKhoa')), findsOneWidget);
    await t.tap(find.byKey(const Key('nutDich')), warnIfMissed: false);
    await t.pump();
    expect(goi.where((c) => c.method == 'batDauDichBai'), isEmpty, reason: 'đang khoá thì không bấm được');
    await t.tapAt(const Offset(400, 300));
    await t.pump(const Duration(milliseconds: 300));
    // 1.9.11: chạm nhanh vào nút mở thì KHÔNG mở (chống chạm nhầm)
    await t.tap(find.byKey(const Key('nutMoKhoa')));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('lopKhoa')), findsOneWidget, reason: 'chạm nhanh không được mở khoá');
    // giữ 0,6 giây → mở
    final g = await t.startGesture(t.getCenter(find.byKey(const Key('nutMoKhoa'))));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('lopKhoa')), findsOneWidget, reason: 'mới giữ nửa chừng');
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await g.up();
    await t.pump();
    expect(find.byKey(const Key('lopKhoa')), findsNothing);
    await t.pump(const Duration(seconds: 4));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('M14b đang khoá mà vuốt Quay lại → không thoát, hiện nút mở', (t) async {
    const v = VideoYt(id: 'GJLlxj_dtq8', ten: 'Video gốc', giay: 100);
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pdGia(3), video: v)));
    await t.pump();
    await t.tap(find.byKey(const Key('nutKhoa')));
    await t.pump(const Duration(milliseconds: 1200));
    final nav = t.state<NavigatorState>(find.byType(Navigator));
    await nav.maybePop();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(ManHinhPhat), findsOneWidget);
    expect(t.widget<AnimatedOpacity>(find.ancestor(of: find.byKey(const Key('nutMoKhoa')), matching: find.byType(AnimatedOpacity)).first).opacity, 1);
    await t.pump(const Duration(seconds: 4));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('M15 giữ tay vào câu → Lặp câu; hết câu thì quay lại đầu câu; tua xa thì thôi lặp', (t) async {
    const v = VideoYt(id: 'GJLlxj_dtq8', ten: 'Video gốc', giay: 100);
    final pd = pdGia(3);
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pd, video: v)));
    await t.pumpAndSettle();
    final g = KhungGoc.cuoiGoc!;
    await t.dragUntilVisible(find.text(pd.doan[1].chu).first, find.byKey(const Key('dsCauPhat')), const Offset(0, -60));
    await t.pumpAndSettle();
    await t.longPress(find.text(pd.doan[1].chu).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('cau_lap')));
    await t.pumpAndSettle();
    expect(g.daTua.last, pd.doan[1].bd);
    g.vt.add(pd.doan[1].kt + 10);
    await t.pump();
    expect(g.daTua.last, pd.doan[1].bd, reason: 'quay lại đầu câu');
    g.vt.add(pd.doan[1].kt + 5000);
    await t.pump();
    expect(find.byKey(const ValueKey('chipLap')), findsNothing);
    await t.pump(const Duration(seconds: 4));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('M15b giữ tay vào câu → Lưu vào sổ tay; lưu lần 2 không trùng', (t) async {
    const v = VideoYt(id: 'GJLlxj_dtq8', ten: 'Video gốc', giay: 100);
    final pd = pdGia(3);
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pd, video: v)));
    await t.pumpAndSettle();
    for (var k = 0; k < 2; k++) {
      await t.longPress(find.text(pd.doan[0].chu).first);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('cau_luu')));
      await t.pumpAndSettle();
    }
    final ds = await SoTay.doc();
    expect(ds.length, 1);
    expect(ds.single.ms, pd.doan[0].bd);
    await t.pump(const Duration(seconds: 4));
    await t.pumpWidget(const SizedBox());
  });

  test('M16 che từ dài nhất; L1 ẩn Shorts và lọc độ dài', () {
    expect(ManHinhPhatTest.cheTu('And scenes are made up of shots.'), 'And ______ are made up of shots.');
    expect(ManHinhPhatTest.cheTu('Hi.'), 'Hi.');
    LocVideo.anShorts = true;
    LocVideo.doDai = 3;
    final ds = LocVideo.loc(const [
      VideoYt(id: 'a', giay: 30, ngan: true),
      VideoYt(id: 'b', giay: 300),
      VideoYt(id: 'c', giay: 3600),
      VideoYt(id: 'd'),
    ]);
    expect(ds.map((v) => v.id), ['c', 'd']);
    LocVideo.doDai = 0;
  });
}


class ManHinhPhatTest {
  static String cheTu(String s) => mhp.cheTuTiengAnh(s);
}
