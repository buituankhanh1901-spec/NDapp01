// YOUTUBE TRONG APP (1.6.5): tìm kiếm, gợi ý, thịnh hành (NewPipe Extractor ở lõi), lịch sử xem, giữ lại, tự dọn mỗi tuần.
//
// LỖI DỰ KIẾN (bài kiểm tra: test/youtube_test.dart):
//  Y1 mạng lỗi / YouTube chặn → trả lỗi bằng lời, danh sách giữ nguyên, không văng
//  D1 tự dọn chỉ chạy lần mở app ĐẦU TIÊN kể từ 0 giờ thứ Hai; mở lại trong tuần không dọn nữa
//  D2 chỉ xoá bản dịch làm TRƯỚC 0 giờ thứ Hai tuần này; bản tuần này giữ nguyên
//  D3 không xoá video đã bấm Giữ lại, video đang dịch, video đang xem
//  D4 KHÔNG xoá lịch sử xem (chỉ xoá bản dịch)
//  D5 đổi giờ máy lùi về quá khứ → không dọn nhầm (lần dọn cuối ở "tương lai" thì coi như đã dọn)
//  H1 lịch sử: xem lại video cũ → đưa lên đầu, không trùng; tối đa 200 video; nhớ chỗ đang xem
//  H2 dữ liệu lịch sử hỏng → bắt đầu lại rỗng, không văng
import 'dart:convert';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:shared_preferences/shared_preferences.dart';
import 'dong_co.dart';
import 'hop_den.dart';

class VideoYt {
  final String id, ten, kenh, luc, anh;
  final int xem, giay;
  final bool ngan; // 1.6.6.1: Shorts
  final String kenhUrl; // 1.7.3.1: để Clip lấy thẻ Shorts của kênh (không lưu lại)
  final bool live; // 1.7.7: đang phát trực tiếp (không lưu lại)
  const VideoYt({required this.id, this.ten = '', this.kenh = '', this.luc = '', this.anh = '', this.xem = 0, this.giay = 0, this.ngan = false, this.kenhUrl = '', this.live = false});

  VideoYt doi({String? ten, String? anh, bool? live}) => VideoYt(id: id, ten: ten ?? this.ten, kenh: kenh, luc: luc, anh: anh ?? this.anh, xem: xem, giay: giay, ngan: ngan, kenhUrl: kenhUrl, live: live ?? this.live);

  factory VideoYt.tuMap(Map m) => VideoYt(
        id: (m['id'] as String?) ?? '',
        ten: (m['ten'] as String?) ?? '',
        kenh: (m['kenh'] as String?) ?? '',
        luc: (m['luc'] as String?) ?? '',
        anh: (m['anh'] as String?) ?? '',
        xem: ((m['xem'] as num?) ?? 0).toInt(),
        giay: ((m['giay'] as num?) ?? 0).toInt(),
        ngan: m['ngan'] == true,
        kenhUrl: (m['kenhUrl'] as String?) ?? '',
        live: m['live'] == true || m['truc'] == true,
      );

  Map<String, Object> map() => {'id': id, 'ten': ten, 'kenh': kenh, 'luc': luc, 'anh': anh, 'xem': xem, 'giay': giay};

  /// Ảnh nhỏ: có sẵn thì dùng, không thì ảnh chuẩn của YouTube theo mã video.
  String get anhNho => anh.isNotEmpty ? anh : 'https://i.ytimg.com/vi/$id/mqdefault.jpg';
}

/// "1,2 Tr lượt xem", "860 N lượt xem", "95 lượt xem".
String luotXem(int n) {
  if (n <= 0) return '';
  String so(double x) => (x >= 10 ? x.round().toString() : x.toStringAsFixed(1)).replaceAll('.0', '').replaceAll('.', ',');
  if (n >= 1000000000) return '${so(n / 1000000000)} T lượt xem';
  if (n >= 1000000) return '${so(n / 1000000)} Tr lượt xem';
  if (n >= 1000) return '${so(n / 1000)} N lượt xem';
  return '$n lượt xem';
}

/// mm:ss hoặc h:mm:ss từ số giây.
String doDai(int giay) {
  if (giay <= 0) return '';
  final h = giay ~/ 3600, m = giay ~/ 60 % 60, g = giay % 60;
  String hai(int x) => x.toString().padLeft(2, '0');
  return h > 0 ? '$h:${hai(m)}:${hai(g)}' : '$m:${hai(g)}';
}

typedef TrangYt = ({List<VideoYt> ds, String? tiep, String loi});

/// Gọi lõi. Tách thành hàm để bài kiểm tra thay được.
class NguonYt {
  static Future<TrangYt> _trang(String ham, Map<String, Object?> ts) async {
    try {
      final r = await DongCo.kenh.invokeMethod<Map>(ham, ts);
      final l = (r?['loi'] as String?) ?? (r == null ? 'không trả lời' : '');
      if (l.isNotEmpty) {
        HopDen.loi('YouTube $ham: $l');
        return (ds: const <VideoYt>[], tiep: null, loi: l); // Y1
      }
      final ds = ((r!['muc'] as List?) ?? const []).map((m) => VideoYt.tuMap(m as Map)).toList();
      return (ds: ds, tiep: r['tiep'] as String?, loi: '');
    } catch (e) {
      HopDen.loi('YouTube $ham: $e');
      return (ds: const <VideoYt>[], tiep: null, loi: '$e');
    }
  }

  static Future<TrangYt> tim(String q, {String? trang}) => _trang('ytTim', {'q': q, 'trang': trang});

