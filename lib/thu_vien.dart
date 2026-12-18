// 1.9.0 THƯ VIỆN (mẫu đã duyệt: https://claude.ai/artifact/C6MDLLGJy87WMjX6M71CpN) — phần gọi lõi Android.
// Lõi: android_native/kotlin/CauThuVien.kt (ThuVien, KhoTep, OMang, KetRieng, NgheTep, TruyenTv).
import 'dart:async';
import 'package:flutter/services.dart';
import 'dong_co.dart';
import 'hop_den.dart';

class ThuMucMay {
  final String id, ten, anh;
  final int so, kt;
  const ThuMucMay(this.id, this.ten, this.so, this.kt, this.anh);
}

class TepMay {
  final String id, uri, ten, thuMuc, anh;
  final int kt, ms, rong, cao, ngay;
  const TepMay({required this.id, required this.uri, required this.ten, this.thuMuc = '', this.anh = '', this.kt = 0, this.ms = 0, this.rong = 0, this.cao = 0, this.ngay = 0});
}

class MucMang {
  final String ten, uri;
  final bool thu;
  final int kt;
  const MucMang(this.ten, this.uri, this.thu, this.kt);
}

class MucRieng {
  final String id, ten, anh;
  final int kt, ms;
  const MucRieng(this.id, this.ten, this.kt, this.ms, this.anh);
}

/// Cỡ file dễ đọc: 4,1 GB · 640 MB.
String coTep(int b) {
  if (b >= 1000000000) return '${(b / 1e9).toStringAsFixed(1).replaceAll('.', ',')} GB';
  if (b >= 1000000) return '${(b / 1e6).round()} MB';
  if (b >= 1000) return '${(b / 1e3).round()} KB';
  return '$b B';
}

/// "1080p" từ cỡ hình (cạnh ngắn).
String doNetTep(int rong, int cao) {
  final n = rong < cao ? rong : cao;
  if (n <= 0) return '';
  if (n >= 2000) return '4K';
  return '${n}p';
}

class ThuVienApi {
  static const _k = DongCo.kenh;

  /// Địa chỉ gốc của file theo mã tep_ (để Chuyển vào Riêng tư).
  static final Map<String, String> uriCua = {};

  static Future<T?> _goi<T>(String ham, [Map<String, Object?>? ts]) async {
    try {
      return await _k.invokeMethod<T>(ham, ts);
    } on PlatformException catch (e) {
      HopDen.loi('$ham: ${e.message}');
    } on MissingPluginException {
      // chạy bài kiểm tra không có lõi
    } catch (e) {
      HopDen.loi('$ham: $e');
    }
    return null;
  }

  // ---- trong máy ----
  static Future<bool> coQuyen() async => await _goi<bool>('tvCoQuyen') ?? false;
  static Future<bool> xinQuyen() async => await _goi<bool>('tvXinQuyen') ?? false;

  static Future<({int tong, List<ThuMucMay> ds, String loi})> thuMuc() async {
    final r = await _goi<Map>('tvThuMuc');
    if (r == null) return (tong: 0, ds: <ThuMucMay>[], loi: 'loi');
    if (r['loi'] != null) return (tong: 0, ds: <ThuMucMay>[], loi: '${r['loi']}');
    return (
      tong: (r['tong'] as num?)?.toInt() ?? 0,
      ds: [for (final m in (r['ds'] as List? ?? const [])) ThuMucMay('${m['id']}', '${m['ten']}', (m['so'] as num).toInt(), (m['kt'] as num).toInt(), '${m['anh'] ?? ''}')],
      loi: ''
    );
  }

  static Future<({List<TepMay> ds, String loi})> video({String? thuMuc}) async {
    final r = await _goi<Map>('tvVideo', {'thuMuc': thuMuc});
    if (r == null) return (ds: <TepMay>[], loi: 'loi');
    if (r['loi'] != null) return (ds: <TepMay>[], loi: '${r['loi']}');
    int so(Object? x) => (x as num?)?.toInt() ?? 0;
    return (
      ds: [
        for (final m in (r['ds'] as List? ?? const []))
          TepMay(id: '${m['id']}', uri: '${m['uri']}', ten: '${m['ten']}', thuMuc: '${m['thuMuc'] ?? ''}', anh: '${m['anh'] ?? ''}', kt: so(m['kt']), ms: so(m['ms']), rong: so(m['rong']), cao: so(m['cao']), ngay: so(m['ngay']))
      ],
      loi: ''
    );
  }

  /// Đăng ký file để mở bằng trình phát; trả mã tep_.
  static Future<String> dangKy(String uri, String ten, String nhan) async {
    final id = await _goi<String>('tepDangKy', {'uri': uri, 'ten': ten, 'nhan': nhan}) ?? '';
    if (id.isNotEmpty) uriCua[id] = uri;
    return id;
  }

  /// Trình chọn file của máy (Drive và nơi khác), chọn được nhiều file. Rỗng = huỷ.
  static Future<List<({String id, String ten, String nhan})>> chonTep() async {
    final r = await _goi<Map>('tepChon');
    if (r == null || r['id'] == null) return const [];
    final ds = (r['ds'] as List?) ?? [r];
    return [
      for (final m in ds)
        () {
          uriCua['${m['id']}'] = '${m['uri']}';
          return (id: '${m['id']}', ten: '${m['ten']}', nhan: '${m['nhan']}');
        }()
    ];
  }

  /// 1.9.1: file đã mở theo nhãn (vd "Google Drive"), mới nhất trước.
  static Future<List<({String id, String ten, String uri})>> dsNhan(String nhan) async => [
        for (final m in (await _goi<List>('tepDsNhan', {'nhan': nhan}) ?? const []))
          () {
            uriCua['${m['id']}'] = '${m['uri']}';
            return (id: '${m['id']}', ten: '${m['ten']}', uri: '${m['uri']}');
          }()
      ];

