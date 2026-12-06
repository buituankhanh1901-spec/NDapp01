// DỊCH CẢ BÀI (1.6.2): giao diện bấm Dịch → lõi Kotlin dịch ở luồng nền (ChayDichBai.kt) → hỏi tiến độ vài lần mỗi giây
// → giữ bản dịch để màn video và màn phát cùng dùng (câu mới dịch xong hiện ngay, kể cả đang xem).
//
// LỖI DỰ KIẾN (bài kiểm tra trong test/dich_bai_test.dart):
// B1 khu AI (1.6.4): mỗi nhà có khoá mở ra các "làn" theo bảng kLanDichBai; nhà chưa có khoá / đã tắt thì bỏ qua;
//    nhà trả phí chỉ dùng khi người dùng bật rõ ràng (không tự tiêu tiền); trùng mô hình thì gộp một làn
// B2 không có khoá nào → vẫn dịch được (lõi dùng Google Dịch), giao diện báo trước là bản dịch kém hơn
// B3 lõi trả số danh sách lệch nhau → lấy theo danh sách ngắn nhất, không văng app
// B4 bấm Dịch hai lần → không chạy hai lần (lõi trả "dangChay")
// B5 rời màn hình khi đang dịch → vẫn dịch tiếp ở nền; quay lại thấy tiến độ đúng
// B6 lõi lỗi / chưa có lõi → báo lỗi bằng lời, nút Dịch bấm lại được
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';
import 'kho_khoa.dart';
import 'cai_dat_phien_dich.dart';
import 'cau_hinh.dart';
import 'dong_co.dart';
import 'hop_den.dart';
import 'trinh_phat.dart';

/// Bản dịch cả bài của một video: câu đã gộp (chu = câu gốc) + câu tiếng Việt song song.
class BanDich {
  final String id;
  final List<Cau> cau;
  final List<String> vi;
  final List<String> boDich;

  /// 1.6.6.3: bản dịch còn dấu ngắt " | " do AI chèn giữa các vế (kiểu B hiện từng vế). [vi] đã bỏ dấu ngắt.
  final List<String> ngat;
  BanDich(this.id, this.cau, List<String> vi, this.boDich)
      : ngat = vi,
        vi = [for (final v in vi) boNgat(v)];

  int get xong => vi.where((v) => v.isNotEmpty).length;
  bool get hoanTat => cau.isNotEmpty && xong == cau.length;

  factory BanDich.tuMap(String id, Map m) {
    List<T> ds<T>(String k) => ((m[k] as List?) ?? const []).cast<T>();
    final bd = ds<num>('bd'), kt = ds<num>('kt'), goc = ds<String>('goc'), dich = ds<String>('dich'), bo = ds<String>('boDich');
    final n = [bd.length, kt.length, goc.length, dich.length].reduce((a, b) => a < b ? a : b); // B3
    return BanDich(
      id,
      [for (var i = 0; i < n; i++) (bd: bd[i].toInt(), kt: kt[i].toInt(), chu: goc[i])],
      [for (var i = 0; i < n; i++) dich[i]],
      [for (var i = 0; i < n; i++) i < bo.length ? bo[i] : ''],
    );
  }
}

/// Bỏ dấu ngắt vế " | " (AI chèn để chia đoạn phụ đề) → câu liền để đọc, chép, lưu.
String boNgat(String s) => s.contains('|') ? s.split('|').map((x) => x.trim()).where((x) => x.isNotEmpty).join(' ') : s;

class TienDoDich {
  final bool dang;
  final String id, giaiDoan, nha, loi;
  final int xong, tong, ms;
  final int xongAi; // 1.6.7.2: số câu AI đã dịch (còn lại là bản Google lớp 1); -1 = không rõ
  final int cho; // đã chờ AI trả lời bao lâu (ms), 0 = không chờ (1.6.3)
  const TienDoDich({this.dang = false, this.id = '', this.giaiDoan = '', this.nha = '', this.loi = '', this.xong = 0, this.tong = 0, this.ms = 0, this.cho = 0, this.xongAi = -1});
  factory TienDoDich.tuMap(Map m) => TienDoDich(
        dang: m['dang'] == true,
        id: (m['id'] as String?) ?? '',
        giaiDoan: (m['giaiDoan'] as String?) ?? '',
        nha: (m['nha'] as String?) ?? '',
        loi: (m['loi'] as String?) ?? '',
        xong: (m['xong'] as num?)?.toInt() ?? 0,
        tong: (m['tong'] as num?)?.toInt() ?? 0,
        ms: (m['ms'] as num?)?.toInt() ?? 0,
        cho: (m['cho'] as num?)?.toInt() ?? 0,
        xongAi: (m['xongAi'] as num?)?.toInt() ?? -1,
      );

  /// " · AI 120" khi còn câu mới có bản Google lớp 1.
  String get duoiAi => xongAi >= 0 && xongAi < xong ? ' · AI $xongAi' : '';

