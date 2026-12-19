// 1.7.6: ô tài khoản (chưa đăng nhập → hộp nhắc → đăng nhập; đã đăng nhập → đổi chế độ, đăng xuất)
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/tai_khoan.dart';
import 'package:dich_song_ngu/the_tai_khoan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final goi = <String>[];
  var kqDangNhap = 'ok';

  setUp(() {
    goi.clear();
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c.method);
      switch (c.method) {
        case 'tkDangNhap':
          return kqDangNhap;
        case 'tkThongTin':
          return {'ok': true, 'ten': 'Khánh phụ', 'email': 'khanhphu.app@gmail.com'};
        case 'tkKenh':
          return [
            {'id': 'UCabc', 'ten': 'Kênh A', 'anh': ''},
            {'id': 'UCdef', 'ten': 'Kênh B', 'anh': ''},
          ];
        default:
          return true;
      }
    });
  });

  Widget app() => const MaterialApp(home: Scaffold(body: TheTaiKhoan()));

  testWidgets('TA đăng nhập: hộp nhắc tài khoản phụ → Tiếp tục → hiện tên, email, mặc định Khi bị chặn', (t) async {
    await TaiKhoan.ban.dangXuat();
    await t.pumpWidget(app());
    expect(find.text('Chưa đăng nhập'), findsOneWidget);
    await t.tap(find.byKey(const Key('nutDangNhapGoogle')));
    await t.pumpAndSettle();
    expect(find.text('Nên dùng tài khoản Google phụ'), findsOneWidget);
    await t.tap(find.byKey(const Key('nutTkTiepTuc')));
    await t.pumpAndSettle();
    expect(find.text('Khánh phụ'), findsOneWidget);
    expect(find.text('khanhphu.app@gmail.com'), findsOneWidget);
    expect(TaiKhoan.ban.cheDo, CheDoTk.khiBiChan);
    expect(goi, containsAllInOrder(['tkDangNhap', 'tkCheDo', 'tkThongTin']));
  });

  testWidgets('TA huỷ ở hộp nhắc → không mở trang đăng nhập', (t) async {
    await TaiKhoan.ban.dangXuat();
    await t.pumpWidget(app());
    await t.tap(find.byKey(const Key('nutDangNhapGoogle')));
    await t.pumpAndSettle();
    await t.tap(find.text('Huỷ'));
    await t.pumpAndSettle();
    expect(goi.contains('tkDangNhap'), false);
    expect(find.text('Chưa đăng nhập'), findsOneWidget);
  });

  testWidgets('TA1 Google chặn → báo, vẫn chưa đăng nhập', (t) async {
    await TaiKhoan.ban.dangXuat();
    kqDangNhap = 'chan';
    await t.pumpWidget(app());
    await t.tap(find.byKey(const Key('nutDangNhapGoogle')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('nutTkTiepTuc')));
    await t.pumpAndSettle();
    expect(find.text('Google không cho đăng nhập ở đây'), findsOneWidget);
    expect(TaiKhoan.ban.daDangNhap, false);
    kqDangNhap = 'ok';
  });

  testWidgets('TA Luôn dùng → lấy kênh từ tài khoản; đăng xuất → về chưa đăng nhập', (t) async {
    await TaiKhoan.ban.dangXuat();
    await TaiKhoan.ban.dangNhap();
    await t.pumpWidget(app());
    await t.tap(find.byKey(const Key('cheDoLuonDung')));
    await t.pumpAndSettle();
    expect(TaiKhoan.ban.cheDo, CheDoTk.luonDung);
    expect(TaiKhoan.ban.soKenh, 2);
    expect(goi, contains('tkKenh'));
    await t.tap(find.byKey(const Key('nutDangXuat')));
    await t.pumpAndSettle();
    // 1.9.9 L2B-23: đăng xuất giờ hỏi lại trước
    await t.tap(find.byKey(const Key('hoiDongY')));
    await t.pumpAndSettle();
    expect(find.text('Chưa đăng nhập'), findsOneWidget);
    expect(goi.last, 'tkDangXuat');
  });
}
