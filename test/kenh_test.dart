// 1.6.6.2: trang kênh như YouTube (KN1–KN7), nút Mở trên YouTube, thẻ Tiếp theo cuộn cùng.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dich_song_ngu/man_hinh_live.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/man_hinh_kenh.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'phien_phat_test.dart' show KhungGoc;
import 'trinh_phat_test.dart' show pdGia;

Map vd(String id, {bool ngan = false, bool truc = false}) =>
    {'id': id, 'ten': 'Video $id', 'kenh': 'Mèo Nghèo', 'xem': 626000, 'luc': '1 năm trước', 'giay': ngan ? 40 : 1500, 'anh': '', 'ngan': ngan, if (truc) 'truc': true};

final kenhGia = {
  'url': 'https://www.youtube.com/channel/UCmeo',
  'ten': 'Mèo Nghèo',
  'anh': '',
  'bia': '',
  'sub': 82600,
  'handle': '@meokhongngheo',
  'mota': 'CỨU CON MÈO QUA CƠN NGHÈO\nLiên hệ: meo@example.com',
  'xacMinh': false,
  'muc': [for (var i = 0; i < 6; i++) vd('v000000000$i')],
  'tiep': null,
  // cố ý sai thứ tự: app phải xếp lại như YouTube
  'the': [
    {'loai': 'playlists', 'ma': 'kP'},
    {'loai': 'videos', 'ma': 'kV'},
    {'loai': 'livestreams', 'ma': 'kL'},
    {'loai': 'shorts', 'ma': 'kS'},
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final goi = <MethodCall>[];
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    goi.clear();
    PhienPhat.ban.datLai();
    taoKhungMacDinh = KhungGoc.taoGoc;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c);
      final a = (c.arguments as Map?) ?? const {};
      switch (c.method) {
        case 'ytKenh':
          return kenhGia;
        case 'ytTheKenh':
          return switch (a['ma']) {
            'kS' => {'muc': [for (var i = 0; i < 5; i++) vd('s000000000$i', ngan: true)], 'ds': [], 'tiep': null},
            'kL' => {'muc': [vd('L0000000001', truc: true), vd('L0000000002')], 'ds': [], 'tiep': null},
            'kP' => {
                'muc': [],
                'ds': [
                  {'url': 'https://www.youtube.com/playlist?list=PL1', 'ten': 'TÓM TẮT', 'kenh': 'Mèo Nghèo', 'so': 7, 'anh': ''}
                ],
                'tiep': null
              },
            _ => {'muc': [for (var i = 0; i < 6; i++) vd('v000000000$i')], 'ds': [], 'tiep': null},
          };
        case 'ytDanhSach':
          return {'ten': 'TÓM TẮT', 'kenh': 'Mèo Nghèo', 'so': 3, 'muc': [vd('p0000000001'), vd('p0000000002'), vd('p0000000003')], 'tiep': null};
        case 'dichTieuDe':
          return {'ds': [for (final s in (a['ds'] as List)) s.toString().isEmpty ? '' : 'VI: $s']};
      }
      return null;
    });
  });

  Future<void> moKenh(WidgetTester t) async {
    t.view.physicalSize = const Size(392, 850) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: ManHinhKenh(kenh: KenhYt(url: 'https://www.youtube.com/channel/UCmeo', ten: 'Mèo Nghèo'))));
    await t.pumpAndSettle();
  }

  testWidgets('KN1/KN2 đầu trang đủ thông tin, thẻ đúng thứ tự YouTube', (t) async {
    await moKenh(t);
    expect(find.textContaining('@meokhongngheo'), findsOneWidget);
    expect(find.textContaining('người đăng ký'), findsOneWidget);
    final x = [for (final l in ['trangChu', 'videos', 'shorts', 'livestreams', 'playlists', 'gioiThieu']) t.getTopLeft(find.byKey(Key('the_$l'))).dx];
    for (var i = 1; i < x.length; i++) {
      expect(x[i] > x[i - 1], true, reason: 'thẻ thứ $i');
    }
    expect(find.byKey(const Key('kenhVideoDau')), findsOneWidget, reason: 'KN4 video mới nhất trên Trang chủ');
  });

  testWidgets('KN3 thẻ Shorts dạng lưới dọc; thẻ Trực tiếp: video đang live mở màn xem live trong app (KN5)', (t) async {
    await moKenh(t);
    await t.tap(find.byKey(const Key('the_shorts')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('short_s0000000000')), findsOneWidget);
    expect(goi.where((c) => c.method == 'ytTheKenh' && (c.arguments as Map)['ma'] == 'kS'), isNotEmpty);
    await t.tap(find.byKey(const Key('the_livestreams')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('dong_L0000000001')).first);
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    // 1.7.7: video đang live xem ngay trong app (màn live riêng), không mở app gốc nữa
    expect(goi.where((c) => c.method == 'moYoutube'), isEmpty);
    expect(find.byType(ManHinhLive), findsOneWidget);
    expect(find.byType(ManHinhPhat), findsNothing);
    expect(goi.lastWhere((c) => c.method == 'pgMo').arguments['id'], 'L0000000001');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('KN6 Giới thiệu: dịch mô tả, xem bài đăng trên YouTube; "xem thêm" mở thẻ Giới thiệu', (t) async {
    await moKenh(t);
    await t.tap(find.byKey(const Key('kenhXemThem')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('moTaKenh')), findsOneWidget);
    await t.tap(find.byKey(const Key('dichMoTa')));
    await t.pumpAndSettle();
    expect(find.textContaining('VI: CỨU CON MÈO'), findsOneWidget);
    await t.tap(find.byKey(const Key('xemBaiDang')));
    await t.pump();
    expect(goi.lastWhere((c) => c.method == 'moYoutube').arguments['url'], 'https://www.youtube.com/channel/UCmeo/posts');
  });

  testWidgets('KN7 danh sách phát: mở, Phát tất cả → video đầu phát, còn lại vào hàng chờ', (t) async {
    await moKenh(t);
    await t.ensureVisible(find.byKey(const Key('the_playlists')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('the_playlists')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ds_https://www.youtube.com/playlist?list=PL1')).first);
    await t.pumpAndSettle();
    expect(find.byType(ManHinhDsPhat), findsOneWidget);
    expect(find.byKey(const Key('dong_p0000000003')), findsOneWidget);
    await t.tap(find.byKey(const Key('phatTatCa')));
    await t.pump(const Duration(milliseconds: 500));
    expect(PhienPhat.ban.id, 'p0000000001');
    expect(PhienPhat.ban.hangCho.map((v) => v.id), ['p0000000002', 'p0000000003']);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Y1 nút Mở trên YouTube ở màn phát: dừng video, mở đúng giây', (t) async {
    const v = VideoYt(id: 'GJLlxj_dtq8', ten: 'Video A', kenh: 'Kênh A', giay: 100);
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pdGia(3), video: v)));
    await t.pumpAndSettle();
    KhungGoc.cuoiGoc!.vt.add(42500);
    await t.pump();
    // 1.7.3: Mở trên YouTube nằm trong menu ⋮ ở góc video
    if (find.byKey(const Key('menuDangXem')).evaluate().isEmpty) {
      await t.tap(find.byKey(const ValueKey('khungVideo')));
      await t.pump(const Duration(milliseconds: 350));
    }
    await t.tap(find.byKey(const Key('menuDangXem')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('menu_youtube')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('menu_youtube')));
    await t.pump();
    expect(KhungGoc.cuoiGoc!.chayCo, false);
    final m = goi.lastWhere((c) => c.method == 'moYoutube').arguments as Map;
    expect((m['id'], m['giay']), ('GJLlxj_dtq8', 42));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Y2 trang K: thẻ nội dung nằm trong vùng cuộn, Tiếp theo ở cuối danh sách', (t) async {
    const v = VideoYt(id: 'aaaaaaaaaaa', ten: 'Video A', kenh: 'Kênh A', giay: 100);
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pdGia(3), video: v)));
    await t.pumpAndSettle();
    final ds = find.byKey(const Key('dsCauPhat'));
    expect(find.descendant(of: ds, matching: find.byKey(const Key('hangNutK'))), findsOneWidget, reason: 'hàng nút cuộn cùng danh sách');
    await t.dragUntilVisible(find.byKey(const Key('theK_songngu')), ds, const Offset(0, -80));
    expect(find.descendant(of: ds, matching: find.byKey(const Key('theK_songngu'))), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Y3 bánh răng có công tắc Tự phát video tiếp theo', (t) async {
    await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pdGia(3), video: const VideoYt(id: 'GJLlxj_dtq8', ten: 'A', giay: 100))));
    await t.pumpAndSettle();
    for (var i = 0; i < 2 && find.byKey(const Key('ccTuPhat')).evaluate().isEmpty; i++) {
      await t.tap(find.byKey(const Key('nutCaiDat')));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(find.byKey(const Key('ccTuPhat')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ccTuPhat')));
    await t.pumpAndSettle();
    expect(PhienPhat.ban.tuPhatTiep, false);
    await t.pumpWidget(const SizedBox());
  });
}