  /// Dòng tiến độ: "Đang dịch 2/170 câu · Gemini", chờ lâu thì "… · đang chờ Gemini 18 giây".
  String get dong {
    final dau = giaiDoan == 'docLuot' ? 'Đang đọc lướt để chốt tên riêng, thuật ngữ' : 'Đang dịch $xong/$tong câu$duoiAi';
    if (cho >= 8000) return '$dau · chưa có câu mới ${cho ~/ 1000} giây${nha.isNotEmpty ? ' · $nha' : ''}';
    return nha.isNotEmpty ? '$dau · $nha' : '$dau…';
  }
}

/// Một làn mặc định của khu AI. model '' = mô hình người dùng chọn cho nhà đó ở Cổng nối AI.
/// hang 1 = mạnh, 2 = phụ (chỉ nhận việc khi làn mạnh đều bận). rpm/tpm/rpd: hạn mức miễn phí đã biết (0 = không rõ, để máy chủ báo).
class LanMacDinh {
  final String nha, model, ten;
  final int hang, rpm, tpm, rpd;
  const LanMacDinh(this.nha, this.model, this.ten, this.hang, {this.rpm = 0, this.tpm = 0, this.rpd = 0});
}

/// B1: bảng làn của khu AI (thêm / bớt làn, sửa hạn mức = sửa bảng này). Thứ tự = thứ tự ưu tiên trong cùng hạng.
/// Hạn mức miễn phí tính riêng từng mô hình (Groq, Gemini, Mistral) nên một khoá mở được nhiều làn.
const List<LanMacDinh> kLanDichBai = [
  LanMacDinh('gemini', '', 'Gemini', 1, rpm: 10),
  LanMacDinh('groq', '', 'Groq', 1, rpm: 30, tpm: 8000, rpd: 1000),
  LanMacDinh('groq', 'qwen/qwen3.8-27b', 'Groq Qwen', 1, rpm: 30, tpm: 8000, rpd: 1000),
  LanMacDinh('mistral', '', 'Mistral', 1, rpm: 50),
  LanMacDinh('gemini', 'gemini-flash-lite-latest', 'Gemini Lite', 2, rpm: 15),
  LanMacDinh('groq', 'openai/gpt-oss-20b', 'Groq 20b', 2, rpm: 30, tpm: 8000, rpd: 1000),
  LanMacDinh('mistral', 'mistral-small-latest', 'Mistral Small', 2, rpm: 50),
  LanMacDinh('openrouter', '', 'OpenRouter', 2, rpm: 20, rpd: 50),
];

/// Nhà này có được dùng cho Dịch cả bài không: nhà miễn phí mặc định BẬT, nhà trả phí mặc định TẮT.
bool dungChoDichBai(SharedPreferences p, NhaCungCapAi n) => p.getBool('dichBai_${n.id}') ?? n.mienPhi;

/// Các làn có khoá, đúng thứ tự dùng. Khoá không bao giờ ghi vào hộp đen.
Future<List<Map<String, Object>>> dsLanDichBai() async {
  final p = await SharedPreferences.getInstance();
  final kk = await KhoKhoa.docHet(p); // 1.6.14 E: giải mã một lần
  final kq = <Map<String, Object>>[];
  final daCo = <String>{};
  void them(NhaCungCapAi n, String model, String ten, int hang, int rpm, int tpm, int rpd) {
    if (!dungChoDichBai(p, n)) return;
    final khoa = (kk['aiKhoa_${n.id}'] ?? '').trim();
    final url = n.id == 'tuychinh' ? (p.getString('aiUrlTuNhap') ?? '').trim() : n.url;
    final chon = (p.getString('aiModel_${n.id}') ?? '').trim();
    final m = model.isEmpty ? (chon.isEmpty ? n.model : chon) : model;
    if (khoa.isEmpty || url.isEmpty || m.isEmpty || !daCo.add('${n.id}|$m')) return;
    kq.add({'ten': ten, 'loai': n.loai, 'url': url, 'khoa': khoa, 'model': m, 'hang': hang, 'rpm': rpm, 'tpm': tpm, 'rpd': rpd});
  }
  NhaCungCapAi? nha(String id) => kNhaCungCapAi.where((n) => n.id == id).firstOrNull;
  for (final l in kLanDichBai) {
    final n = nha(l.nha);
    if (n != null) them(n, l.model, l.ten, l.hang, l.rpm, l.tpm, l.rpd);
  }
  // nhà khác (trả phí / tự nhập) chỉ khi người dùng bật rõ ràng
  for (final n in kNhaCungCapAi) {
    if (kLanDichBai.any((l) => l.nha == n.id)) continue;
    them(n, '', n.ten.split(' – ').first.split(' (').first, 1, 30, 0, 0);
  }
  return kq;
}

class DichBai extends ChangeNotifier {
  DichBai._();
  static final ban = DichBai._();

  /// Bao lâu hỏi tiến độ một lần.
  static Duration nhip = const Duration(milliseconds: 700);

  final Map<String, BanDich> _theoId = {};
  TienDoDich tienDo = const TienDoDich();
  String loi = '';
  Timer? _hen;
  int _xongDaNap = -1;