  /// 1.7.3.8 (1–5): tìm có bộ lọc YouTube; kết quả gồm video, kênh, danh sách phát.
  // Bàn tròn 06/12: BT2 bộ lọc bị YouTube từ chối → tự tìm lại không lọc (vuaBoLoc = true để giao diện báo)
  //  BT3 nhớ tạm trang đầu: 20 từ khoá gần nhất, 10 phút — quay lại không tải lại
  static bool vuaBoLoc = false;
  static final _nhoTim = <String, (DateTime, KetQuaTimK)>{};
  static Future<KetQuaTimK> timLoc(String q, LocTimK loc, {String? trang}) async {
    vuaBoLoc = false;
    final khoa = '$q|${jsonEncode(loc.map())}';
    if (trang == null) {
      final c = _nhoTim[khoa];
      if (c != null && DateTime.now().difference(c.$1) < const Duration(minutes: 10)) {
        HopDen.ghi('YT', 'Tìm "$q": dùng kết quả nhớ tạm');
        return c.$2;
      }
    }
    var r = await _timLocMot(q, loc, trang);
    if (trang == null && r.loi.isNotEmpty && r.loi != 'chanTuoi' && !loc.trong) { // 1.9.7: bị đòi xác nhận tuổi không phải lỗi bộ lọc
      HopDen.ghi('YT', 'Bộ lọc bị lỗi (${r.loi}) → tìm lại không lọc');
      r = await _timLocMot(q, LocTimK(), null);
      vuaBoLoc = r.loi.isEmpty;
      return r; // không nhớ tạm kết quả thay thế
    }
    if (trang == null && r.loi.isEmpty && r.ds.isNotEmpty) {
      _nhoTim.remove(khoa);
      _nhoTim[khoa] = (DateTime.now(), r);
      while (_nhoTim.length > 20) {
        _nhoTim.remove(_nhoTim.keys.first);
      }
    }
    return r;
  }

  static void xoaNhoTim() => _nhoTim.clear();

  static Future<KetQuaTimK> _timLocMot(String q, LocTimK loc, String? trang) async {
    try {
      final r = await DongCo.kenh.invokeMethod<Map>('ytTimLoc', {'q': q, 'loc': loc.map(), 'trang': trang});
      if (r == null) return (ds: const <VideoYt>[], kenh: const <KenhTimK>[], dsPhat: const <DsPhatYt>[], tiep: null, loi: 'không có kết quả');
      final loi = (r['loi'] as String?) ?? '';
      return (
        ds: [for (final m in (r['muc'] as List?) ?? const []) VideoYt.tuMap(m as Map)],
        kenh: [for (final m in (r['kenh'] as List?) ?? const []) KenhTimK.tuMap(m as Map)],
        dsPhat: [for (final m in (r['ds'] as List?) ?? const []) DsPhatYt.tuMap(m as Map)],
        tiep: r['tiep'] as String?,
        loi: loi,
      );
    } catch (e) {
      HopDen.loi('Tìm có lọc: $e');
      return (ds: const <VideoYt>[], kenh: const <KenhTimK>[], dsPhat: const <DsPhatYt>[], tiep: null, loi: '$e');
    }
  }
  static Future<TrangYt> thinhHanh({String? trang}) => _trang('ytThinhHanh', {'trang': trang});
  static Future<List<String>> goiY(String q) async {
    try {
      final r = await DongCo.kenh.invokeMethod<Map>('ytGoiY', {'q': q});
      return ((r?['ds'] as List?) ?? const []).cast<String>();
    } catch (_) {
      return const [];
    }
  }

  static Future<List<({String ten, String id, int byte, int sua})>> dsBanDich() async {
    try {
      final r = await DongCo.kenh.invokeMethod<List>('dsBanDich');
      return [
        for (final m in r ?? const [])
          (ten: (m as Map)['ten'] as String, id: m['id'] as String, byte: (m['byte'] as num).toInt(), sua: (m['sua'] as num).toInt())
      ];
    } catch (e) {
      HopDen.loi('Danh sách bản dịch: $e');
      return const [];
    }
  }

  static Future<({int so, int byte})> xoaBanDich(List<String> ten) async {
    try {
      final r = await DongCo.kenh.invokeMethod<Map>('xoaBanDich', {'ds': ten});
      return (so: ((r?['so'] as num?) ?? 0).toInt(), byte: ((r?['byte'] as num?) ?? 0).toInt());
    } catch (e) {
      HopDen.loi('Xoá bản dịch: $e');
      return (so: 0, byte: 0);
    }
  }
}

// ---------- lịch sử xem (H1, H2) ----------
class MucDaXem {
  final VideoYt v;
  final int ms; // chỗ đang xem
  final int luc; // lúc xem (mili giây kể từ 1970)
  const MucDaXem(this.v, this.ms, this.luc);
  Map<String, Object> map() => {...v.map(), 'ms': ms, 'lucXem': luc};
  factory MucDaXem.tuMap(Map m) => MucDaXem(VideoYt.tuMap(m), ((m['ms'] as num?) ?? 0).toInt(), ((m['lucXem'] as num?) ?? 0).toInt());

  /// Phần đã xem (0..1); không biết độ dài → 0.
  double get phan => v.giay <= 0 ? 0 : (ms / 1000 / v.giay).clamp(0.0, 1.0);
}

class LichSu {
  static const toiDa = 200;
  /// 1.9.9 L2B-17: tăng mỗi lần ghi lịch sử → hàng Lịch sử ở Của tôi tự cập nhật
  static final doi = ValueNotifier<int>(0);
  static const _khoa = 'lichSuXem';
  static const _khoaTim = 'lichSuTim';
  static const _khoaGiu = 'giuBanDich';

  static Future<List<MucDaXem>> doc() async {
    try {
      final p = await SharedPreferences.getInstance();
      final s = p.getString(_khoa);
      if (s == null || s.isEmpty) return [];
      return (jsonDecode(s) as List).map((m) => MucDaXem.tuMap(m as Map)).where((m) => m.v.id.isNotEmpty).toList();
    } catch (e) {
      HopDen.loi('Lịch sử xem hỏng, bắt đầu lại: $e'); // H2
      return [];
    }
  }

  /// Ghi một lần xem: đưa lên đầu, bỏ bản cũ (H1). Thiếu tên (mở bằng link) thì giữ tên cũ nếu có.
  static Future<void> ghi(VideoYt v, int ms, {DateTime? luc}) async {
    try {
      if ((await SharedPreferences.getInstance()).getBool('dungGhiLichSu') == true) return; // 1.7.3 C7: người dùng tạm dừng ghi
      final ds = await doc();
      final cu = ds.where((m) => m.v.id == v.id).firstOrNull;
      final vv = v.ten.isEmpty && cu != null ? cu.v : v;
      ds.removeWhere((m) => m.v.id == v.id);
      ds.insert(0, MucDaXem(vv, ms, (luc ?? DateTime.now()).millisecondsSinceEpoch));
      final p = await SharedPreferences.getInstance();
      await p.setString(_khoa, jsonEncode(ds.take(toiDa).map((m) => m.map()).toList()));
      doi.value++; // L2B-17
    } catch (e) {
      HopDen.loi('Ghi lịch sử xem: $e');
    }
  }

