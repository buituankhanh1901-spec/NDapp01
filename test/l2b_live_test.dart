// LUỒNG 2B — V. Live + X22 (thanh nhỏ → Live → thoát) + X32 phần Live.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart' show taoKhungMacDinh;
import 'package:dich_song_ngu/man_hinh_ai.dart';
import 'package:dich_song_ngu/man_hinh_live.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/man_hinh_youtube.dart';
import 'package:dich_song_ngu/nguon_nghe.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'l2b_chung.dart';
import 'phien_phat_test.dart' show KhungGoc;

const cau = {'bd': 1000, 'kt': 4000, 'goc': 'We will land on the moon.', 'dich': 'Chúng ta sẽ hạ cánh lên mặt trăng.'};
const cauMoi = {'bd': 9000, 'kt': 12000, 'goc': 'Next question.', 'dich': 'Câu hỏi tiếp theo.'};
const vLive = VideoYt(id: 'livelive001', ten: 'Họp báo trực tiếp', kenh: 'Space Today', xem: 12408, kenhUrl: 'https://www.youtube.com/channel/UCspace0000000000000000', live: true);

late Map<String, Object?> tt;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    caiMock();
    tt = {'tt': 'nghe', 'tre': 30000, 'chay': true, 'dem': false, 'hetLive': false, 'cau': cau, 'cauMoi': cauMoi, 'nguon': 'groq'};
    tra['pgMo'] = {'ok': true, 'live': true, 'hls': 'https://x/master.m3u8', 'tex': null};
    tra['liveBat'] = 'nghe';
    tra['liveTrangThai'] = (_) => tt;
  });

  Future<void> p(WidgetTester t, [int lan = 3]) async {
    for (var i = 0; i < lan; i++) {
      await t.pump(const Duration(milliseconds: 450));
    }
  }

  Future<void> moLive(WidgetTester t) async {
    manHinh(t);
    await t.pumpWidget(app(const ManHinhLive(video: vLive)));
    await p(t);
  }

  Future<void> dong(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('V1a mọi nút Live bấm được; Phụ đề tắt/bật; Lồng tiếng bật (tiếng gốc 30%) / tắt (100% + ngừng đọc)', (t) async {
    await moLive(t);
    for (final k in ['nutDichLive', 'nutNguonLive', 'nutLongLive', 'nutTiengGocLive']) {
      debugPrint('L2B $k ${t.getRect(find.byKey(Key(k)))}');
    }
    for (final k in ['nutDichLive', 'nutNguonLive', 'nutKhopLive', 'nutToanManLive', 'nutThuNhoLive', 'nutTheoDoiLive']) {
      bamDuoc(find.byKey(Key(k)), ly: k);
    }
    // Lồng tiếng / Tiếng gốc nằm ngoài mép phải màn 392 điểm (phải vuốt ngang mới thấy)
    await t.ensureVisible(find.byKey(const Key('nutLongLive')));
    await p(t, 1);
    expect(find.byKey(const Key('phuDeLive')), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('nutDichLive')));
    await p(t, 1);
    await t.tap(find.byKey(const Key('nutDichLive')));
    await p(t, 1);
    expect(find.byKey(const Key('phuDeLive')), findsNothing);
    await t.tap(find.byKey(const Key('nutDichLive')));
    await p(t, 1);
    expect(find.byKey(const Key('phuDeLive')), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('nutLongLive')));
    await p(t, 1);
    await t.tap(find.byKey(const Key('nutLongLive')));
    await p(t, 2);
    expect((lenh('pgAmLuong').last.arguments as Map)['phanTram'], 30);
    expect(lenh('liveDoc'), isNotEmpty, reason: 'bật lồng tiếng không đọc câu đang hiện');
    await t.tap(find.byKey(const Key('nutLongLive')));
    await p(t, 1);
    expect((lenh('pgAmLuong').last.arguments as Map)['phanTram'], 100);
    expect(lenh('liveNgungDoc'), isNotEmpty);
    await dong(t);
  });

  testWidgets('V1b chọn tiếng gốc → bật lại phần nghe với tiếng mới; Trực tiếp ↔ Khớp phụ đề', (t) async {
    await moLive(t);
    await t.ensureVisible(find.byKey(const Key('nutTiengGocLive')));
    await p(t, 1);
    await t.tap(find.byKey(const Key('nutTiengGocLive')));
    await p(t, 2);
    await t.ensureVisible(find.byKey(const Key('tiengLive_ja')));
    await p(t, 2);
    bamDuoc(find.byKey(const Key('tiengLive_ja')));
    await t.tap(find.byKey(const Key('tiengLive_ja')));
    await p(t, 2);
    expect((lenh('liveBat').last.arguments as Map)['goc'], 'ja');
    await t.tap(find.byKey(const Key('nutKhopLive')));
    await p(t, 1);
    expect(lenh('liveTrucTiep'), hasLength(1));
    expect(find.text('Câu hỏi tiếp theo.'), findsOneWidget);
    await t.tap(find.byKey(const Key('nutKhopLive')));
    await p(t, 1);
    expect(lenh('liveKhop'), hasLength(1));
    await dong(t);
  });

  testWidgets('V1c Nguồn nghe: mở bảng, tắt/bật từng nguồn, chuông, tự quay về → gửi lõi; tắt HẾT nguồn thì có chặn/báo không?', (t) async {
    await moLive(t);
    await t.tap(find.byKey(const Key('nutNguonLive')));
    await p(t, 2);
    expect(find.byType(ToNguonNghe), findsOneWidget);
    await t.tap(find.byKey(const Key('nguonQuayVe')));
    await p(t, 1);
    expect((lenh('liveNguon').last.arguments as Map)['quayVe'], isFalse);
    await t.tap(find.byKey(const Key('chuongNguon_gemini')));
    await p(t, 1);
    for (final id in ['groq', 'gemini', 'may']) {
      await t.tap(find.byKey(Key('batNguon_$id')));
      await p(t, 1);
    }
    final chuoi = (lenh('liveNguon').last.arguments as Map)['nguonNghe'] as String;
    expect(chuoi.split(',').any((x) => x.split(':')[1] == '1'), isTrue, reason: 'cho tắt cả 3 nguồn nghe ($chuoi) — live sẽ không có phụ đề mà không báo gì');
    await dong(t);
  });

  testWidgets('V1d cần tải gói nghe → thẻ + Tải → thanh tải; sự kiện chuyển nguồn (có chuông) → thẻ "Đã chuyển sang" + Đổi', (t) async {
    tt = {...tt, 'tt': 'tai'};
    await moLive(t);
    bamDuoc(find.byKey(const Key('nutTaiGoi')));
    tra['liveGoiTt'] = {'dangTai': true, 'phanTram': 40};
    await t.tap(find.byKey(const Key('nutTaiGoi')));
    await p(t, 2);
    expect(lenh('liveTaiGoi'), hasLength(1));
    expect(find.byKey(const Key('theTaiGoi')), findsOneWidget);
    tra['liveGoiTt'] = {'dangTai': false};
    tt = {...tt, 'tt': 'nghe', 'suKien': [{'so': 1, 'id': 'groq'}]};
    await p(t, 2);
    tt = {...tt, 'suKien': [{'so': 1, 'id': 'groq'}, {'so': 2, 'id': 'gemini', 'bao': true}]};
    await p(t, 2);
    expect(find.byKey(const Key('baoNguon_gemini')), findsOneWidget);
    await t.tap(find.byKey(const Key('nutDoiNguon')));
    await p(t, 2);
    expect(find.byType(ToNguonNghe), findsOneWidget);
    await dong(t);
  });

  testWidgets('V1e thiếu khoá → ô Cần khoá + Nhập khoá → Cổng AI; quay về → bật lại phần nghe', (t) async {
    tt = {...tt, 'tt': 'khoa'};
    await moLive(t);
    final truoc = lenh('liveBat').length;
    await t.tap(find.byKey(const Key('nutNhapKhoaLive')));
    await p(t, 3);
    expect(find.byType(ManHinhAi), findsOneWidget);
    khoaDieuHuong.currentState!.pop();
    await p(t, 3);
    expect(lenh('liveBat').length, truoc + 1);
    await dong(t);
  });

  testWidgets('V1f toàn màn hình → nút thu nhỏ/Quay lại thoát toàn màn (không thoát Live); Theo dõi kênh', (t) async {
    await moLive(t);
    await t.tap(find.byKey(const Key('nutToanManLive')));
    await p(t, 1);
    expect(find.byKey(const Key('nutDichLive')), findsNothing);
    await t.tap(find.byKey(const Key('nutThuNhoLive')));
    await p(t, 1);
    expect(find.byKey(const Key('nutDichLive')), findsOneWidget);
    await t.tap(find.byKey(const Key('nutTheoDoiLive')));
    await p(t, 1);
    expect(await KhoRieng.dangTheoDoi(vLive.kenhUrl), isTrue);
    await dong(t);
  });

  testWidgets('V1g live chậm chưa đủ → dừng hình đếm ngược rồi phát', (t) async {
    tt = {...tt, 'tre': 10000};
    await moLive(t);
    expect(find.byKey(const Key('demLive')), findsOneWidget);
    expect((lenh('pgChay').first.arguments as Map)['co'], isFalse);
    await t.pump(const Duration(seconds: 22));
    await p(t);
    expect(find.byKey(const Key('demLive')), findsNothing);
    expect((lenh('pgChay').last.arguments as Map)['co'], isTrue);
    await dong(t);
  });

  testWidgets('V1h thoát Live → ngừng nghe, ngừng đọc, đóng trình phát (không còn tiếng)', (t) async {
    await moLive(t);
    await dong(t);
    expect(goi.map((c) => c.method), containsAll(['liveDung', 'liveNgungDoc', 'pgDong']));
    final sau = goi.length;
    await t.pump(const Duration(seconds: 2));
    expect(goi.length, sau, reason: 'đã thoát mà vẫn hỏi lõi');
  });

  testWidgets('V1i live kết thúc → "Xem lại" mở video thường; lệnh đóng trình phát của màn Live KHÔNG được gửi sau khi video Xem lại đã mở', (t) async {
    tt = {...tt, 'hetLive': true};
    manHinh(t);
    await t.pumpWidget(app(Builder(builder: (c) => Scaffold(body: Center(child: TextButton(key: const Key('vao'), onPressed: () => moVideoYt(c, vLive), child: const Text('vào')))))));
    await t.tap(find.byKey(const Key('vao')));
    await p(t, 3);
    expect(find.byKey(const Key('hetLive')), findsOneWidget);
    await t.tap(find.byKey(const Key('nutXemLaiLive')));
    await t.pump();
    await t.pump();
    final luc = goi.length;
    expect(find.byType(ManHinhPhat), findsOneWidget);
    await p(t, 3);
    final dongSau = [for (var i = luc; i < goi.length; i++) goi[i]].where((c) => c.method == 'pgDong' && c.arguments == null).toList();
    expect(dongSau, isEmpty,
        reason: 'màn Live đóng SAU khi video Xem lại đã mở và gửi "pgDong" không kèm lượt → lõi (MainActivity.kt:263) đóng luôn trình phát của video Xem lại');
  });

  testWidgets('X22 đang nghe ở thanh nhỏ (40 giây) → mở Live: tắt thanh nhỏ, ghi chỗ đang nghe; thoát Live: không còn tiếng', (t) async {
    manHinh(t);
    await t.pumpWidget(app(Builder(builder: (c) => Scaffold(body: Center(child: TextButton(key: const Key('vao'), onPressed: () => moVideoYt(c, vLive), child: const Text('vào')))))));
    final pp = PhienPhat.ban;
    pp.vaoMan();
    pp.moKhung(const VideoYt(id: 'mini0000001', ten: 'Đang nghe', giay: 300), 0, taoKhungMacDinh);
    final k = KhungGoc.cuoiGoc!;
    k.vt.add(40000);
    await t.pump();
    pp.roiMan(pp.khung!);
    await t.pump();
    expect(find.byKey(const Key('thanhPhatNho')), findsOneWidget);
    await t.tap(find.byKey(const Key('vao')));
    await p(t, 3);
    expect(k.daDong, isTrue, reason: 'hai tiếng chồng nhau');
    expect(find.byKey(const Key('thanhPhatNho')), findsNothing);
    expect((await LichSu.doc()).firstWhere((m) => m.v.id == 'mini0000001').ms, 40000);
    khoaDieuHuong.currentState!.pop();
    await p(t, 3);
    expect(goi.map((c) => c.method), containsAll(['liveDung', 'pgDong']));
    expect(pp.video, isNull);
  });

  testWidgets('X32 Live mở lỗi (mất mạng) → báo + có nút Thử lại', (t) async {
    tra['pgMo'] = {'ok': false, 'loi': 'IOException mạng'};
    await moLive(t);
    expect(find.text('Không phát được'), findsOneWidget);
    expect(find.text('Thử lại'), findsOneWidget, reason: 'mở live lỗi chỉ hiện "Không phát được", không có nút Thử lại — phải thoát ra vào lại');
    await dong(t);
  });

  testWidgets('X31 xoay ngang màn Live: không tràn', (t) async {
    await moLive(t);
    xoay(t, true);
    await p(t, 2);
    khongVang(t);
    xoay(t, false);
    await p(t, 2);
    khongVang(t);
    await dong(t);
  });
}
