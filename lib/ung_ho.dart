import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'logo.dart';
import 'cam_on.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'chu.dart';
import 'dong_co.dart';
import 'hop_den.dart';

/// 1.6.11 — ỦNG HỘ (mockup "Ủng hộ" duyệt 29/11: chọn cách B + C).
///  U1 B: thẻ "Ủng hộ" trên màn chính, dưới ô Cách dịch.
///  U2 C: dịch xong một phiên ≥ 3 phút → lời nhắn nhẹ phía trên nút Bắt đầu; tối đa 1 lần / 7 ngày; có nút đóng.
///  U3 Trang Ủng hộ: mã QR MoMo + ZaloPay, nút "Lưu ảnh QR" (lưu vào thư viện ảnh để quét bằng chính máy này).
///  U4 Ảnh QR đặt tại assets/ung_ho/momo.png và assets/ung_ho/zalopay.png — chưa có ảnh thì hiện chữ "Chưa có mã".
const kQrMomo = 'assets/ung_ho/momo.png';
const kQrZalo = 'assets/ung_ho/zalopay.png';
const kPhienToiThieu = Duration(minutes: 3);
const kCachNhac = Duration(days: 7);

/// U2 (thuần, có test).
bool nenNhacUngHo({required int? lanCuoiMs, required int bayGioMs, required int phienMs}) =>
    phienMs >= kPhienToiThieu.inMilliseconds && (lanCuoiMs == null || bayGioMs - lanCuoiMs >= kCachNhac.inMilliseconds);

class UngHo {
  static const _khoa = 'ungHoLanNhac';

  /// Gọi khi người dùng bấm Dừng. Trả true nếu nên hiện lời nhắn (và ghi lại lần nhắc).
  static Future<bool> sauPhien(Duration phien) async {
    try {
      final p = await SharedPreferences.getInstance();
      final bay = DateTime.now().millisecondsSinceEpoch;
      if (!nenNhacUngHo(lanCuoiMs: p.getInt(_khoa), bayGioMs: bay, phienMs: phien.inMilliseconds)) return false;
      await p.setInt(_khoa, bay);
      HopDen.ghi('TT', 'Nhắc ủng hộ sau phiên ${phien.inMinutes} phút');
      return true;
    } catch (_) {
      return false;
    }
  }

  static void moTrang(BuildContext context, String tu) {
    HopDen.thaoTac('Mở Ủng hộ ($tu)');
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ManHinhUngHo()));
  }
}

Widget _tim(BuildContext c) => Icon(Icons.favorite_border, color: Theme.of(c).colorScheme.tertiary);

/// U1
class TheUngHo extends StatelessWidget {
  const TheUngHo({super.key});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      key: const Key('theUngHo'),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: cs.tertiary.withValues(alpha: 0.5))),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(children: [
          _tim(context),
          const SizedBox(width: 12),
          const Expanded(child: Text(Chu.ungHoLoiMoi, style: TextStyle(fontSize: 14.5, height: 1.4))),
          const SizedBox(width: 8),
          FilledButton.tonal(key: const Key('nutUngHoThe'), onPressed: () => UngHo.moTrang(context, 'thẻ'), child: const Text(Chu.ungHo)),
        ]),
      ),
    );
  }
}

/// U2
class NhacUngHo extends StatelessWidget {
  final Duration phien;
  final VoidCallback dong;
  const NhacUngHo({super.key, required this.phien, required this.dong});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      key: const Key('nhacUngHo'),
      padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
      decoration: BoxDecoration(
          color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(16), border: Border.all(color: cs.tertiary.withValues(alpha: 0.5))),
      child: Row(children: [
        Expanded(
            child: Text('${Chu.ungHoNhacDau}${phien.inMinutes}${Chu.ungHoNhacCuoi}', style: const TextStyle(fontSize: 14, height: 1.4))),
        FilledButton.tonal(
            key: const Key('nutUngHoNhac'),
            onPressed: () {
              dong();
              UngHo.moTrang(context, 'lời nhắn');
            },
            child: const Text(Chu.ungHo)),
        IconButton(key: const Key('dongNhacUngHo'), tooltip: Chu.dong, onPressed: dong, icon: const Icon(Icons.close)),
      ]),
    );
  }
}

/// U3
class ManHinhUngHo extends StatefulWidget {
  const ManHinhUngHo({super.key});
  @override
  State<ManHinhUngHo> createState() => _ManHinhUngHoState();
}

