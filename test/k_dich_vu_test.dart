// 1.7.3: dịch vụ giao diện K (B5, B7, B8, B9, B11, C9, D).
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/k_dich_vu.dart';
import 'package:dich_song_ngu/kho_khoa.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('B7 tìm trong lời nói', () {
    test('không phân biệt dấu, hoa thường; tìm cả bản dịch', () {
      final goc = ['Rome began as a village', 'Augustus became emperor', 'Peace began'];
      final vi = ['La Mã bắt đầu là một ngôi làng', 'Augustus thành hoàng đế', 'Hoà bình bắt đầu'];
      expect(timTrongLoi(goc, vi, 'ROME'), [0]);
      expect(timTrongLoi(goc, vi, 'hoang de'), [1]);
      expect(timTrongLoi(goc, vi, 'began'), [0, 2]);
      expect(timTrongLoi(goc, vi, '   '), isEmpty);
      expect(timTrongLoi(goc, const [], 'peace'), [2]); // chưa có bản dịch vẫn tìm bản gốc
    });
    test('bỏ dấu đúng cả đ', () => expect(boDauK('Đường Sá ĐẸP'), 'duong sa dep'));
  });

  group('B5 mốc giờ trong mô tả', () {
    test('đọc m:ss và h:mm:ss, bỏ số không hợp lệ', () {
      final m = mocGio('0:00 Mở đầu\n12:05 Augustus\n1:02:03 Kết\n9:75 sai\n2026 năm');
      expect(m.map((x) => x.ms).toList(), [0, 725000, 3723000]);
      expect('0:00 Mở đầu'.substring(m.first.dau, m.first.dau + m.first.dai), '0:00');
    });
  });

  group('C9 giật tít', () {
    test('chữ hoa gần hết hoặc nhiều dấu chấm than', () {
      expect(laGiatTit('YOU WON\'T BELIEVE WHAT HAPPENED NEXT'), isTrue);
      expect(laGiatTit('Wow!!! amazing'), isTrue);
      expect(laGiatTit('Lịch sử Đế chế La Mã trong 20 phút'), isFalse);
      expect(laGiatTit('NASA'), isFalse); // ngắn, viết tắt
    });
  });

  group('B9 chương AI', () {
    test('đọc giây|tên, bỏ dòng sai, bỏ vượt độ dài, sắp theo giờ, không trùng', () {
      final c = AiK.docChuong('120|Cộng hoà\n0|Thành lập\nlinh tinh\n[300] - Suy tàn\n120|Trùng\n9999|Quá dài', 600000);
      expect(c.map((x) => x.ms).toList(), [0, 120000, 300000]);
      expect(c[1].ten, 'Cộng hoà');
    });
    test('lời nói gửi AI có mốc giây và không quá giới hạn', () {
      final s = AiK.loiCoMoc([for (var i = 0; i < 1000; i++) (ms: i * 1000, chu: 'câu số $i dài dài dài')], toiDa: 500);
      expect(s.length, lessThanOrEqualTo(500));
      expect(s.startsWith('[0] câu số 0'), isTrue);
    });
  });

  group('B8 AI chỉ chạy khi có khoá, lưu kết quả', () {
    setUp(() => KhoKhoa.quen());
    test('chưa có khoá → khongKhoa, không gọi AI', () async {
      SharedPreferences.setMockInitialValues({});
      var daGoi = false;
      AiK.goi = (_) async {
        daGoi = true;
        return {'kq': 'x'};
      };
      final r = await AiK.viet('tomTat', 'v1', 'Tên', [(ms: 0, chu: 'hello')]);
      expect(r.loi, 'khongKhoa');
      expect(daGoi, isFalse);
    });
    test('không có phụ đề → khongPhuDe', () async {
      SharedPreferences.setMockInitialValues({});
      expect((await AiK.viet('tomTat', 'v1', 'T', const [])).loi, 'khongPhuDe');
    });
    test('có khoá → gọi AI một lần, lưu theo video', () async {
      SharedPreferences.setMockInitialValues({'aiNhaCC': 'groq', 'aiKhoa_groq': 'k'});
      var lan = 0;
      Map<String, Object?>? ts;
      AiK.goi = (t) async {
        lan++;
        ts = t;
        return {'kq': '  Tóm tắt ngắn.  '};
      };
      final r = await AiK.viet('tomTat', 'v2', 'Tên', [(ms: 3000, chu: 'hello')]);
      expect(r.kq, 'Tóm tắt ngắn.');
      expect(lan, 1);
      expect('${ts!['nd']}', contains('[3] hello'));
      expect(await AiK.daLuu('tomTat', 'v2'), 'Tóm tắt ngắn.');
      expect(await AiK.daLuu('chuong', 'v2'), isNull);
    });
    test('AI lỗi → trả lỗi, không lưu', () async {
      SharedPreferences.setMockInitialValues({'aiNhaCC': 'groq', 'aiKhoa_groq': 'k'});
      AiK.goi = (_) async => {'loi': 'HTTP 429'};
      final r = await AiK.viet('tomTat', 'v3', 'T', [(ms: 0, chu: 'a')]);
      expect(r.loi, 'HTTP 429');
      expect(await AiK.daLuu('tomTat', 'v3'), isNull);
    });
  });

  group('B11 sổ từ', () {
    test('thêm không trùng (hoa thường), xoá', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await SoTuK.them((tu: 'Ruled', nghia: 'cai trị', cau: 'He ruled')), isTrue);
      expect(await SoTuK.them((tu: 'ruled', nghia: 'x', cau: '')), isFalse);
      expect((await SoTuK.doc()).length, 1);
      await SoTuK.xoa('RULED');
      expect(await SoTuK.doc(), isEmpty);
    });
    test('tách từ giữ nguyên chữ khi ghép lại', () {
      const s = "He's ruled, for 40 years!";
      final t = tachTu(s);
      expect(t.map((x) => x.chu).join(), s);
      expect(t.where((x) => x.laTu).map((x) => x.chu).toList(), ["He's", 'ruled', 'for', 'years']);
    });
  });

  group('D tải về', () {
    late List<Map> tienDo;
    late List<String> goi;
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      goi = [];
      tienDo = [];
      TaiVeK.ban.daTai = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async {
        goi.add(c.method);
        switch (c.method) {
          case 'taiBatDau':
            return {'ma': 't1'};
          case 'taiTienDo':
            return tienDo;
        }
        return null;
      });
    });
    test('tải xong → vào danh sách đã tải, lần sau báo đã có', () async {
      const v = VideoYt(id: 'abc', ten: 'Video A');
      expect(await TaiVeK.ban.batDau(v, 'video'), 'ok');
      tienDo = [
        {'ma': 't1', 'id': 'abc', 'loai': 'video', 'ten': 'Video A', 'pt': 100, 'xong': true, 'uri': 'content://x/1', 'byte': 5, 'moTa': '720p', 'loi': ''}
      ];
      await TaiVeK.ban.hoi();
      expect(TaiVeK.ban.daTai.single.uri, 'content://x/1');
      await TaiVeK.ban.hoi(); // hỏi lại không thêm trùng
      expect(TaiVeK.ban.daTai.length, 1);
      expect(await TaiVeK.ban.batDau(v, 'video'), 'daCo');
      expect(await TaiVeK.ban.batDau(v, 'amthanh'), 'ok'); // âm thanh là loại khác
    });
    test('lõi báo lỗi → trả nguyên lời lỗi', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(DongCo.kenh, (c) async => {'loi': 'Tải về cần Android 10 trở lên'});
      expect(await TaiVeK.ban.batDau(const VideoYt(id: 'q'), 'video'), 'Tải về cần Android 10 trở lên');
    });
  });

  test('B7b gõ có dấu chỉ khớp đúng dấu; không dấu khớp mọi dấu; đếm đủ mọi chỗ', () {
    expect(khopK('Tôi sợ số đông, sợ lắm', 'sợ'), [(4, 2), (16, 2)]);
    expect(khopK('Tôi sợ số đông', 'so').length, 2);
    expect(khopK('SỢ quá', 'sợ'), [(0, 2)]);
    final k = moiChoKhop(['fear and FEAR'], ['nỗi sợ'], 'fear');
    expect(k.map((x) => (x.cau, x.vi, x.dau)), [(0, false, 0), (0, false, 9)]);
    expect(timTrongLoi(['a', 'b'], ['sợ', 'số'], 'sợ'), [0]);
  });
}
