// TRÌNH PHÁT TRONG APP (1.6.1) — phần tính toán + khung trừu tượng (thay được bằng khung giả khi kiểm tra).
//
// LỖI DỰ KIẾN (mỗi lỗi có bài kiểm tra trong test/trinh_phat_test.dart):
// T1 thời điểm trước câu đầu → chưa có câu (-1)        T2 giữa hai câu (khoảng lặng) → giữ câu vừa nói xong
// T3 sau câu cuối → câu cuối                             T4 danh sách rỗng → -1, không văng app
// T5 video 3 tiếng (3.000 câu) → tìm nhanh (chia đôi), không duyệt cả danh sách mỗi 100ms
// T6 tua lùi / tua tới → tìm lại đúng câu, không chỉ tiến tới câu kế
// K1 đổi kiểu A → B → C → A; giá trị lạ trong bộ nhớ → kiểu A
// K2 đổi kiểu không làm tải lại video (khung phát giữ nguyên, kiểm ở widget_test)
// L1 người dùng đang tự cuộn danh sách → tạm không tự cuộn theo câu, sau một lúc mới theo lại
// L2 chủ video không cho phát ngoài YouTube / video lỗi → báo bằng lời + nút mở bằng app YouTube
import 'package:flutter/widgets.dart';

typedef Cau = ({int bd, int kt, String chu});

/// Câu đang nói tại thời điểm ms: câu cuối cùng đã bắt đầu (T1–T6). -1 khi chưa tới câu đầu.
int cauDangNoi(List<Cau> ds, int ms) {
  if (ds.isEmpty || ms < ds.first.bd) return -1;
  var lo = 0, hi = ds.length - 1;
  while (lo < hi) {
    final giua = (lo + hi + 1) >> 1;
    if (ds[giua].bd <= ms) {
      lo = giua;
    } else {
      hi = giua - 1;
    }
  }
  return lo;
}

/// Ba kiểu màn phát. Thêm kiểu mới = thêm một dòng (và một hàm vẽ trong man_hinh_phat.dart).
enum KieuPhat {
  a('Video trên, câu chạy dưới'),
  b('Kiểu rạp phim'),
  c('Câu đang nói to, rõ');

  final String ten;
  const KieuPhat(this.ten);

  KieuPhat get tiep => KieuPhat.values[(index + 1) % KieuPhat.values.length];

  static KieuPhat tu(String? s) => KieuPhat.values.firstWhere((k) => k.name == s, orElse: () => KieuPhat.a);
}

/// Khung phát video. Bản thật dùng trình phát YouTube chính thức (khung_phat_youtube.dart).
abstract class KhungPhat {
  /// Khung video (giữ nguyên khi đổi kiểu để video không tải lại).
  Widget khung();

  /// Vị trí đang phát (mili giây), báo khoảng 10 lần mỗi giây khi đang chạy.
  Stream<int> get viTriMs;

  /// Mã lỗi của trình phát (rỗng = không lỗi).
  Stream<String> get loi;

  void tuaToi(int ms);
  void datAmLuong(int phanTram);
  void dong();
}

/// Cách tạo khung phát: bài kiểm tra thay bằng khung giả.
typedef TaoKhungPhat = KhungPhat Function(String id, int batDauMs);
