// 1.6.13: hoạt ảnh cảm ơn — chạy khi lưu ảnh QR ủng hộ thành công.
//  Ảnh "cảm ơn" đập vào màn hình (nén, rung, cả màn giật nhẹ), tia vàng 4 góc, ruy băng bắn từ 2 góc dưới,
//  tiếng cảm ơn (1.7.4: file mp3 người dùng gửi, thay tiếng vỗ tay cũ; Kotlin phát, theo âm lượng nhạc). Dòng chữ + nút Đóng hiện sau cùng.
//  CO1 lưu QR thành công → mở; CO2 lưu lỗi → không mở (ở ung_ho.dart)
//  CO3 bấm Đóng hoặc nút Quay lại → tắt tiếng, đóng
//  CO4 thiếu ảnh / thiếu tiếng / lỗi kênh → vẫn chạy phần còn lại, không văng
//  CO5 đang mở mà gọi lần nữa → bỏ qua (không chồng 2 lớp)
//  CO7 né tai thỏ và thanh điều hướng (SafeArea)
//  CO8 lồng tiếng/nhạc đang phát được hạ nhỏ trong lúc vỗ tay; cuộc gọi đến → tắt vỗ tay (Kotlin)
//  CO9 khoá màn hình / ra nền → tắt tiếng (Kotlin onStop)
//  CO10 đóng ngay lúc đang nạp tiếng → không kêu sót (Dart kiểm mounted + Kotlin đếm lượt)
//  Chữ: chỉ cảm ơn + chỉ bước tiếp theo, không nói "đã ủng hộ" vì mới lưu ảnh (Grok soát)
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'chu.dart';
import 'dong_co.dart';
import 'hop_den.dart';

const kAnhCamOn = 'assets/ung_ho/cam_on.jpg';
const kTiengCamOn = 'assets/ung_ho/tieng_cam_on.mp3'; // 1.7.4: phát ngay khi hoạt ảnh hiện
const kThoiLuongCamOn = Duration(milliseconds: 3200);

bool _dangMo = false;

/// Chỉ cho test: mỗi test dựng app mới, bỏ cờ của test trước.
void datLaiCamOn() => _dangMo = false;

/// CO1/CO5: mở hoạt ảnh cảm ơn. Trả về khi người dùng đóng.
Future<void> moCamOn(BuildContext context) async {
  if (_dangMo) return;
  _dangMo = true;
  HopDen.thaoTac('Mở hoạt ảnh cảm ơn');
  try {
    await Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (_, __, ___) => const HoatAnhCamOn(),
      transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c),
    ));
  } finally {
    _dangMo = false;
    _tatTieng();
  }
}

/// CO10: [conSong] = false thì không phát nữa (người dùng đã đóng trong lúc đang nạp tiếng).
Future<void> _phatTieng(bool Function() conSong) async {
  try {
    final b = await rootBundle.load(kTiengCamOn);
    if (!conSong()) return;
    final kq = await DongCo.kenh.invokeMethod<String>('phatAm', {'byte': b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes)});
    HopDen.ghi('TT', 'Cảm ơn: tiếng $kq');
    if (!conSong()) _tatTieng();
  } catch (e) {
    HopDen.ghi('TT', 'Cảm ơn: không phát được tiếng ($e)'); // CO4
  }
}

void _tatTieng() {
  DongCo.kenh.invokeMethod<bool>('dungAm').catchError((_) => false);
}

/// Nội suy tuyến tính theo các mốc (t trong 0..1, mốc tăng dần).
double noiSuy(double t, List<double> moc, List<double> gt) {
  if (t <= moc.first) return gt.first;
  for (var i = 1; i < moc.length; i++) {
    if (t <= moc[i]) {
      final u = Curves.easeInOut.transform((t - moc[i - 1]) / (moc[i] - moc[i - 1]));
      return gt[i - 1] + (gt[i] - gt[i - 1]) * u;
    }
  }
  return gt.last;
}

class HoatAnhCamOn extends StatefulWidget {
  const HoatAnhCamOn({super.key});
  @override
  State<HoatAnhCamOn> createState() => _HoatAnhCamOnState();
}

