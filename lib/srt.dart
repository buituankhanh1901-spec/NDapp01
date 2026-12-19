// 1.9.11: dựng tệp phụ đề .srt. Tách riêng để test.
//  - dich = true : bản ĐÃ DỊCH — đúng lời tiếng Việt đã dịch xong (câu chưa dịch thì bỏ)
//  - dich = false: bản GỐC — nguyên phụ đề của video
import 'trinh_phat.dart' show Cau;

String dungSrt(List<Cau> ds, String Function(int) vi, {required bool dich}) {
  String moc(int ms) {
    String h(int n, [int w = 2]) => n.toString().padLeft(w, '0');
    return '${h(ms ~/ 3600000)}:${h(ms ~/ 60000 % 60)}:${h(ms ~/ 1000 % 60)},${h(ms % 1000, 3)}';
  }

  final b = StringBuffer();
  var so = 0;
  for (var i = 0; i < ds.length; i++) {
    final chu = (dich ? vi(i) : ds[i].chu).trim();
    if (chu.isEmpty) continue;
    so++;
    b.write('$so\n${moc(ds[i].bd)} --> ${moc(ds[i].kt > ds[i].bd ? ds[i].kt : ds[i].bd + 2000)}\n$chu\n\n');
  }
  return b.toString();
}
