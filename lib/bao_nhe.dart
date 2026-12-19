// THÔNG BÁO NHẸ (1.9.8) — thay cho mọi SnackBar trong app.
// Một viên nhỏ ở mép dưới, nằm ngay trên thanh thẻ / thanh phát nhỏ / bàn phím (không che nút trên khung video), tự ẩn.
//
// LỖI DỰ KIẾN (bài kiểm tra: test/bao_nhe_test.dart, mã BN…):
//  BN1 mỗi lúc một thông báo: thông báo mới thay ngay thông báo cũ
//  BN2 có nút (Hoàn tác, Xem) → bấm nút làm việc đó rồi ẩn; chỗ không phải nút để chạm XUYÊN QUA (không chặn danh sách, nút bên dưới)
//  BN3 không có Overlay (màn đã đóng) → bỏ qua, không văng
//  BN4 màn bị huỷ khi thông báo đang hiện → huỷ hẹn giờ, không giữ tham chiếu cũ
import 'dart:async';
import 'package:flutter/material.dart';
import 'cau_hinh.dart';
import 'chu.dart';
import 'thanh_phat_nho.dart';

/// Màu của viên thông báo (sửa màu chỉ sửa ở đây).
class MauBao {
  static const nen = Color(0xF2232428); // than chì, gần đục
  static const vien = Color(0x1AFFFFFF); // viền mảnh
  static const chu = Color(0xFFECECEF); // 13,9:1 trên nền
  static const nut = Mau.nhan; // tím logo, 6,1:1 trên nền
}

class BaoNhe {
  static OverlayEntry? _dang;
  static const ngan = Duration(milliseconds: 2400);
  static const coNut = Duration(seconds: 5);

  /// Ẩn ngay thông báo đang hiện (nếu có).
  static void an() {
    final e = _dang;
    _dang = null;
    if (e != null && e.mounted) e.remove();
  }

  static bool get dangHien => _dang != null;
}

/// Hiện một thông báo nhẹ. [nut] + [bamNut]: một nút chữ (Hoàn tác, Xem…). [dau]: hình nhỏ bên trái. [cuoi]: nút biểu tượng thêm bên phải.
void baoNhe(BuildContext context, String chu, {String? nut, VoidCallback? bamNut, Widget? dau, Widget? cuoi, Duration? lau, Key? key, Key? khoaNut}) {
  final o = Overlay.maybeOf(context, rootOverlay: true);
  if (o == null) return; // BN3
  BaoNhe.an(); // BN1
  late final OverlayEntry e;
  e = OverlayEntry(
    builder: (_) => _VienBao(
      key: key,
      chu: chu,
      nut: nut,
      bamNut: bamNut,
      dau: dau,
      cuoi: cuoi,
      khoaNut: khoaNut,
      lau: lau ?? (nut != null ? BaoNhe.coNut : BaoNhe.ngan),
      xong: () {
        if (BaoNhe._dang == e) BaoNhe.an();
      },
      huy: () {
        if (BaoNhe._dang == e) BaoNhe._dang = null; // BN4
      },
    ),
  );
  BaoNhe._dang = e;
  o.insert(e);
}

class _VienBao extends StatefulWidget {
  const _VienBao({super.key, required this.chu, this.nut, this.bamNut, this.dau, this.cuoi, this.khoaNut, required this.lau, required this.xong, required this.huy});
  final String chu;
  final String? nut;
  final VoidCallback? bamNut;
  final Widget? dau;
  final Widget? cuoi;
  final Key? khoaNut;
  final Duration lau;
  final VoidCallback xong;
  final VoidCallback huy;

  @override
  State<_VienBao> createState() => _VienBaoState();
}

