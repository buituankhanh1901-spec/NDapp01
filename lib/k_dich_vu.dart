// DỊCH VỤ CHO GIAO DIỆN K (1.7.3) — phần không vẽ: dịch nhanh, AI tóm tắt / chia chương, bình luận, tải về, sổ từ, tìm trong lời nói.
// Kế hoạch + lỗi dự kiến: KE-HOACH-1.7.3.md (mã A…E). Bài kiểm tra: test/k_dich_vu_test.dart.
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cai_dat_ai.dart';
import 'dong_co.dart';
import 'hop_den.dart';
import 'youtube.dart';

/// Bỏ dấu tiếng Việt + chữ thường (tìm không phân biệt dấu, B7).
String boDauK(String s) {
  const co = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
  const khong = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
  final t = s.toLowerCase();
  final b = StringBuffer();
  for (final r in t.runes) {
    final c = String.fromCharCode(r);
    final i = co.indexOf(c);
    b.write(i >= 0 ? khong[i] : c);
  }
  return b.toString();
}

/// B7b (1.7.3.2): các chỗ khớp trong một chuỗi → (vị trí, độ dài).
/// Gõ có dấu ("sợ") → chỉ khớp đúng dấu; gõ không dấu ("so") → khớp mọi dấu ("số", "sợ", "so").
List<(int, int)> khopK(String s, String q) {
  final k = q.trim().toLowerCase();
  if (k.isEmpty || s.isEmpty) return const [];
  final coDau = boDauK(k) != k;
  var nguon = coDau ? s.toLowerCase() : boDauK(s);
  final tim = coDau ? k : boDauK(k);
  if (nguon.length != s.length) nguon = s.toLowerCase(); // chữ đặc biệt đổi độ dài → khớp thường
  final kq = <(int, int)>[];
  var i = nguon.indexOf(tim);
  while (i >= 0) {
    kq.add((i, tim.length));
    i = nguon.indexOf(tim, i + tim.length);
  }
  return kq;
}

/// B7: các câu (chỉ số) có chứa từ khoá ở bản gốc hoặc bản dịch.
List<int> timTrongLoi(List<String> goc, List<String> vi, String q) {
  if (q.trim().isEmpty) return const [];
  final kq = <int>[];
  for (var i = 0; i < goc.length; i++) {
    final v = i < vi.length ? vi[i] : '';
    if (khopK(goc[i], q).isNotEmpty || khopK(v, q).isNotEmpty) kq.add(i);
  }
  return kq;
}

/// Mọi chỗ khớp theo thứ tự đọc: câu → bản gốc trước, bản dịch sau.
typedef KhopK = ({int cau, bool vi, int dau, int dai});
List<KhopK> moiChoKhop(List<String> goc, List<String> vi, String q) {
  if (q.trim().isEmpty) return const [];
  final kq = <KhopK>[];
  for (var i = 0; i < goc.length; i++) {
    for (final (d, n) in khopK(goc[i], q)) {
      kq.add((cau: i, vi: false, dau: d, dai: n));
    }
    for (final (d, n) in khopK(i < vi.length ? vi[i] : '', q)) {
      kq.add((cau: i, vi: true, dau: d, dai: n));
    }
  }
  return kq;
}

/// B5: mốc giờ trong mô tả ("1:23", "01:02:03") → (vị trí trong chuỗi, độ dài, mili giây).
List<({int dau, int dai, int ms})> mocGio(String s) {
  final kq = <({int dau, int dai, int ms})>[];
  for (final m in RegExp(r'(?<![\d:])(?:(\d{1,2}):)?(\d{1,2}):(\d{2})(?![\d:])').allMatches(s)) {
    final h = int.tryParse(m.group(1) ?? '0') ?? 0, p = int.parse(m.group(2)!), g = int.parse(m.group(3)!);
    if (g > 59 || (m.group(1) != null && p > 59)) continue;
    kq.add((dau: m.start, dai: m.end - m.start, ms: ((h * 60 + p) * 60 + g) * 1000));
  }
  return kq;
}

