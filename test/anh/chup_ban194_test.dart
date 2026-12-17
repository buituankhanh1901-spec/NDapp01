// 1.9.4: chụp màn kết thúc, vạch cam đã dịch, tìm trong kênh (CHUP=1) — soi màu bố cục, bắt tràn.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dich_bai.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/tim_kenh.dart';
import 'package:dich_song_ngu/trang_k.dart';
import 'package:dich_song_ngu/youtube.dart';
import '../phien_phat_test.dart' show KhungGoc;
import 'chup_test.dart' show napPhong;

void main() {
  if (Platform.environment['CHUP'] != '1') return;
  setUpAll(napPhong);
  const n = 40;
  final pd = PhuDeVideo(id: 'GJLlxj_dtq8', ma: 'en', doan: [for (var i = 0; i < n; i++) (bd: i * 4000, kt: i * 4000 + 3500, chu: 'Spoken line $i')]);
  setUp(() {
    SharedPreferences.setMockInitialValues({'kenhTheoDoi': '[{"url":"https://yt/A","ten":"Ộp Review","anh":""},{"url":"https://yt/B","ten":"Kể Chuyện Đêm","anh":""},{"url":"https://yt/C","ten":"Phim Hoa Ngữ","anh":""}]'});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      if (c.method == 'layBanDich') {
        return {
          'bd': [for (var i = 0; i < n; i++) i * 4000], 'kt': [for (var i = 0; i < n; i++) i * 4000 + 3500], 'goc': [for (var i = 0; i < n; i++) 'Spoken line $i'],
          'dich': [for (var i = 0; i < n; i++) i < 22 ? 'Câu dịch $i' : ''], 'boDich': [for (var i = 0; i < n; i++) ''], 'xong': 22, 'tong': n,
        };
      }
      return null;
    });
    TimKenh.xoaNho();
    TimKenh.layKenh = (url) async => [
          for (var i = 0; i < 4; i++) VideoYt(id: '${url.substring(url.length - 1)}000000000$i', ten: url.endsWith('C') ? '聊斋志异 第${i + 1}集' : 'Liêu Trai Chí Dị Chương ${236 - i}', kenh: url, giay: 1500 + i * 60),
        ];
    TimKenh.timChung = (q) async => const [];
  });

  const co = <(String, Size, double)>[('vua360', Size(360, 780), 1.0), ('nho320_chu13', Size(320, 568), 1.3)];
  for (final (ten, kt, chu) in co) {
    testWidgets('1.9.4 $ten', (t) async {
      const dpr = 2.75;
      t.view.devicePixelRatio = dpr;
      t.view.physicalSize = kt * dpr;
      t.view.padding = const FakeViewPadding(top: 30 * dpr, bottom: 48 * dpr);
      t.view.viewPadding = t.view.padding;
      t.platformDispatcher.textScaleFactorTestValue = chu;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final man = find.byType(MaterialApp);
      // vạch cam: đã dịch 22/40 câu, đang xem câu 5
      PhienPhat.ban.dong();
      await DichBai.ban.nap('GJLlxj_dtq8', 'en', 'vi');
      await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, home: ManHinhPhat(pd: pd, video: const VideoYt(id: 'GJLlxj_dtq8', ten: 'Bị Hắc Vô Thường Câu Nhầm Hồn Xuống Địa Phủ | Liêu Trai Chí Dị Chương 236', kenh: 'Ộp Review'), taoKhung: KhungGoc.taoGoc)));
      await t.pumpAndSettle();
      KhungGoc.cuoiGoc?.vt.add(20000);
      await t.pump(const Duration(milliseconds: 600));
      if (find.byKey(const Key('thanhTua')).hitTestable().evaluate().isEmpty) {
        await t.tapAt(t.getTopRight(find.byKey(const ValueKey('khungVideo'))) + const Offset(-20, 100));
        await t.pump(const Duration(milliseconds: 500));
      }
      await expectLater(man, matchesGoldenFile('b194_${ten}_vachcam.png'));
      // màn kết thúc
      PhienPhat.ban.sapTiep = const VideoYt(id: 'TIEPTHEO001', ten: 'Hắc Vô Thường đòi nợ | Liêu Trai Chí Dị Chương 237 - Vương Lan');
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      PhienPhat.ban.notifyListeners();
      await t.pump(const Duration(milliseconds: 2500));
      await expectLater(man, matchesGoldenFile('b194_${ten}_ketthuc.png'));
      PhienPhat.ban.huyPhatTiep();
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 6));
      // tìm trong kênh
      await t.pumpWidget(const MaterialApp(debugShowCheckedModeBanner: false, home: TrangK(goc: 'en', dich: 'vi')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('theK_2')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('timKenhK')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('locKenh_https://yt/A')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('oTimKenh')), 'liêu trai');
      await t.pump(const Duration(milliseconds: 600));
      await t.pumpAndSettle();
      await expectLater(man, matchesGoldenFile('b194_${ten}_timkenh.png'));
      await t.pumpWidget(const SizedBox());
    });
  }
}
