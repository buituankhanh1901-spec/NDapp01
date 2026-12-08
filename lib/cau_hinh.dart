// CẤU HÌNH: màu, cỡ chữ, khoảng cách, ngôn ngữ, con số mặc định. Đổi một thứ = sửa một dòng ở đây.
import 'package:flutter/material.dart';

/// Hộp đen (nhật ký để báo lỗi). Bản phát hành tắt hẳn bằng: flutter build apk --dart-define=HOP_DEN=false
/// (không nút, không ghi gì, cả phía lõi). Bản thử giữ mặc định bật.
const bool kHopDen = bool.fromEnvironment('HOP_DEN', defaultValue: true);

/// Số dòng nhật ký giữ lại.
const int kNhatKyToiDa = 400;

class Mau {
  static const nhan = Color(0xFFB48CFF); // 1.7.6: tím logo (= MauK.tim)
  static const dich = Color(0xFFFFC233);
  static const loi = Color(0xFFE5484D);
  static const loiChuSang = Color(0xFFC62A30); // chữ báo lỗi trên nền sáng (cùng sắc đỏ, tối hơn để đọc rõ: 5,3:1)

  /// Màu chữ báo lỗi theo nền sáng/tối.
  static Color chuLoi(BuildContext c) => Theme.of(c).brightness == Brightness.light ? loiChuSang : loi;
  static const ok = Color(0xFF30A46C);
  static const okChuSang = Color(0xFF1C7449); // chữ báo thành công trên nền sáng (cùng sắc xanh, tối hơn để đọc rõ)

  /// Màu chữ báo thành công theo nền sáng/tối.
  static Color chuOk(BuildContext c) => Theme.of(c).brightness == Brightness.light ? okChuSang : ok;

  /// Nền nút nguy hiểm (Dừng): chữ trắng trên nền này đủ rõ ở cả nền sáng lẫn tối.
  static const nenNutDung = loiChuSang;

  /// 1.6.5: nền nút đang bật (Dịch đã có bản dịch, Phát nền đang bật): chữ/icon trắng 4,8:1.
  static const nenNutBat = Color(0xFF6A3FC0); // 1.7.6: tím đậm, chữ trắng 6,8:1

  /// Icon nhấn trên nền đen (xem ngang).
  static const nhanSang = Color(0xFFC4A3FF); // 1.7.6: tím sáng
}

/// Màu kiểu rạp phim (B) của trình phát.
class MauRap {
  static const nen = Color(0xFF141416);
  static const vien = Color(0xFF2A2A2E);
  static const chu = Color(0xFFF2F2F2);
  static const chuPhu = Color(0xFFB8B8BE);
  static const phuDe = Color(0xFFFFC233); // vàng phụ đề (giống Mau.dich)
  static const the = Color(0xFF26272C); // 1.6.8: ô nền trong bảng
  static const xanh = Color(0xFF8FB4FF); // 1.6.8: giọng đang chọn
}

class KichThuoc {
  static const le = 16.0; // khoảng đệm ngoài
  static const khe = 12.0; // khoảng giữa các khối
  static const bo = 14.0; // bo góc
  static const coChuMacDinh = 18.0; // cỡ chữ phụ đề nổi
  static const coChuNho = 12.0;
  static const coChuLon = 34.0;
  static const tocDoDocMacDinh = 1.1; // tốc độ giọng đọc bản dịch
  static const caoCotTron = 150.0; // chiều cao mỗi cột bộ chỉnh âm thanh
  static const nhipTronMs = 150; // bao lâu cập nhật vạch đo một lần
  static const tocDoDocNho = 0.7;
  static const tocDoDocLon = 2.0;
  static const videoCao = 0.40; // phần chiều cao màn hình tối đa cho video (kiểu A, C)
  static const videoCaoRap = 0.55; // kiểu rạp (B)
  static const choTheoCauSauKhiCuon = Duration(seconds: 3); // tự cuộn tiếp theo câu sau khi người dùng ngừng cuộn tay
}