/// C9: tiêu đề giật tít (chữ hoa gần hết, hoặc từ 3 dấu ! / ? liền nhau).
bool laGiatTit(String ten) {
  if (RegExp(r'[!?]{3,}').hasMatch(ten)) return true;
  final chu = ten.runes.map(String.fromCharCode).where((c) => c.toLowerCase() != c.toUpperCase()).toList();
  if (chu.length < 12) return false;
  final hoa = chu.where((c) => c == c.toUpperCase()).length;
  return hoa / chu.length > 0.8;
}

typedef ChuongK = ({int ms, String ten});

/// Thông tin thêm của video cho trang xem K (mô tả, chương, ngày đăng, thẻ).
class ThemK {
  final String moTa, luc;
  final List<ChuongK> chuong;
  final List<String> the;
  final int thich;
  const ThemK({this.moTa = '', this.luc = '', this.chuong = const [], this.the = const [], this.thich = -1});
  factory ThemK.tuMap(Map m) => ThemK(
        moTa: (m['moTa'] as String?) ?? '',
        luc: (m['luc'] as String?) ?? '',
        thich: ((m['thich'] as num?) ?? -1).toInt(),
        the: ((m['the'] as List?) ?? const []).map((e) => '$e').toList(),
        chuong: ((m['chuong'] as List?) ?? const []).map((c) => (ms: (((c as Map)['ms'] as num?) ?? 0).toInt(), ten: (c['ten'] as String?) ?? '')).toList(),
      );
}

class NguonK {
  static final Map<String, ThemK> _them = {};
  static final Map<String, String> _dich = {};

  /// Thông tin thêm (gọi chung ytThongTin, lõi giữ bộ nhớ đệm 30 phút).
  static Future<ThemK?> them(String id) async {
    if (_them.containsKey(id)) return _them[id];
    try {
      final r = await DongCo.kenh.invokeMethod<Map>('ytThongTin', {'id': id});
      if (r == null || (r['loi'] as String?)?.isNotEmpty == true) return null;
      return _them[id] = ThemK.tuMap(r);
    } catch (e) {
      HopDen.loi('Thông tin thêm $id: $e');
      return null;
    }
  }

  /// Dịch nhanh một đoạn (Google Dịch online). Lỗi → '' (giao diện hiện bản gốc).
  static Future<String> dich(String chu, {String dich = 'vi'}) async {
    final t = chu.trim();
    if (t.isEmpty) return '';
    final k = '$dich|$t';
    if (_dich.containsKey(k)) return _dich[k]!;
    try {
      final r = await DongCo.kenh.invokeMethod<Map>('dichChu', {'chu': t.length > 4500 ? t.substring(0, 4500) : t, 'dich': dich});
      final kq = ((r?['kq'] as String?) ?? '').trim();
      if (kq.isNotEmpty) _dich[k] = kq;
      return kq;
    } catch (e) {
      HopDen.loi('Dịch nhanh: $e');
      return '';
    }
  }

  static Future<void> docTu(String chu) async {
    try {
      await DongCo.kenh.invokeMethod('docTu', {'chu': chu, 'ngonNgu': 'en'});
    } catch (_) {}
  }

  // ---------- B10 bình luận ----------
  static Future<({List<BinhLuanK> ds, String? tiep, bool tat, String loi})> binhLuan(String id, {String? trang}) async {
    try {
      final r = await DongCo.kenh.invokeMethod<Map>('ytBinhLuan', {'id': id, 'trang': trang});
      final loi = (r?['loi'] as String?) ?? '';
      if (r == null || loi.isNotEmpty) {
        HopDen.loi('Bình luận $id: $loi');
        return (ds: const <BinhLuanK>[], tiep: null, tat: false, loi: loi.isEmpty ? 'không có trả lời' : loi);
      }
      final ds = ((r['ds'] as List?) ?? const []).map((m) => BinhLuanK.tuMap(m as Map)).toList();
      return (ds: ds, tiep: r['tiep'] as String?, tat: r['tat'] == true, loi: '');
    } catch (e) {
      return (ds: const <BinhLuanK>[], tiep: null, tat: false, loi: '$e');
    }
  }
}

