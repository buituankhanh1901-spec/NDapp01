// Phụ đề trượt cho kiểu B (1.6.6.3) — mockup đã duyệt 29/11.
//  PT1 câu dài chia thành từng đoạn trọn ý: theo dấu " | " AI chèn lúc dịch; chưa có thì chỉ tách ở dấu chấm/hỏi/than
//      (và dấu phẩy khi hai bên đều đủ dài). Không bao giờ cắt theo số chữ.
//  PT2 giờ của mỗi đoạn chia theo độ dài chữ trong câu, rồi bám vào mốc phụ đề gốc gần nhất (giờ thật của người nói)
//  PT3 dòng tiếng Anh dưới mỗi đoạn = các mẩu phụ đề gốc nói trong đúng khoảng giờ đó
//  PT4 đoạn đang nói to, vàng, có giờ; đoạn trước và sau nhỏ, xám. Đổi đoạn = cả cột trượt, co/giãn, không vẽ lại chữ
//  PT5 chữ tự co (26 → 16) cho vừa; vẫn không vừa thì thu cả khối (FittedBox) — không bao giờ cắt chữ
//  PT6 xuống dòng cân đối: thu hẹp bề ngang tới mức nhỏ nhất mà không thêm dòng → không còn chữ lẻ ở dòng cuối
//  PT7 chạm một đoạn → tua tới đó; giữ tay → bảng thao tác câu (lặp, lưu sổ tay…)
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'cau_hinh.dart';
import 'chu.dart';
import 'trinh_phat.dart';

class DoanHien {
  final int cau; // chỉ số câu trong bản dịch
  final int bd, kt;
  final String vi, en;
  final int thu, tong; // đoạn thứ mấy / bao nhiêu đoạn của câu
  const DoanHien({required this.cau, required this.bd, required this.kt, required this.vi, required this.en, this.thu = 0, this.tong = 1});
}

const _dai = 80; // ký tự: câu ngắn hơn thì để nguyên
const _ngan = 24; // vế ngắn hơn thì gộp với vế bên cạnh

/// PT1: tách một câu dịch thành các vế trọn ý.
List<String> tachVe(String vi) {
  final s = vi.trim();
  if (s.isEmpty) return const [];
  if (s.contains('|')) {
    final ds = s.split('|').map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
    return _gop(noiDo(ds));
  }
  if (s.length <= _dai) return [s];
  // chỉ tách ở cuối câu con: . ? ! ; …
  final ds = s.split(RegExp(r'(?<=[.?!;…])\s+')).where((x) => x.trim().isNotEmpty).toList();
  final kq = <String>[];
  for (final v in _gop(ds)) {
    kq.addAll(v.length > 110 ? _tachPhay(v) : [v]);
  }
  return kq;
}

/// 1.6.7.2: những từ chưa trọn nghĩa — vế kết thúc bằng chúng phải nối sang vế sau ("Tôi là một | người…").
const tuDo = {'là', 'một', 'của', 'và', 'những', 'các', 'cho', 'với', 'rằng', 'thì', 'mà', 'để', 'đã', 'đang', 'sẽ', 'rất', 'không', 'nhưng', 'hay', 'hoặc', 'vì', 'nếu', 'khi', 'như', 'này', 'người', 'cái', 'sự', 'việc', 'được', 'bị', 'có', 'ở', 'từ', 'về', 'trong', 'trên', 'dưới'};

bool _ketDo(String v) {
  final w = v.trim().split(RegExp(r'\s+')).last.toLowerCase();
  return !RegExp(r'[.?!,;:…"”)]$').hasMatch(w) && tuDo.contains(w);
}

List<String> noiDo(List<String> ds) {
  final kq = <String>[];
  for (var i = 0; i < ds.length; i++) {
    if (kq.isNotEmpty && _ketDo(kq.last)) {
      kq[kq.length - 1] = '${kq.last} ${ds[i]}';
    } else {
      kq.add(ds[i]);
    }
  }
  return kq;
}

