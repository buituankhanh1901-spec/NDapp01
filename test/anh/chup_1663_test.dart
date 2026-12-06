// 1.6.6.3: chụp kiểu B mới (phụ đề trượt) trên khung điện thoại thật (CHUP=1).
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dich_bai.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/trinh_phat.dart';
import 'package:dich_song_ngu/youtube.dart';
import '../dich_bai_test.dart' as d;
import '../phien_phat_test.dart' show KhungGoc;
import 'chup_test.dart' show napPhong, chuDe;

const goc = [
  (bd: 170000, kt: 174000, chu: 'Look at this scene closely.'),
  (bd: 174000, kt: 178200, chu: 'Imagine you were responsible for making this.'),
  (bd: 178200, kt: 182000, chu: 'How do the filmmakers tell us what is happening?'),
  (bd: 182000, kt: 186000, chu: 'Where is the camera placed? Does it move or stay still?'),
  (bd: 186000, kt: 189000, chu: 'That is our first exercise.'),
];
final banDich = {
  'bd': [170000, 174000, 186000], 'kt': [174000, 186000, 189000],
  'goc': ['Look at this scene closely.', 'Imagine you were responsible for making this. How do the filmmakers tell us what is happening? Where is the camera placed? Does it move or stay still?', 'That is our first exercise.'],
  'dich': [
    'Hãy xem cảnh này thật kỹ.',
    'Hãy tưởng tượng chính bạn là người chịu trách nhiệm tạo ra tác phẩm này. | Các nhà làm phim cho chúng ta biết chuyện gì đang xảy ra như thế nào? | Máy quay được đặt ở đâu, nó di chuyển hay đứng yên?',
    'Đó là bài tập đầu tiên của chúng ta.'
  ],
  'boDich': ['Gemini', 'Gemini', 'Gemini'], 'xong': 3, 'tong': 3,
};

void main() {
  if (Platform.environment['CHUP'] != '1') return;
  setUpAll(napPhong);
  testWidgets('kieu B 1663', (t) async {
    SharedPreferences.setMockInitialValues({'kieuPhat': 'b', 'giongLt': 'gem:Kore', 'aiKhoa_gemini': 'k', 'vongLt': ['gem:Kore', 'may:1', 'gem:Puck', 'may:0']});
    PhienPhat.ban.datLai();
    await PhienPhat.ban.napCaiDat();
    taoKhungMacDinh = KhungGoc.taoGoc;
    d.giaLap();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      switch (c.method) {
        case 'ytThongTin':
          return {'id': 'o_4hdA11Z-Q', 'ten': 'Danh sách theo dõi nghiêm ngặt', 'kenh': 'The House of Tabula', 'kenhUrl': 'https://youtube.com/channel/x', 'kenhAnh': '', 'kenhSub': 777000, 'lienQuan': []};
        case 'ytThich':
          return {'thich': 64000, 'khong': 671};
        case 'tienDoDichBai':
          return {'dang': true, 'id': 'o_4hdA11Z-Q', 'giaiDoan': 'dich', 'xong': 147, 'tong': 897, 'nha': 'Gemini'};
        case 'layBanDich':
          return banDich;
        case 'ltDsGiong':
          return ['a', 'b', 'c', 'd', 'e'];
      }
      return null;
    });
    DichBai.ban.datLai();
    await DichBai.ban.nap('o_4hdA11Z-Q', 'en', 'vi');
    const dpr = 2.75;
    t.view.devicePixelRatio = dpr;
    t.view.physicalSize = const Size(392, 850) * dpr;
    t.view.padding = const FakeViewPadding(top: 30 * dpr, bottom: 48 * dpr);
    t.view.viewPadding = t.view.padding;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: chuDe(Brightness.dark),
        home: ManHinhPhat(pd: const PhuDeVideo(id: 'o_4hdA11Z-Q', ma: 'en', doan: goc), video: const VideoYt(id: 'o_4hdA11Z-Q', ten: 'Danh sách theo dõi nghiêm ngặt', kenh: 'The House of Tabula', giay: 7977))));
    await t.pump(const Duration(milliseconds: 400));
    for (final (ms, ten) in [(175000, 'doan1'), (179000, 'doan2'), (183000, 'doan3')]) {
      KhungGoc.cuoiGoc!.vt.add(ms);
      await t.pump(const Duration(milliseconds: 800));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1663_b_$ten.png'));
    }
    KhungGoc.cuoiGoc!.vt.add(184000);
    await t.pump(const Duration(milliseconds: 200));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p1663_b_giua.png'));
    // 1.6.7: lồng tiếng bật + bảng Âm thanh
    PhienPhat.ban.longTieng = true;
    PhienPhat.ban.ltTT = {'tong': 897, 'daTao': 132, 'coTu': true, 'dangDoc': true, 'giong': 'gem:Aoede'};
    await PhienPhat.ban.datGiongLt();
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p167_b_longtieng.png'));
    await t.tap(find.byKey(const Key('nutAmLuong')));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p167_amthanh.png'));
    // 1.6.9: phần Giọng (thứ tự dự phòng + tìm), màn Thứ tự, màn Thêm giọng
    await t.drag(find.byType(Scrollable).last, const Offset(0, -420));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p169_giong.png'));
    await t.tap(find.byKey(const Key('nutSapXep')));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p169_thutu.png'));
    await t.tap(find.byKey(const Key('themGiong')));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('p169_them.png'));
    PhienPhat.ban.longTieng = false;
    await t.pumpWidget(const SizedBox());
    PhienPhat.ban.datLai();
    DichBai.ban.datLai();
    await t.pump(const Duration(seconds: 10));
  });
}
