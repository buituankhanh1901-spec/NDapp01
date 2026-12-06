// 1.6.14 E: khoá AI người dùng nhập được mã hoá bằng Android Keystore trước khi lưu (KhoKhoa.kt).
//  KK1 lưu dạng "mk1:<bản mã>" ở đúng tên cũ (aiKhoa_<nhà>, gKhoaEleven) → chỗ đọc khác không phải đổi tên
//  KK4 khoá cũ dạng chữ thường (bản trước 1.6.14) → vẫn đọc được, tự mã hoá lại lần đầu đọc
//  KK5 máy không mã hoá được (lỗi Keystore) → vẫn lưu để app chạy được, ghi hộp đen "không mã hoá được" (không ghi khoá)
//  KK2 giải mã lỗi → coi như chưa có khoá (người dùng nhập lại), không văng
import 'package:shared_preferences/shared_preferences.dart';
import 'dong_co.dart';
import 'hop_den.dart';

const kTienToMa = 'mk1:';

class KhoKhoa {
  static final Map<String, String> _nho = {}; // bản rõ đã giải mã trong lúc chạy app (không ghi ra đâu)
  static final Set<String> _daThuChuyen = {};
  static final Set<String> _daBaoKhongMa = {};

  /// Chỉ cho test.
  static void quen() {
    _nho.clear();
    _daThuChuyen.clear();
    _daBaoKhongMa.clear();
  }

  static bool laTenKhoa(String ten) => ten.startsWith('aiKhoa_') || ten == 'gKhoaEleven';

  static Future<String> doc(SharedPreferences p, String ten) async {
    final tho = p.getString(ten) ?? '';
    if (tho.isEmpty) return '';
    if (!tho.startsWith(kTienToMa)) {
      if (_daThuChuyen.add(ten)) ghi(p, ten, tho); // KK4: chuyển khoá cũ sang dạng mã hoá, mỗi khoá thử 1 lần mỗi lần mở app
      return tho;
    }
    final nho = _nho['$ten|$tho'];
    if (nho != null) return nho;
    try {
      final r = await DongCo.kenh.invokeMethod<String>('giaiMaKhoa', {'v': tho.substring(kTienToMa.length)});
      if (r == null) {
        HopDen.loi('Không giải mã được khoá $ten, cần nhập lại'); // KK2
        return '';
      }
      _nho['$ten|$tho'] = r;
      return r;
    } catch (_) {
      return '';
    }
  }

  static Future<void> ghi(SharedPreferences p, String ten, String v) async {
    final s = v.trim();
    if (s.isEmpty) {
      await p.setString(ten, '');
      return;
    }
    String? ma;
    try {
      ma = await DongCo.kenh.invokeMethod<String>('maHoaKhoa', {'v': s});
    } catch (_) {}
    if (ma == null || ma.isEmpty) {
      if (_daBaoKhongMa.add(ten)) HopDen.ghi('TT', 'Khoá $ten: máy không mã hoá được, lưu tạm dạng thường'); // KK5 (báo 1 lần)
      await p.setString(ten, s);
      return;
    }
    final luu = '$kTienToMa$ma';
    _nho['$ten|$luu'] = s;
    await p.setString(ten, luu);
  }

  /// Giải mã hết khoá một lần (dùng ở chỗ đọc nhiều nhà liền nhau).
  static Future<Map<String, String>> docHet(SharedPreferences p) async => {
        for (final t in p.getKeys().where(laTenKhoa)) t: await doc(p, t),
      };
}
