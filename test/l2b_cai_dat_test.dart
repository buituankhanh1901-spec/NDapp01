// LUỒNG 2B — S. Cài đặt (trang Dịch, Cổng AI, Giọng, Phiên dịch viên, Bộ chỉnh) + N. Thanh nhỏ, Ủng hộ, Tài khoản, Hộp đen + X26, X27.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/bo_tron.dart';
import 'package:dich_song_ngu/cai_dat_ai.dart';
import 'package:dich_song_ngu/cai_dat_giong.dart';
import 'package:dich_song_ngu/cai_dat_phien_dich.dart';
import 'package:dich_song_ngu/cau_hinh.dart';
import 'package:dich_song_ngu/giong_lt.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart' show taoKhungMacDinh;
import 'package:dich_song_ngu/man_hinh_ai.dart';
import 'package:dich_song_ngu/man_hinh_chinh.dart';
import 'package:dich_song_ngu/man_hinh_giong.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/man_hinh_phien_dich.dart';
import 'package:dich_song_ngu/man_hinh_youtube.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/tai_khoan.dart';
import 'package:dich_song_ngu/the_tai_khoan.dart';
import 'package:dich_song_ngu/thanh_phat_nho.dart';
import 'package:dich_song_ngu/ung_ho.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'l2b_chung.dart';
import 'phien_phat_test.dart' show KhungGoc;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    caiMock();
    ManHinhChinh.moVideoKhiMo = false;
    TaiKhoan.ban.daDangNhap = false;
    TaiKhoan.ban.cheDo = CheDoTk.khiBiChan;
  });

  Future<void> chon(WidgetTester t, String nhan, String muc) async {
    await t.ensureVisible(find.widgetWithText(DropdownButtonFormField<String>, nhan).first);
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(DropdownButtonFormField<String>, nhan).first);
    await t.pumpAndSettle();
    await t.tap(find.text(muc).last);
    await t.pumpAndSettle();
  }

  testWidgets('S1a trang Dịch: chọn từng ngôn ngữ đích / gốc / nguồn / cách dịch → lưu đúng', (t) async {
    await mo(t, const ManHinhChinh());
    for (final e in kNgonNguDich.entries) {
      await chon(t, 'Dịch sang', e.value);
      expect((await SharedPreferences.getInstance()).getString('dich'), e.key, reason: 'đích ${e.value}');
    }
    for (final e in kCachDich.entries) {
      await chon(t, 'Cách dịch', e.value);
      expect((await SharedPreferences.getInstance()).getString('cachDich'), e.key);
    }
    khongVang(t);
  });

  testWidgets('S1b cỡ chữ → gửi lõi + lưu; Đọc to bật → gửi lõi, hiện thư viện giọng; mở Phiên dịch viên, Cổng AI, Video', (t) async {
    await mo(t, const ManHinhChinh());
    await t.scrollUntilVisible(find.text('Xin chào, hôm nay bạn thế nào?'), 300, scrollable: find.byType(Scrollable).first);
    final slider = find.byType(Slider).last;
    await t.ensureVisible(slider);
    await t.pumpAndSettle();
    await t.drag(slider, const Offset(80, 0));
    await t.pumpAndSettle();
    expect(lenh('datCoChu'), isNotEmpty);
    expect((await SharedPreferences.getInstance()).getDouble('coChu'), isNotNull);
    await t.scrollUntilVisible(find.byKey(const Key('congTacDoc')), -300, scrollable: find.byType(Scrollable).first);
    await bam(t, find.byKey(const Key('congTacDoc')));
    expect((lenh('datDoc').last.arguments as Map)['docTo'], isTrue);
    await t.scrollUntilVisible(find.byKey(const Key('theGiong')), 200, scrollable: find.byType(Scrollable).first);
    await bam(t, find.byKey(const Key('theGiong')));
    expect(find.byType(ManHinhGiong), findsOneWidget);
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('thePhienDich')), -200, scrollable: find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first);
    await bam(t, find.byKey(const Key('thePhienDich')));
    expect(find.byType(ManHinhPhienDich), findsOneWidget);
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    // nút Video bấm 2 lần nhanh → 1 trang
    await t.tap(find.byKey(const Key('theVideo')));
    await t.pump(const Duration(milliseconds: 30));
    await t.tap(find.byKey(const Key('theVideo')), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(find.byType(ManHinhYoutube, skipOffstage: false), findsOneWidget);
  });

  testWidgets('S1c Bắt đầu dịch khi Cách dịch = AI mà chưa có khoá → báo bằng lời, không gửi lệnh', (t) async {
    await mo(t, const ManHinhChinh());
    await chon(t, 'Cách dịch', kCachDich['ai']!);
    await bam(t, find.byKey(const Key('nutBatDau')));
    expect(lenh('batDau'), isEmpty);
    expect(find.textContaining('khoá'), findsWidgets);
  });

  testWidgets('S2 Cổng AI: chọn từng nhà, nhập khoá (rỗng/có), Thử, Danh sách mô hình, chọn mô hình; nhà trả phí mặc định không dùng cho Dịch cả bài', (t) async {
    await mo(t, ManHinhAi(caiDat: CaiDatAi(), goc: 'en', dich: 'vi'));
    for (final n in kNhaCungCapAi) {
      await t.ensureVisible(find.byKey(const Key('chonNhaAi')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('chonNhaAi')));
      await t.pumpAndSettle();
      await t.tap(find.textContaining(n.ten).last);
      await t.pumpAndSettle();
      final p = await SharedPreferences.getInstance();
      if (find.byKey(const Key('batDichBai')).evaluate().isNotEmpty) {
        expect(t.widget<SwitchListTile>(find.byKey(const Key('batDichBai'))).value, n.mienPhi, reason: '${n.id}: mặc định Dịch cả bài phải = miễn phí');
      }
      expect(p.getString('aiNhaCC') ?? n.id, isNotEmpty);
    }
    tra['thuPhienDich'] = {'ok': false, 'dich': 'Khoá không đúng (401)'};
    await t.enterText(find.byKey(const Key('oKhoa')), '');
    await bam(t, find.byKey(const Key('nutThuAi')));
    expect(find.textContaining('401'), findsOneWidget);
    await t.enterText(find.byKey(const Key('oKhoa')), 'khoa-thu-123');
    tra['dsMoHinhAi'] = {'ds': ['model-a', 'model-b']};
    await bam(t, find.byKey(const Key('nutDanhSach')));
    await bam(t, find.text('model-b'));
    expect(t.widget<TextField>(find.byKey(const Key('oModel'))).controller!.text, 'model-b');
    tra['dsMoHinhAi'] = {'loi': 'Hết hạn'};
    await bam(t, find.byKey(const Key('nutDanhSach')));
    expect(find.text('Hết hạn'), findsOneWidget);
    khongVang(t);
  });

  testWidgets('S2b bàn phím mở (cao 300) → ô Khoá không bị che', (t) async {
    await mo(t, ManHinhAi(caiDat: CaiDatAi(), goc: 'en', dich: 'vi'));
    t.view.viewInsets = const FakeViewPadding(bottom: 300 * 2.75);
    await t.tap(find.byKey(const Key('oKhoa')));
    await t.pumpAndSettle();
    final r = t.getRect(find.byKey(const Key('oKhoa')));
    expect(r.bottom, lessThan(872.7 - 300));
  });

  testWidgets('S3 thứ tự giọng lồng tiếng: lên / xuống / bỏ; giọng máy cuối cùng không bỏ được; Xong', (t) async {
    await mo(t, const ManHinhThuTu());
    final pp = PhienPhat.ban;
    final v = pp.vongLt;
    expect(v, isNotEmpty);
    final may = v.where((x) => x.startsWith('may:')).toList();
    if (v.length > 1) {
      await bam(t, find.byKey(Key('xuong_${v.first}')));
      expect(pp.vongLt[1], v.first);
      await bam(t, find.byKey(Key('len_${v.first}')));
      expect(pp.vongLt.first, v.first);
    }
    if (may.length == 1) {
      expect(t.widget<IconButton>(find.byKey(Key('bo_${may.single}'))).onPressed, isNull);
    }
    await bam(t, find.byKey(const Key('xongThuTu')));
    khongVang(t);
  });

  testWidgets('S3b thư viện giọng: gán nữ, nghe thử (lõi báo lỗi → báo chữ)', (t) async {
    tra['dsGiongMay'] = [
      {'ten': 'vi-vn-x-vic-local', 'mang': false, 'thieu': false},
      {'ten': 'vi-vn-x-gft-network', 'mang': true, 'thieu': false},
    ];
    tra['ngheThuGiong'] = 'loi';
    await mo(t, ManHinhGiong(caiDat: CaiDatGiong(), ngonNgu: 'vi', tocDo: 1));
    khongVang(t);
    final nu = find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('nu_'));
    if (nu.evaluate().isNotEmpty) {
      await bam(t, nu.first);
    }
    final nghe = find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('ngheThu_'));
    if (nghe.evaluate().isNotEmpty) {
      await bam(t, nghe.first);
    }
    khongVang(t);
  });

  testWidgets('S4 Phiên dịch viên: sổ thuật ngữ xoá một / Xoá hết (có hỏi lại?)', (t) async {
    var ds = [
      {'goc': 'Iron Man', 'dich': 'Người Sắt', 'lan': 3},
      {'goc': 'Tony', 'dich': 'Tony', 'lan': 2},
    ];
    tra['soThuatNgu'] = (_) => ds;
    tra['xoaThuatNgu'] = (c) {
      final muc = (c.arguments as Map)['muc'];
      ds = muc == null ? [] : ds.where((m) => m['goc'] != muc).toList();
      return null;
    };
    await mo(t, ManHinhPhienDich(caiDat: CaiDatPhienDich()));
    await bam(t, find.byKey(const Key('moSoThuatNgu')));
    await bam(t, find.byKey(const Key('xoaThuatNgu_Tony')));
    expect(ds.length, 1);
    await bam(t, find.byKey(const Key('nutXoaHetThuatNgu')));
    final hoi = find.byType(AlertDialog).evaluate().isNotEmpty;
    expect(hoi, isTrue, reason: 'Xoá hết sổ thuật ngữ AI đã học (mất công nhiều buổi) không hỏi lại — đã xoá: ${ds.isEmpty}');
  });

  testWidgets('S5 bộ chỉnh âm: tắt tiếng gốc → gửi 0, bấm lại → về mức cũ; kéo → gửi', (t) async {
    var g = 0.6, d = 0.8;
    tra['layTron'] = (_) => {'goc': g, 'doc': d, 'mucGoc': 0.3, 'mucDoc': 0.4};
    tra['datTron'] = (c) {
      final a = c.arguments as Map;
      g = (a['goc'] as double?) ?? g;
      d = (a['doc'] as double?) ?? d;
      return null;
    };
    await mo(t, const Scaffold(body: SingleChildScrollView(child: BoTron(dangChay: true))));
    await t.pump(const Duration(seconds: 1));
    await bam(t, find.byKey(const Key('tatGoc')));
    expect((lenh('datTron').last.arguments as Map)['goc'], 0.0);
    await bam(t, find.byKey(const Key('tatGoc')));
    expect((lenh('datTron').last.arguments as Map)['goc'], closeTo(0.6, 0.01));
    await bam(t, find.byKey(const Key('tatDoc')));
    expect((lenh('datTron').last.arguments as Map)['doc'], 0.0);
    await t.drag(find.byKey(const Key('keoGoc')), const Offset(0, -30));
    await t.pumpAndSettle();
    khongVang(t);
  });

  Future<KhungGoc> moMini(WidgetTester t) async {
    await mo(t, const Scaffold(body: SizedBox()));
    final pp = PhienPhat.ban;
    pp.vaoMan();
    pp.moKhung(const VideoYt(id: 'mini0000001', ten: 'Đang nghe', giay: 300), 0, taoKhungMacDinh);
    final k = KhungGoc.cuoiGoc!;
    k.vt.add(42000);
    await t.pump();
    pp.roiMan(pp.khung!);
    await t.pumpAndSettle();
    return k;
  }

  testWidgets('N1a thanh nhỏ: không bị thanh điều hướng che; Tạm dừng/Phát tiếp; chạm → mở lại đúng video đúng giây', (t) async {
    final k = await moMini(t);
    expect(t.getBottomLeft(find.byKey(const Key('thanhPhatNho'))).dy, lessThanOrEqualTo(872.73 - 48 + 0.5));
    await bam(t, find.byKey(const Key('miniChay')));
    expect(k.chayCo, isFalse);
    await bam(t, find.byKey(const Key('miniChay')));
    expect(k.chayCo, isTrue);
    await t.tap(find.text('Đang nghe'));
    await t.pumpAndSettle();
    final mp = t.widget<ManHinhPhat>(find.byType(ManHinhPhat));
    expect(mp.video?.id, 'mini0000001');
    expect(mp.batDauMs, 42000);
  });

  testWidgets('N1b khung nổi: kéo đi (không ra ngoài màn), kéo góc đổi cỡ (140–340), về thanh, Tắt', (t) async {
    final k = await moMini(t);
    await bam(t, find.byKey(const Key('miniNoi')));
    expect(find.byKey(const Key('khungNoi')), findsOneWidget);
    await t.drag(find.byKey(const Key('khungNoi')), const Offset(-1000, -2000));
    await t.pumpAndSettle();
    final r = t.getRect(find.byKey(const Key('khungNoi')));
    expect(r.left, greaterThanOrEqualTo(8));
    expect(r.top, greaterThanOrEqualTo(32));
    final g = await t.startGesture(r.bottomRight - const Offset(10, 10));
    await g.moveBy(const Offset(400, 0));
    await g.up();
    await t.pumpAndSettle();
    expect(ThanhPhatNho.rong.value, lessThanOrEqualTo(340));
    await bam(t, find.byKey(const Key('noiVeThanh')));
    expect(find.byKey(const Key('thanhPhatNho')), findsOneWidget);
    await bam(t, find.byKey(const Key('miniTat')));
    expect(PhienPhat.ban.video, isNull);
    expect(k.daDong, isTrue);
  });

  testWidgets('N1c vuốt ngang bỏ thanh nhỏ → tắt video', (t) async {
    final k = await moMini(t);
    await t.drag(find.byKey(const Key('thanhPhatNho')), const Offset(-500, 0));
    await t.pumpAndSettle();
    expect(k.daDong, isTrue);
    expect(find.byKey(const Key('thanhPhatNho')), findsNothing);
  });

  testWidgets('N2 Ủng hộ: Lưu ảnh QR → lõi lưu ok → báo + cảm ơn; lỗi → báo không lưu được; nhắc tối đa 1 lần/7 ngày', (t) async {
    await mo(t, const ManHinhUngHo());
    tra['luuAnh'] = 'loi';
    await bam(t, find.byKey(const Key('luu_MoMo')));
    expect(lenh('luuAnh'), hasLength(1));
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    final ngay = DateTime(2026, 12, 19).millisecondsSinceEpoch;
    expect(nenNhacUngHo(lanCuoiMs: null, bayGioMs: ngay, phienMs: 200000), isTrue);
    expect(nenNhacUngHo(lanCuoiMs: ngay, bayGioMs: ngay + 6 * 86400000, phienMs: 200000), isFalse);
    expect(nenNhacUngHo(lanCuoiMs: ngay, bayGioMs: ngay + 7 * 86400000, phienMs: 200000), isTrue);
    expect(nenNhacUngHo(lanCuoiMs: null, bayGioMs: ngay, phienMs: 100000), isFalse);
  });

  testWidgets('N3a Đăng nhập: hộp nhắc → Huỷ không mở trang; Tiếp tục → đăng nhập; bấm Tiếp tục 2 lần không đóng nhầm màn', (t) async {
    tra['tkDangNhap'] = 'ok';
    tra['tkThongTin'] = {'ok': true, 'ten': 'Kha', 'email': 'a@b.c'};
    await mo(t, const Scaffold(body: SingleChildScrollView(child: TheTaiKhoan())), ngang: true); // ngang: tránh tràn chữ do phông thử (ô vuông)
    await bam(t, find.byKey(const Key('nutDangNhapGoogle')));
    await bam(t, find.text('Huỷ'));
    expect(lenh('tkDangNhap'), isEmpty);
    await bam(t, find.byKey(const Key('nutDangNhapGoogle')));
    await t.tap(find.byKey(const Key('nutTkTiepTuc')));
    await t.pump(const Duration(milliseconds: 40));
    await t.tap(find.byKey(const Key('nutTkTiepTuc')), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(find.byType(TheTaiKhoan), findsOneWidget, reason: 'bấm Tiếp tục 2 lần đóng luôn màn bên dưới');
    expect(TaiKhoan.ban.daDangNhap, isTrue);
    expect(lenh('tkDangNhap'), hasLength(1));
  });

  testWidgets('N3b Luôn dùng → báo lõi + lấy kênh; Khi bị chặn; Đăng xuất (có hỏi lại?)', (t) async {
    TaiKhoan.ban.daDangNhap = true;
    TaiKhoan.ban.ten = 'Kha';
    tra['tkKenh'] = [
      {'id': 'UCzzzzzzzzzzzzzzzzzzzzzz', 'ten': 'K1', 'anh': ''}
    ];
    await mo(t, const Scaffold(body: SingleChildScrollView(child: TheTaiKhoan())), ngang: true); // ngang: tránh tràn chữ do phông thử (ô vuông)
    await bam(t, find.byKey(const Key('cheDoLuonDung')));
    expect((lenh('tkCheDo').last.arguments as Map)['luon'], isTrue);
    expect((await KhoRieng.kenh()).length, 1);
    await bam(t, find.byKey(const Key('cheDoKhiBiChan')));
    expect((lenh('tkCheDo').last.arguments as Map)['luon'], isFalse);
    await bam(t, find.byKey(const Key('nutDangXuat')));
    final hoi = find.byType(AlertDialog).evaluate().isNotEmpty;
    expect(hoi, isTrue, reason: 'chạm nhầm nút đăng xuất là mất phiên Google ngay (phải đăng nhập lại qua trang Google), không hỏi lại');
  });

  test('N4 hộp đen: bản phát hành build với HOP_DEN=false (.github/workflows/build_apk.yml:61); bản kiểm tra bật', () {
    expect(kHopDen, isTrue);
  });

  testWidgets('X27 đăng xuất Google khi đang tìm → tìm vẫn chạy (không văng)', (t) async {
    TaiKhoan.ban.daDangNhap = true;
    await mo(t, const ManHinhTim(tuKhoa: 'mèo'));
    await TaiKhoan.ban.dangXuat();
    await t.pumpAndSettle();
    khongVang(t);
    expect(lenh('tkDangXuat'), hasLength(1));
  });

  testWidgets('X31 xoay ngang trang Dịch / Cổng AI: không tràn', (t) async {
    await mo(t, const ManHinhChinh(), ngang: true);
    khongVang(t);
    await t.pumpWidget(app(ManHinhAi(caiDat: CaiDatAi(), goc: 'en', dich: 'vi')));
    await t.pumpAndSettle();
    khongVang(t);
  });
}
