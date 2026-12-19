// LUỒNG 1 (19/12/2026) — quét từng nút: Trang chủ, Clip, Kênh, Của tôi (khách hàng khó tính).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/k_dich_vu.dart';
import 'package:dich_song_ngu/man_hinh_youtube.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/trang_k.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'phien_phat_test.dart' show KhungGoc;
import 'quet_chung.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    NguonYt.xoaNhoTim();
    DeXuatSach.bat = false;
    DongCo.dangThuNho.value = false;
    taoKhungMacDinh = KhungGoc.taoGoc;
    PhienPhat.ban.datLai();
    datGiaChung();
  });

  Future<DemDoiMan> dung(WidgetTester t) async {
    SharedPreferences.setMockInitialValues({
      'kenhTheoDoi': '[{"url":"https://www.youtube.com/channel/UCkenhmeo000000000000000","ten":"Kênh mèo","anh":""},{"url":"https://www.youtube.com/channel/UCkenhcho000000000000000","ten":"Kênh chó","anh":""}]',
      'xemSau': '[{"id":"xs000000001","ten":"Xem sau 1","kenh":"Kênh mèo","giay":300}]',
      'danhSachPhat': '{"Nhạc đêm":[{"id":"dn000000001","ten":"Bài đêm 1","kenh":"K","giay":200}]}',
      'lichSuXem': '[{"id":"ls000000001","ten":"Đã xem 1","kenh":"K","giay":600,"ms":120000,"lucXem":1766000000000},{"id":"ls000000002","ten":"Đã xem 2","kenh":"K","giay":600,"ms":0,"lucXem":1766000000000}]',
    });
    PhienPhat.ban.datLai();
    TaiVeK.ban.daTai = [
      const MucTai(ma: 'm1', id: 'tai00000001', loai: 'video', ten: 'File tải 1', uri: 'content://x/1', moTa: '720p', pt: 100, byte: 1000000, luc: 1, xong: true),
      const MucTai(ma: 'm2', id: 'tai00000002', loai: 'amthanh', ten: 'File tải 2', uri: 'content://x/2', moTa: 'm4a', pt: 100, byte: 500000, luc: 1, xong: true),
    ];
    manHinhMay(t);
    final d = DemDoiMan();
    await t.pumpWidget(MaterialApp(navigatorKey: khoaDieuHuong, navigatorObservers: [d], home: const ManHinhYoutube()));
    await choXong(t);
    return d;
  }

  for (final (i, ten) in [(0, 'Trang chủ'), (1, 'Clip'), (2, 'Kênh'), (3, 'Của tôi')]) {
    testWidgets('QK$i quét mọi nút thẻ $ten', (t) async {
      final kq = await quetMan(t, () => dung(t), chuanBi: () async {
        if (i > 0) {
          await t.tap(find.byKey(Key('theK_$i')));
          await choXong(t);
        }
      }, don: () async {
        PhienPhat.ban.dong();
      }, soTrang: 6);
      inKetQua(ten, kq);
      expect(kq.where((k) => k.tacDung.startsWith('LỖI')).map((k) => '${k.ten} ${k.tacDung}'), isEmpty);
    }, timeout: const Timeout(Duration(minutes: 8)));
  }
}
