// 1.7.8: cấu hình nguồn nghe (NG1, NG2)
import 'package:dich_song_ngu/nguon_nghe.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('NG1 chuỗi hỏng → mặc định; thiếu nguồn → thêm cuối, tắt', () {
    expect(CauHinhNguon(CauHinhNguon.docChuoi('rác')).chuoi, CauHinhNguon.macDinh);
    expect(CauHinhNguon(CauHinhNguon.docChuoi(null)).chuoi, CauHinhNguon.macDinh);
    expect(CauHinhNguon(CauHinhNguon.docChuoi('may:1:1,groq:1:0')).chuoi, 'may:1:1,groq:1:0,gemini:0:1');
    expect(CauHinhNguon(CauHinhNguon.docChuoi('gemini:1:1,gemini:0:0,groq:1:1,may:1:0')).chuoi, 'gemini:1:1,groq:1:1,may:1:0');
  });

  test('NG2 lưu và đọc lại, kể cả khi tắt hết', () async {
    SharedPreferences.setMockInitialValues({});
    final c = await CauHinhNguon.doc();
    for (final n in c.ds) {
      n.bat = false;
    }
    c.quayVe = false;
    await c.luu();
    final d = await CauHinhNguon.doc();
    expect(d.chuoi, 'groq:0:0,gemini:0:1,may:0:1');
    expect(d.quayVe, false);
  });
}
