// 1.7.6 TÀI KHOẢN GOOGLE (mẫu đã duyệt: claude.ai/artifact/TuHURaeSgjUhQjQz1NK9DQ)
// Đăng nhập bằng trang thật của Google (DangNhapGoogle.kt). Cookie nằm trong WebView của app, KHÔNG đi qua Dart.
// Hai chế độ:
//  "Khi bị chặn" (mặc định): bình thường không dùng tài khoản; bị chặn → thử lại một lần bằng tài khoản,
//                            vẫn bị chặn → trình phát chính thức (đã đăng nhập sẵn).
//  "Luôn dùng": mọi lần lấy video đều gửi kèm tài khoản; tab Kênh lấy kênh theo dõi thật từ tài khoản.
//
// LỖI DỰ KIẾN:
//  TA1 Google chặn trang đăng nhập → kết quả 'chan', giữ trạng thái chưa đăng nhập
//  TA2 lấy tên/email lỗi → vẫn đăng nhập, tên mặc định
//  TA3 cookie hết hạn (Google tự đăng xuất) → lúc mở app kiểm lại, thấy mất thì về chưa đăng nhập
//  TA4 lỗi kênh native → không văng, chỉ ghi hộp đen
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dong_co.dart';
import 'hop_den.dart';
import 'youtube.dart';

enum CheDoTk { khiBiChan, luonDung }

class TaiKhoan extends ChangeNotifier {
  TaiKhoan._();
  static final ban = TaiKhoan._();

  bool daDangNhap = false;
  String ten = '', email = '';
  CheDoTk cheDo = CheDoTk.khiBiChan;
  int soKenh = 0; // số kênh lấy từ tài khoản (chế độ Luôn dùng)
  bool _daNap = false;

  static const _kTen = 'tkTen', _kEmail = 'tkEmail', _kCheDo = 'tkCheDo', _kSoKenh = 'tkSoKenh';

  Future<T?> _goi<T>(String m, [Map<String, Object?>? a]) async {
    try {
      return await DongCo.kenh.invokeMethod<T>(m, a);
    } catch (e) {
      HopDen.loi('Tài khoản $m: $e'); // TA4
      return null;
    }
  }

  /// Gọi một lần khi mở app.
  Future<void> nap() async {
    if (_daNap) return;
    _daNap = true;
    try {
      await _nap();
    } catch (e) {
      HopDen.loi('Tài khoản: nạp $e');
    }
  }

  Future<void> _nap() async {
    final p = await SharedPreferences.getInstance();
    ten = p.getString(_kTen) ?? '';
    email = p.getString(_kEmail) ?? '';
    soKenh = p.getInt(_kSoKenh) ?? 0;
    cheDo = p.getString(_kCheDo) == 'luon' ? CheDoTk.luonDung : CheDoTk.khiBiChan;
    daDangNhap = await _goi<bool>('tkTrangThai') ?? false; // TA3
    if (!daDangNhap && (ten.isNotEmpty || email.isNotEmpty)) {
      HopDen.ghi('TT', 'Tài khoản: phiên đăng nhập đã hết');
      await _xoaNho(p);
    }
    await _goi<bool>('tkCheDo', {'luon': daDangNhap && cheDo == CheDoTk.luonDung});
    if (daDangNhap) HopDen.ghi('TT', 'Tài khoản: đang đăng nhập, chế độ ${cheDo == CheDoTk.luonDung ? 'Luôn dùng' : 'Khi bị chặn'}');
    notifyListeners();
    if (daDangNhap && cheDo == CheDoTk.luonDung) await dongBoKenh(); // mỗi lần mở app cập nhật kênh theo dõi
  }

  Future<void> _xoaNho(SharedPreferences p) async {
    ten = '';
    email = '';
    soKenh = 0;
    await p.remove(_kTen);
    await p.remove(_kEmail);
    await p.remove(_kSoKenh);
  }

  /// Kết quả: 'ok' | 'huy' | 'chan'.
  Future<String> dangNhap() async {
    HopDen.thaoTac('Mở trang đăng nhập Google');
    final kq = await _goi<String>('tkDangNhap') ?? 'loi';
    if (kq != 'ok') return kq; // TA1
    daDangNhap = true;
    cheDo = CheDoTk.khiBiChan; // mặc định ít rủi ro
    final p = await SharedPreferences.getInstance();
    await p.setString(_kCheDo, 'chan');
    await _goi<bool>('tkCheDo', {'luon': false});
    notifyListeners();
    final tt = await _goi<Map>('tkThongTin');
    if (tt != null && tt['ok'] == true) {
      ten = (tt['ten'] as String?) ?? '';
      email = (tt['email'] as String?) ?? '';
      await p.setString(_kTen, ten);
      await p.setString(_kEmail, email);
    }
    notifyListeners();
    return 'ok';
  }

  Future<void> dangXuat() async {
    HopDen.thaoTac('Đăng xuất Google');
    await _goi<bool>('tkDangXuat');
    daDangNhap = false;
    await _xoaNho(await SharedPreferences.getInstance());
    notifyListeners();
  }

  Future<void> doiCheDo(CheDoTk c) async {
    if (c == cheDo) return;
    HopDen.thaoTac('Tài khoản: chọn ${c == CheDoTk.luonDung ? 'Luôn dùng' : 'Khi bị chặn'}');
    cheDo = c;
    await (await SharedPreferences.getInstance()).setString(_kCheDo, c == CheDoTk.luonDung ? 'luon' : 'chan');
    await _goi<bool>('tkCheDo', {'luon': c == CheDoTk.luonDung});
    notifyListeners();
    if (c == CheDoTk.luonDung) await dongBoKenh();
  }

  /// Chế độ "Khi bị chặn": bật/tắt gửi tài khoản cho lần thử lại.
  Future<void> thuBangTk(bool bat) => _goi<bool>('tkThu', {'bat': bat});

  /// Chế độ "Luôn dùng": thêm kênh theo dõi thật từ tài khoản vào tab Kênh (chỉ THÊM, không xoá kênh đang có).
  Future<int> dongBoKenh() async {
    if (!daDangNhap) return 0;
    final ds = await _goi<List>('tkKenh') ?? const [];
    final kenh = [
      for (final m in ds.whereType<Map>())
        if ((m['id'] as String?)?.startsWith('UC') ?? false)
          KenhYt(url: 'https://www.youtube.com/channel/${m['id']}', ten: (m['ten'] as String?) ?? '', anh: (m['anh'] as String?) ?? '')
    ];
    if (kenh.isEmpty) return 0;
    final them = await KhoRieng.nhapKenh(kenh);
    soKenh = kenh.length;
    await (await SharedPreferences.getInstance()).setInt(_kSoKenh, soKenh);
    HopDen.ghi('TT', 'Tài khoản: ${kenh.length} kênh theo dõi, thêm mới $them');
    notifyListeners();
    return them;
  }

  /// Chữ cái đầu cho ảnh đại diện.
  String get chuDau {
    final s = (ten.isNotEmpty ? ten : email).trim();
    return s.isEmpty ? 'G' : s.characters.first.toUpperCase();
  }
}

extension on String {
  Iterable<String> get characters => runes.map(String.fromCharCode);
}
