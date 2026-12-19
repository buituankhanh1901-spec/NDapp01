import 'dart:async';
// 1.9.0: thư viện (TL1–TL6), màn phát với file và TV (P1–P5).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/k_dich_vu.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/man_thu_vien.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/thu_vien.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'trang_xem_k_test.dart' show KhungNet;
import 'trinh_phat_test.dart' show KhungGia, pdGia;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final goi = <MethodCall>[];
  final tra = <String, Object?>{};

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    goi.clear();
    tra.clear();
    CoDoNet.chon.value = 0;
    DongCo.dangThuNho.value = false;
    AiK.goi = (ts) async => {'kq': ''};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c);
      if (tra.containsKey(c.method)) {
        final v = tra[c.method];
        return v is Function ? v(c) : v;
      }
      return null;
    });
  });

  Future<void> bam(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  test('cỡ file, độ nét', () {
    expect(coTep(4100000000), '4,1 GB');
    expect(coTep(640000000), '640 MB');
    expect(doNetTep(1920, 1080), '1080p');
    expect(doNetTep(3840, 2160), '4K');
    expect(doNetTep(0, 0), '');
  });

  test('TL4 sai 5 lần → chờ 30 giây', () {
    final l = LuotPin();
    for (var i = 0; i < 4; i++) {
      l.baoSai();
    }
    expect(l.dangCho, isFalse);
    l.baoSai();
    expect(l.dangCho, isTrue);
  });

  Future<void> moMan(WidgetTester t, Widget w) async {
    t.view.physicalSize = const Size(392, 860) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: w));
    await t.pumpAndSettle();
  }

  testWidgets('TL1 Trong máy: chưa có quyền → Cho phép → hiện thư mục', (t) async {
    var co = false;
    tra['tvCoQuyen'] = (MethodCall _) => co;
    tra['tvXinQuyen'] = (MethodCall _) {
      co = true;
      return true;
    };
    tra['tvThuMuc'] = {
      'tong': 3,
      'ds': [
        {'id': '1', 'ten': 'Camera', 'so': 2, 'kt': 3100000000, 'anh': ''},
        {'id': '2', 'ten': 'Phim', 'so': 1, 'kt': 4100000000, 'anh': ''},
      ]
    };
    await moMan(t, const ManTrongMay());
    expect(find.byKey(const Key('nutChoPhep')), findsOneWidget);
    await bam(t, find.byKey(const Key('nutChoPhep')));
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('2 video · 3,1 GB'), findsOneWidget);
  });

  testWidgets('TL4 Riêng tư: đặt PIN 2 lần khớp → mở; rời màn → khoá', (t) async {
    tra['riengCoPin'] = false;
    tra['riengCoVanTay'] = false;
    tra['riengDatPin'] = true;
    tra['riengDs'] = [
      {'id': 'a', 'ten': 'phim.mkv', 'kt': 2200000000, 'ms': 4542000, 'anh': ''}
    ];
    await moMan(t, const ManRiengTu());
    expect(find.text('Đặt mã PIN'), findsOneWidget);
    expect(find.byKey(const Key('nutVanTay')), findsNothing);
    for (final k in '1234'.split('')) {
      await t.tap(find.byKey(Key('phim_$k')));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(find.text('Nhập lại mã PIN'), findsOneWidget);
    for (final k in '1234'.split('')) {
      await t.tap(find.byKey(Key('phim_$k')));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(goi.where((c) => c.method == 'riengDatPin').single.arguments, {'pin': '1234'});
    expect(find.text('phim.mkv'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    expect(goi.any((c) => c.method == 'riengKhoa'), isTrue);
  });

  Future<void> moKetTrenTrangKhac(WidgetTester t) async {
    tra['riengCoPin'] = false;
    tra['riengCoVanTay'] = false;
    tra['riengDatPin'] = true;
    tra.putIfAbsent('riengDs', () => const []);
    t.view.physicalSize = const Size(392, 860) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) => Scaffold(body: Center(child: TextButton(key: const Key('moKet'), onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => const ManRiengTu())), child: const Text('Thư viện')))))));
    await t.tap(find.byKey(const Key('moKet')));
    await t.pumpAndSettle();
    for (final k in '12341234'.split('')) {
      await t.tap(find.byKey(Key('phim_$k')));
      await t.pump();
      await t.pumpAndSettle();
    }
    expect(find.byKey(const Key('nutThemRieng')), findsOneWidget);
    expect(goi.any((c) => c.method == 'riengBaoMat' && (c.arguments as Map)['bat'] == true), isTrue);
  }

  testWidgets('1.9.7 T1 két đang mở, app ra nền → khoá ngay, mở lại app thấy màn nhập PIN', (t) async {
    await moKetTrenTrangKhac(t);
    tra['riengCoPin'] = true;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    expect(goi.any((c) => c.method == 'riengKhoa'), isTrue); // khoá ngay, không chờ khung hình
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('nutThemRieng')), findsNothing);
    expect(find.text('Nhập mã PIN'), findsOneWidget);
  });

  testWidgets('1.9.7 T1 đang mở bảng menu trên két, app ra nền → vẫn khoá, đóng bảng, không làm lệnh trong bảng', (t) async {
    tra['riengDs'] = [
      {'id': 'a', 'ten': 'phim.mkv', 'kt': 2200000000, 'ms': 4542000, 'anh': ''}
    ];
    await moKetTrenTrangKhac(t);
    tra['riengCoPin'] = true;
    await t.longPress(find.byKey(const Key('rieng_a')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('xoaRieng')), findsOneWidget);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    expect(goi.any((c) => c.method == 'riengKhoa'), isTrue);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('xoaRieng')), findsNothing);
    expect(find.text('Nhập mã PIN'), findsOneWidget);
    expect(goi.any((c) => c.method == 'riengXoa'), isFalse);
  });

  testWidgets('1.9.7 T1 đang mở trình chọn file để thêm video → ra nền KHÔNG khoá két', (t) async {
    await moKetTrenTrangKhac(t);
    final cho = Completer<Object?>();
    tra['tepChon'] = (MethodCall _) => cho.future;
    await t.tap(find.byKey(const Key('nutThemRieng')));
    await t.pump();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump();
    expect(find.byKey(const Key('nutThemRieng')), findsOneWidget);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    cho.complete(null);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('nutThemRieng')), findsOneWidget);
    expect(goi.any((c) => c.method == 'riengKhoa'), isFalse);
  });

  testWidgets('TL4 Riêng tư: sai PIN → chấm đỏ, xoá lại để nhập', (t) async {
    tra['riengCoPin'] = true;
    tra['riengCoVanTay'] = false;
    tra['riengThuPin'] = false;
    await moMan(t, const ManRiengTu());
    expect(find.text('Nhập mã PIN'), findsOneWidget);
    for (final k in '9999'.split('')) {
      await t.tap(find.byKey(Key('phim_$k')));
      await t.pump();
    }
    await t.pumpAndSettle();
    // 1.9.11: sai → tiêu đề báo "Mã chưa đúng" một lúc rồi về "Nhập mã PIN"
    expect(find.text('Mã chưa đúng'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(find.text('Nhập mã PIN'), findsOneWidget);
    expect(find.byKey(const Key('nutThemRieng')), findsNothing);
  });

  testWidgets('TL3 ổ mạng: sai mật khẩu → báo, giữ ô nhập', (t) async {
    tra['omDs'] = <Object>[];
    tra['omQuet'] = [
      {'host': '192.168.1.31', 'ten': 'DESKTOP-KHANH'}
    ];
    tra['omThem'] = {'loi': 'saiMatKhau'};
    await moMan(t, const ManMayTinh());
    expect(find.text('DESKTOP-KHANH'), findsOneWidget);
    await bam(t, find.byKey(const Key('thay_192.168.1.31')));
    expect(find.byKey(const Key('oDiaChi')), findsOneWidget);
    await t.enterText(find.byKey(const Key('oTenDangNhap')), 'khanh');
    await t.enterText(find.byKey(const Key('oMatKhau')), 'sai');
    await bam(t, find.byKey(const Key('nutKetNoi')));
    expect(find.byKey(const Key('loiMay')), findsOneWidget);
    expect(find.byKey(const Key('oDiaChi')), findsOneWidget);
  });

  Future<void> moFile(WidgetTester t) async {
    PhienPhat.ban.dong();
    t.view.physicalSize = const Size(392, 1400) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        home: ManHinhPhat(
            pd: const PhuDeVideo(id: 'tep_0123456789abcdef', ten: 'phim.mkv', ma: 'auto'),
            video: const VideoYt(id: 'tep_0123456789abcdef', ten: 'phim.mkv', kenh: 'Trong máy · Phim'),
            taoKhung: KhungNet.tao)));
    await t.pumpAndSettle();
  }

  testWidgets('P1 P2 file: không gọi máy chủ video; Dịch thiếu khoá → báo', (t) async {
    await moFile(t);
    expect(goi.any((c) => c.method == 'ytThongTin' || c.method == 'layPhuDeYoutube'), isFalse);
    expect(find.byKey(const Key('nutTaiK')), findsNothing);
    expect(find.byKey(const Key('nutChiaSeK')), findsNothing);
    await bam(t, find.byKey(const Key('nutDich')));
    expect(find.textContaining('khoá Groq'), findsOneWidget);
    expect(goi.any((c) => c.method == 'tepDich'), isFalse);
  });

  testWidgets('P3 P4 phát lên TV: chọn TV → phủ tên TV, Ngắt TV → về máy', (t) async {
    tra['tvDs'] = [
      {'ma': 'cast:10.0.0.9', 'ten': 'Phòng khách', 'loai': 'cast'}
    ];
    tra['tvPhat'] = 'ok';
    tra['tvTrangThai'] = {'dang': true, 'ms': 12000, 'chay': true, 'tong': 60000};
    await moFile(t);
    if (find.byKey(const Key('nutTv')).hitTestable().evaluate().isEmpty) {
      await t.tapAt(t.getCenter(find.byKey(const ValueKey('khungVideo'))));
      await t.pump(const Duration(milliseconds: 400));
    }
    await t.tap(find.byKey(const Key('nutTv')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 800));
    await t.pump();
    expect(find.text('Phòng khách'), findsOneWidget);
    await t.tap(find.byKey(const Key('tv_cast:10.0.0.9')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    final p = goi.lastWhere((c) => c.method == 'tvPhat').arguments as Map;
    expect((p['ma'], p['id'], p['phuDe']), ('cast:10.0.0.9', 'tep_0123456789abcdef', true));
    expect(find.byKey(const Key('lopTv')), findsOneWidget);
    expect(find.textContaining('Phòng khách  ·  '), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    await t.ensureVisible(find.byKey(const Key('nutNgatTv')));
    await t.pump();
    await t.tap(find.byKey(const Key('nutNgatTv')));
    await t.pump();
    expect(goi.any((c) => c.method == 'tvNgat'), isTrue);
    expect(find.byKey(const Key('lopTv')), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('P5 bánh răng: Giải mã 3 lựa chọn, Ưu tiên HDR, khả năng máy', (t) async {
    tra['pgKhaNang'] = {'hdr10': true, 'hlg': true, 'dv': false, 'dts': false, 'atmos': true};
    await moFile(t);
    for (var i = 0; i < 3 && find.byKey(const Key('ccHdr')).evaluate().isEmpty; i++) {
      if (find.byKey(const Key('nutCaiDat')).hitTestable().evaluate().isEmpty) {
        await t.tapAt(t.getCenter(find.byKey(const ValueKey('khungVideo'))));
        await t.pump(const Duration(milliseconds: 400));
        continue;
      }
      await t.tap(find.byKey(const Key('nutCaiDat')));
      await t.pumpAndSettle();
    }
    for (final k in ['giaiMa_tu', 'giaiMa_cung', 'giaiMa_mem', 'ccHdr']) {
      expect(find.byKey(Key(k)), findsOneWidget, reason: k);
    }
    await bam(t, find.byKey(const Key('giaiMa_mem')));
    expect(PhienPhat.ban.giaiMa, 'mem');
    expect(goi.any((c) => c.method == 'pgGiaiMa' && (c.arguments as Map)['che'] == 'mem'), isTrue);
    await PhienPhat.ban.datGiaiMa('tu');
  });

  // ---------- 1.9.1 ----------
  testWidgets('Drive: chưa có file → nút Thêm từ Drive; chọn nhiều file → hiện danh sách', (t) async {
    var lan = 0;
    tra['tepDsNhan'] = (MethodCall _) => lan == 0
        ? <Object>[]
        : [
            {'id': 'tep_a', 'ten': 'a.mp4', 'uri': 'content://drive/a', 'luc': 2},
            {'id': 'tep_b', 'ten': 'b.mkv', 'uri': 'content://drive/b', 'luc': 1},
          ];
    tra['tepChon'] = (MethodCall _) {
      lan = 1;
      return {
        'id': 'tep_a', 'ten': 'a.mp4', 'nhan': 'Google Drive', 'uri': 'content://drive/a',
        'ds': [
          {'id': 'tep_a', 'ten': 'a.mp4', 'nhan': 'Google Drive', 'uri': 'content://drive/a'},
          {'id': 'tep_b', 'ten': 'b.mkv', 'nhan': 'Google Drive', 'uri': 'content://drive/b'},
        ]
      };
    };
    await moMan(t, const ManDrive());
    await bam(t, find.byKey(const Key('nutThemDriveTo')));
    expect(find.text('a.mp4'), findsOneWidget);
    expect(find.text('b.mkv'), findsOneWidget);
    expect(ThuVienApi.uriCua['tep_b'], 'content://drive/b');
  });

  testWidgets('Phụ đề trên hình ở màn dọc: bật trong bánh răng → hiện, vuốt ngang nhảy câu', (t) async {
    PhienPhat.ban.dong();
    t.view.physicalSize = const Size(392, 1400) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pdGia(5), video: const VideoYt(id: 'GJLlxj_dtq8', ten: 'Video thử', kenh: 'Kênh'), taoKhung: KhungNet.tao)));
    await t.pumpAndSettle();
    KhungGia.cuoi!.vt.add(10500);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('cuChiPhuDeDoc')), findsNothing);
    await PhienPhat.ban.datPdTrenHinh(true);
    await t.pump();
    for (var i = 0; i < 3 && find.byKey(const Key('cuChiPhuDeDoc')).evaluate().isEmpty; i++) {
      await t.tapAt(t.getTopRight(find.byKey(const ValueKey('khungVideo'))) + Offset(-20, t.getSize(find.byKey(const ValueKey('khungVideo'))).height * 0.45)); // ẩn nút → hiện phụ đề trên hình
      await t.pump(const Duration(milliseconds: 600));
    }
    expect(find.byKey(const Key('cuChiPhuDeDoc')), findsOneWidget);
    await t.fling(find.byKey(const Key('cuChiPhuDeDoc')), const Offset(-200, 0), 1500);
    await t.pump();
    expect(KhungGia.cuoi!.daTua.last, 14000);
    await t.pump(const Duration(seconds: 1));
    await PhienPhat.ban.datPdTrenHinh(false);
  });
}
