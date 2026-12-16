# Ghi công và giấy phép bên thứ ba

Toàn bộ mã nguồn của Nghe Dịch 01 phát hành theo GPL-3.0 (tệp `LICENSE`). Bản sao hoặc bản sửa đổi phải giữ nguyên tệp này.

| Thành phần | Dùng ở đâu | Giấy phép |
|---|---|---|
| NewPipe Extractor (TeamNewPipe) | `android_native/kotlin/NguonYoutube.kt`, `TrinhPhatGoc.kt` | GPL-3.0 |
| NewPipe — `YoutubeHttpDataSource` (dựa trên ExoPlayer DefaultHttpDataSource, Apache-2.0) | `android_native/java/YoutubeHttpDataSource.java` (đã đổi sang media3) | GPL-3.0 |
| VideoLingo (Huanshere) | cách ghép câu theo nghĩa trong `DichCaBai.kt` | Apache-2.0 |
| youtube-transcript-api (jdepoix) | cách lấy phụ đề trong `PhuDeYoutube.kt` | MIT |
| Vosk (Alpha Cephei) + mô hình tải trong app | nhận giọng nói trong máy | Apache-2.0 |
| AndroidX Media3 | trình phát | Apache-2.0 |
| Google ML Kit Translate | dịch trong máy | Điều khoản ML Kit của Google |
| JNA | thư viện cho Vosk | Apache-2.0 / LGPL-2.1 |
| Flutter, shared_preferences, youtube_player | giao diện | BSD-3-Clause |

## Dịch vụ bên ngoài (người dùng tự nhập khoá của mình)

Groq, Google Gemini, Mistral, OpenRouter, DeepSeek, OpenAI, Anthropic, ElevenLabs: app chỉ gọi bằng khoá do chính người dùng nhập; mỗi dịch vụ có điều khoản riêng.

## Đã gỡ

- 1.6.11: gỡ "Bỏ qua đoạn tài trợ" (SponsorBlock) vì dữ liệu SponsorBlock theo CC BY-NC-SA 4.0 (không cho thương mại).
- 1.6.14: gỡ DeArrow (tiêu đề và ảnh bìa do cộng đồng sửa, cùng giấy phép CC BY-NC-SA 4.0 với SponsorBlock). Tiêu đề video vẫn được dịch sang tiếng Việt bằng Google Dịch.

## Hình ảnh và âm thanh trong trang Ủng hộ (1.6.13)

- `assets/ung_ho/cam_on.jpg`: ảnh chế "THANK YOU!" lan truyền trên mạng, **không** thuộc quyền tác giả app và không nằm trong giấy phép GPL-3.0 của mã nguồn. Chủ sở hữu ảnh muốn gỡ, xin liên hệ, tác giả sẽ thay ngay. Bản sao/bản sửa đổi nên thay bằng ảnh của chính mình.
- `assets/ung_ho/tieng_cam_on.mp3` (từ 1.7.4): tiếng phát cùng hoạt ảnh cảm ơn, do tác giả cung cấp.

## Rủi ro giấy phép đã biết (1.6.14)

- Bộ dịch trong máy ML Kit (`com.google.mlkit:translate`) là thư viện mã đóng của Google, đóng gói chung với NewPipe Extractor (GPL-3.0). Theo GPL-3.0 đây là điểm chưa khớp giấy phép. Tác giả chọn giữ và chấp nhận rủi ro; ai cần bản thuần mã nguồn mở có thể gỡ ML Kit (app vẫn dịch bằng Google Dịch qua mạng hoặc AI).

- 1.6.14: bật R8 rút gọn mã; luật giữ ở android_native/proguard-rules.pro.


## Mã chuyển thể từ dự án khác (1.7.4.1)

- `android_native/kotlin/ChongChan.kt` và `android_native/res/raw/po_token.html`: chuyển thể từ NewPipe
  (https://github.com/TeamNewPipe/NewPipe, thư mục app/src/main/java/org/schabi/newpipe/util/potoken và
  app/src/main/assets/po_token.html, commit f707a68), giấy phép GPL-3.0.
- `third_party/youtube_player_android/`: bản sao có sửa của youtube_player_android 0.1.2 (BSD-3), xem SUA_DOI.md trong thư mục đó.

## Thư viện thêm ở 1.9.0

- jcifs-ng 2.1.10 (https://github.com/AgNO3/jcifs-ng), giấy phép LGPL-2.1: đọc máy tính, ổ mạng (SMB 2/3).
  Kéo theo BouncyCastle bcprov (giấy phép MIT) và SLF4J API (giấy phép MIT).
- Phát lên TV: tự viết giao thức Cast (CASTV2) và DLNA (UPnP AVTransport), không dùng bộ công cụ Cast của Google.

## Thư viện thêm ở 1.9.1

- NextLib media3ext 1.11.1-0.19.0 (https://github.com/anilbeesetti/nextlib), giấy phép GPL-3.0, kèm FFmpeg (LGPL/GPL) dựng sẵn:
  giải tiếng Dolby (AC3, E-AC3, TrueHD) và DTS bằng phần mềm khi máy không có bộ giải.
