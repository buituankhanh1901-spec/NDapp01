# Kế hoạch 1.7.3 — phần YouTube theo mẫu K (gộp 1.7.0 → 1.7.3)

Mẫu đã duyệt: https://claude.ai/artifact/Rz2c2XA49SkFwxvCaKEXNc (bản bấm thử mẫu K, 01/12/2026).
Người dùng không có thời gian thử từng bản → mọi lỗi dự kiến dưới đây phải có bài kiểm tra tự động.

## A. Lõi phát (Kotlin TrinhPhatGoc, MainActivity, PhatNenService; Dart khung_phat_goc, phien_phat)
- A1 ra nền / tắt màn hình khi đang phát → KHÔNG dừng: tắt luồng hình (đỡ pin), tiếng chạy tiếp, thẻ điều khiển trên màn khoá. Quay lại app → bật lại hình đúng chỗ.
- A2 dịch vụ phát nền khởi động lúc đang phát (app còn ở trước), không khởi động lúc đã ra nền (Android 12+ cấm) → không văng.
- A3 đang tạm dừng mà ra nền → giữ tạm dừng, không tự phát.
- A4 đang phát thì giữ màn hình sáng; tạm dừng / đóng / hết video → trả lại cho máy tự tắt.
- A5 toàn màn hình: xoay theo cảm biến cả hai chiều ngang; thoát → về dọc.
- A6 chọn độ nét: danh sách đúng những gì video có (cao nhất trước) + "Tự động"; đổi độ nét phát tiếp đúng chỗ.
- A7 tốc độ chỉnh từng 0,05 (0,25–3); nút nhanh 0,75 / 1 / 1,25 / 1,5 / 2.
- A8 rút tai nghe → dừng (đã có P6); cuộc gọi → dừng.

## B. Trang xem (mẫu K)
- B1 vuốt xuống trên video → video co theo tay; thả quá 110 px → thu nhỏ thành thanh dưới (vẫn lướt app được); chưa đủ → bật về.
- B2 nút Quay lại ở trang xem → thu nhỏ trong app (không bật cửa sổ nổi của hệ thống).
- B3 thanh tua: vùng chạm cao 32 px, kéo thì hiện giờ + ảnh xem trước; vạch chương trên thanh.
- B4 hàng nút: Lồng tiếng (vàng khi bật), Tải, Lưu (đổi "Đã lưu"), Chia sẻ; hàng cuộn ngang được trên máy nhỏ.
- B5 ô mô tả: 2 dòng, chạm mở; mô tả dịch tiếng Việt (lỗi dịch → hiện bản gốc), "Xem bản gốc"; mốc giờ trong mô tả bấm được → tua.
- B6 thẻ Song ngữ: câu đang nói tô vàng, tự cuộn theo (dừng tự cuộn 4 giây sau khi người dùng chạm danh sách); chạm câu → tua.
- B7 Tìm trong lời nói: tìm cả gốc và bản dịch, không phân biệt dấu/hoa thường; báo số chỗ; trống → báo bằng lời.
- B8 thẻ Tóm tắt: MẶC ĐỊNH TẮT, chỉ có nút "Tóm tắt video này"; bấm → dùng khoá AI; chưa có khoá → báo cách nhập; lỗi → báo + Thử lại; tóm tắt xong lưu theo video (mở lại không tốn lượt).
- B9 thẻ Chương: chương có sẵn của video; không có → nút "Chia chương bằng AI" (cũng chỉ chạy khi bấm).
- B10 thẻ Bình luận: tải trang đầu, cuộn để tải thêm; tắt bình luận → báo; lỗi → Thử lại.
- B11 chạm một từ tiếng Anh → bảng: nghĩa tiếng Việt (bộ dịch trong máy), Nghe phát âm, Lưu vào sổ từ (không trùng).

## C. Trang chủ và các thẻ dưới
- C1 thanh dưới 4 mục: Trang chủ, Clip, Kênh, Của tôi; không bị thanh điều hướng điện thoại che.
- C2 trang chủ: video nổi bật (đề xuất đầu tiên) + Xem / Lưu; hàng Xem tiếp, Kênh bạn theo dõi, Thịnh hành, Đã dịch.
- C3 hàng nào lỗi / trống → ẩn hàng đó, không màn trắng; tất cả lỗi → chữ báo + Thử lại.
- C4 hàng chủ đề: bấm chủ đề → danh sách tìm theo chủ đề.
- C5 Clip: lướt dọc video ngắn (Shorts) từ thịnh hành + kênh theo dõi, mỗi lần chỉ một video phát, rời thẻ Clip → dừng.
- C6 Kênh: dải kênh theo dõi + video mới.
- C7 Của tôi: Lịch sử (tạm dừng ghi được), Xem sau, Đã tải, Sổ từ, Hộp đen, Cài đặt.
- C8 Tìm kiếm: gợi ý, lịch sử tìm, bộ lọc thời lượng (dưới 4 / 4–20 / trên 20 phút) lọc trên máy.
- C9 Đề xuất sạch (mặc định TẮT): ẩn Shorts, ẩn tiêu đề giật tít (chữ hoa toàn bộ, nhiều dấu !), dịch tiêu đề.

## D. Tải về (Kotlin TaiVideo.kt)
- D1 "Tải video": luồng hình avc1 (H.264) cao nhất ≤ 720p + tiếng m4a, ghép bằng MediaMuxer thành .mp4.
- D2 không có avc1 ≤ 720p → dùng luồng gộp sẵn (360p) và báo rõ độ nét thật.
- D3 "Chỉ âm thanh": m4a (AAC) tốt nhất, lưu thẳng không ghép.
- D4 lưu vào Movies/NgheDich hoặc Music/NgheDich qua MediaStore (không cần quyền bộ nhớ).
- D5 tiến độ báo về giao diện + thông báo; mất mạng giữa chừng → báo lỗi, xoá file dở; tải lại cùng video → báo đã có.
- D6 huỷ tải → dừng, xoá file dở.
- D7 mở video đã tải từ "Đã tải" → phát file trong máy, không cần mạng.

## E. Chung
- E1 mọi thao tác mới ghi hộp đen (không ghi khoá).
- E2 chữ không tràn ở máy nhỏ, chữ to; nút ≥ 48 dp.
- E3 qua cổng chuan-mau-bo-cuc trước khi giao.