class _HoatAnhCamOnState extends State<HoatAnhCamOn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: kThoiLuongCamOn)..forward();
  late final List<_RuyBang> _rb = _RuyBang.tao(26, math.Random(11));

  @override
  void initState() {
    super.initState();
    _phatTieng(() => mounted);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double get _ms => _c.value * kThoiLuongCamOn.inMilliseconds;

  /// Ảnh đập xuống: 150 → 1050 ms.
  Matrix4 _bienAnh() {
    final t = ((_ms - 150) / 900).clamp(0.0, 1.0);
    const m = [0.0, .35, .48, .58, .66, .74, .82, 1.0];
    final s = noiSuy(t, m, [2.4, .94, 1.04, 1, 1, 1, 1, 1]);
    final r = noiSuy(t, m, [-8, 2, -1, 0, 0, 0, 0, 0]) * math.pi / 180;
    final x = noiSuy(t, m, [0, 0, 0, -7, 6, -4, 2, 0]);
    return Matrix4.identity()
      ..translateByDouble(x, 0, 0, 1)
      ..rotateZ(r)
      ..scaleByDouble(s, s, 1, 1);
  }

  /// Cả màn giật nhẹ lúc ảnh chạm: 450 → 800 ms.
  Offset _giat() {
    final t = (_ms - 450) / 350;
    if (t <= 0 || t >= 1) return Offset.zero;
    return Offset(2 * math.sin(t * math.pi * 6), -2 * math.cos(t * math.pi * 6)) * (1 - t);
  }

  double _hien(double tuMs, double dai) => ((_ms - tuMs) / dai).clamp(0.0, 1.0);

  void _dong() {
    HopDen.thaoTac('Đóng hoạt ảnh cảm ơn');
    _tatTieng();
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final rong = math.min(MediaQuery.sizeOf(context).width - 32, 480.0);
    return PopScope(
      onPopInvokedWithResult: (_, __) => _tatTieng(), // CO3 nút Quay lại
      child: Material(
        key: const Key('camOn'),
        type: MaterialType.transparency,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final anh = _hien(150, 315); // hiện dần trong 35% đầu của cú đập
            final chu = Curves.easeOutBack.transform(_hien(1000, 450));
            final nut = _hien(1300, 350);
            return Transform.translate(
              offset: _giat(),
              child: Stack(fit: StackFit.expand, children: [
                ColoredBox(color: Colors.black.withValues(alpha: .72 * _hien(0, 250))),
                CustomPaint(painter: _VeRuyBang(_rb, _ms)),
                SafeArea(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        SizedBox(
                          width: rong,
                          child: Stack(clipBehavior: Clip.none, children: [
                            Opacity(
                              opacity: anh,
                              child: Transform(
                                alignment: Alignment.center,
                                transform: _bienAnh(),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: Image.asset(kAnhCamOn, key: const Key('anhCamOn'), width: rong, fit: BoxFit.fitWidth,
                                      errorBuilder: (_, __, ___) => SizedBox(width: rong, height: rong * .66)), // CO4
                                ),
                              ),
                            ),
                            Positioned.fill(child: CustomPaint(painter: _VeTia(_ms))),
                          ]),
                        ),
                        const SizedBox(height: 28),
                        Opacity(
                          opacity: chu.clamp(0.0, 1.0),
                          child: Transform.translate(
                            offset: Offset(0, 14 * (1 - chu)),
                            child: const Column(children: [
                              Text(Chu.camOnUngHo, textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Color(0xFFF2F2F4))),
                              SizedBox(height: 8),
                              Padding(
                                padding: EdgeInsets.symmetric(horizontal: 32),
                                child: Text(Chu.camOnHuongDan, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.45, color: Color(0xFFD5D6DB))),
                              ),
                            ]),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Opacity(
                          opacity: nut,
                          child: FilledButton(
                            key: const Key('dongCamOn'),
                            style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFE7E7EA), foregroundColor: const Color(0xFF141416), minimumSize: const Size(140, 48)),
                            onPressed: _dong,
                            child: const Text(Chu.dong, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ),
              ]),
            );
          },
        ),
      ),
    );
  }
}