  /// 1.9.9 L2B-20: Hoàn tác xoá một mục lịch sử → đặt lại đúng chỗ cũ (theo lúc xem).
  static Future<void> khoiPhuc(MucDaXem m) async {
    try {
      final ds = await doc();
      if (ds.any((x) => x.v.id == m.v.id)) return;
      ds
        ..add(m)
        ..sort((a, b) => b.luc.compareTo(a.luc));
      await (await SharedPreferences.getInstance()).setString(_khoa, jsonEncode(ds.take(toiDa).map((x) => x.map()).toList()));
      doi.value++;
    } catch (e) {
      HopDen.loi('Khôi phục lịch sử: $e');
    }
  }

  static Future<List<String>> docTim() async {
    try {
      return (await SharedPreferences.getInstance()).getStringList(_khoaTim) ?? [];
    } catch (_) {
      return [];
    }
  }

  static Future<void> ghiTim(String q) async {
    final s = q.trim();
    if (s.isEmpty) return;
    try {
      final ds = await docTim();
      ds.removeWhere((x) => x.toLowerCase() == s.toLowerCase());
      ds.insert(0, s);
      await (await SharedPreferences.getInstance()).setStringList(_khoaTim, ds.take(20).toList());
    } catch (_) {}
  }

  // 1.7.3.4: xoá lịch sử (khôi phục)
  static Future<void> xoaMuc(String id) async {
    final ds = await doc();
    ds.removeWhere((m) => m.v.id == id);
    try {
      await (await SharedPreferences.getInstance()).setString(_khoa, jsonEncode(ds.map((m) => m.map()).toList()));
    } catch (_) {}
    HopDen.thaoTac('Xoá khỏi lịch sử xem $id');
  }

  static Future<void> xoaHetXem() async {
    try {
      await (await SharedPreferences.getInstance()).remove(_khoa);
    } catch (_) {}
    HopDen.thaoTac('Xoá toàn bộ lịch sử xem');
  }

  static Future<void> xoaTim(String q) async {
    final ds = await docTim();
    ds.removeWhere((x) => x.toLowerCase() == q.trim().toLowerCase());
    try {
      await (await SharedPreferences.getInstance()).setStringList(_khoaTim, ds);
    } catch (_) {}
    HopDen.thaoTac('Xoá một mục lịch sử tìm');
  }

  static Future<void> xoaHetTim() async {
    try {
      await (await SharedPreferences.getInstance()).remove(_khoaTim);
    } catch (_) {}
    HopDen.thaoTac('Xoá toàn bộ lịch sử tìm');
  }

  static Future<Set<String>> docGiu() async {
    try {
      return ((await SharedPreferences.getInstance()).getStringList(_khoaGiu) ?? []).toSet();
    } catch (_) {
      return {};
    }
  }

  static Future<void> datGiu(String id, bool giu) async {
    final ds = await docGiu();
    giu ? ds.add(id) : ds.remove(id);
    try {
      await (await SharedPreferences.getInstance()).setStringList(_khoaGiu, ds.toList());
    } catch (_) {}
    HopDen.thaoTac('${giu ? 'Giữ lại' : 'Bỏ giữ lại'} bản dịch $id');
  }
}

// ---------- tự dọn mỗi tuần (D1–D5) ----------
/// 0 giờ thứ Hai của tuần chứa [t] (giờ máy).
DateTime dauTuan(DateTime t) {
  final ngay = DateTime(t.year, t.month, t.day);
  return ngay.subtract(Duration(days: ngay.weekday - DateTime.monday));
}

/// D1, D5: có cần dọn lần mở app này không.
bool canDon(DateTime bayGio, int? lanDonCuoiMs) {
  if (lanDonCuoiMs == null) return true;
  final cuoi = DateTime.fromMillisecondsSinceEpoch(lanDonCuoiMs);
  if (cuoi.isAfter(bayGio)) return false; // D5
  return cuoi.isBefore(dauTuan(bayGio));
}

/// D2, D3: chọn tệp cần xoá.
List<String> chonXoa(List<({String ten, String id, int byte, int sua})> ds, DateTime bayGio, Set<String> giu, Set<String> dangDung) {
  final moc = dauTuan(bayGio).millisecondsSinceEpoch;
  return [
    for (final f in ds)
      if (f.sua < moc && !giu.contains(f.id) && !dangDung.contains(f.id)) f.ten
  ];
}

class TuDon {
  static const _khoa = 'lanDonCuoi';

  /// Gọi lúc mở app. Trả số video đã xoá (0 = không cần dọn / không có gì).
  static Future<int> chay(Set<String> dangDung, {DateTime? bayGio}) async {
    final now = bayGio ?? DateTime.now();
    try {
      final p = await SharedPreferences.getInstance();
      if (!canDon(now, p.getInt(_khoa))) return 0;
      final ds = await NguonYt.dsBanDich();
      final giu = await LichSu.docGiu();
      final xoa = chonXoa(ds, now, giu, dangDung);
      var so = 0;
      if (xoa.isNotEmpty) {
        final r = await NguonYt.xoaBanDich(xoa);
        so = r.so;
        HopDen.ghi('TT', 'Tự dọn thứ Hai: xoá ${r.so}/${ds.length} bản dịch, ${(r.byte / 1024).round()} KB, giữ lại ${giu.length}');
      } else {
        HopDen.ghi('TT', 'Tự dọn thứ Hai: không có bản dịch cũ (${ds.length} bản, giữ lại ${giu.length})');
      }
      await p.setInt(_khoa, now.millisecondsSinceEpoch); // D4: lịch sử xem không đụng tới
      return so;
    } catch (e) {
      HopDen.loi('Tự dọn: $e');
      return 0;
    }
  }
}

/// Mã video 11 ký tự từ link YouTube (youtu.be, shorts, m.youtube, có &t=…); không phải link → null.
String? maVideo(String chu) {
  final s = chu.trim();
  if (RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(s)) return s;
  return RegExp(r'(?:v=|/shorts/|youtu\.be/|/embed/|/live/|/v/)([A-Za-z0-9_-]{11})').firstMatch(s)?.group(1);
}

