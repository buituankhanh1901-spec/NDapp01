# Sửa đổi của Nghe Dịch 01

Bản sao của youtube_player_android 0.1.2 (giấy phép BSD-3, xem LICENSE). Chỉ sửa PlayerHost.kt:
- Bật cookie bên thứ ba cho WebView của trình phát (setAcceptThirdPartyCookies) và lưu cookie khi đóng (flush),
  để trình phát chính thức không bị coi là người lạ mỗi lần mở (giảm lỗi "xác minh không phải robot").
