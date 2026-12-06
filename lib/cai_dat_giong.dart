// Cài đặt giọng đọc: máy đọc, 2 ô giọng (nữ/nam) cho từng máy, khoá ElevenLabs, ngữ điệu, tự đổi giọng.
import 'package:shared_preferences/shared_preferences.dart';
import 'kho_khoa.dart';
import 'cau_hinh.dart';

class CaiDatGiong {
  String may;
  Map<String, String> nu, nam; // theo từng máy đọc
  String khoaEleven, khoaGemini, modelGemini, modelEleven;
  bool nguDieu, tuDoiGiong;
  CaiDatGiong({
    this.may = 'heThong',
    Map<String, String>? nu,
    Map<String, String>? nam,
    this.khoaEleven = '',
    this.khoaGemini = '',
    this.modelGemini = '',
    this.modelEleven = '',
    this.nguDieu = true,
    this.tuDoiGiong = true,
  })  : nu = nu ?? {'gemini': 'Kore'},
        nam = nam ?? {'gemini': 'Puck'};

  String get giongNu => nu[may] ?? '';
  String get giongNam => nam[may] ?? '';
  String get tenMay => kMayDoc[may] ?? may;

  /// Mô tả ngắn để hiện trên màn hình chính.
  String moTa() {
    final ds = [giongNu, if (tuDoiGiong) giongNam].where((g) => g.isNotEmpty).toList();
    final ten = may == 'heThong' ? 'Giọng của máy' : (may == 'gemini' ? 'Gemini' : 'ElevenLabs');
    return ds.isEmpty ? ten : '$ten · ${ds.join(' / ')}';
  }

  /// Tham số gửi xuống lõi (khoá không bao giờ ghi vào hộp đen).
  Map<String, Object?> thamSo() => {
        'gMay': may, 'gNu': giongNu, 'gNam': giongNam,
        'gKhoaGemini': khoaGemini, 'gModelGemini': modelGemini,
        'gKhoaEleven': khoaEleven, 'gModelEleven': modelEleven,
        'gNguDieu': nguDieu, 'gTuDoi': tuDoiGiong,
      };

  static Future<CaiDatGiong> doc() async {
    final p = await SharedPreferences.getInstance();
    final kEl = await KhoKhoa.doc(p, 'gKhoaEleven'), kGem = await KhoKhoa.doc(p, 'aiKhoa_gemini'); // 1.6.14 E
    final c = CaiDatGiong(
      may: kMayDoc.containsKey(p.getString('gMay')) ? p.getString('gMay')! : 'heThong',
      khoaEleven: kEl,
      khoaGemini: kGem,
      modelGemini: p.getString('gModelGemini') ?? '',
      modelEleven: p.getString('gModelEleven') ?? '',
      nguDieu: p.getBool('gNguDieu') ?? true,
      tuDoiGiong: p.getBool('gTuDoi') ?? true,
    );
    for (final m in kMayDoc.keys) {
      final a = p.getString('gNu_$m'), b = p.getString('gNam_$m');
      if (a != null) c.nu[m] = a;
      if (b != null) c.nam[m] = b;
    }
    return c;
  }

  Future<void> luu() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('gMay', may);
    await KhoKhoa.ghi(p, 'gKhoaEleven', khoaEleven);
    await KhoKhoa.ghi(p, 'aiKhoa_gemini', khoaGemini);
    await p.setString('gModelGemini', modelGemini.trim());
    await p.setString('gModelEleven', modelEleven.trim());
    await p.setBool('gNguDieu', nguDieu);
    await p.setBool('gTuDoi', tuDoiGiong);
    for (final e in nu.entries) {
      await p.setString('gNu_${e.key}', e.value);
    }
    for (final e in nam.entries) {
      await p.setString('gNam_${e.key}', e.value);
    }
  }
}
