# Hồ sơ quét code: Nghe Dịch 01 – bản 1.7.3 (+37)
Lập ngày 30/11/2026 bởi phiên đã làm app. Chỉ ghi điều đã biết; không có giá trị khoá/mật khẩu nào trong file này.

## 1. Tổng quan
1. **Tên, mô tả:** "Nghe Dịch 01" (trước là "Dịch Song Ngữ"), mã app `com.nghedich01.nghe_dich_01` (từ 1.7.8; trước là `com.dichsongngu.dich_song_ngu`, gói code Kotlin bên trong vẫn giữ tên cũ). App Android xem YouTube trong app, dịch phụ đề và lồng tiếng sang tiếng Việt; có chế độ nghe âm thanh đang phát trong máy rồi dịch trực tiếp.
2. **Người dùng chính:** người Việt muốn xem video tiếng nước ngoài. Độ tuổi: CHƯA RÕ. App không giới hạn tuổi, không hỏi tuổi, không có chế độ trẻ em; trẻ dưới 16 vẫn có thể dùng.
3. **Thị trường:** Việt Nam. Không nhắm cộng đồng tôn giáo hay dân tộc nào.
4. **Nền tảng:** Android (minSdk 26, targetSdk theo Flutter 3.50.1), chỉ arm và arm64.
5. **Phát hành:** APK tự build. Mã nguồn mở GPL-3.0 trên GitHub, build bằng GitHub Actions. KHÔNG CÓ trên Google Play. Link phát hành chính thức: CHƯA RÕ.
6. **Ngôn ngữ giao diện:** tiếng Việt.

## 2. Kỹ thuật
7. **Ngôn ngữ, framework:** Flutter 3.50.1 (Dart) cho giao diện; Kotlin cho lõi Android, nối với Flutter qua MethodChannel `dich_song_ngu/dong_co`. Thư viện chính: NewPipe Extractor v0.27.1, media3 1.11.1, Vosk 0.3.75, ML Kit translate 17.0.3, JNA 5.18.1.
8. **File khai báo thư viện:**
   - `pubspec.yaml` và `pubspec.lock`: shared_preferences ^2.3.0, youtube_player ^4.0.3.
   - Gradle: không có file build.gradle trong kho. Danh sách thư viện Android nằm trong biến `THU_VIEN` của `tools/chinh_android.py`; script này chèn vào `android/app/build.gradle.kts` lúc build.
9. **Lệnh build, chạy, test:**
   - Tạo dự án: `flutter create --platforms=android --org com.dichsongngu --project-name dich_song_ngu .`
   - Chỉnh Android: `python3 tools/chinh_android.py`
   - Test Flutter: `flutter test`. Ảnh chụp màn hình: `CHUP=1 flutter test test/anh/... --update-goldens`
   - Test Kotlin: `cd android && ./gradlew :app:testDebugUnitTest`
   - Build: `flutter build apk --release --split-per-abi --target-platform android-arm,android-arm64 --build-name=1.7.3 --build-number=37`
   - GitHub Actions: `.github/workflows/build_apk.yml`
10. **Chạy ở đâu:** toàn bộ chạy trên máy người dùng. App KHÔNG CÓ server riêng.
11. **Dịch vụ bên ngoài app gọi tới:**
   - **YouTube:** youtube.com, i.ytimg.com, youtubei qua NewPipe Extractor; khoá web công khai INNERTUBE nằm trong `PhuDeYoutube.kt`.
   - **Dịch:** Google Dịch (translate.googleapis.com), ML Kit dịch trong máy.
   - **AI do người dùng tự nhập khoá:** Groq, OpenAI, Anthropic, Gemini (generativelanguage.googleapis.com), DeepSeek, Mistral, OpenRouter, ElevenLabs.
   - **Tải mô hình:** mô hình Vosk từ alphacephei.com.
   - **Dữ liệu cộng đồng:** returnyoutubedislikeapi.com (lượt thích/không thích); DeArrow (sponsor.ajay.app, dearrow-thumb.ajay.app) cho tiêu đề và ảnh bìa.
   - **Khác:** KHÔNG CÓ thanh toán, quảng cáo, analytics hay Firebase.
12. **Quyền hệ thống** (danh sách `QUYEN` trong `tools/chinh_android.py`):
   - Mạng và micro: INTERNET, RECORD_AUDIO, MODIFY_AUDIO_SETTINGS.
   - Chạy nền: FOREGROUND_SERVICE, cùng các loại MEDIA_PROJECTION (ghi âm thanh máy), MICROPHONE, MEDIA_PLAYBACK; WAKE_LOCK.
   - Giao diện: SYSTEM_ALERT_WINDOW (cửa sổ nổi), POST_NOTIFICATIONS.
   - Lưu ảnh QR qua MediaStore không xin quyền bộ nhớ (Android 10+).