  // ---- dịch file ----
  static Future<String> dich(String id, int ms, String khoa, String dich) async => await _goi<String>('tepDich', {'id': id, 'ms': ms, 'khoa': khoa, 'dich': dich}) ?? 'loi';
  static Future<Map> dichTT() async => await _goi<Map>('tepDichTT') ?? const {};
  static Future<void> dichUuTien(String id, int ms) => _goi('tepDichUuTien', {'id': id, 'ms': ms});
  static Future<void> dichDung() => _goi('tepDichDung');

  // ---- ổ mạng ----
  static Future<List<({String ten, String host})>> dsMay() async =>
      [for (final m in (await _goi<List>('omDs') ?? const [])) (ten: '${m['ten']}', host: '${m['host']}')];
  static Future<List<({String ten, String host})>> quet() async =>
      [for (final m in (await _goi<List>('omQuet') ?? const [])) (ten: '${m['ten']}', host: '${m['host']}')];
  static Future<String> themMay(String diaChi, String user, String matKhau, String ten) async {
    final r = await _goi<Map>('omThem', {'diaChi': diaChi, 'user': user, 'matKhau': matKhau, 'ten': ten});
    return r == null ? 'khongKetNoi' : (r['ok'] == true ? 'ok' : '${r['loi']}');
  }

  static Future<void> xoaMay(String host) => _goi('omXoa', {'host': host});
  static Future<({List<MucMang> ds, String loi})> moMang(String host, String duong) async {
    final r = await _goi<Map>('omMo', {'host': host, 'duong': duong});
    if (r == null) return (ds: <MucMang>[], loi: 'khongKetNoi');
    if (r['loi'] != null) return (ds: <MucMang>[], loi: '${r['loi']}');
    return (ds: [for (final m in (r['ds'] as List)) MucMang('${m['ten']}', '${m['uri']}', m['thu'] == true, (m['kt'] as num).toInt())], loi: '');
  }

  // ---- Riêng tư ----
  static Future<bool> coPin() async => await _goi<bool>('riengCoPin') ?? false;
  static Future<bool> datPin(String pin) async => await _goi<bool>('riengDatPin', {'pin': pin}) ?? false;
  static Future<bool> thuPin(String pin) async => await _goi<bool>('riengThuPin', {'pin': pin}) ?? false;
  static Future<bool> coVanTay() async => await _goi<bool>('riengCoVanTay') ?? false;
  static Future<bool> vanTay() async => await _goi<String>('riengVanTay') == 'ok';
  static Future<void> khoa() => _goi('riengKhoa');
  /// 1.9.7 T2: còn phải chờ bao lâu (ms) mới được thử PIN tiếp (đếm lưu trong máy).
  static Future<int> choPin() async => await _goi<int>('riengChoPin') ?? 0;
  /// 1.9.7 T1: chặn chụp màn hình / ảnh xem trước khi đang mở két.
  static Future<void> baoMat(bool bat) => _goi('riengBaoMat', {'bat': bat});
  static Future<bool> dangMo() async => await _goi<bool>('riengMo') ?? false;
  static Future<List<MucRieng>> dsRieng() async => [
        for (final m in (await _goi<List>('riengDs') ?? const []))
          MucRieng('${m['id']}', '${m['ten']}', (m['kt'] as num).toInt(), (m['ms'] as num?)?.toInt() ?? 0, '${m['anh'] ?? ''}')
      ];
  static Future<String> themRieng(String uri, String ten) async => await _goi<String>('riengThem', {'uri': uri, 'ten': ten}) ?? 'loi';
  static Future<Map> tienDoRieng() async => await _goi<Map>('riengTienDo') ?? const {};
  static Future<void> xoaRieng(String id) => _goi('riengXoa', {'id': id});
  static Future<String> duaRa(String id) async => await _goi<String>('riengDuaRa', {'id': id}) ?? 'loi';
  static Future<String> phatRieng(String id, String ten) async => await _goi<String>('riengPhat', {'id': id, 'ten': ten}) ?? '';

  // ---- giải mã, HDR ----
  static Future<void> giaiMa(String che, {bool napLai = true}) => _goi('pgGiaiMa', {'che': che, 'napLai': napLai});
  static Future<Map> khaNang() async => await _goi<Map>('pgKhaNang') ?? const {};
  static Future<void> uuTienHdr(bool co) => _goi('pgUuTienHdr', {'co': co});

  // ---- TV ----
  /// 1.9.5: trả false khi máy chưa nối Wi-Fi (đang dùng 4G) → không tìm được TV.
  static Future<bool> timTv() async => await _goi<bool>('tvTim') ?? true;
  static Future<void> dungTimTv() => _goi('tvDungTim');
  static Future<List<({String ma, String ten, String loai})>> dsTv() async =>
      [for (final m in (await _goi<List>('tvDs') ?? const [])) (ma: '${m['ma']}', ten: '${m['ten']}', loai: '${m['loai']}')];
  static Future<String> phatTv({required String ma, required String id, required String ten, required int ms, required String goc, required String dich, required bool phuDe}) async =>
      await _goi<String>('tvPhat', {'ma': ma, 'id': id, 'ten': ten, 'ms': ms, 'goc': goc, 'dich': dich, 'phuDe': phuDe}) ?? 'loi';
  static Future<void> lenhTv(String lenh, [int ms = 0]) => _goi('tvLenh', {'lenh': lenh, 'ms': ms});
  static Future<void> ngatTv() => _goi('tvNgat');
  static Future<Map> trangThaiTv() async => await _goi<Map>('tvTrangThai') ?? const {};
}
