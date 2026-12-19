// LUỒNG 1 (19/12/2026) — kịch bản A (phát và chuyển bài) + X (xung đột). Mã khớp /home/claude/kiemtra199/KICH-BAN-KIEM-TRA.md.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/man_hinh_youtube.dart';
import 'package:dich_song_ngu/thanh_phat_nho.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'phien_phat_test.dart' show KhungGoc;
import 'trinh_phat_test.dart' show pdGia;

const vA = VideoYt(id: 'aaaaaaaaaaa', ten: 'Bài A', kenh: 'K', giay: 100);
const vB = VideoYt(id: 'bbbbbbbbbbb', ten: 'Bài B', kenh: 'K', giay: 100);
const vC = VideoYt(id: 'ccccccccccc', ten: 'Bài C', kenh: 'K', giay: 100);
const vD = VideoYt(id: 'ddddddddddd', ten: 'Bài D', kenh: 'K', giay: 100);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final goi = <MethodCall>[];
  var nen = false;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    goi.clear();
    nen = false;
    PhienPhat.dangChayNen = () => nen;
    PhienPhat.ban.datLai();
    taoKhungMacDinh = KhungGoc.taoGoc;
    DongCo.dangThuNho.value = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c);
      return null;
    });
  });

  Future<void> het(WidgetTester t) async {
    final g = KhungGoc.cuoiGoc!;
    g.het = true;
    g.vt.add(100000);
    await t.pump();
  }

  // ---------- A11 / X1 / X2: chạy nền (lỗi người dùng báo) ----------
  testWidgets('A11 X2 màn phát mở + chạy nền: hết bài → bài kế trong hàng chờ phát NGAY ở trình phát; nối 3 bài; mở app → màn sang đúng bài, không phát lại từ đầu', (t) async {
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pdGia(3), video: vA)));
    await t.pump();
    final p = PhienPhat.ban;
    for (final v in [vB, vC, vD]) {
      p.themHangCho(v);
    }
    nen = true;
    for (final st in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      t.binding.handleAppLifecycleStateChanged(st);
    }
    expect(t.binding.framesEnabled, false, reason: 'lúc nền máy không vẽ khung hình — vì vậy không được dựa vào đổi màn');
    await het(t);
    expect(p.id, vB.id, reason: 'nền: phải đổi bài ngay, không chờ đổi màn');
    await het(t);
    await het(t);
    expect(p.id, vD.id);
    expect(p.hangCho, isEmpty);
    final gD = KhungGoc.cuoiGoc!;
    gD.het = false;
    gD.vt.add(42000);
    await t.pump();
    nen = false;
    for (final st in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      t.binding.handleAppLifecycleStateChanged(st);
    }
    await t.pumpAndSettle();
    expect(find.text('Bài D'), findsWidgets, reason: 'mở app lại: màn phát hiện bài đang phát');
    expect(identical(KhungGoc.cuoiGoc, gD), true, reason: 'dùng lại trình phát đang chạy, không mở lại');
    expect(p.ms, 42000, reason: 'giữ vị trí');
    await t.pumpWidget(const SizedBox());
    p.dong();
  });

  testWidgets('A11 X1 chạy nền + tự phát tiếp (hàng chờ trống): đếm 5 giây rồi phát bài liên quan ngay ở trình phát', (t) async {
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pdGia(3), video: vA)));
    await t.pump();
    final p = PhienPhat.ban;
    p.lienQuan = const [vA, vC];
    nen = true;
    for (final st in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      t.binding.handleAppLifecycleStateChanged(st);
    }
    await het(t);
    await t.pump(const Duration(seconds: 5));
    await t.pump();
    expect(p.id, vC.id);
    nen = false;
    for (final st in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      t.binding.handleAppLifecycleStateChanged(st);
    }
    await t.pumpAndSettle();
    expect(find.text('Bài C'), findsWidgets);
    await t.pumpWidget(const SizedBox());
    p.dong();
  });

  testWidgets('A3 không nền: hết bài → đổi màn như cũ (đường chạy màn hình không bị ảnh hưởng)', (t) async {
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pdGia(3), video: vA)));
    await t.pump();
    final p = PhienPhat.ban;
    p.themHangCho(vB);
    await het(t);
    await t.pumpAndSettle();
    expect(p.id, vB.id);
    expect(find.text('Bài B'), findsWidgets);
    await t.pumpWidget(const SizedBox());
    p.dong();
  });

  // ---------- A12: thu nhỏ ----------
  testWidgets('A12 đang thu nhỏ (không có màn phát): hết bài → vẫn chuyển bài', (t) async {
    final p = PhienPhat.ban;
    p.moKhung(vA, 0, KhungGoc.taoGoc);
    p.themHangCho(vB);
    await het(t);
    expect(p.id, vB.id);
    p.dong();
  });

  // ---------- X3 X4 X5 X7 ----------
  testWidgets('X3 lặp lại + hàng chờ: lặp thắng, không sang bài', (t) async {
    final p = PhienPhat.ban;
    final g = p.moKhung(vA, 0, KhungGoc.taoGoc) as KhungGoc;
    p.themHangCho(vB);
    p.lapLai = true;
    await het(t);
    expect(p.id, vA.id);
    expect(g.daTua.last, 0);
    expect(p.hangCho.length, 1);
    p.dong();
  });

  testWidgets('X4 hẹn "hết video" + hàng chờ + tự phát tiếp: dừng thắng', (t) async {
    final p = PhienPhat.ban;
    p.moKhung(vA, 0, KhungGoc.taoGoc);
    p.themHangCho(vB);
    p.lienQuan = const [vC];
    p.datHenGio(-1);
    await het(t);
    await t.pump(const Duration(seconds: 6));
    expect(p.id, vA.id);
    p.dong();
  });

  testWidgets('X5 hẹn giờ tới đúng lúc đang đếm 5 giây phát tiếp → không tự phát bài khác sau khi đã dừng', (t) async {
    final p = PhienPhat.ban;
    p.moKhung(vA, 0, KhungGoc.taoGoc);
    p.lienQuan = const [vC];
    p.datHenGio(1);
    await t.pump(const Duration(seconds: 58));
    await het(t);
    await t.pump(const Duration(seconds: 3)); // hẹn giờ tới giữa lúc đếm
    await t.pump(const Duration(seconds: 3));
    expect(p.id, vA.id, reason: 'đã hẹn tắt thì không phát tiếp bài mới');
    p.dong();
  });

  testWidgets('X7 tắt tự phát tiếp nhưng hàng chờ còn bài → hàng chờ vẫn phát (hàng chờ là người dùng tự chọn)', (t) async {
    final p = PhienPhat.ban;
    p.moKhung(vA, 0, KhungGoc.taoGoc);
    await p.datTuPhatTiep(false);
    p.themHangCho(vB);
    await het(t);
    expect(p.id, vB.id);
    p.dong();
  });

  // ---------- X6: đang đếm 5 giây thì làm việc khác ----------
  testWidgets('X6 đang đếm 5 giây thì mở video khác → không phát bài đếm dở đè lên', (t) async {
    final p = PhienPhat.ban;
    p.moKhung(vA, 0, KhungGoc.taoGoc);
    p.lienQuan = const [vC];
    await het(t);
    expect(p.sapTiep?.id, vC.id);
    p.moKhung(vB, 0, KhungGoc.taoGoc);
    await t.pump(const Duration(seconds: 6));
    expect(p.id, vB.id);
    p.dong();
  });

  testWidgets('X6b đang đếm 5 giây thì bấm Phát ngay → chỉ phát một lần', (t) async {
    final p = PhienPhat.ban;
    p.moKhung(vA, 0, KhungGoc.taoGoc);
    p.lienQuan = const [vC];
    await het(t);
    p.phatTiepNgay();
    final g = KhungGoc.cuoiGoc;
    await t.pump(const Duration(seconds: 6));
    expect(p.id, vC.id);
    expect(identical(KhungGoc.cuoiGoc, g), true, reason: 'hẹn 5 giây đã huỷ, không mở lại lần hai');
    p.dong();
  });

  // ---------- X9 X10 X13 ----------
  testWidgets('X9 lồng tiếng bật + tự chuyển bài lúc nền → bật lồng tiếng cho bài mới', (t) async {
    final p = PhienPhat.ban;
    p.moKhung(vA, 0, KhungGoc.taoGoc);
    await p.datLongTieng(true);
    p.themHangCho(vB);
    nen = true;
    goi.clear();
    await het(t);
    await t.pump();
    expect(goi.where((c) => c.method == 'ltBat').map((c) => (c.arguments as Map)['id']), contains(vB.id));
    await p.datLongTieng(false);
    p.dong();
  });

  test('X13 tốc độ riêng A, chung khác → B dùng chung, quay lại A dùng riêng', () async {
    final p = PhienPhat.ban;
    p.moKhung(vA, 0, KhungGoc.taoGoc);
    await p.datTocDo(1.5);
    p.moKhung(vB, 0, KhungGoc.taoGoc);
    final tocB = p.tocDo;
    p.moKhung(vA, 0, KhungGoc.taoGoc);
    expect(p.tocDo, 1.5);
    expect(tocB == 1 || tocB == 1.5, true);
    p.dong();
  });

  // ---------- A6 / DS1 / X8 ----------
  testWidgets('A6 chạm bài 2 của album → phát bài 2, hàng chờ là bài 3, 4 đúng thứ tự; X8 mở video ngoài album → bỏ phần album còn lại', (t) async {
    late BuildContext c;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (x) {
      c = x;
      return const SizedBox();
    })));
    final p = PhienPhat.ban;
    phatDanhSachYt(c, const [vA, vB, vC, vD], 1);
    await t.pumpAndSettle();
    expect(p.id, vB.id);
    expect(p.hangCho.map((v) => v.id), [vC.id, vD.id]);
    expect(p.hangChoTuDs, true);
    // hết bài → bài kế lấy từ hàng chờ, album vẫn giữ
    await het(t);
    await t.pumpAndSettle();
    expect(p.id, vC.id);
    expect(p.hangCho.map((v) => v.id), [vD.id]);
    // mở video ngoài album
    const vX = VideoYt(id: 'xxxxxxxxxxx', ten: 'Ngoài', kenh: 'K', giay: 100);
    moVideoYt(c, vX);
    await t.pumpAndSettle();
    expect(p.hangCho, isEmpty, reason: 'mở video ngoài danh sách → bỏ phần album còn lại');
    await t.pumpWidget(const SizedBox());
    p.dong();
  });

  testWidgets('X8b hàng chờ tự thêm bằng menu "Phát tiếp theo" (không phải album) → mở video khác KHÔNG bỏ hàng chờ; Video trước không bỏ album', (t) async {
    late BuildContext c;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (x) {
      c = x;
      return const SizedBox();
    })));
    final p = PhienPhat.ban;
    p.moKhung(vA, 0, KhungGoc.taoGoc);
    p.themHangCho(vC);
    moVideoYt(c, vB);
    await t.pumpAndSettle();
    expect(p.hangCho.map((v) => v.id), [vC.id]);
    phatDanhSachYt(c, const [vA, vB, vC, vD], 0);
    await t.pumpAndSettle();
    moVideoYt(c, vX2, lui: true);
    await t.pumpAndSettle();
    expect(p.hangCho.map((v) => v.id), [vB.id, vC.id, vD.id], reason: 'bấm Video trước giữ album');
    await t.pumpWidget(const SizedBox());
    p.dong();
  });

  // HD1 (hộp đen 19/12): bài B bị YouTube chặn nên chưa có phụ đề, phụ đề của bài A còn sót → chạm thanh nhỏ (hiện B) lại mở A
  testWidgets('HD1 thanh nhỏ hiện bài B (chưa có phụ đề) → chạm vào mở đúng bài B, không mở bài trước', (t) async {
    final p = PhienPhat.ban;
    p.moKhung(vA, 0, KhungGoc.taoGoc);
    p.pd = PhuDeVideo(id: vA.id, ten: vA.ten);
    p.moKhung(vB, 0, KhungGoc.taoGoc); // B mở nhưng lấy phụ đề lỗi
    expect(p.pd, isNull, reason: 'phụ đề bài A không được sót cho bài B');
    await t.pumpWidget(MaterialApp(
      navigatorKey: khoaDieuHuong,
      builder: (_, c) => Stack(children: [c!, const ThanhPhatNho()]),
      home: const Scaffold(body: SizedBox()),
    ));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Bài B'), findsWidgets);
    await t.tap(find.byKey(const Key('thanhPhatNho')));
    await t.pumpAndSettle();
    expect(p.id, vB.id);
    final man = t.widget<ManHinhPhat>(find.byType(ManHinhPhat));
    expect(man.video?.id ?? man.pd.id, vB.id);
    expect(man.pd.id, vB.id);
    await t.pumpWidget(const SizedBox());
    p.dong();
  });
}

const vX2 = VideoYt(id: 'yyyyyyyyyyy', ten: 'Trước', kenh: 'K', giay: 100);
