// 1.7.3.11 Bố cục theo cỡ màn (mẫu https://claude.ai/artifact/DcpTUzvzYG4cD9bygQLA8D, đã duyệt):
//  CM1 điện thoại dọc (< 600) giữ nguyên như cũ
//  CM2 màn rộng (≥ 600: máy gập mở, máy tính bảng, điện thoại xoay ngang) → video xếp lưới, cột ~200 điểm
//  CM3 màn rộng nằm ngang → thanh thẻ chuyển sang bên trái (đỡ tốn chiều cao)
//  CM4 màn thấp (< 500, điện thoại xoay ngang) → bỏ ảnh lớn đầu trang, thấy ngay danh sách
import 'package:flutter/widgets.dart';

class CoMan {
  static bool rong(BuildContext c) => MediaQuery.sizeOf(c).width >= 600;
  static bool thanhBen(BuildContext c) {
    final s = MediaQuery.sizeOf(c);
    return s.width >= 600 && s.width > s.height;
  }

  static bool thap(BuildContext c) => MediaQuery.sizeOf(c).height < 500;

  /// Số cột lưới cho bề rộng nội dung [rongNoiDung].
  static int soCot(double rongNoiDung) => (rongNoiDung / 200).floor().clamp(2, 6);
}
