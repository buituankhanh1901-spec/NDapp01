// 1.6.2: dịch cả bài — thứ tự AI, đọc kết quả lõi, nút Dịch / tiến độ / xong, dòng tiếng Việt trong 3 kiểu màn phát.
// Lõi Kotlin được giả lập (lõi thật có bài kiểm tra riêng: android_native/test_kotlin/DichCaBaiTest.kt).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/chu.dart';
import 'package:dich_song_ngu/dich_bai.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/cai_dat_ai.dart';
import 'package:dich_song_ngu/hop_den.dart';
import 'package:dich_song_ngu/man_hinh_ai.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/man_hinh_video.dart';
import 'package:dich_song_ngu/trinh_phat.dart';
import 'thanh_dien_thoai_test.dart' as th;
import 'trinh_phat_test.dart' show KhungGia;

final List<MethodCall> goi = [];
String traBatDau = 'ok';
Map<String, Object?>? banDichLoi; // bản dịch lõi đang giữ
Map<String, Object?> tienDoLoi = {'dang': false};

const _goc = ['Sequences are made up of scenes.', 'And scenes are made up of shots.', 'In the previous episodes, we analyze frame rate.'];
const _vi = ['Phân đoạn được ghép từ các cảnh.', 'Còn cảnh thì được ghép từ các cú máy.', 'Ở các tập trước, ta đã phân tích tốc độ khung hình.'];

Map<String, Object?> banDich(int soDaDich) => {
      'bd': [3000, 5000, 7000], 'kt': [5000, 7000, 12000], 'goc': _goc,
      'dich': [for (var i = 0; i < 3; i++) i < soDaDich ? _vi[i] : ''],
      'boDich': [for (var i = 0; i < 3; i++) i < soDaDich ? 'Gemini' : ''],
      'xong': soDaDich, 'tong': 3,
    };

void giaLap() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
    goi.add(c);
    switch (c.method) {
      case 'ltDsGiong':
        return ['vi-vn-x-gft-local', 'vi-vn-x-vic-local', 'vi-vn-x-vid-local'];
      case 'layPhuDeYoutube':
        return {
          'id': 'TKXBAaQB03U', 'loi': '', 'ma': 'en', 'ten': 'English', 'tuDong': false, 'tuBoNho': true, 'cacRanh': ['en'],
          'bd': [3000, 5000, 7000, 9000], 'kt': [5000, 7000, 9000, 12000],
          'chu': ['Sequences are made up of scenes.', 'And scenes are made up of shots.', 'In the previous episodes,', 'we analyze frame rate.'],
        };
      case 'batDauDichBai':
        if (traBatDau == 'ok') tienDoLoi = {'dang': true, 'id': 'TKXBAaQB03U', 'giaiDoan': 'docLuot', 'xong': 0, 'tong': 3, 'nha': 'Gemini'};
        return traBatDau;
      case 'tienDoDichBai':
        return tienDoLoi;
      case 'layBanDich':
        return banDichLoi;
      case 'dungDichBai':
        tienDoLoi = {...tienDoLoi, 'dang': false, 'giaiDoan': 'dung'};
        return null;
      case 'thongTinMay':
        return 'Test phone';
    }
    return null;
  });
}

PhuDeVideo pd() => const PhuDeVideo(id: 'TKXBAaQB03U', ma: 'en', doan: [
      (bd: 3000, kt: 5000, chu: 'Sequences are made up of scenes.'),
      (bd: 5000, kt: 7000, chu: 'And scenes are made up of shots.'),
      (bd: 7000, kt: 9000, chu: 'In the previous episodes,'),
      (bd: 9000, kt: 12000, chu: 'we analyze frame rate.'),
    ]);