/// Một ngôn ngữ nguồn: tên, mã ML Kit, mô hình nhận giọng Vosk (mã nguồn mở, chạy offline).
class NgonNgu {
  final String ma;
  final String ten;
  final String vosk; // tên file mô hình trên alphacephei.com/vosk/models
  final int mb;
  const NgonNgu(this.ma, this.ten, this.vosk, this.mb);
}

/// Sổ đăng ký ngôn ngữ: thêm ngôn ngữ mới = thêm một dòng.
const List<NgonNgu> kNgonNguGoc = [
  NgonNgu('en', 'Tiếng Anh', 'vosk-model-small-en-us-0.15', 41),
  NgonNgu('zh', 'Tiếng Trung', 'vosk-model-small-cn-0.22', 44),
  NgonNgu('ja', 'Tiếng Nhật', 'vosk-model-small-ja-0.22', 50),
  NgonNgu('ko', 'Tiếng Hàn', 'vosk-model-small-ko-0.22', 87),
  NgonNgu('fr', 'Tiếng Pháp', 'vosk-model-small-fr-0.22', 42),
  NgonNgu('de', 'Tiếng Đức', 'vosk-model-small-de-0.15', 46),
  NgonNgu('es', 'Tiếng Tây Ban Nha', 'vosk-model-small-es-0.42', 40),
  NgonNgu('ru', 'Tiếng Nga', 'vosk-model-small-ru-0.22', 46),
  NgonNgu('it', 'Tiếng Ý', 'vosk-model-small-it-0.22', 50),
  NgonNgu('pt', 'Tiếng Bồ Đào Nha', 'vosk-model-small-pt-0.3', 32),
  NgonNgu('hi', 'Tiếng Hindi', 'vosk-model-small-hi-0.22', 44),
  NgonNgu('vi', 'Tiếng Việt', 'vosk-model-small-vn-0.4', 34),
];

/// Ngôn ngữ dịch sang (mã ML Kit).
const Map<String, String> kNgonNguDich = {
  'vi': 'Tiếng Việt',
  'en': 'Tiếng Anh',
  'zh': 'Tiếng Trung',
  'ja': 'Tiếng Nhật',
  'ko': 'Tiếng Hàn',
  'fr': 'Tiếng Pháp',
  'es': 'Tiếng Tây Ban Nha',
  'th': 'Tiếng Thái',
};

/// Cách dịch: online hiểu nghĩa tốt hơn (mất mạng tự quay về offline).
const Map<String, String> kCachDich = {
  'ai': 'AI – hiểu ngữ cảnh tốt nhất (cần khoá AI)',
  'online': 'Online – Google dịch (cần mạng)',
  'offline': 'Offline – không cần mạng',
};

/// Nghe tiếng video bằng gì. Whisper (qua Groq, miễn phí) chép đúng hơn nhiều và có dấu câu.
const Map<String, String> kNgheBang = {
  'tudong': 'Tự động: Whisper nếu có khoá Groq, không thì Vosk',
  'whisper': 'Whisper – nghe chuẩn nhất (cần mạng + khoá Groq miễn phí)',
  'vosk': 'Vosk – nghe offline, kém chính xác hơn',
};

/// Thể loại video: giúp phiên dịch viên chọn văn phong.
const Map<String, String> kTheLoai = {
  '': 'Chưa rõ',
  'phim': 'Phim, phim bộ',
  'hoạt hình': 'Hoạt hình, trẻ em',
  'tin tức': 'Tin tức, thời sự',
  'bài giảng': 'Bài giảng, hướng dẫn',
  'công nghệ': 'Công nghệ, lập trình',
  'trò chơi': 'Trò chơi, stream',
  'phỏng vấn': 'Phỏng vấn, trò chuyện, podcast',
  'ca nhạc': 'Ca nhạc',
};

/// Xưng hô mặc định khi chưa đoán được từ ngữ cảnh.
const Map<String, String> kXungHo = {
  '': 'Tự chọn theo ngữ cảnh (tôi/bạn khi chưa rõ)',
  'tôi/bạn': 'Tôi – bạn (trung tính)',
  'anh/em': 'Anh – em (thân mật, tình cảm)',
  'tao/mày': 'Tao – mày (bạn bè suồng sã, phim hành động)',
  'ta/ngươi': 'Ta – ngươi (cổ trang, kiếm hiệp)',
  'chúng tôi/quý vị': 'Chúng tôi – quý vị (trang trọng, tin tức)',
};

