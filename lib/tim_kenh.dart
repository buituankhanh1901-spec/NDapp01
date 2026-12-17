// 1.9.4 TÌM TRONG KÊNH ĐÃ THEO DÕI — mẫu C đã duyệt: https://claude.ai/artifact/BWvDQA7vCBCxxXtg2hqahk
// Bài kiểm tra: test/tim_kenh_test.dart.
//
// LỖI DỰ KIẾN:
//  TK1 gõ không dấu vẫn ra ("lieu trai" khớp "Liêu Trai"); mọi từ trong ô tìm đều phải có trong tên video
//  TK2 nguồn: video mới của từng kênh (trang đầu) + kết quả tìm chung của YouTube chỉ giữ video thuộc kênh đã chọn
//  TK3 một kênh lỗi mạng / quá 15 giây → bỏ kênh đó, kênh khác vẫn ra
//  TK4 ngôn ngữ đoán theo chữ trong tên GỐC (trước khi dịch tên): có dấu tiếng Việt → Việt; chữ Hán → Trung;
//      Hangul → Hàn; Kana → Nhật; còn lại chữ Latinh → Anh
//  TK5 trùng video (cùng mã) chỉ giữ một
import 'dart:async';
import 'hop_den.dart';
import 'youtube.dart';

/// Mã ngôn ngữ đoán từ tên video (TK4). '' = không đoán được.
String doanNgonNgu(String ten) {
  if (RegExp(r'[\u3040-\u30ff]').hasMatch(ten)) return 'ja';
  if (RegExp(r'[\uac00-\ud7af\u1100-\u11ff]').hasMatch(ten)) return 'ko';
  if (RegExp(r'[\u4e00-\u9fff]').hasMatch(ten)) return 'zh';
  if (RegExp(r'[đĐăĂâÂêÊôÔơƠưƯ]|[àáạảãầấậẩẫằắặẳẵèéẹẻẽềếệểễìíịỉĩòóọỏõồốộổỗờớợởỡùúụủũừứựửữỳýỵỷỹ]', caseSensitive: false).hasMatch(ten)) return 'vi';
  if (RegExp(r'[a-zA-Z]').hasMatch(ten)) return 'en';
  return '';
}

/// Bỏ dấu, chữ thường, gộp khoảng trắng (TK1).
String boDau(String s) {
  const co = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
  const khong = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final c = String.fromCharCode(r);
    final i = co.indexOf(c);
    b.write(i >= 0 ? khong[i] : c);
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

bool khopTu(String ten, String q) {
  final t = boDau(ten);
  return boDau(q).split(' ').where((w) => w.isNotEmpty).every(t.contains);
}

/// Phần cuối đường dẫn kênh (UCxxx hoặc @ten) để so hai kiểu đường dẫn.
String _maKenh(String url) {
  final u = url.split('?').first.replaceAll(RegExp(r'/+$'), '');
  return u.substring(u.lastIndexOf('/') + 1).toLowerCase();
}

bool thuocKenh(VideoYt v, List<KenhYt> kenh) {
  final ma = _maKenh(v.kenhUrl);
  final ten = boDau(v.kenh);
  return kenh.any((k) => (ma.isNotEmpty && _maKenh(k.url) == ma) || (ten.isNotEmpty && boDau(k.ten) == ten));
}

/// Kết quả kèm ngôn ngữ đoán từ tên gốc.
typedef MucTimKenh = ({VideoYt v, String nn});

class TimKenh {
  /// Thay được trong bài kiểm tra.
  static Future<List<VideoYt>> Function(String url) layKenh = (url) async {
    final r = await NguonThem.kenh(url);
    return ((r?['muc'] as List?) ?? const []).map((m) => VideoYt.tuMap(m as Map)).toList();
  };
  static Future<List<VideoYt>> Function(String q) timChung = (q) async => (await NguonYt.tim(q)).ds;

  static final _nho = <String, List<VideoYt>>{}; // trang đầu của kênh, nhớ trong lúc mở app

  /// Video trong [kenh] khớp [q] (q rỗng = mọi video mới của các kênh đó).
  static Future<List<MucTimKenh>> tim(String q, List<KenhYt> kenh) async {
    final t0 = DateTime.now();
    final dsKenh = kenh.take(30).toList();
    final viec = <Future<List<VideoYt>>>[
      for (final k in dsKenh)
        (_nho[k.url] != null
                ? Future.value(_nho[k.url]!)
                : layKenh(k.url).then((d) {
                    if (d.isNotEmpty) _nho[k.url] = d;
                    return d;
                  }))
            .timeout(const Duration(seconds: 15))
            .catchError((Object e) {
          HopDen.loi('Tìm trong kênh ${k.ten}: ${e is TimeoutException ? 'quá 15 giây' : e}'); // TK3
          return <VideoYt>[];
        }),
      if (q.trim().isNotEmpty)
        timChung(q).timeout(const Duration(seconds: 15)).then((d) => d.where((v) => thuocKenh(v, dsKenh)).toList()).catchError((Object e) {
          HopDen.loi('Tìm trong kênh (tìm chung): $e');
          return <VideoYt>[];
        }),
    ];
    final kq = await Future.wait(viec);
    final daCo = <String>{};
    final ra = <MucTimKenh>[];
    // kết quả tìm chung (đúng thứ tự liên quan) đứng trước, rồi tới video mới của từng kênh
    final coQ = q.trim().isNotEmpty;
    for (final (i, d) in [if (coQ) (-1, kq.last), for (var i = 0; i < dsKenh.length; i++) (i, kq[i])]) {
      for (final v in d) {
        if (v.ngan) continue; // bỏ Shorts
        if (coQ && i >= 0 && !khopTu(v.ten, q)) continue; // YouTube đã tự xếp theo liên quan; danh sách kênh thì phải khớp chữ
        if (!daCo.add(v.id)) continue; // TK5
        ra.add((v: v, nn: doanNgonNgu(v.ten)));
      }
    }
    HopDen.ghi('TT', 'Tìm trong ${dsKenh.length} kênh: ${ra.length} video sau ${DateTime.now().difference(t0).inMilliseconds}ms');
    return ra;
  }

  static void xoaNho() => _nho.clear();
}