/// Tia vàng bắn ra từ 4 góc ảnh lúc chạm: 450 → 1150 ms.
class _VeTia extends CustomPainter {
  final double ms;
  _VeTia(this.ms);
  @override
  void paint(Canvas c, Size s) {
    final t = (ms - 450) / 700;
    if (t <= 0 || t >= 1) return;
    final p = Paint()
      ..color = const Color(0xFFFFD54A).withValues(alpha: 1 - t)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final xa = Curves.easeOut.transform(t) * 70;
    final goc = [Offset(26, 0), Offset(s.width - 26, 0), Offset(26, s.height), Offset(s.width - 26, s.height)];
    for (var i = 0; i < 4; i++) {
      final len = i < 2 ? -1.0 : 1.0;
      for (var k = -1; k <= 1; k++) {
        final a = (len < 0 ? -math.pi / 2 : math.pi / 2) + k * .6;
        final o = goc[i] + Offset(math.cos(a), math.sin(a)) * xa;
        final r = 7 * (.4 + .8 * t);
        c.save();
        c.translate(o.dx, o.dy);
        c.rotate(t * math.pi / 2);
        c.drawLine(Offset(-r, 0), Offset(r, 0), p);
        c.drawLine(Offset(0, -r), Offset(0, r), p);
        c.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_VeTia o) => o.ms != ms;
}

class _RuyBang {
  final bool trai;
  final double x1, y1, r0, r1, batDau, dai;
  final Color mau;
  _RuyBang(this.trai, this.x1, this.y1, this.r0, this.r1, this.batDau, this.dai, this.mau);

  static const _mau = [Color(0xFFFF4D73), Color(0xFFFFD54A), Color(0xFF4F8CFF), Color(0xFF2FD18B), Color(0xFFB57CFF), Color(0xFFFF8A3D)];
  static List<_RuyBang> tao(int n, math.Random r) => [
        for (var i = 0; i < n; i++)
          _RuyBang(i.isEven, r.nextDouble(), r.nextDouble(), (r.nextDouble() - .5) * 1.4, (r.nextDouble() - .5) * 6.3, 420 + r.nextDouble() * 250,
              1800 + r.nextDouble() * 500, _mau[r.nextInt(_mau.length)]), // rơi hết trước 3 s để chữ cuối cùng không bị ruy băng đè
      ];
}

/// Ruy băng: bắn từ 2 góc dưới lên trời rồi lật lượn rơi xuống, mờ dần.
class _VeRuyBang extends CustomPainter {
  final List<_RuyBang> ds;
  final double ms;
  _VeRuyBang(this.ds, this.ms);

  @override
  void paint(Canvas c, Size s) {
    for (final b in ds) {
      final t = (ms - b.batDau) / b.dai;
      if (t <= 0 || t >= 1) continue;
      final x0 = b.trai ? s.width * .03 : s.width * .97;
      final xd = b.trai ? s.width * (.06 + .5 * b.x1) : s.width * (.44 + .5 * b.x1);
      final yd = s.height * (.02 + .22 * b.y1);
      double x, y;
      if (t < .3) {
        final u = Curves.easeOut.transform(t / .3);
        x = x0 + (xd - x0) * u;
        y = s.height + 40 + (yd - s.height - 40) * u;
      } else {
        final u = (t - .3) / .7;
        x = xd + 18 * math.sin(u * math.pi * 3);
        y = yd + u * s.height * .65;
      }
      final goc = b.r0 + (b.r1 - b.r0) * t + (t > .3 ? (t - .3) * 2 * math.pi : 0);
      final lat = math.cos(t * math.pi * 6); // lật mặt ruy băng
      final p = Paint()
        ..color = b.mau.withValues(alpha: t > .8 ? (1 - t) / .2 : 1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round;
      c.save();
      c.translate(x, y);
      c.rotate(goc);
      c.scale(lat, 1);
      final path = Path()
        ..moveTo(0, -30)
        ..cubicTo(7, -22, -7, -12, 0, -4)
        ..cubicTo(7, 4, -7, 14, 0, 22)
        ..cubicTo(4, 26, 0, 30, 0, 30);
      c.drawPath(path, p);
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_VeRuyBang o) => o.ms != ms;
}
