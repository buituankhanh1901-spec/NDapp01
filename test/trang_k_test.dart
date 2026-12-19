import 'dart:async';
// 1.7.3 mẫu K: trang YouTube 4 thẻ (C1–C9). Mã khớp KE-HOACH-1.7.3.md.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dich_song_ngu/chu.dart';
import 'package:dich_song_ngu/tim_kenh.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/hop_den.dart';
import 'package:dich_song_ngu/k_dich_vu.dart' show laGiatTit;
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/man_hinh_youtube.dart';
import 'package:dich_song_ngu/man_hinh_kenh.dart' show TimTrongKenh;
import 'package:dich_song_ngu/trang_k.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'trinh_phat_test.dart' show KhungGia;
import 'phien_phat_test.dart' show KhungGoc;
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/trang_k.dart' show TrangLichSuK;

Map vd(String id, String ten, {int giay = 600, bool ngan = false}) =>
    {'id': id, 'ten': ten, 'kenh': 'Kênh', 'xem': 1000, 'luc': '1 ngày trước', 'giay': giay, 'anh': '', if (ngan) 'ngan': true};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final goi = <MethodCall>[];
  Map? thinhHanh;
  List<Map> ketQuaTim = [];
  bool treoMang = false; // giả mạng treo: lõi không bao giờ trả lời

  setUp(() {
    NguonYt.xoaNhoTim();
    SharedPreferences.setMockInitialValues({});
    goi.clear();
    DeXuatSach.bat = false;
    DongCo.dangThuNho.value = false;
    taoKhungMacDinh = KhungGia.tao;
    treoMang = false;
    thinhHanh = {
      'muc': [for (var i = 0; i < 4; i++) vd('th00000000$i', 'Thịnh hành $i')],
      'tiep': null
    };
    ketQuaTim = [vd('ngan0000001', 'Video ngắn', giay: 120), vd('vua00000001', 'Video vừa', giay: 600), vd('dai00000001', 'Video dài', giay: 3000)];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c);
      if (treoMang && (c.method == 'ytThinhHanh' || c.method == 'ytKenh' || c.method == 'ytThongTin')) return Completer<Object?>().future;
      switch (c.method) {
        case 'ytThinhHanh':
          return thinhHanh;
        case 'ytTim':
          return {'muc': ketQuaTim, 'tiep': null};
        case 'ytTimLoc':
          if ((c.arguments as Map)['q'] == 'bị hỏi tuổi') return {'muc': [], 'kenh': [], 'ds': [], 'tiep': null, 'loi': 'chanTuoi'};
          return {'muc': ketQuaTim, 'kenh': [{'url': 'https://www.youtube.com/channel/UCkenhmeo000000000000000', 'ten': 'Kênh mèo', 'sub': 1200, 'so': 30}], 'ds': [], 'tiep': null};
        case 'dsBanDich':
          return <Object?>[];
        case 'taiTienDo':
          return <Object?>[];
        case 'ytKenh':
          final u = (c.arguments as Map)['url'] as String;
          return {'url': u, 'ten': 'Kênh', 'muc': [], 'the': [{'loai': 'videos', 'ma': 'v1'}, {'loai': 'shorts', 'ma': 's_$u'}]};
        case 'ytTheKenh':
          final ma = (c.arguments as Map)['ma'] as String;
          return {'muc': [for (var i = 0; i < 3; i++) {'id': '${ma.hashCode.abs() % 1000}'.padLeft(4, '0') + 'clip00$i', 'ten': 'Clip $ma $i', 'giay': 0, 'ngan': true}], 'tiep': null};
      }
      return null;
    });
  });

  Future<void> moTrang(WidgetTester t, {Size co = const Size(392, 850), EdgeInsets dem = EdgeInsets.zero}) async {
    t.view.physicalSize = co * 3;
    t.view.devicePixelRatio = 3;
    t.view.padding = FakeViewPadding(bottom: dem.bottom * 3, top: dem.top * 3);
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: ManHinhYoutube()));
    await t.pumpAndSettle();
  }

  testWidgets('C1 thanh dưới 4 mục, nằm trên thanh điều hướng điện thoại', (t) async {
    await moTrang(t, dem: const EdgeInsets.only(top: 30, bottom: 48));
    for (var i = 0; i < 4; i++) {
      expect(find.byKey(Key('theK_$i')), findsOneWidget);
    }
    final duoiNut = t.getBottomLeft(find.byKey(const Key('theK_0'))).dy;
    expect(duoiNut, lessThanOrEqualTo(850 - 48 + 0.5), reason: 'nút không nằm dưới thanh điều hướng');
    expect(t.getSize(find.byKey(const Key('theK_1'))).height, greaterThanOrEqualTo(48));
  });

  testWidgets('C2 trang chủ: video nổi bật + Xem / Lưu, hàng Thịnh hành', (t) async {
    await moTrang(t);
    expect(find.byKey(const Key('heroK')), findsOneWidget);
    expect(find.byKey(const Key('heroXem')), findsOneWidget);
    expect(find.byKey(const Key('heroLuu')), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('hangThinhHanh')), 200, scrollable: find.descendant(of: find.byKey(const Key('dsTrangChuK')), matching: find.byType(Scrollable)).first);
    expect(find.byKey(const Key('hangThinhHanh')), findsOneWidget);
    await t.tap(find.byKey(const Key('heroLuu')));
    await t.pumpAndSettle();
    expect((await KhoRieng.xemSau()).single.id, 'th000000000', reason: 'nổi bật = video đầu tiên');
  });

  testWidgets('C3 tải lỗi hết → chữ báo + Thử lại; thử lại được thì hiện nội dung', (t) async {
    thinhHanh = {'loi': 'ReCaptchaException'};
    await moTrang(t);
    expect(find.byKey(const Key('trangChuLoi')), findsOneWidget);
    expect(find.byKey(const Key('heroK')), findsNothing);
    thinhHanh = {
      'muc': [vd('th000000009', 'Đã có mạng')],
      'tiep': null
    };
    await t.tap(find.text('Thử lại'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('trangChuLoi')), findsNothing);
    expect(find.byKey(const Key('heroK')), findsOneWidget);
  });

  testWidgets('1.9.7 YouTube đòi xác nhận tuổi → báo đúng lý do + Thử lại, không báo "Không thấy video"', (t) async {
    await t.pumpWidget(const MaterialApp(home: ManHinhTim(goc: 'en', dich: 'vi', tuKhoa: 'bị hỏi tuổi')));
    await t.pumpAndSettle();
    expect(find.text(Chu.chanTuoi), findsOneWidget);
    expect(find.text('Thử lại'), findsOneWidget);
    expect(find.text(Chu.khongThay), findsNothing);
  });

  testWidgets('C4 bấm chủ đề → mở trang tìm theo chủ đề', (t) async {
    await moTrang(t);
    await t.tap(find.byKey(const Key('chuDe_2')));
    await t.pumpAndSettle();
    expect(find.byType(ManHinhTim), findsOneWidget);
    final q = goi.where((c) => c.method == 'ytTimLoc').map((c) => (c.arguments as Map)['q']).toList();
    expect(q, ['Khoa học']);
  });

  testWidgets('C7 Của tôi: tạm dừng ghi lịch sử thì xem video không ghi', (t) async {
    await moTrang(t);
    await t.tap(find.byKey(const Key('theK_3')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('hangLichSu')), findsOneWidget);
    await t.tap(find.text('Tất cả').first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('dungGhiLs')));
    await t.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getBool('dungGhiLichSu'), true);
    await LichSu.ghi(const VideoYt(id: 'aaaaaaaaaaa', ten: 'A'), 5000);
    expect(await LichSu.doc(), isEmpty);
  });

  testWidgets('LS2 LS3 lịch sử xem: xoá từng video, xoá toàn bộ (hỏi lại trước)', (t) async {
    await LichSu.ghi(const VideoYt(id: 'aaaaaaaaaa1', ten: 'A1'), 5000);
    await LichSu.ghi(const VideoYt(id: 'aaaaaaaaaa2', ten: 'A2'), 5000);
    await LichSu.ghi(const VideoYt(id: 'aaaaaaaaaa3', ten: 'A3'), 5000);
    await t.pumpWidget(const MaterialApp(home: TrangLichSuK(goc: 'en', dich: 'vi')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('xoaLs_aaaaaaaaaa2')));
    await t.pumpAndSettle();
    expect((await LichSu.doc()).map((m) => m.v.id), ['aaaaaaaaaa3', 'aaaaaaaaaa1']);
    await t.tap(find.byKey(const Key('xoaHetXem')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('dongYXoaXem')));
    await t.pumpAndSettle();
    expect(await LichSu.doc(), isEmpty);
  });

  testWidgets('Tìm kiếm: xoá một mục lịch sử tìm và xoá hết', (t) async {
    SharedPreferences.setMockInitialValues({'lichSuTim': ['mèo', 'chó', 'cá']});
    await t.pumpWidget(const MaterialApp(home: ManHinhTim()));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('xoaTim_chó')));
    await t.pumpAndSettle();
    expect(await LichSu.docTim(), ['mèo', 'cá']);
    expect(find.byKey(const Key('daTim_chó')), findsNothing);
    await t.tap(find.byKey(const Key('xoaHetTim')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('dongYXoaTim')));
    await t.pumpAndSettle();
    expect(await LichSu.docTim(), isEmpty);
    expect(find.byKey(const Key('xoaHetTim')), findsNothing);
  });

  testWidgets('C8 bộ lọc tìm kiếm như YouTube: chọn → gửi bộ lọc, có chip đang lọc, bỏ chip → tìm lại không lọc', (t) async {
    t.view.physicalSize = const Size(392, 1600) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: ManHinhTim(tuKhoa: 'mèo')));
    await t.pumpAndSettle();
    expect(find.text('Video ngắn'), findsOneWidget);
    expect(find.byKey(const Key('kqKenh_https://www.youtube.com/channel/UCkenhmeo000000000000000')), findsOneWidget); // kênh trong kết quả
    await t.tap(find.byKey(const Key('nutLocTim')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('bangLocTim')), findsOneWidget);
    await t.tap(find.byKey(const Key('loc_dai_3')));
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('loc_dac_4k')));
    await t.tap(find.byKey(const Key('loc_dac_4k')));
    await t.pump();
    await t.tap(find.byKey(const Key('locApDung')));
    await t.pumpAndSettle();
    final cuoi = goi.lastWhere((c) => c.method == 'ytTimLoc').arguments as Map;
    expect((cuoi['loc'] as Map)['dai'], 3);
    expect((cuoi['loc'] as Map)['dac'], ['4k']);
    expect(find.byKey(const Key('locDang_dai')), findsOneWidget);
    expect(find.byKey(const Key('locDang_dac_4k')), findsOneWidget);
    await t.tap(find.descendant(of: find.byKey(const Key('locDang_dai')), matching: find.byType(Icon)).last);
    await t.pumpAndSettle();
    final sau = goi.lastWhere((c) => c.method == 'ytTimLoc').arguments as Map;
    expect((sau['loc'] as Map)['dai'], 0);
    expect((sau['loc'] as Map)['dac'], ['4k']);
  });

  test('TK1 TK2 TK3 nhập Google Takeout: đọc đúng cột, tên có dấu phẩy, không trùng kênh đã theo dõi', () async {
    SharedPreferences.setMockInitialValues({});
    const csv = '\uFEFFChannel Id,Channel Url,Channel Title\r\n'
        'UCaaaaaaaaaaaaaaaaaaaaaa,http://www.youtube.com/channel/UCaaaaaaaaaaaaaaaaaaaaaa,Kênh A\r\n'
        'UCbbbbbbbbbbbbbbbbbbbbbb,http://www.youtube.com/channel/UCbbbbbbbbbbbbbbbbbbbbbb,"Nấu ăn, mẹo vặt"\r\n'
        'UCaaaaaaaaaaaaaaaaaaaaaa,http://www.youtube.com/channel/UCaaaaaaaaaaaaaaaaaaaaaa,Kênh A\r\n';
    final ds = KhoRieng.docTakeout(csv);
    expect(ds.map((k) => k.ten), ['Kênh A', 'Nấu ăn, mẹo vặt']);
    expect(ds.first.url, 'https://www.youtube.com/channel/UCaaaaaaaaaaaaaaaaaaaaaa');
    await KhoRieng.theoDoi(const KenhYt(url: 'https://www.youtube.com/channel/UCaaaaaaaaaaaaaaaaaaaaaa', ten: 'A cũ'), true);
    expect(await KhoRieng.nhapKenh(ds), 1);
    expect((await KhoRieng.kenh()).map((k) => k.ten), ['A cũ', 'Nấu ăn, mẹo vặt']);
    expect(KhoRieng.docTakeout('không phải csv'), isEmpty);
  });

  test('AT1 AT2 ảnh xem trước khi tua: đúng tấm, cột, hàng; ngoài phạm vi → null', () {
    const a = AnhTuaK(urls: ['u0', 'u1'], rong: 160, cao: 90, x: 5, y: 5, tong: 40, msMoi: 2000);
    expect(a.khung(0), ('u0', 0, 0));
    expect(a.khung(13000), ('u0', 1, 1)); // khung 6
    expect(a.khung(52000), ('u1', 1, 0)); // khung 26
    expect(a.khung(999999), ('u1', 4, 2)); // giữ ở khung cuối (39)
    const thieu = AnhTuaK(urls: ['u0'], rong: 160, cao: 90, x: 5, y: 5, tong: 0, msMoi: 2000);
    expect(thieu.khung(60000), isNull);
  });

  test('AN1 AN2 Không quan tâm / Không đề xuất kênh: ẩn khỏi đề xuất, lưu lại, bỏ ẩn được', () async {
    SharedPreferences.setMockInitialValues({});
    AnK.datLai();
    const a = VideoYt(id: 'a0000000001', ten: 'A', kenh: 'K1', kenhUrl: 'https://www.youtube.com/channel/UC1');
    const b = VideoYt(id: 'a0000000002', ten: 'B', kenh: 'K1', kenhUrl: 'https://www.youtube.com/channel/UC1');
    const c = VideoYt(id: 'a0000000003', ten: 'C', kenh: 'K2');
    await AnK.anVideo(a, true);
    expect(AnK.loc([a, b, c]).map((v) => v.id), ['a0000000002', 'a0000000003']);
    await AnK.anKenh(b, true);
    expect(AnK.loc([a, b, c]).map((v) => v.id), ['a0000000003']);
    AnK.datLai();
    await AnK.nap();
    expect(AnK.loc([a, b, c]).map((v) => v.id), ['a0000000003']); // còn sau khi mở lại app
    await AnK.boHet();
    expect(AnK.loc([a, b, c]).length, 3);
  });

  test('KN8 tìm trong kênh: chỉ giữ video đúng kênh (so link, không có link thì so tên)', () {
    const k = KenhYt(url: 'https://www.youtube.com/channel/UC1', ten: 'Kênh Một');
    expect(TimTrongKenh.cuaKenh(const VideoYt(id: 'x', kenhUrl: 'https://m.youtube.com/channel/UC1/'), k), true);
    expect(TimTrongKenh.cuaKenh(const VideoYt(id: 'x', kenhUrl: 'https://www.youtube.com/channel/UC2'), k), false);
    expect(TimTrongKenh.cuaKenh(const VideoYt(id: 'x', kenh: 'kênh một'), k), true);
  });

  test('BT2 BT3 bộ lọc lỗi → tìm lại không lọc; trang đầu được nhớ tạm', () async {
    final cu = goi.length;
    var loiLoc = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c);
      if (c.method != 'ytTimLoc') return null;
      final coLoc = ((c.arguments as Map)['loc'] as Map)['dai'] != 0;
      if (coLoc && loiLoc) return {'loi': 'ParsingException'};
      return {'muc': [{'id': 'aaaaaaaaaa1', 'ten': 'Một'}], 'kenh': [], 'ds': [], 'tiep': null};
    });
    final r = await NguonYt.timLoc('mèo', LocTimK(dai: 2));
    expect(r.loi, '');
    expect(r.ds.length, 1);
    expect(NguonYt.vuaBoLoc, true);
    expect(goi.skip(cu).where((c) => c.method == 'ytTimLoc').length, 2);
    final n = goi.length;
    await NguonYt.timLoc('chó', LocTimK());
    await NguonYt.timLoc('chó', LocTimK());
    expect(goi.skip(n).where((c) => c.method == 'ytTimLoc').length, 1); // lần 2 lấy nhớ tạm
    expect(NguonYt.vuaBoLoc, false);
  });

  test('C9 Đề xuất sạch mặc định TẮT; bật → ẩn Shorts và tiêu đề giật tít', () async {
    SharedPreferences.setMockInitialValues({});
    await DeXuatSach.nap();
    expect(DeXuatSach.bat, false);
    const ds = [
      VideoYt(id: 'a0000000001', ten: 'Bài giảng vật lý'),
      VideoYt(id: 'a0000000002', ten: 'SỐC NẶNG!!! KHÔNG THỂ TIN NỔI', giay: 600),
      VideoYt(id: 'a0000000003', ten: 'Clip ngắn', ngan: true),
    ];
    expect(DeXuatSach.loc(ds).length, 3);
    await DeXuatSach.dat(true);
    expect(DeXuatSach.loc(ds).map((v) => v.id), ['a0000000001']);
    expect((await SharedPreferences.getInstance()).getBool('deXuatSach'), true);
    expect(laGiatTit('Học tiếng Anh mỗi ngày'), false);
  });

  testWidgets('E2 máy nhỏ chữ to: trang chủ và thanh dưới không tràn', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await moTrang(t, co: const Size(320, 640), dem: const EdgeInsets.only(bottom: 24));
    expect(t.takeException(), isNull);
    for (var i = 1; i < 4; i++) {
      await t.tap(find.byKey(Key('theK_$i')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: 'thẻ $i');
    }
  });

  testWidgets('C5a Clip: lấy thẻ Shorts của kênh theo dõi dù kết quả tìm toàn video dài', (t) async {
    SharedPreferences.setMockInitialValues({'kenhTheoDoi': '[{"url":"https://yt/A","ten":"A","anh":""}]'});
    ketQuaTim = [vd('dai00000001', 'Video dài', giay: 3000)];
    await moTrang(t);
    await t.tap(find.byKey(const Key('theK_1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dsClip')), findsOneWidget);
    expect(find.text('Clip s_https://yt/A 0'), findsOneWidget);
    expect(goi.where((c) => c.method == 'ytTheKenh').map((c) => (c.arguments as Map)['ma']), contains('s_https://yt/A'));
  });

  testWidgets('C5b Clip: chưa theo dõi kênh nào → lấy Shorts của kênh trong kết quả tìm; video ≤ 3 phút cũng nhận', (t) async {
    ketQuaTim = [
      {...vd('dai00000001', 'Video dài', giay: 3000), 'kenhUrl': 'https://yt/B'},
      vd('vua00000002', 'Video 2 phút', giay: 120),
    ];
    await moTrang(t);
    await t.tap(find.byKey(const Key('theK_1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dsClip')), findsOneWidget);
    expect(find.text('Video 2 phút'), findsOneWidget);
    expect(goi.where((c) => c.method == 'ytTheKenh').map((c) => (c.arguments as Map)['ma']), contains('s_https://yt/B'));
    expect(find.text('Video dài'), findsNothing);
  });

  testWidgets('C5c Clip trống → báo + Thử lại, hộp đen ghi lý do', (t) async {
    ketQuaTim = [vd('dai00000001', 'Video dài', giay: 3000)];
    await moTrang(t);
    await t.tap(find.byKey(const Key('theK_1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('clipTrong')), findsOneWidget);
    expect(HopDen.dong.any((d) => d.contains('Clip: 0 video ngắn') && d.contains('thời lượng 3000–3000s')), true);
    expect(HopDen.dong.any((d) => d.contains('Clip trống: không có kết quả nào đủ ngắn')), true);
  });

  testWidgets('C5 Clip: lướt dọc, rời thẻ Clip không mở trình phát', (t) async {
    await moTrang(t);
    await t.tap(find.byKey(const Key('theK_1')));
    await t.pumpAndSettle();
    expect(find.byType(ManHinhPhat), findsNothing);
    await t.tap(find.byKey(const Key('theK_0')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('heroK')), findsOneWidget);
  });

  testWidgets('Khôi phục: nút ⋮ ở thẻ video mở menu (Phát tiếp theo, Thêm vào danh sách phát)', (t) async {
    await moTrang(t);
    await t.scrollUntilVisible(find.byKey(const Key('nutMenu_th000000001')), 200, scrollable: find.descendant(of: find.byKey(const Key('dsTrangChuK')), matching: find.byType(Scrollable)).first);
    await t.tap(find.byKey(const Key('nutMenu_th000000001')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('menu_tiep')), findsOneWidget);
    expect(find.byKey(const Key('menu_ds')), findsOneWidget);
    // (1.9.9) menu bỏ qua chạm nền mờ trong 0,25 giây đầu (chạm thứ hai của cú bấm đúp) — chờ như người thật
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await t.tapAt(const Offset(10, 10));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('heroMenu')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('menu_tiep')), findsOneWidget);
  });

  testWidgets('1.9.4 tìm trong kênh (mẫu C): kính lúp → ô tìm, chọn kênh lọc, lọc ngôn ngữ, đóng về như cũ', (t) async {
    SharedPreferences.setMockInitialValues({'kenhTheoDoi': '[{"url":"https://yt/A","ten":"A","anh":""},{"url":"https://yt/B","ten":"B","anh":""}]'});
    TimKenh.xoaNho();
    TimKenh.layKenh = (url) async => url.endsWith('A')
        ? const [VideoYt(id: 'a0000000001', ten: 'Liêu Trai chương 1', kenh: 'A'), VideoYt(id: 'a0000000002', ten: 'Cooking basics', kenh: 'A')]
        : const [VideoYt(id: 'b0000000001', ten: '聊斋 第一集', kenh: 'B')];
    TimKenh.timChung = (q) async => const [];
    await moTrang(t);
    await t.tap(find.byKey(const Key('theK_2')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('timKenhK')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('oTimKenh')), findsOneWidget);
    expect(find.byKey(const Key('hangNnKenh')), findsOneWidget);
    expect(find.byKey(const Key('kqKenh_a0000000001')), findsOneWidget);
    expect(find.byKey(const Key('kqKenh_b0000000001')), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('nnKenh_zh')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('nnKenh_zh')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('kqKenh_a0000000001')), findsNothing);
    expect(find.byKey(const Key('kqKenh_b0000000001')), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('nnKenh_tatCa')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('nnKenh_tatCa')));
    await t.tap(find.byKey(const Key('locKenh_https://yt/A')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('kqKenh_b0000000001')), findsNothing);
    await t.enterText(find.byKey(const Key('oTimKenh')), 'lieu trai');
    await t.pump(const Duration(milliseconds: 600));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('kqKenh_a0000000001')), findsOneWidget);
    expect(find.byKey(const Key('kqKenh_a0000000002')), findsNothing);
    await t.tap(find.byKey(const Key('dongTimKenh')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('oTimKenh')), findsNothing);
    expect(find.byKey(const Key('daiKenh_https://yt/A')), findsOneWidget);
  });

  test('1.9.4 đoán ngôn ngữ theo tên, bỏ dấu khi tìm, nhận đúng kênh', () {
    expect(doanNgonNgu('Liêu Trai chương 1'), 'vi');
    expect(doanNgonNgu('Cooking basics'), 'en');
    expect(doanNgonNgu('聊斋 第一集'), 'zh');
    expect(doanNgonNgu('런닝맨 1화'), 'ko');
    expect(doanNgonNgu('ドラえもん 第1話'), 'ja');
    expect(khopTu('Liêu Trai Chí Dị', 'lieu  DI'), true);
    expect(khopTu('Liêu Trai', 'lieu ma'), false);
    expect(thuocKenh(const VideoYt(id: 'x', kenhUrl: 'https://www.youtube.com/channel/UC123/'), const [KenhYt(url: 'https://youtube.com/channel/UC123')]), true);
    expect(thuocKenh(const VideoYt(id: 'x', kenh: 'Ộp Review'), const [KenhYt(url: 'https://yt/@op', ten: 'Ộp review')]), true);
  });

  testWidgets('1.9.3 nút Ủng hộ cam ở đầu trang Video → mở trang Ủng hộ; có nút sang trang Dịch', (t) async {
    await moTrang(t);
    final n = find.byKey(const Key('nutUngHoK'));
    expect(n, findsOneWidget);
    expect(find.byKey(const Key('sangDich')), findsOneWidget);
    expect(t.getCenter(n).dx < t.getCenter(find.byKey(const Key('nutLoc'))).dx, true);
    expect(t.getCenter(find.byKey(const Key('sangDich'))).dx > t.getCenter(find.byKey(const Key('timK'))).dx, true);
    await t.tap(n);
    await t.pumpAndSettle();
    expect(find.text('Ủng hộ'), findsWidgets);
  });

  testWidgets('Khôi phục: nút Lọc video (ẩn Shorts, độ dài, dịch tiêu đề) và Sổ tay câu', (t) async {
    await moTrang(t);
    await t.tap(find.byKey(const Key('nutLoc')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('locShorts')), findsOneWidget);
    await t.tap(find.byKey(const Key('doDai_3')));
    await t.pumpAndSettle();
    expect(LocVideo.doDai, 3);
    LocVideo.doDai = 0;
    await t.tapAt(const Offset(10, 10));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('theK_3')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('theTaiKhoan')), findsOneWidget); // 1.7.6: ô tài khoản đầu "Của tôi"
    await t.scrollUntilVisible(find.byKey(const Key('luu_soTay')), 300, scrollable: find.descendant(of: find.byKey(const Key('dsCuaToi')), matching: find.byType(Scrollable)).first); // 1.9.0: ô Thư viện làm trang dài hơn
    expect(find.byKey(const Key('luu_soTay')), findsOneWidget);
  });

  testWidgets('CP1–CP4 Clip tự phát: mở thẻ là phát, lướt đổi clip, chạm tạm dừng, hết thì lặp, rời thẻ thì tắt', (t) async {
    PhienPhat.ban.dong();
    taoKhungMacDinh = KhungGoc.taoGoc;
    SharedPreferences.setMockInitialValues({'kenhTheoDoi': '[{"url":"https://yt/A","ten":"A","anh":""}]'});
    ketQuaTim = [vd('dai00000001', 'Video dài', giay: 3000)];
    await moTrang(t);
    await t.tap(find.byKey(const Key('theK_1')));
    await t.pumpAndSettle();
    final pp = PhienPhat.ban;
    final dau = pp.id;
    expect(dau, isNotEmpty, reason: 'mở thẻ Clip là phát luôn');
    expect(pp.clip, isTrue);
    expect(pp.coMini, isFalse, reason: 'đang ở thẻ Clip thì không hiện thanh phát nhỏ');
    final g1 = KhungGoc.cuoiGoc!;
    expect(g1.chayCo, isTrue);
    // CP3 chạm → tạm dừng
    await t.tap(find.byKey(const Key('clipPhat')));
    await t.pumpAndSettle();
    expect(g1.chayCo, isFalse);
    expect(find.byKey(const Key('clipDung')), findsOneWidget);
    // CP2 hết → lặp lại từ đầu
    g1.het = true;
    g1.vt.add(59000);
    await t.pump();
    expect(g1.daTua.last, 0);
    expect(pp.id, dau);
    // CP6 thanh tiến độ clip có giờ, kéo để tua
    expect(find.byKey(const Key('thanhClip')), findsOneWidget);
    expect(find.byKey(const Key('gioClip')), findsOneWidget);
    // CP7 tên kênh chạm được (thẻ Shorts của kênh không kèm link → điền từ kênh)
    expect(t.widget<InkWell>(find.byKey(Key('clipKenh_$dau'))).onTap, isNotNull);
    // mục 10: giữ tay → 2x, thả → về tốc độ cũ
    final giu = await t.startGesture(t.getCenter(find.byKey(const Key('clipPhat'))));
    await t.pump(const Duration(milliseconds: 700));
    expect(g1.toc, 2);
    expect(find.byKey(const Key('clip2x')), findsOneWidget);
    await giu.up();
    await t.pumpAndSettle();
    expect(g1.toc, PhienPhat.ban.tocDo);
    expect(find.byKey(const Key('clip2x')), findsNothing);
    // mục 9: không chữ → ẩn thanh, tên; nút hiện chữ đưa về
    await t.tap(find.byKey(Key('clipKhongChu_$dau')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('thanhClip')), findsNothing);
    expect(find.byKey(Key('clipKenh_$dau')), findsNothing);
    await t.tap(find.byKey(const Key('clipHienChu')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('thanhClip')), findsOneWidget);
    // CP1 lướt lên → clip sau
    await t.drag(find.byKey(const Key('dsClip')), const Offset(0, -700));
    await t.pumpAndSettle();
    expect(pp.id, isNot(dau));
    expect(g1.daDong, isTrue, reason: 'mỗi lúc chỉ một clip');
    // CP4 rời thẻ → tắt, không thanh nhỏ, không lịch sử
    await t.tap(find.byKey(const Key('theK_0')));
    await t.pumpAndSettle();
    expect(pp.khung, isNull);
    expect(pp.clip, isFalse);
    expect(find.byKey(const Key('thanhPhatNho')), findsNothing);
    expect(await LichSu.doc(), isEmpty);
    taoKhungMacDinh = KhungGia.tao;
  });

  testWidgets('T1 mạng treo: phần trong máy hiện ngay, 25 giây sau thôi chờ → báo + Thử lại, hộp đen ghi lý do', (t) async {
    treoMang = true;
    await LichSu.ghi(const VideoYt(id: 'aaaaaaaaaa1', ten: 'Đang xem dở', giay: 600), 60000);
    t.view.physicalSize = const Size(392, 850) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: ManHinhYoutube()));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('hangXemTiep')), findsOneWidget, reason: 'không phải chờ mạng');
    expect(find.byKey(const Key('timK')), findsOneWidget, reason: 'vẫn tìm kiếm được trong lúc chờ');
    await t.pump(const Duration(seconds: 16));
    await t.pump();
    expect(HopDen.dong.any((d) => d.contains('thịnh hành quá 15 giây')), true);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    treoMang = false;
  });

  testWidgets('BN1 BN2 có danh sách lần trước → hiện ngay dù mạng treo; quá giờ chỉ báo nhỏ, giữ danh sách', (t) async {
    await moTrang(t); // lần 1: mạng tốt → lưu tạm
    await t.pumpWidget(const SizedBox());
    treoMang = true;
    await t.pumpWidget(const MaterialApp(home: ManHinhYoutube()));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('heroK')), findsOneWidget, reason: 'video nổi bật lần trước hiện ngay');
    expect(find.byKey(const Key('dangLamMoi')), findsOneWidget);
    await t.pump(const Duration(seconds: 16));
    await t.pump();
    expect(find.byKey(const Key('heroK')), findsOneWidget, reason: 'giữ danh sách cũ');
    expect(find.byKey(const Key('chuaLamMoi')), findsOneWidget);
    treoMang = false;
  });
}