/// Cách xử lý tiếng video gốc khi đọc bản dịch (để hai tiếng không đè nhau).
const Map<String, String> kCheDoTieng = {
  'long': 'Lồng tiếng: video chạy liên tục, tiếng gốc nhỏ lại',
  'giam': 'Chỉ giảm nhẹ tiếng gốc lúc đọc',
  'dung': 'Tạm dừng video khi đọc (bị ngắt quãng)',
};

/// Một nhà cung cấp AI. loai: 'openai' (định dạng chung) hoặc 'anthropic' (Claude).
class NhaCungCapAi {
  final String id, ten, loai, url, model, linkKhoa;
  final bool mienPhi;
  const NhaCungCapAi(this.id, this.ten, this.loai, this.url, this.model, this.mienPhi, this.linkKhoa);
}

/// Sổ đăng ký nhà cung cấp AI: thêm nhà mới = thêm một dòng. Tên mô hình hay đổi → bấm "Danh sách" trong app để lấy mới.
const List<NhaCungCapAi> kNhaCungCapAi = [
  NhaCungCapAi('groq', 'Groq – nhanh nhất', 'openai', 'https://api.groq.com/openai/v1/chat/completions', 'openai/gpt-oss-120b', true, 'https://console.groq.com/keys'),
  NhaCungCapAi('gemini', 'Google Gemini', 'openai', 'https://generativelanguage.googleapis.com/v1beta/openai/chat/completions', 'gemini-flash-latest', true, 'https://aistudio.google.com/apikey'),
  NhaCungCapAi('openrouter', 'OpenRouter (mô hình free)', 'openai', 'https://openrouter.ai/api/v1/chat/completions', 'openrouter/free', true, 'https://openrouter.ai/settings/keys'),
  NhaCungCapAi('mistral', 'Mistral', 'openai', 'https://api.mistral.ai/v1/chat/completions', 'mistral-large-latest', true, 'https://console.mistral.ai/api-keys'),
  NhaCungCapAi('deepseek', 'DeepSeek – rẻ', 'openai', 'https://api.deepseek.com/chat/completions', 'deepseek-chat', false, 'https://platform.deepseek.com/api_keys'),
  NhaCungCapAi('openai', 'OpenAI ChatGPT', 'openai', 'https://api.openai.com/v1/chat/completions', 'gpt-4.1-mini', false, 'https://platform.openai.com/api-keys'),
  NhaCungCapAi('claude', 'Anthropic Claude', 'anthropic', 'https://api.anthropic.com/v1/messages', 'claude-haiku-5-5', false, 'https://console.anthropic.com/settings/keys'),
  NhaCungCapAi('tuychinh', 'Tự nhập địa chỉ', 'openai', '', '', false, ''),
];

/// Mô hình nhỏ / chuyên ngôn ngữ khác → dịch tiếng Việt kém (giữ giống NguDieu.kt bên Kotlin).
final RegExp kMoHinhNho = RegExp(r'allam|-1b|-2b|-3b|-7b|-8b|1\.5b|nano|tiny|mini-?instruct|gemma-3-(1|4)b', caseSensitive: false);

/// Máy đọc (thư viện giọng). Thêm máy mới = thêm 1 dòng + xử lý trong GiongMang.kt.
const Map<String, String> kMayDoc = {
  'heThong': 'Giọng của máy – miễn phí, không cần mạng',
  'gemini': 'Gemini – tự nhiên, có cảm xúc (khoá Gemini)',
  'eleven': 'ElevenLabs – rất tự nhiên (10.000 ký tự/tháng free)',
};

