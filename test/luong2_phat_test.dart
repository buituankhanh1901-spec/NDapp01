// LUỒNG 2 — kiểm thử độc lập phần A (phát, chuyển bài) và X (xung đột) của kịch bản 1.9.9.
// Mỗi test mang mã kịch bản. Test viết theo KẾT QUẢ MONG ĐỢI: test đỏ = LỖI.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/dich_bai.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/khung_phat_youtube.dart' show BaoHet;
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/trinh_phat.dart';
import 'package:dich_song_ngu/youtube.dart';

/// Khung giả giống trình phát không quảng cáo thật: có "hết video" dạng sự kiện (BaoHet) như KhungPhatTuDong.
class KhungL2 implements KhungPhat, KhungPhatThem, BaoHet {
  static final List<KhungL2> tatCa = [];
  static KhungL2 get cuoi => tatCa.last;
  final String id;
  final int batDau;
  final vt = StreamController<int>.broadcast();
  final kt = StreamController<void>.broadcast();
  final l = StreamController<String>.broadcast();
  final List<int> daTua = [];
  bool daDong = false, chayCo = true, nenCo = false;
  double toc = 1;
  KhungL2(this.id, this.batDau) {
    tatCa.add(this);
  }
  static KhungPhat tao(String id, int bd) => KhungL2(id, bd);
  void het() => kt.add(null);
  @override
  Widget khung() => const AspectRatio(aspectRatio: 16 / 9, child: ColoredBox(color: Colors.black));
  @override
  Stream<int> get viTriMs => vt.stream;
  @override
  Stream<String> get loi => l.stream;
  @override
  Stream<void> get ketThuc => kt.stream;
  @override
  void tuaToi(int ms) => daTua.add(ms);
  @override
  void datAmLuong(int p) {}
  @override
  void dong() => daDong = true;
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
  bool get daHet => false;
  @override
  void tocDo(double t) => toc = t;
}

const vA = VideoYt(id: 'aaaaaaaaaaa', ten: 'Bài A', kenh: 'K', giay: 100);
const vB = VideoYt(id: 'bbbbbbbbbbb', ten: 'Bài B', kenh: 'K', giay: 100);
const vC = VideoYt(id: 'ccccccccccc', ten: 'Bài C', kenh: 'K', giay: 100);
const vD = VideoYt(id: 'ddddddddddd', ten: 'Bài D', kenh: 'K', giay: 100);
const vA2 = VideoYt(id: 'a2a2a2a2a2a', ten: 'bài  a', kenh: 'K2', giay: 100); // trùng tên A (bản đăng lại)