class _ManHinhUngHoState extends State<ManHinhUngHo> {
  Future<void> _luu(String ten, String asset) async {
    HopDen.thaoTac('Lưu ảnh QR $ten');
    String kq;
    try {
      final b = await rootBundle.load(asset);
      kq = await DongCo.kenh.invokeMethod<String>('luuAnh', {'ten': 'ung-ho-$ten.png', 'byte': b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes)}) ?? 'loi';
    } catch (e) {
      HopDen.loi('Lưu QR $ten: $e');
      kq = 'loi';
    }
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(kq == 'ok' ? Chu.daLuuQr : Chu.khongLuuQr)));
    if (kq == 'ok') moCamOn(context); // 1.6.13 CO1: lưu QR thành công → hoạt ảnh cảm ơn; CO2 lỗi thì không
  }

  Widget _the(String ten, String asset) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            Text(ten, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                color: Colors.white,
                width: 140,
                height: 140,
                alignment: Alignment.center,
                child: Image.asset(asset, key: Key('qr_$ten'), fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Text(Chu.chuaCoQr, textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF141416)))),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: Key('luu_$ten'),
              onPressed: () => _luu(ten.toLowerCase(), asset),
              icon: Icon(Icons.download_outlined, color: cs.primary),
              label: const Text(Chu.luuQr),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text(Chu.ungHo)),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            const Center(child: LogoVet(co: 112)),
            const SizedBox(height: 16),
            const Text(Chu.ungHoGioiThieu, style: TextStyle(fontSize: 15, height: 1.5)),
            const SizedBox(height: 16),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [_the('MoMo', kQrMomo), const SizedBox(width: 12), _the('ZaloPay', kQrZalo)]),
            const SizedBox(height: 16),
            Text(Chu.ungHoHuongDan, style: TextStyle(fontSize: 13.5, height: 1.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ]),
        ),
      );
}

/// 1.9.3 (mẫu A đã duyệt 17/12): nút Ủng hộ cam màu mỏ vẹt, tim đập nhẹ liên tục, ở đầu trang Video.
/// Máy hẹp (gon) chỉ còn hình tim tròn cam để không đè tên app.
class NutUngHoDap extends StatefulWidget {
  final bool gon;
  const NutUngHoDap({super.key, this.gon = false});
  static bool epDap = false;
  @override
  State<NutUngHoDap> createState() => _NutUngHoDapState();
}

class _NutUngHoDapState extends State<NutUngHoDap> with SingleTickerProviderStateMixin {
  /// Bài kiểm tra (FLUTTER_TEST) → tim đứng yên để pumpAndSettle không chờ mãi; bài chụp tim đập thì bật epDap.
  static bool get _dungYen => !NutUngHoDap.epDap && Platform.environment.containsKey('FLUTTER_TEST');
  static const _cam = Color(0xFFF08A3C);
  static const _chu = Color(0xFF2A1606); // trên cam ≈ 8:1
  late final AnimationController _ac = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  // nhịp tim: to – co – to – nghỉ
  late final Animation<double> _co = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.28), weight: 10),
    TweenSequenceItem(tween: Tween(begin: 1.28, end: 0.92), weight: 10),
    TweenSequenceItem(tween: Tween(begin: 0.92, end: 1.15), weight: 10),
    TweenSequenceItem(tween: Tween(begin: 1.15, end: 1.0), weight: 10),
    TweenSequenceItem(tween: ConstantTween(1.0), weight: 60),
  ]).animate(_ac);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final tat = _dungYen || (MediaQuery.maybeDisableAnimationsOf(context) ?? false); // máy tắt hiệu ứng → tim đứng yên
    if (tat) {
      _ac.stop();
    } else if (!_ac.isAnimating) {
      _ac.repeat();
    }
  }

  @override
  void dispose() {
    _ac.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tim = ScaleTransition(scale: _co, child: const Icon(Icons.favorite, color: _chu, size: 22));
    return Semantics(
      button: true,
      label: Chu.ungHo,
      child: Material(
        color: _cam,
        shape: const StadiumBorder(),
        child: InkWell(
          key: const Key('nutUngHoK'),
          customBorder: const StadiumBorder(),
          onTap: () => UngHo.moTrang(context, 'trang Video'),
          child: SizedBox(
            height: 40,
            width: widget.gon ? 40 : null,
            child: widget.gon
                ? Center(child: tim)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(10, 0, 14, 0),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      tim,
                      const SizedBox(width: 6),
                      const Text(Chu.ungHo, style: TextStyle(color: _chu, fontWeight: FontWeight.w800, fontSize: 15)),
                    ])),
          ),
        ),
      ),
    );
  }
}
