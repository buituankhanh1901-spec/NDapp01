// 1.6.5: YouTube trong app — tự dọn mỗi tuần (D…), lịch sử (H…), link, khung phát không quảng cáo (G…),
// màn phát mới (M…), trang chủ / tìm kiếm (U…). Mã khớp danh sách lỗi đầu các file trong lib/.
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dich_song_ngu/tai_khoan.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/man_hinh_youtube.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'trinh_phat_test.dart' show KhungGia, pdGia;

typedef F = ({String ten, String id, int byte, int sua});

class LoiGia implements LoiPhatGoc {
  Completer<Map> cho = Completer();
  Map? tt = {'ms': 0, 'chay': true, 'loi': '', 'rong': 1280, 'cao': 720};
  bool nemLoi = false;
  int dongLan = 0;
  final List<String> goi = [];
  @override
  Future<Map> mo(String id, int ms) {
    goi.add('mo $ms');
    return cho.future;
  }
  @override
  Future<Map?> trangThai() async {
    if (nemLoi) throw PlatformException(code: 'x');
    return tt;
  }
  @override
  void tua(int ms) => goi.add('tua $ms');
  @override
  void chay(bool co) => goi.add('chay $co');
  @override
  void amLuong(int p) => goi.add('am $p');
  @override
  Future<void> nen(bool co) async => goi.add('nen $co');
  @override
  Future<String> thuNho(int r, int c) async => 'ok';
  @override
  void dong() => dongLan++;
  @override
  void tocDo(double t) => goi.add('tocDo $t');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final goi = <MethodCall>[];
  List<Object?> dsBd = [];
  Map? thLoi;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    goi.clear();
    dsBd = [];
    thLoi = null;
    DongCo.dangThuNho.value = false;
    taoKhungMacDinh = KhungGia.tao;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c);
      switch (c.method) {
        case 'ytThinhHanh':
          return thLoi ??
              {
                'muc': [
                  for (var i = 0; i < 5; i++) {'id': 'vid0000000$i', 'ten': 'Video số $i', 'kenh': 'Kênh $i', 'xem': 1200000, 'luc': '2 ngày trước', 'giay': 600, 'anh': ''}
                ],
                'tiep': null
              };
        case 'dsBanDich':
          return dsBd;
        case 'layPhuDeYoutube':
          return {'id': 'GJLlxj_dtq8', 'ma': 'en', 'ten': 'Tên video', 'bd': [1000, 5000], 'kt': [4000, 9000], 'chu': ['Hello there.', 'How are you?']};
      }
      return null;
    });
  });

  // ---------- D: tự dọn ----------
  test('D1 dọn lần mở đầu tiên từ 0 giờ thứ Hai, mở lại trong tuần không dọn', () {
    final thu2 = DateTime(2026, 11, 23, 0, 0, 5); // thứ Hai
    expect(dauTuan(DateTime(2026, 11, 25, 21)), DateTime(2026, 11, 23));
    expect(dauTuan(DateTime(2026, 11, 23)), DateTime(2026, 11, 23));
    expect(dauTuan(DateTime(2026, 11, 29, 23, 59)), DateTime(2026, 11, 23), reason: 'Chủ nhật vẫn thuộc tuần bắt đầu thứ Hai');
    expect(canDon(thu2, null), true);
    expect(canDon(thu2, DateTime(2026, 11, 22, 23).millisecondsSinceEpoch), true, reason: 'lần dọn cuối là tuần trước');
    expect(canDon(DateTime(2026, 11, 26), thu2.millisecondsSinceEpoch), false, reason: 'đã dọn tuần này');
  });

  test('D2 D3 chỉ xoá bản dịch trước thứ Hai, trừ Giữ lại / đang dịch / đang xem', () {
    final now = DateTime(2026, 11, 25);
    final cu = DateTime(2026, 11, 20).millisecondsSinceEpoch, moi = DateTime(2026, 11, 24).millisecondsSinceEpoch;
    final List<F> ds = [
      (ten: 'aaaaaaaaaaa_en_vi.json', id: 'aaaaaaaaaaa', byte: 1, sua: cu),
      (ten: 'bbbbbbbbbbb_en_vi.json', id: 'bbbbbbbbbbb', byte: 1, sua: moi),
      (ten: 'ccccccccccc_en_vi.json', id: 'ccccccccccc', byte: 1, sua: cu),
      (ten: 'ddddddddddd_en_vi.json', id: 'ddddddddddd', byte: 1, sua: cu),
    ];
    expect(chonXoa(ds, now, {'ccccccccccc'}, {'ddddddddddd'}), ['aaaaaaaaaaa_en_vi.json']);
  });

  test('D5 giờ máy bị lùi (lần dọn cuối ở tương lai) → không dọn', () {
    expect(canDon(DateTime(2026, 11, 25), DateTime(2027, 1, 1).millisecondsSinceEpoch), false);
  });

  test('D4 tự dọn xoá bản dịch cũ, KHÔNG xoá lịch sử xem; chạy lại trong tuần thì thôi', () async {
    await LichSu.ghi(const VideoYt(id: 'aaaaaaaaaaa', ten: 'A'), 5000);
    dsBd = [
      {'ten': 'aaaaaaaaaaa_en_vi.json', 'id': 'aaaaaaaaaaa', 'byte': 70000, 'sua': DateTime(2026, 11, 20).millisecondsSinceEpoch}
    ];
    final now = DateTime(2026, 11, 23, 8);
    await TuDon.chay({}, bayGio: now);
    final x = goi.where((c) => c.method == 'xoaBanDich').toList();
    expect(x.length, 1);
    expect((x.first.arguments as Map)['ds'], ['aaaaaaaaaaa_en_vi.json']);
    expect((await LichSu.doc()).length, 1, reason: 'lịch sử còn nguyên');
    await TuDon.chay({}, bayGio: now.add(const Duration(days: 2)));
    expect(goi.where((c) => c.method == 'xoaBanDich').length, 1, reason: 'không dọn lần 2 trong tuần');
  });

  // ---------- H: lịch sử ----------
  test('H1 xem lại → lên đầu, không trùng, giữ tên cũ khi mở bằng link; tối đa 200', () async {
    await LichSu.ghi(const VideoYt(id: 'aaaaaaaaaaa', ten: 'A', giay: 100), 1000);
    await LichSu.ghi(const VideoYt(id: 'bbbbbbbbbbb', ten: 'B'), 0);
    await LichSu.ghi(const VideoYt(id: 'aaaaaaaaaaa'), 50000);
    final ds = await LichSu.doc();
    expect(ds.map((m) => m.v.id), ['aaaaaaaaaaa', 'bbbbbbbbbbb']);
    expect(ds.first.v.ten, 'A');
    expect(ds.first.ms, 50000);
    expect(ds.first.phan, 0.5);
    for (var i = 0; i < 210; i++) {
      await LichSu.ghi(VideoYt(id: 'v${i.toString().padLeft(10, '0')}'), 0);
    }
    expect((await LichSu.doc()).length, LichSu.toiDa);
  });

  test('H2 lịch sử hỏng → rỗng, không văng', () async {
    SharedPreferences.setMockInitialValues({'lichSuXem': '{hỏng'});
    expect(await LichSu.doc(), isEmpty);
    SharedPreferences.setMockInitialValues({'lichSuXem': jsonEncode([1, 2])});
    expect(await LichSu.doc(), isEmpty);
  });

  test('Y2 mã video từ mọi dạng link; số lượt xem, độ dài', () {
    for (final s in ['https://youtu.be/dQw4w9WgXcQ?t=10', 'https://m.youtube.com/watch?v=dQw4w9WgXcQ&list=x', 'https://www.youtube.com/shorts/dQw4w9WgXcQ', 'dQw4w9WgXcQ', 'xem https://youtube.com/watch?v=dQw4w9WgXcQ']) {
      expect(maVideo(s), 'dQw4w9WgXcQ', reason: s);
    }
    expect(maVideo('diary of a ceo'), isNull);
    expect(luotXem(1234567), '1,2 Tr lượt xem');
    expect(luotXem(860000), '860 N lượt xem');
    expect(luotXem(95), '95 lượt xem');
    expect(doDai(3725), '1:02:05');
    expect(doDai(65), '1:05');
  });

  // ---------- G: khung phát không quảng cáo ----------
  test('BC1 BC2 BC3 máy chủ bắt xác minh: thử lại 1 lần, vẫn bị thì báo chặn, không chuyển trình phát nhúng; Thử lại chạy lại', () async {
    final l = LoiGia();
    final loi = <String>[];
    var duPhong = 0;
    l.cho.complete({'ok': false, 'loi': 'ContentNotAvailableException: Got error: "Sign in to confirm that you\'re not a bot"'});
    final k = KhungPhatTuDong('GJLlxj_dtq8', 5000, loi: l, taoDuPhong: (id, ms) {
      duPhong++;
      return KhungGia.tao(id, ms);
    }, nhip: const Duration(milliseconds: 50));
    k.loi.listen(loi.add);
    await Future<void>.delayed(const Duration(milliseconds: 1700));
    expect(l.goi.where((g) => g.startsWith('mo')).length, 2); // BC1
    expect(loi.last, 'biChan'); // BC2
    expect(laBiChan(loi.last), isTrue);
    expect(duPhong, 0);
    l.cho = Completer()..complete({'ok': true, 'tex': 1});
    await k.thuLai(); // BC3
    await Future<void>.delayed(Duration.zero);
    expect(l.goi.where((g) => g.startsWith('mo')).length, 3);
    expect(loi.last, '');
    k.dong();
  });

  test('BC4 đã đăng nhập (Khi bị chặn): bị chặn → thử bằng tài khoản 1 lần, vẫn bị → trình phát chính thức', () async {
    final thu = <bool>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      if (c.method == 'tkThu') thu.add((c.arguments as Map)['bat'] == true);
      return true;
    });
    TaiKhoan.ban.daDangNhap = true;
    TaiKhoan.ban.cheDo = CheDoTk.khiBiChan;
    final l = LoiGia();
    final loi = <String>[];
    var duPhong = 0;
    l.cho.complete({'ok': false, 'loi': 'Sign in to confirm you\'re not a bot'});
    final k = KhungPhatTuDong('GJLlxj_dtq8', 5000, loi: l, taoDuPhong: (id, ms) {
      duPhong++;
      return KhungGia.tao(id, ms);
    }, nhip: const Duration(milliseconds: 50));
    k.loi.listen(loi.add);
    await Future<void>.delayed(const Duration(milliseconds: 1800));
    expect(l.goi.where((g) => g.startsWith('mo')).length, 3); // lần đầu + thử lại + thử bằng tài khoản
    expect(thu, [true, false]); // bật gửi tài khoản đúng một lần rồi tắt
    expect(loi, contains('thuTk'));
    expect(duPhong, 1);
    expect(loi.last, '');
    k.dong();
    TaiKhoan.ban.daDangNhap = false;
  });

  test('HV1 video chỉ dành cho hội viên kênh → báo hoiVien, KHÔNG sang trình phát chính thức, 2,5 giây sau báo hết video (tự sang bài kế)', () async {
    final l = LoiGia();
    final loi = <String>[];
    var duPhong = 0, het = 0;
    l.cho.complete({'ok': false, 'loi': 'PaidContentException This video is only available for members of the channel of this video'});
    final k = KhungPhatTuDong('POD1fLzA-9g', 0, loi: l, taoDuPhong: (id, ms) {
      duPhong++;
      return KhungGia.tao(id, ms);
    }, nhip: const Duration(milliseconds: 50));
    k.loi.listen(loi.add);
    k.ketThuc.listen((_) => het++);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(loi.last, 'hoiVien');
    expect(duPhong, 0);
    expect(het, 0);
    await Future<void>.delayed(const Duration(milliseconds: 2600));
    expect(het, 1);
    expect(k.laGoc, true);
    k.dong();
  });

  test('G1 lấy luồng lỗi → tự chuyển sang trình phát dự phòng đúng chỗ đang xem, ghi hộp đen', () async {
    final l = LoiGia();
    final k = KhungPhatTuDong('GJLlxj_dtq8', 42000, loi: l, taoDuPhong: KhungGia.tao, nhip: const Duration(milliseconds: 50));
    l.cho.complete({'ok': false, 'loi': '403'});
    await Future.delayed(const Duration(milliseconds: 20));
    expect(k.laGoc, false);
    expect(KhungGia.cuoi!.batDau, 42000);
    expect(l.dongLan, 1);
    expect(await k.datNen(true), false, reason: 'G5');
    k.dong();
  });

  test('G1b đang phát mà lỗi → chuyển ở đúng vị trí đang phát; G4 lõi không trả lời thì bỏ qua', () async {
    final l = LoiGia();
    final k = KhungPhatTuDong('GJLlxj_dtq8', 0, loi: l, taoDuPhong: KhungGia.tao, nhip: const Duration(milliseconds: 50));
    final vt = <int>[];
    final s = k.viTriMs.listen(vt.add);
    l.cho.complete({'ok': true, 'tex': 3});
    await Future.delayed(const Duration(milliseconds: 20));
    l.tt = {'ms': 9000, 'chay': true, 'loi': '', 'rong': 1280, 'cao': 720};
    await Future.delayed(const Duration(milliseconds: 120));
    expect(vt.last, 9000);
    expect(k.coHinh, const Size(1280, 720));
    l.nemLoi = true;
    await Future.delayed(const Duration(milliseconds: 120));
    expect(k.laGoc, true, reason: 'G4');
    l.nemLoi = false;
    l.tt = {'ms': 9500, 'loi': 'ERROR_CODE_DECODING_FAILED'};
    await Future.delayed(const Duration(milliseconds: 120));
    expect(k.laGoc, false);
    expect(KhungGia.cuoi!.batDau, 9000);
    await s.cancel();
    k.dong();
  });

  test('G6 lỗi 403 khi đang phát → lấy luồng mới đúng chỗ (2 lần) rồi mới chuyển trình phát chính thức', () async {
    final l = LoiGia();
    final k = KhungPhatTuDong('GJLlxj_dtq8', 0, loi: l, taoDuPhong: KhungGia.tao, nhip: const Duration(milliseconds: 40));
    l.cho.complete({'ok': true, 'tex': 3});
    await Future.delayed(const Duration(milliseconds: 20));
    l.tt = {'ms': 59000, 'chay': true, 'loi': '', 'rong': 1280, 'cao': 720};
    await Future.delayed(const Duration(milliseconds: 100));
    l.tt = {'ms': 59000, 'loi': 'ERROR_CODE_IO_BAD_HTTP_STATUS: 403'};
    await Future.delayed(const Duration(milliseconds: 60));
    expect(k.laGoc, true, reason: 'lần đầu 403 chỉ lấy lại luồng');
    expect(l.goi.where((g) => g == 'mo 59000').length, greaterThanOrEqualTo(1));
    l.tt = {'ms': 60000, 'chay': true, 'loi': '', 'rong': 1280, 'cao': 720};
    await Future.delayed(const Duration(milliseconds: 100));
    expect(k.laGoc, true, reason: 'lấy lại xong thì phát tiếp bằng trình phát không quảng cáo');
    l.tt = {'ms': 60000, 'loi': '403'};
    await Future.delayed(const Duration(milliseconds: 400));
    expect(k.laGoc, false, reason: 'quá 2 lần thì chuyển');
    expect(l.goi.where((g) => g.startsWith('mo ')).length, 3);
    k.dong();
  });

  test('G7 hết video → báo ketThuc đúng một lần', () async {
    final l = LoiGia();
    final k = KhungPhatTuDong('GJLlxj_dtq8', 0, loi: l, taoDuPhong: KhungGia.tao, nhip: const Duration(milliseconds: 30));
    var n = 0;
    final s = k.ketThuc.listen((_) => n++);
    l.cho.complete({'ok': true, 'tex': 3});
    l.tt = {'ms': 100000, 'chay': false, 'het': true, 'loi': '', 'rong': 1280, 'cao': 720};
    await Future.delayed(const Duration(milliseconds: 200));
    expect(n, 1);
    expect(k.daHet, true);
    await s.cancel();
    k.dong();
  });

  test('G3 đóng màn phát khi đang lấy luồng → lõi được bảo dừng, không phát ở nền', () async {
    final l = LoiGia();
    final k = KhungPhatTuDong('GJLlxj_dtq8', 0, loi: l, taoDuPhong: KhungGia.tao);
    k.dong();
    l.cho.complete({'ok': true, 'tex': 1});
    await Future.delayed(const Duration(milliseconds: 20));
    expect(l.dongLan, greaterThanOrEqualTo(2));
    expect(l.goi.where((g) => g.startsWith('am')), isEmpty);
  });

  // ---------- M: màn phát ----------
  testWidgets('M1 M2 mở từ Chia sẻ chưa có phụ đề → video phát ngay, lấy phụ đề ở nền rồi tự bấm Dịch', (t) async {
    await t.pumpWidget(const MaterialApp(home: ManHinhPhat(pd: PhuDeVideo(id: 'GJLlxj_dtq8'), tuDich: true)));
    expect(find.byKey(const Key('khungGia')), findsOneWidget);
    await t.pumpAndSettle();
    expect(goi.where((c) => c.method == 'layPhuDeYoutube').length, 1);
    expect(goi.where((c) => c.method == 'batDauDichBai').length, 1);
    expect(find.text('Hello there.'), findsWidgets);
    await t.pumpWidget(const SizedBox());
    await t.pumpAndSettle();
  });

  testWidgets('M3 xoay ngang: video phủ kín, nút 1/2 dòng đổi và nhớ', (t) async {
    t.view.physicalSize = const Size(844, 390);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pdGia(5))));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('manNgang')), findsOneWidget);
    await t.tap(find.byKey(const Key('nutHaiDong')));
    await t.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getBool('phuDeHaiDong'), true);
    await t.pumpWidget(const SizedBox());
    await t.pumpAndSettle();
  });

  testWidgets('M4 cửa sổ nhỏ: chỉ video + phụ đề', (t) async {
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pdGia(5))));
    await t.pumpAndSettle();
    DongCo.dangThuNho.value = true;
    await t.pump();
    expect(find.byKey(const Key('manThuNho')), findsOneWidget);
    expect(find.byKey(const Key('hangNutK')), findsNothing);
    DongCo.dangThuNho.value = false;
    await t.pump();
    expect(find.byKey(const Key('hangNutK')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pumpAndSettle();
  });

  testWidgets('M5 ghi lịch sử chỗ đang xem khi đóng', (t) async {
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pdGia(5), video: const VideoYt(id: 'GJLlxj_dtq8', ten: 'Tên', giay: 100))));
    await t.pumpAndSettle();
    KhungGia.cuoi!.vt.add(30000);
    await t.pump();
    await t.pumpWidget(const SizedBox());
    await t.pumpAndSettle();
    final ds = await LichSu.doc();
    expect(ds.first.v.ten, 'Tên');
    expect(ds.first.ms, 30000);
  });

  // ---------- U: trang chủ, tìm kiếm ----------
  testWidgets('U1 tải Thịnh hành lỗi → chữ báo + nút Thử lại', (t) async {
    thLoi = {'loi': 'ReCaptchaException'};
    await t.pumpWidget(const MaterialApp(home: ManHinhYoutube()));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('trangChuLoi')), findsOneWidget);
    thLoi = null;
    await t.tap(find.text('Thử lại'));
    await t.pumpAndSettle();
    expect(find.text('Video số 0'), findsOneWidget);
  });

  testWidgets('U3 dán link vào ô tìm → mở thẳng video', (t) async {
    await t.pumpWidget(const MaterialApp(home: ManHinhYoutube()));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('timK')).first);
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('oTim')), 'https://youtu.be/GJLlxj_dtq8');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    expect(find.byType(ManHinhPhat), findsOneWidget);
    expect(goi.where((c) => c.method == 'ytTim'), isEmpty);
  });

  testWidgets('U5 Đã dịch: bấm Giữ lại đổi icon ngay và nhớ', (t) async {
    dsBd = [
      {'ten': 'aaaaaaaaaaa_en_vi.json', 'id': 'aaaaaaaaaaa', 'byte': 70000, 'sua': 1}
    ];
    await t.pumpWidget(const MaterialApp(home: ManHinhYoutube()));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('theK_3')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('moDaDich')), 200, scrollable: find.descendant(of: find.byKey(const Key('dsCuaToi')), matching: find.byType(Scrollable)).first);
    await t.ensureVisible(find.byKey(const Key('moDaDich')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('moDaDich')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('dongTuDon')), findsOneWidget);
    expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('giu_aaaaaaaaaaa')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('giu_aaaaaaaaaaa')));
    await t.pumpAndSettle();
    final nut = t.widget<IconButton>(find.byKey(const Key('giu_aaaaaaaaaaa')));
    expect((nut.icon as Icon).icon, Icons.bookmark);
    expect(await LichSu.docGiu(), {'aaaaaaaaaaa'});
  });
}