class BinhLuanK {
  final String ten, anh, chu, luc;
  final int thich, traLoi;
  final bool ghim, tim;
  const BinhLuanK({this.ten = '', this.anh = '', this.chu = '', this.luc = '', this.thich = 0, this.traLoi = 0, this.ghim = false, this.tim = false});
  factory BinhLuanK.tuMap(Map m) => BinhLuanK(
      ten: (m['ten'] as String?) ?? '',
      anh: (m['anh'] as String?) ?? '',
      chu: (m['chu'] as String?) ?? '',
      luc: (m['luc'] as String?) ?? '',
      thich: ((m['thich'] as num?) ?? 0).toInt(),
      traLoi: ((m['traLoi'] as num?) ?? 0).toInt(),
      ghim: m['ghim'] == true,
      tim: m['tim'] == true);
}

// ---------- B8 / B9: AI tóm tắt, chia chương (chỉ chạy khi người dùng bấm) ----------
class AiK {
  /// Hàm gọi AI (bài kiểm tra thay được).
  static Future<Map?> Function(Map<String, Object?> ts) goi = (ts) => DongCo.kenh.invokeMethod<Map>('aiViet', ts);

  static String _khoa(String loai, String id) => 'ai_${loai}_$id';

  static Future<String?> daLuu(String loai, String id) async {
    try {
      return (await SharedPreferences.getInstance()).getString(_khoa(loai, id));
    } catch (_) {
      return null;
    }
  }

  /// Dựng phần lời nói gửi AI: tối đa ~12 000 ký tự, kèm mốc giây mỗi câu.
  @visibleForTesting
  static String loiCoMoc(List<({int ms, String chu})> cau, {int toiDa = 12000}) {
    final b = StringBuffer();
    for (final c in cau) {
      final d = '[${c.ms ~/ 1000}] ${c.chu.replaceAll('\n', ' ')}\n';
      if (b.length + d.length > toiDa) break;
      b.write(d);
    }
    return b.toString();
  }

  /// Kết quả: (chữ, lỗi). Chưa có khoá AI → lỗi 'khongKhoa'.
  static Future<({String kq, String loi})> viet(String loai, String id, String ten, List<({int ms, String chu})> cau) async {
    if (cau.isEmpty) return (kq: '', loi: 'khongPhuDe');
    final c = await CaiDatAi.doc();
    if (!c.coDu) return (kq: '', loi: 'khongKhoa');
    final he = loai == 'tomTat'
        ? 'Bạn tóm tắt video bằng tiếng Việt cho người Việt. Viết 3 đến 5 câu ngắn, rõ ý chính, không mở đầu, không kết luận, không dùng ký hiệu đầu dòng.'
        : 'Bạn chia video thành 4 đến 8 chương. Mỗi dòng đúng dạng "giây|tên chương tiếng Việt ngắn". Giây lấy từ mốc [giây] có trong lời nói. Không viết gì khác.';
    HopDen.thaoTac('AI $loai cho video $id (${cau.length} câu)');
    try {
      final r = await goi({...c.thamSo(), 'he': he, 'nd': 'Tên video: $ten\n\nLời nói:\n${loiCoMoc(cau)}', 'toiDa': loai == 'tomTat' ? 700 : 500});
      final kq = ((r?['kq'] as String?) ?? '').trim();
      if (kq.isEmpty) {
        final l = (r?['loi'] as String?) ?? 'AI không trả lời';
        HopDen.loi('AI $loai: $l');
        return (kq: '', loi: l);
      }
      try {
        await (await SharedPreferences.getInstance()).setString(_khoa(loai, id), kq);
      } catch (_) {}
      return (kq: kq, loi: '');
    } catch (e) {
      return (kq: '', loi: '$e');
    }
  }

  /// B9: đọc chương AI trả ("giây|tên"), bỏ dòng sai, sắp theo giờ, không trùng giờ.
  static List<ChuongK> docChuong(String s, int tongMs) {
    final ds = <int, String>{};
    for (final d in s.split('\n')) {
      final m = RegExp(r'^\s*\[?(\d{1,6})\]?\s*[|:\-–]\s*(.+)$').firstMatch(d);
      if (m == null) continue;
      final ms = int.parse(m.group(1)!) * 1000;
      if (tongMs > 0 && ms > tongMs) continue;
      ds.putIfAbsent(ms, () => m.group(2)!.trim());
    }
    final kq = ds.entries.map((e) => (ms: e.key, ten: e.value)).toList()..sort((a, b) => a.ms.compareTo(b.ms));
    return kq;
  }
}

