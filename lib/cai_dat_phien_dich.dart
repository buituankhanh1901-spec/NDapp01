// Cài đặt phiên dịch viên: nghe bằng gì, thể loại, xưng hô, từ điển riêng. Skill nằm ở assets/phien_dich_vien.md.
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';
import 'kho_khoa.dart';
import 'cau_hinh.dart';

class CaiDatPhienDich {
  String nghe;
  String theLoai;
  String xungHo;
  String tuDien;
  String khoaGroq; // dùng chung với khoá Groq ở Cổng nối AI
  bool luuSrt; // lưu phụ đề song ngữ ra Download/DichSongNgu
  CaiDatPhienDich({this.nghe = 'tudong', this.theLoai = '', this.xungHo = '', this.tuDien = '', this.khoaGroq = '', this.luuSrt = false});

  /// Nghe thật sự dùng: 'whisper' hoặc 'vosk'.
  String get ngheDung => nghe == 'tudong' ? (khoaGroq.trim().isNotEmpty ? 'whisper' : 'vosk') : nghe;
  bool get thieuKhoa => ngheDung == 'whisper' && khoaGroq.trim().isEmpty;
  int get soTu => tuDien.split('\n').where((d) => d.contains('=')).length;

  static Future<CaiDatPhienDich> doc() async {
    final p = await SharedPreferences.getInstance();
    final n = p.getString('pdNghe') ?? 'tudong';
    final tl = p.getString('pdTheLoai') ?? '';
    final xh = p.getString('pdXungHo') ?? '';
    return CaiDatPhienDich(
      nghe: kNgheBang.containsKey(n) ? n : 'tudong',
      theLoai: kTheLoai.containsKey(tl) ? tl : '',
      xungHo: kXungHo.containsKey(xh) ? xh : '',
      tuDien: p.getString('pdTuDien') ?? '',
      khoaGroq: await KhoKhoa.doc(p, 'aiKhoa_groq'), // 1.6.14 E
      luuSrt: p.getBool('pdLuuSrt') ?? false, // 1.6.14 B: mặc định KHÔNG lưu (lời người xung quanh không tự ra thư mục chung)
    );
  }

  Future<void> luu() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('pdNghe', nghe);
    await p.setString('pdTheLoai', theLoai);
    await p.setString('pdXungHo', xungHo);
    await p.setString('pdTuDien', tuDien);
    await KhoKhoa.ghi(p, 'aiKhoa_groq', khoaGroq);
    await p.setBool('pdLuuSrt', luuSrt);
  }

  static String? _skill;
  static Future<String> skill() async {
    try {
      return _skill ??= await rootBundle.loadString('assets/phien_dich_vien.md');
    } catch (_) {
      return '';
    }
  }

  /// Tham số gửi xuống lõi (khoá không bao giờ ghi vào hộp đen).
  Future<Map<String, Object?>> thamSo() async =>
      {'pd_nghe': ngheDung, 'pd_khoaGroq': khoaGroq.trim(), 'pd_skill': await skill(), 'pd_theLoai': theLoai, 'pd_xungHo': xungHo, 'pd_tuDien': tuDien, 'pd_luuSrt': luuSrt ? '1' : '0'};
}
