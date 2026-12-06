// 1.6.12: kênh theo dõi (M1–M3, KT1–KT4), nút Lưu (LU1–LU3), logo (LG1).
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/kenh_theo_doi.dart';
import 'package:dich_song_ngu/logo.dart';
import 'package:dich_song_ngu/man_hinh_kenh.dart';
import 'package:dich_song_ngu/man_hinh_youtube.dart';
import 'package:dich_song_ngu/menu_video.dart';
import 'package:dich_song_ngu/youtube.dart';

Map vd(String id, String kenh) => {'id': id, 'ten': 'Video $id', 'kenh': kenh, 'xem': 1000, 'luc': '1 giờ trước', 'giay': 900, 'anh': ''};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // url kênh → danh sách mã video mới nhất mà "YouTube" trả về
  late Map<String, List<String>> moiNhat;

  String tenCua(String url) => url.split('/').last;
  List<Map> danhSachKenh(List<String> ten) => [for (final t in ten) KenhYt(url: 'https://yt/$t', ten: t).map()];

  setUp(() {
    moiNhat = {};
    NguonThem.moiNhatKenh.clear();
    KhoRieng.datLaiHangThay();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      final a = (c.arguments as Map?) ?? const {};
      switch (c.method) {
        case 'ytThinhHanh':
          return {'muc': [vd('th000000001', 'X')], 'tiep': null};
        case 'ytKenh':
          final u = a['url'] as String;
          return {'url': u, 'ten': tenCua(u), 'muc': [for (final id in moiNhat[u] ?? const <String>[]) vd(id, tenCua(u))], 'tiep': null, 'the': []};
        case 'dsBanDich':
          return [];
      }
      return null;
    });
  });

  // ---------- M: video mới ----------
  test('M1 lần đầu thấy kênh → ghi nhớ, không báo mới; M2 có video mới → đếm đúng, bỏ video đã xem', () async {
    SharedPreferences.setMockInitialValues({});
    await KhoRieng.khoiThay({'k': ['a', 'b']});
    final thay = await KhoRieng.daThay();
    expect(KhoRieng.demMoi(['a', 'b'], thay['k'], {}), 0);
    expect(KhoRieng.demMoi(['c', 'd', 'a', 'b'], thay['k'], {}), 2);
    expect(KhoRieng.demMoi(['c', 'd', 'a', 'b'], thay['k'], {'c'}), 1);
    expect(KhoRieng.demMoi(['c'], null, {}), 0);
    // khoiThay không ghi đè bản ghi cũ
    await KhoRieng.khoiThay({'k': ['c', 'd']});
    expect((await KhoRieng.daThay())['k'], ['a', 'b']);
    // mở kênh → hết mới
    await KhoRieng.ghiThay('k', ['c', 'd']);
    expect(KhoRieng.demMoi(['c', 'd', 'a', 'b'], (await KhoRieng.daThay())['k'], {}), 0);
  });

  test('M4 ghiThay và khoiThay chạy cùng lúc → giữ cả hai', () async {
    SharedPreferences.setMockInitialValues({});
    await Future.wait([KhoRieng.ghiThay('a', ['1']), KhoRieng.khoiThay({'b': ['2']}), KhoRieng.ghiThay('c', ['3'])]);
    expect((await KhoRieng.daThay()).keys.toSet(), {'a', 'b', 'c'});
  });

  test('M3 dữ liệu hỏng → rỗng, không văng', () async {
    SharedPreferences.setMockInitialValues({'kenhDaThay': '{hỏng'});
    expect(await KhoRieng.daThay(), isEmpty);
    SharedPreferences.setMockInitialValues({'kenhDaThay': jsonEncode([1, 2])});
    expect(await KhoRieng.daThay(), isEmpty);
  });

  // ---------- KT: lọc, sắp xếp ----------
  test('M5 chỉ 8 kênh đầu được tải để đếm "mới"; kênh thứ 9 không có số', () async {
    final ten = [for (var i = 1; i <= 9; i++) 'K$i'];
    SharedPreferences.setMockInitialValues({'kenhTheoDoi': jsonEncode(danhSachKenh(ten))});
    moiNhat = {for (final t in ten) 'https://yt/$t': ['${t}aaaaaaaa'.padRight(11, 'x').substring(0, 11)]};
    await NguonThem.deXuat();
    expect(NguonThem.moiNhatKenh.length, 8);
    expect(NguonThem.moiNhatKenh.containsKey('https://yt/K9'), isFalse);
  });

  test('KT2 lọc bỏ dấu, không phân biệt hoa thường; sắp xếp 3 kiểu', () {
    const ds = [KenhYt(url: '1', ten: 'Điện Máy Xanh'), KenhYt(url: '2', ten: 'apple'), KenhYt(url: '3', ten: 'Bản Tin')];
    expect(locSapKenh(ds, 'dien', SapKenh.moiTheoDoi, {}).map((k) => k.url), ['1']);
    expect(locSapKenh(ds, 'BẢN', SapKenh.moiTheoDoi, {}).map((k) => k.url), ['3']);
    expect(locSapKenh(ds, '', SapKenh.az, {}).map((k) => k.url), ['2', '3', '1']);
    expect(locSapKenh(ds, '', SapKenh.coMoi, {'3': 2, '2': 5}).map((k) => k.url), ['2', '3', '1']);
    expect(locSapKenh(ds, '', SapKenh.coMoi, {}).map((k) => k.url), ['1', '2', '3']); // bằng nhau → giữ thứ tự theo dõi
    expect(ds.map((k) => k.url), ['1', '2', '3']); // không sửa danh sách gốc
  });

  test('KT1 dải ảnh: kênh có mới lên đầu, tối đa 10', () {
    final ds = [for (var i = 0; i < 15; i++) KenhYt(url: '$i', ten: 'K$i')];
    final r = kenhChoDai(ds, {'7': 3, '12': 1});
    expect(r.length, 10);
    expect(r.take(3).map((k) => k.url), ['7', '12', '0']);
  });

  test('KT3 hoàn tác bỏ theo dõi → về đúng chỗ cũ', () async {
    SharedPreferences.setMockInitialValues({'kenhTheoDoi': jsonEncode(danhSachKenh(['A', 'B', 'C']))});
    final b = (await KhoRieng.kenh())[1];
    await KhoRieng.theoDoi(b, false);
    expect((await KhoRieng.kenh()).map((k) => k.ten), ['A', 'C']);
    await KhoRieng.theoDoi(b, true, viTri: 1);
    expect((await KhoRieng.kenh()).map((k) => k.ten), ['A', 'B', 'C']);
    await KhoRieng.theoDoi(const KenhYt(url: 'z', ten: 'Z'), true, viTri: 99); // vị trí quá lớn → cuối, không văng
    expect((await KhoRieng.kenh()).last.ten, 'Z');
  });

  // ---------- giao diện ----------
  Future<void> moYt(WidgetTester t) async {
    t.view.physicalSize = const Size(392, 850) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: ManHinhYoutube()));
    await t.pumpAndSettle();
  }

  Future<void> moKenhK(WidgetTester t) async {
    await moYt(t);
    await t.tap(find.byKey(const Key('theK_2')));
    await t.pumpAndSettle();
  }

  Future<void> moQuanLy(WidgetTester t) async {
    await moKenhK(t);
    await t.tap(find.byKey(const Key('quanLyKenh')));
    await t.pumpAndSettle();
  }

  testWidgets('KT1 dải ảnh ở thẻ Kênh: kênh có video mới đứng đầu; Tất cả → trang Quản lý', (t) async {
    SharedPreferences.setMockInitialValues({
      'kenhTheoDoi': jsonEncode(danhSachKenh(['Alpha', 'Beta'])),
      'kenhDaThay': jsonEncode({'https://yt/Beta': ['b0000000001']}),
    });
    moiNhat = {
      'https://yt/Alpha': ['a0000000001'],
      'https://yt/Beta': ['b0000000002', 'b0000000001'],
    };
    await moKenhK(t);
    expect(find.byKey(const Key('daiKenh')), findsOneWidget);
    // Beta có 1 mới → đứng đầu dải; Alpha mới thấy lần đầu → không mới
    final x = (String u) => t.getTopLeft(find.byKey(Key('daiKenh_$u'))).dx;
    expect(x('https://yt/Beta') < x('https://yt/Alpha'), isTrue);
    await t.tap(find.byKey(const Key('daiKenh_tatCa')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('theKenh')), findsOneWidget);
    expect(find.text('2 kênh'), findsOneWidget);
    expect(find.byKey(const Key('moi_https://yt/Beta')), findsOneWidget);
    expect(find.text('1 mới'), findsOneWidget);
    expect(find.byKey(const Key('moi_https://yt/Alpha')), findsNothing);
  });

  testWidgets('M2 mở trang kênh từ trang Quản lý → hết số mới khi quay lại', (t) async {
    SharedPreferences.setMockInitialValues({
      'kenhTheoDoi': jsonEncode(danhSachKenh(['Beta'])),
      'kenhDaThay': jsonEncode({'https://yt/Beta': ['b0000000001']}),
    });
    moiNhat = {'https://yt/Beta': ['b0000000002', 'b0000000001']};
    await moQuanLy(t);
    expect(find.text('1 mới'), findsOneWidget);
    await t.tapAt(t.getTopLeft(find.byKey(const Key('kenh_https://yt/Beta'))) + const Offset(36, 32));
    await t.pumpAndSettle();
    expect(find.byType(ManHinhKenh), findsOneWidget);
    Navigator.of(t.element(find.byType(ManHinhKenh))).pop();
    await t.pumpAndSettle();
    expect(find.text('1 mới'), findsNothing);
  });

  testWidgets('KT2 KT3 KT4 lọc, đổi sắp xếp, bỏ theo dõi + Hoàn tác, không khớp, trống', (t) async {
    SharedPreferences.setMockInitialValues({'kenhTheoDoi': jsonEncode(danhSachKenh(['Gamma', 'Alpha', 'Beta']))});
    await moQuanLy(t);
    await t.enterText(find.byKey(const Key('locKenh')), 'alp');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('kenh_https://yt/Alpha')), findsOneWidget);
    expect(find.byKey(const Key('kenh_https://yt/Beta')), findsNothing);
    await t.enterText(find.byKey(const Key('locKenh')), 'zzz');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('kenhKhongKhop')), findsOneWidget);
    await t.tap(find.byKey(const Key('xoaLocKenh')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('sapKenh')));
    await t.pumpAndSettle();
    expect(find.text('Tên A–Z'), findsOneWidget);
    final y = (String u) => t.getTopLeft(find.byKey(Key('kenh_https://yt/$u'))).dy;
    expect(y('Alpha') < y('Beta') && y('Beta') < y('Gamma'), isTrue);
    await t.tap(find.byKey(const Key('boKenh_https://yt/Beta')));
    await t.pumpAndSettle();
    expect(find.text('2 kênh'), findsOneWidget);
    expect(find.textContaining('Đã bỏ theo dõi Beta'), findsOneWidget);
    await t.tap(find.text('Hoàn tác'));
    await t.pumpAndSettle();
    expect(find.text('3 kênh'), findsOneWidget);
    expect((await KhoRieng.kenh()).map((k) => k.ten), ['Gamma', 'Alpha', 'Beta']);
    for (final u in ['Gamma', 'Alpha', 'Beta']) {
      await t.tap(find.byKey(Key('boKenh_https://yt/$u')));
      await t.pumpAndSettle();
    }
    expect(find.byKey(const Key('kenhTrong')), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('daiKenh')), findsNothing);
  });

  // ---------- LU: nút Lưu ----------
  testWidgets('LU1 LU2 LU3 bảng Lưu: tích Xem sau, danh sách, tạo mới; nút tô màu', (t) async {
    SharedPreferences.setMockInitialValues({'danhSachPhat': jsonEncode({'Khoa học': []})});
    const v = VideoYt(id: 'abcdefghijk', ten: 'Một video');
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: NutLuu(v: v)))));
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
    await t.tap(find.byKey(const Key('nutLuu')));
    await t.pumpAndSettle();
    expect(find.text('Lưu video vào'), findsOneWidget);
    // LU4 hai lần bấm dồn vào cùng một khoảnh khắc → chỉ tính 1 lần
    final o = t.widget<CheckboxListTile>(find.byKey(const Key('luuO_xemSau')));
    o.onChanged!(true);
    o.onChanged!(true);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('luuO_Khoa học')));
    await t.pumpAndSettle();
    expect(find.text('1 video'), findsOneWidget);
    expect(t.widget<CheckboxListTile>(find.byKey(const Key('luuO_xemSau'))).value, isTrue);
    expect(t.widget<CheckboxListTile>(find.byKey(const Key('luuO_Khoa học'))).value, isTrue);
    await t.tap(find.byKey(const Key('luuTaoDs')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('oTenDs')), 'Phỏng vấn');
    await t.tap(find.byKey(const Key('nutTaoDs')));
    await t.pumpAndSettle();
    expect(t.widget<CheckboxListTile>(find.byKey(const Key('luuO_Phỏng vấn'))).value, isTrue);
    // bỏ tích Khoa học
    await t.tap(find.byKey(const Key('luuO_Khoa học')));
    await t.pumpAndSettle();
    final c = await choLuuCua(v.id);
    expect(c.xemSau, isTrue);
    expect(c.ds, {'Phỏng vấn'});
    // đóng bảng → nút tô màu
    await t.tapAt(const Offset(10, 10));
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.bookmark), findsOneWidget);
  });

  testWidgets('LU5 đổi sang video khác → nút đọc lại đúng video mới', (t) async {
    SharedPreferences.setMockInitialValues({'xemSau': jsonEncode([const VideoYt(id: 'aaaaaaaaaaa').map()])});
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: NutLuu(v: VideoYt(id: 'aaaaaaaaaaa')))));
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.bookmark), findsOneWidget);
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: NutLuu(v: VideoYt(id: 'bbbbbbbbbbb')))));
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
  });

  testWidgets('LG1 logo thiếu ảnh không văng', (t) async {
    await t.pumpWidget(const MaterialApp(home: Center(child: LogoVet(co: 40))));
    await t.pumpAndSettle();
    expect(t.getSize(find.byKey(const Key('logoVet'))), const Size(40, 40));
  });
}