// ---------- D: tải về ----------
class MucTai {
  final String ma, id, loai, ten, uri, moTa, loi;
  final int pt, byte, luc;
  final bool xong;
  const MucTai({required this.ma, required this.id, required this.loai, this.ten = '', this.uri = '', this.moTa = '', this.loi = '', this.pt = 0, this.byte = 0, this.luc = 0, this.xong = false});
  factory MucTai.tuMap(Map m) => MucTai(
      ma: (m['ma'] as String?) ?? '',
      id: (m['id'] as String?) ?? '',
      loai: (m['loai'] as String?) ?? 'video',
      ten: (m['ten'] as String?) ?? '',
      uri: (m['uri'] as String?) ?? '',
      moTa: (m['moTa'] as String?) ?? '',
      loi: (m['loi'] as String?) ?? '',
      pt: ((m['pt'] as num?) ?? 0).toInt(),
      byte: ((m['byte'] as num?) ?? 0).toInt(),
      luc: ((m['luc'] as num?) ?? 0).toInt(),
      xong: m['xong'] == true);
  Map<String, Object> map() => {'ma': ma, 'id': id, 'loai': loai, 'ten': ten, 'uri': uri, 'moTa': moTa, 'byte': byte, 'luc': luc, 'xong': xong};
  bool get amThanh => loai == 'amthanh';
}

class TaiVeK extends ChangeNotifier {
  static final ban = TaiVeK._();
  TaiVeK._();
  static const _khoa = 'daTaiK';

  List<MucTai> daTai = [];
  List<MucTai> dangTai = [];
  Timer? _hoi;
  bool _daNap = false;

  Future<void> nap() async {
    if (_daNap) return;
    _daNap = true;
    try {
      final s = (await SharedPreferences.getInstance()).getString(_khoa);
      if (s != null) daTai = (jsonDecode(s) as List).map((m) => MucTai.tuMap(m as Map)).toList();
    } catch (e) {
      HopDen.loi('Danh sách đã tải hỏng: $e');
    }
    notifyListeners();
  }

  Future<void> _ghi() async {
    try {
      await (await SharedPreferences.getInstance()).setString(_khoa, jsonEncode(daTai.map((m) => m.map()).toList()));
    } catch (_) {}
  }

  MucTai? coSan(String id, String loai) => daTai.where((m) => m.id == id && m.loai == loai).firstOrNull;

  /// Trả lời cho giao diện: 'ok' | 'daCo' | 'dangTai' | lỗi.
  Future<String> batDau(VideoYt v, String loai) async {
    await nap();
    if (coSan(v.id, loai) != null) return 'daCo';
    try {
      final r = await DongCo.kenh.invokeMethod<Map>('taiBatDau', {'id': v.id, 'loai': loai, 'ten': v.ten});
      final loi = (r?['loi'] as String?) ?? '';
      if (loi.isNotEmpty) return loi;
      _batHoi();
      return r?['dangTai'] == true ? 'dangTai' : 'ok';
    } catch (e) {
      return '$e';
    }
  }

  Future<void> huy(String ma) async {
    try {
      await DongCo.kenh.invokeMethod('taiHuy', {'ma': ma});
    } catch (_) {}
  }

  Future<void> xoa(MucTai m) async {
    try {
      await DongCo.kenh.invokeMethod('taiXoa', {'uri': m.uri});
    } catch (_) {}
    daTai.removeWhere((x) => x.ma == m.ma);
    HopDen.thaoTac('Xoá file đã tải ${m.id}');
    await _ghi();
    notifyListeners();
  }

  void _batHoi() {
    _hoi ??= Timer.periodic(const Duration(milliseconds: 700), (_) => hoi());
  }

  @visibleForTesting
  Future<void> hoi() async {
    List ds;
    try {
      ds = (await DongCo.kenh.invokeMethod<List>('taiTienDo')) ?? const [];
    } catch (_) {
      return;
    }
    final moi = ds.map((m) => MucTai.tuMap(m as Map)).toList();
    var doi = false;
    for (final m in moi.where((m) => m.xong)) {
      if (daTai.any((x) => x.ma == m.ma)) continue;
      daTai.insert(0, MucTai(ma: m.ma, id: m.id, loai: m.loai, ten: m.ten, uri: m.uri, moTa: m.moTa, byte: m.byte, luc: DateTime.now().millisecondsSinceEpoch, xong: true));
      doi = true;
    }
    dangTai = moi.where((m) => !m.xong && m.loi.isEmpty).toList();
    final loi = moi.where((m) => m.loi.isNotEmpty && m.loi != 'đã huỷ').toList();
    for (final m in loi) {
      if (_daBaoLoi.add(m.ma)) suKien.add('Tải lỗi: ${m.loi}');
    }
    if (doi) {
      await _ghi();
      final m = daTai.first;
      suKien.add('Đã tải xong${m.ten.isEmpty ? '' : ': ${m.ten}'} · xem ở Của tôi → Đã tải');
    }
    if (dangTai.isEmpty) {
      _hoi?.cancel();
      _hoi = null;
    }
    notifyListeners();
  }

