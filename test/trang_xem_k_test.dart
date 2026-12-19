import 'dart:typed_data';
// 1.7.3 mẫu K: trang xem (B1–B11) + độ nét / tốc độ (A6, A7). Mã khớp KE-HOACH-1.7.3.md.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dich_song_ngu/dich_bai.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/chu.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/k_dich_vu.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/trinh_phat.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'phien_phat_test.dart' show KhungGoc;
import 'trinh_phat_test.dart' show KhungGia, pdGia;

/// Khung giả có chọn độ nét (A6).
class KhungNet extends KhungGoc implements CoDoNet {
  KhungNet(super.id, super.bd);
  static KhungNet? cuoiNet;
  final List<int> daDoi = [];
  static KhungPhat tao(String id, int bd) => cuoiNet = KhungNet(id, bd);
  @override
  List<int> get doNet => const [1080, 720, 480];
  @override
  int get caoPhat => 720;
  @override
  Future<void> doiDoNet(int cao) async {
    CoDoNet.chon.value = cao;
    daDoi.add(cao);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final goi = <MethodCall>[];
  int aiLan = 0;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    goi.clear();
    aiLan = 0;
    CoDoNet.chon.value = 0;
    DongCo.dangThuNho.value = false;
    AiK.goi = (ts) async {
      aiLan++;
      return {'kq': 'Tóm tắt thử.'};
    };
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c);
      switch (c.method) {
        case 'ytThongTin':
          return {
            'id': 'GJLlxj_dtq8',
            'ten': 'Video thử',
            'kenh': 'Kênh thử',
            'moTa': 'Intro video.\n00:30 Part two',
            'luc': '3 ngày trước',
            'chuong': [
              {'ms': 0, 'ten': 'Mở đầu'},
              {'ms': 14000, 'ten': 'Phần hai'}
            ],
            'the': ['hoc'],
            'thich': 10,
            'lienQuan': [],
          };
        case 'dichChu':
          final chu = (c.arguments as Map)['chu'] as String;
          if (chu == 'spoken') return {'kq': 'được nói'};
          return {'kq': chu.replaceAll('Intro video.', 'Giới thiệu video.').replaceAll('Part two', 'Phần hai')};
        case 'ytBinhLuan':
          return {
            'tat': false,
            'tiep': null,
            'ds': [
              {'ten': 'An', 'anh': '', 'chu': 'Great video', 'thich': 3, 'luc': '1 ngày trước', 'ghim': false, 'tim': false, 'traLoi': 0}
            ]
          };
      }
      return null;
    });
  });

  Future<void> mo(WidgetTester t, {TaoKhungPhat tao = KhungGia.tao, int n = 5, PhuDeVideo? pd}) async {
    PhienPhat.ban.dong(); // mỗi bài mở phiên mới (phiên phát dùng chung cả app)
    t.view.physicalSize = const Size(392, 1400) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pd ?? pdGia(n), video: const VideoYt(id: 'GJLlxj_dtq8', ten: 'Video thử', kenh: 'Kênh thử'), taoKhung: tao)));
    await t.pumpAndSettle();
  }

  Future<void> bam(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('B4 hàng nút đủ: Lồng tiếng, Tải, Lưu, Chia sẻ', (t) async {
    await mo(t);
    for (final k in ['nutLongTiengK', 'nutTaiK', 'nutLuuK', 'nutChiaSeK']) {
      expect(find.byKey(Key(k)), findsOneWidget, reason: k);
    }
    expect(t.getSize(find.byKey(const Key('nutTaiK'))).height, greaterThanOrEqualTo(40));
  });

  testWidgets('B4b bảng Tải: chưa dịch thì chỉ có Phụ đề gốc; bấm → lưu nguyên phụ đề video qua lõi', (t) async {
    await mo(t);
    await bam(t, find.byKey(const Key('nutTaiK')));
    expect(find.byKey(const Key('taiSrtDich')), findsNothing, reason: 'chưa dịch thì không có bản đã dịch');
    await bam(t, find.byKey(const Key('taiSrtGoc')));
    final a = goi.where((x) => x.method == 'luuSrtTep').single.arguments as Map;
    expect(a['ten'], 'Video thử');
    expect(a['noiDung'] as String, startsWith('1\n00:00:'));
    await t.pump(const Duration(seconds: 4));
  });

  testWidgets('B5 mô tả: bản dịch tiếng Việt, Xem bản gốc, mốc giờ bấm được → tua', (t) async {
    await mo(t);
    expect(find.byKey(const Key('oMoTa')), findsOneWidget);
    expect(find.textContaining('Giới thiệu video.'), findsOneWidget);
    await bam(t, find.byKey(const Key('oMoTa')));
    await bam(t, find.text('00:30'));
    expect(KhungGia.cuoi!.daTua.last, 30000);
    await bam(t, find.byKey(const Key('moTaGoc')));
    expect(find.textContaining('Intro video.'), findsOneWidget);
  });

  testWidgets('B6 chạm câu → tua đúng câu', (t) async {
    await mo(t);
    await bam(t, find.byKey(const Key('goc_2')));
    expect(KhungGia.cuoi!.daTua.last, 18000);
  });

  testWidgets('B7 tìm kiểu Ctrl+F: tô chỗ khớp, đếm n/N, lên/xuống vòng lại; không có → báo bằng lời', (t) async {
    await mo(t, n: 12);
    await t.enterText(find.byKey(const Key('oTimLoi')), 'NUMBER 1');
    await t.pumpAndSettle();
    // "number 1", "number 10", "number 11" → 3 chỗ
    expect(find.byKey(const Key('thanhTim')), findsOneWidget);
    expect(find.text('1/3'), findsOneWidget);
    expect(find.byKey(const Key('goc_1')), findsOneWidget, reason: 'nhảy tới câu có chỗ khớp đầu');
    await t.tap(find.byKey(const Key('timXuong')));
    await t.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);
    await t.tap(find.byKey(const Key('timLen')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('timLen')));
    await t.pumpAndSettle();
    expect(find.text('3/3'), findsOneWidget, reason: 'qua đầu thì vòng về cuối');
    expect(find.byKey(const Key('goc_11')), findsOneWidget);
    await t.drag(find.byKey(const Key('dsCauPhat')), const Offset(0, 5000)); // về đầu trang, gõ từ khác
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('oTimLoi')), 'zzzz');
    await t.pumpAndSettle();
    expect(find.textContaining(Chu.kKhongThayLoi), findsOneWidget);
    await t.tap(find.byKey(const Key('timDong')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('thanhTim')), findsNothing);
  });

  testWidgets('B8 tóm tắt mặc định TẮT: mở thẻ không gọi AI; chưa có khoá → báo cách nhập', (t) async {
    await mo(t);
    await bam(t, find.byKey(const Key('theK_tomtat')));
    expect(find.byKey(const Key('nutTomTat')), findsOneWidget);
    expect(find.byKey(const Key('noiDungTomTat')), findsNothing);
    expect(aiLan, 0, reason: 'chỉ chạy khi bấm');
    await bam(t, find.byKey(const Key('nutTomTat')));
    expect(find.text(Chu.kCanKhoaAi), findsOneWidget);
    expect(aiLan, 0);
  });

  testWidgets('B8 tóm tắt đã lưu theo video → mở lại không tốn lượt', (t) async {
    SharedPreferences.setMockInitialValues({'ai_tomTat_GJLlxj_dtq8': 'Bản tóm tắt cũ.'});
    await mo(t);
    await bam(t, find.byKey(const Key('theK_tomtat')));
    expect(find.text('Bản tóm tắt cũ.'), findsOneWidget);
    expect(aiLan, 0);
  });

  testWidgets('B9 thẻ Chương: chương có sẵn của video, bấm → tua; vạch chương trên thanh tua', (t) async {
    await mo(t);
    await bam(t, find.byKey(const Key('theK_chuong')));
    expect(find.text('Phần hai'), findsWidgets);
    await bam(t, find.byKey(const Key('chuong_1')));
    expect(KhungGia.cuoi!.daTua.last, 14000);
  });

  testWidgets('B10 thẻ Bình luận: tải khi mở thẻ, dịch từng bình luận', (t) async {
    await mo(t);
    expect(goi.where((c) => c.method == 'ytBinhLuan'), isEmpty, reason: 'chưa mở thẻ thì chưa tải');
    await bam(t, find.byKey(const Key('theK_binhluan')));
    expect(find.text('Great video'), findsOneWidget);
    expect(goi.where((c) => c.method == 'ytBinhLuan').length, 1);
  });

  testWidgets('B11 chạm từ ở câu đang nói → bảng nghĩa, lưu vào sổ từ không trùng', (t) async {
    await mo(t);
    KhungGia.cuoi!.vt.add(10500);
    await t.pumpAndSettle();
    final rich = t.widget<RichText>(find.descendant(of: find.byKey(const Key('goc_0')), matching: find.byType(RichText)).first);
    TapGestureRecognizer? nhan;
    rich.text.visitChildren((s) {
      if (s is TextSpan && s.text == 'spoken') {
        nhan = s.recognizer as TapGestureRecognizer?;
        return false;
      }
      return true;
    });
    expect(nhan, isNotNull);
    nhan!.onTap!();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('tuDangTra')), findsOneWidget);
    expect(find.text('được nói'), findsOneWidget);
    await bam(t, find.byKey(const Key('luuTu')));
    expect((await SoTuK.doc()).map((x) => x.tu), ['spoken']);
    nhan!.onTap!();
    await t.pumpAndSettle();
    await bam(t, find.byKey(const Key('luuTu')));
    expect((await SoTuK.doc()).length, 1, reason: 'không trùng');
  });

  testWidgets('B1 vuốt xuống quá 110 → thu nhỏ; chưa đủ → bật về', (t) async {
    t.view.physicalSize = const Size(392, 850) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) => TextButton(onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => ManHinhPhat(pd: pdGia(5), taoKhung: KhungGoc.taoGoc))), child: const Text('mở')))));
    await t.tap(find.text('mở'));
    await t.pumpAndSettle();
    final v = t.getTopLeft(find.byKey(const ValueKey('khungVideo'))) + const Offset(90, 120); // tránh nút Phát ở giữa
    await t.dragFrom(v, const Offset(0, 60));
    await t.pumpAndSettle();
    expect(find.byType(ManHinhPhat), findsOneWidget);
    await t.dragFrom(v, const Offset(0, 200));
    await t.pumpAndSettle();
    expect(find.byType(ManHinhPhat), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('A6 A7 bánh răng: độ nét đúng danh sách video có + Tự động; tốc độ chỉnh mịn 0,05', (t) async {
    await mo(t, tao: KhungNet.tao);
    for (var i = 0; i < 3 && find.byKey(const Key('doNet_0')).evaluate().isEmpty; i++) {
      if (find.byKey(const Key('nutCaiDat')).hitTestable().evaluate().isEmpty) {
        await t.tapAt(t.getCenter(find.byKey(const ValueKey('khungVideo'))));
        await t.pump(const Duration(milliseconds: 400));
        continue;
      }
      await t.tap(find.byKey(const Key('nutCaiDat')));
      await t.pumpAndSettle();
    }
    for (final k in ['doNet_0', 'doNet_1080', 'doNet_720', 'doNet_480']) {
      expect(find.byKey(Key(k)), findsOneWidget, reason: k);
    }
    await bam(t, find.byKey(const Key('doNet_480')));
    expect(KhungNet.cuoiNet!.daDoi, [480]);
    expect(t.widget<ChoiceChip>(find.byKey(const Key('doNet_480'))).selected, isTrue);
    final s = t.widget<Slider>(find.byKey(const Key('tocDoMin')));
    expect((s.min, s.max, s.divisions), (0.25, 3.0, 55));
    s.onChanged!(1.07);
    await t.pumpAndSettle();
    expect(PhienPhat.ban.tocDo, 1.05);
    await PhienPhat.ban.datTocDo(1);
  });

  testWidgets('KP1 KP3 đổi 3 kiểu phụ đề ở thẻ Song ngữ, nhớ kiểu; kiểu C có Câu trước / Nghe lại / Câu sau', (t) async {
    await mo(t);
    expect(find.byKey(const Key('hangKieuK')), findsOneWidget);
    await bam(t, find.byKey(const Key('kieuK_b')));
    expect(find.byKey(const Key('phuDeTruot')), findsOneWidget);
    expect(find.byKey(const Key('oTimLoi')), findsNothing);
    expect((await SharedPreferences.getInstance()).getString('kieuPhat'), 'b');
    await bam(t, find.byKey(const Key('kieuK_c')));
    expect(find.byKey(const ValueKey('theCau')), findsOneWidget);
    KhungGia.cuoi!.vt.add(14500);
    await t.pumpAndSettle();
    await bam(t, find.byKey(const Key('nutCauSau')));
    expect(KhungGia.cuoi!.daTua.last, 18000);
    await bam(t, find.byKey(const Key('nutNgheLai')));
    expect(KhungGia.cuoi!.daTua.last, 18000);
    await bam(t, find.byKey(const Key('kieuK_a')));
    expect(find.byKey(const Key('oTimLoi')), findsOneWidget);
  });

  testWidgets('Khôi phục: nút Dịch + Âm thanh luôn có; Các câu và Tiếp theo mở bảng', (t) async {
    await mo(t);
    expect(find.byKey(const Key('nutDich')), findsOneWidget);
    expect(find.byKey(const Key('nutAmLuongK')), findsOneWidget);
    await bam(t, find.byKey(const Key('nutBangCau')));
    expect(find.byKey(const Key('bangCau')), findsOneWidget);
    expect(t.takeException(), isNull, reason: 'bảng câu không trùng khoá với danh sách');
    await t.tapAt(const Offset(10, 10));
    await t.pumpAndSettle();
    await bam(t, find.byKey(const Key('nutTiepTheo')));
    expect(find.byKey(const Key('bangTiepTheo')), findsOneWidget);
  });

  testWidgets('Tải: nút Tải hiện vòng + % khi đang tải, xong thì "Đã tải"', (t) async {
    await mo(t);
    TaiVeK.ban.dangTai = [const MucTai(ma: 'm1', id: 'GJLlxj_dtq8', loai: 'video', pt: 45)];
    TaiVeK.ban.notifyListeners();
    await t.pump();
    expect(find.text('${Chu.kDangTai} 45%'), findsOneWidget);
    expect(find.byKey(const Key('vongTai')), findsOneWidget);
    TaiVeK.ban.dangTai = [];
    TaiVeK.ban.daTai = [const MucTai(ma: 'm1', id: 'GJLlxj_dtq8', loai: 'video', xong: true)];
    TaiVeK.ban.notifyListeners();
    await t.pump();
    expect(find.text(Chu.kDaTaiNut), findsOneWidget);
    TaiVeK.ban.daTai = [];
  });

  testWidgets('Thời gian đã xem / tổng hiện trên video', (t) async {
    await mo(t, tao: KhungGoc.taoGoc);
    if (find.byKey(const Key('thoiGianDoc')).evaluate().isEmpty) {
      await t.tapAt(t.getTopLeft(find.byKey(const ValueKey('khungVideo'))) + const Offset(90, 100));
      await t.pump(const Duration(milliseconds: 400));
    }
    expect(find.byKey(const Key('thoiGianDoc')), findsOneWidget);
  });

  testWidgets('1.7.9 nút Video trước: có video đã xem → hiện cạnh nút chạy, bấm → mở lại video đó', (t) async {
    await mo(t, tao: KhungGoc.taoGoc);
    PhienPhat.ban.daQua.add(const VideoYt(id: 'TRUOC000001', ten: 'Video trước', kenh: 'K'));
    await t.tapAt(t.getTopLeft(find.byKey(const ValueKey('khungVideo'))) + const Offset(90, 100));
    await t.pump(const Duration(milliseconds: 400));
    if (find.byKey(const Key('nutVideoTruoc')).evaluate().isEmpty) {
      await t.tapAt(t.getTopLeft(find.byKey(const ValueKey('khungVideo'))) + const Offset(90, 100));
      await t.pump(const Duration(milliseconds: 400));
    }
    expect(find.byKey(const Key('nutVideoTruoc')), findsOneWidget);
    expect(find.byKey(const Key('nutChay')), findsOneWidget);
    expect(t.getCenter(find.byKey(const Key('nutVideoTruoc'))).dx < t.getCenter(find.byKey(const Key('nutChay'))).dx, true);
    await t.tap(find.byKey(const Key('nutVideoTruoc')));
    await t.pump(const Duration(milliseconds: 500));
    expect(PhienPhat.ban.daQua, isEmpty); // đã lấy video trước ra để mở
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('1.9.2 nút Video trước: phiên chưa có video trước → lấy từ Lịch sử xem, mở đúng chỗ xem dở', (t) async {
    await LichSu.ghi(const VideoYt(id: 'LICHSU00001', ten: 'Video hôm qua', kenh: 'K'), 65000);
    PhienPhat.ban.daQua.clear();
    await mo(t, tao: KhungGoc.taoGoc);
    for (var i = 0; i < 2 && find.byKey(const Key('nutVideoTruoc')).evaluate().isEmpty; i++) {
      await t.tapAt(t.getTopLeft(find.byKey(const ValueKey('khungVideo'))) + const Offset(90, 100));
      await t.pump(const Duration(milliseconds: 400));
    }
    expect(find.byKey(const Key('nutVideoTruoc')), findsOneWidget);
    await t.tap(find.byKey(const Key('nutVideoTruoc')));
    await t.pump(const Duration(milliseconds: 500));
    expect(PhienPhat.ban.video?.id, 'LICHSU00001');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  // ---------- 1.9.4 ----------
  test('1.9.4 chọn video phát tiếp: bỏ chính nó và bản trùng tên, ưu tiên chưa xem', () {
    const cu = VideoYt(id: 'a', ten: 'Liêu Trai Chương 236');
    const trung = VideoYt(id: 'b', ten: 'Liêu  trai chương 236 ');
    const daXem = VideoYt(id: 'c', ten: 'Chương 237');
    const moi = VideoYt(id: 'd', ten: 'Chương 238');
    expect(chonTiep([cu, trung, daXem, moi], cu, {'c'})?.id, 'd');
    expect(chonTiep([cu, trung, daXem], cu, {'c'})?.id, 'c'); // xem hết rồi vẫn phát
    expect(chonTiep([cu, trung], cu, {}), isNull);
  });

  test('1.9.4 vạch cam: đã dịch liền mạch tới đâu tính từ câu đang xem', () {
    const ds = <Cau>[(bd: 0, kt: 1000, chu: 'a'), (bd: 1000, kt: 2000, chu: 'b'), (bd: 2000, kt: 3000, chu: 'c'), (bd: 3000, kt: 4000, chu: 'd')];
    String vi(List<String> l, int i) => l[i];
    expect(msDichToi(ds, (i) => vi(['', '', '', ''], i), 500), 0); // D1
    expect(msDichToi(ds, (i) => vi(['x', 'x', '', 'x'], i), 500), 2000); // D2
    expect(msDichToi(ds, (i) => vi(['x', 'x', 'x', 'x'], i), 1500), 4000); // D3
    expect(msDichToi(ds, (i) => vi(['x', '', 'x', 'x'], i), 2500), 4000);
  });

  testWidgets('1.9.4 màn kết thúc: ảnh + vòng đếm + tên, Huỷ thì tắt; máy nhỏ không tràn', (t) async {
    await mo(t, tao: KhungGoc.taoGoc);
    final pp = PhienPhat.ban;
    pp.sapTiep = const VideoYt(id: 'TIEPTHEO001', ten: 'Video tiếp theo có tên khá dài để thử xuống hai dòng');
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    pp.notifyListeners();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('manKetThuc')), findsOneWidget);
    expect(find.byKey(const Key('phatTiepNgay')), findsOneWidget);
    expect(find.byKey(const Key('tenTiepTheo')), findsOneWidget);
    t.view.physicalSize = const Size(320, 640) * 3;
    await t.pump(const Duration(milliseconds: 500));
    expect(t.takeException(), isNull);
    await t.tap(find.byKey(const Key('huyTiepTheo')));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('manKetThuc')), findsNothing);
    expect(pp.sapTiep, isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  test('1.9.5 chụp dự phòng: ảnh đen tuyền thì bỏ, có hình thì giữ', () {
    final den = Uint8List(4 * 100 * 100);
    expect(laAnhDen(den), true);
    final co = Uint8List.fromList(den);
    for (var i = 0; i < co.length; i += 4) {
      if ((i ~/ 4) % 10 == 0) co[i] = 200;
    }
    expect(laAnhDen(co), false);
  });

  testWidgets('1.9.5 video đã là tiếng Việt: bấm Dịch không dịch vi→vi, bật phụ đề + báo', (t) async {
    await mo(t, pd: PhuDeVideo(id: 'GJLlxj_dtq8', ma: 'vi', doan: [for (var i = 0; i < 5; i++) (bd: i * 4000, kt: i * 4000 + 3500, chu: 'Câu nói $i')]));
    await PhienPhat.ban.datPhuDe(false);
    await t.pump();
    await bam(t, find.byKey(const Key('nutDich')));
    expect(find.text(Chu.daSanNgonNgu), findsOneWidget);
    expect(PhienPhat.ban.phuDeBat, true);
    expect(DichBai.ban.dangDich('GJLlxj_dtq8'), false);
  });

  test('1.9.7 lồng tiếng: video nói tiếng Việt (có phụ đề tự động tiếng Việt) thì không lồng; video Anh chỉ có phụ đề Việt người làm thì vẫn lồng', () {
    final pp = PhienPhat.ban;
    pp.dich = 'vi';
    pp.pd = PhuDeVideo(id: 'a', ma: 'vi', tuDong: true, cacRanh: const ['vi (tự động)']);
    expect(pp.daLaTiengDich, true);
    pp.pd = PhuDeVideo(id: 'a', ma: 'vi', cacRanh: const ['vi', 'vi (tự động)']);
    expect(pp.daLaTiengDich, true);
    pp.pd = PhuDeVideo(id: 'a', ma: 'vi', cacRanh: const ['vi', 'en (tự động)']);
    expect(pp.daLaTiengDich, false);
    pp.pd = PhuDeVideo(id: 'a', ma: 'en', tuDong: true, cacRanh: const ['en (tự động)']);
    expect(pp.daLaTiengDich, false);
    pp.pd = null;
  });
}