// ---------- 1.6.6: kênh theo dõi, Xem sau, danh sách phát (lưu trong máy, không cần tài khoản) ----------
//  K1 dữ liệu hỏng → rỗng, không văng; K2 thêm trùng → không nhân đôi; K3 danh sách phát trùng tên → không tạo thêm
/// 1.6.6.2: một danh sách phát của kênh.
class DsPhatYt {
  final String url, ten, kenh, anh;
  final int so;
  const DsPhatYt({required this.url, this.ten = '', this.kenh = '', this.anh = '', this.so = 0});
  factory DsPhatYt.tuMap(Map m) => DsPhatYt(
      url: (m['url'] as String?) ?? '', ten: (m['ten'] as String?) ?? '', kenh: (m['kenh'] as String?) ?? '', anh: (m['anh'] as String?) ?? '', so: ((m['so'] as num?) ?? 0).toInt());
}

class KenhYt {
  final String url, ten, anh;
  const KenhYt({required this.url, this.ten = '', this.anh = ''});
  Map<String, String> map() => {'url': url, 'ten': ten, 'anh': anh};
  factory KenhYt.tuMap(Map m) => KenhYt(url: (m['url'] as String?) ?? '', ten: (m['ten'] as String?) ?? '', anh: (m['anh'] as String?) ?? '');
}

class KhoRieng {
  static const _kenh = 'kenhTheoDoi', _xemSau = 'xemSau', _ds = 'danhSachPhat';

  static Future<SharedPreferences> get _p => SharedPreferences.getInstance();

