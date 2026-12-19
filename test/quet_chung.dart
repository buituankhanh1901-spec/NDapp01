// LUỒNG 1 (19/12/2026) — bộ QUÉT NÚT dùng chung cho mọi màn (vai khách hàng khó tính).
// Tìm MỌI chỗ bấm được (kể cả nút không có khoá), cuộn hết trang, bấm từng nút trên một màn mới,
// ghi tác dụng: lệnh xuống máy · đổi màn · mở bảng/hộp thoại · đổi giao diện · lưu dữ liệu. Văng lỗi = LỖI.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/dong_co.dart';

Map vdQ(String id, String ten, {int giay = 600, bool ngan = false}) =>
    {'id': id, 'ten': ten, 'kenh': 'Kênh mèo', 'kenhUrl': 'https://www.youtube.com/channel/UCkenhmeo000000000000000', 'xem': 1000, 'luc': '1 ngày trước', 'giay': giay, 'anh': '', if (ngan) 'ngan': true};

/// Giả kênh máy trả dữ liệu như thật (đủ để mọi nút có việc để làm).
final goiQ = <MethodCall>[];
Future<Object?> Function(MethodCall c)? themTraLoi; // màn nào cần thêm thì gán

Future<Object?> traLoiChung(MethodCall c) async {
  goiQ.add(c);
  final r = await themTraLoi?.call(c);
  if (r != null) return r;
  final a = c.arguments is Map ? c.arguments as Map : const {};
  switch (c.method) {
    case 'ytThinhHanh':
      return {'muc': [for (var i = 0; i < 6; i++) vdQ('th00000000$i', 'Thịnh hành $i')], 'tiep': null};
    case 'ytTim':
      return {'muc': [for (var i = 0; i < 6; i++) vdQ('tim0000000$i', 'Kết quả $i')], 'tiep': 'trang2'};
    case 'ytTimLoc':
      return {
        'muc': [for (var i = 0; i < 6; i++) vdQ('tim0000000$i', 'Kết quả $i')],
        'kenh': [{'url': 'https://www.youtube.com/channel/UCkenhmeo000000000000000', 'ten': 'Kênh mèo', 'sub': 1200, 'so': 30}],
        'ds': [{'url': 'https://www.youtube.com/playlist?list=PLabc', 'ten': 'Album mèo', 'so': 12, 'anh': ''}],
        'tiep': null
      };
    case 'ytKenh':
      return {
        'url': a['url'] ?? '', 'ten': 'Kênh mèo', 'anh': '', 'sub': 1200, 'moTa': 'Kênh về mèo. 0:30 mốc', 'muc': [for (var i = 0; i < 4; i++) vdQ('kv00000000$i', 'Video kênh $i')],
        'the': [{'loai': 'videos', 'ma': 'v1'}, {'loai': 'shorts', 'ma': 's1'}, {'loai': 'livestreams', 'ma': 'l1'}, {'loai': 'playlists', 'ma': 'p1'}]
      };
    case 'ytTheKenh':
      final ma = '${a['ma']}';
      if (ma == 'p1') return {'muc': [], 'ds': [{'url': 'https://www.youtube.com/playlist?list=PLabc', 'ten': 'Album mèo', 'so': 4, 'anh': ''}], 'tiep': null};
      return {'muc': [for (var i = 0; i < 4; i++) {...vdQ('${ma.padRight(3, 'x')}clip00$i', 'Clip $ma $i', giay: 30), 'ngan': ma == 's1'}], 'tiep': null};
    case 'ytDanhSach':
      return {'muc': [for (var i = 0; i < 4; i++) vdQ('ds00000000$i', 'Bài album $i')], 'tiep': null};
    case 'ytThongTin':
      return {
        'id': a['id'], 'ten': 'Video', 'kenh': 'Kênh mèo', 'kenhUrl': 'https://www.youtube.com/channel/UCkenhmeo000000000000000', 'kenhSub': 1200, 'thich': 10, 'moTa': 'Mô tả 0:30',
        'lienQuan': [for (var i = 0; i < 4; i++) vdQ('lq00000000$i', 'Liên quan $i')], 'chuong': [], 'giay': 600
      };
    case 'dsBanDich':
    case 'taiTienDo':
    case 'dsDaTai':
      return <Object?>[];
    case 'pgTrangThai':
      return {'id': '', 'ms': 0, 'chay': false};
  }
  return null;
}

void datGiaChung() {
  goiQ.clear();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, traLoiChung);
}

class DemDoiMan extends NavigatorObserver {
  int lan = 0;
  @override
  void didPush(Route r, Route? p) => lan++;
  @override
  void didPop(Route r, Route? p) => lan++;
  @override
  void didReplace({Route? newRoute, Route? oldRoute}) => lan++;
}