13. **Code từ xa, WebView:**
   - KHÔNG CÓ eval, plugin, hay tải code từ xa.
   - Có tải mô hình Vosk (dữ liệu, không phải code).
   - Gói `youtube_player` (trình phát chính thức) có thể dùng WebView bên trong. Cơ chế cụ thể: CHƯA RÕ. Code của app không tự tạo WebView.

## 3. Dữ liệu và bảo mật
14. **Dữ liệu lưu, nơi lưu:** tất cả lưu trong máy bằng SharedPreferences, không mã hoá riêng, gồm:
   - khoá AI người dùng nhập (`aiKhoa_<nhà>`);
   - cài đặt, giọng đọc;
   - lịch sử xem, Xem sau, danh sách phát;
   - kênh theo dõi (`kenhTheoDoi`), video mới đã thấy (`kenhDaThay`), mốc nhắc ủng hộ (`ungHoLanNhac`).
   - Hộp đen (nhật ký thao tác) nằm trong bộ nhớ app, người dùng tự bấm để chép ra.
   - Sao lưu đã tắt: `allowBackup=false`, `fullBackupContent=false`, `dataExtractionRules=@xml/quy_tac_sao_luu` (`android_native/res/xml/quy_tac_sao_luu.xml`).
15. **Dữ liệu nhạy cảm:**
   - **Giọng nói và âm thanh:** micro hoặc âm thanh máy được nhận dạng bằng Vosk trong máy. Chữ nhận dạng được gửi tới nhà dịch hoặc AI người dùng chọn.
   - **Phụ đề video:** gửi tới nhà dịch hoặc AI.
   - **Ảnh:** chỉ lưu ảnh QR ủng hộ vào thư viện ảnh.
   - **Tài chính, sức khoẻ, tôn giáo, vị trí:** KHÔNG CÓ.
16. **Đăng nhập, phân quyền:** KHÔNG CÓ đăng nhập, phân quyền, hay admin.
17. **Khoá, mật khẩu, token:**
   - Khoá AI của người dùng chỉ nằm trên máy (SharedPreferences `aiKhoa_*`), gửi qua header tới nhà cung cấp.
   - Khoá ký APK: `android_native/dich.jks` và `android_native/khoa.properties` (biến `matKhau`, `bietDanh`), không đưa vào kho nhờ `.gitignore`. GitHub dùng secret `KHOA_KY_BASE64` và `MAT_KHAU_KY`.
   - Lịch sử git: CHƯA RÕ. Bản cũ trước 1.6.11 có mật khẩu ký viết thẳng trong `tools/chinh_android.py`. Nếu kho GitHub cũ là công khai thì khoá ký cũ có thể đã lộ.
   - Mã nguồn hiện tại không có khoá thật; chỉ có khoá web công khai của YouTube.
18. **HTTPS:** mọi địa chỉ trong code đều là https. Cấu hình network security riêng: KHÔNG CÓ.
19. **Thu tiền:** KHÔNG CÓ mua trong app hay quảng cáo. Chỉ có ủng hộ tự nguyện qua QR MoMo và ZaloPay, chuyển thẳng ngoài app, app không biết ai đã chuyển.
20. **Xoá dữ liệu:** không có tài khoản. Xoá bằng cách gỡ app hoặc vào cài đặt Android xoá dữ liệu app. Nút xoá trong app: CHƯA RÕ ngoài các nút xoá lịch sử và danh sách đã có.
21. **Chính sách quyền riêng tư:** KHÔNG CÓ file riêng. README có ghi chú khoá chỉ lưu trên máy; màn "Cổng nối AI" có dòng chữ về khoá và việc nhà miễn phí có thể dùng nội dung gửi lên.

## 4. Giao diện và nội dung
22. **Bảng màu:**
   - Màn YouTube tối: nền #141416, ô #26272C, chữ #E7E7EA, chữ phụ #A3A5AD, nhấn #4F8CFF, nhãn "mới" #2F6FE0.
   - Logo và icon: nền tím #330E52.
   - Lý do chọn: tối giản, sang, đọc rõ (WCAG AA).
