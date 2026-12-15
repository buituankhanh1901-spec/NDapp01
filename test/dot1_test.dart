// 1.8.0 đợt 1 trên màn phát: Đ1–Đ12 (lib/phien_phat.dart, lib/man_hinh_phat_dot1.dart).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/k_dich_vu.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/trinh_phat.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'trang_xem_k_test.dart' show KhungNet;
import 'trinh_phat_test.dart' show KhungGia, pdGia;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final goi = <MethodCall>[];
  var diDong = false;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    goi.clear();
    diDong = false;
    CoDoNet.chon.value = 0;
    DongCo.dangThuNho.value = false;
    AiK.goi = (ts) async => {'kq': ''};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c);
      switch (c.method) {
        case 'ytThongTin':
          return {'id': 'GJLlxj_dtq8', 'ten': 'Video thử', 'kenh': 'Kênh thử', 'moTa': '', 'lienQuan': []};
        case 'dichChu':
          return {'kq': ''};
        case 'pgChup':
          return {'uri': 'content://anh/1', 'nho': Uint8List(0)};
        case 'mangDiDong':
          return diDong;
      }
      return null;
    });
  });

  Future<void> mo(WidgetTester t, {TaoKhungPhat tao = KhungGia.tao, double rong = 392, double cao = 1400}) async {
    PhienPhat.ban.dong();
    t.view.physicalSize = Size(rong, cao) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pdGia(5), video: const VideoYt(id: 'GJLlxj_dtq8', ten: 'Video thử', kenh: 'Kênh thử'), taoKhung: tao)));
    await t.pumpAndSettle();
  }

  Future<void> bam(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> moBanhRang(WidgetTester t) async {
    for (var i = 0; i < 3 && find.byKey(const Key('ccBoIm')).evaluate().isEmpty; i++) {
      if (find.byKey(const Key('nutCaiDat')).hitTestable().evaluate().isEmpty) {
        await t.tapAt(t.getCenter(find.byKey(const ValueKey('khungVideo'))));
        await t.pump(const Duration(milliseconds: 400));
        continue;
      }
      await t.tap(find.byKey(const Key('nutCaiDat')));
      await t.pumpAndSettle();
    }
  }

  test('Đ6 khớp nhanh: làm tròn 0,1 giây, dấu đúng chiều', () {
    expect(khopNhanh(14830, 14000), 800);
    expect(khopNhanh(13260, 14000), -700);
  });

  test('Đ8 âm lượng hít về 100%', () {
    expect(hitAmLuong(97), 100);
    expect(hitAmLuong(150), 150);
    expect(hitAmLuong(260), 200);
  });

  test('Đ12 phụ đề không kéo quá nửa màn', () {
    expect(gioiHanNang(900, 400), 200);
    expect(gioiHanNang(-50, 400), -16);
  });

  test('Đ11 ngày dạng yyyy-mm-dd', () => expect(homNay(DateTime(2026, 3, 7)), '2026-03-07'));

  test('Đ4 đọc/ghi tốc độ riêng, bỏ giá trị hỏng', () {
    final m = docTocRieng('a=1.25;b=9;c=x;d=0.75');
    expect(m, {'a': 1.25, 'd': 0.75});
    expect(docTocRieng(vietTocRieng(m)), m);
  });

  test('Chia sẻ đúng giây: link có ?t=', () {
    const v = VideoYt(id: 'abc', ten: '', kenh: '');
    expect(NguonThem.link(v, giay: 95), 'https://youtu.be/abc?t=95');
    expect(NguonThem.link(v), 'https://youtu.be/abc');
  });

  testWidgets('Đ1 Đ4 bánh răng: Nhớ cho video này, Bỏ qua im lặng, Chỉnh lệch', (t) async {
    await mo(t, tao: KhungNet.tao);
    await moBanhRang(t);
    for (final k in ['ccNhoToc', 'ccBoIm', 'ccChinhLech', 'ccCanBang']) {
      expect(find.byKey(Key(k)), findsOneWidget, reason: k);
    }
    await bam(t, find.byKey(const Key('ccBoIm')));
    expect(PhienPhat.ban.boIm, isTrue);
    expect(goi.any((c) => c.method == 'pgBoIm' && (c.arguments as Map)['co'] == true), isTrue);
    // Đ4: nhớ tốc độ riêng → đổi tốc độ không đổi tốc độ chung
    await bam(t, find.byKey(const Key('ccNhoToc')));
    expect(PhienPhat.ban.nhoTocVideo, isTrue);
    await PhienPhat.ban.datTocDo(1.5);
    expect(PhienPhat.ban.tocRieng['GJLlxj_dtq8'], 1.5);
    expect((await SharedPreferences.getInstance()).getDouble('tocDoPhat'), isNull);
    await PhienPhat.ban.datNhoToc(false);
    expect(PhienPhat.ban.tocDo, 1);
    await PhienPhat.ban.datBoIm(false);
  });

  testWidgets('Đ5 Đ6 Chỉnh lệch: khớp nhanh, nút ±, Về 0; câu đang nói tính theo độ lệch', (t) async {
    await mo(t, tao: KhungNet.tao);
    await moBanhRang(t);
    await bam(t, find.byKey(const Key('ccChinhLech')));
    expect(find.byKey(const Key('oKhopNhanh')), findsOneWidget);
    // video đang ở 0 → câu sắp nói là câu 1 (bắt đầu 10 000) → bấm lúc 0 → lệch −10 giây
    await bam(t, find.byKey(const Key('nutKhopNhanh')));
    expect(PhienPhat.ban.lechPd, -10000);
    expect(find.text('Đã khớp'), findsOneWidget);
    await bam(t, find.byKey(const Key('lechPdTang')));
    expect(PhienPhat.ban.lechPd, -9900);
    await bam(t, find.byKey(const Key('lechAmTang')));
    expect(PhienPhat.ban.lechAm, 50);
    expect(goi.any((c) => c.method == 'pgLechTieng' && (c.arguments as Map)['ms'] == 50), isTrue);
    await bam(t, find.byKey(const Key('nutVeKhong')));
    expect((PhienPhat.ban.lechPd, PhienPhat.ban.lechAm), (0, 0));
  });

  testWidgets('Đ8 Âm thanh: thanh âm lượng 0–200%, Nghe rõ lời thoại', (t) async {
    await mo(t);
    await bam(t, find.byKey(const Key('nutAmLuongK')));
    final s = t.widget<Slider>(find.byKey(const Key('amLuongVideo')));
    expect((s.min, s.max), (0.0, 200.0));
    s.onChanged!(160);
    await t.pumpAndSettle();
    expect(find.text('160%'), findsOneWidget);
    expect(find.byKey(const Key('ccNgheRo')), findsOneWidget);
  });

  testWidgets('Đ9 chụp khung hình: chớp trắng + thẻ Đã lưu ảnh có Xem', (t) async {
    await mo(t, tao: KhungNet.tao);
    if (find.byKey(const Key('nutChup')).hitTestable().evaluate().isEmpty) {
      await t.tapAt(t.getCenter(find.byKey(const ValueKey('khungVideo'))));
      await t.pump(const Duration(milliseconds: 400));
    }
    await t.tap(find.byKey(const Key('nutChup')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('lopChop')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Đã lưu ảnh'), findsOneWidget);
    await t.tap(find.byKey(const Key('nutXemAnh')));
    await t.pump();
    expect(goi.any((c) => c.method == 'anhXem'), isTrue);
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Đ10 Chia sẻ: có công tắc Bắt đầu từ, Chép link', (t) async {
    await mo(t);
    await bam(t, find.byKey(const Key('nutChiaSeK')));
    expect(find.byKey(const Key('ccTuGiay')), findsOneWidget);
    expect(find.byKey(const Key('nutGuiLink')), findsOneWidget);
    expect(find.byKey(const Key('nutChepLink')), findsOneWidget);
  });

  testWidgets('Đ12 xem ngang: vuốt ngang trên phụ đề → câu sau, hiện giờ câu giữa màn', (t) async {
    await mo(t, tao: KhungNet.tao, rong: 860, cao: 392);
    KhungGia.cuoi!.vt.add(10500);
    await t.pump(const Duration(milliseconds: 300));
    final pd = find.byKey(const Key('cuChiPhuDe'));
    expect(pd, findsOneWidget);
    await t.fling(pd, const Offset(-200, 0), 1500);
    await t.pump();
    expect(KhungGia.cuoi!.daTua.last, 14000);
    expect(find.byKey(const Key('nhanNhay')), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('nhanNhay')), findsNothing);
    expect(find.byKey(const Key('nutChup')), findsWidgets);
  });
}
