// LUỒNG 2 — dựng màn thật (ManHinhPhat, ManHinhDsPhat, ThanhPhatNho, ManHinhLive) để kiểm A6, A11, A12, X2, X15, A3 (màn kết thúc).
// Test viết theo KẾT QUẢ MONG ĐỢI: test đỏ = LỖI.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/man_hinh_kenh.dart' show ManHinhDsPhat;
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/man_hinh_youtube.dart' show moVideoYt;
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/thanh_phat_nho.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'luong2_phat_test.dart' show KhungL2, vA, vB, vC, vD;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final p = PhienPhat.ban;
  final goi = <MethodCall>[];
  Map<String, List<VideoYt>> lq = {};
  Map<String, Map> dsPhat = {};
  late BuildContext ctxNha;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    goi.clear();
    lq = {};
    dsPhat = {};
    KhungL2.tatCa.clear();
    p.datLai();
    p.daQua.clear();
    taoKhungMacDinh = KhungL2.tao;
    DongCo.dangThuNho.value = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c);
      final a = c.arguments is Map ? c.arguments as Map : const {};
      switch (c.method) {
        case 'ytThongTin':
          final id = a['id'] as String;
          return {'id': id, 'ten': 'Tên $id', 'lienQuan': [for (final v in lq[id] ?? const <VideoYt>[]) v.map()]};
        case 'ytDanhSach':
          return dsPhat['${a['trang']}'];
        case 'pgMo':
          return {'ok': true, 'live': true, 'tex': 3, 'hls': 'http://x/y.m3u8'};
      }
      return null;
    });
  });

  Future<void> dung(WidgetTester t) async {
    await t.pumpWidget(MaterialApp(
      navigatorKey: khoaDieuHuong,
      builder: (_, c) => Stack(children: [c!, const ThanhPhatNho()]),
      home: Scaffold(body: Builder(builder: (c) {
        ctxNha = c;
        return const Text('trang chủ');
      })),
    ));
  }

  Future<void> cho(WidgetTester t, [int lan = 10]) async {
    for (var i = 0; i < lan; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> don(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    p.dong();
    await t.pump(const Duration(seconds: 1));
  }

  void vongDoi(WidgetTester t, List<AppLifecycleState> ds) {
    for (final s in ds) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
  }

  const raNen = [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused];
  const vaoLai = [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed];

  testWidgets('M-A11 màn phát thật + tắt màn hình: hàng chờ nối 2 bài lúc nền; mở app → màn hiện bài C, không tạo trình phát mới, giữ vị trí', (t) async {
    await dung(t);
    p.themHangCho(vB);
    p.themHangCho(vC);
    moVideoYt(ctxNha, vA);
    await cho(t);
    expect(find.byType(ManHinhPhat), findsOneWidget);
    vongDoi(t, raNen);
    KhungL2.cuoi.het();
    await t.pump();
    expect(p.id, vB.id, reason: 'bài B phát ngay lúc nền');
    KhungL2.cuoi.het();
    await t.pump();
    expect(p.id, vC.id);
    KhungL2.cuoi.vt.add(30000);
    await t.pump();
    final soKhung = KhungL2.tatCa.length;
    vongDoi(t, vaoLai);
    await cho(t, 10);
    final man = t.widgetList<ManHinhPhat>(find.byType(ManHinhPhat)).toList();
    expect(man.length, 1);
    expect(man.single.video?.id, vC.id);
    expect(KhungL2.tatCa.length, soKhung, reason: 'dùng lại trình phát đang chạy');
    expect(p.ms, 30000);
    expect(KhungL2.cuoi.daDong, false);
    expect(find.byKey(const Key('thanhPhatNho')), findsNothing);
    await don(t);
  });

  testWidgets('M-X1 màn phát thật + nền + tự phát tiếp (liên quan từ ytThongTin): sau 5 giây phát bài liên quan; mở app → màn sang bài đó', (t) async {
    lq = {vA.id: const [vC], vC.id: const [vD]};
    await dung(t);
    moVideoYt(ctxNha, vA);
    await cho(t);
    expect(p.lienQuan.map((v) => v.id), contains(vC.id));
    vongDoi(t, raNen);
    KhungL2.cuoi.het();
    await t.pump();
    await t.pump(const Duration(seconds: 5, milliseconds: 100));
    expect(p.id, vC.id);
    await t.pump();
    KhungL2.cuoi.het();
    await t.pump();
    await t.pump(const Duration(seconds: 5, milliseconds: 100));
    expect(p.id, vD.id, reason: 'bài thứ 3 cũng tự phát khi nền');
    vongDoi(t, vaoLai);
    await cho(t, 10);
    expect(t.widgetList<ManHinhPhat>(find.byType(ManHinhPhat)).single.video?.id, vD.id);
    await don(t);
  });

  testWidgets('M-X2b nền 25 giây sau khi chuyển bài: Lịch sử xem phải có bài ĐANG phát trên đầu', (t) async {
    await dung(t);
    p.themHangCho(vB);
    moVideoYt(ctxNha, vA);
    await cho(t);
    vongDoi(t, raNen);
    KhungL2.cuoi.het();
    await t.pump();
    expect(p.id, vB.id);
    await t.pump(const Duration(seconds: 25));
    final ls = await LichSu.doc();
    expect(ls.first.v.id, isNot(vA.id),
        reason: 'màn phát cũ (A) còn mở lúc nền, cứ 10 giây ghi A lên đầu Lịch sử (man_hinh_phat.dart:262, 408) trong khi đang nghe B');
    vongDoi(t, vaoLai);
    await don(t);
  });

  testWidgets('M-A3 màn kết thúc trong khung video (đang ở trước): hiện tên bài kế; Huỷ → ẩn, không phát', (t) async {
    lq = {vA.id: const [vC]};
    await dung(t);
    moVideoYt(ctxNha, vA);
    await cho(t);
    KhungL2.cuoi.het();
    await cho(t, 3);
    expect(find.byKey(const Key('manKetThuc')), findsOneWidget);
    await t.tap(find.byKey(const Key('huyTiepTheo')));
    await cho(t, 3);
    expect(find.byKey(const Key('manKetThuc')), findsNothing);
    await t.pump(const Duration(seconds: 6));
    expect(p.id, vA.id);
    await don(t);
  });

  testWidgets('M-A3b đang ở trước: hết 5 giây → màn phát thay bằng bài kế (1 màn, 1 trình phát sống)', (t) async {
    lq = {vA.id: const [vC]};
    await dung(t);
    moVideoYt(ctxNha, vA);
    await cho(t);
    KhungL2.cuoi.het();
    await t.pump();
    await t.pump(const Duration(seconds: 5, milliseconds: 100));
    await cho(t, 10);
    final man = t.widgetList<ManHinhPhat>(find.byType(ManHinhPhat)).toList();
    expect(man.length, 1);
    expect(man.single.video?.id, vC.id);
    expect(KhungL2.tatCa.where((k) => !k.daDong).length, 1);
    expect(p.daQua.map((v) => v.id), [vA.id], reason: 'Video trước = A');
    await don(t);
  });

  testWidgets('M-A12 thu nhỏ → thanh nhỏ; hết bài khi đang thu nhỏ → thanh nhỏ sang bài B; chạm thanh → mở lại đúng B, đúng vị trí', (t) async {
    await dung(t);
    p.themHangCho(vB);
    moVideoYt(ctxNha, vA);
    await cho(t);
    khoaDieuHuong.currentState!.pop();
    await cho(t, 20);
    expect(find.byKey(const Key('thanhPhatNho')), findsOneWidget);
    KhungL2.cuoi.het();
    await cho(t, 3);
    expect(find.byKey(ValueKey('mini_${vB.id}')), findsOneWidget);
    KhungL2.cuoi.vt.add(42000);
    await cho(t, 2);
    final soKhung = KhungL2.tatCa.length;
    await t.tap(find.byKey(ValueKey('mini_${vB.id}')));
    await cho(t, 10);
    expect(t.widgetList<ManHinhPhat>(find.byType(ManHinhPhat)).single.video?.id, vB.id);
    expect(KhungL2.tatCa.length, soKhung);
    expect(p.ms, 42000);
    await don(t);
  });


  testWidgets('M-X6d đang mở bảng bánh răng trên màn phát thì hết bài + đếm xong → không chồng 2 màn phát', (t) async {
    lq = {vA.id: const [vC]};
    await dung(t);
    moVideoYt(ctxNha, vA);
    await cho(t);
    await t.tap(find.byKey(const Key('nutCaiDat')).first);
    await cho(t, 10);
    KhungL2.cuoi.het();
    await t.pump();
    await t.pump(const Duration(seconds: 5, milliseconds: 100));
    await cho(t, 15);
    final soMan = find.byType(ManHinhPhat, skipOffstage: false).evaluate().length;
    expect(p.id, vC.id);
    expect(soMan, 1, reason: 'route phát không còn "isCurrent" (bảng đang mở) → moVideoYt dùng push thay vì pushReplacement (man_hinh_youtube.dart:65-73)');
    await don(t);
  });

  Map trang(List<VideoYt> ds, String? tiep) => {'muc': [for (final v in ds) v.map()], 'tiep': tiep};

  testWidgets('M-A6 danh sách phát: chạm video thứ 2 → phát nó, hàng chờ = các video SAU nó đúng thứ tự', (t) async {
    dsPhat = {'null': trang(const [vA, vB, vC, vD], null)};
    await dung(t);
    khoaDieuHuong.currentState!.push(MaterialPageRoute(builder: (_) => const ManHinhDsPhat(d: DsPhatYt(url: 'u', ten: 'Album'))));
    await cho(t, 5);
    await t.scrollUntilVisible(find.byKey(Key('dong_${vB.id}')), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.byKey(Key('dong_${vB.id}')));
    await cho(t, 10);
    expect(p.id, vB.id);
    expect(p.hangCho.map((v) => v.id), [vC.id, vD.id]);
    await don(t);
  });

  testWidgets('M-A6b Phát tất cả: đúng thứ tự; Trộn bài: đủ bài, không trùng', (t) async {
    dsPhat = {'null': trang(const [vA, vB, vC, vD], null)};
    await dung(t);
    khoaDieuHuong.currentState!.push(MaterialPageRoute(builder: (_) => const ManHinhDsPhat(d: DsPhatYt(url: 'u', ten: 'Album'))));
    await cho(t, 5);
    await t.tap(find.byKey(const Key('phatTatCa')));
    await cho(t, 10);
    expect(p.id, vA.id);
    expect(p.hangCho.map((v) => v.id), [vB.id, vC.id, vD.id]);
    khoaDieuHuong.currentState!.pop();
    await cho(t, 5);
    await t.tap(find.byKey(const Key('tronBai')));
    await cho(t, 10);
    final tatCa = {p.id, ...p.hangCho.map((v) => v.id)};
    expect(tatCa, {vA.id, vB.id, vC.id, vD.id});
    expect(p.hangCho.length, 3);
    await don(t);
  });

  testWidgets('M-A6c danh sách phát dài 2 trang: Phát tất cả khi mới tải trang 1 → bài trang 2 phải vào hàng chờ', (t) async {
    dsPhat = {'null': trang(const [vA, vB], 'tok2'), 'tok2': trang(const [vC, vD], null)};
    await dung(t);
    khoaDieuHuong.currentState!.push(MaterialPageRoute(builder: (_) => const ManHinhDsPhat(d: DsPhatYt(url: 'u', ten: 'Album dài'))));
    await cho(t, 5);
    await t.tap(find.byKey(const Key('phatTatCa')));
    await cho(t, 10);
    expect(p.hangCho.map((v) => v.id), [vB.id, vC.id, vD.id],
        reason: 'chỉ xếp hàng phần đã tải (man_hinh_kenh.dart:690-701) → hết trang 1 là dừng / nhảy video liên quan');
    await don(t);
  });

  testWidgets('M-X15 thanh phát nhỏ đang phát + mở một video trực tiếp (Live) → thanh nhỏ của video cũ phải tắt', (t) async {
    await dung(t);
    moVideoYt(ctxNha, vA);
    await cho(t);
    khoaDieuHuong.currentState!.pop();
    await cho(t, 20);
    expect(find.byKey(const Key('thanhPhatNho')), findsOneWidget);
    moVideoYt(ctxNha, const VideoYt(id: 'llllllllll1', ten: 'Live', live: true));
    await cho(t, 10);
    final conMini = find.byKey(const Key('thanhPhatNho')).evaluate().isNotEmpty;
    final conKhung = p.khung != null;
    // dọn trước khi khẳng định
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    p.dong();
    expect((conMini, conKhung), (false, false),
        reason: 'ManHinhLive dùng chung trình phát lõi (pgMo) nhưng không đóng PhienPhat → thanh nhỏ vẫn ghi "Bài A" và điều khiển luồng live; thoát Live gửi pgDong → thanh nhỏ còn mà lõi đã dừng');
  });
}
