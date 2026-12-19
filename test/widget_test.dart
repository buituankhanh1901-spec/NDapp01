// Bài kiểm tra logic + luồng bấm chính (giả lập lõi Kotlin).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/cau_hinh.dart';
import 'package:dich_song_ngu/chu.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/hop_den.dart';
import 'package:dich_song_ngu/main.dart';
import 'package:dich_song_ngu/man_hinh_video.dart';
import 'package:dich_song_ngu/man_hinh_chinh.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/man_hinh_youtube.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'trinh_phat_test.dart' show KhungGia;

final List<MethodCall> daGoi = [];
bool coMoHinh = false;
List<Map<String, Object>> soGia = [];
String traBatDau = 'ok';
bool dangChay = false;
String traThuGiong = 'ok';
Map<String, String>? moHinhSua;
String? linkCho;
String traLoiPhuDe = '';
int soDoanGia = 300;

/// Vùng cuộn dọc của màn hình trên cùng (bỏ qua vùng cuộn ngang bên trong ô nhập chữ).
/// Danh sách cuộn dọc của màn hình (bỏ qua phần cuộn bên trong ô nhập nhiều dòng).
/// 1.6.5: màn dán link cũ chỉ còn mở cho link lạ → bài kiểm tra mở thẳng.
Future<void> moManVideo(WidgetTester t) async {
  Navigator.of(t.element(find.byType(ManHinhChinh))).push(MaterialPageRoute(builder: (_) => const ManHinhVideo(goc: 'en')));
  await t.pumpAndSettle();
}

Finder cuonDoc() => find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down && w.restorationId != 'editable').last;

