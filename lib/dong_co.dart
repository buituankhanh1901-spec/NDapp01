// CẦU NỐI tới lõi Kotlin (thu tiếng, nhận giọng Vosk, dịch ML Kit, khung phụ đề nổi).
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'cai_dat_ai.dart';
import 'cai_dat_phien_dich.dart';
import 'cai_dat_giong.dart';
import 'dich_bai.dart' show TienDoDich;
import 'hop_den.dart';

/// Kết quả khi bấm Bắt đầu.
enum KetQua { ok, canQuyenNoi, canMic, tuChoiChup, canTai, canAndroid10, loi }

class TrangThaiMoHinh {
  final bool daCo;
  final bool dangTai;
  final int phanTram;
  final String loi;
  const TrangThaiMoHinh({this.daCo = false, this.dangTai = false, this.phanTram = 0, this.loi = ''});
  factory TrangThaiMoHinh.tuMap(Map m) => TrangThaiMoHinh(
        daCo: m['daCo'] == true,
        dangTai: m['dangTai'] == true,
        phanTram: (m['phanTram'] as num?)?.toInt() ?? 0,
        loi: (m['loi'] as String?) ?? '',
      );
}

/// Phụ đề có sẵn của một video YouTube (bản 1.6.0). loi rỗng = lấy được.
class PhuDeVideo {
  final String id, loi, lyDo, ma, ten;
  final bool tuDong, tuBoNho;
  final List<String> cacRanh;
  final List<({int bd, int kt, String chu})> doan;
  final int ms; // thời gian lấy, đo ở giao diện
  const PhuDeVideo({this.id = '', this.loi = '', this.lyDo = '', this.ma = '', this.ten = '', this.tuDong = false, this.tuBoNho = false,
      this.cacRanh = const [], this.doan = const [], this.ms = 0});

  factory PhuDeVideo.tuMap(Map m, int ms) {
    final bd = ((m['bd'] as List?) ?? const []).cast<num>();
    final kt = ((m['kt'] as List?) ?? const []).cast<num>();
    final chu = ((m['chu'] as List?) ?? const []).cast<String>();
    final n = [bd.length, kt.length, chu.length].reduce((a, b) => a < b ? a : b);
    return PhuDeVideo(
      id: (m['id'] as String?) ?? '',
      loi: (m['loi'] as String?) ?? '',
      lyDo: (m['lyDo'] as String?) ?? '',
      ma: (m['ma'] as String?) ?? '',
      ten: (m['ten'] as String?) ?? '',
      tuDong: m['tuDong'] == true,
      tuBoNho: m['tuBoNho'] == true,
      cacRanh: ((m['cacRanh'] as List?) ?? const []).cast<String>(),
      doan: [for (var i = 0; i < n; i++) (bd: bd[i].toInt(), kt: kt[i].toInt(), chu: chu[i])],
      ms: ms,
    );
  }

  /// Độ dài video tính theo đoạn phụ đề cuối.
  int get daiMs => doan.isEmpty ? 0 : doan.last.kt;
}

class DongCo {
  static const kenh = MethodChannel('dich_song_ngu/dong_co');

  /// 1.6.5: app đang ở cửa sổ nhỏ (lõi báo qua kênh "thuNho").
  static final dangThuNho = ValueNotifier<bool>(false);

  static Future<T?> _goi<T>(String ten, [Map<String, Object?>? thamSo]) async {
    try {
      return await kenh.invokeMethod<T>(ten, thamSo);
    } on PlatformException catch (e) {
      HopDen.loi('$ten: ${e.code} ${e.message}');
      rethrow;
    } on MissingPluginException {
      HopDen.loi('$ten: chưa có lõi');
      rethrow;
    }
  }

