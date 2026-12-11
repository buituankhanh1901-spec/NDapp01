// 1.7.7: màn xem live — các trạng thái trong mẫu A đã duyệt (LI1–LI6)
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/man_hinh_live.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final goi = <MethodCall>[];
  late Map<String, Object?> tt;
  var moOk = true;

  const cau = {'bd': 1000, 'kt': 4000, 'goc': 'We will land on the moon before the end of this year.', 'dich': 'Chúng ta sẽ hạ cánh xuống mặt trăng trước cuối năm nay.'};
  const cauMoi = {'bd': 9000, 'kt': 12000, 'goc': 'Next question.', 'dich': 'Câu hỏi tiếp theo.'};

  setUp(() {
    goi.clear();
    moOk = true;
    tt = {'tt': 'nghe', 'tre': 30000, 'gio': 2000, 'chay': true, 'dem': false, 'hetLive': false, 'cau': cau, 'cauMoi': cauMoi};
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c);
      switch (c.method) {
        case 'pgMo':
          return moOk ? {'ok': true, 'live': true, 'hls': 'https://x/master.m3u8', 'tex': null} : {'ok': false, 'loi': 'mạng'};
        case 'liveBat':
          return 'nghe';
        case 'liveTrangThai':
          return tt;
        default:
          return true;
      }
    });
  });

  const v = VideoYt(id: 'abcdefghijk', ten: 'Họp báo trực tiếp: kế hoạch phóng tàu tháng 12', kenh: 'Space Today', xem: 12408, kenhUrl: 'https://www.youtube.com/channel/UCx', live: true);

  Future<void> mo(WidgetTester t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    await t.pumpWidget(const MaterialApp(home: ManHinhLive(video: v)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 450));
    await t.pump(const Duration(milliseconds: 300));
  }

  Future<void> dong(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('LI đang xem: nhãn TRỰC TIẾP, −30 giây, câu dịch + câu gốc đúng giờ, gửi khoá cho phần nghe', (t) async {
    await mo(t);
    expect(find.text('TRỰC TIẾP'), findsOneWidget);
    expect(find.byKey(const Key('nhanTreLive')), findsOneWidget);
    expect(find.text(cau['dich']! as String), findsOneWidget);
    expect(find.text(cau['goc']! as String), findsOneWidget);
    expect(find.text('12.408 người đang xem'), findsOneWidget);
    final bat = goi.firstWhere((c) => c.method == 'liveBat');
    expect((bat.arguments as Map)['hls'], 'https://x/master.m3u8');
    expect((bat.arguments as Map)['goc'], 'auto');
    await dong(t);
    expect(goi.map((c) => c.method), containsAll(['liveDung', 'pgDong'])); // LI5
  });

  testWidgets('LI2 Trực tiếp → câu mới nhất, bỏ câu gốc, nút đổi thành Khớp phụ đề; bấm lại → khớp', (t) async {
    await mo(t);
    await t.tap(find.byKey(const Key('nutKhopLive')));
    await t.pump(const Duration(milliseconds: 450));
    await t.pump(const Duration(milliseconds: 300));
    expect(goi.last.method == 'liveTrucTiep' || goi.any((c) => c.method == 'liveTrucTiep'), true);
    expect(find.text('Khớp phụ đề'), findsOneWidget);
    expect(find.byKey(const Key('nhanTreLive')), findsNothing);
    expect(find.text('Câu hỏi tiếp theo.'), findsOneWidget);
    expect(find.text('Next question.'), findsNothing);
    await t.tap(find.byKey(const Key('nutKhopLive')));
    await t.pump(const Duration(milliseconds: 450));
    expect(goi.any((c) => c.method == 'liveKhop'), true);
    expect(find.text('Trực tiếp'), findsOneWidget);
    await dong(t);
  });

  testWidgets('LI1 chậm chưa đủ → dừng hình, đếm ngược, hết đếm thì phát', (t) async {
    tt = {...tt, 'tre': 8000, 'cau': null};
    await mo(t);
    expect(find.byKey(const Key('demLive')), findsOneWidget);
    expect(goi.any((c) => c.method == 'pgChay' && (c.arguments as Map)['co'] == false), true);
    expect(find.text('22'), findsOneWidget);
    for (var i = 0; i < 23; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(find.byKey(const Key('demLive')), findsNothing);
    expect(goi.any((c) => c.method == 'pgChay' && (c.arguments as Map)['co'] == true), true);
    await dong(t);
  });

  testWidgets('LI3 thiếu khoá → ô Cần khoá AI để dịch + Nhập khoá', (t) async {
    tt = {...tt, 'tt': 'khoa', 'cau': null};
    await mo(t);
    expect(find.byKey(const Key('oKhoaLive')), findsOneWidget);
    expect(find.text('Cần khoá AI để dịch'), findsOneWidget);
    expect(find.byKey(const Key('phuDeLive')), findsNothing);
    await dong(t);
  });

  testWidgets('LI4 live kết thúc → Buổi live đã kết thúc + Xem lại', (t) async {
    tt = {...tt, 'tt': 'het', 'hetLive': true};
    await mo(t);
    expect(find.text('Buổi live đã kết thúc'), findsOneWidget);
    expect(find.byKey(const Key('nutXemLaiLive')), findsOneWidget);
    expect(find.byKey(const Key('nutKhopLive')), findsNothing);
    await dong(t);
  });

  testWidgets('LI6 Lồng tiếng: đọc câu mới, tiếng gốc 30%; tắt → 100% và ngừng đọc', (t) async {
    await mo(t);
    await t.ensureVisible(find.byKey(const Key('nutLongLive')));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byKey(const Key('nutLongLive')));
    await t.pump(const Duration(milliseconds: 450));
    expect(goi.any((c) => c.method == 'pgAmLuong' && (c.arguments as Map)['phanTram'] == 30), true);
    expect(goi.where((c) => c.method == 'liveDoc').map((c) => (c.arguments as Map)['cau']), contains(cau['dich']));
    await t.pump(const Duration(milliseconds: 450));
    expect(goi.where((c) => c.method == 'liveDoc').length, 1); // cùng câu không đọc lại
    await t.tap(find.byKey(const Key('nutLongLive')));
    await t.pump(const Duration(milliseconds: 100));
    expect(goi.any((c) => c.method == 'pgAmLuong' && (c.arguments as Map)['phanTram'] == 100), true);
    expect(goi.last.method == 'liveNgungDoc' || goi.any((c) => c.method == 'liveNgungDoc'), true);
    await dong(t);
  });

  testWidgets('Tiếng gốc: chọn tiếng Nhật → bật lại phần nghe với ja', (t) async {
    await mo(t);
    await t.ensureVisible(find.byKey(const Key('nutTiengGocLive')));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byKey(const Key('nutTiengGocLive')));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Tự nhận'), findsOneWidget, reason: 'tờ chọn tiếng phải mở');
    await t.scrollUntilVisible(find.byKey(const Key('tiengLive_ja')), 100, scrollable: find.ancestor(of: find.text('Tự nhận'), matching: find.byType(Scrollable)).first);
    await t.pump(const Duration(milliseconds: 200));
    await t.tap(find.byKey(const Key('tiengLive_ja')));
    await t.pump(const Duration(milliseconds: 500));
    expect(goi.where((c) => c.method == 'liveBat').map((c) => (c.arguments as Map)['goc']), containsAllInOrder(['auto', 'ja']));
    await dong(t);
  });

  testWidgets('Không mở được → báo, không bật phần nghe', (t) async {
    moOk = false;
    await mo(t);
    expect(find.text('Không phát được'), findsOneWidget);
    expect(goi.any((c) => c.method == 'liveBat'), false);
    await dong(t);
  });

  // ---------- 1.7.8 nguồn nghe dự phòng ----------
  testWidgets('LI8 nhãn nguồn có chữ ở góc dưới video; gửi thứ tự nguồn + khoá Gemini + gói nghe cho lõi', (t) async {
    tt = {...tt, 'nguon': 'groq', 'nguonTt': {'groq': 'ok', 'gemini': 'ok', 'may': 'tai'}, 'suKien': [{'so': 1, 'id': 'groq', 'quayVe': false, 'bao': false}]};
    await mo(t);
    expect(find.byKey(const Key('nhanNguon_groq')), findsOneWidget);
    expect(find.text('Groq'), findsOneWidget);
    final bat = goi.firstWhere((c) => c.method == 'liveBat').arguments as Map;
    expect(bat['nguonNghe'], 'groq:1:0,gemini:1:1,may:1:1');
    expect(bat['quayVe'], true);
    expect(bat['vosk'], 'vosk-model-small-en-us-0.15');
    expect(bat.containsKey('khoaGemini'), true);
    expect(find.byKey(const Key('baoNguon_groq')), findsNothing); // nguồn ban đầu không báo
    await dong(t);
  });

  testWidgets('LI9 chuyển sang Gemini (bật chuông) → thẻ "Đã chuyển sang Gemini" + Đổi; quay về Groq → "Đã quay về Groq"', (t) async {
    tt = {...tt, 'nguon': 'groq', 'suKien': [{'so': 1, 'id': 'groq', 'quayVe': false, 'bao': false}]};
    await mo(t);
    tt = {...tt, 'nguon': 'gemini', 'suKien': [{'so': 1, 'id': 'groq', 'quayVe': false, 'bao': false}, {'so': 2, 'id': 'gemini', 'quayVe': false, 'bao': true}]};
    await t.pump(const Duration(milliseconds: 450));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Đã chuyển sang Gemini'), findsOneWidget);
    expect(find.byKey(const Key('nutDoiNguon')), findsOneWidget);
    expect(find.byKey(const Key('nhanNguon_gemini')), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    expect(find.text('Đã chuyển sang Gemini'), findsNothing); // tự ẩn
    tt = {...tt, 'nguon': 'groq', 'suKien': [{'so': 2, 'id': 'gemini', 'quayVe': false, 'bao': true}, {'so': 3, 'id': 'groq', 'quayVe': true, 'bao': true}]};
    await t.pump(const Duration(milliseconds: 450));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Đã quay về Groq'), findsOneWidget);
    expect(find.byKey(const Key('nutDoiNguon')), findsNothing);
    await dong(t);
  });

  testWidgets('LI9 nguồn tắt chuông → chuyển lặng lẽ, chỉ đổi nhãn', (t) async {
    tt = {...tt, 'nguon': 'groq', 'suKien': [{'so': 1, 'id': 'groq', 'quayVe': false, 'bao': false}]};
    await mo(t);
    tt = {...tt, 'nguon': 'gemini', 'suKien': [{'so': 2, 'id': 'gemini', 'quayVe': false, 'bao': false}]};
    await t.pump(const Duration(milliseconds: 450));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('Đã chuyển sang'), findsNothing);
    expect(find.byKey(const Key('nhanNguon_gemini')), findsOneWidget);
    await dong(t);
  });

  testWidgets('LI10 chưa có gói nghe → Cần tải … · 41 MB → Tải → thanh tải; xong → ẩn', (t) async {
    tt = {...tt, 'tt': 'tai', 'nguon': null, 'cau': null};
    var pt = 0;
    var dangTai = true;
    final cu = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    cu.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c);
      switch (c.method) {
        case 'pgMo':
          return {'ok': true, 'live': true, 'hls': 'h', 'tex': null};
        case 'liveTrangThai':
          return tt;
        case 'liveGoiTt':
          pt += 40;
          return {'dangTai': dangTai, 'phanTram': pt, 'loi': ''};
        default:
          return true;
      }
    });
    await mo(t);
    expect(find.text('Cần tải gói nghe tiếng Anh · 41\u00A0MB'), findsOneWidget);
    await t.tap(find.byKey(const Key('nutTaiGoi')));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('theTaiGoi')), findsOneWidget);
    expect(goi.any((c) => c.method == 'liveTaiGoi' && (c.arguments as Map)['vosk'] == 'vosk-model-small-en-us-0.15'), true);
    await t.pump(const Duration(milliseconds: 450));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.textContaining(RegExp(r'^(40|80)%$')), findsOneWidget);
    dangTai = false;
    tt = {...tt, 'tt': 'nghe', 'nguon': 'may'};
    await t.pump(const Duration(milliseconds: 450));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('theTaiGoi')), findsNothing);
    expect(find.byKey(const Key('nhanNguon_may')), findsOneWidget);
    expect(find.text('Trên máy'), findsOneWidget);
    await dong(t);
  });

  testWidgets('Tờ Nguồn nghe: tắt chuông Gemini, tắt nghe trên máy → lưu và báo lõi', (t) async {
    tt = {...tt, 'nguon': 'groq', 'nguonTt': {'groq': 'het', 'gemini': 'ok', 'may': 'tai'}};
    await mo(t);
    await t.ensureVisible(find.byKey(const Key('nutNguonLive')));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byKey(const Key('nutNguonLive')));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Hết lượt hôm nay'), findsOneWidget);
    expect(find.text('Chưa tải gói nghe'), findsOneWidget);
    await t.tap(find.byKey(const Key('chuongNguon_gemini')));
    await t.pump(const Duration(milliseconds: 200));
    await t.tap(find.byKey(const Key('batNguon_may')));
    await t.pump(const Duration(milliseconds: 300));
    final cuoi = goi.lastWhere((c) => c.method == 'liveNguon').arguments as Map;
    expect(cuoi['nguonNghe'], 'groq:1:0,gemini:1:0,may:0:1');
    final p = await SharedPreferences.getInstance();
    expect(p.getString('liveNguon'), 'groq:1:0,gemini:1:0,may:0:1');
    await dong(t);
  });
}