void giaLapLoi() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
    daGoi.add(c);
    switch (c.method) {
      case 'trangThaiMoHinh':
        return {'daCo': coMoHinh, 'dangTai': false, 'phanTram': 0, 'loi': ''};
      case 'dangChay':
        return dangChay;
      case 'batDau':
        if (traBatDau == 'ok') dangChay = true;
        return traBatDau;
      case 'dung':
        dangChay = false;
        return null;
      case 'thuAi':
        final cu = (c.arguments as Map)['aiModel'] == 'llama-3.3-70b-versatile';
        return {'ok': true, 'kq': 'Bờ sông lầy lội sau cơn mưa.', 'ms': 420, 'camXuc': 'binhthuong', 'moHinhMoi': cu ? 'openai/gpt-oss-120b' : null};
      case 'thuPhienDich':
        final a = c.arguments as Map;
        final cu = a['aiModel'] == 'llama-3.3-70b-versatile';
        final coSkill = (a['pd_skill'] as String).contains('ĐÚNG NGHĨA');
        return {'ok': coSkill, 'dich': coSkill ? 'Chúng tôi ngồi bên bờ sông cả buổi chiều. Bờ sông lầy lội sau cơn mưa.' : 'thiếu skill',
          'conLai': 'and the water was', 'ms': 900, 'camXuc': 'binhthuong', 'moHinhMoi': cu ? 'openai/gpt-oss-120b' : null};
      case 'soThuatNgu':
        return soGia;
      case 'xoaThuatNgu':
        final muc = (c.arguments as Map)['muc'];
        soGia = muc == null ? [] : soGia.where((m) => m['goc'] != muc).toList();
        return soGia.length;
      case 'thuWhisper':
        final ok = (c.arguments as Map)['khoa'] == 'gsk_dung';
        return {'ok': ok, 'loi': ok ? '' : 'Khoá sai (401)'};
      case 'dsMoHinhAi':
        return {'ds': ['openai/gpt-oss-120b', 'qwen/qwen3.6-27b', 'openai/gpt-oss-20b', 'allam-2-7b'], 'loi': ''};
      case 'moHinhDaSua':
        final m = moHinhSua;
        moHinhSua = null;
    soGia = [{'goc': 'Iron Man', 'dich': 'Người Sắt', 'lan': 3}, {'goc': 'Nexora', 'dich': 'Nexora', 'lan': 1}];
        return m;
      case 'dsGiongMay':
        return [
          {'ten': 'vi-vn-x-gft-local', 'mang': false, 'chatLuong': 400, 'thieu': false},
          {'ten': 'vi-vn-x-vie-network', 'mang': true, 'chatLuong': 400, 'thieu': false},
        ];
      case 'dsGiongEleven':
        return {
          'ds': [
            {'id': 'v_nu', 'ten': 'Sarah', 'gioiTinh': 'nu', 'moTa': 'american'},
            {'id': 'v_nam', 'ten': 'Adam', 'gioiTinh': 'nam', 'moTa': ''},
          ],
          'loi': ''
        };
      case 'ngheThuGiong':
        return traThuGiong;
      case 'layTron':
        return dangChay ? {'goc': 0.6, 'doc': 0.8, 'mucGoc': 0.55, 'mucDoc': 0.95, 'dangNoi': true, 'nacGoc': 15, 'nacDoc': 7} : null;
      case 'thuGiongDoc':
        return traThuGiong;
      case 'thongTinMay':
        return 'Test phone';
      case 'linkChiaSe':
        final l = linkCho;
        linkCho = null;
        return l;
      case 'layPhuDeYoutube':
        final a = c.arguments as Map;
        if (traLoiPhuDe.isNotEmpty) return {'id': 'GJLlxj_dtq8', 'loi': traLoiPhuDe, 'lyDo': 'x'};
        if (!(a['link'] as String).contains('youtu')) return {'id': '', 'loi': 'khongPhaiLink'};
        return {
          'id': 'GJLlxj_dtq8', 'loi': '', 'lyDo': '', 'tuBoNho': false, 'ma': 'en', 'ten': 'English', 'tuDong': true,
          'cacRanh': ['en (tự động)', 'fr', 'de (tự động)'],
          'bd': [for (var i = 0; i < soDoanGia; i++) i * 4000],
          'kt': [for (var i = 0; i < soDoanGia; i++) i * 4000 + 3800],
          'chu': [for (var i = 0; i < soDoanGia; i++) 'and this is caption number $i which can be quite a long line of spoken words'],
        };
      case 'nhatKy':
        return List.generate(300, (i) => 'dòng lõi $i').join('\n');
    }
    return null;
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    daGoi.clear();
    coMoHinh = false;
    traBatDau = 'ok';
    dangChay = false;
    traThuGiong = 'ok';
    moHinhSua = null;
    linkCho = null;
    traLoiPhuDe = '';
    soDoanGia = 300;
    SharedPreferences.setMockInitialValues({});
    giaLapLoi();
  });

  // ---------- 1.6.0: video YouTube ----------
  test('V1 đổi giờ: phút:giây và giờ:phút:giây', () {
    expect(gioPhut(0), '00:00');
    expect(gioPhut(65400), '01:05');
    expect(gioPhut(3723000), '1:02:03');
  });

  test('V2 đọc kết quả lõi thiếu/lệch danh sách không làm hỏng app', () {
    final r = PhuDeVideo.tuMap({'bd': [1, 2, 3], 'kt': [5, 6], 'chu': ['a', 'b', 'c']}, 10);
    expect(r.doan.length, 2);
    expect(r.daiMs, 6);
    expect(PhuDeVideo.tuMap({}, 0).doan, isEmpty);
  });

  testWidgets('V3 bấm thẻ video → dán link → lấy phụ đề → hiện tóm tắt và danh sách', (t) async {
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    await moManVideo(t);
    await t.enterText(find.byKey(const Key('oLink')), 'https://youtu.be/GJLlxj_dtq8?si=x');
    await t.tap(find.byKey(const Key('nutLayPhuDe')));
    await t.pumpAndSettle();
    expect(find.textContaining('300 ${Chu.doan}'), findsOneWidget);
    expect(find.textContaining(Chu.phuDeTuDong), findsOneWidget);
    expect(find.text('00:04'), findsOneWidget);
    final goi = daGoi.lastWhere((c) => c.method == 'layPhuDeYoutube').arguments as Map;
    expect(goi['goc'], 'en');
    expect(HopDen.dong.any((d) => d.contains('300 đoạn')), true);
  });

  testWidgets('V4 link sai và các lỗi YouTube → báo bằng lời dễ hiểu, không có danh sách', (t) async {
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    await moManVideo(t);
    await t.enterText(find.byKey(const Key('oLink')), 'https://vimeo.com/1');
    await t.tap(find.byKey(const Key('nutLayPhuDe')));
    await t.pumpAndSettle();
    expect(find.text(Chu.loiPhuDe['khongPhaiLink']!), findsOneWidget);
    for (final ma in Chu.loiPhuDe.keys) {
      traLoiPhuDe = ma;
      await t.enterText(find.byKey(const Key('oLink')), 'https://youtu.be/GJLlxj_dtq8');
      await t.tap(find.byKey(const Key('nutLayPhuDe')));
      await t.pumpAndSettle();
      expect(find.text(Chu.loiPhuDe[ma]!), findsOneWidget, reason: ma);
      expect(find.byKey(const Key('dongPhuDe')), findsNothing);
    }
    traLoiPhuDe = 'maLaChuaBiet';
    await t.tap(find.byKey(const Key('nutLayPhuDe')));
    await t.pumpAndSettle();
    expect(find.text(Chu.loiPhuDe['khongDocDuoc']!), findsOneWidget);
  });

  testWidgets('V5 mở app bằng nút Chia sẻ của YouTube → mở thẳng trình phát, lấy phụ đề, tự bấm Dịch (1.6.5 C)', (t) async {
    taoKhungMacDinh = KhungGia.tao;
    linkCho = 'Video hay https://youtu.be/GJLlxj_dtq8';
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    expect(find.byType(ManHinhPhat), findsOneWidget);
    expect(daGoi.where((c) => c.method == 'layPhuDeYoutube').length, 1);
    expect(daGoi.where((c) => c.method == 'batDauDichBai').length, 1, reason: 'tự dịch');
    await t.binding.handlePopRoute(); // nút Quay lại của điện thoại
    await t.pumpAndSettle();
    expect(find.byType(ManHinhYoutube), findsOneWidget, reason: 'quay lại là trang chủ YouTube');
  });

  testWidgets('V6 đang mở app thì được chia sẻ thêm link → thay bằng trình phát mới, không chồng 2 màn', (t) async {
    taoKhungMacDinh = KhungGia.tao;
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('theVideo')));
    await t.pumpAndSettle();
    expect(find.byType(ManHinhYoutube), findsOneWidget);
    linkCho = 'https://youtu.be/GJLlxj_dtq8';
    for (var i = 0; i < 2; i++) {
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
          DongCo.kenh.name, DongCo.kenh.codec.encodeMethodCall(const MethodCall('coLinkMoi')), (_) {});
      await t.pumpAndSettle();
      linkCho = 'https://youtu.be/GJLlxj_dtq8';
    }
    expect(find.byType(ManHinhPhat), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(ManHinhYoutube), findsOneWidget, reason: 'chỉ một trình phát, quay lại là trang YouTube');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('theVideo')), findsOneWidget);
  });

  testWidgets('1.9.5 mở app → vào thẳng trang Video; Quay lại thì về trang Dịch', (t) async {
    taoKhungMacDinh = KhungGia.tao;
    ManHinhChinh.moVideoKhiMo = true;
    addTearDown(() => ManHinhChinh.moVideoKhiMo = false);
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    expect(find.byType(ManHinhYoutube), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('theVideo')), findsOneWidget);
  });

  testWidgets('1.9.5 mở app vào trang Video rồi được chia sẻ link → trình phát nằm trên trang Video', (t) async {
    taoKhungMacDinh = KhungGia.tao;
    ManHinhChinh.moVideoKhiMo = true;
    addTearDown(() => ManHinhChinh.moVideoKhiMo = false);
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    linkCho = 'https://youtu.be/GJLlxj_dtq8';
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
        DongCo.kenh.name, DongCo.kenh.codec.encodeMethodCall(const MethodCall('coLinkMoi')), (_) {});
    await t.pumpAndSettle();
    expect(find.byType(ManHinhPhat), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(ManHinhYoutube), findsOneWidget);
  });

  testWidgets('V8 link không phải YouTube được chia sẻ → màn video cũ báo lỗi bằng lời', (t) async {
    linkCho = 'https://vimeo.com/1';
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    expect(find.byType(ManHinhVideo), findsOneWidget);
  });

  testWidgets('V7 video 3 tiếng (3.000 đoạn) cuộn tới cuối không lỗi', (t) async {
    soDoanGia = 3000;
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    await moManVideo(t);
    await t.enterText(find.byKey(const Key('oLink')), 'https://youtu.be/GJLlxj_dtq8');
    await t.tap(find.byKey(const Key('nutLayPhuDe')));
    await t.pumpAndSettle();
    final st = t.state<ScrollableState>(find.descendant(of: find.byKey(const Key('dsPhuDe')), matching: find.byType(Scrollable)).first);
    for (var i = 0; i < 30 && st.position.pixels < st.position.maxScrollExtent - 1 || i == 0; i++) {
      st.position.jumpTo(st.position.maxScrollExtent);
      await t.pumpAndSettle();
    }
    expect(find.text('3:19:56'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  test('Hộp đen giữ tối đa 400 dòng', () {
    HopDen.xoa();
    for (var i = 0; i < 500; i++) {
      HopDen.ghi('TT', 'dòng $i');
    }
    expect(HopDen.dong.length, kNhatKyToiDa);
    expect(HopDen.dong.last, contains('dòng 499'));
    expect(HopDen.gop(thongTinMay: 'máy', nhatKyLoi: 'lõi'), allOf(contains('máy'), contains('lõi')));
  });

  test('Đọc trạng thái mô hình', () {
    final t = TrangThaiMoHinh.tuMap({'daCo': true, 'dangTai': false, 'phanTram': 50});
    expect(t.daCo, true);
    expect(t.phanTram, 50);
  });

  test('Mỗi ngôn ngữ có mô hình Vosk riêng, mã không trùng', () {
    final ma = kNgonNguGoc.map((n) => n.ma).toSet();
    expect(ma.length, kNgonNguGoc.length);
    for (final n in kNgonNguGoc) {
      expect(n.vosk, startsWith('vosk-model-'));
    }
  });

  testWidgets('Chưa tải mô hình → bấm Bắt đầu báo cần tải', (t) async {
    traBatDau = 'canTai';
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Tải về'), 150, scrollable: find.byType(Scrollable).first);   // 1.6.11: có thẻ Ủng hộ phía trên
    expect(find.text('Tải về'), findsOneWidget);
    await t.tap(find.byKey(const Key('nutBatDau')));
    await t.pumpAndSettle();
    expect(find.textContaining('Cần tải bộ nhận giọng'), findsOneWidget);
  });

  testWidgets('Bắt đầu → hiện nút Dừng → Dừng → quay lại nút Bắt đầu', (t) async {
    coMoHinh = true;
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Đã sẵn sàng'), 150, scrollable: find.byType(Scrollable).first);
    expect(find.text('Đã sẵn sàng'), findsOneWidget);
    await t.tap(find.byKey(const Key('nutBatDau')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('nutDung')), findsOneWidget);
    final bd = daGoi.firstWhere((c) => c.method == 'batDau');
    expect(bd.arguments['nguon'], 'app');
    expect(bd.arguments['vosk'], 'vosk-model-small-en-us-0.15');
    expect(bd.arguments['dich'], 'vi');
    expect(bd.arguments['cachDich'], 'online');
    await t.tap(find.byKey(const Key('nutDung')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('nutBatDau')), findsOneWidget);
  });

  testWidgets('Đã chọn dịch Offline thì gửi đúng cách dịch cho lõi', (t) async {
    coMoHinh = true;
    SharedPreferences.setMockInitialValues({'cachDich': 'offline'});
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    expect(find.textContaining('Offline'), findsOneWidget);
    await t.tap(find.byKey(const Key('nutBatDau')));
    await t.pumpAndSettle();
    expect(daGoi.firstWhere((c) => c.method == 'batDau').arguments['cachDich'], 'offline');
  });

  testWidgets('Bật đọc to → gửi cho lõi, nhớ sau khi mở lại, nghe thử báo thiếu giọng', (t) async {
    coMoHinh = true;
    traThuGiong = 'thieuGiong';
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    expect(find.byKey(const Key('theGiong')), findsNothing);
    await t.scrollUntilVisible(find.byKey(const Key('congTacDoc')), 200);
    await t.ensureVisible(find.byKey(const Key('congTacDoc')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('congTacDoc')));
    await t.pumpAndSettle();
    final dd = daGoi.lastWhere((c) => c.method == 'datDoc');
    expect(dd.arguments['docTo'], true);
    await t.scrollUntilVisible(find.byKey(const Key('theGiong')), 200);
    await t.ensureVisible(find.byKey(const Key('theGiong')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('theGiong')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('ngheThu_vi-vn-x-gft-local')), 200, scrollable: cuonDoc());
    await t.ensureVisible(find.byKey(const Key('ngheThu_vi-vn-x-gft-local')));
    await t.pumpAndSettle();
    expect(find.text('Giọng 1'), findsOneWidget);
    await t.tap(find.byKey(const Key('ngheThu_vi-vn-x-gft-local')));
    await t.pumpAndSettle();
    expect(find.textContaining('chưa có giọng đọc cho ngôn ngữ'), findsOneWidget);
    expect(daGoi.lastWhere((c) => c.method == 'ngheThuGiong').arguments['camXuc'], 'vui');
    await t.scrollUntilVisible(find.byKey(const Key('nam_vi-vn-x-vie-network')), 200, scrollable: cuonDoc());
    await t.ensureVisible(find.byKey(const Key('nam_vi-vn-x-vie-network')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('nam_vi-vn-x-vie-network')));     // gán "Giọng 2" làm giọng nam
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('nutBatDau')));
    await t.pumpAndSettle();
    final bd = daGoi.firstWhere((c) => c.method == 'batDau');
    expect(bd.arguments['docTo'], true);
    expect(bd.arguments['tocDo'], 1.1);
    expect(bd.arguments['cheDoTieng'], 'long');
    expect(bd.arguments['gMay'], 'heThong');
    expect(bd.arguments['gNam'], 'vi-vn-x-vie-network');
    expect(bd.arguments['gNguDieu'], true);
    expect(bd.arguments.containsKey('aiKhoa'), false);
    final p = await SharedPreferences.getInstance();
    expect(p.getBool('docTo'), true);
  });

  testWidgets('Cổng AI: chưa có khoá thì chặn; nhập khoá, chọn mô hình, thử dịch, gửi đúng xuống lõi', (t) async {
    t.view.physicalSize = const Size(1200, 4200); // 1.7.3.3: Cổng AI có thêm khối "AI cùng dịch" ở đầu → màn cao hơn
    addTearDown(t.view.reset);
    coMoHinh = true;
    SharedPreferences.setMockInitialValues({'cachDich': 'ai'});
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    expect(find.textContaining('Chưa nhập khoá'), findsOneWidget);
    await t.tap(find.byKey(const Key('nutBatDau')));
    await t.pumpAndSettle();
    expect(find.textContaining('Chưa nhập khoá AI'), findsOneWidget);
    expect(daGoi.where((c) => c.method == 'batDau'), isEmpty);
    await t.scrollUntilVisible(find.byKey(const Key('theAi')), 150, scrollable: find.byType(Scrollable).first);
    await Scrollable.ensureVisible(t.element(find.byKey(const Key('theAi'))), alignment: 0.3);   // đưa lên trên, tránh thanh dưới che
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('theAi')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('oKhoa')), 'gsk_khoa_thu');
    await t.tap(find.byKey(const Key('nutDanhSach')));
    await t.pumpAndSettle();
    expect(find.textContaining('mô hình nhỏ'), findsOneWidget);      // allam bị gắn nhãn
    expect(find.textContaining('nên dùng'), findsWidgets);
    await t.tap(find.text('openai/gpt-oss-20b'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('nutThuAi')));
    await t.pumpAndSettle();
    expect(find.textContaining('Bờ sông lầy lội'), findsOneWidget);
    expect(find.textContaining('Giữ lại chờ câu sau: "and the water was"'), findsOneWidget);
    final thu = daGoi.lastWhere((c) => c.method == 'thuPhienDich');
    expect(thu.arguments['aiKhoa'], 'gsk_khoa_thu');
    expect(thu.arguments['aiModel'], 'openai/gpt-oss-20b');
    expect(thu.arguments['aiUrl'], contains('api.groq.com'));
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('nutBatDau')));
    await t.pumpAndSettle();
    final bd = daGoi.firstWhere((c) => c.method == 'batDau');
    expect(bd.arguments['cachDich'], 'ai');
    expect(bd.arguments['aiKhoa'], 'gsk_khoa_thu');
    expect(bd.arguments['aiLoai'], 'openai');
    expect(HopDen.dong.join('\n').contains('gsk_khoa_thu'), false, reason: 'khoá không được ghi vào hộp đen');
  });

  testWidgets('Mô hình AI cũ đã ngừng: Thử dịch tự đổi sang mô hình mới và lưu lại', (t) async {
    t.view.physicalSize = const Size(1200, 4200); // 1.7.3.3: Cổng AI có thêm khối "AI cùng dịch" ở đầu → màn cao hơn
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({'cachDich': 'ai', 'aiNhaCC': 'groq', 'aiKhoa_groq': 'k', 'aiModel_groq': 'llama-3.3-70b-versatile'});
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('theAi')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('nutThuAi')));
    await t.pumpAndSettle();
    expect(find.textContaining('đã tự chuyển sang openai/gpt-oss-120b'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('aiModel_groq'), 'openai/gpt-oss-120b');
  });

  testWidgets('Lõi tự đổi mô hình trong lúc dịch → mở lại app thì lưu', (t) async {
    SharedPreferences.setMockInitialValues({'cachDich': 'ai', 'aiNhaCC': 'groq', 'aiKhoa_groq': 'k', 'aiModel_groq': 'allam-2-7b'});
    moHinhSua = {'url': 'https://api.groq.com/openai/v1/chat/completions', 'model': 'openai/gpt-oss-120b'};
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getString('aiModel_groq'), 'openai/gpt-oss-120b');
    expect(find.textContaining('openai/gpt-oss-120b'), findsOneWidget);
  });

  testWidgets('Thư viện giọng ElevenLabs: nhập khoá, tải giọng, tự gán nữ/nam, nghe thử, gửi xuống lõi', (t) async {
    coMoHinh = true;
    SharedPreferences.setMockInitialValues({'docTo': true});
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('theGiong')), 200);
    await t.ensureVisible(find.byKey(const Key('theGiong')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('theGiong')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('chonMayDoc')));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('ElevenLabs').last);
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('oKhoaEleven')), 'sk_eleven_bimat');
    await t.tap(find.byKey(const Key('nutTaiGiong')));
    await t.pumpAndSettle();
    await t.tap(find.text('Ngạc nhiên'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('ngheThu_v_nam')), 200, scrollable: cuonDoc());
    await t.ensureVisible(find.byKey(const Key('ngheThu_v_nam')));
    await t.pumpAndSettle();
    expect(find.text('Sarah'), findsOneWidget);
    await t.tap(find.byKey(const Key('ngheThu_v_nam')));
    await t.pumpAndSettle();
    final nt = daGoi.lastWhere((c) => c.method == 'ngheThuGiong');
    expect(nt.arguments['gMay'], 'eleven');
    expect(nt.arguments['giong'], 'v_nam');
    expect(nt.arguments['camXuc'], 'ngacnhien');
    expect(nt.arguments['gKhoaEleven'], 'sk_eleven_bimat');
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.textContaining('ElevenLabs · v_nu / v_nam'), findsOneWidget);
    await t.tap(find.byKey(const Key('nutBatDau')));
    await t.pumpAndSettle();
    final bd = daGoi.firstWhere((c) => c.method == 'batDau');
    expect(bd.arguments['gMay'], 'eleven');
    expect(bd.arguments['gNu'], 'v_nu');
    expect(bd.arguments['gNam'], 'v_nam');
    expect(HopDen.dong.join('\n').contains('sk_eleven_bimat'), false, reason: 'khoá không được ghi vào hộp đen');
  });

  testWidgets('Bộ chỉnh âm thanh: chưa chạy thì khoá; đang chạy hiện mức thật, kéo/tắt từng cột gửi đúng xuống lõi', (t) async {
    coMoHinh = true;
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('boTron')), 200);
    expect(find.textContaining('Bấm "Bắt đầu dịch" để chỉnh'), findsOneWidget);
    expect(t.widget<Slider>(find.byKey(const Key('keoGoc'))).onChanged, isNull);
    await t.tap(find.byKey(const Key('nutBatDau')));
    await t.pumpAndSettle();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('60%'), findsOneWidget);
    expect(find.text('80%'), findsOneWidget);
    final vach = t.widget<FractionallySizedBox>(find.descendant(of: find.byKey(const Key('vachDoc')), matching: find.byType(FractionallySizedBox)));
    expect(vach.heightFactor, closeTo(0.95, 0.01));
    await t.ensureVisible(find.byKey(const Key('keoDoc')));
    await t.pumpAndSettle();
    await t.drag(find.byKey(const Key('keoDoc')), const Offset(0, 60));     // kéo xuống = nhỏ đi
    await t.pump(const Duration(milliseconds: 50));
    final dat = daGoi.where((c) => c.method == 'datTron').last;
    expect(dat.arguments['goc'], isNull);
    expect((dat.arguments['doc'] as double) < 0.8, true);
    await t.tap(find.byKey(const Key('tatGoc')));
    await t.pump(const Duration(milliseconds: 50));
    final tat = daGoi.where((c) => c.method == 'datTron').last;
    expect(tat.arguments['goc'], 0.0);
    expect(tat.arguments['doc'], isNull);
    await t.tap(find.byKey(const Key('nutDung')));
    await t.pumpAndSettle();
  });

  testWidgets('Đổi nhà cung cấp AI giữ khoá riêng từng nhà', (t) async {
    t.view.physicalSize = const Size(1200, 4200); // 1.7.3.3: Cổng AI có thêm khối "AI cùng dịch" ở đầu → màn cao hơn
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({'cachDich': 'ai', 'aiNhaCC': 'groq', 'aiKhoa_groq': 'k1', 'aiKhoa_claude': 'k2'});
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('theAi')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('chonNhaAi')));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Anthropic Claude').last);
    await t.pumpAndSettle();
    expect(find.text('k2'), findsOneWidget);
    await t.tap(find.byKey(const Key('nutThuAi')));
    await t.pumpAndSettle();
    final thu = daGoi.lastWhere((c) => c.method == 'thuPhienDich');
    expect(thu.arguments['aiLoai'], 'anthropic');
    expect(thu.arguments['aiModel'], 'claude-haiku-5-5');
  });

  testWidgets('Máy đang lưu chế độ "Tạm dừng video" → tự chuyển một lần sang lồng tiếng, sau đó tôn trọng lựa chọn', (t) async {
    coMoHinh = true;
    SharedPreferences.setMockInitialValues({'cheDoTieng': 'dung', 'docTo': true});
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    final p = await SharedPreferences.getInstance();
    expect(p.getString('cheDoTieng'), 'long');
    expect(p.getBool('daDoiCheDo130'), true);
    await t.tap(find.byKey(const Key('nutBatDau')));
    await t.pumpAndSettle();
    expect(daGoi.firstWhere((c) => c.method == 'batDau').arguments['cheDoTieng'], 'long');
    // người dùng tự chọn lại "Tạm dừng" thì lần sau không bị đổi nữa
    await p.setString('cheDoTieng', 'dung');
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    expect(p.getString('cheDoTieng'), 'dung');
  });

  testWidgets('Chọn ngôn ngữ được lưu lại sau khi mở lại app', (t) async {
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    await t.tap(find.text('Tiếng Anh').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Tiếng Nhật').last);
    await t.pumpAndSettle();
    final p = await SharedPreferences.getInstance();
    expect(p.getString('goc'), 'ja');
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    expect(find.text('Tiếng Nhật'), findsWidgets);
  });

  testWidgets('Hộp đen mở được và copy được', (t) async {
    String? daChep;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') daChep = (c.arguments as Map)['text'] as String;
      return null;
    });
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.bug_report_outlined));
    await t.pumpAndSettle();
    await t.tap(find.text('Copy nhật ký'));
    await t.pumpAndSettle();
    expect(daChep, contains('Test phone'));
    expect(daChep, contains('dòng lõi 299'));
  });

  testWidgets('Phiên dịch viên: Whisper không có khoá → chặn; nhập khoá, thể loại, từ điển → gửi đủ xuống lõi', (t) async {
    coMoHinh = true;
    SharedPreferences.setMockInitialValues({'pdNghe': 'whisper'});
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    expect(find.textContaining('Nghe: Whisper'), findsOneWidget);
    await t.tap(find.byKey(const Key('nutBatDau')));
    await t.pumpAndSettle();
    expect(find.textContaining('cần khoá Groq'), findsOneWidget);
    expect(daGoi.where((c) => c.method == 'batDau'), isEmpty);

    await t.scrollUntilVisible(find.byKey(const Key('thePhienDich')), 150, scrollable: find.byType(Scrollable).first);
    await Scrollable.ensureVisible(t.element(find.byKey(const Key('thePhienDich'))), alignment: 0.3);   // đưa lên trên, tránh thanh dưới che
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('thePhienDich')));
    await t.tap(find.byKey(const Key('thePhienDich')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('oKhoaGroq')), 'gsk_sai');
    await t.tap(find.byKey(const Key('nutThuGroq')));
    await t.pumpAndSettle();
    expect(find.textContaining('401'), findsOneWidget);
    await t.enterText(find.byKey(const Key('oKhoaGroq')), 'gsk_dung');
    await t.tap(find.byKey(const Key('nutThuGroq')));
    await t.pumpAndSettle();
    expect(find.text(Chu.khoaGroqOk), findsOneWidget);
    await t.tap(find.byKey(const Key('chonTheLoai')));
    await t.pumpAndSettle();
    await t.tap(find.text('Phim, phim bộ').last);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('oTuDien')), 200, scrollable: cuonDoc());
    await t.enterText(find.byKey(const Key('oTuDien')), 'Iron Man = Người Sắt');
    await t.scrollUntilVisible(find.byKey(const Key('nutXemSkill')), 200, scrollable: cuonDoc());
    await t.tap(find.byKey(const Key('nutXemSkill')));
    await t.pumpAndSettle();
    expect(find.textContaining('ĐÚNG NGHĨA', findRichText: true), findsWidgets);
    await t.tap(find.text(Chu.dong));
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.textContaining('1 từ riêng'), findsOneWidget);
    await t.tap(find.byKey(const Key('nutBatDau')));
    await t.pumpAndSettle();
    final bd = daGoi.firstWhere((c) => c.method == 'batDau');
    expect(bd.arguments['pd_nghe'], 'whisper');
    expect(bd.arguments['pd_khoaGroq'], 'gsk_dung');
    expect(bd.arguments['pd_theLoai'], 'phim');
    expect(bd.arguments['pd_tuDien'], 'Iron Man = Người Sắt');
    expect((bd.arguments['pd_skill'] as String), contains('{DS_CAM_XUC}'));
    final nk = HopDen.dong.join('\n');
    expect(nk.contains('gsk_dung') || nk.contains('Người Sắt'), false, reason: 'khoá và từ điển không vào hộp đen');
  });

  testWidgets('Tự động: có khoá Groq (nhập ở Cổng AI) thì nghe bằng Whisper, không có thì Vosk', (t) async {
    coMoHinh = true;
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    expect(find.textContaining('Nghe: Vosk'), findsOneWidget);
    await t.tap(find.byKey(const Key('nutBatDau')));
    await t.pumpAndSettle();
    expect(daGoi.lastWhere((c) => c.method == 'batDau').arguments['pd_nghe'], 'vosk');
    await t.tap(find.byKey(const Key('nutDung')));
    await t.pumpAndSettle();
    final p = await SharedPreferences.getInstance();
    await p.setString('aiKhoa_groq', 'gsk_x');
    await t.tap(find.byKey(const Key('nutBatDau')));
    await t.pumpAndSettle();
    expect(daGoi.lastWhere((c) => c.method == 'batDau').arguments['pd_nghe'], 'whisper');
  });

  testWidgets('Sổ thuật ngữ: xem, xoá từng mục, xoá hết; bật lưu phụ đề (mặc định tắt) thì gửi pd_luuSrt=1', (t) async {
    coMoHinh = true;
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('thePhienDich')), 150, scrollable: find.byType(Scrollable).first);
    await Scrollable.ensureVisible(t.element(find.byKey(const Key('thePhienDich'))), alignment: 0.3);   // đưa lên trên, tránh thanh dưới che
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('thePhienDich')));
    await t.tap(find.byKey(const Key('thePhienDich')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('moSoThuatNgu')), 200, scrollable: cuonDoc());
    expect(find.text('${Chu.soThuatNgu} (2)'), findsOneWidget);
    await t.tap(find.byKey(const Key('moSoThuatNgu')));
    await t.pumpAndSettle();
    expect(find.text('Iron Man = Người Sắt'), findsOneWidget);
    await t.tap(find.byKey(const Key('xoaThuatNgu_Nexora')));
    await t.pumpAndSettle();
    expect(find.text('Nexora = Nexora'), findsNothing);
    expect(daGoi.lastWhere((c) => c.method == 'xoaThuatNgu').arguments['goc'], 'en');
    await t.tap(find.byKey(const Key('nutXoaHetThuatNgu')));
    await t.pumpAndSettle();
    // 1.9.9 L2B-9: xoá hết giờ hỏi lại trước → bấm Xoá trong hộp hỏi
    await t.tap(find.byKey(const Key('hoiDongY')));
    await t.pumpAndSettle();
    expect(find.text(Chu.soTrong), findsOneWidget);
    await t.tap(find.text(Chu.dong));
    await t.pumpAndSettle();
    expect(find.text('${Chu.soThuatNgu} (0)'), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('batLuuSrt')), -200, scrollable: cuonDoc());
    await t.tap(find.byKey(const Key('batLuuSrt')));
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('nutBatDau')));
    await t.pumpAndSettle();
    expect(daGoi.lastWhere((c) => c.method == 'batDau').arguments['pd_luuSrt'], '1'); // 1.6.14 B: mặc định tắt → bấm là BẬT
  });
}
