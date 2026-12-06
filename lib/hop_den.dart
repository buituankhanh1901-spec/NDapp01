// HỘP ĐEN: ghi mọi thao tác và lỗi (phía giao diện). Lõi Kotlin có nhật ký riêng, gộp lại khi copy.
// Tắt: kHopDen = false trong cau_hinh.dart.
import 'cau_hinh.dart';

class HopDen {
  static final List<String> _dong = [];

  static List<String> get dong => List.unmodifiable(_dong);

  static void ghi(String loai, String noiDung) {
    if (!kHopDen) return;
    final t = DateTime.now().toIso8601String().substring(11, 23);
    _dong.add('$t [$loai] $noiDung');
    while (_dong.length > kNhatKyToiDa) {
      _dong.removeAt(0);
    }
  }

  static void thaoTac(String s) => ghi('BAM', s);
  static void loi(String s) => ghi('LOI', s);

  /// Gộp nhật ký giao diện + nhật ký lõi thành một khối để dán gửi.
  static String gop({String thongTinMay = '', String nhatKyLoi = ''}) {
    return [
      'Nghe Dịch 01 Android',
      thongTinMay,
      '---- Giao diện ----',
      ..._dong,
      '---- Lõi ----',
      nhatKyLoi,
    ].join('\n');
  }

  static void xoa() => _dong.clear();
}
