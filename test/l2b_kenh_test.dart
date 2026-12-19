// LUỒNG 2B — K. Kênh (thẻ Kênh, Quản lý kênh, trang kênh, danh sách phát của kênh) + X24.
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dich_song_ngu/man_hinh_kenh.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/trang_k.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'l2b_chung.dart';

const uA = 'https://www.youtube.com/channel/UCaaaaaaaaaaaaaaaaaaaaaa';
const uB = 'https://www.youtube.com/channel/UCbbbbbbbbbbbbbbbbbbbbbb';
const uC = 'https://www.youtube.com/channel/UCcccccccccccccccccccccc';

Map<String, Object> prefsKenh({Map<String, List<String>>? thay}) => {
      'kenhTheoDoi': jsonEncode([
        {'url': uA, 'ten': 'Điện Máy Xanh', 'anh': ''},
        {'url': uB, 'ten': 'Bếp Nhà Mình', 'anh': ''},
        {'url': uC, 'ten': 'Anime Nhật', 'anh': ''},
      ]),
      if (thay != null) 'kenhDaThay': jsonEncode(thay),
    };

Map kenhTra(String u) {
  final ma = u.substring(u.length - 3);
  final muc = switch (u) {
    uA => [vd('a${ma}0000001', 'Tủ lạnh giảm giá', kenh: 'Điện Máy Xanh', kenhUrl: uA), vd('a${ma}0000002', 'Máy giặt mới', kenh: 'Điện Máy Xanh', kenhUrl: uA)],
    uB => [vd('b${ma}0000001', 'Cooking pasta at home', kenh: 'Bếp Nhà Mình', kenhUrl: uB), vd('b${ma}0000002', 'Phở bò Hà Nội', kenh: 'Bếp Nhà Mình', kenhUrl: uB)],
    _ => [vd('c${ma}0000001', '進撃の巨人 まとめ', kenh: 'Anime Nhật', kenhUrl: uC)],
  };
  return {'url': u, 'ten': 'K', 'muc': muc, 'mota': 'Dòng mô tả kênh rất dài để có chữ xem thêm ở cuối, kênh chuyên làm video hay\nDòng hai', 'sub': 12000,
    'the': [{'loai': 'videos', 'ma': 'v_$ma'}, {'loai': 'shorts', 'ma': 's_$ma'}, {'loai': 'livestreams', 'ma': 'l_$ma'}, {'loai': 'playlists', 'ma': 'p_$ma'}]};
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    caiMock();
    NguonThem.moiNhatKenh.clear();
    KhoRieng.datLaiHangThay();
  });

  void moKenhMock() {
    tra['ytKenh'] = (c) => kenhTra((c.arguments as Map)['url'] as String);
    tra['ytTheKenh'] = (c) {
      final ma = (c.arguments as Map)['ma'] as String;
      if (ma.startsWith('p_')) {
        return {'muc': [], 'ds': [{'url': 'https://www.youtube.com/playlist?list=PL1', 'ten': 'Album 1', 'so': 30}], 'tiep': null};
      }
      return {'muc': [for (var i = 0; i < 3; i++) vd('${ma[0]}${ma.substring(2)}th00$i'.padRight(11, 'x'), 'Bài $ma $i', ngan: ma.startsWith('s_'))], 'tiep': null};
    };
  }

  Future<void> moTheKenh(WidgetTester t, {Map<String, List<String>>? thay}) async {
    caiMock(prefs: prefsKenh(thay: thay));
    moKenhMock();
    await mo(t, const TrangK());
    await t.tap(find.byKey(const Key('theK_2')));
    await t.pumpAndSettle();
  }

  testWidgets('K1a dải kênh: kênh có video mới lên đầu; chạm ảnh kênh mở trang kênh', (t) async {
    await moTheKenh(t, thay: {uB: ['cu000000001']});
    final xA = t.getTopLeft(find.byKey(const Key('daiKenh_$uA'))).dx;
    final xB = t.getTopLeft(find.byKey(const Key('daiKenh_$uB'))).dx;
    expect(xB, lessThan(xA), reason: 'kênh B có video mới phải đứng đầu');
    await bam(t, find.byKey(const Key('daiKenh_$uC')));
    expect(find.byType(ManHinhKenh), findsOneWidget);
  });

  testWidgets('K1b kính lúp: gõ có dấu/không dấu, Enter, chọn/bỏ kênh, lọc ngôn ngữ, không thấy → báo, Đóng', (t) async {
    await moTheKenh(t);
    await bam(t, find.byKey(const Key('timKenhK')));
    expect(find.byKey(const Key('oTimKenh')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 600));
    await t.pumpAndSettle();
    expect(find.textContaining('Tủ lạnh').evaluate().length, greaterThan(0));
    await t.enterText(find.byKey(const Key('oTimKenh')), 'pho bo');
    await t.pump(const Duration(milliseconds: 600));
    await t.pumpAndSettle();
    expect(find.text('Phở bò Hà Nội'), findsOneWidget);
    expect(find.text('Tủ lạnh giảm giá'), findsNothing);
    await t.enterText(find.byKey(const Key('oTimKenh')), 'Phở');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    expect(find.text('Phở bò Hà Nội'), findsOneWidget);
    // chọn kênh A làm bộ lọc → không còn Phở
    await t.enterText(find.byKey(const Key('oTimKenh')), '');
    await t.pump(const Duration(milliseconds: 600));
    await t.pumpAndSettle();
    await bam(t, find.byKey(const Key('locKenh_$uA')));
    expect(find.text('Phở bò Hà Nội'), findsNothing);
    expect(find.text('Tủ lạnh giảm giá'), findsOneWidget);
    // bỏ chọn
    await bam(t, find.byKey(const Key('locKenh_$uA')));
    expect(find.text('Phở bò Hà Nội'), findsOneWidget);
    // ngôn ngữ
    await bam(t, find.byKey(const Key('nnKenh_ja')));
    expect(find.textContaining('進撃'), findsOneWidget);
    expect(find.text('Phở bò Hà Nội'), findsNothing);
    await bam(t, find.byKey(const Key('nnKenh_en')));
    expect(find.text('Cooking pasta at home'), findsOneWidget);
    for (final m in ['tatCa', 'vi', 'zh', 'ko']) {
      await bam(t, find.byKey(Key('nnKenh_$m')));
    }
    expect(find.byKey(const Key('timKenhTrong')), findsOneWidget, reason: 'tiếng Hàn: không video nào → phải báo');
    await bam(t, find.byKey(const Key('nnKenh_tatCa')));
    await t.enterText(find.byKey(const Key('oTimKenh')), 'zzzz không có');
    await t.pump(const Duration(milliseconds: 600));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('timKenhTrong')), findsOneWidget);
    await bam(t, find.byKey(const Key('dongTimKenh')));
    expect(find.byKey(const Key('oTimKenh')), findsNothing);
    expect(find.byKey(const Key('daiKenh_$uA')), findsOneWidget);
    khongVang(t);
  });

  testWidgets('K2a Quản lý: lọc có dấu / không dấu, xoá ô lọc, đổi 3 kiểu sắp xếp, lọc không khớp → báo', (t) async {
    await moTheKenh(t, thay: {uC: ['cu000000001']});
    await bam(t, find.byKey(const Key('quanLyKenh')));
    await t.enterText(find.byKey(const Key('locKenh')), 'dien');
    await t.pump();
    expect(find.byKey(const Key('kenh_$uA')), findsOneWidget);
    expect(find.byKey(const Key('kenh_$uB')), findsNothing);
    await t.enterText(find.byKey(const Key('locKenh')), 'ĐIỆN máy');
    await t.pump();
    expect(find.byKey(const Key('kenh_$uA')), findsOneWidget);
    await bam(t, find.byKey(const Key('xoaLocKenh')));
    expect(find.byKey(const Key('kenh_$uB')), findsOneWidget);
    double y(String u) => t.getTopLeft(find.byKey(Key('kenh_$u'))).dy;
    // mới theo dõi: A, B, C
    expect(y(uA) < y(uB) && y(uB) < y(uC), isTrue);
    await bam(t, find.byKey(const Key('sapKenh'))); // A–Z: Anime, Bếp, Điện
    expect(y(uC) < y(uB) && y(uB) < y(uA), isTrue, reason: 'A–Z sai thứ tự');
    await bam(t, find.byKey(const Key('sapKenh'))); // có video mới: C đầu
    expect(y(uC) < y(uA), isTrue);
    await bam(t, find.byKey(const Key('sapKenh'))); // quay vòng về mới theo dõi
    expect(y(uA) < y(uB), isTrue);
    await t.enterText(find.byKey(const Key('locKenh')), 'xyz');
    await t.pump();
    expect(find.byKey(const Key('kenhKhongKhop')), findsOneWidget);
  });

  testWidgets('K2b bỏ theo dõi → thanh Hoàn tác → kênh về đúng chỗ cũ', (t) async {
    await moTheKenh(t);
    await bam(t, find.byKey(const Key('quanLyKenh')));
    await bam(t, find.byKey(const Key('boKenh_$uB')));
    expect(find.byKey(const Key('kenh_$uB')), findsNothing);
    expect((await KhoRieng.kenh()).map((k) => k.url), [uA, uC]);
    await t.tap(find.text('Hoàn tác'));
    await t.pumpAndSettle();
    expect((await KhoRieng.kenh()).map((k) => k.url), [uA, uB, uC]);
    expect(find.byKey(const Key('kenh_$uB')), findsOneWidget);
  });

  testWidgets('K2c mạng chậm (kênh 10 giây mới trả lời): bấm bỏ theo dõi → dòng kênh phải mất ngay', (t) async {
    await moTheKenh(t);
    await bam(t, find.byKey(const Key('quanLyKenh')));
    tra['ytKenh'] = (c) async {
      await Future<void>.delayed(const Duration(seconds: 10));
      return kenhTra((c.arguments as Map)['url'] as String);
    };
    await t.tap(find.byKey(const Key('boKenh_$uB')));
    await t.pump(const Duration(milliseconds: 500));
    final conHien = find.byKey(const Key('kenh_$uB')).evaluate().isNotEmpty;
    await t.pump(const Duration(seconds: 11));
    await t.pumpAndSettle();
    expect(conHien, isFalse, reason: 'mạng chậm: bấm "Đang theo dõi" xong kênh vẫn nằm đó tới khi tải xong video mới (tới 15 giây)');
  });

  testWidgets('K2d nhập Google Takeout: file đúng (có dấu phẩy trong tên, trùng kênh), file sai, file rỗng, huỷ', (t) async {
    await moTheKenh(t);
    await bam(t, find.byKey(const Key('quanLyKenh')));
    tra['chonTepChu'] = {
      'chu': '\uFEFFChannel Id,Channel Url,Channel Title\r\nUCaaaaaaaaaaaaaaaaaaaaaa,http://www.youtube.com/channel/UCaaaaaaaaaaaaaaaaaaaaaa,Điện Máy Xanh\r\nUCdddddddddddddddddddddd,http://www.youtube.com/channel/UCdddddddddddddddddddddd,"Tôi, bạn và mèo"\r\n'
    };
    await bam(t, find.byKey(const Key('nhapTakeoutQl')));
    expect(find.textContaining('Đã thêm 1'), findsOneWidget);
    final ds = await KhoRieng.kenh();
    expect(ds.length, 4);
    expect(ds.last.ten, 'Tôi, bạn và mèo');
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    tra['chonTepChu'] = {'chu': 'đây là file ảnh không phải csv'};
    await bam(t, find.byKey(const Key('nhapTakeoutQl')));
    expect(find.text('File không có kênh nào (cần subscriptions.csv)'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    tra['chonTepChu'] = {'chu': ''};
    await bam(t, find.byKey(const Key('nhapTakeoutQl')));
    expect(find.text('File không có kênh nào (cần subscriptions.csv)'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    tra['chonTepChu'] = {'huy': true};
    await bam(t, find.byKey(const Key('nhapTakeoutQl')));
    expect((await KhoRieng.kenh()).length, 4);
    // Quản lý vừa nhập xong có cập nhật danh sách không
    expect(find.byKey(const Key('kenh_https://www.youtube.com/channel/UCdddddddddddddddddddddd'), skipOffstage: false), findsOneWidget, reason: 'nhập xong trang Quản lý không hiện kênh mới');
  });

  Future<void> moTrangKenh(WidgetTester t, {bool loi = false}) async {
    moKenhMock();
    if (loi) tra['ytKenh'] = {'loi': 'IOException'};
    await mo(t, const ManHinhKenh(kenh: KenhYt(url: uA, ten: 'Điện Máy Xanh')));
  }

  testWidgets('K3a trang kênh: Tìm trong kênh, Mở bằng app gốc, từng thẻ, Xem thêm → Giới thiệu, Dịch mô tả ↔ Bản gốc, Bài đăng, Theo dõi', (t) async {
    await moTrangKenh(t);
    for (final k in ['kenhTim', 'kenhMoYoutube', 'nutTheoDoi', 'kenhXemThem']) {
      bamDuoc(find.byKey(Key(k)), ly: k);
    }
    await bam(t, find.byKey(const Key('kenhMoYoutube')));
    expect((lenh('moYoutube').last.arguments as Map)['url'], uA);
    for (final l in ['videos', 'shorts', 'livestreams', 'playlists', 'gioiThieu', 'trangChu']) {
      debugPrint('L2B the $l: ${find.byKey(Key('the_$l'), skipOffstage: false).evaluate().length}');
      await bam(t, find.byKey(Key('the_$l')));
      khongVang(t);
    }
    await t.fling(find.byKey(const Key('dsKenh')), const Offset(0, 800), 2000);
    await t.pumpAndSettle();
    await bam(t, find.byKey(const Key('kenhXemThem')));
    expect(find.byKey(const Key('dichMoTa')), findsOneWidget);
    tra['dichTieuDe'] = (c) => {'ds': [for (final _ in ((c.arguments as Map)['ds'] as List)) 'Bản dịch']};
    await bam(t, find.byKey(const Key('dichMoTa')));
    expect(find.textContaining('Bản dịch'), findsOneWidget);
    expect(find.text('Xem bản gốc'), findsOneWidget);
    await bam(t, find.byKey(const Key('dichMoTa')));
    expect(find.textContaining('Dòng mô tả kênh'), findsOneWidget);
    await bam(t, find.byKey(const Key('xemBaiDang')));
    expect((lenh('moYoutube').last.arguments as Map)['url'], '$uA/posts');
    await t.fling(find.byKey(const Key('dsKenh')), const Offset(0, 800), 2000);
    await t.pumpAndSettle();
    await bam(t, find.byKey(const Key('nutTheoDoi')));
    expect(await KhoRieng.dangTheoDoi(uA), isTrue);
    await bam(t, find.byKey(const Key('nutTheoDoi')));
    expect(await KhoRieng.dangTheoDoi(uA), isFalse);
    await bam(t, find.byKey(const Key('kenhTim')));
    expect(find.byType(TimTrongKenh), findsOneWidget);
  });

  testWidgets('K3b dịch mô tả lỗi mạng → báo, nút vẫn bấm lại được', (t) async {
    await moTrangKenh(t);
    await bam(t, find.byKey(const Key('kenhXemThem')));
    tra['dichTieuDe'] = null;
    await bam(t, find.byKey(const Key('dichMoTa')));
    expect(t.widget<TextButton>(find.byKey(const Key('dichMoTa'))).onPressed, isNotNull);
    expect(find.text('Dịch sang tiếng Việt'), findsOneWidget);
  });

  testWidgets('K3c trang kênh lỗi → báo + Thử lại; thử lại được thì hiện', (t) async {
    await moTrangKenh(t, loi: true);
    expect(find.byKey(const Key('baoLoiKenh')), findsOneWidget);
    moKenhMock();
    await bam(t, find.descendant(of: find.byKey(const Key('baoLoiKenh')), matching: find.text('Thử lại')));
    expect(find.byKey(const Key('baoLoiKenh')), findsNothing);
    expect(find.byKey(const Key('the_videos')), findsOneWidget);
  });

  testWidgets('K3d Tìm trong kênh: mất mạng → phải báo lỗi mạng + Thử lại, không được báo "Không có kết quả"', (t) async {
    tra['ytTimLoc'] = {'loi': 'IOException: mất mạng'};
    await mo(t, const TimTrongKenh(kenh: KenhYt(url: uA, ten: 'Điện Máy Xanh'), goc: 'en', dich: 'vi'));
    await t.enterText(find.byKey(const Key('oTimKenh')), 'tủ lạnh');
    await bam(t, find.byKey(const Key('nutTimKenh')));
    expect(find.text('Không có kết quả'), findsNothing, reason: 'mất mạng mà báo "Không có kết quả" — khách tưởng kênh không có video');
  });

  Future<void> moDsPhat(WidgetTester t, {int soTrang = 1}) async {
    tra['ytDanhSach'] = (c) {
      final trang = (c.arguments as Map)['trang'] as String?;
      final n = trang == null ? 0 : int.parse(trang);
      return {'muc': [for (var i = 0; i < 5; i++) vd('ds${n}0000000$i', 'Bài ${n * 5 + i + 1}')], 'tiep': n + 1 < soTrang ? '${n + 1}' : null};
    };
    await mo(t, const ManHinhDsPhat(d: DsPhatYt(url: 'https://www.youtube.com/playlist?list=PL1', ten: 'Album 1', so: 15)));
  }

  testWidgets('K4a danh sách phát: Phát tất cả → bài 1 phát, 4 bài sau vào hàng chờ + nối trang sau', (t) async {
    await moDsPhat(t, soTrang: 3);
    final pp = PhienPhat.ban;
    await t.drag(find.byKey(const Key('dsPhatKenh')), const Offset(0, 300));
    await t.pumpAndSettle();
    await bam(t, find.byKey(const Key('phatTatCa')));
    expect(pp.video?.id, 'ds000000000');
    await t.pumpAndSettle();
    expect(pp.hangCho.length, greaterThanOrEqualTo(4));
    expect(pp.hangCho.first.id, 'ds000000001');
  });

  testWidgets('K4b chạm bài 3 → phát bài 3, hàng chờ bắt đầu từ bài 4; Trộn bài: đủ bài, không trùng', (t) async {
    await moDsPhat(t);
    final pp = PhienPhat.ban;
    await bam(t, find.byKey(const Key('dong_ds000000002')));
    expect(pp.video?.id, 'ds000000002');
    expect(pp.hangCho.map((v) => v.id), ['ds000000003', 'ds000000004']);
    khoaDieuHuong.currentState!.pop();
    await t.pumpAndSettle();
    await t.drag(find.byKey(const Key('dsPhatKenh')), const Offset(0, 300));
    await t.pumpAndSettle();
    await bam(t, find.byKey(const Key('tronBai')));
    final tat = {pp.video!.id, ...pp.hangCho.map((v) => v.id)};
    expect(tat.length, 5);
  });

  testWidgets('K4c danh sách phát lỗi → Thử lại', (t) async {
    tra['ytDanhSach'] = {'loi': 'x'};
    await mo(t, const ManHinhDsPhat(d: DsPhatYt(url: 'u', ten: 'Album')));
    expect(find.text('Thử lại'), findsOneWidget);
    tra['ytDanhSach'] = {'muc': [vd('ok000000001', 'Bài OK')], 'tiep': null};
    await bam(t, find.text('Thử lại'));
    expect(find.text('Bài OK'), findsOneWidget);
  });

  testWidgets('X24 đang lọc theo kênh A ở thẻ Kênh, bỏ theo dõi A (ở trang video) rồi quay lại → kênh A phải biến mất khỏi dải/bộ lọc', (t) async {
    await moTheKenh(t);
    await bam(t, find.byKey(const Key('timKenhK')));
    await t.pump(const Duration(milliseconds: 600));
    await t.pumpAndSettle();
    await bam(t, find.byKey(const Key('locKenh_$uA')));
    // giả lập: mở video, bấm bỏ theo dõi ở trang video, quay lại
    await KhoRieng.theoDoi(const KenhYt(url: uA, ten: 'Điện Máy Xanh'), false);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('locKenh_$uA')), findsNothing, reason: 'đã bỏ theo dõi mà kênh vẫn nằm trong dải lọc');
  });

  testWidgets('X31 xoay ngang thẻ Kênh / trang kênh / danh sách phát: không tràn', (t) async {
    await moTheKenh(t);
    xoay(t, true);
    await t.pumpAndSettle();
    khongVang(t);
    await bam(t, find.byKey(const Key('quanLyKenh')));
    khongVang(t);
    xoay(t, false);
    await t.pumpAndSettle();
    khongVang(t);
  });
}
