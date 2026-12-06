// 1.7.3.9 "Ảnh nhẹ hơn": ảnh từ mạng giải mã đúng cỡ đang hiện (không giải mã ảnh 1280px cho ô 160px).
//  AM1 cacheWidth = bề rộng ô × mật độ điểm ảnh → bớt bộ nhớ, cuộn mượt hơn
//  AM2 ô nhỏ (≤ 360 điểm ảnh thật) dùng bản ảnh bìa mqdefault (320×180, ~1/3 dung lượng hqdefault)
//  AM3 lỗi / đang tải → ô màu nền như cũ
import 'package:flutter/material.dart';

/// Đổi link ảnh bìa video sang bản nhỏ khi ô hiện nhỏ (AM2). Link khác giữ nguyên.
String anhVua(String url, double pxRong) {
  final m = RegExp(r'^(https://i\.ytimg\.com/vi(?:_webp)?/[\w-]{11}/)(hqdefault|sddefault|hq720|maxresdefault)\.(jpg|webp)').firstMatch(url);
  if (m == null || pxRong > 360) return url;
  return '${m.group(1)}mqdefault.jpg';
}

class AnhMang extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final Color nen;
  final bool choTai; // hiện ô màu trong lúc tải
  final Widget? khiLoi;
  const AnhMang(this.url, {super.key, this.fit = BoxFit.cover, required this.nen, this.choTai = true, this.khiLoi});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
        final rong = c.maxWidth.isFinite ? c.maxWidth : 480.0;
        final px = (rong * dpr).clamp(64.0, 1440.0);
        final o = ColoredBox(color: nen);
        return Image.network(
          anhVua(url, px),
          fit: fit,
          cacheWidth: px.round(),
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => khiLoi ?? o,
          loadingBuilder: choTai ? (_, w, p) => p == null ? w : o : null,
        );
      });
}