/// Giọng Gemini có sẵn (giữ giống GiongGemini trong NguDieu.kt).
const List<({String ten, String gioiTinh, String tinhCach})> kGiongGemini = [
  (ten: 'Kore', gioiTinh: 'nu', tinhCach: 'chắc, rõ'), (ten: 'Aoede', gioiTinh: 'nu', tinhCach: 'nhẹ nhàng'),
  (ten: 'Leda', gioiTinh: 'nu', tinhCach: 'trẻ trung'), (ten: 'Zephyr', gioiTinh: 'nu', tinhCach: 'tươi sáng'),
  (ten: 'Callirrhoe', gioiTinh: 'nu', tinhCach: 'thoải mái'), (ten: 'Despina', gioiTinh: 'nu', tinhCach: 'mượt'),
  (ten: 'Sulafat', gioiTinh: 'nu', tinhCach: 'ấm'), (ten: 'Vindemiatrix', gioiTinh: 'nu', tinhCach: 'dịu dàng'),
  (ten: 'Puck', gioiTinh: 'nam', tinhCach: 'vui tươi'), (ten: 'Charon', gioiTinh: 'nam', tinhCach: 'truyền đạt'),
  (ten: 'Fenrir', gioiTinh: 'nam', tinhCach: 'hào hứng'), (ten: 'Orus', gioiTinh: 'nam', tinhCach: 'chắc'),
  (ten: 'Iapetus', gioiTinh: 'nam', tinhCach: 'rõ ràng'), (ten: 'Algieba', gioiTinh: 'nam', tinhCach: 'mượt'),
  (ten: 'Sadaltager', gioiTinh: 'nam', tinhCach: 'hiểu biết'), (ten: 'Achird', gioiTinh: 'nam', tinhCach: 'thân thiện'),
  // 1.6.9: đủ 30 giọng Gemini
  (ten: 'Autonoe', gioiTinh: 'nu', tinhCach: 'sáng'), (ten: 'Erinome', gioiTinh: 'nu', tinhCach: 'rõ'),
  (ten: 'Laomedeia', gioiTinh: 'nu', tinhCach: 'vui tươi'), (ten: 'Achernar', gioiTinh: 'nu', tinhCach: 'mềm'),
  (ten: 'Gacrux', gioiTinh: 'nu', tinhCach: 'trưởng thành'), (ten: 'Pulcherrima', gioiTinh: 'nu', tinhCach: 'thẳng thắn'),
  (ten: 'Enceladus', gioiTinh: 'nam', tinhCach: 'thì thầm'), (ten: 'Umbriel', gioiTinh: 'nam', tinhCach: 'thoải mái'),
  (ten: 'Algenib', gioiTinh: 'nam', tinhCach: 'khàn'), (ten: 'Rasalgethi', gioiTinh: 'nam', tinhCach: 'hiểu biết'),
  (ten: 'Alnilam', gioiTinh: 'nam', tinhCach: 'chắc'), (ten: 'Schedar', gioiTinh: 'nam', tinhCach: 'đều'),
  (ten: 'Zubenelgenubi', gioiTinh: 'nam', tinhCach: 'tự nhiên'), (ten: 'Sadachbia', gioiTinh: 'nam', tinhCach: 'sôi nổi'),
];

/// Câu nghe thử theo cảm xúc.
const Map<String, ({String ten, String cau})> kCauThuGiong = {
  'vui': (ten: '😊 Vui', cau: 'Ôi, hôm nay vui quá! Mình đi chơi nhé!'),
  'buon': (ten: '😢 Buồn', cau: 'Tôi nhớ những ngày đó lắm… giờ chẳng còn nữa.'),
  'hoi': (ten: '❓ Hỏi', cau: 'Bạn thật sự muốn đi một mình sao?'),
  'ngacnhien': (ten: '😮 Ngạc nhiên', cau: 'Cái gì cơ? Thật không thể tin được!'),
  'nghiem': (ten: '📰 Nghiêm túc', cau: 'Sau đây là bản tin thời sự lúc tám giờ.'),
};

/// Nguồn tiếng: thêm nguồn mới = thêm một dòng (và xử lý bên Kotlin).
const Map<String, String> kNguon = {
  'app': 'Tiếng từ app khác (app video, trình phát…)',
  'mic': 'Micro (dự phòng khi app chặn thu tiếng)',
};