/// Gộp vế quá ngắn vào vế kế (tránh đoạn chỉ một hai chữ).
List<String> _gop(List<String> ds) {
  final kq = <String>[];
  for (final v in ds) {
    if (kq.isNotEmpty && (kq.last.length < _ngan || v.length < _ngan) && kq.last.length + v.length < _dai + 20) {
      kq[kq.length - 1] = '${kq.last} $v';
    } else {
      kq.add(v);
    }
  }
  return kq;
}

/// Vế rất dài: tách ở dấu phẩy gần giữa nhất, chỉ khi hai bên đều từ 6 chữ trở lên.
List<String> _tachPhay(String v) {
  final tu = v.split(' ');
  var tot = -1;
  var lech = 1 << 30;
  for (var k = 5; k < tu.length - 6; k++) {
    if (!tu[k].endsWith(',')) continue;
    final d = ((k + 1) - tu.length / 2).abs().round();
    if (d < lech) {
      lech = d;
      tot = k;
    }
  }
  if (tot < 0) return [v];
  final a = tu.sublist(0, tot + 1).join(' '), b = tu.sublist(tot + 1).join(' ');
  return [...(a.length > 110 ? _tachPhay(a) : [a]), ...(b.length > 110 ? _tachPhay(b) : [b])];
}

