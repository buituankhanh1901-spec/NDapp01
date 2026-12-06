// 1.7.3.2: thanh tiến độ dịch / lồng tiếng ở trang xem.
// Tách riêng một file: đổi kiểu vẽ thanh (chờ duyệt mẫu) chỉ sửa ở đây.
//  TD1 chưa biết tổng (đang đọc lượt đầu) → thanh chạy vô định
//  TD2 xong hết → khối tự ẩn (nơi gọi quyết định)
import 'package:flutter/material.dart';
import 'trang_k.dart' show MauK;

class ThanhTienDoK extends StatelessWidget {
  final double? giaTri; // null = chưa biết tổng
  final Color mau;
  const ThanhTienDoK({super.key, required this.giaTri, this.mau = MauK.vang});
  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
        value: giaTri?.clamp(0.0, 1.0),
        minHeight: 3, // mini: chỉ để biết đã tới đâu
        color: mau,
        backgroundColor: MauK.the2,
        borderRadius: BorderRadius.circular(2),
      );
}

/// Một dòng: nhãn + số bên phải + thanh; có thể kèm nút (Dừng).
class DongTienDoK extends StatelessWidget {
  final String nhan, so;
  final double? giaTri;
  final Color mau;
  final Widget? nut;
  const DongTienDoK({super.key, required this.nhan, required this.so, required this.giaTri, this.mau = MauK.vang, this.nut});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(nhan, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: MauK.chu, fontWeight: FontWeight.w500))),
            Text(so, style: const TextStyle(fontSize: 12.5, color: MauK.phu, fontFeatures: [FontFeature.tabularFigures()])),
            if (nut != null) nut!,
          ]),
          const SizedBox(height: 6),
          ThanhTienDoK(giaTri: giaTri, mau: mau),
        ]),
      );
}
