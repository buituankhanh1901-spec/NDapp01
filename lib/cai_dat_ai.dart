// Cài đặt cổng nối AI: nhà cung cấp, khoá (lưu riêng cho từng nhà), mô hình, địa chỉ tự nhập.
import 'package:shared_preferences/shared_preferences.dart';
import 'kho_khoa.dart';
import 'cau_hinh.dart';

class CaiDatAi {
  String nhaCC;
  String khoa;
  String model;
  String urlTuNhap;
  CaiDatAi({this.nhaCC = 'groq', this.khoa = '', this.model = '', this.urlTuNhap = ''});

  NhaCungCapAi get ncc => kNhaCungCapAi.firstWhere((n) => n.id == nhaCC, orElse: () => kNhaCungCapAi.first);
  String get url => nhaCC == 'tuychinh' ? urlTuNhap.trim() : ncc.url;
  String get loai => ncc.loai;
  String get modelDung => model.trim().isEmpty ? ncc.model : model.trim();
  bool get coDu => url.isNotEmpty && modelDung.isNotEmpty && (khoa.trim().isNotEmpty || laMayNoiBo(url)); // 1.6.14 Q8

  /// Tham số gửi xuống lõi (khoá không bao giờ ghi vào hộp đen).
  Map<String, Object?> thamSo() => {'aiLoai': loai, 'aiUrl': url, 'aiKhoa': khoa.trim(), 'aiModel': modelDung};

  static Future<CaiDatAi> doc() async {
    final p = await SharedPreferences.getInstance();
    final id = p.getString('aiNhaCC') ?? 'groq';
    return CaiDatAi(
      nhaCC: kNhaCungCapAi.any((n) => n.id == id) ? id : 'groq',
      khoa: await KhoKhoa.doc(p, 'aiKhoa_$id'), // 1.6.14 E
      model: p.getString('aiModel_$id') ?? '',
      urlTuNhap: p.getString('aiUrlTuNhap') ?? '',
    );
  }

  Future<void> luu() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('aiNhaCC', nhaCC);
    await KhoKhoa.ghi(p, 'aiKhoa_$nhaCC', khoa); // 1.6.14 E
    await p.setString('aiModel_$nhaCC', model.trim());
    await p.setString('aiUrlTuNhap', urlTuNhap.trim());
  }

  /// Đổi nhà cung cấp: nạp lại khoá/mô hình đã lưu của nhà đó.
  Future<void> doiNha(String id) async {
    final p = await SharedPreferences.getInstance();
    nhaCC = id;
    khoa = await KhoKhoa.doc(p, 'aiKhoa_$id');
    model = p.getString('aiModel_$id') ?? '';
  }
}

/// 1.6.14 Q8: máy chủ AI trong máy / mạng nhà, kiểm theo host (giống AiDich.kt laMayNoiBo).
bool laMayNoiBo(String url) {
  final h = Uri.tryParse(url.trim())?.host ?? '';
  if (h.isEmpty) return false;
  if (h == 'localhost' || h == '127.0.0.1' || h == '10.0.2.2') return true;
  final p = h.split('.');
  if (p.length != 4) return false;
  final n = p.map(int.tryParse).toList();
  if (n.any((x) => x == null)) return false;
  return n[0] == 10 || (n[0] == 192 && n[1] == 168) || (n[0] == 172 && n[1]! >= 16 && n[1]! <= 31);
}
