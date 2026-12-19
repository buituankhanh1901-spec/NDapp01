// LUỒNG 1 (19/12/2026) — bấm TỪNG nút trên màn phát: bánh răng, menu ⋮, hàng nút trên video, hàng nút dưới video.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'phien_phat_test.dart' show KhungGoc;
import 'trinh_phat_test.dart' show pdGia;

const v = VideoYt(id: 'GJLlxj_dtq8', ten: 'Đêm Praha', kenh: 'MCK', giay: 214);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final goi = <MethodCall>[];
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    goi.clear();
    PhienPhat.ban.datLai();
    taoKhungMacDinh = KhungGoc.taoGoc;
    DongCo.dangThuNho.value = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c);
      return null;
    });
  });

  Future<void> moMan(WidgetTester t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pdGia(3), video: v)));
    await t.pump(const Duration(milliseconds: 500));
  }

  Future<void> hienNut(WidgetTester t, String khoa) async {
    if (find.byKey(Key(khoa)).hitTestable().evaluate().isEmpty) {
      await t.tap(find.byKey(const Key('khungGia')));
      await t.pump(const Duration(milliseconds: 350));
    }
  }

  Future<void> moBanhRang(WidgetTester t) async {
    await hienNut(t, 'nutCaiDat');
    await t.tap(find.byKey(const Key('nutCaiDat')).first);
    await t.pumpAndSettle();
  }

  Future<void> bamTrongBang(WidgetTester t, String khoa) async {
    final f = find.byKey(Key(khoa));
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('BR1 hẹn giờ tắt: Tắt / 15 / 30 / 60 phút / Hết video — mỗi chip đặt đúng, chip sau thay chip trước, Tắt huỷ', (t) async {
    await moMan(t);
    final p = PhienPhat.ban;
    for (final g in [15, 30, 60, -1, 0]) {
      await moBanhRang(t);
      await bamTrongBang(t, 'henGio_$g');
      expect(p.henGio, g, reason: 'chip $g');
      if (find.byKey(Key('henGio_$g')).evaluate().isNotEmpty) await t.tapAt(const Offset(200, 40));
      await t.pumpAndSettle();
    }
    expect(p.conHenGio.isEmpty || p.henGio == 0, true);
    await t.pumpWidget(const SizedBox());
    p.dong();
  });

  testWidgets('BR2 công tắc Tự phát video tiếp theo: tắt/bật đổi trạng thái và nhớ', (t) async {
    await moMan(t);
    final p = PhienPhat.ban;
    await moBanhRang(t);
    expect(p.tuPhatTiep, true);
    await bamTrongBang(t, 'ccTuPhat');
    expect(p.tuPhatTiep, false);
    final sp = await SharedPreferences.getInstance();
    expect(sp.getBool('tuPhatTiep'), false, reason: 'nhớ cho lần sau');
    await bamTrongBang(t, 'ccTuPhat');
    expect(p.tuPhatTiep, true);
    await t.pumpWidget(const SizedBox());
    p.dong();
  });

  testWidgets('BR3 công tắc Lồng tiếng trong bánh răng: bật gửi ltBat đúng video, tắt gửi ltTat', (t) async {
    await moMan(t);
    final p = PhienPhat.ban;
    await moBanhRang(t);
    await bamTrongBang(t, 'ccLongTieng');
    expect(p.longTieng, true);
    expect(goi.any((c) => c.method == 'ltBat' && (c.arguments as Map)['id'] == v.id), true);
    await bamTrongBang(t, 'ccLongTieng');
    expect(p.longTieng, false);
    expect(goi.any((c) => c.method == 'ltTat'), true);
    await t.pumpWidget(const SizedBox());
    p.dong();
  });

  testWidgets('BR4 công tắc Bỏ qua đoạn im lặng: bật/tắt gửi pgBoIm xuống trình phát', (t) async {
    await moMan(t);
    final p = PhienPhat.ban;
    await moBanhRang(t);
    goi.clear();
    await bamTrongBang(t, 'ccBoIm');
    expect(p.boIm, true);
    expect(goi.where((c) => c.method == 'pgBoIm').last.arguments, {'co': true});
    await bamTrongBang(t, 'ccBoIm');
    expect(p.boIm, false);
    expect(goi.where((c) => c.method == 'pgBoIm').last.arguments, {'co': false});
    await t.pumpWidget(const SizedBox());
    p.dong();
  });

  testWidgets('BR5 Chỉnh lệch: mở bảng có ô khớp nhanh và nút Về 0', (t) async {
    await moMan(t);
    await moBanhRang(t);
    await bamTrongBang(t, 'ccChinhLech');
    expect(find.byKey(const Key('nutVeKhong')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    PhienPhat.ban.dong();
  });

  Future<void> moMenu(WidgetTester t) async {
    // menu không đóng vì chạm vào nền mờ trong 0,25 giây đầu (đồng hồ thật) — chờ như người dùng thật
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await hienNut(t, 'menuDangXem');
    await t.tap(find.byKey(const Key('menuDangXem')));
    await t.pumpAndSettle();
  }

  testWidgets('MN1 menu ⋮ đủ mục: Phát nền, Cửa sổ nhỏ, Phát tiếp theo, Thêm vào danh sách phát, Xem sau, Mở bằng app gốc, Chia sẻ, Không quan tâm, Không đề xuất kênh', (t) async {
    await moMan(t);
    await moMenu(t);
    for (final k in ['nen', 'nho', 'tiep', 'ds', 'xemSau', 'youtube', 'chiaSe', 'khongQuanTam', 'khongKenh']) {
      expect(find.byKey(Key('menu_$k')), findsOneWidget, reason: k);
    }
    await t.pumpWidget(const SizedBox());
    PhienPhat.ban.dong();
  });

  testWidgets('MN2 Phát nền (video đang xem) → bật nền ngay tại chỗ, không mở lại video', (t) async {
    await moMan(t);
    final g = KhungGoc.cuoiGoc!;
    await moMenu(t);
    await t.tap(find.byKey(const Key('menu_nen')));
    await t.pumpAndSettle();
    expect(g.nenCo, true);
    expect(identical(KhungGoc.cuoiGoc, g), true);
    await t.pumpWidget(const SizedBox());
    PhienPhat.ban.dong();
  });

  testWidgets('MN3 Cửa sổ nhỏ (video đang xem) → thu nhỏ tại chỗ', (t) async {
    await moMan(t);
    final g = KhungGoc.cuoiGoc!;
    await moMenu(t);
    await t.tap(find.byKey(const Key('menu_nho')));
    await t.pumpAndSettle();
    expect(identical(KhungGoc.cuoiGoc, g), true, reason: 'không mở lại video');
    await t.pumpWidget(const SizedBox());
    PhienPhat.ban.dong();
  });

  testWidgets('MN4 Phát tiếp theo trên CHÍNH video đang xem → không tự xếp vào hàng chờ của nó, báo đang phát', (t) async {
    await moMan(t);
    await moMenu(t);
    await t.tap(find.byKey(const Key('menu_tiep')));
    await t.pump(const Duration(milliseconds: 400));
    expect(PhienPhat.ban.hangCho.where((x) => x.id == v.id), isEmpty);
    await t.pumpWidget(const SizedBox());
    PhienPhat.ban.dong();
  });

  testWidgets('MN5 Thêm vào danh sách phát → Tạo danh sách mới → nhập tên → video nằm trong danh sách đó', (t) async {
    await moMan(t);
    await moMenu(t);
    await t.tap(find.byKey(const Key('menu_ds')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('taoDsMoi')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('oTenDs')), 'Nhạc đêm');
    await t.tap(find.byKey(const Key('nutTaoDs')));
    await t.pumpAndSettle();
    final ds = await KhoRieng.danhSach();
    expect(ds['Nhạc đêm']?.map((x) => x.id), [v.id]);
    await t.pumpWidget(const SizedBox());
    PhienPhat.ban.dong();
  });

  testWidgets('MN6 Xem sau → thêm; mở lại menu thấy "Bỏ khỏi Xem sau" → bỏ', (t) async {
    await moMan(t);
    await moMenu(t);
    await t.tap(find.byKey(const Key('menu_xemSau')));
    await t.pumpAndSettle();
    expect((await KhoRieng.xemSau()).map((x) => x.id), [v.id]);
    await moMenu(t);
    await t.tap(find.byKey(const Key('menu_xemSau')));
    await t.pumpAndSettle();
    expect(await KhoRieng.xemSau(), isEmpty);
    await t.pumpWidget(const SizedBox());
    PhienPhat.ban.dong();
  });

  testWidgets('MN7 Mở bằng app gốc → dừng video trong app, mở đúng video ở giây đang xem', (t) async {
    await moMan(t);
    final g = KhungGoc.cuoiGoc!;
    g.vt.add(65000);
    await t.pump();
    goi.clear();
    await moMenu(t);
    await t.tap(find.byKey(const Key('menu_youtube')));
    await t.pumpAndSettle();
    expect(g.chayCo, false);
    final c = goi.where((c) => c.method.toLowerCase().contains('youtube')).toList();
    expect(c, isNotEmpty);
    expect(c.last.arguments.toString(), contains('65'));
    await t.pumpWidget(const SizedBox());
    PhienPhat.ban.dong();
  });

  testWidgets('MN8 Chia sẻ → gọi chia sẻ của máy với đúng video', (t) async {
    await moMan(t);
    goi.clear();
    await moMenu(t);
    await t.tap(find.byKey(const Key('menu_chiaSe')));
    await t.pumpAndSettle();
    expect(goi.any((c) => c.arguments.toString().contains(v.id)), true, reason: goi.map((c) => c.method).join(','));
    await t.pumpWidget(const SizedBox());
    PhienPhat.ban.dong();
  });

  testWidgets('MN9 Không quan tâm → ẩn video, Hoàn tác → hiện lại; Không đề xuất kênh tương tự', (t) async {
    await moMan(t);
    await moMenu(t);
    expect(find.byKey(const Key('menu_khongQuanTam')).hitTestable(), findsOneWidget, reason: 'mục dưới vạch ngăn phải thấy được');
    await t.tap(find.byKey(const Key('menu_khongQuanTam')));
    await t.pumpAndSettle();
    expect(AnK.an(v), true);
    await t.tap(find.text('Hoàn tác'));
    await t.pumpAndSettle();
    expect(AnK.an(v), false);
    await moMenu(t);
    expect(find.byKey(const Key('menu_khongKenh')).hitTestable(), findsOneWidget, reason: 'mục cuối menu phải thấy được, không bị khuất');
    await t.tap(find.byKey(const Key('menu_khongKenh')));
    await t.pumpAndSettle();
    expect(AnK.an(v), true);
    await t.tap(find.text('Hoàn tác'));
    await t.pumpAndSettle();
    expect(AnK.an(v), false);
    await t.pumpWidget(const SizedBox());
    PhienPhat.ban.dong();
  });
}