bool _bamDuoc(Widget w) {
  if (w is InkWell) return w.onTap != null || w.onLongPress != null;
  if (w is InkResponse) return w.onTap != null || w.onLongPress != null;
  if (w is GestureDetector) return w.onTap != null || w.onLongPress != null || w.onLongPressStart != null || w.onDoubleTap != null;
  if (w is ButtonStyleButton) return w.onPressed != null;
  if (w is IconButton) return w.onPressed != null;
  if (w is ListTile) return w.onTap != null || w.onLongPress != null;
  if (w is Switch) return w.onChanged != null;
  if (w is Checkbox) return w.onChanged != null;
  if (w is ChoiceChip) return w.onSelected != null;
  if (w is FilterChip) return w.onSelected != null;
  if (w is ActionChip) return w.onPressed != null;
  if (w is InputChip) return w.onPressed != null || w.onDeleted != null;
  if (w is PopupMenuButton) return w.enabled;
  return false;
}

bool _coGiu(Widget w) =>
    (w is InkWell && w.onLongPress != null) || (w is InkResponse && w.onLongPress != null) || (w is GestureDetector && (w.onLongPress != null || w.onLongPressStart != null)) || (w is ListTile && w.onLongPress != null);

/// Tên dễ đọc của một chỗ bấm: khoá, hoặc chữ / tooltip / biểu tượng bên trong.
String tenNut(Element e) {
  final k = e.widget.key;
  if (k is ValueKey) return 'khoá:${k.value}';
  final chu = <String>[];
  void duyet(Element x) {
    final w = x.widget;
    if (w is Text && (w.data ?? '').trim().isNotEmpty) chu.add(w.data!.trim());
    if (w is Tooltip && w.message != null) chu.add('[${w.message}]');
    if (chu.length < 2) x.visitChildren(duyet);
  }

  duyet(e);
  if (chu.isEmpty) {
    void ic(Element x) {
      final w = x.widget;
      if (w is Icon && chu.isEmpty) chu.add('icon:${w.icon?.codePoint.toRadixString(16)}');
      if (chu.isEmpty) x.visitChildren(ic);
    }

    ic(e);
  }
  return '${e.widget.runtimeType}:${chu.take(2).join(' / ')}';
}

/// Những chỗ bấm được đang nhìn thấy (bỏ chỗ nằm trong chỗ bấm khác đã tính).
List<Element> choBam(WidgetTester t) {
  final ds = <Element>[];
  for (final e in find.byWidgetPredicate(_bamDuoc).hitTestable().evaluate()) {
    ds.add(e);
  }
  // loại trùng: GestureDetector bên trong InkWell của cùng nút
  final kq = <Element>[];
  for (final e in ds) {
    var trong = false;
    e.visitAncestorElements((a) {
      if (ds.contains(a) && a.widget is! Scaffold) {
        trong = a.widget is ButtonStyleButton || a.widget is IconButton || a.widget is ListTile || a.widget is ChoiceChip || a.widget is FilterChip;
        return !trong;
      }
      return true;
    });
    if (!trong) kq.add(e);
  }
  return kq;
}

Finder _cuonChinh() {
  Element? lon;
  double dt = 0;
  for (final e in find.byType(Scrollable).hitTestable().evaluate()) {
    final s = e.widget as Scrollable;
    if (s.axisDirection != AxisDirection.down) continue;
    final b = e.renderObject is RenderBox ? (e.renderObject as RenderBox).size : Size.zero;
    if (b.width * b.height > dt) {
      dt = b.width * b.height;
      lon = e;
    }
  }
  return lon == null ? find.byKey(const Key('__khong_co__')) : find.byElementPredicate((x) => x == lon);
}

String chuKy(WidgetTester t) {
  final c = [for (final e in find.byType(Text).hitTestable().evaluate()) (e.widget as Text).data ?? ''];
  final i = [for (final e in find.byType(Icon).hitTestable().evaluate()) '${(e.widget as Icon).icon?.codePoint}'];
  final sw = [for (final e in find.byType(Switch).evaluate()) '${(e.widget as Switch).value}'];
  // màu nền (nút được tô / chấm PIN / thẻ đang chọn) cũng là tác dụng thấy được
  final mau = [
    for (final e in find.byType(DecoratedBox).hitTestable().evaluate())
      if ((e.widget as DecoratedBox).decoration is BoxDecoration) '${((e.widget as DecoratedBox).decoration as BoxDecoration).color?.toARGB32()}',
    for (final e in find.byType(Material).hitTestable().evaluate()) '${(e.widget as Material).color?.toARGB32()}',
  ];
  return '${c.join('|')}#${i.join(',')}#${sw.join(',')}#${mau.join(',')}';
}

class KetQuaNut {
  final int trang;
  final String ten;
  final String tacDung;
  KetQuaNut(this.trang, this.ten, this.tacDung);
}