Future<void> moVideo(WidgetTester t) async {
  await t.pumpWidget(MaterialApp(home: ManHinhVideo(goc: 'en', link: 'https://youtu.be/TKXBAaQB03U', taoKhung: KhungGia.tao)));
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    goi.clear();
    traBatDau = 'ok';
    banDichLoi = null;
    tienDoLoi = {'dang': false};
    SharedPreferences.setMockInitialValues({});
    DichBai.ban.datLai();
    DichBai.nhip = const Duration(milliseconds: 100);
    giaLap();
  });

  test('B1 khu AI: mỗi nhà có khoá mở nhiều làn theo bảng, đúng thứ tự, làn phụ đứng sau', () async {
    SharedPreferences.setMockInitialValues({'aiKhoa_gemini': 'AIza', 'aiModel_gemini': 'gemini-3.5-flash', 'aiKhoa_groq': 'gsk', 'aiKhoa_openrouter': '  '});
    final ds = await dsLanDichBai();
    expect(ds.map((n) => n['ten']), ['Gemini', 'Groq', 'Groq Qwen', 'Gemini Lite', 'Groq 20b']);
    expect(ds[0]['model'], 'gemini-3.5-flash'); // làn chính dùng mô hình người dùng chọn
    expect(ds[1]['model'], 'openai/gpt-oss-120b'); // chưa chọn → mặc định
    expect(ds[1]['tpm'], 8000);
    expect(ds.map((n) => n['hang']), [1, 1, 1, 2, 2]);
    expect(ds[0]['url'], contains('generativelanguage'));
  });

  test('B1b nhà trả phí: mặc định TẮT (không tự tiêu tiền), bật rõ ràng mới dùng; tắt nhà miễn phí thì bỏ hết làn của nhà đó', () async {
    SharedPreferences.setMockInitialValues({'aiKhoa_deepseek': 'sk', 'aiKhoa_mistral': 'm', 'dichBai_mistral': false});
    expect(await dsLanDichBai(), isEmpty);
    SharedPreferences.setMockInitialValues({'aiKhoa_deepseek': 'sk', 'dichBai_deepseek': true, 'aiKhoa_mistral': 'm'});
    expect((await dsLanDichBai()).map((n) => n['ten']), ['Mistral', 'Mistral Small', 'DeepSeek']);
  });

  test('B1c mô hình người dùng chọn trùng làn phụ → gộp một làn', () async {
    SharedPreferences.setMockInitialValues({'aiKhoa_gemini': 'AIza', 'aiModel_gemini': 'gemini-flash-lite-latest'});
    expect((await dsLanDichBai()).map((n) => n['ten']), ['Gemini']);
  });

  test('B3 lõi trả danh sách lệch nhau → lấy theo danh sách ngắn nhất', () {
    final b = BanDich.tuMap('x', {'bd': [1, 2, 3], 'kt': [2, 3], 'goc': ['a', 'b', 'c'], 'dich': ['A', '', 'C']});
    expect(b.cau.length, 2);
    expect(b.vi, ['A', '']);
    expect(b.xong, 1);
    expect(b.hoanTat, false);
    expect(BanDich.tuMap('x', {}).cau, isEmpty);
  });

  testWidgets('B2 chưa có khoá AI → vẫn có nút Dịch, báo trước sẽ dùng Google Dịch', (t) async {
    await moVideo(t);
    expect(find.byKey(const Key('nutDichBai')), findsOneWidget);
    expect(find.text(Chu.dichCaBai), findsOneWidget);
    expect(find.byKey(const Key('ghiChuKhongKhoa')), findsOneWidget);
  });

  testWidgets('D1 bấm Dịch → gửi đủ đoạn + AI theo thứ tự → hiện tiến độ → xong thì hiện song ngữ', (t) async {
    SharedPreferences.setMockInitialValues({'aiKhoa_gemini': 'AIza', 'aiKhoa_groq': 'gsk'});
    await moVideo(t);
    expect(find.byKey(const Key('ghiChuKhongKhoa')), findsNothing);
    await t.tap(find.byKey(const Key('nutDichBai')));
    await t.pump();
    final a = goi.lastWhere((c) => c.method == 'batDauDichBai').arguments as Map;
    expect(a['id'], 'TKXBAaQB03U');
    expect(a['goc'], 'en');
    expect(a['dich'], 'vi');
    expect((a['chu'] as List).length, 4);
    expect((a['nha'] as List).map((n) => (n as Map)['ten']), ['Gemini', 'Groq', 'Groq Qwen', 'Gemini Lite', 'Groq 20b']);
    expect(a['skill'] as String, contains('[≤'));
    expect(a['skillLuot'] as String, contains('xung_ho'));
    expect(find.byKey(const Key('khuDangDich')), findsOneWidget);
    expect(find.text('Đang đọc lướt để chốt tên riêng, thuật ngữ…'), findsOneWidget);

    // lõi dịch được 2/3 câu
    tienDoLoi = {'dang': true, 'id': 'TKXBAaQB03U', 'giaiDoan': 'dich', 'xong': 2, 'tong': 3, 'nha': 'Gemini'};
    banDichLoi = banDich(2);
    await t.pump(const Duration(milliseconds: 150));
    await t.pump();
    expect(find.text('Đang dịch 2/3 câu · Gemini'), findsOneWidget);
    // R6: chờ AI lâu → hiện đang chờ bao nhiêu giây
    tienDoLoi = {'dang': true, 'id': 'TKXBAaQB03U', 'giaiDoan': 'dich', 'xong': 2, 'tong': 3, 'nha': '2 làn: Gemini, Groq', 'cho': 21400};
    await t.pump(const Duration(milliseconds: 150));
    await t.pump();
    expect(find.text('Đang dịch 2/3 câu · chưa có câu mới 21 giây · 2 làn: Gemini, Groq'), findsOneWidget);
    expect(find.text(_vi[0]), findsOneWidget);
    expect(find.text('In the previous episodes, we analyze frame rate.'), findsOneWidget); // câu chưa dịch: hiện câu gốc đã gộp

    // xong
    tienDoLoi = {'dang': false, 'id': 'TKXBAaQB03U', 'giaiDoan': 'xong', 'xong': 3, 'tong': 3, 'nha': 'Gemini', 'ms': 21000};
    banDichLoi = banDich(3);
    await t.pump(const Duration(milliseconds: 150));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('daDichXong')), findsOneWidget);
    expect(find.byKey(const Key('nutDichBai')), findsNothing);
    expect(find.text(_vi[2]), findsOneWidget);
    expect(HopDen.dong.any((d) => d.contains('Dịch cả bài xong: 3/3')), true);
    expect(HopDen.dong.any((d) => d.contains('AIza') || d.contains('gsk')), false, reason: 'khoá không được vào hộp đen');
  });

  testWidgets('D2 bấm Dừng → gọi lõi dừng; mở lại thấy "Dịch tiếp (2/3)"', (t) async {
    await moVideo(t);
    await t.tap(find.byKey(const Key('nutDichBai')));
    await t.pump();
    tienDoLoi = {'dang': true, 'id': 'TKXBAaQB03U', 'giaiDoan': 'dich', 'xong': 2, 'tong': 3, 'nha': 'Groq'};
    banDichLoi = banDich(2);
    await t.pump(const Duration(milliseconds: 150));
    await t.pump();
    await t.tap(find.byKey(const Key('nutDungDich')));
    await t.pump(const Duration(milliseconds: 150));
    await t.pumpAndSettle();
    expect(goi.any((c) => c.method == 'dungDichBai'), true);
    expect(find.text('${Chu.dichTiep} (2/3)'), findsOneWidget);
  });

  testWidgets('B5 đã dịch xong từ trước → mở video thấy luôn song ngữ, không phải bấm Dịch', (t) async {
    banDichLoi = banDich(3);
    await moVideo(t);
    expect(find.byKey(const Key('daDichXong')), findsOneWidget);
    expect(find.text(_vi[1]), findsOneWidget);
    expect(goi.where((c) => c.method == 'batDauDichBai'), isEmpty);
  });

  testWidgets('B6 đang dịch video khác → báo bằng lời, nút Dịch bấm lại được', (t) async {
    traBatDau = 'banViecKhac';
    await moVideo(t);
    await t.tap(find.byKey(const Key('nutDichBai')));
    await t.pumpAndSettle();
    expect(find.text(Chu.loiDichBai['banViecKhac']!), findsOneWidget);
    expect(find.byKey(const Key('nutDichBai')), findsOneWidget);
  });

  // ---------- màn phát: dòng tiếng Việt ----------
  Future<void> moPhatCoBanDich(WidgetTester t, int soDaDich) async {
    banDichLoi = banDich(soDaDich);
    await DichBai.ban.nap('TKXBAaQB03U', 'en', 'vi');
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pd(), taoKhung: KhungGia.tao)));
    await t.pumpAndSettle();
  }

  Future<void> chay(WidgetTester t, int ms) async {
    KhungGia.cuoi!.vt.add(ms);
    await t.pumpAndSettle();
  }

  testWidgets('P1 kiểu A: tiếng Việt to, câu gốc nhỏ dưới; dùng câu đã gộp (3 câu, không phải 4 đoạn)', (t) async {
    await moPhatCoBanDich(t, 3);
    await chay(t, 9500);
    await t.dragUntilVisible(find.text(_vi[2]), find.byKey(const Key('dsCauPhat')), const Offset(0, -60));
    await t.pumpAndSettle();
    expect(find.text(_vi[2]), findsOneWidget);
    expect(find.text('In the previous episodes, we analyze frame rate.'), findsOneWidget);
    expect(find.text('we analyze frame rate.'), findsNothing);
    await t.ensureVisible(find.text(_vi[1]));
    await t.pumpAndSettle();
    await t.tap(find.text(_vi[1]));
    await t.pump();
    expect(KhungGia.cuoi!.daTua.last, 5000);
  });

  testWidgets('P1b câu chưa dịch → hiện câu gốc', (t) async {
    await moPhatCoBanDich(t, 1);
    expect(find.text(_vi[0]), findsOneWidget);
    expect(find.text(_goc[1]), findsOneWidget);
  });

  test('D2L dịch 2 lớp: dòng tiến độ báo số câu AI đã dịch khi còn bản Google lớp 1', () {
    final t = TienDoDich.tuMap({'dang': true, 'giaiDoan': 'dich', 'xong': 472, 'xongAi': 120, 'tong': 472});
    expect(t.dong, contains('472/472 câu · AI 120'));
    expect(TienDoDich.tuMap({'xong': 10, 'xongAi': 10, 'tong': 20}).duoiAi, '');
    expect(TienDoDich.tuMap({'xong': 10, 'tong': 20}).duoiAi, '', reason: 'bản cũ không có xongAi');
  });

  testWidgets('P4 đang xem mà bản dịch về thêm → câu mới hiện ngay, không mở lại', (t) async {
    tienDoLoi = {'dang': true, 'id': 'TKXBAaQB03U', 'giaiDoan': 'dich', 'xong': 1, 'tong': 3, 'nha': 'Gemini'};
    await moPhatCoBanDich(t, 1);
    expect(find.byKey(const Key('dichNenPhat')), findsOneWidget);
    expect(find.text(_vi[1]), findsNothing);
    tienDoLoi = {'dang': true, 'id': 'TKXBAaQB03U', 'giaiDoan': 'dich', 'xong': 3, 'tong': 3, 'nha': 'Gemini'};
    banDichLoi = banDich(3);
    await t.pump(const Duration(milliseconds: 150));
    await t.pump();
    await t.dragUntilVisible(find.text(_vi[1]), find.byKey(const Key('dsCauPhat')), const Offset(0, -60));
    await t.pumpAndSettle();
    expect(find.text(_vi[1]), findsOneWidget);
    tienDoLoi = {'dang': false, 'id': 'TKXBAaQB03U', 'giaiDoan': 'xong', 'xong': 3, 'tong': 3};
    await t.pump(const Duration(milliseconds: 150));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dichNenPhat')), findsNothing);
  });

  // ---------- 1.6.4: công tắc từng nhà, ưu tiên chỗ đang xem ----------
  testWidgets('A1 Cổng nối AI: Mistral có công tắc "Dùng cho Dịch cả bài" (mặc định bật) kèm lưu ý dữ liệu; tắt thì lưu lại', (t) async {
    SharedPreferences.setMockInitialValues({'aiNhaCC': 'mistral', 'aiKhoa_mistral': 'm'});
    await t.pumpWidget(MaterialApp(home: ManHinhAi(caiDat: await CaiDatAi.doc(), goc: 'en', dich: 'vi')));
    await t.pumpAndSettle();
    final sw = find.byKey(const Key('batDichBai'));
    expect(t.widget<SwitchListTile>(sw).value, true);
    expect(find.text(Chu.ghiChuMistral), findsOneWidget);
    await t.tap(sw);
    await t.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getBool('dichBai_mistral'), false);
    expect(await dsLanDichBai(), isEmpty);
  });

  testWidgets('A2 nhà trả phí: công tắc mặc định tắt, kèm cảnh báo có thể tính tiền', (t) async {
    SharedPreferences.setMockInitialValues({'aiNhaCC': 'deepseek', 'aiKhoa_deepseek': 'sk'});
    await t.pumpWidget(MaterialApp(home: ManHinhAi(caiDat: await CaiDatAi.doc(), goc: 'en', dich: 'vi')));
    await t.pumpAndSettle();
    expect(t.widget<SwitchListTile>(find.byKey(const Key('batDichBai'))).value, false);
    expect(find.text(Chu.ghiChuTraPhi), findsOneWidget);
  });

  testWidgets('AI1–AI4 Cổng nối AI: danh sách AI cùng dịch, bật/tắt từng nhà, chạm để sửa, Thêm AI; nút Lấy khoá + Thử dịch vẫn còn', (t) async {
    SharedPreferences.setMockInitialValues({'aiNhaCC': 'groq', 'aiKhoa_groq': 'g', 'aiKhoa_gemini': 'k'});
    await t.pumpWidget(MaterialApp(home: ManHinhAi(caiDat: await CaiDatAi.doc(), goc: 'en', dich: 'vi')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dongAi_groq')), findsOneWidget);
    expect(find.byKey(const Key('dongAi_gemini')), findsOneWidget);
    expect(find.byKey(const Key('dongAi_mistral')), findsNothing, reason: 'chưa có khoá thì không nằm trong danh sách');
    expect(find.textContaining('2 AI ${Chu.dangCungDich}'), findsOneWidget);
    expect((await dsLanDichBai()).length, greaterThanOrEqualTo(2));
    // AI4 bớt
    await t.tap(find.byKey(const Key('batAi_gemini')));
    await t.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getBool('dichBai_gemini'), false);
    expect(find.textContaining('1 AI ${Chu.dangCungDich}'), findsOneWidget);
    // AI2 chạm → sửa nhà đó ở phần dưới
    await t.tap(find.byKey(const Key('dongAi_gemini')));
    await t.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getString('aiNhaCC'), 'gemini');
    // AI3 Thêm AI → chọn Mistral
    await t.ensureVisible(find.byKey(const Key('nutThemAi')));
    await t.tap(find.byKey(const Key('nutThemAi')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('themAi_groq')), findsNothing);
    await t.tap(find.byKey(const Key('themAi_mistral')));
    await t.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getString('aiNhaCC'), 'mistral');
    // các nút cũ vẫn đủ
    expect(find.byKey(const Key('oKhoa')), findsOneWidget);
    expect(find.textContaining(Chu.layKhoa), findsOneWidget);
    expect(find.byKey(const Key('nutThuAi')), findsOneWidget);
    expect(find.byKey(const Key('nutDanhSach')), findsOneWidget);
  });

  testWidgets('K16 đang dịch mà tua tới câu sau → báo lõi dịch chỗ đó trước', (t) async {
    tienDoLoi = {'dang': true, 'id': 'TKXBAaQB03U', 'giaiDoan': 'dich', 'xong': 1, 'tong': 3, 'nha': '1 làn: Groq'};
    await DichBai.ban.nap('TKXBAaQB03U', 'en', 'vi');
    await moPhatCoBanDich(t, 1);
    await t.dragUntilVisible(find.text(_goc[2]), find.byKey(const Key('dsCauPhat')), const Offset(0, -60));
    await t.ensureVisible(find.text(_goc[2]));
    await t.pumpAndSettle();
    await t.tap(find.text(_goc[2]));
    await t.pump();
    final u = goi.where((c) => c.method == 'uuTienDichBai').toList();
    expect(u, isNotEmpty);
    expect((u.last.arguments as Map)['ms'], 7000);
    tienDoLoi = {'dang': false};
    await t.pump(const Duration(milliseconds: 150));
    await t.pumpAndSettle();
  });

  // ---------- soát thanh điện thoại + chữ tràn khi có tiếng Việt dài ----------
  for (final m in th.kieuMay) {
    for (final k in [KieuPhat.a]) {
      testWidgets('[${m.ten}] Màn phát song ngữ trang K', (t) async {
        SharedPreferences.setMockInitialValues({'kieuPhat': k.name});
        await th.datMay(t, m);
        await moPhatCoBanDich(t, 3);
        await chay(t, 9500);
        final loi = await th.soat(t, m);
        expect(t.takeException(), isNull, reason: 'chữ bị tràn hoặc lỗi vẽ');
        expect(loi, isEmpty, reason: loi.join('\n'));
      });
    }
    testWidgets('[${m.ten}] Màn video đang dịch', (t) async {
      await th.datMay(t, m);
      await moVideo(t);
      await t.tap(find.byKey(const Key('nutDichBai')));
      // 1.6.14: batDau đọc khoá qua KhoKhoa (thêm nhịp chờ) → đợi lệnh batDauDichBai đi xong rồi mới đặt tiến độ giả
      for (var i = 0; i < 20 && !goi.any((c) => c.method == 'batDauDichBai'); i++) {
        await t.pump(const Duration(milliseconds: 10));
      }
      tienDoLoi = {'dang': true, 'id': 'TKXBAaQB03U', 'giaiDoan': 'dich', 'xong': 2, 'tong': 3, 'nha': 'OpenRouter'};
      banDichLoi = banDich(2);
      await t.pump(const Duration(milliseconds: 150));
      await t.pump();
      final loi = await th.soat(t, m);
      expect(t.takeException(), isNull, reason: 'chữ bị tràn hoặc lỗi vẽ');
      expect(loi, isEmpty, reason: loi.join('\n'));
      DichBai.ban.datLai();
    });
  }
}