  final Set<String> _daBaoLoi = {};
  final suKien = StreamController<String>.broadcast();
}

// ---------- B11: sổ từ ----------
typedef TuK = ({String tu, String nghia, String cau});

class SoTuK {
  static const _khoa = 'soTuK';
  static Future<List<TuK>> doc() async {
    try {
      final s = (await SharedPreferences.getInstance()).getString(_khoa);
      if (s == null) return [];
      return (jsonDecode(s) as List).map((m) => (tu: '${(m as Map)['tu']}', nghia: '${m['nghia']}', cau: '${m['cau'] ?? ''}')).toList();
    } catch (_) {
      return [];
    }
  }

  /// Thêm (không trùng, không phân biệt hoa thường). Trả false nếu đã có.
  static Future<bool> them(TuK t) async {
    final ds = await doc();
    if (ds.any((x) => x.tu.toLowerCase() == t.tu.toLowerCase())) return false;
    ds.insert(0, t);
    await _ghi(ds);
    HopDen.thaoTac('Lưu từ "${t.tu}" vào sổ từ');
    return true;
  }

  static Future<void> xoa(String tu) async {
    final ds = await doc()..removeWhere((x) => x.tu.toLowerCase() == tu.toLowerCase());
    await _ghi(ds);
  }

  static Future<void> _ghi(List<TuK> ds) async {
    try {
      await (await SharedPreferences.getInstance()).setString(_khoa, jsonEncode(ds.map((t) => {'tu': t.tu, 'nghia': t.nghia, 'cau': t.cau}).toList()));
    } catch (_) {}
  }
}

/// Tách câu tiếng Anh thành từ (chữ cái + dấu nháy) và phần còn lại — để chạm từng từ.
List<({String chu, bool laTu})> tachTu(String s) {
  final kq = <({String chu, bool laTu})>[];
  var i = 0;
  for (final m in RegExp(r"[A-Za-z][A-Za-z']*").allMatches(s)) {
    if (m.start > i) kq.add((chu: s.substring(i, m.start), laTu: false));
    kq.add((chu: m.group(0)!, laTu: true));
    i = m.end;
  }
  if (i < s.length) kq.add((chu: s.substring(i), laTu: false));
  return kq;
}


// ====================== BỘ NHỚ TẠM DANH SÁCH (1.7.3.6) ======================
//  BN1 mở trang → hiện ngay danh sách lần trước (không phải chờ mạng), rồi làm mới ở nền
//  BN2 mạng lỗi / quá giờ → giữ danh sách cũ, chỉ báo nhỏ "chưa làm mới được"
//  BN3 lưu tối đa 60 video mỗi danh sách
class NhoTamK {
  static String _k(String ten) => 'nhoTam_$ten';

  static Future<({List<VideoYt> ds, int luc})?> doc(String ten) async {
    try {
      final p = await SharedPreferences.getInstance();
      final s = p.getString(_k(ten));
      if (s == null) return null;
      final m = jsonDecode(s) as Map;
      return (ds: [for (final x in (m['ds'] as List)) VideoYt.tuMap(x as Map)], luc: ((m['luc'] as num?) ?? 0).toInt());
    } catch (_) {
      return null;
    }
  }

  static Future<void> ghi(String ten, List<VideoYt> ds) async {
    if (ds.isEmpty) return;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_k(ten), jsonEncode({'luc': DateTime.now().millisecondsSinceEpoch, 'ds': [for (final v in ds.take(60)) {...v.map(), 'ngan': v.ngan, 'kenhUrl': v.kenhUrl}]}));
    } catch (_) {}
  }
}