  static Future<KetQua> batDau({required String nguon, required String goc, required String vosk, required String dich, required double coChu, String cachDich = 'online', bool docTo = false, double tocDo = 1.1,
      String cheDoTieng = 'dung', int phanTramGoc = 15, double amLuongDoc = 1.0, CaiDatAi? ai, CaiDatGiong? giong, CaiDatPhienDich? pd}) async {
    HopDen.thaoTac('Bắt đầu nguon=$nguon goc=$goc dich=$dich cach=$cachDich ai=${ai?.nhaCC}/${ai?.modelDung} co=$coChu doc=$docTo toc=$tocDo tieng=$cheDoTieng goc%=$phanTramGoc giong=${giong?.may}/${giong?.giongNu}/${giong?.giongNam} ngudieu=${giong?.nguDieu} tudoi=${giong?.tuDoiGiong} nghe=${pd?.ngheDung} theloai=${pd?.theLoai} xungho=${pd?.xungHo} tudien=${pd?.soTu} dòng');
    try {
      final r = await _goi<String>('batDau', {'nguon': nguon, 'goc': goc, 'vosk': vosk, 'dich': dich, 'cachDich': cachDich, 'coChu': coChu, 'docTo': docTo, 'tocDo': tocDo,
        'cheDoTieng': cheDoTieng, 'phanTramGoc': phanTramGoc, 'amLuongDoc': amLuongDoc, ...?ai?.thamSo(), ...?giong?.thamSo(), ...?(await pd?.thamSo())});
      HopDen.ghi('TT', 'batDau → $r');
      return KetQua.values.firstWhere((k) => k.name == r, orElse: () => KetQua.loi);
    } catch (_) {
      return KetQua.loi;
    }
  }

  static Future<void> dung() async {
    HopDen.thaoTac('Dừng');
    try {
      await _goi('dung');
    } catch (_) {}
  }