23. **Logo, hình ảnh:**
   - Logo: vẹt xanh đeo kính râm, tai nghe phiên dịch, mặc vest, cà vạt tím; nền tròn tím có lưới kinh tuyến/vĩ tuyến địa cầu và bong bóng "A⇄Ă". File: `assets/logo/vet.png`, icon `android_native/res/mipmap-*`, `mipmap-anydpi-v26/ic_launcher.xml`.
   - Ảnh cảm ơn: `assets/ung_ho/cam_on.jpg`.
   - Ảnh QR: `assets/ung_ho/momo.png`, `assets/ung_ho/zalopay.png`, có tên chủ tài khoản.
24. **Biểu tượng, chữ, bản đồ:**
   - Logo có lưới địa cầu nhưng không vẽ đường biên hay lãnh thổ quốc gia.
   - Ảnh cảm ơn là con mèo giơ hai chân, có chữ "THANK YOU!", "Ôiii bạn iuuuu", "Bạn là tuyệt nhất".
   - Huy hiệu ngón cái chỉ có ở mockup, không có trong app.
   - KHÔNG CÓ cờ, biểu tượng tôn giáo, trang phục đặc thù hay con số kiêng.
25. **Nguồn hình, phông, âm thanh:**
   - Logo do AI (Gemini) vẽ theo mô tả của người dùng; quyền sở hữu độc quyền không chắc chắn.
   - Ảnh mèo là ảnh chế trên mạng do người dùng gửi, không rõ tác giả. NOTICE.md ghi rõ ảnh không thuộc tác giả app và sẽ được thay nếu bị yêu cầu.
   - Tiếng cảm ơn `assets/ung_ho/tieng_cam_on.mp3` (từ 1.7.4, thay tiếng vỗ tay `vo_tay.ogg`) do tác giả cung cấp.
   - Phông: Roboto của hệ thống.
   - Danh sách thư viện bên thứ ba nằm trong NOTICE.md.
26. **Nội dung người dùng tạo:** KHÔNG CÓ. App chỉ hiển thị nội dung YouTube. Lọc nội dung người lớn: CHƯA RÕ; app dựa vào kết quả YouTube và NewPipe trả về.
27. **Trợ năng:**
   - Có chế độ tối và sáng.
   - Màu đã kiểm theo WCAG AA ở các màn mới.
   - Chữ theo cỡ chữ hệ thống: CHƯA RÕ là có vỡ bố cục ở cỡ rất lớn hay không.
   - Nhãn cho trình đọc màn hình: có ở một số nút (tooltip, semanticLabel logo); chưa kiểm toàn bộ.

## 5. Điều đã biết
28. **Lỗi còn tồn, làm dở:**
   - Gemini qua Nối lỗi, nên chưa được dùng để soát.
   - Chưa có lớp icon monochrome (Android 13+).
   - Hàm `_phuDeRap` trong `lib/man_hinh_phat.dart` không được dùng.
   - Còn 1 import thừa (cảnh báo analyze cũ).
   - DeArrow có giấy phép dữ liệu phi thương mại, chưa quyết bỏ hay giữ.
29. **Chỗ còn nghi ngờ hoặc làm vội:**
   - `PhatNenService` khai `exported="true"` (dịch vụ phát nền media3).
   - Khoá AI lưu SharedPreferences không mã hoá.
   - Cửa sổ nổi SYSTEM_ALERT_WINDOW và quyền chụp âm thanh máy (MediaProjection).
   - Âm thanh, phụ đề gửi ra AI bên ngoài.
   - Ảnh mèo có rủi ro bản quyền.
   - Khoá ký cũ có thể nằm trong lịch sử git công khai.
30. **Chưa được test:**
   - Bản 1.6.14 chưa thử trên máy thật: R8 bật lại (dịch offline ML Kit, phát YouTube qua NewPipe/Rhino), khoá AI mã hoá Keystore và chuyển khoá cũ, chặn http ngoài máy chủ nội bộ, chặn app lạ điều khiển trình phát.
   - Bản 1.6.11–1.6.13 chưa thử trên máy thật: trang Ủng hộ, lưu QR, hoạt ảnh cảm ơn và tiếng vỗ tay, audio focus khi đang lồng tiếng, cuộc gọi đến, kênh theo dõi, nút Lưu, icon mới, tắt sao lưu.
   - Chưa chạy công cụ quét bảo mật nào.
31. **Nên ưu tiên xem trước:**
   - `android_native/kotlin/MainActivity.kt`: MethodChannel, luuAnh, phatAm.
   - Service exported và nhận Intent: PhatNenService, DichService.
   - Nơi lưu và gửi khoá AI: `lib/cau_hinh.dart`, BoDich.kt, MoHinh.kt.
   - Luồng chụp âm thanh MediaProjection.
   - Lịch sử git có khoá ký cũ.
   - `.github/workflows/build_apk.yml` (secret, quyền token, action chưa pin theo hash).

