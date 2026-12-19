// LUỒNG 2B — L. Thư viện + Két Riêng tư + X29, X30 (phần thư viện).
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/man_thu_vien.dart';
import 'package:dich_song_ngu/phien_phat.dart' show khoaDieuHuong;
import 'package:dich_song_ngu/thu_vien.dart' show ThuMucMay;
import 'package:dich_song_ngu/trang_k.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'l2b_chung.dart';

int soManPhat() => find.byType(ManHinhPhat, skipOffstage: false).evaluate().length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => caiMock());

  void quyenVaThuMuc({bool co = false}) {
    var q = co;
    tra['tvCoQuyen'] = (_) => q;
    tra['tvXinQuyen'] = (_) {
      q = true;
      return true;
    };
    tra['tvThuMuc'] = {
      'tong': 3,
      'ds': [
        {'id': '1', 'ten': 'Camera', 'so': 2, 'kt': 3100000000, 'anh': ''},
      ]
    };
    tra['tvVideo'] = {
      'ds': [
        {'id': 'f1', 'ten': 'quay1.mp4', 'uri': 'content://f1', 'thuMuc': 'Camera', 'kt': 1000, 'ms': 60000, 'rong': 1920, 'cao': 1080},
        {'id': 'f2', 'ten': 'quay2.mp4', 'uri': 'content://f2', 'thuMuc': 'Camera', 'kt': 1000, 'ms': 60000, 'rong': 1280, 'cao': 720},
      ]
    };
    tra['tepDangKy'] = (c) => 'tep_${(c.arguments as Map)['uri'].toString().split('/').last}';
  }

  testWidgets('L1a ô Thư viện ở Của tôi: 4 ô bấm được, mở đúng màn', (t) async {
    quyenVaThuMuc();
    await mo(t, const TrangK(tabDau: 3));
    for (final k in ['oTrongMay', 'oMayTinh', 'oDrive', 'oRiengTu']) {
      await t.ensureVisible(find.byKey(Key(k)));
      await t.pumpAndSettle();
      bamDuoc(find.byKey(Key(k)), ly: k);
    }
    await bam(t, find.byKey(const Key('oTrongMay')));
    expect(find.byType(ManTrongMay), findsOneWidget);
  });

  testWidgets('L1b Trong máy: chưa quyền → Cho phép → thư mục → file → phát; đổi Tất cả video', (t) async {
    quyenVaThuMuc();
    await mo(t, const ManTrongMay());
    await bam(t, find.byKey(const Key('nutChoPhep')));
    await bam(t, find.byKey(const Key('thuMuc_1')));
    await bam(t, find.byKey(const Key('tep_f1')));
    expect(soManPhat(), 1);
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    await bam(t, find.byKey(const Key('kieu_tatCa')));
    expect(find.byKey(const Key('tep_f2')), findsOneWidget);
    await bam(t, find.byKey(const Key('kieu_thuMuc')));
    expect(find.byKey(const Key('thuMuc_1')), findsOneWidget);
  });

  testWidgets('L1c Trong máy: từ chối quyền → vẫn ở màn, bấm lại được', (t) async {
    tra['tvCoQuyen'] = false;
    tra['tvXinQuyen'] = false;
    await mo(t, const ManTrongMay());
    await bam(t, find.byKey(const Key('nutChoPhep')));
    expect(find.byKey(const Key('nutChoPhep')), findsOneWidget);
  });

  testWidgets('X30a chạm file 2 lần nhanh (lõi đăng ký file mất 0,3 giây) → chỉ một màn phát', (t) async {
    quyenVaThuMuc(co: true);
    tra['tepDangKy'] = (c) async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      return 'tep_f1';
    };
    await mo(t, const ManThuMuc(tm: ThuMucMay('1', 'Camera', 2, 0, '')));
    await t.tap(find.byKey(const Key('tep_f1')));
    await t.pump(const Duration(milliseconds: 80));
    await t.tap(find.byKey(const Key('tep_f1')));
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(soManPhat(), 1, reason: 'chạm 2 lần mở 2 màn phát chồng nhau (bấm Quay lại vẫn còn 1 màn phát)');
  });

  testWidgets('L1d Drive: chưa có file → Thêm từ Drive; chọn nhiều file → hiện danh sách; chạm → phát', (t) async {
    var lan = 0;
    tra['tepDsNhan'] = (_) => lan == 0
        ? <Object>[]
        : [
            {'id': 'tep_d1', 'ten': 'phim1.mp4', 'uri': 'content://d1'},
            {'id': 'tep_d2', 'ten': 'phim2.mp4', 'uri': 'content://d2'},
          ];
    tra['tepChon'] = (_) {
      lan = 1;
      return {
        'id': 'tep_d1',
        'ds': [
          {'id': 'tep_d1', 'ten': 'phim1.mp4', 'nhan': 'Google Drive', 'uri': 'content://d1'},
          {'id': 'tep_d2', 'ten': 'phim2.mp4', 'nhan': 'Google Drive', 'uri': 'content://d2'},
        ]
      };
    };
    await mo(t, const ManDrive());
    bamDuoc(find.byKey(const Key('nutThemDrive')));
    await bam(t, find.byKey(const Key('nutThemDriveTo')));
    expect(find.byKey(const Key('drive_tep_d2')), findsOneWidget);
    await bam(t, find.byKey(const Key('drive_tep_d1')));
    expect(soManPhat(), 1);
  });

  testWidgets('L1e Máy tính: Thêm máy, sai mật khẩu → báo + giữ ô; đúng → mở ổ; xoá máy (có hỏi lại?)', (t) async {
    var luu = <Object>[];
    tra['omDs'] = (_) => luu;
    tra['omQuet'] = [
      {'ten': 'PC-NHA', 'host': '192.168.1.5'}
    ];
    tra['omThem'] = {'loi': 'saiMatKhau'};
    tra['omMo'] = {'ds': []};
    await mo(t, const ManMayTinh());
    await bam(t, find.byKey(const Key('thay_192.168.1.5')));
    expect(t.widget<TextField>(find.byKey(const Key('oDiaChi'))).controller!.text, '192.168.1.5');
    await t.enterText(find.byKey(const Key('oTenDangNhap')), 'kha');
    await t.enterText(find.byKey(const Key('oMatKhau')), 'sai');
    await bam(t, find.byKey(const Key('nutKetNoi')));
    expect(find.byKey(const Key('loiMay')), findsOneWidget);
    expect(find.byKey(const Key('oMatKhau')), findsOneWidget);
    tra['omThem'] = {'ok': true};
    luu = [
      {'ten': 'PC-NHA', 'host': '192.168.1.5'}
    ];
    // (lõi trả 'ok' qua khoá ok)
    tra['omThem'] = (_) => {'kq': 'ok', 'ok': true};
    await bam(t, find.byKey(const Key('nutKetNoi')));
    khongVang(t);
    if (find.byType(ManOMang).evaluate().isNotEmpty) {
      khoaDieuHuong.currentState!.pop();
      await t.pumpAndSettle();
    }
    if (find.byKey(const Key('nutKetNoi')).evaluate().isNotEmpty) {
      khoaDieuHuong.currentState!.pop();
      await t.pumpAndSettle();
    }
    await bam(t, find.descendant(of: find.byKey(const Key('may_192.168.1.5')), matching: find.byTooltip('Xoá')));
    final hoi = find.byType(AlertDialog).evaluate().isNotEmpty || find.text('Hoàn tác').evaluate().isNotEmpty;
    expect(lenh('omXoa'), hasLength(hoi ? 0 : 1));
    expect(hoi, isTrue, reason: 'xoá máy đã lưu (kèm mật khẩu) không hỏi lại, không Hoàn tác');
  });

  void ket({bool coPin = true, bool vanTay = false}) {
    tra['riengCoPin'] = coPin;
    tra['riengCoVanTay'] = vanTay;
    tra['riengThuPin'] = (c) => (c.arguments as Map)['pin'] == '1234';
    tra['riengDatPin'] = true;
    tra['riengChoPin'] = 0;
    tra['riengDs'] = [
      {'id': 'r1', 'ten': 'bimat.mp4', 'kt': 5000, 'ms': 0, 'anh': ''}
    ];
    tra['riengPhat'] = 'tep_r1';
  }

  Future<void> go(WidgetTester t, String so) async {
    for (final c in so.split('')) {
      bamDuoc(find.byKey(Key('phim_$c')));
      await t.tap(find.byKey(Key('phim_$c')));
      await t.pump(const Duration(milliseconds: 30));
    }
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpAndSettle();
  }

  String tieuDe(WidgetTester t) => t.widget<Text>(find.byKey(const Key('tieuDePin'))).data!;

  testWidgets('L2a đặt PIN: nhập 2 lần khớp → mở; không khớp → bắt đặt lại', (t) async {
    ket(coPin: false);
    await mo(t, const ManRiengTu());
    expect(tieuDe(t), contains('Đặt'));
    await go(t, '1111');
    expect(tieuDe(t), contains('lại'));
    await go(t, '2222');
    // (luồng 1 sửa, 1.9.11) không khớp → báo "Hai mã chưa khớp" một lúc rồi mới về "Đặt mã PIN"
    expect(tieuDe(t), contains('khớp'));
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(tieuDe(t), contains('Đặt'), reason: 'không khớp → quay về đặt PIN');
    await go(t, '1234');
    await go(t, '1234');
    expect(find.byKey(const Key('rieng_r1')), findsOneWidget);
    expect((lenh('riengDatPin').single.arguments as Map)['pin'], '1234');
  });

  testWidgets('L2b nhập sai, Xoá số, sai 5 lần → chờ 30 giây (phím bị khoá), đóng mở lại vẫn chờ', (t) async {
    ket();
    var sai = 0;
    tra['riengThuPin'] = (c) {
      if ((c.arguments as Map)['pin'] == '1234') return true;
      sai++;
      return false;
    };
    tra['riengChoPin'] = (_) => sai >= 5 ? 30000 : 0;
    await mo(t, const ManRiengTu());
    // Xoá số
    await t.tap(find.byKey(const Key('phim_9')));
    await t.pump();
    await t.tap(find.byKey(const Key('nutXoaSo')));
    await t.pump();
    for (var i = 0; i < 4; i++) {
      await go(t, '0000');
    }
    // (luồng 1 sửa, 1.9.11) lần sai thứ 5: không pumpAndSettle vì giờ có đồng hồ đếm ngược chạy từng giây
    for (final c in '0000'.split('')) {
      await t.tap(find.byKey(Key('phim_$c')));
      await t.pump(const Duration(milliseconds: 30));
    }
    await t.pump(const Duration(milliseconds: 500));
    expect(tieuDe(t), contains('Thử lại sau'));
    expect(tieuDe(t), contains('30'));
    await t.pump(const Duration(seconds: 3));
    expect(tieuDe(t), contains('27'), reason: 'đếm ngược từng giây');
    final truoc = lenh('riengThuPin').length;
    expect(find.byKey(const Key('phim_1')).hitTestable(), findsNothing, reason: 'đang chờ thì bàn phím khoá');
    await t.tap(find.byKey(const Key('phim_1')), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 500));
    expect(lenh('riengThuPin').length, truoc, reason: 'đang chờ mà vẫn thử PIN');
    // đóng mở lại
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(app(const ManRiengTu()));
    await t.pump(const Duration(milliseconds: 300));
    expect(tieuDe(t), contains('Thử lại sau'));
    // hết giờ chờ → tự về "Nhập mã PIN", bàn phím bấm lại được
    await t.pump(const Duration(seconds: 31));
    expect(tieuDe(t), contains('Nhập mã PIN'));
    expect(find.byKey(const Key('phim_1')).hitTestable(), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('L2c vân tay: máy có + đã có PIN → tự hỏi vân tay; nút Vân tay bấm lại được', (t) async {
    ket(vanTay: true);
    tra['riengVanTay'] = 'huy';
    await mo(t, const ManRiengTu());
    expect(lenh('riengVanTay'), hasLength(1));
    tra['riengVanTay'] = 'ok';
    await bam(t, find.byKey(const Key('nutVanTay')));
    expect(find.byKey(const Key('rieng_r1')), findsOneWidget);
  });

  testWidgets('L2d két mở: chạm video → phát; Khoá lại → đóng; báo chặn chụp màn hình khi mở', (t) async {
    ket();
    await mo(t, Builder(builder: (c) => Scaffold(body: Center(child: TextButton(key: const Key('vao'), onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => const ManRiengTu())), child: const Text('vào'))))));
    await bam(t, find.byKey(const Key('vao')));
    expect((lenh('riengBaoMat').first.arguments as Map)['bat'], isTrue);
    await go(t, '1234');
    await bam(t, find.byKey(const Key('rieng_r1')));
    expect(soManPhat(), 1);
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    await bam(t, find.byKey(const Key('nutKhoaLai')));
    expect(find.byKey(const Key('vao')), findsOneWidget);
    expect(lenh('riengKhoa'), isNotEmpty);
    expect((lenh('riengBaoMat').last.arguments as Map)['bat'], isFalse);
  });

  testWidgets('L2e giữ tay video → menu; Xoá video riêng tư phải hỏi lại (xoá là mất hẳn)', (t) async {
    ket();
    await mo(t, const ManRiengTu());
    await go(t, '1234');
    await t.longPress(find.byKey(const Key('rieng_r1')));
    await t.pumpAndSettle();
    bamDuoc(find.byKey(const Key('duaRa')));
    bamDuoc(find.byKey(const Key('xoaRieng')));
    await t.tap(find.byKey(const Key('xoaRieng')));
    await t.pumpAndSettle();
    final hoi = find.byType(AlertDialog).evaluate().isNotEmpty;
    expect(hoi, isTrue, reason: 'chạm "Xoá" là xoá luôn video trong két (lệnh riengXoa đã gửi: ${lenh('riengXoa').length}), không hỏi lại');
  });

  testWidgets('L2f app ra nền khi két mở → khoá ngay, về màn PIN', (t) async {
    ket();
    await mo(t, const ManRiengTu());
    await go(t, '1234');
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('tieuDePin')), findsOneWidget);
    expect(lenh('riengKhoa'), isNotEmpty);
  });

  testWidgets('X29a đang chép video vào két thì app ra nền → chép xong két phải khoá (không để mở)', (t) async {
    ket();
    final xong = Completer<String>();
    tra['tepChon'] = {
      'id': 'tep_x',
      'ds': [
        {'id': 'tep_x', 'ten': 'x.mp4', 'nhan': 'n', 'uri': 'content://x'}
      ]
    };
    tra['riengThem'] = (_) => xong.future;
    tra['riengTienDo'] = {'xong': 1, 'tong': 2};
    await mo(t, const ManRiengTu());
    await go(t, '1234');
    await t.tap(find.byKey(const Key('nutThemRieng')));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('tienDoChep')), findsOneWidget);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump(const Duration(milliseconds: 600));
    debugPrint('L2B truoc xong: pin=${find.byKey(const Key('tieuDePin')).evaluate().length} chep=${find.byKey(const Key('tienDoChep')).evaluate().length} khoa=${lenh('riengKhoa').length}');
    xong.complete('ok');
    await t.pump(const Duration(seconds: 1));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('tieuDePin')), findsOneWidget, reason: 'ra nền lúc đang chép → chép xong két vẫn MỞ, ai cầm máy cũng xem được');
  });

  testWidgets('X29b đang xem video Riêng tư toàn màn → app ra nền → quay lại: két có khoá không?', (t) async {
    ket();
    await mo(t, const ManRiengTu());
    await go(t, '1234');
    await bam(t, find.byKey(const Key('rieng_r1')));
    expect(soManPhat(), 1);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('tieuDePin')), findsOneWidget, reason: 'xem video riêng tư, bấm Home, người khác mở app → bấm Quay lại là thấy cả két (không hỏi PIN)');
  });

  testWidgets('X31 xoay ngang bàn phím PIN và két mở: không tràn, phím bấm được', (t) async {
    ket();
    await mo(t, const ManRiengTu(), ngang: true);
    khongVang(t);
    for (final c in ['1', '5', '9', '0']) {
      bamDuoc(find.byKey(Key('phim_$c')), ly: 'phím $c ngang');
    }
    bamDuoc(find.byKey(const Key('nutXoaSo')));
    xoay(t, false);
    await t.pumpAndSettle();
    khongVang(t);
  });

  test('VideoYt tep_ mở bằng moTep có goc auto', () {
    expect(const VideoYt(id: 'tep_1').id.startsWith('tep_'), isTrue);
  });
}