/// PT2 + PT3: dựng danh sách đoạn hiện từ câu + bản dịch (còn dấu ngắt) + mẩu phụ đề gốc.
List<DoanHien> dungDoan(List<Cau> cau, List<String> ngat, List<Cau> goc) {
  final kq = <DoanHien>[];
  String enTrong(int bd, int kt) {
    if (goc.isEmpty) return '';
    var i = cauDangNoi(goc, bd);
    if (i < 0) i = 0;
    final b = StringBuffer();
    for (; i < goc.length && goc[i].bd < kt; i++) {
      final giua = (goc[i].bd + goc[i].kt) ~/ 2;                                  // 1.6.7.2: không lấy lẫn câu trước/sau
      if (giua < bd || giua >= kt) continue;
      b.write(b.isEmpty ? goc[i].chu : ' ${goc[i].chu}');
    }
    return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  int bam(int t, int bd, int kt) {
    // mốc phụ đề gốc gần nhất trong câu, lệch ≤ 1,5 giây
    if (goc.isEmpty) return t;
    final i = cauDangNoi(goc, t);
    var tot = t, lech = 1501;
    for (final j in [i, i + 1]) {
      if (j < 0 || j >= goc.length) continue;
      final m = goc[j].bd;
      if (m <= bd || m >= kt) continue;
      final d = (m - t).abs();
      if (d < lech) {
        lech = d;
        tot = m;
      }
    }
    return tot;
  }

  for (var c = 0; c < cau.length; c++) {
    final x = cau[c];
    final vi = c < ngat.length ? ngat[c] : '';
    final ve = vi.trim().isEmpty ? [x.chu] : tachVe(vi);
    if (ve.isEmpty) continue;
    if (ve.length == 1) {
      kq.add(DoanHien(cau: c, bd: x.bd, kt: x.kt, vi: ve.first, en: vi.trim().isEmpty ? '' : x.chu));
      continue;
    }
    final tong = ve.fold<int>(0, (a, v) => a + v.length);
    var luy = 0, bd = x.bd;
    for (var k = 0; k < ve.length; k++) {
      luy += ve[k].length;
      final kt = k == ve.length - 1 ? x.kt : bam(x.bd + ((x.kt - x.bd) * luy / tong).round(), x.bd, x.kt);
      final ktThat = math.max(kt, bd + 300);
      kq.add(DoanHien(cau: c, bd: bd, kt: ktThat, vi: ve[k], en: enTrong(bd, ktThat), thu: k, tong: ve.length));
      bd = ktThat;
    }
  }
  return kq;
}

/// Đoạn đang nói ở giờ ms (trước đoạn đầu → 0).
int doanDangNoi(List<DoanHien> ds, int ms) {
  if (ds.isEmpty) return -1;
  var lo = 0, hi = ds.length - 1;
  if (ms < ds.first.bd) return 0;
  while (lo < hi) {
    final g = (lo + hi + 1) >> 1;
    if (ds[g].bd <= ms) {
      lo = g;
    } else {
      hi = g - 1;
    }
  }
  return lo;
}

String _gio(int ms) {
  final s = ms ~/ 1000;
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, g = s % 60;
  String d(int x) => x.toString().padLeft(2, '0');
  return h > 0 ? '$h:${d(m)}:${d(g)}' : '${d(m)}:${d(g)}';
}

class MauTruot {
  static const vang = MauRap.phuDe;
  static const xam = Color(0xFF9A9CA5); // câu trước/sau: 6,9:1 trên nền rạp
  static const en = Color(0xFFB0B2BA);
}

class PhuDeTruot extends StatefulWidget {
  final List<DoanHien> ds;
  final int ms;
  final bool hienGoc;
  final bool dangLong; // 1.6.7: giọng lồng tiếng đang đọc → loa nhỏ cạnh giờ
  final void Function(DoanHien d) bamDoan;
  final void Function(DoanHien d)? giuDoan;
  const PhuDeTruot({super.key, required this.ds, required this.ms, required this.bamDoan, this.giuDoan, this.hienGoc = true, this.dangLong = false});
  @override
  State<PhuDeTruot> createState() => _PhuDeTruotState();
}

class _PhuDeTruotState extends State<PhuDeTruot> {
  static const _nho = 0.62, _khe = 16.0, _le = 18.0;
  static const _nay = Cubic(.34, 1.18, .5, 1); // dừng có độ nảy nhẹ (chuyển động có trọng lượng)
  static const _lau = Duration(milliseconds: 550);
  final _do = <String, ({double co, double rong, double cao})>{};
  double _rongCu = 0;

  /// PT5 + PT6: cỡ chữ, bề ngang cân đối, chiều cao của một đoạn khi nó là đoạn đang nói.
  ({double co, double rong, double cao}) _doDoan(DoanHien d, double rong, double caoToiDa) {
    final khoa = '${d.bd}|${d.vi}|${widget.hienGoc}';
    final c = _do[khoa];
    if (c != null) return c;
    double caoVi(double co, double w) => _ve(d.vi, co, w).height;
    double caoEn(double co) => widget.hienGoc && d.en.isNotEmpty ? _ve(d.en, (co * 0.6).clamp(13.0, 16.0), rong, dam: false).height + 6 : 0;
    var co = 26.0;
    while (co > 16 && 22 + caoVi(co, rong) + caoEn(co) > caoToiDa) {
      co -= 1;
    }
    // bề ngang nhỏ nhất mà không thêm dòng
    final dong = _ve(d.vi, co, rong).computeLineMetrics().length;
    var w = rong;
    if (dong > 1) {
      var lo = rong * 0.5, hi = rong;
      for (var k = 0; k < 8; k++) {
        final g = (lo + hi) / 2;
        if (_ve(d.vi, co, g).computeLineMetrics().length > dong) {
          lo = g;
        } else {
          hi = g;
        }
      }
      w = hi + 2;
    }
    final kq = (co: co, rong: w, cao: 22 + caoVi(co, w) + caoEn(co));
    _do[khoa] = kq;
    return kq;
  }

  /// Câu trước/sau chỉ hiện khi nằm trọn trong khung (không hiện nửa câu bị cắt mép).
  bool _vuaKhung(double tam, double cao, double khung) => tam - cao / 2 >= 0 && tam + cao / 2 <= khung;

  TextPainter _ve(String s, double co, double w, {bool dam = true}) => TextPainter(
        text: TextSpan(text: s, style: DefaultTextStyle.of(context).style.merge(TextStyle(fontSize: co, height: 1.38, fontWeight: dam ? FontWeight.w600 : FontWeight.w400))),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: w);

  @override
  Widget build(BuildContext context) {
    final ds = widget.ds;
    if (ds.isEmpty) return const SizedBox.shrink();
    final k = doanDangNoi(ds, widget.ms);
    return LayoutBuilder(builder: (context, hop) {
      final rong = hop.maxWidth - _le * 2, cao = hop.maxHeight;
      if (rong != _rongCu) {
        _do.clear();
        _rongCu = rong;
      }
      final caoToiDa = cao * 0.62;
      final tu = math.max(0, k - 2), den = math.min(ds.length - 1, k + 2);
      final doK = <int, ({double co, double rong, double cao})>{for (var j = tu; j <= den; j++) j: _doDoan(ds[j], rong, caoToiDa)};
      // vị trí tâm của từng đoạn (đoạn đang nói ở 44% chiều cao)
      final tam = <int, double>{k: cao * 0.44};
      var y = cao * 0.44 - math.min(doK[k]!.cao, caoToiDa) / 2;
      for (var j = k - 1; j >= tu; j--) {
        final h = doK[j]!.cao * _nho;
        y -= _khe + h / 2;
        tam[j] = y;
        y -= h / 2;
      }
      y = cao * 0.44 + math.min(doK[k]!.cao, caoToiDa) / 2;
      for (var j = k + 1; j <= den; j++) {
        final h = doK[j]!.cao * _nho;
        y += _khe + h / 2;
        tam[j] = y;
        y += h / 2;
      }
      return ClipRect(
        child: Stack(children: [
          for (var j = tu; j <= den; j++)
            AnimatedPositioned(
              key: ValueKey('doan_${ds[j].bd}'),
              duration: _lau,
              curve: _nay,
              left: _le,
              right: _le,
              top: tam[j]! - math.min(doK[j]!.cao, caoToiDa) / 2,
              height: math.min(doK[j]!.cao, caoToiDa),
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 400),
                opacity: (j - k).abs() <= 1 && _vuaKhung(tam[j]!, math.min(doK[j]!.cao, caoToiDa) * (j == k ? 1 : _nho), cao) ? 1 : 0,
                child: AnimatedScale(
                  duration: _lau,
                  curve: _nay,
                  scale: j == k ? 1 : _nho,
                  child: Semantics( // 1.6.14 Q9: TalkBack: "câu phụ đề, bấm để tua tới"
                    button: true,
                    hint: Chu.nhanTuaToiCau,
                    onTap: () => widget.bamDoan(ds[j]),
                    child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => widget.bamDoan(ds[j]),
                    onLongPress: widget.giuDoan == null ? null : () => widget.giuDoan!(ds[j]),
                    child: FittedBox(
                      fit: BoxFit.scaleDown, // PT5: chốt cuối — thu cả khối, không cắt chữ
                      child: SizedBox(width: rong, child: _doan(ds[j], doK[j]!, j == k)),
                    ),
                  ),
                  ),
                ),
              ),
            ),
        ]),
      );
    });
  }

  Widget _doan(DoanHien d, ({double co, double rong, double cao}) m, bool dang) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      AnimatedOpacity(
        duration: const Duration(milliseconds: 300),
        opacity: dang ? 1 : 0,
        child: SizedBox(
          height: 22,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (dang && widget.dangLong) const Padding(padding: EdgeInsets.only(right: 4), child: Icon(Icons.volume_up, key: Key('loaDangDoc'), size: 14, color: MauTruot.vang)),
            Text(_gio(d.bd), key: dang ? const Key('gioDoan') : null, style: const TextStyle(fontSize: 13, color: MauTruot.en, fontFeatures: [FontFeature.tabularFigures()])),
            if (d.tong > 1) ...[
              const SizedBox(width: 8),
              for (var t = 0; t < d.tong; t++)
                Container(
                    width: 14, height: 3, margin: const EdgeInsets.symmetric(horizontal: 2), decoration: BoxDecoration(color: t <= d.thu ? MauTruot.vang : MauRap.vien, borderRadius: BorderRadius.circular(2))),
            ],
          ]),
        ),
      ),
      SizedBox(
        width: m.rong,
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 400),
          style: DefaultTextStyle.of(context).style.merge(TextStyle(fontSize: m.co, height: 1.38, fontWeight: FontWeight.w600, color: dang ? MauTruot.vang : MauTruot.xam)),
          child: Text(d.vi, key: dang ? const Key('doanDangNoi') : null, textAlign: TextAlign.center),
        ),
      ),
      if (widget.hienGoc && d.en.isNotEmpty)
        AnimatedOpacity(
          duration: const Duration(milliseconds: 300),
          opacity: dang ? 1 : 0,
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(d.en, textAlign: TextAlign.center, style: TextStyle(fontSize: (m.co * 0.6).clamp(13.0, 16.0), height: 1.38, color: MauTruot.en)),
          ),
        ),
    ]);
  }
}