## Thay đổi 1.6.14 (sửa theo báo cáo quét 30/11/2026)
- Q1 crash handler gọi lại handler gốc; Q4 không ghi logcat ở bản phát hành.
- Q2 chờ ML Kit bằng CountDownLatch, hết giờ 10 phút; zip-slip kiểm bằng goc + File.separator.
- Q3 MediaSession chỉ nhận điều khiển từ app tin cậy / chính app / systemui / bluetooth.
- Q5 mật khẩu ký không chép vào build.gradle.kts; Q6 JitPack chỉ cho com.github.TeamNewPipe.
- Q7 GitHub Actions ghim SHA, Dependabot, pub get --enforce-lockfile, permissions read.
- Q8 http chỉ cho máy chủ nội bộ (mang_an_toan.xml + laMayNoiBo).
- B: lưu phụ đề phiên dịch mặc định TẮT. (Trang "Dữ liệu đi đâu" chưa làm: chờ duyệt mockup.)
- D: gỡ DeArrow, vẫn dịch tiêu đề. E: khoá AI mã hoá AES-256-GCM bằng Android Keystore (KhoKhoa).
- F: bật R8 + shrinkResources, giữ nguyên ML Kit / GMS / Firebase / NewPipe / Rhino / jsoup / Vosk (android_native/proguard-rules.pro). APK arm64 56,4 → 50,0 MB.
- Kiểm thử: Dart 230 qua, Kotlin 187 qua (thêm kho_khoa_test.dart, AnToan1614Test.kt).


## Thay đổi 1.7.3 (trang YouTube mới, mẫu K)
- **Giao diện mới:** trang YouTube 4 thẻ (Trang chủ, Clip, Kênh, Của tôi) trong `lib/trang_k.dart`; trang xem mới trong `lib/man_hinh_phat_k.dart`. Kế hoạch và danh sách lỗi dự kiến: `KE-HOACH-1.7.3.md`.
- **Phát nền:** ra nền hoặc tắt màn hình khi đang phát thì tắt luồng hình, tiếng chạy tiếp (dịch vụ phát nền media3 khởi động lúc app còn ở trước). Đang phát thì giữ màn hình sáng (FLAG_KEEP_SCREEN_ON); tạm dừng thì trả lại.
- **Tải về (mới, `TaiVideo.kt`):** video H.264 ≤ 720p ghép bằng MediaMuxer, hoặc chỉ âm thanh m4a. Lưu qua MediaStore vào Movies/NgheDich hoặc Music/NgheDich, không xin quyền bộ nhớ. Tải theo khúc 4 MB, lỗi thì xoá file dở. Không có quyền mới.
- **Dữ liệu lưu thêm trong máy (SharedPreferences):** danh sách file đã tải (`daTaiK`), sổ từ (`soTuK`), tóm tắt và chương AI theo video (`ai_tomTat_<id>`, `ai_chuong_<id>`), công tắc `deXuatSach`, `dungGhiLichSu`.
- **Gửi ra ngoài thêm:**
  - Mô tả video, bình luận, một từ được chạm: gửi Google Dịch (như phụ đề) để dịch sang tiếng Việt.
  - Tóm tắt / chia chương: CHỈ khi người dùng bấm nút, gửi tên video + lời nói (tối đa ~12 000 ký tự) tới nhà cung cấp AI mà người dùng tự nhập khoá. Mặc định tắt.
  - Bình luận lấy qua NewPipe Extractor (YouTube), không đăng nhập.
- **Đọc từ:** TextToSpeech của Android (tiếng Anh), chạy trong máy.
- **Chọn độ nét:** danh sách độ nét video có, tối đa 1080p ở chế độ Tự động; tốc độ 0,25–3 bước 0,05.
- **Test:** Dart 242 bài (thêm `test/trang_k_test.dart`, `test/trang_xem_k_test.dart`, `test/k_dich_vu_test.dart`), Kotlin 194 bài (thêm `TaiVideoTest.kt`). Tất cả đạt.
- **Chưa làm ở bản này:** Clip chưa tự phát trong thẻ (chạm để mở trình phát); chưa có thông báo tiến độ tải trên thanh thông báo (tiến độ hiện trong thẻ Của tôi); chưa có ảnh xem trước khi kéo thanh tua (có bong bóng giờ và vạch chương).
