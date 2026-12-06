// 1.6.14 E: khoá AI mã hoá bằng Keystore (KK1–KK5) và kiểm máy chủ nội bộ (Q8).
import 'package:dich_song_ngu/cai_dat_ai.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/hop_den.dart';
import 'package:dich_song_ngu/kho_khoa.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  var hong = false; // giả máy không mã hoá được
  var soLanMa = 0;
  setUp(() {
    hong = false;
    soLanMa = 0;
    KhoKhoa.quen();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
      final v = (c.arguments as Map)['v'] as String;
      if (c.method == 'maHoaKhoa') {
        soLanMa++;
        return hong ? null : 'X${v.split('').reversed.join()}';
      }
      if (c.method == 'giaiMaKhoa') return v.startsWith('X') ? v.substring(1).split('').reversed.join() : null;
      return null;
    });
  });

  test('KK1 lưu dạng mã hoá, đọc ra đúng, không còn chữ thường trong máy', () async {
    SharedPreferences.setMockInitialValues({});
    final p = await SharedPreferences.getInstance();
    await KhoKhoa.ghi(p, 'aiKhoa_groq', '  gsk_bimat123  ');
    expect(p.getString('aiKhoa_groq'), startsWith(kTienToMa));
    expect(p.getString('aiKhoa_groq'), isNot(contains('gsk_bimat123')));
    KhoKhoa.quen(); // như mở lại app
    expect(await KhoKhoa.doc(p, 'aiKhoa_groq'), 'gsk_bimat123');
  });

  test('KK4 khoá cũ dạng thường vẫn đọc được và tự mã hoá lại (chỉ 1 lần)', () async {
    SharedPreferences.setMockInitialValues({'aiKhoa_gemini': 'AIzaCu'});
    final p = await SharedPreferences.getInstance();
    expect(await KhoKhoa.doc(p, 'aiKhoa_gemini'), 'AIzaCu');
    await Future<void>.delayed(Duration.zero);
    expect(p.getString('aiKhoa_gemini'), startsWith(kTienToMa));
    expect(await KhoKhoa.doc(p, 'aiKhoa_gemini'), 'AIzaCu');
    expect(soLanMa, 1);
  });

  test('KK5 máy không mã hoá được: vẫn lưu, hộp đen không chứa khoá, báo 1 lần', () async {
    hong = true;
    SharedPreferences.setMockInitialValues({});
    final p = await SharedPreferences.getInstance();
    final truoc = HopDen.dong.length;
    await KhoKhoa.ghi(p, 'gKhoaEleven', 'el_bimat');
    await KhoKhoa.ghi(p, 'gKhoaEleven', 'el_bimat');
    expect(await KhoKhoa.doc(p, 'gKhoaEleven'), 'el_bimat');
    final moi = HopDen.dong.sublist(truoc).where((d) => d.contains('không mã hoá được')).toList();
    expect(moi.length, 1);
    expect(HopDen.dong.any((d) => d.contains('el_bimat')), isFalse);
  });

  test('KK2 giải mã lỗi → coi như chưa có khoá, không văng', () async {
    SharedPreferences.setMockInitialValues({'aiKhoa_groq': '${kTienToMa}hong'});
    final p = await SharedPreferences.getInstance();
    expect(await KhoKhoa.doc(p, 'aiKhoa_groq'), '');
  });

  test('Xoá khoá (chuỗi trống) không gọi mã hoá', () async {
    SharedPreferences.setMockInitialValues({'aiKhoa_groq': 'cu'});
    final p = await SharedPreferences.getInstance();
    await KhoKhoa.ghi(p, 'aiKhoa_groq', '   ');
    expect(p.getString('aiKhoa_groq'), '');
    expect(soLanMa, 0);
  });

  test('docHet chỉ lấy tên khoá', () async {
    SharedPreferences.setMockInitialValues({'aiKhoa_a': 'k1', 'gKhoaEleven': 'k2', 'aiModel_a': 'm'});
    final p = await SharedPreferences.getInstance();
    final kk = await KhoKhoa.docHet(p);
    expect(kk.keys.toSet(), {'aiKhoa_a', 'gKhoaEleven'});
  });

  test('Q8 máy chủ nội bộ', () {
    for (final u in ['http://localhost:11434/v1', 'http://127.0.0.1:8080', 'http://192.168.1.5:11434', 'http://172.20.0.1', 'http://10.0.0.7']) {
      expect(laMayNoiBo(u), isTrue, reason: u);
    }
    for (final u in ['https://api.groq.com', 'http://localhost.evil.com', 'http://172.32.0.1', 'http://evil.com/?h=127.0.0.1', '', 'abc']) {
      expect(laMayNoiBo(u), isFalse, reason: u);
    }
  });
}
