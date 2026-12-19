// LUỒNG 1 (19/12/2026) — quét từng nút các màn con: Lịch sử, Bản đã dịch, Xem sau, danh sách, Sổ tay, Quản lý kênh, bảng Lọc,
// Tìm kiếm, Trang kênh, Danh sách phát, Thư viện (Trong máy, Drive, Máy tính), Két, Live, Trang Dịch, Cổng AI, Giọng,
// Phiên dịch viên, Thứ tự giọng, Ủng hộ.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/cai_dat_ai.dart';
import 'package:dich_song_ngu/cai_dat_giong.dart';
import 'package:dich_song_ngu/cai_dat_phien_dich.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/giong_lt.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/man_hinh_ai.dart';
import 'package:dich_song_ngu/man_hinh_chinh.dart';
import 'package:dich_song_ngu/man_hinh_giong.dart';
import 'package:dich_song_ngu/man_hinh_kenh.dart';
import 'package:dich_song_ngu/man_hinh_live.dart';
import 'package:dich_song_ngu/man_hinh_phien_dich.dart';
import 'package:dich_song_ngu/man_hinh_youtube.dart';
import 'package:dich_song_ngu/man_thu_vien.dart';
import 'package:dich_song_ngu/menu_video.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/thanh_phat_nho.dart';
import 'package:dich_song_ngu/trang_k.dart';
import 'package:dich_song_ngu/ung_ho.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'phien_phat_test.dart' show KhungGoc;
import 'quet_chung.dart';

