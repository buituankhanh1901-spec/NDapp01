// LUỒNG 2 — kiểm lệnh gửi xuống lõi Android (kênh DongCo.kenh) khi tự chuyển bài, dùng KhungPhatTuDong THẬT
// (LoiPhatThat) với kênh giả. Test viết theo KẾT QUẢ MONG ĐỢI: test đỏ = LỖI.
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/youtube.dart';

const vA = VideoYt(id: 'aaaaaaaaaaa', ten: 'Bài A', giay: 100);
const vB = VideoYt(id: 'bbbbbbbbbbb', ten: 'Bài B', giay: 100);
const vC = VideoYt(id: 'ccccccccccc', ten: 'Bài C', giay: 100);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final p = PhienPhat.ban;
  final goi = <MethodCall>[];
  String dangMo = '';
  var nenLoi = false; // (luồng 1 sửa giả lập 19/12: lõi thật báo đúng trạng thái nền)
  final het = <String>{};
  Map<String, Completer<Map>>? choMo; // null = trả lời ngay
  final macDinhNen = PhienPhat.dangChayNen;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    goi.clear();
    het.clear();
    dangMo = '';
    nenLoi = false;
    choMo = null;
    p.datLai();
    PhienPhat.dangChayNen = macDinhNen;
    taoKhungMacDinh = taoKhungTuDong;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c);
      switch (c.method) {
        case 'pgMo':
          final id = (c.arguments as Map)['id'] as String;
          dangMo = id;
          final cm = choMo;
          if (cm != null) {
            cm[id] = Completer<Map>();
            return cm[id]!.future;
          }
          return {'ok': true, 'tex': 7};
        case 'pgNen':
          nenLoi = (c.arguments as Map)['co'] == true;
          return null;
        case 'pgDong':
          dangMo = '';
          return null;
        case 'pgTrangThai':
          return {'id': dangMo, 'ms': 1000, 'chay': dangMo.isNotEmpty, 'het': het.contains(dangMo), 'loi': '', 'nen': nenLoi};
      }
      return null;
    });
  });

  tearDown(() => p.dong());

  String tom(MethodCall c) => '${c.method}${c.arguments is Map ? (c.arguments as Map).values.toList() : ''}';

  testWidgets('N1 (A10, X1) Phát nền đang BẬT + tự chuyển sang bài kế → bài kế vẫn Phát nền', (t) async {
    final k = p.moKhung(vA, 0, taoKhungTuDong) as KhungPhatTuDong;
    p.themHangCho(vB);
    await t.pump(const Duration(milliseconds: 150));
    expect(await k.datNen(true), true);
    expect(goi.where((c) => c.method == 'pgNen').single.arguments['co'], true);
    goi.clear();
    het.add(vA.id);
    await t.pump(const Duration(milliseconds: 250));
    expect(p.id, vB.id);
    final ds = goi.map(tom).where((s) => !s.startsWith('pgTrangThai')).toList();
    // ghi lại để báo cáo
    // ignore: avoid_print
    print('N1 lệnh xuống lõi khi chuyển bài: $ds');
    final iMoB = goi.indexWhere((c) => c.method == 'pgMo' && c.arguments['id'] == vB.id);
    expect(iMoB, greaterThanOrEqualTo(0));
    expect(goi.indexWhere((c) => c.method == 'pgDong') < iMoB, true, reason: 'pgDong (TrinhPhatGoc.dong: tắt Phát nền + stopService) được gửi trước pgMo bài kế');
    expect(goi.skip(iMoB).any((c) => c.method == 'pgNen' && c.arguments['co'] == true), true,
        reason: 'sau pgDong lõi đã đặt nen=false; không ai gửi lại pgNen → bài kế mất Phát nền');
    expect(p.them!.nen, true, reason: 'nút Phát nền trên màn phát hiện TẮT ở bài kế');    p.dong(); // (luồng 1: dọn hẹn giờ của trình phát)
    await t.pump();
  });

  testWidgets('N2 (X13) A nhớ riêng 1.5x, chung 1x → sang B: lõi phải được đặt lại 1x', (t) async {
    p.moKhung(vA, 0, taoKhungTuDong);
    await t.pump(const Duration(milliseconds: 150));
    await p.datNhoToc(true);
    await p.datTocDo(1.5);
    expect(goi.where((c) => c.method == 'pgTocDo').last.arguments['tocDo'], 1.5);
    goi.clear();
    p.moKhung(vB, 0, taoKhungTuDong);
    await t.pump(const Duration(milliseconds: 150));
    expect(p.tocDo, 1);
    final toc = goi.where((c) => c.method == 'pgTocDo').map((c) => c.arguments['tocDo']).toList();
    expect(toc, contains(1.0),
        reason: 'ExoPlayer là MỘT trình phát dùng chung (TrinhPhatGoc.player), stop()/clearMediaItems không trả tốc độ về 1 → B vẫn chạy 1.5x trong khi giao diện ghi 1x. Lệnh tốc độ đã gửi: $toc');
    p.dong(); // (luồng 1: dọn hẹn giờ của trình phát)
    await t.pump();
  });

  testWidgets('N3 (A11) chạy nền + màn phát mở + hàng chờ: hết bài → lõi nhận pgMo bài kế trong ~0,2 giây', (t) async {
    p.moKhung(vA, 0, taoKhungTuDong);
    p.vaoMan();
    p.moTiepTrenMan = (_) => fail('không được đổi màn lúc nền');
    p.themHangCho(vB);
    p.themHangCho(vC);
    PhienPhat.dangChayNen = () => true;
    await t.pump(const Duration(milliseconds: 150));
    het.add(vA.id);
    await t.pump(const Duration(milliseconds: 250));
    expect(goi.any((c) => c.method == 'pgMo' && c.arguments['id'] == vB.id), true);
    het.add(vB.id);
    await t.pump(const Duration(milliseconds: 250));
    expect(goi.any((c) => c.method == 'pgMo' && c.arguments['id'] == vC.id), true);
    p.moTiepTrenMan = null;
    p.dong();
    await t.pump();
  });

  testWidgets('N4 (X6, G3) mở A, luồng A chưa về thì mở B; trả lời của A về SAU → không được tắt B', (t) async {
    choMo = {};
    p.moKhung(vA, 0, taoKhungTuDong);
    await t.pump();
    p.moKhung(vB, 0, taoKhungTuDong); // A.dong() → pgDong; B → pgMo
    await t.pump();
    final iMoB = goi.lastIndexWhere((c) => c.method == 'pgMo' && c.arguments['id'] == vB.id);
    choMo![vA.id]!.complete({'ok': true, 'tex': 7}); // lõi đã kịp trả lời A (trả lời nằm trong hàng đợi)
    await t.pump();
    choMo![vB.id]!.complete({'ok': true, 'tex': 7});
    await t.pump(const Duration(milliseconds: 150));
    final dongSau = goi.skip(iMoB + 1).where((c) => c.method == 'pgDong').length;
    expect(dongSau, 0, reason: 'khung A đã đóng nhận trả lời muộn → gọi loi_.dong() = pgDong sau pgMo của B → lõi dừng B');
    p.dong(); // (luồng 1: dọn hẹn giờ của trình phát)
    await t.pump();
  });

  testWidgets('N5 (A5) hẹn giờ N phút với trình phát thật → gửi pgChay false', (t) async {
    p.moKhung(vA, 0, taoKhungTuDong);
    await t.pump(const Duration(milliseconds: 150));
    p.datHenGio(1);
    await t.pump(const Duration(seconds: 61));
    expect(goi.any((c) => c.method == 'pgChay' && c.arguments['co'] == false), true);
    p.dong();
    await t.pump();
  });
}