Map<String, List<VideoYt>> lienQuanGia = {};
final goi = <MethodCall>[];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final p = PhienPhat.ban;
  final macDinhNen = PhienPhat.dangChayNen;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    goi.clear();
    lienQuanGia = {};
    KhungL2.tatCa.clear();
    p.datLai();
    p.daQua.clear();
    p.longTieng = false;
    PhienPhat.dangChayNen = macDinhNen;
    taoKhungMacDinh = KhungL2.tao;
    DongCo.dangThuNho.value = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c);
      if (c.method == 'ytThongTin') {
        final id = (c.arguments as Map)['id'] as String;
        return {
          'id': id,
          'ten': 'Tên $id',
          'lienQuan': [for (final v in lienQuanGia[id] ?? const <VideoYt>[]) v.map()],
        };
      }
      return null;
    });
  });

  // ================= A1 =================
  test('A1 mở lại đúng video → dùng lại khung, giữ vị trí; video khác → đóng khung cũ', () {
    final k1 = p.moKhung(vA, 0, KhungL2.tao) as KhungL2;
    p.ms = 42000;
    final k1b = p.moKhung(vA, 0, KhungL2.tao);
    expect(identical(k1, k1b), true);
    expect(p.ms, 42000);
    p.moKhung(vB, 0, KhungL2.tao);
    expect(k1.daDong, true);
    expect(p.id, vB.id);
    expect(KhungL2.tatCa.length, 2);
  });

  // ================= A2 =================
  testWidgets('A2 hàng chờ B,C: hết A → B (bỏ khỏi hàng chờ) → hết B → C, đúng thứ tự', (t) async {
    p.moKhung(vA, 0, KhungL2.tao);
    p.themHangCho(vB);
    p.themHangCho(vC);
    KhungL2.cuoi.het();
    await t.pump();
    expect(p.id, vB.id);
    expect(p.hangCho.map((v) => v.id), [vC.id]);
    KhungL2.cuoi.het();
    await t.pump();
    expect(p.id, vC.id);
    expect(p.hangCho, isEmpty);
    // biên: hết C, hàng chờ trống, không có video liên quan → đứng yên, không văng
    KhungL2.cuoi.het();
    await t.pump(const Duration(seconds: 6));
    expect(p.id, vC.id);
  });

  test('A8 Phát tiếp theo: thêm lại video đã có → không trùng, đưa xuống cuối', () {
    p.moKhung(vA, 0, KhungL2.tao);
    p.themHangCho(vB);
    p.themHangCho(vC);
    p.themHangCho(vB);
    expect(p.hangCho.map((v) => v.id), [vC.id, vB.id]);
  });

  test('A2b hết video bắn hai lần liên tiếp (lõi báo trùng) → chỉ sang 1 bài', () async {
    p.moKhung(vA, 0, KhungL2.tao);
    p.themHangCho(vB);
    p.themHangCho(vC);
    final k = KhungL2.cuoi;
    k.het();
    k.het();
    await Future.delayed(Duration.zero);
    expect(p.id, vB.id);
    expect(p.hangCho.length, 1);
  });

  // ================= A3 =================
  testWidgets('A3 tự phát tiếp: bỏ chính nó, bỏ trùng tên, ưu tiên chưa xem; đếm đủ 5 giây', (t) async {
    await LichSu.ghi(vD, 1000); // D đã xem
    p.moKhung(vA, 0, KhungL2.tao);
    p.lienQuan = const [vA, vA2, vD, vC];
    KhungL2.cuoi.het();
    await t.pump();
    await t.pump();
    expect(p.sapTiep?.id, vC.id);
    await t.pump(const Duration(milliseconds: 4900));
    expect(p.id, vA.id, reason: 'chưa đủ 5 giây');
    await t.pump(const Duration(milliseconds: 200));
    expect(p.id, vC.id);
    expect(p.sapTiep, isNull);
  });

  testWidgets('A3b tất cả đã xem → lấy video hợp lệ đầu tiên', (t) async {
    await LichSu.ghi(vC, 1000);
    await LichSu.ghi(vD, 1000);
    p.moKhung(vA, 0, KhungL2.tao);
    p.lienQuan = const [vA, vD, vC];
    KhungL2.cuoi.het();
    await t.pump();
    await t.pump(const Duration(seconds: 6));
    expect(p.id, vD.id);
  });

  testWidgets('A3c Huỷ → không phát; Phát ngay → phát liền; tắt tự phát tiếp → không phát', (t) async {
    p.moKhung(vA, 0, KhungL2.tao);
    p.lienQuan = const [vC];
    KhungL2.cuoi.het();
    await t.pump();
    await t.pump();
    expect(p.sapTiep?.id, vC.id);
    p.huyPhatTiep();
    await t.pump(const Duration(seconds: 6));
    expect(p.id, vA.id);
    // Phát ngay
    p.moKhung(vB, 0, KhungL2.tao);
    p.lienQuan = const [vC];
    KhungL2.cuoi.het();
    await t.pump();
    await t.pump();
    p.phatTiepNgay();
    await t.pump();
    expect(p.id, vC.id);
    await t.pump(const Duration(seconds: 6));
    expect(KhungL2.tatCa.where((k) => !k.daDong).length, 1, reason: 'không phát hai bài');
    // tắt tự phát tiếp
    await p.datTuPhatTiep(false);
    p.moKhung(vD, 0, KhungL2.tao);
    p.lienQuan = const [vC];
    KhungL2.cuoi.het();
    await t.pump(const Duration(seconds: 6));
    expect(p.id, vD.id);
  });

  testWidgets('A3d tắt tự phát tiếp GIỮA lúc đang đếm → dừng đếm', (t) async {
    p.moKhung(vA, 0, KhungL2.tao);
    p.lienQuan = const [vC];
    KhungL2.cuoi.het();
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    await p.datTuPhatTiep(false);
    await t.pump(const Duration(seconds: 6));
    expect(p.id, vA.id);
  });


  testWidgets('A3e hết bài → Huỷ tự phát; tua lại xem tiếp tới hết lần nữa (đã thêm hàng chờ) → phải sang bài hàng chờ', (t) async {
    p.moKhung(vA, 0, KhungL2.tao);
    p.lienQuan = const [vC];
    final k = KhungL2.cuoi;
    k.het();
    await t.pump();
    await t.pump();
    p.huyPhatTiep();
    // người dùng tua về giữa bài, nghe tiếp, thêm B vào hàng chờ
    k.vt.add(50000);
    await t.pump();
    p.themHangCho(vB);
    k.het(); // KhungPhatTuDong thật chỉ bắn ketThuc khi chuyển chưa-hết → hết, nên đây là lần hết MỚI
    await t.pump(const Duration(seconds: 6));
    expect(p.id, vB.id, reason: '_daBaoHet không được đặt lại với trình phát có BaoHet (phien_phat.dart:203-214, 217) → lần hết thứ 2 bị bỏ qua');
  });

  testWidgets('A5d hẹn "hết video" đã dừng ở bài A; sáng hôm sau bấm phát lại A từ đầu (có hàng chờ) → hết A phải sang B', (t) async {
    p.moKhung(vA, 0, KhungL2.tao);
    p.datHenGio(-1);
    final k = KhungL2.cuoi;
    k.het();
    await t.pump();
    expect(p.henGio, 0);
    p.themHangCho(vB);
    k.tuaToi(0);
    k.vt.add(1000);
    await t.pump();
    k.het();
    await t.pump();
    expect(p.id, vB.id, reason: 'lần hết sau bị bỏ qua vì _daBaoHet vẫn true');
  });

  // ================= A4 / X3 =================
  testWidgets('A4 X3 lặp lại + hàng chờ: hết → về 0, không sang bài; clip cũng vậy; mở video khác → tắt lặp', (t) async {
    p.moKhung(vA, 0, KhungL2.tao);
    p.themHangCho(vB);
    p.lienQuan = const [vC];
    p.lapLai = true;
    final k = KhungL2.cuoi;
    k.het();
    await t.pump(const Duration(seconds: 6));
    expect(p.id, vA.id);
    expect(k.daTua, [0]);
    expect(p.hangCho.length, 1);
    k.het(); // lần hết thứ 2 vẫn lặp
    await t.pump(const Duration(seconds: 6));
    expect(k.daTua, [0, 0]);
    p.lapLai = false;
    p.clip = true;
    k.het();
    await t.pump(const Duration(seconds: 6));
    expect(p.id, vA.id);
    expect(k.daTua.length, 3);
    p.clip = false;
    p.lapLai = true;
    p.moKhung(vD, 0, KhungL2.tao);
    expect(p.lapLai, false, reason: 'lặp lại chỉ cho video đang xem');
  });

  // ================= A5 / X4 =================
  testWidgets('A5 X4 hẹn "hết video" + hàng chờ + tự phát tiếp → dừng thắng', (t) async {
    p.moKhung(vA, 0, KhungL2.tao);
    p.themHangCho(vB);
    p.lienQuan = const [vC];
    p.datHenGio(-1);
    KhungL2.cuoi.het();
    await t.pump(const Duration(seconds: 6));
    expect(p.id, vA.id);
    expect(p.henGio, 0);
    expect(p.sapTiep, isNull);
  });

  testWidgets('A5b hẹn 10 phút → tới giờ tạm dừng; đổi hẹn → huỷ hẹn cũ; tắt hẹn → không dừng', (t) async {
    p.moKhung(vA, 0, KhungL2.tao);
    final k = KhungL2.cuoi;
    p.datHenGio(10);
    await t.pump(const Duration(minutes: 5));
    p.datHenGio(20);
    await t.pump(const Duration(minutes: 6));
    expect(k.chayCo, true, reason: 'hẹn cũ đã huỷ');
    await t.pump(const Duration(minutes: 15));
    expect(k.chayCo, false);
    expect(p.henGio, 0);
    k.chayCo = true;
    p.datHenGio(5);
    p.datHenGio(0);
    await t.pump(const Duration(minutes: 6));
    expect(k.chayCo, true);
  });

  testWidgets('A5c hẹn 10 phút, bài A hết ở phút 3 → sang B, tới phút 10 B phải dừng', (t) async {
    p.moKhung(vA, 0, KhungL2.tao);
    p.themHangCho(vB);
    p.datHenGio(10);
    await t.pump(const Duration(minutes: 3));
    KhungL2.cuoi.het();
    await t.pump();
    expect(p.id, vB.id);
    final kb = KhungL2.cuoi;
    await t.pump(const Duration(minutes: 8));
    expect(kb.chayCo, false, reason: 'hẹn giờ vẫn áp lên bài mới');
  });

  // ================= X5 =================
  testWidgets('X5 hẹn giờ hết đúng lúc đang đếm 5 giây → KHÔNG được phát bài kế', (t) async {
    p.moKhung(vA, 0, KhungL2.tao);
    p.lienQuan = const [vC];
    p.datHenGio(1);
    await t.pump(const Duration(seconds: 57));
    KhungL2.cuoi.het(); // hết bài ở giây 57 → đếm tới giây 62
    await t.pump();
    await t.pump();
    expect(p.sapTiep?.id, vC.id);
    await t.pump(const Duration(seconds: 4)); // giây 61: hẹn giờ đã nổ ở giây 60
    expect(p.henGio, 0);
    await t.pump(const Duration(seconds: 3));
    final dangPhat = KhungL2.tatCa.where((k) => !k.daDong).toList();
    expect(p.id, vA.id, reason: 'hẹn giờ tắt đã tới nhưng vẫn tự phát bài kế (${p.id}) và phát luôn: chayCo=${dangPhat.last.chayCo}');
  });

  // ================= X6 =================
  testWidgets('X6a đang đếm thì mở video khác → không phát bài cũ đè lên', (t) async {
    p.moKhung(vA, 0, KhungL2.tao);
    p.lienQuan = const [vC];
    KhungL2.cuoi.het();
    await t.pump();
    await t.pump();
    p.moKhung(vB, 0, KhungL2.tao);
    await t.pump(const Duration(seconds: 6));
    expect(p.id, vB.id);
    expect(KhungL2.tatCa.where((k) => !k.daDong).length, 1);
  });

  testWidgets('X6b đang đếm thì bấm ✕ đóng thanh nhỏ → không phát gì', (t) async {
    p.moKhung(vA, 0, KhungL2.tao);
    p.lienQuan = const [vC];
    KhungL2.cuoi.het();
    await t.pump();
    await t.pump();
    p.dong();
    await t.pump(const Duration(seconds: 6));
    expect(p.khung, isNull);
    expect(KhungL2.tatCa.where((k) => !k.daDong), isEmpty);
  });

  testWidgets('X6c hết bài, đang đọc lịch sử thì mở video khác → không tự phát', (t) async {
    p.moKhung(vA, 0, KhungL2.tao);
    p.lienQuan = const [vC];
    KhungL2.cuoi.het();
    p.moKhung(vB, 0, KhungL2.tao); // trước khi LichSu.doc() xong
    await t.pump(const Duration(seconds: 6));
    expect(p.id, vB.id);
  });

  // ================= X7 =================
  testWidgets('X7 tắt tự phát tiếp nhưng hàng chờ còn bài → vẫn phát hàng chờ (người dùng tự xếp)', (t) async {
    await p.datTuPhatTiep(false);
    p.moKhung(vA, 0, KhungL2.tao);
    p.themHangCho(vB);
    KhungL2.cuoi.het();
    await t.pump();
    expect(p.id, vB.id);
  });

  // ================= X8 =================
  // (luồng 1, 19/12) hàng chờ từ danh sách phát đã được bỏ khi mở video ngoài danh sách — xem kich_ban_a_test.dart A6/X8.
  // Bài này xếp hàng chờ TAY (Phát tiếp theo) — bỏ hay giữ khi mở video khác là việc chủ app chọn → tạm hoãn.
  // (luồng 1, chủ app chốt 19/12): hàng chờ tự xếp bằng "Phát tiếp theo" (themHangCho) được GIỮ khi mở video khác.
  //  Hàng chờ từ album/danh sách thì bị bỏ — đã kiểm ở kich_ban_a_test (A6/X8, hangChoTuDs).
  testWidgets('X8 hàng chờ tự xếp (Phát tiếp theo) được giữ khi mở video khác ở Trang chủ', (t) async {
    // phát danh sách: A đang phát, B, C trong hàng chờ (như _phatTu của man_hinh_kenh.dart)
    p.hangCho.clear();
    p.themHangCho(vB);
    p.themHangCho(vC);
    p.moKhung(vA, 0, KhungL2.tao);
    // người dùng mở video D ở Trang chủ (moVideoYt → ManHinhPhat.initState → moKhung)
    p.moKhung(vD, 0, KhungL2.tao);
    expect(p.hangCho.map((v) => v.id), [vB.id, vC.id]);
    p.hangCho.clear();
  });

  // ================= A12 =================
  testWidgets('A12 đang thu nhỏ: hết bài → hàng chờ phát ngay; tự phát tiếp có báo "Phát tiếp sau 5 giây"', (t) async {
    final k = p.moKhung(vA, 0, KhungL2.tao);
    p.vaoMan();
    p.roiMan(k);
    expect(p.coMini, true);
    p.themHangCho(vB);
    KhungL2.cuoi.het();
    await t.pump();
    expect(p.id, vB.id);
    expect(p.coMini, true);
    final sk = <String>[];
    final n = p.suKien.listen((e) => sk.add(e.chu));
    p.lienQuan = const [vC];
    KhungL2.cuoi.het();
    await t.pump();
    await t.pump();
    expect(sk.single, contains('Bài C'));
    await t.pump(const Duration(seconds: 6));
    expect(p.id, vC.id);
    n.cancel();
  });

  // ================= A11 / X1 / X2 (mức PhienPhat) =================
  testWidgets('A11 X2 màn phát mở + chạy nền: hết bài → hàng chờ phát NGAY (không chờ vẽ màn), nối nhiều bài; mở app → màn sang đúng bài', (t) async {
    final vao = <String>[];
    p.moKhung(vA, 0, KhungL2.tao);
    p.vaoMan();
    p.moTiepTrenMan = (v) => vao.add(v.id);
    p.themHangCho(vB);
    p.themHangCho(vC);
    PhienPhat.dangChayNen = () => true;
    KhungL2.cuoi.het();
    await t.pump();
    expect(p.id, vB.id, reason: 'bài kế phải phát ngay lúc nền');
    expect(vao, isEmpty, reason: 'không gọi đổi màn khi nền');
    KhungL2.cuoi.het();
    await t.pump();
    expect(p.id, vC.id);
    KhungL2.cuoi.vt.add(30000);
    await t.pump();
    PhienPhat.dangChayNen = () => false;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(vao, [vC.id], reason: 'mở app → màn phát sang C một lần');
    expect(p.ms, 30000);
    // mở lại app lần nữa, không có gì mới → không đổi màn nữa
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(vao.length, 1);
  });

  testWidgets('X1 màn phát mở + chạy nền + tự phát tiếp: hết bài → sau 5 giây phát video liên quan; bài đó hết → tiếp bài sau (lấy liên quan mới)', (t) async {
    lienQuanGia = {vC.id: const [vD]};
    p.moKhung(vA, 0, KhungL2.tao);
    p.vaoMan();
    p.moTiepTrenMan = (_) {};
    p.lienQuan = const [vC];
    PhienPhat.dangChayNen = () => true;
    KhungL2.cuoi.het();
    await t.pump();
    await t.pump(const Duration(seconds: 6));
    expect(p.id, vC.id);
    await t.pump();
    expect(p.lienQuan.map((v) => v.id), [vD.id], reason: 'lấy liên quan của C để bài sau nữa cũng tự phát');
    KhungL2.cuoi.het();
    await t.pump();
    await t.pump(const Duration(seconds: 6));
    expect(p.id, vD.id);
  });

  testWidgets('A9 sau khi nối bài lúc nền: bài vừa nghe phải nằm trong "Video trước"', (t) async {
    p.moKhung(vA, 0, KhungL2.tao);
    p.vaoMan();
    p.moTiepTrenMan = (_) {};
    p.themHangCho(vB);
    p.themHangCho(vC);
    PhienPhat.dangChayNen = () => true;
    KhungL2.cuoi.het();
    await t.pump();
    KhungL2.cuoi.het();
    await t.pump();
    expect(p.id, vC.id);
    expect(p.daQua.map((v) => v.id), containsAllInOrder([vA.id, vB.id]),
        reason: 'daQua = ${p.daQua.map((v) => v.id).toList()} — tự chuyển bài (nền / thanh nhỏ) không ghi video trước');
  });

  // ================= X9 =================
  testWidgets('X9 lồng tiếng bật + tự chuyển bài lúc nền → bài mới gửi ltBat đúng mã, bài cũ dừng (pgDong/ltBat theo thứ tự)', (t) async {
    p.longTieng = true;
    p.moKhung(vA, 0, KhungL2.tao);
    p.vaoMan();
    p.moTiepTrenMan = (_) {};
    p.themHangCho(vB);
    PhienPhat.dangChayNen = () => true;
    goi.clear();
    KhungL2.cuoi.het();
    await t.pump();
    final bat = goi.where((c) => c.method == 'ltBat').toList();
    expect(bat.single.arguments['id'], vB.id);
    final iDong = goi.indexWhere((c) => c.method == 'ltTat' || c.method == 'pgDong');
    expect(goi.indexOf(bat.single) > iDong || iDong == -1, true);
    await p.datLongTieng(false);
  });


  // ================= X10 =================
  testWidgets('X10 đang Dịch cả bài A + tự chuyển sang B lúc nền → gọi dừng dịch A (phần đã dịch lưu ở lõi)', (t) async {
    p.moKhung(vA, 0, KhungL2.tao);
    p.vaoMan();
    p.moTiepTrenMan = (_) {};
    p.themHangCho(vB);
    DichBai.ban.tienDo = const TienDoDich(dang: true, id: 'aaaaaaaaaaa', xong: 10, tong: 100);
    PhienPhat.dangChayNen = () => true;
    goi.clear();
    KhungL2.cuoi.het();
    await t.pump();
    expect(p.id, vB.id);
    expect(goi.map((c) => c.method).toList(), contains('dungDichBai'), reason: 'lệnh đã gửi: ${goi.map((c) => c.method).toList()}');
    DichBai.ban.tienDo = const TienDoDich();
  });

  // ================= X13 =================
  test('X13 tốc độ riêng A=1.5, chung=1 → sang B dùng 1; quay lại A dùng 1.5', () async {
    p.moKhung(vA, 0, KhungL2.tao);
    await p.datNhoToc(true); // bật nhớ riêng cho A (đang 1x)
    await p.datTocDo(1.5); // rồi đổi A lên 1.5 → chỉ A nhớ, chung vẫn 1
    p.moKhung(vB, 0, KhungL2.tao);
    expect(p.tocDo, 1);
    p.moKhung(vA, 0, KhungL2.tao);
    expect(p.tocDo, 1.5);
    expect(KhungL2.cuoi.toc, 1.5);
  });
}