  static Future<bool> dangChay() async {
    try {
      return await _goi<bool>('dangChay') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> datCoChu(double co) async {
    try {
      await _goi('datCoChu', {'coChu': co});
    } catch (_) {}
  }

  static Future<void> datDoc(bool docTo, double tocDo) async {
    HopDen.thaoTac('Đặt đọc to=$docTo tốc độ=$tocDo');
    try {
      await _goi('datDoc', {'docTo': docTo, 'tocDo': tocDo});
    } catch (_) {}
  }

  /// Nghe thử giọng đọc. Trả về 'ok', 'thieuGiong', 'khongCo' hoặc 'loi'.
  static Future<String> thuGiongDoc(String ngonNgu, double tocDo) async {
    HopDen.thaoTac('Nghe thử giọng $ngonNgu');
    try {
      final r = await _goi<String>('thuGiongDoc', {'ngonNgu': ngonNgu, 'tocDo': tocDo}) ?? 'loi';
      HopDen.ghi('TT', 'Thử giọng → $r');
      return r;
    } catch (_) {
      return 'loi';
    }
  }

  /// Thử dịch một câu qua AI. moHinhMoi: mô hình cũ đã ngừng và lõi đã tự chọn mô hình này.
  /// Thử phiên dịch viên (skill + JSON): trả về bản dịch và phần giữ lại chờ câu sau.
  static Future<({bool ok, String kq, String conLai, int ms, String camXuc, String? moHinhMoi})> thuPhienDich(
      CaiDatAi c, CaiDatPhienDich pd, String cau, String dich) async {
    HopDen.thaoTac('Thử phiên dịch ${c.nhaCC}/${c.modelDung}');
    try {
      final m = await _goi<Map>('thuPhienDich', {...c.thamSo(), ...await pd.thamSo(), 'cau': cau, 'dich': dich});
      final r = (
        ok: m?['ok'] == true,
        kq: (m?['dich'] as String?) ?? 'Lỗi',
        conLai: (m?['conLai'] as String?) ?? '',
        ms: (m?['ms'] as num?)?.toInt() ?? 0,
        camXuc: (m?['camXuc'] as String?) ?? '',
        moHinhMoi: m?['moHinhMoi'] as String?,
      );
      HopDen.ghi('TT', 'Thử phiên dịch → ${r.ok ? 'ok' : 'lỗi'} ${r.ms}ms giữ lại=${r.conLai.length} ký tự${r.moHinhMoi != null ? ' đổi sang ${r.moHinhMoi}' : ''}');
      return r;
    } catch (_) {
      return (ok: false, kq: 'Không gọi được lõi', conLai: '', ms: 0, camXuc: '', moHinhMoi: null);
    }
  }

  static Future<({bool ok, String loi})> thuWhisper(String khoa) async {
    HopDen.thaoTac('Thử khoá Groq (Whisper)');
    try {
      final m = await _goi<Map>('thuWhisper', {'khoa': khoa.trim()});
      final r = (ok: m?['ok'] == true, loi: (m?['loi'] as String?) ?? '');
      HopDen.ghi('TT', 'Thử Whisper → ${r.ok ? 'ok' : 'lỗi: ${r.loi}'}');
      return r;
    } catch (_) {
      return (ok: false, loi: 'Không gọi được lõi');
    }
  }

  static Future<({bool ok, String kq, int ms, String camXuc, String? moHinhMoi})> thuAi(
      CaiDatAi c, String cau, String nguCanh, String goc, String dich) async {
    HopDen.thaoTac('Thử AI ${c.nhaCC}/${c.modelDung}');
    try {
      final m = await _goi<Map>('thuAi', {...c.thamSo(), 'cau': cau, 'nguCanh': nguCanh, 'goc': goc, 'dich': dich});
      final r = (
        ok: m?['ok'] == true,
        kq: (m?['kq'] as String?) ?? 'Lỗi',
        ms: (m?['ms'] as num?)?.toInt() ?? 0,
        camXuc: (m?['camXuc'] as String?) ?? '',
        moHinhMoi: m?['moHinhMoi'] as String?,
      );
      HopDen.ghi('TT', 'Thử AI → ${r.ok ? 'ok' : 'lỗi'} ${r.ms}ms cảm xúc=${r.camXuc}${r.moHinhMoi != null ? ' đổi sang ${r.moHinhMoi}' : ''}');
      return r;
    } catch (_) {
      return (ok: false, kq: 'Không gọi được lõi', ms: 0, camXuc: '', moHinhMoi: null);
    }
  }

  /// Lõi đã tự đổi mô hình AI trong lúc dịch (mô hình cũ bị ngừng) → app lưu lại.
  /// Sổ thuật ngữ đã học (nhớ qua các lần xem) cho một cặp ngôn ngữ.
  static Future<List<({String goc, String dich, int lan})>> soThuatNgu(String goc, String dich) async {
    try {
      final l = await _goi<List>('soThuatNgu', {'goc': goc, 'dich': dich}) ?? const [];
      return [for (final m in l.cast<Map>()) (goc: m['goc'] as String, dich: m['dich'] as String, lan: (m['lan'] as num).toInt())];
    } catch (_) {
      return const [];
    }
  }

  /// Xoá một mục (muc = gốc) hoặc tất cả (muc = null).
  static Future<void> xoaThuatNgu(String goc, String dich, {String? muc}) async {
    HopDen.thaoTac(muc == null ? 'Xoá hết sổ thuật ngữ' : 'Xoá 1 thuật ngữ');
    try {
      await _goi('xoaThuatNgu', {'goc': goc, 'dich': dich, 'muc': muc});
    } catch (_) {}
  }

  static Future<({String url, String model})?> moHinhDaSua() async {
    try {
      final m = await _goi<Map>('moHinhDaSua');
      if (m == null) return null;
      return (url: (m['url'] as String?) ?? '', model: (m['model'] as String?) ?? '');
    } catch (_) {
      return null;
    }
  }

  /// Bộ chỉnh âm thanh: âm lượng (0..1) và mức tiếng đang phát (0..1) của 2 cột. null nếu chưa chạy.
  static Future<({double goc, double doc, double mucGoc, double mucDoc})?> layTron() async {
    try {
      final m = await kenh.invokeMethod<Map>('layTron');
      if (m == null) return null;
      double s(String k) => (m[k] as num?)?.toDouble() ?? 0;
      return (goc: s('goc'), doc: s('doc'), mucGoc: s('mucGoc'), mucDoc: s('mucDoc'));
    } catch (_) {
      return null;
    }
  }

  static Future<void> datTron({double? goc, double? doc}) async {
    try {
      await kenh.invokeMethod('datTron', {'goc': goc, 'doc': doc});
    } catch (_) {}
  }

  static Future<List<({String ten, bool mang, bool thieu})>> dsGiongMay(String ngonNgu) async {
    try {
      final ds = await _goi<List>('dsGiongMay', {'ngonNgu': ngonNgu}) ?? [];
      return [for (final g in ds.cast<Map>()) (ten: g['ten'] as String, mang: g['mang'] == true, thieu: g['thieu'] == true)];
    } catch (_) {
      return [];
    }
  }

  static Future<({List<Map<String, String>> ds, String loi})> dsGiongEleven(String khoa) async {
    HopDen.thaoTac('Tải danh sách giọng ElevenLabs');
    try {
      final m = await _goi<Map>('dsGiongEleven', {'khoa': khoa});
      final ds = ((m?['ds'] as List?) ?? []).map((e) => (e as Map).map((k, v) => MapEntry('$k', '$v'))).toList();
      return (ds: ds, loi: (m?['loi'] as String?) ?? '');
    } catch (_) {
      return (ds: <Map<String, String>>[], loi: 'Không gọi được lõi');
    }
  }

  /// Nghe thử một giọng. Trả 'ok', 'thieuGiong' hoặc mô tả lỗi.
  static Future<String> ngheThuGiong(CaiDatGiong g, String giong, String ngonNgu, String camXuc, String cau, double tocDo) async {
    HopDen.thaoTac('Nghe thử ${g.may}/$giong cảm xúc=$camXuc');
    try {
      final r = await _goi<String>('ngheThuGiong', {...g.thamSo(), 'giong': giong, 'ngonNgu': ngonNgu, 'camXuc': camXuc, 'cau': cau, 'tocDo': tocDo}) ?? 'Lỗi';
      HopDen.ghi('TT', 'Nghe thử → ${r == 'ok' ? 'ok' : 'lỗi'}');
      return r;
    } catch (_) {
      return 'Không gọi được lõi';
    }
  }

  static Future<({List<String> ds, String loi})> dsMoHinhAi(CaiDatAi c) async {
    HopDen.thaoTac('Lấy danh sách mô hình ${c.nhaCC}');
    try {
      final m = await _goi<Map>('dsMoHinhAi', c.thamSo());
      return (ds: ((m?['ds'] as List?) ?? []).cast<String>(), loi: (m?['loi'] as String?) ?? '');
    } catch (_) {
      return (ds: <String>[], loi: 'Không gọi được lõi');
    }
  }

  static Future<void> moLink(String url) async {
    try {
      await _goi('moLink', {'url': url});
    } catch (_) {}
  }

  static Future<void> caiGiongDoc() async {
    HopDen.thaoTac('Cài giọng đọc');
    try {
      await _goi('caiGiongDoc');
    } catch (_) {}
  }

  static Future<TrangThaiMoHinh> trangThaiMoHinh(String vosk, String goc, String dich) async {
    try {
      final m = await _goi<Map>('trangThaiMoHinh', {'vosk': vosk, 'goc': goc, 'dich': dich});
      return TrangThaiMoHinh.tuMap(m ?? {});
    } catch (_) {
      return const TrangThaiMoHinh(loi: 'Không đọc được trạng thái');
    }
  }

  static Future<void> taiMoHinh(String vosk, String goc, String dich) async {
    HopDen.thaoTac('Tải mô hình $vosk $goc→$dich');
    try {
      await _goi('taiMoHinh', {'vosk': vosk, 'goc': goc, 'dich': dich});
    } catch (_) {}
  }

  static Future<String> thongTinMay() async {
    try {
      return await _goi<String>('thongTinMay') ?? '';
    } catch (_) {
      return '';
    }
  }

  static Future<String> nhatKyLoi() async {
    try {
      return await _goi<String>('nhatKy') ?? '';
    } catch (_) {
      return '';
    }
  }

  /// Lấy phụ đề có sẵn của video YouTube (chạy ở lõi, có bộ nhớ đệm).
  static Future<PhuDeVideo> layPhuDeYoutube(String link, String goc) async {
    HopDen.thaoTac('Lấy phụ đề YouTube goc=$goc');
    final t0 = DateTime.now();
    try {
      final m = await _goi<Map>('layPhuDeYoutube', {'link': link, 'goc': goc});
      final r = PhuDeVideo.tuMap(m ?? {'loi': 'khongDocDuoc'}, DateTime.now().difference(t0).inMilliseconds);
      HopDen.ghi('TT', r.loi.isEmpty
          ? 'Phụ đề ${r.id}: ${r.ma}${r.tuDong ? ' tự động' : ''} ${r.doan.length} đoạn ${r.daiMs ~/ 1000}s ${r.ms}ms${r.tuBoNho ? ' (bộ nhớ đệm)' : ''}'
          : 'Phụ đề ${r.id}: lỗi ${r.loi} ${r.ms}ms');
      return r;
    } catch (_) {
      return const PhuDeVideo(loi: 'khongDocDuoc');
    }
  }

  // ---------- 1.6.2: dịch cả bài ----------
  /// Trả 'ok', 'dangChay', 'banViecKhac' hoặc 'loi'.
  static Future<String> batDauDichBai({required String id, required String goc, required String dich, required List<({int bd, int kt, String chu})> doan,
      required List<Map<String, Object>> nha, required String skill, required String skillLuot, String theLoai = '', String xungHo = '', String tuDien = ''}) async {
    try {
      return await _goi<String>('batDauDichBai', {
            'id': id, 'goc': goc, 'dich': dich, 'nha': nha, 'skill': skill, 'skillLuot': skillLuot, 'theLoai': theLoai, 'xungHo': xungHo, 'tuDien': tuDien,
            'bd': [for (final d in doan) d.bd], 'kt': [for (final d in doan) d.kt], 'chu': [for (final d in doan) d.chu],
          }) ??
          'loi';
    } catch (_) {
      return 'loi';
    }
  }

  static Future<TienDoDich?> tienDoDichBai() async {
    try {
      final m = await _goi<Map>('tienDoDichBai');
      return m == null ? null : TienDoDich.tuMap(m);
    } catch (_) {
      return null;
    }
  }

  /// Bản dịch đã có của video (null = chưa dịch lần nào).
  static Future<Map?> layBanDich(String id, String goc, String dich) async {
    try {
      return await _goi<Map>('layBanDich', {'id': id, 'goc': goc, 'dich': dich});
    } catch (_) {
      return null;
    }
  }

  static Future<void> uuTienDichBai(String id, int ms) async {
    try {
      await _goi('uuTienDichBai', {'id': id, 'ms': ms});
    } catch (_) {}
  }

  static Future<void> dungDichBai() async {
    try {
      await _goi('dungDichBai');
    } catch (_) {}
  }

  /// Link được chia sẻ vào app (từ YouTube) đang chờ xử lý, rồi xoá.
  static Future<String?> linkChiaSe() async {
    try {
      return await _goi<String>('linkChiaSe');
    } catch (_) {
      return null;
    }
  }
}