class _VienBaoState extends State<_VienBao> with SingleTickerProviderStateMixin {
  late final AnimationController _ac = AnimationController(vsync: this, duration: const Duration(milliseconds: 220), reverseDuration: const Duration(milliseconds: 160));
  late final Animation<double> _cong = CurvedAnimation(parent: _ac, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
  Timer? _hen;
  bool _dangRa = false;

  @override
  void initState() {
    super.initState();
    _ac.forward();
    _hen = Timer(widget.lau, _ra);
  }

  void _ra() {
    if (_dangRa || !mounted) return;
    _dangRa = true;
    _hen?.cancel();
    _ac.reverse().whenComplete(() {
      if (mounted) widget.xong();
    });
  }

  @override
  void dispose() {
    _hen?.cancel();
    _ac.dispose();
    widget.huy();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final rong = (mq.size.width - 32).clamp(0.0, 440.0);
    // nền là lớp riêng không nhận chạm (BN2): chỉ nút nhận chạm, chỗ còn lại xuyên qua
    final vien = Stack(children: [
      const Positioned.fill(
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: MauBao.nen,
              borderRadius: BorderRadius.all(Radius.circular(20)),
              border: Border.fromBorderSide(BorderSide(color: MauBao.vien, width: 0.5)),
              boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 12, offset: Offset(0, 4))],
            ),
          ),
        ),
      ),
      Container(
        constraints: BoxConstraints(maxWidth: rong, minHeight: 40),
        padding: EdgeInsets.fromLTRB(widget.dau != null ? 6 : 16, 6, widget.nut != null || widget.cuoi != null ? 4 : 16, 6),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (widget.dau != null) ...[IgnorePointer(child: ClipRRect(borderRadius: BorderRadius.circular(14), child: widget.dau!)), const SizedBox(width: 10)],
          Flexible(
            child: IgnorePointer(
                child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(widget.chu,
                  maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: MauBao.chu, fontSize: 13.5, height: 1.3, fontWeight: FontWeight.w500, letterSpacing: 0.1)),
            )),
          ),
          if (widget.nut != null) ...[
            const SizedBox(width: 6),
            Material(
                type: MaterialType.transparency,
                child: TextButton(
                  key: widget.khoaNut,
                  style: TextButton.styleFrom(
                      foregroundColor: MauBao.nut,
                      minimumSize: const Size(48, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: const StadiumBorder(),
                      textStyle: (Theme.of(context).textTheme.labelLarge ?? const TextStyle()).copyWith(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  onPressed: () {
                    widget.bamNut?.call();
                    _ra();
                  },
                  child: Text(widget.nut!),
                )),
          ],
          if (widget.cuoi != null) Material(type: MaterialType.transparency, child: widget.cuoi!),
        ]),
      ),
    ]);
    final duoi = (mq.viewInsets.bottom > mq.padding.bottom ? mq.viewInsets.bottom : mq.padding.bottom) + ThanhPhatNho.chiemDuoi + 12;
    return Positioned(
      bottom: duoi,
      left: 16,
      right: 16,
      child: SafeArea(
        top: false,
        bottom: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: AnimatedBuilder(
            animation: _cong,
            builder: (_, c) => Opacity(opacity: _cong.value, child: Transform.translate(offset: Offset(0, 10 * (1 - _cong.value)), child: c)),
            child: Semantics(liveRegion: true, child: DefaultTextStyle(style: (Theme.of(context).textTheme.bodyMedium ?? const TextStyle()).copyWith(decoration: TextDecoration.none), child: vien)), // BN2
          ),
        ),
      ),
    );
  }
}

/// 1.9.9 L2B: hỏi lại trước việc không hoàn tác được (xoá file trong két, xoá danh sách, đăng xuất…).
/// Trả true khi người dùng bấm [nut]; Huỷ / bấm ra ngoài → false.
Future<bool> hoiChac(BuildContext context, String hoi, {String nut = Chu.xoa}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(content: Text(hoi), actions: [
      TextButton(key: const Key('hoiHuy'), onPressed: () => Navigator.pop(c, false), child: const Text(Chu.huy)),
      TextButton(key: const Key('hoiDongY'), style: TextButton.styleFrom(foregroundColor: Theme.of(c).colorScheme.error), onPressed: () => Navigator.pop(c, true), child: Text(nut)),
    ]),
  );
  return r == true;
}
