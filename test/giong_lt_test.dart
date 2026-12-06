import 'package:dich_song_ngu/chu.dart';
import 'package:dich_song_ngu/dong_co.dart' show DongCo;
import 'package:dich_song_ngu/giong_lt.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final goi = <MethodCall>[];
  setUp(() {
    goi.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c);
      if (c.method == 'ltDsGiong') return ['a', 'b', 'c'];
      if (c.method == 'ltNgheThu') return '';
      return null;
    });
  });

  test('G1 kho: giọng máy + 30 giọng Gemini', () {
    final k = khoGiong(3);
    expect(k.where((g) => g.laMay).length, 3);
    expect(k.where((g) => g.nguon == 'gem').length, 30);
    expect(k.firstWhere((g) => g.ma == 'gem:Kore').moTa, 'Nữ · chắc, rõ · Gemini');
  });

  test('G2 tìm không dấu + lọc', () {
    final k = khoGiong(5);
    expect(boDau('Ấm áp Đà Nẵng'), 'am ap da nang');
    expect(locGiong(k, 'am', 'tat', const []).map((g) => g.ma), contains('gem:Sulafat'));
    expect(locGiong(k, '', 'may', const []).length, 5);
    expect(locGiong(k, '', 'nu', const []).every((g) => g.gt == 'nu'), true);
    expect(locGiong(k, '', 'dung', const ['gem:Puck', 'may:0']).map((g) => g.ma).toSet(), {'gem:Puck', 'may:0'});
    expect(locGiong(k, 'kore', 'nam', const []), isEmpty);
  });

  test('G3 G4 lên số 1, thêm trước giọng máy, giữ ≥1 giọng máy, đổi chỗ', () {
    const v = ['gem:Kore', 'may:1', 'gem:Puck', 'may:0'];
    expect(lenSo1(v, 'gem:Puck'), ['gem:Puck', 'gem:Kore', 'may:1', 'may:0']);
    expect(themVaoVong(v, 'gem:Leda'), ['gem:Kore', 'gem:Leda', 'may:1', 'gem:Puck', 'may:0']);
    expect(themVaoVong(v, 'gem:Kore'), v);
    expect(boKhoiVong(['gem:Kore', 'may:1'], 'may:1'), ['gem:Kore', 'may:1'], reason: 'giọng máy duy nhất không bỏ được');
    expect(boKhoiVong(v, 'may:1'), ['gem:Kore', 'gem:Puck', 'may:0']);
    expect(doiCho(v, 0, 1), ['may:1', 'gem:Kore', 'gem:Puck', 'may:0']);
    expect(doiCho(v, 0, -1), v);
    expect(chuoiToiLuot(v), '1. Kore   ›   2. Giọng máy 2');
  });

  testWidgets('G5 màn Thứ tự: lên/xuống/bỏ, thêm giọng có tìm; lưu và gửi xuống máy', (t) async {
    SharedPreferences.setMockInitialValues({'aiKhoa_gemini': 'k', 'giongLt': 'gem:Kore', 'vongLt': ['gem:Kore', 'gem:Puck', 'may:0']});
    final p = PhienPhat.ban;
    await p.napCaiDat();
    await p.taiDsGiongMay();
    await t.pumpWidget(const MaterialApp(home: ManHinhThuTu()));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('vong_gem:Puck')), findsOneWidget);
    await t.tap(find.byKey(const Key('len_gem:Puck')));
    await t.pumpAndSettle();
    expect(p.vongLt, ['gem:Puck', 'gem:Kore', 'may:0']);
    expect(p.giongLt, 'gem:Puck');
    final c = goi.lastWhere((c) => c.method == 'ltCauHinh').arguments as Map;
    expect(c['giong'], 'gem:Puck');
    expect(c['vong'], ['gem:Puck', 'gem:Kore', 'may:0']);
    // giọng máy duy nhất: nút bỏ bị khoá
    expect(t.widget<IconButton>(find.byKey(const Key('bo_may:0'))).onPressed, isNull);
    await t.tap(find.byKey(const Key('themGiong')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('timThem')), 'leda');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('them_gem:Leda')));
    await t.pumpAndSettle();
    expect(find.textContaining('${Chu.ltDaThem}Leda'), findsOneWidget);
    expect(p.vongLt, ['gem:Puck', 'gem:Kore', 'gem:Leda', 'may:0']);
    final sp = await SharedPreferences.getInstance();
    expect(sp.getStringList('vongLt'), ['gem:Puck', 'gem:Kore', 'gem:Leda', 'may:0']);
    await p.datGiongLt(vong: const ['may:0']);
    await p.datGiongLt(giong: 'may:0');
  });
}