  BanDich? cua(String id) => _theoId[id];
  bool dangDich(String id) => tienDo.dang && tienDo.id == id;

  /// Nạp bản dịch đã lưu (hoặc đang dịch) của video. Gọi khi mở màn video / màn phát.
  Future<BanDich?> nap(String id, String goc, String dich) async {
    final m = await DongCo.layBanDich(id, goc, dich);
    if (m != null) {
      final b = BanDich.tuMap(id, m);
      if (b.cau.isNotEmpty) {
        _theoId[id] = b;
        notifyListeners();
      }
    }
    // B5: đang dịch ở nền → hỏi tiếp tiến độ
    final t = await DongCo.tienDoDichBai();
    if (t != null) {
      tienDo = t;
      if (t.dang) _batHoi(goc, dich);
      notifyListeners();
    }
    return _theoId[id];
  }

  static final Map<String, String> _daNap = {};
  static Future<String> _skill(String ten) async {
    try {
      // giữ chữ đã nạp (không giữ Future của rootBundle: tránh treo khi gọi lại ở lượt khác)
      return _daNap[ten] ??= await rootBundle.loadString('assets/$ten', cache: false);
    } catch (_) {
      return '';
    }
  }

  /// Trả về 'ok', 'dangChay', 'banViecKhac' hoặc 'loi'.
  Future<String> batDau(PhuDeVideo pd, String dich) async {
    loi = '';
    final nha = await dsLanDichBai();
    final pdc = await CaiDatPhienDich.doc();
    HopDen.thaoTac('Dịch cả bài ${pd.id} ${pd.ma}→$dich, ${pd.doan.length} đoạn, khu AI ${nha.length} làn: ${nha.map((n) => '${n['ten']}/${n['model']}${n['hang'] == 2 ? '(phụ)' : ''}').join(', ')}${nha.isEmpty ? '(không có khoá)' : ''} → Google');
    final r = await DongCo.batDauDichBai(
      id: pd.id,
      goc: pd.ma.isEmpty ? 'en' : pd.ma,
      dich: dich,
      doan: pd.doan,
      nha: nha,
      skill: await _skill('dich_ca_bai.md'),
      skillLuot: await _skill('doc_luot.md'),
      theLoai: pdc.theLoai,
      xungHo: pdc.xungHo,
      tuDien: pdc.tuDien,
    );
    HopDen.ghi('TT', 'Dịch cả bài → $r');
    if (r == 'ok' || r == 'dangChay') {
      tienDo = TienDoDich(dang: true, id: pd.id, giaiDoan: 'docLuot', tong: _theoId[pd.id]?.cau.length ?? 0);
      _xongDaNap = -1;
      _batHoi(pd.ma.isEmpty ? 'en' : pd.ma, dich);
    } else {
      loi = r; // B6
    }
    notifyListeners();
    return r;
  }

  /// K16: đang xem / vừa tua → dịch phần đó trước.
  void uuTien(String id, int ms) {
    if (dangDich(id)) DongCo.uuTienDichBai(id, ms);
  }

  Future<void> dung() async {
    HopDen.thaoTac('Dừng dịch cả bài ở ${tienDo.xong}/${tienDo.tong}');
    await DongCo.dungDichBai();
  }

  void _batHoi(String goc, String dich) {
    _hen?.cancel();
    _hen = Timer.periodic(nhip, (_) => _hoi(goc, dich));
  }

  bool _dangHoi = false;
  Future<void> _hoi(String goc, String dich) async {
    if (_dangHoi) return;
    _dangHoi = true;
    try {
      final t = await DongCo.tienDoDichBai();
      if (t == null) return;
      final truoc = tienDo;
      tienDo = t;
      if (t.xong != _xongDaNap || !t.dang) {
        _xongDaNap = t.xong;
        final m = await DongCo.layBanDich(t.id, goc, dich);
        if (m != null) _theoId[t.id] = BanDich.tuMap(t.id, m);
      }
      if (t.nha != truoc.nha && t.nha.isNotEmpty) HopDen.ghi('TT', 'Dịch cả bài: đang dùng ${t.nha} (${t.xong}/${t.tong})');
      if (!t.dang) {
        _hen?.cancel();
        _hen = null;
        if (t.loi.isNotEmpty) loi = 'loi';
        HopDen.ghi('TT', 'Dịch cả bài ${t.giaiDoan}: ${t.xong}/${t.tong} câu, ${(t.ms / 1000).round()} giây${t.loi.isNotEmpty ? ', lỗi ${t.loi}' : ''}');
      }
      notifyListeners();
    } finally {
      _dangHoi = false;
    }
  }

  /// Chỉ dùng trong bài kiểm tra.
  @visibleForTesting
  void datLai() {
    _hen?.cancel();
    _hen = null;
    _theoId.clear();
    tienDo = const TienDoDich();
    loi = '';
    _xongDaNap = -1;
    _dangHoi = false;
  }
}