/// Quét một màn. [dung] dựng màn (trả về observer đổi màn); [chuanBi] làm sau khi dựng (vd chọn thẻ).
/// [soTrang] số lần cuộn 500px để tìm thêm nút ở dưới.
Future<List<KetQuaNut>> quetMan(WidgetTester t, Future<DemDoiMan> Function() dung, {Future<void> Function()? chuanBi, Future<void> Function()? don, int soTrang = 4, Set<String> boQua = const {}}) async {
  final kq = <KetQuaNut>[];
  Future<void> moi(int trang) async {
    await dung();
    if (chuanBi != null) await chuanBi();
    for (var p = 0; p < trang; p++) {
      final f = _cuonChinh();
      if (f.evaluate().isEmpty) break;
      await t.drag(f, const Offset(0, -500));
      await t.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> dong() async {
    if (don != null) await don();
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  }

  final daThay = <String>{};
  for (var trang = 0; trang <= soTrang; trang++) {
    await moi(trang);
    final ds = <String>[
      for (final e in choBam(t)) ...[tenNut(e), if (_coGiu(e.widget)) 'GIỮ ${tenNut(e)}'],
    ];
    await dong();
    var cuoiTrang = true;
    for (var i = 0; i < ds.length; i++) {
      final ten = ds[i];
      if (daThay.contains(ten) || boQua.any(ten.contains)) continue;
      cuoiTrang = false;
      daThay.add(ten);
      final dem = await dung();
      if (chuanBi != null) await chuanBi();
      for (var p = 0; p < trang; p++) {
        final f = _cuonChinh();
        if (f.evaluate().isEmpty) break;
        await t.drag(f, const Offset(0, -500));
        await t.pump(const Duration(milliseconds: 300));
      }
      final giu = ten.startsWith('GIỮ ');
      final tenGoc = giu ? ten.substring(4) : ten;
      final ht = choBam(t);
      final e = ht.where((x) => tenNut(x) == tenGoc).firstOrNull;
      if (e == null) {
        kq.add(KetQuaNut(trang, ten, 'không thấy lại sau khi dựng lại màn'));
        await dong();
        continue;
      }
      final sp = await SharedPreferences.getInstance();
      final spTruoc = {for (final k in sp.getKeys()) k: '${sp.get(k)}'};
      final gdTruoc = chuKy(t);
      goiQ.clear();
      dem.lan = 0;
      Object? loi;
      try {
        if (giu) {
          await t.longPress(find.byElementPredicate((x) => x == e), warnIfMissed: false);
        } else {
          await t.tap(find.byElementPredicate((x) => x == e), warnIfMissed: false);
        }
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
      } catch (x) {
        loi = x;
      }
      final ex = t.takeException();
      final spSau = {for (final k in sp.getKeys()) k: '${sp.get(k)}'};
      final coBang = find.byType(BottomSheet).evaluate().isNotEmpty || find.byType(Dialog).evaluate().isNotEmpty || find.byType(AlertDialog).evaluate().isNotEmpty;
      final td = [
        if (goiQ.isNotEmpty) 'lệnh: ${goiQ.map((c) => c.method).toSet().take(4).join(",")}',
        if (dem.lan > 0) 'đổi màn',
        if (coBang) 'mở bảng',
        if (spSau.toString() != spTruoc.toString()) 'lưu dữ liệu',
        if (chuKy(t) != gdTruoc) 'đổi giao diện',
      ];
      final l = loi ?? ex;
      kq.add(KetQuaNut(trang, ten, l != null ? 'LỖI: ${'$l'.split('\n').first}' : (td.isEmpty ? 'KHÔNG TÁC DỤNG' : td.join(' · '))));
      // đóng bảng như người dùng bấm ra ngoài
      for (var j = 0; j < 3 && (find.byType(BottomSheet).evaluate().isNotEmpty || find.byType(Dialog).evaluate().isNotEmpty); j++) {
        await t.tapAt(const Offset(10, 10));
        await t.pump(const Duration(milliseconds: 400));
      }
      await dong();
    }
    if (cuoiTrang && trang > 0) break;
  }
  return kq;
}

void inKetQua(String man, List<KetQuaNut> kq) {
  // ignore: avoid_print
  for (final k in kq) print('QUET[$man][trang ${k.trang}] ${k.ten} → ${k.tacDung}');
  // ignore: avoid_print
  print('QUET[$man] TỔNG ${kq.length} nút · LỖI ${kq.where((k) => k.tacDung.startsWith('LỖI')).length} · KHÔNG TÁC DỤNG ${kq.where((k) => k.tacDung == 'KHÔNG TÁC DỤNG').length}');
}

void manHinhMay(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.75;
}

Future<void> choXong(WidgetTester t, [int lan = 8]) async {
  for (var i = 0; i < lan; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

Completer<T> treo<T>() => Completer<T>();
