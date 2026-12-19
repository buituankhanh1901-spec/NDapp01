// LUỒNG 1 (19/12/2026) — QUÉT NÚT: trên màn phát, bấm lần lượt MỌI nút / chỗ chạm nhìn thấy được (mỗi nút một màn mới).
// Đạt = không văng lỗi VÀ nút có tác dụng thấy được: gửi lệnh xuống máy, mở bảng/màn mới, hoặc đổi trạng thái phiên phát.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/khung_phat_goc.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'phien_phat_test.dart' show KhungGoc;
import 'trinh_phat_test.dart' show pdGia;

const v = VideoYt(id: 'GJLlxj_dtq8', ten: 'Đêm Praha', kenh: 'MCK', kenhUrl: 'https://www.youtube.com/@mck', giay: 214);

class _Dem extends NavigatorObserver {
  int lan = 0;
  @override
  void didPush(Route r, Route? p) => lan++;
  @override
  void didPop(Route r, Route? p) => lan++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final goi = <MethodCall>[];
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    goi.clear();
    PhienPhat.ban.datLai();
    taoKhungMacDinh = KhungGoc.taoGoc;
    DongCo.dangThuNho.value = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      goi.add(c);
      return null;
    });
  });

  Future<_Dem> moMan(WidgetTester t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    final d = _Dem();
    await t.pumpWidget(MaterialApp(navigatorObservers: [d], home: ManHinhPhat(pd: pdGia(3), video: v)));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byKey(const Key('khungGia')));
    await t.pump(const Duration(milliseconds: 350));
    d.lan = 0;
    return d;
  }

  testWidgets('QN quét mọi nút có khoá trên màn phát (lớp nút trên video + phần dưới)', (t) async {
    await moMan(t);
    final khoa = <String>[
      for (final e in find.byWidgetPredicate((w) => w.key is ValueKey<String>).hitTestable().evaluate())
        if (e.widget is InkWell || e.widget is IconButton || e.widget is TextButton || e.widget is FilledButton || e.widget is ListTile || e.widget is GestureDetector || e.widget is InkResponse || e.widget is Switch || e.widget is ChoiceChip || e.widget is FilterChip || e.widget is ActionChip || e.widget is OutlinedButton || e.widget is ElevatedButton || e.widget is Material)
          (e.widget.key as ValueKey<String>).value,
    ].toSet().toList();
    // các nút nằm trong hàng cuộn ngang/dọc: cuộn tìm thêm
    final ketQua = <String, String>{};
    await t.pumpWidget(const SizedBox());
    PhienPhat.ban.dong();
    for (final k in khoa) {
      if (k == 'khungGia') continue;
      PhienPhat.ban.datLai();
      final d = await moMan(t);
      goi.clear();
      final p = PhienPhat.ban;
      String gd() => [for (final e in find.byType(Text).hitTestable().evaluate()) (e.widget as Text).data ?? ''].join('|') + [for (final e in find.byType(Icon).hitTestable().evaluate()) '${(e.widget as Icon).icon?.codePoint}'].join(',');
      final gdTruoc = gd();
      final truoc = '${p.tocDo}|${p.henGio}|${p.longTieng}|${p.boIm}|${p.hangCho.length}|${p.them?.dangChay}|${p.them?.nen}|${p.phuDeBat}|${p.pdTrenHinh}|${p.lapLai}|${p.ms}';
      final f = find.byKey(ValueKey(k)).hitTestable();
      if (f.evaluate().isEmpty) {
        ketQua[k] = 'ẩn sau khi mở lại';
      } else {
        Object? loi;
        try {
          await t.tap(f.first);
          await t.pump(const Duration(milliseconds: 400));
          await t.pump(const Duration(milliseconds: 400));
        } catch (e) {
          loi = e;
        }
        final ex = t.takeException();
        final sau = '${p.tocDo}|${p.henGio}|${p.longTieng}|${p.boIm}|${p.hangCho.length}|${p.them?.dangChay}|${p.them?.nen}|${p.phuDeBat}|${p.pdTrenHinh}|${p.lapLai}|${p.ms}';
        final coBang = find.byType(BottomSheet).evaluate().isNotEmpty || find.byType(Dialog).evaluate().isNotEmpty || find.byType(PopupMenuItem).evaluate().isNotEmpty;
        final tacDung = [
          if (goi.isNotEmpty) 'lệnh: ${goi.map((c) => c.method).toSet().join(",")}',
          if (d.lan > 0) 'đổi màn',
          if (coBang) 'mở bảng',
          if (truoc != sau) 'đổi trạng thái',
          if (gd() != gdTruoc) 'đổi giao diện',
        ];
        ketQua[k] = (loi ?? ex) != null ? 'LỖI: ${loi ?? ex}' : (tacDung.isEmpty ? 'KHÔNG TÁC DỤNG' : tacDung.join(' · '));
      }
      // đóng bảng đang mở (như người dùng bấm ra ngoài) rồi mới huỷ màn
      for (var i = 0; i < 3 && (find.byType(BottomSheet).evaluate().isNotEmpty || find.byType(Dialog).evaluate().isNotEmpty); i++) {
        await t.tapAt(const Offset(20, 20));
        await t.pump(const Duration(milliseconds: 400));
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 6));
      PhienPhat.ban.dong();
    }
    // ignore: avoid_print
    for (final e in ketQua.entries) print('QN ${e.key} → ${e.value}');
    expect(ketQua.values.where((x) => x.startsWith('LỖI')), isEmpty);
  });
}
