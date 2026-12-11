# Sửa đổi của Nghe Dịch 01

Bản sao của youtube_player_android 0.1.2 (giấy phép BSD-3, xem LICENSE). Chỉ sửa PlayerHost.kt:
- Bật cookie bên thứ ba cho WebView của trình phát (setAcceptThirdPartyCookies) và lưu cookie khi đóng (flush),
  để trình phát chính thức không bị coi là người lạ mỗi lần mở (giảm lỗi "xác minh không phải robot").

1.7.8: thư mục android/ trước đây bị .gitignore bỏ sót nên chưa từng lên GitHub. Đã dựng lại từ gói gốc
youtube_player_android-0.1.2.tar.gz trên pub.dev (sha256 fbeccc363e0dae29b5839afb1df48d436e69b3e8cff1cfbd32d529c7bf861d26),
rồi thêm lại đúng phần sửa cookie ở trên (đánh dấu "Nghe Dịch 01" trong PlayerHost.kt).