  static Future<List<KenhYt>> kenh() async {
    try {
      return ((jsonDecode((await _p).getString(_kenh) ?? '[]') as List).map((m) => KenhYt.tuMap(m as Map)).where((k) => k.url.isNotEmpty)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<bool> dangTheoDoi(String url) async => (await kenh()).any((k) => k.url == url);

  /// [viTri]: 1.6.12 Hoàn tác bỏ theo dõi → đưa kênh về đúng chỗ cũ.
  static Future<void> theoDoi(KenhYt k, bool co, {int viTri = 0}) async {
    final ds = (await kenh())..removeWhere((x) => x.url == k.url);
    if (co) ds.insert(viTri.clamp(0, ds.length), k);
    await (await _p).setString(_kenh, jsonEncode(ds.map((x) => x.map()).toList()));
    HopDen.thaoTac('${co ? 'Theo dõi' : 'Bỏ theo dõi'} kênh ${k.ten}');
    doiKenh.value++;
  }

  /// 1.9.9 L2B-10/16: tăng mỗi lần theo dõi / bỏ theo dõi ở BẤT KỲ đâu (trang video, trang kênh, quản lý) → thẻ Kênh cập nhật ngay
  static final doiKenh = ValueNotifier<int>(0);

  // ---------- 1.7.3.8 mục 14: nhập kênh từ Google Takeout (subscriptions.csv) ----------
  //  TK1 đọc cột Channel Id / Channel Url / Channel Title (tiêu đề tiếng Việt hay tiếng Anh đều được, cột theo thứ tự cũng được)
  //  TK2 tên kênh có dấu phẩy trong ngoặc kép vẫn đúng   TK3 kênh đã theo dõi thì bỏ qua, không trùng
  static List<KenhYt> docTakeout(String chu) {
    final dong = chu.replaceAll('\r', '').split('\n').where((d) => d.trim().isNotEmpty).toList();
    List<String> tach(String d) {
      final o = <String>[];
      final b = StringBuffer();
      var trong = false;
      for (var i = 0; i < d.length; i++) {
        final c = d[i];
        if (c == '"') {
          if (trong && i + 1 < d.length && d[i + 1] == '"') {
            b.write('"');
            i++;
          } else {
            trong = !trong;
          }
        } else if (c == ',' && !trong) {
          o.add(b.toString().trim());
          b.clear();
        } else {
          b.write(c);
        }
      }
      o.add(b.toString().trim());
      return o;
    }

    final kq = <KenhYt>[];
    final da = <String>{};
    for (final d in dong) {
      final cot = tach(d.replaceFirst('\uFEFF', ''));
      final ma = cot.firstWhere((c) => RegExp(r'^UC[\w-]{20,}$').hasMatch(c), orElse: () {
        final u = cot.firstWhere((c) => c.contains('/channel/UC'), orElse: () => '');
        return RegExp(r'/channel/(UC[\w-]+)').firstMatch(u)?.group(1) ?? '';
      });
      if (ma.isEmpty || !da.add(ma)) continue; // dòng tiêu đề hoặc trùng
      final ten = cot.lastWhere((c) => c.isNotEmpty && c != ma && !c.contains('youtube.com'), orElse: () => '');
      kq.add(KenhYt(url: 'https://www.youtube.com/channel/$ma', ten: ten));
    }
    return kq;
  }

  /// TK3: thêm các kênh chưa có vào cuối danh sách theo dõi. Trả số kênh thêm mới.
  static Future<int> nhapKenh(List<KenhYt> moi) async {
    final ds = await kenh();
    String ma(String u) => RegExp(r'/channel/(UC[\w-]+)').firstMatch(u)?.group(1) ?? u;
    final co = {for (final k in ds) ma(k.url)};
    var them = 0;
    for (final k in moi) {
      if (co.add(ma(k.url))) {
        ds.add(k);
        them++;
      }
    }
    await (await _p).setString(_kenh, jsonEncode(ds.map((x) => x.map()).toList()));
    HopDen.thaoTac('Nhập Takeout: thêm $them / ${moi.length} kênh');
    return them;
  }

  // ---------- 1.6.12: video mới của kênh theo dõi ----------
  //  M1 lần đầu thấy một kênh → ghi nhớ video hiện có, không báo "mới" (vừa theo dõi không bị "4 mới")
  //  M2 mới = video trong danh sách mới nhất mà lần trước chưa thấy và chưa xem; mở trang kênh → hết mới
  //  M3 dữ liệu hỏng → coi như chưa thấy gì, không văng
  //  M4 mở kênh và tải Đề xuất cùng lúc → không mất bản ghi của nhau
  static const _thay = 'kenhDaThay';

  static Future<Map<String, List<String>>> daThay() async {
    try {
      final m = jsonDecode((await _p).getString(_thay) ?? '{}') as Map;
      return {for (final e in m.entries) e.key as String: (e.value as List).map((x) => '$x').toList()};
    } catch (_) {
      return {};
    }
  }

  static Future<void> _ghiThay(Map<String, List<String>> m) async => (await _p).setString(_thay, jsonEncode(m));

  /// M4: đọc–sửa–ghi lần lượt từng việc, hai việc chạy cùng lúc không ghi đè mất của nhau.
  static Future<void>? _hangThay; // việc đang chạy gần nhất; null = không có việc nào

  /// Chỉ cho test: bỏ hàng chờ cũ (mỗi test chạy đồng hồ giả riêng).
  static void datLaiHangThay() => _hangThay = null;

  static Future<void> _suaThay(bool Function(Map<String, List<String>>) sua) {
    final truoc = _hangThay;
    final f = () async {
      if (truoc != null) {
        try {
          await truoc;
        } catch (_) {}
      }
      final m = await daThay();
      if (sua(m)) await _ghiThay(m);
    }();
    _hangThay = f;
    f.whenComplete(() {
      if (identical(_hangThay, f)) _hangThay = null;
    }).ignore();
    return f;
  }

  /// Đánh dấu đã thấy các video [ids] của kênh [url] (mở trang kênh).
  static Future<void> ghiThay(String url, List<String> ids) async {
    if (ids.isEmpty) return;
    await _suaThay((m) {
      m[url] = {...ids, ...?m[url]}.take(60).toList();
      return true;
    });
  }

  /// M1: kênh chưa có bản ghi thì ghi luôn video mới nhất hiện tại.
  static Future<void> khoiThay(Map<String, List<String>> moiNhat) => _suaThay((m) {
        var doi = false;
        for (final e in moiNhat.entries) {
          if (e.value.isNotEmpty && !m.containsKey(e.key)) {
            m[e.key] = e.value;
            doi = true;
          }
        }
        return doi;
      });

  /// M2: số video mới. [daThay] null = chưa từng thấy kênh → 0.
  static int demMoi(List<String> moiNhat, List<String>? daThay, Set<String> daXem) =>
      daThay == null ? 0 : moiNhat.where((id) => !daThay.contains(id) && !daXem.contains(id)).length;

  static Future<List<VideoYt>> xemSau() async {
    try {
      return (jsonDecode((await _p).getString(_xemSau) ?? '[]') as List).map((m) => VideoYt.tuMap(m as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  /// Bật/tắt Xem sau. Trả true nếu sau khi bấm video nằm trong Xem sau.
  static Future<bool> doiXemSau(VideoYt v) async {
    final ds = await xemSau();
    final co = ds.any((x) => x.id == v.id);
    ds.removeWhere((x) => x.id == v.id);
    if (!co) ds.insert(0, v);
    await (await _p).setString(_xemSau, jsonEncode(ds.map((x) => x.map()).toList()));
    HopDen.thaoTac('${co ? 'Bỏ khỏi' : 'Thêm vào'} Xem sau: ${v.id}');
    return !co;
  }

  static Future<Map<String, List<VideoYt>>> danhSach() async {
    try {
      final m = jsonDecode((await _p).getString(_ds) ?? '{}') as Map;
      return {for (final e in m.entries) e.key as String: (e.value as List).map((x) => VideoYt.tuMap(x as Map)).toList()};
    } catch (_) {
      return {};
    }
  }

  static Future<void> _ghiDs(Map<String, List<VideoYt>> m) async =>
      (await _p).setString(_ds, jsonEncode({for (final e in m.entries) e.key: e.value.map((v) => v.map()).toList()}));

  /// Thêm video vào danh sách (tạo mới nếu chưa có). Trả false nếu đã có sẵn trong danh sách đó.
  static Future<bool> themVaoDs(String ten, VideoYt v) async {
    var t = ten.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (t.isEmpty) return false;
    final m = await danhSach();
    // 1.9.9 L2B-27: "Nhạc" và " nhạc " là cùng một danh sách → dùng danh sách đã có (giữ tên cũ)
    t = m.keys.firstWhere((k) => k.trim().toLowerCase() == t.toLowerCase(), orElse: () => t);
    final ds = m.putIfAbsent(t, () => []);
    if (ds.any((x) => x.id == v.id)) return false;
    ds.add(v);
    await _ghiDs(m);
    HopDen.thaoTac('Thêm ${v.id} vào danh sách "$t"');
    return true;
  }

  static Future<void> boKhoiDs(String ten, String id) async {
    final m = await danhSach();
    m[ten]?.removeWhere((x) => x.id == id);
    await _ghiDs(m);
  }

  static Future<void> xoaDs(String ten) async {
    final m = await danhSach()..remove(ten);
    await _ghiDs(m);
    HopDen.thaoTac('Xoá danh sách "$ten"');
  }
}

/// Thông tin video đầy đủ (kênh, video liên quan) — lõi dùng lại kết quả vừa lấy khi mở trình phát.
class ThongTinVideo {
  final VideoYt v;
  final String kenhUrl, kenhAnh;
  final int kenhSub;
  final List<VideoYt> lienQuan;
  const ThongTinVideo(this.v, this.kenhUrl, this.kenhAnh, this.kenhSub, this.lienQuan);
}

/// "22,2 Tr", "860 N", "95".
String soGon(int n) => n <= 0 ? '' : luotXem(n).replaceAll(' lượt xem', '');

class NguonThem {
  static Future<ThongTinVideo?> thongTin(String id) async {
    try {
      final r = await DongCo.kenh.invokeMethod<Map>('ytThongTin', {'id': id});
      if (r == null || (r['loi'] as String?)?.isNotEmpty == true) {
        HopDen.loi('Thông tin video $id: ${r?['loi']}');
        return null;
      }
      return ThongTinVideo(VideoYt.tuMap(r), (r['kenhUrl'] as String?) ?? '', (r['kenhAnh'] as String?) ?? '', ((r['kenhSub'] as num?) ?? 0).toInt(),
          ((r['lienQuan'] as List?) ?? const []).map((m) => VideoYt.tuMap(m as Map)).toList());
    } catch (e) {
      HopDen.loi('Thông tin video $id: $e');
      return null;
    }
  }

  static Future<Map?> kenh(String url, {String? trang}) async {
    try {
      final r = await DongCo.kenh.invokeMethod<Map>('ytKenh', {'url': url, 'trang': trang});
      if (r == null || (r['loi'] as String?)?.isNotEmpty == true) {
        HopDen.loi('Kênh $url: ${r?['loi']}');
        return null;
      }
      return r;
    } catch (e) {
      HopDen.loi('Kênh: $e');
      return null;
    }
  }

  /// 1.6.6.2: mở video trên app YouTube (không có app thì mở trình duyệt), đúng giây đang xem.
  static Future<void> moYoutube(String id, {int giay = 0}) async {
    HopDen.thaoTac('Mở trên YouTube: $id ở ${giay}s');
    try {
      await DongCo.kenh.invokeMethod('moYoutube', {'id': id, 'giay': giay});
    } catch (e) {
      HopDen.loi('Mở YouTube: $e');
    }
  }

  /// Mở một trang YouTube bất kỳ (kênh, bài đăng của kênh) trên app YouTube.
  static Future<void> moTrangYoutube(String url) async {
    HopDen.thaoTac('Mở trên YouTube: $url');
    try {
      await DongCo.kenh.invokeMethod('moYoutube', {'url': url});
    } catch (e) {
      HopDen.loi('Mở YouTube: $e');
    }
  }

  /// 1.6.6.2: một thẻ của kênh (Video, Shorts, Trực tiếp, Danh sách phát) — ma lấy từ kenh()['the'].
  static Future<Map?> theKenh(String ma, {String? trang}) => _goiMap('ytTheKenh', {'ma': ma, 'trang': trang}, 'Thẻ kênh');

  /// 1.6.6.2: video trong một danh sách phát.
  static Future<Map?> danhSachPhat(String url, {String? trang}) => _goiMap('ytDanhSach', {'url': url, 'trang': trang}, 'Danh sách phát');

  static Future<Map?> _goiMap(String lenh, Map thamSo, String ten) async {
    try {
      final r = await DongCo.kenh.invokeMethod<Map>(lenh, thamSo);
      if (r == null || (r['loi'] as String?)?.isNotEmpty == true) {
        HopDen.loi('$ten: ${r?['loi']}');
        return null;
      }
      return r;
    } catch (e) {
      HopDen.loi('$ten: $e');
      return null;
    }
  }

  /// 1.8.0: link xem từ đúng giây [giay] (0 = từ đầu).
  static String link(VideoYt v, {int giay = 0}) => 'https://youtu.be/${v.id}${giay > 0 ? '?t=$giay' : ''}';

  static Future<void> chiaSe(VideoYt v, {int giay = 0}) async {
    HopDen.thaoTac('Chia sẻ ${v.id}${giay > 0 ? ' từ ${giay}s' : ''}');
    try {
      await DongCo.kenh.invokeMethod('chiaSe', {'chu': '${v.ten.isEmpty ? '' : '${v.ten}\n'}${link(v, giay: giay)}'});
    } catch (e) {
      HopDen.loi('Chia sẻ: $e');
    }
  }

  /// Đề xuất: video mới của kênh theo dõi + video liên quan tới video vừa xem, xen kẽ, bỏ trùng và bỏ video đã xem gần hết.
  /// 1.6.12: mã các video mới nhất của từng kênh theo dõi, lấy được trong lần làm Đề xuất gần nhất (url kênh → mã video).
  static final Map<String, List<String>> moiNhatKenh = {};

  static Future<List<VideoYt>> deXuat() async {
    final kenh = (await KhoRieng.kenh()).take(8).toList();
    final ls = (await LichSu.doc());
    final daXong = {for (final m in ls) if (m.phan > 0.9) m.v.id};
    final gan = ls.take(3).toList();
    final kq = await Future.wait([
      for (final k in kenh) kenhMoi(k.url),
      for (final m in gan) thongTin(m.v.id).then((t) => t?.lienQuan.take(8).toList() ?? <VideoYt>[]),
    ]);
    for (var i = 0; i < kenh.length; i++) {
      if (kq[i].isNotEmpty) moiNhatKenh[kenh[i].url] = [for (final v in kq[i]) v.id];
    }
    final daCo = <String>{...daXong};
    final ra = <VideoYt>[];
    for (var vong = 0; vong < 8; vong++) {
      for (final ds in kq) {
        if (vong < ds.length && daCo.add(ds[vong].id)) ra.add(ds[vong]);
      }
    }
    HopDen.ghi('TT', 'Đề xuất: ${ra.length} video từ ${kenh.length} kênh theo dõi + ${gan.length} video vừa xem');
    return ra;
  }

  static Future<List<VideoYt>> kenhMoi(String url) async {
    final r = await kenh(url);
    return ((r?['muc'] as List?) ?? const []).take(4).map((m) => VideoYt.tuMap(m as Map)).toList();
  }
}

// ---------- 1.6.6.1: lọc danh sách + tiêu đề không câu view + dịch tiêu đề ----------
//  L1 ẩn Shorts; lọc độ dài (0 tất cả, 1 dưới 4 phút, 2 từ 4–20 phút, 3 trên 20 phút); video chưa rõ độ dài (0) không bị lọc
//  L2 tiêu đề: dịch sang tiếng Việt; lỗi mạng → giữ tiêu đề gốc; nhớ trong lúc mở app (không hỏi lại)
//     1.6.14: BỎ DeArrow (dữ liệu chỉ cho dùng phi thương mại, gửi mã video ra ngoài) — người dùng chọn bỏ, giữ dịch tiêu đề
//  L3 tiêu đề đã là tiếng Việt (có dấu tiếng Việt) → không dịch
class LocVideo {
  static bool anShorts = true, dichTieuDe = true;
  static int doDai = 0;

  static Future<void> nap() async {
    try {
      final p = await SharedPreferences.getInstance();
      anShorts = p.getBool('anShorts') ?? true;
      if (p.containsKey('deArrow')) await p.remove('deArrow'); // dọn cài đặt cũ
      dichTieuDe = p.getBool('dichTieuDe') ?? true;
      doDai = p.getInt('locDoDai') ?? 0;
    } catch (_) {}
  }

  static Future<void> luu() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool('anShorts', anShorts);
      await p.setBool('dichTieuDe', dichTieuDe);
      await p.setInt('locDoDai', doDai);
    } catch (_) {}
    HopDen.thaoTac('Lọc video: ẩn Shorts $anShorts, độ dài $doDai, dịch tiêu đề $dichTieuDe');
  }

  /// L1
  static List<VideoYt> loc(List<VideoYt> ds) => ds.where((v) {
        if (anShorts && v.ngan) return false;
        if (v.giay <= 0 || doDai == 0) return true;
        final p = v.giay / 60;
        return switch (doDai) { 1 => p < 4, 2 => p >= 4 && p <= 20, _ => p > 20 };
      }).toList();

  static final Map<String, VideoYt> _boNho = {}; // id → bản đã làm đẹp
  static final RegExp _coDau = RegExp(r'[àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ]', caseSensitive: false);

  // 1.9.9 L2B-19: tắt "Dịch tiêu đề" → không lấy lại bản đã dịch từ bộ nhớ nữa (trước Tìm kiếm/trang kênh vẫn hiện tiêu đề dịch)
  static VideoYt daLam(VideoYt v) => dichTieuDe ? (_boNho[v.id] ?? v) : v;

  /// L2, L3: trả về danh sách mới (cùng thứ tự). Gọi sau khi đã hiện danh sách gốc.
  static Future<List<VideoYt>> lamDep(List<VideoYt> ds) async {
    if (!dichTieuDe) return ds;
    final can = ds.where((v) => !_boNho.containsKey(v.id)).toList();
    if (can.isEmpty) return ds.map(daLam).toList();
    final moi = {for (final v in can) v.id: v};
    try {
      if (dichTieuDe) {
        final canDich = moi.values.where((v) => v.ten.isNotEmpty && !_coDau.hasMatch(v.ten)).toList();
        if (canDich.isNotEmpty) {
          final r = await DongCo.kenh.invokeMethod<Map>('dichTieuDe', {'ds': canDich.map((v) => v.ten).toList(), 'dich': 'vi'});
          final kq = ((r?['ds'] as List?) ?? const []).cast<String>();
          for (var i = 0; i < canDich.length && i < kq.length; i++) {
            if (kq[i].trim().isNotEmpty) moi[canDich[i].id] = moi[canDich[i].id]!.doi(ten: kq[i].trim());
          }
        }
      }
    } catch (e) {
      HopDen.loi('Làm đẹp tiêu đề: $e');
    }
    _boNho.addAll(moi);
    return ds.map(daLam).toList();
  }
}

// ---------- 1.6.6.1: sổ tay câu hay ----------
class CauLuu {
  final String id, ten, en, vi;
  final int ms, luc;
  const CauLuu({required this.id, this.ten = '', this.en = '', this.vi = '', this.ms = 0, this.luc = 0});
  Map<String, Object> map() => {'id': id, 'ten': ten, 'en': en, 'vi': vi, 'ms': ms, 'luc': luc};
  factory CauLuu.tuMap(Map m) => CauLuu(id: (m['id'] as String?) ?? '', ten: (m['ten'] as String?) ?? '', en: (m['en'] as String?) ?? '', vi: (m['vi'] as String?) ?? '',
      ms: ((m['ms'] as num?) ?? 0).toInt(), luc: ((m['luc'] as num?) ?? 0).toInt());
}

class SoTay {
  static const _khoa = 'soTayCau';
  static Future<List<CauLuu>> doc() async {
    try {
      return (jsonDecode((await SharedPreferences.getInstance()).getString(_khoa) ?? '[]') as List).map((m) => CauLuu.tuMap(m as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  /// Trả false nếu câu đó (cùng video, cùng mốc giờ) đã có.
  static Future<bool> them(CauLuu c) async {
    final ds = await doc();
    if (ds.any((x) => x.id == c.id && x.ms == c.ms)) return false;
    ds.insert(0, c);
    await (await SharedPreferences.getInstance()).setString(_khoa, jsonEncode(ds.map((x) => x.map()).toList()));
    HopDen.thaoTac('Lưu câu vào sổ tay: ${c.id} ${c.ms ~/ 1000}s');
    return true;
  }

  static Future<void> xoa(CauLuu c) async {
    final ds = (await doc())..removeWhere((x) => x.id == c.id && x.ms == c.ms);
    await (await SharedPreferences.getInstance()).setString(_khoa, jsonEncode(ds.map((x) => x.map()).toList()));
  }
}

/// Lượt thích / không thích (Return YouTube Dislike). null = không có.
Future<(int, int)?> thichKhong(String id) async {
  try {
    final r = await DongCo.kenh.invokeMethod<Map>('ytThich', {'id': id});
    if (r == null || r['loi'] != null) return null;
    return (((r['thich'] as num?) ?? 0).toInt(), ((r['khong'] as num?) ?? 0).toInt());
  } catch (_) {
    return null;
  }
}


// ====================== BỘ LỌC TÌM KIẾM (1.7.3.8, mục 1–5) ======================
//  LTK1 mặc định không lọc   LTK2 Loại/Thời lượng/Ngày/Ưu tiên chọn một; Đặc điểm chọn nhiều
//  LTK3 lọc do YouTube làm (gửi kèm lượt tìm), không lọc trong máy
class LocTimK {
  int loai, dai, ngay, uu;
  final Set<String> dac;
  LocTimK({this.loai = 0, this.dai = 0, this.ngay = 0, this.uu = 0, Set<String>? dac}) : dac = dac ?? <String>{};

  static const tenLoai = ['Tất cả', 'Video', 'Kênh', 'Danh sách phát'];
  static const tenDai = ['Bất kỳ', 'Dưới 3 phút', '3–20 phút', 'Trên 20 phút'];
  static const tenNgay = ['Mọi thời điểm', 'Hôm nay', 'Tuần này', 'Tháng này', 'Năm nay'];
  static const tenUu = ['Mức độ liên quan', 'Ngày tải lên', 'Lượt xem', 'Xếp hạng'];
  static const tenDac = [('truc', 'Trực tiếp'), ('4k', '4K'), ('hd', 'HD'), ('phude', 'Phụ đề'), ('cc', 'Creative Commons'), ('360', '360°'), ('vr180', 'VR180'), ('3d', '3D'), ('hdr', 'HDR'), ('vitri', 'Vị trí')];

  bool get trong => loai == 0 && dai == 0 && ngay == 0 && uu == 0 && dac.isEmpty;
  LocTimK chep() => LocTimK(loai: loai, dai: dai, ngay: ngay, uu: uu, dac: {...dac});
  Map<String, Object> map() => {'loai': loai, 'dai': dai, 'ngay': ngay, 'uu': uu, 'dac': dac.toList()};

  /// Các bộ lọc đang bật (để hiện thành dải dưới ô tìm, chạm để bỏ).
  List<(String khoa, String chu)> get dangBat => [
        if (loai > 0) ('loai', tenLoai[loai]),
        if (dai > 0) ('dai', tenDai[dai]),
        if (ngay > 0) ('ngay', tenNgay[ngay]),
        if (uu > 0) ('uu', tenUu[uu]),
        for (final (k, t) in tenDac) if (dac.contains(k)) ('dac_$k', t),
      ];

  void bo(String khoa) {
    switch (khoa) {
      case 'loai':
        loai = 0;
      case 'dai':
        dai = 0;
      case 'ngay':
        ngay = 0;
      case 'uu':
        uu = 0;
      default:
        dac.remove(khoa.replaceFirst('dac_', ''));
    }
  }

  String get moTa => trong ? 'không lọc' : dangBat.map((x) => x.$2).join(', ');
}

class KenhTimK {
  final String url, ten, anh;
  final int sub, so;
  const KenhTimK({required this.url, this.ten = '', this.anh = '', this.sub = 0, this.so = 0});
  factory KenhTimK.tuMap(Map m) => KenhTimK(
      url: (m['url'] as String?) ?? '', ten: (m['ten'] as String?) ?? '', anh: (m['anh'] as String?) ?? '', sub: ((m['sub'] as num?) ?? 0).toInt(), so: ((m['so'] as num?) ?? 0).toInt());
  KenhYt get kenh => KenhYt(url: url, ten: ten, anh: anh);
}

typedef KetQuaTimK = ({List<VideoYt> ds, List<KenhTimK> kenh, List<DsPhatYt> dsPhat, String? tiep, String loi});


// ====================== ẢNH XEM TRƯỚC KHI TUA (1.7.3.8, mục 16) ======================
//  AT1 kéo thanh tua → khung ảnh nhỏ của đúng giây đó (lấy từ tấm ảnh ghép của YouTube)
//  AT2 video không có ảnh ghép / mạng lỗi → chỉ hiện giờ như cũ, không văng
class AnhTuaK {
  final List<String> urls;
  final int rong, cao, x, y, tong, msMoi;
  const AnhTuaK({required this.urls, required this.rong, required this.cao, required this.x, required this.y, required this.tong, required this.msMoi});
  static final _nho = <String, Future<AnhTuaK?>>{};

  static Future<AnhTuaK?> lay(String id) async {
    final a = await _nho.putIfAbsent(id, () => _tai(id));
    if (a == null) _nho.remove(id); // AT2: lỗi mạng không bị nhớ mãi, lần kéo sau thử lại
    return a;
  }

  static Future<AnhTuaK?> _tai(String id) async {
        try {
          final m = await DongCo.kenh.invokeMethod<Map>('ytAnhTua', {'id': id});
          if (m == null || m['co'] != true) return null;
          int so(String k) => (m[k] as num?)?.toInt() ?? 0;
          final a = AnhTuaK(urls: ((m['urls'] as List?) ?? const []).map((e) => '$e').toList(), rong: so('rong'), cao: so('cao'), x: so('x'), y: so('y'), tong: so('tong'), msMoi: so('msMoi'));
          if (a.urls.isEmpty || a.rong <= 0 || a.cao <= 0 || a.x <= 0 || a.y <= 0 || a.msMoi <= 0) return null;
          return a;
        } catch (e) {
          HopDen.loi('Ảnh tua $id: $e');
          return null;
        }
  }

  /// Vị trí khung cho [ms]: (url tấm ảnh, cột, hàng) hoặc null nếu ra ngoài.
  (String, int, int)? khung(int ms) {
    var n = ms ~/ msMoi;
    if (tong > 0) n = n.clamp(0, tong - 1);
    final moiTam = x * y;
    final tam = n ~/ moiTam;
    if (tam >= urls.length) return null;
    final i = n % moiTam;
    return (urls[tam], i % x, i ~/ x);
  }
}

// ====================== KHÔNG QUAN TÂM (1.7.3.8, mục 8) ======================
//  AN1 "Không quan tâm" → ẩn video đó khỏi đề xuất (trang chủ, Clip, Tiếp theo); tìm kiếm vẫn ra
//  AN2 "Không đề xuất kênh này" → ẩn mọi video của kênh khỏi đề xuất
//  AN3 Hoàn tác ngay / bỏ ẩn hết trong Lọc video
class AnK {
  static final Set<String> video = {};
  static final Set<String> kenh = {}; // link kênh, hoặc "ten:<tên>" khi không có link
  static final doi = ValueNotifier<int>(0);
  static bool _daNap = false;

  static String khoaKenh(VideoYt v) => v.kenhUrl.isNotEmpty ? v.kenhUrl : (v.kenh.isNotEmpty ? 'ten:${v.kenh}' : '');

  static Future<void> nap() async {
    if (_daNap) return;
    try {
      final p = await SharedPreferences.getInstance();
      video
        ..clear()
        ..addAll(p.getStringList('anVideo') ?? const []);
      kenh
        ..clear()
        ..addAll(p.getStringList('anKenh') ?? const []);
      _daNap = true;
    } catch (_) {}
  }

  static Future<void> _ghi() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList('anVideo', video.toList());
      await p.setStringList('anKenh', kenh.toList());
    } catch (_) {}
    doi.value++;
  }

  static bool an(VideoYt v) => video.contains(v.id) || (khoaKenh(v).isNotEmpty && (kenh.contains(khoaKenh(v)) || (v.kenh.isNotEmpty && kenh.contains('ten:${v.kenh}'))));
  static List<VideoYt> loc(List<VideoYt> ds) => video.isEmpty && kenh.isEmpty ? ds : ds.where((v) => !an(v)).toList();

  static Future<void> anVideo(VideoYt v, bool co) async {
    co ? video.add(v.id) : video.remove(v.id);
    HopDen.thaoTac('${co ? 'Không quan tâm' : 'Bỏ ẩn'} video ${v.id}');
    await _ghi();
  }

  static Future<void> anKenh(VideoYt v, bool co) async {
    final k = khoaKenh(v);
    if (k.isEmpty) return;
    co ? kenh.add(k) : kenh.remove(k);
    HopDen.thaoTac('${co ? 'Không đề xuất kênh' : 'Bỏ ẩn kênh'} ${v.kenh}');
    await _ghi();
  }

  static Future<void> boHet() async {
    video.clear();
    kenh.clear();
    HopDen.thaoTac('Bỏ ẩn hết video và kênh');
    await _ghi();
  }

  /// Chỉ dùng trong bài kiểm tra.
  static void datLai() {
    video.clear();
    kenh.clear();
    _daNap = false;
  }
}