const _du = <String, Object>{
  'kenhTheoDoi': '[{"url":"https://www.youtube.com/channel/UCkenhmeo000000000000000","ten":"Kênh mèo","anh":""},{"url":"https://www.youtube.com/channel/UCkenhcho000000000000000","ten":"Kênh chó","anh":""}]',
  'xemSau': '[{"id":"xs000000001","ten":"Xem sau 1","kenh":"Kênh mèo","giay":300},{"id":"xs000000002","ten":"Xem sau 2","kenh":"Kênh mèo","giay":300}]',
  'danhSachPhat': '{"Nhạc đêm":[{"id":"dn000000001","ten":"Bài đêm 1","kenh":"K","giay":200},{"id":"dn000000002","ten":"Bài đêm 2","kenh":"K","giay":200}]}',
  'lichSuXem': '[{"id":"ls000000001","ten":"Đã xem 1","kenh":"K","giay":600,"ms":120000,"lucXem":1766000000000},{"id":"ls000000002","ten":"Đã xem 2","kenh":"K","giay":600,"ms":0,"lucXem":1766000000000}]',
  'lichSuTim': ['mèo con', 'nhạc đêm'],
  'soTayCau': '[{"id":"GJLlxj_dtq8","ten":"Đêm Praha","en":"Hello night","vi":"Chào đêm","ms":30000,"luc":1766000000000},{"id":"GJLlxj_dtq8","ten":"Đêm Praha","en":"Stars","vi":"Những vì sao","ms":60000,"luc":1766000000001}]',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    NguonYt.xoaNhoTim();
    DeXuatSach.bat = false;
    DongCo.dangThuNho.value = false;
    taoKhungMacDinh = KhungGoc.taoGoc;
    PhienPhat.ban.datLai();
    themTraLoi = (c) async {
      if (c.method == 'dsBanDich') {
        return [
          {'ten': 'GJLlxj_dtq8_en_vi.json', 'id': 'GJLlxj_dtq8', 'byte': 20000, 'sua': 1766000000000},
          {'ten': 'abcdefghijk_en_vi.json', 'id': 'abcdefghijk', 'byte': 10000, 'sua': 1766000000000},
        ];
      }
      return null;
    };
    datGiaChung();
  });

  Future<DemDoiMan> dung(WidgetTester t, Future<Widget> Function() man) async {
    SharedPreferences.setMockInitialValues(Map.of(_du));
    PhienPhat.ban.datLai();
    manHinhMay(t);
    final w = await man();
    final d = DemDoiMan();
    await t.pumpWidget(MaterialApp(navigatorKey: khoaDieuHuong, navigatorObservers: [d], home: w));
    await choXong(t);
    return d;
  }

  final mans = <(String, Future<Widget> Function(), Future<void> Function(WidgetTester)?)>[
    ('Lịch sử xem', () async => const TrangLichSuK(goc: 'en', dich: 'vi'), null),
    ('Bản đã dịch', () async => const TrangDaDichK(goc: 'en', dich: 'vi'), null),
    ('Xem sau', () async => const ManHinhDanhSach(ten: ''), null),
    ('Danh sách tự tạo', () async => const ManHinhDanhSach(ten: 'Nhạc đêm'), null),
    ('Sổ tay câu', () async => const ManHinhSoTay(), null),
    ('Tìm kiếm', () async => const ManHinhTim(), null),
    ('Tìm kiếm có kết quả', () async => const ManHinhTim(tuKhoa: 'mèo'), null),
    ('Trang kênh', () async => const ManHinhKenh(kenh: KenhYt(url: 'https://www.youtube.com/channel/UCkenhmeo000000000000000', ten: 'Kênh mèo', anh: '')), null),
    ('Danh sách phát', () async => const ManHinhDsPhat(d: DsPhatYt(url: 'https://www.youtube.com/playlist?list=PLabc', ten: 'Album mèo')), null),
    ('Trong máy', () async => const ManTrongMay(), null),
    ('Google Drive', () async => const ManDrive(), null),
    ('Máy tính ổ mạng', () async => const ManMayTinh(), null),
    ('Két Riêng tư', () async => const ManRiengTu(), null),
    ('Live', () async => const ManHinhLive(video: VideoYt(id: 'live0000001', ten: 'Live mèo', live: true)), null),
    ('Trang Dịch', () async => const ManHinhChinh(), null),
    ('Cổng AI', () async => ManHinhAi(caiDat: await CaiDatAi.doc(), goc: 'en', dich: 'vi'), null),
    ('Giọng đọc', () async => ManHinhGiong(caiDat: await CaiDatGiong.doc(), ngonNgu: 'vi', tocDo: 1), null),
    ('Phiên dịch viên', () async => ManHinhPhienDich(caiDat: await CaiDatPhienDich.doc()), null),
    ('Thứ tự giọng', () async => const ManHinhThuTu(), null),
    ('Ủng hộ', () async => const ManHinhUngHo(), null),
  ];
  for (final (i, (ten, man, chuanBi)) in mans.indexed) {
    testWidgets('QM$i quét mọi nút màn $ten', (t) async {
      final kq = await quetMan(t, () => dung(t, man), chuanBi: chuanBi == null ? null : () => chuanBi(t), don: () async => PhienPhat.ban.dong(), soTrang: 5);
      inKetQua(ten, kq);
      expect(kq.where((k) => k.tacDung.startsWith('LỖI')).map((k) => '${k.ten} ${k.tacDung}'), isEmpty);
    }, timeout: const Timeout(Duration(minutes: 8)));
  }

  testWidgets('QM-ket Két Riêng tư ĐÃ MỞ (đặt PIN 1234 rồi vào): từng nút, giữ tay video → menu', (t) async {
    final cu = themTraLoi;
    themTraLoi = (c) async {
      switch (c.method) {
        case 'riengCoPin':
          return false;
        case 'riengCoVanTay':
          return false;
        case 'riengDatPin':
          return true;
        case 'riengDs':
          return [
            {'id': 'a', 'ten': 'phim.mkv', 'kt': 2200000000, 'ms': 4542000, 'anh': ''},
            {'id': 'b', 'ten': 'clip.mp4', 'kt': 20000000, 'ms': 60000, 'anh': ''},
          ];
        case 'riengPhat':
          return 'tep_rieng_a';
      }
      return cu?.call(c);
    };
    final kq = await quetMan(t, () => dung(t, () async => const ManRiengTu()), chuanBi: () async {
      for (var lan = 0; lan < 2; lan++) {
        for (final k in '1234'.split('')) {
          await t.tap(find.byKey(Key('phim_$k')));
          await t.pump();
        }
        await choXong(t);
      }
    }, don: () async => PhienPhat.ban.dong(), soTrang: 2, boQua: {'phim_'});
    inKetQua('Két đã mở', kq);
    expect(kq.where((k) => k.tacDung.startsWith('LỖI')).map((k) => '${k.ten} ${k.tacDung}'), isEmpty);
  }, timeout: const Timeout(Duration(minutes: 8)));

  testWidgets('QM-mini thanh phát nhỏ + khung nổi: từng nút', (t) async {
    const vA = VideoYt(id: 'aaaaaaaaaaa', ten: 'Bài A', kenh: 'K', giay: 100);
    Future<DemDoiMan> dungMini() async {
      SharedPreferences.setMockInitialValues(Map.of(_du));
      PhienPhat.ban.datLai();
      ThanhPhatNho.noi.value = false;
      manHinhMay(t);
      final d = DemDoiMan();
      await t.pumpWidget(MaterialApp(
        navigatorKey: khoaDieuHuong,
        navigatorObservers: [d],
        builder: (_, c) => Stack(children: [c!, const ThanhPhatNho()]),
        home: const Scaffold(body: SizedBox()),
      ));
      PhienPhat.ban.moKhung(vA, 30000, KhungGoc.taoGoc);
      await choXong(t);
      return d;
    }

    final kq = await quetMan(t, dungMini, don: () async => PhienPhat.ban.dong(), soTrang: 0);
    inKetQua('Thanh phát nhỏ', kq);
    // khung nổi
    final kq2 = await quetMan(t, dungMini, chuanBi: () async {
      await t.tap(find.byKey(const Key('miniNoi')));
      await choXong(t);
    }, don: () async {
      ThanhPhatNho.noi.value = false;
      PhienPhat.ban.dong();
    }, soTrang: 0);
    inKetQua('Khung nổi', kq2);
    expect([...kq, ...kq2].where((k) => k.tacDung.startsWith('LỖI')).map((k) => '${k.ten} ${k.tacDung}'), isEmpty);
  }, timeout: const Timeout(Duration(minutes: 8)));

  // X31: xoay ngang, máy nhỏ chữ to — mọi màn không được tràn (Flutter báo lỗi tràn ngay khi dựng)
  for (final (ten, co, dpr, chu) in [('xoay ngang', const Size(2400, 1080), 2.75, 1.0), ('máy nhỏ chữ to', const Size(720, 1280), 2.0, 1.3)]) {
    testWidgets('X31 $ten: mọi màn dựng không tràn, không văng', (t) async {
      final loi = <String>[];
      final ds = <(String, Future<Widget> Function())>[
        ('Trang chủ', () async => const ManHinhYoutube()),
        for (final (tm, m, _) in mans) (tm, m),
      ];
      for (final (tm, m) in ds) {
        SharedPreferences.setMockInitialValues(Map.of(_du));
        PhienPhat.ban.datLai();
        t.view.physicalSize = co;
        t.view.devicePixelRatio = dpr;
        final w = await m();
        await t.pumpWidget(MediaQuery(data: MediaQueryData(size: co / dpr, devicePixelRatio: dpr, textScaler: TextScaler.linear(chu)), child: MaterialApp(navigatorKey: khoaDieuHuong, home: w)));
        await choXong(t);
        final e = t.takeException();
        if (e != null) loi.add('$tm: ${'$e'.split('\n').first}');
        if (tm == 'Trang chủ') {
          for (var i = 1; i < 4; i++) {
            await t.tap(find.byKey(Key('theK_$i')));
            await choXong(t);
            final e2 = t.takeException();
            if (e2 != null) loi.add('$tm thẻ $i: ${'$e2'.split('\n').first}');
          }
        }
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 6));
        PhienPhat.ban.dong();
      }
      // ignore: avoid_print
      for (final l in loi) print('X31[$ten] $l');
      expect(loi, isEmpty);
    }, timeout: const Timeout(Duration(minutes: 8)));
  }

  testWidgets('QM-loc bảng Lọc video (mở từ Trang chủ): từng lựa chọn', (t) async {
    final kq = await quetMan(t, () => dung(t, () async => const ManHinhYoutube()), chuanBi: () async {
      await t.tap(find.byKey(const Key('nutLoc')));
      await choXong(t);
    }, don: () async => PhienPhat.ban.dong(), soTrang: 2, boQua: {'theK_'});
    inKetQua('Bảng lọc', kq);
    expect(kq.where((k) => k.tacDung.startsWith('LỖI')).map((k) => '${k.ten} ${k.tacDung}'), isEmpty);
  }, timeout: const Timeout(Duration(minutes: 8)));

  testWidgets('QM-qlk Quản lý kênh', (t) async {
    final kq = await quetMan(t, () => dung(t, () async => const ManHinhYoutube()), chuanBi: () async {
      await t.tap(find.byKey(const Key('theK_2')));
      await choXong(t);
      await t.tap(find.byKey(const Key('quanLyKenh')));
      await choXong(t);
    }, don: () async => PhienPhat.ban.dong(), soTrang: 2, boQua: {'theK_'});
    inKetQua('Quản lý kênh', kq);
    expect(kq.where((k) => k.tacDung.startsWith('LỖI')).map((k) => '${k.ten} ${k.tacDung}'), isEmpty);
  }, timeout: const Timeout(Duration(minutes: 8)));
}
