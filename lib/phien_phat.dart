// PHIÊN PHÁT CHUNG (1.6.6): trình phát sống ngoài màn phát để rời màn vẫn xem tiếp ở thanh phát nhỏ,
// cùng hàng chờ, hẹn giờ tắt, tốc độ, bật/tắt phụ đề, bỏ qua đoạn tài trợ.
//
// LỖI DỰ KIẾN (bài kiểm tra: test/phien_phat_test.dart, mã S…):
//  S1 mở lại đúng video đang phát (chạm thanh nhỏ) → dùng lại trình phát, không tải lại, không phát lại từ đầu
//  S2 mở video khác → đóng trình phát cũ (không 2 tiếng chồng nhau) và dừng dịch video cũ (phần đã dịch vẫn lưu)
//  S3 rời màn phát khi đang dùng trình phát chính thức (YouTube) → đóng hẳn (khung đó không sống được ngoài màn)
//  S4 hết video: còn hàng chờ → phát video kế; hẹn giờ "hết video" → dừng, không phát tiếp
//  S5 hẹn giờ tắt tới giờ → tạm dừng; đổi hẹn giờ → huỷ hẹn cũ
//  S6 bỏ qua đoạn tài trợ: mỗi đoạn chỉ bỏ một lần (bấm Hoàn tác thì không nhảy lại); tua vào giữa đoạn vẫn nhảy qua
//  S7 tốc độ, bật/tắt phụ đề, bỏ qua tài trợ nhớ cho các video sau; hẹn giờ chỉ cho lần nghe đó
//  S8 (1.6.6.2) hết video, hàng chờ trống, đang bật "Tự phát video tiếp theo" → đếm 5 giây rồi phát video liên quan đầu tiên
//      chưa xem (có nút Huỷ); mỗi lần hết chỉ đếm một lần; ở thanh nhỏ cũng tự phát tiếp
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'kho_khoa.dart';
import 'cau_hinh.dart' show kGiongGemini;
import 'dich_bai.dart';
import 'dong_co.dart' show PhuDeVideo, DongCo;
import 'hop_den.dart';
import 'khung_phat_goc.dart';
import 'khung_phat_youtube.dart' show BaoHet;
import 'trinh_phat.dart';
import 'youtube.dart';

/// Điều hướng chung (thanh phát nhỏ mở lại màn phát từ bất kỳ màn nào).
final khoaDieuHuong = GlobalKey<NavigatorState>();

/// 1.9.9 NỀN1: nghe app quay lại từ nền để đưa màn phát sang video đã tự phát tiếp lúc chạy nền.
class _NgheVongDoi with WidgetsBindingObserver {
  _NgheVongDoi(this.p);
  final PhienPhat p;
  void gan() => WidgetsBinding.instance.addObserver(this);
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) p.veTuNen();
  }
}

class PhienPhat extends ChangeNotifier {
  static final ban = PhienPhat._();
  PhienPhat._();

  KhungPhat? khung;
  VideoYt? video;
  PhuDeVideo? _pdHien;
  PhuDeVideo? get pd => _pdHien;
  /// 1.9.7 (hộp đen 18/12: video tiếng Việt, lồng tiếng chạy rỗng 25 phút): phụ đề đã là tiếng đích thì không lồng tiếng.
  set pd(PhuDeVideo? v) {
    _pdHien = v;
    if (v != null && longTieng && daLaTiengDich) {
      HopDen.ghi('TT', 'Lồng tiếng: video đã là tiếng ${v.ma}, không cần lồng tiếng');
      _hoiLt?.cancel();
      ltTT = const {};
      DongCoKenh.goi('ltTat');
    }
  }
  /// Tiếng nói trong video = tiếng đích: phụ đề đang dùng là tiếng đích VÀ YouTube có phụ đề TỰ ĐỘNG (nhận giọng) tiếng đích.
  /// (Video tiếng Anh chỉ có phụ đề Việt do người làm thì vẫn lồng tiếng như thường.)
  String _daBaoTiengDich = '';
  bool get daLaTiengDich {
    final p = _pdHien;
    if (p == null) return false;
    String goc(String s) => s.split(RegExp('[-_ ]')).first.toLowerCase();
    return goc(p.ma) == dich && (p.tuDong || p.cacRanh.any((r) => r.contains('tự động') && goc(r) == dich));
  }
  String goc = 'en', dich = 'vi';
  int ms = 0;
  int _soManMo = 0; // số màn phát đang mở (mở video khác từ màn phát: màn mới mở trước khi màn cũ đóng)
  bool get manMo => _soManMo > 0;
  final List<VideoYt> hangCho = [];
  /// 1.7.9: video đã xem trước trong phiên này (nút Video trước). Tối đa 30.
  final List<VideoYt> daQua = [];
  bool lapLai = false; // 1.7.3.8 (7): lặp lại video đang xem (hết → phát lại từ đầu)
  bool clip = false; // 1.7.3.3: đang phát ở thẻ Clip → hết video thì lặp lại, không nhảy hàng chờ / video liên quan
  StreamSubscription? _nghe;

  // cài đặt nhớ lâu (S7)
  double tocDo = 1;
  bool phuDeBat = true;
  bool canBang = false; // 1.6.6.1: cân bằng tiếng nói
  bool hocTap = false; // 1.6.6.1: chế độ học (ẩn tiếng Việt, che một từ tiếng Anh)
  // 1.8.0 đợt 1 (mẫu RQYo1AwCkEXRzQHBfG9F5x)
  //  Đ1 bỏ qua đoạn im lặng — nhớ lâu
  //  Đ2 lệch tiếng (ms, + = tiếng chậm lại) — nhớ lâu (thường do tai nghe Bluetooth)
  //  Đ3 lệch phụ đề (ms, + = phụ đề chậm lại) — riêng từng video, chỉ trong lần mở app này
  //  Đ4 nhớ tốc độ riêng cho từng video (tối đa 200 video); video không nhớ → dùng tốc độ chung như cũ
  bool boIm = false;
  // 1.9.0: cách giải mã (tu | cung | mem), ưu tiên HDR — nhớ lâu
  String giaiMa = 'tu';
  bool pdTrenHinh = false; // 1.9.1: phụ đề trên hình ở màn dọc
  bool uuTienHdr = true;
  int lechAm = 0;
  final Map<String, int> _lechPd = {};
  int get lechPd => _lechPd[id] ?? 0;
  double _tocChung = 1;
  Map<String, double> tocRieng = {};
  bool get nhoTocVideo => tocRieng.containsKey(id);
  // hẹn giờ: 0 = tắt, -1 = hết video, > 0 = số phút
  int henGio = 0;
  DateTime? _henLuc;
  Timer? _hen;

  final _suKien = StreamController<({String chu, String? nutChu, VoidCallback? nut})>.broadcast();
  Stream<({String chu, String? nutChu, VoidCallback? nut})> get suKien => _suKien.stream;

  // 1.6.7: lồng tiếng (phần chạy ở LongTieng.kt)
  bool longTieng = false, tuOnDinh = true;
  String giongLt = 'may:0', _khoaGem = '', _modelGem = '';   // 1.6.8: "may:<n>" | "gem:<Tên>"
  List<String> dsGiongMay = const [];
  List<String> _vongDat = const [];                          // 1.6.9: thứ tự dự phòng tự sắp (rỗng = tự tính)
  int get soGiongMay => dsGiongMay.isEmpty ? 1 : dsGiongMay.length;
  /// Thứ tự dự phòng đang dùng (số 1 = giọng chính).
  List<String> get vongLt => _vongDat.isNotEmpty && _vongDat.first == giongLt ? _vongDat : vongGiongLt(giongLt, soGiongMay, true);
  double tocGiong = 1, amGiong = 1, gocKhiNoi = 0.15;
  Map ltTT = const {};
  Timer? _hoiLt;

  // S8
  bool tuPhatTiep = true;
  List<VideoYt> lienQuan = const []; // video liên quan của video đang phát (màn phát đặt vào)
  StreamSubscription? _ngheHet;
  bool _daBaoHet = false;
  Timer? _demPhatTiep;

  /// Màn phát đặt hàm này để chuyển sang video kế (S4) khi màn đang mở.
  void Function(VideoYt v)? moTiepTrenMan;

  KhungPhatThem? get them => khung is KhungPhatThem ? khung as KhungPhatThem : null;
  bool get coMini => khung != null && !manMo;
  String get id => video?.id ?? '';

  Future<void> napCaiDat() async {
    try {
      final p = await SharedPreferences.getInstance();
      tocDo = p.getDouble('tocDoPhat') ?? 1;
      _tocChung = tocDo;
      boIm = p.getBool('boIm') ?? false;
      giaiMa = p.getString('giaiMa') ?? 'tu';
      pdTrenHinh = p.getBool('pdTrenHinh') ?? false;
      uuTienHdr = p.getBool('uuTienHdr') ?? true;
      lechAm = p.getInt('lechAm') ?? 0;
      tocRieng = docTocRieng(p.getString('tocRieng'));
      phuDeBat = p.getBool('phuDeBat') ?? true;
      canBang = p.getBool('canBang') ?? false;
      hocTap = p.getBool('hocTap') ?? false;
      tuPhatTiep = p.getBool('tuPhatTiep') ?? true;
      longTieng = p.getBool('longTieng') ?? false;
      giongLt = p.getString('giongLt') ?? ((p.getBool('giongNam') ?? false) ? 'may:1' : 'may:0');   // V7: chuyển từ Nữ/Nam cũ
      tuOnDinh = p.getBool('tuOnDinh') ?? true;
      _vongDat = p.getStringList('vongLt') ?? const [];
      _khoaGem = await KhoKhoa.doc(p, 'aiKhoa_gemini'); // 1.6.14 E
      _modelGem = p.getString('gModelGemini') ?? '';
      tocGiong = p.getDouble('tocGiong') ?? 1;
      amGiong = p.getDouble('amGiong') ?? 1;
      gocKhiNoi = p.getDouble('gocKhiNoi') ?? 0.15;
      _guiCauHinhLt();
      _bao();
    } catch (_) {}
  }

  /// Lấy trình phát cho video [v]: cùng video đang phát → dùng lại (S1); khác → đóng cái cũ (S2).
  KhungPhat moKhung(VideoYt v, int batDauMs, TaoKhungPhat tao) {
    final k = khung;
    if (k != null && video?.id == v.id) {
      if ((v.ten.isNotEmpty)) video = v;
      HopDen.ghi('TT', 'Mở lại video đang phát ${v.id} ở ${ms ~/ 1000}s');
      return k;
    }
    if (_pdHien != null && _pdHien!.id != v.id) _pdHien = null; // 1.9.9 HD1: phụ đề của bài trước không được sót lại cho bài mới
    final nenCu = them?.nen ?? false; // 1.9.9 L3: đang Phát nền → bài mới cũng Phát nền (lõi cũng giữ, gửi lại cho chắc)
    _dongKhung();
    lapLai = false; // mục 7: lặp lại chỉ cho video đang xem
    final db = DichBai.ban;
    if (db.tienDo.dang && db.tienDo.id.isNotEmpty && db.tienDo.id != v.id) {
      HopDen.ghi('TT', 'Đổi sang video ${v.id} → dừng dịch video ${db.tienDo.id} (giữ phần đã dịch)');
      db.dung();
    }
    video = v;
    ms = batDauMs;
    final kk = tao(v.id, batDauMs);
    khung = kk;
    final t = them;
    tocDo = tocRieng[v.id] ?? _tocChung; // Đ4
    if (t != null && nenCu) t.datNen(true);
    if (t != null) t.tocDo(tocDo); // 1.9.9 L5: gửi cả 1x (trình phát dùng chung giữ tốc độ của video trước)
    if (t != null && canBang) _guiCanBang(true);
    if (t != null) {
      DongCoKenh.goi('pgGiaiMa', {'che': giaiMa, 'napLai': false});
      DongCoKenh.goi('pgUuTienHdr', {'co': uuTienHdr});
      DongCoKenh.goi('pgBoIm', {'co': boIm});
      DongCoKenh.goi('pgLechTieng', {'ms': lechAm});
    }
    _nghe = kk.viTriMs.listen(_doiViTri);
    _daBaoHet = false;
    lienQuan = const [];
    _dungDem();
    if (kk is BaoHet) _ngheHet = (kk as BaoHet).ketThuc.listen((_) => _hetVideo());
    if (longTieng) _batLt();
    _bao();
    return kk;
  }

  void _doiViTri(int m) {
    // 1.9.9 L4: trình phát thật báo hết bằng sự kiện (BaoHet) → cờ "đã báo hết" trước không bao giờ được gỡ;
    //  người dùng tua lại / Huỷ rồi xem lại tới cuối thì lần hết sau bị bỏ qua. Giờ: sau khi hết, vị trí đổi (tua, phát lại) là gỡ cờ
    //  (lúc đứng ở cuối bài trình phát báo mãi một vị trí; lõi chỉ báo "hết" khi chuyển từ đang phát sang hết nên không báo trùng).
    if (_daBaoHet && khung is BaoHet && (m - ms).abs() > 500) _daBaoHet = false;
    ms = m;
    final t = them;
    if (t != null && khung is! BaoHet) {
      if (t.daHet) {
        _hetVideo();
      } else {
        _daBaoHet = false;
      }
    }
    if (coMini) _bao();
  }

  void _hetVideo() {
    if (_daBaoHet) return; // S8: mỗi lần hết chỉ một lần
    _daBaoHet = true;
    if (clip || lapLai) {
      HopDen.ghi('TT', '${clip ? 'Clip' : 'Lặp lại'}: hết → phát lại từ đầu');
      khung?.tuaToi(0);
      them?.chay(true);
      _daBaoHet = false;
      return;
    }
    if (henGio == -1) {
      // S4
      HopDen.ghi('TT', 'Hẹn giờ "hết video": dừng');
      datHenGio(0);
      return;
    }
    if (hangCho.isNotEmpty) {
      final v = layDauHangCho();
      HopDen.ghi('TT', 'Hết video → phát tiếp trong hàng chờ: ${v.id} (còn ${hangCho.length})');
      _phatTiep(v);
      return;
    }
    if (!tuPhatTiep) return;
    final cu = video;
    // 1.9.4: bỏ video trùng tên (bản đăng lại) và ưu tiên video chưa xem
    LichSu.doc().then((ls) {
      if (video?.id != cu?.id || cu == null) return; // đã sang video khác trong lúc đọc lịch sử
      final v = chonTiep(lienQuan, cu, {for (final m in ls) m.v.id});
      if (v == null) {
        HopDen.ghi('TT', 'Hết video, chưa có video liên quan để tự phát tiếp');
        return;
      }
      HopDen.ghi('TT', 'Hết video → đếm 5 giây rồi tự phát ${v.id}');
      _dungDem(bao: false);
      sapTiep = v;
      _demPhatTiep = Timer(Duration(milliseconds: msDemTiep), () {
        sapTiep = null;
        _phatTiep(v);
      });
      _bao();
      // 1.9.4 mẫu B: trên màn phát là màn kết thúc trong khung video; chỉ khi đang thu nhỏ mới báo bằng dòng chữ
      if (!manMo) {
        _suKien.add((
          chu: 'Phát tiếp sau 5 giây: ${v.ten}',
          nutChu: 'Huỷ',
          nut: huyPhatTiep,
        ));
      }
    });
  }

  /// NỀN1: mở app lại → màn phát (nếu còn mở) chuyển sang video đang phát thật.
  void veTuNen() {
    final v = _choDoiMan;
    _choDoiMan = null;
    if (v == null || video?.id != v.id) return; // trong lúc nền đã sang video khác nữa → lần sau xử lý
    final f = moTiepTrenMan;
    if (!manMo || f == null) return;
    HopDen.ghi('TT', 'Mở app lại → màn phát sang video ${v.id} (đã tự phát lúc chạy nền)');
    f(v);
  }

  /// 1.9.4: video sắp tự phát tiếp (đang đếm 5 giây) — màn phát vẽ màn kết thúc theo biến này.
  VideoYt? sapTiep;
  static const msDemTiep = 5000;

  void huyPhatTiep() {
    if (sapTiep == null) return;
    HopDen.thaoTac('Huỷ tự phát tiếp');
    _dungDem();
  }

  void phatTiepNgay() {
    final v = sapTiep;
    if (v == null) return;
    HopDen.thaoTac('Bấm phát tiếp ngay: ${v.id}');
    _dungDem(bao: false);
    _phatTiep(v);
  }

  void _dungDem({bool bao = true}) {
    _demPhatTiep?.cancel();
    final co = sapTiep != null;
    sapTiep = null;
    if (bao && co) _bao();
  }

  // 1.9.9 NỀN1: app đang chạy nền (tắt màn hình, phát nền) → máy không vẽ khung hình nên không đổi màn được.
  //  Trước đây vẫn gọi đổi màn → lệnh đứng chờ tới khi mở app lại → bài kế KHÔNG phát.
  //  Giờ: đổi video ngay ở trình phát (như khi đang ở thanh nhỏ), nhớ video đó; mở app lên thì màn phát tự sang video này
  //  (màn mới dùng lại trình phát đang chạy, không phát lại từ đầu).
  static bool Function() dangChayNen = () {
    final s = WidgetsBinding.instance.lifecycleState;
    return s != null && s != AppLifecycleState.resumed;
  };
  VideoYt? _choDoiMan;
  _NgheVongDoi? _ngheVd;

  void _phatTiep(VideoYt v) {
    final f = moTiepTrenMan;
    final nen = dangChayNen();
    if (manMo && f != null && !nen) {
      f(v);
    } else {
      if (manMo && nen) {
        _choDoiMan = v;
        _ngheVd ??= _NgheVongDoi(this)..gan();
        HopDen.ghi('TT', 'Đang chạy nền → đổi video ngay ở trình phát: ${v.id}, mở app lên sẽ sang màn video này');
      }
      LichSu.ghi(video!, ms);
      final cu = video!; // 1.9.9 L7: bài tự chuyển lúc nền / thanh nhỏ cũng vào "Video trước"
      if (cu.id != v.id) {
        daQua
          ..removeWhere((x) => x.id == cu.id)
          ..add(cu);
        if (daQua.length > 30) daQua.removeAt(0);
      }
      moKhung(v, 0, taoKhungMacDinh);
      pd = null;
      NguonThem.thongTin(v.id).then((t) {
        if (t != null && id == v.id) lienQuan = LocVideo.loc(t.lienQuan); // để video sau nữa cũng tự phát tiếp
      });
    }
  }

  // ---------- 1.6.7: lồng tiếng ----------
  /// Bật/tắt lồng tiếng (nhớ cho các video sau). Chỉ chạy với trình phát không quảng cáo.
  Future<void> datLongTieng(bool bat) async {
    longTieng = bat;
    HopDen.thaoTac(bat ? 'Bật lồng tiếng' : 'Tắt lồng tiếng');
    if (bat) {
      _batLt();
    } else {
      _hoiLt?.cancel();
      ltTT = const {};
      DongCoKenh.goi('ltTat');
    }
    _bao();
    try {
      await (await SharedPreferences.getInstance()).setBool('longTieng', bat);
    } catch (_) {}
  }

  void _batLt() {
    if (video == null) return;
    if (_pdHien != null && _pdHien!.id == id && daLaTiengDich) { // 1.9.7: báo 1 lần mỗi video, khỏi tưởng nút hỏng
      if (_daBaoTiengDich != id) {
        _daBaoTiengDich = id;
        _suKien.add((chu: 'Video đã nói đúng ngôn ngữ bạn chọn, không cần lồng tiếng', nutChu: null, nut: null));
      }
      return;
    }
    final t = them;
    if (t != null && !t.laGoc) {
      _suKien.add((chu: 'Lồng tiếng cần trình phát không quảng cáo; video này đang dùng trình phát chính thức', nutChu: null, nut: null));
      return;
    }
    _guiCauHinhLt();
    DongCoKenh.goi('ltBat', {'id': id, 'goc': goc, 'dich': dich});
    _hoiLt?.cancel();
    _hoiLt = Timer.periodic(const Duration(seconds: 2), (_) async {
      if (!longTieng) return;
      try {
        final r = await DongCo.kenh.invokeMethod<Map>('ltTrangThai');
        if (r != null) {
          ltTT = r;
          _bao();
        }
      } catch (_) {}
    });
  }

  void _guiCauHinhLt() => DongCoKenh.goi('ltCauHinh', {
        'giong': giongLt, 'tuOnDinh': tuOnDinh, 'vong': _vongDat.isNotEmpty && _vongDat.first == giongLt ? _vongDat : <String>[], 'khoaGem': _khoaGem, 'modelGem': _modelGem,
        'toc': tocGiong, 'amGiong': amGiong, 'gocNoi': gocKhiNoi,
      });

  bool get coKhoaGem => _khoaGem.trim().isNotEmpty;

  /// 1.6.8: danh sách giọng tiếng Việt trong máy (tên kỹ thuật, chỉ để đếm và ghi hộp đen).
  Future<void> taiDsGiongMay() async {
    try {
      final r = await DongCo.kenh.invokeMethod<List>('ltDsGiong');
      dsGiongMay = (r ?? const []).map((e) => '$e').toList();
      _bao();
    } catch (_) {}
  }

  /// Nghe thử một giọng; trả "" nếu được, không thì lý do.
  Future<String> ngheThuLt(String ma) async {
    HopDen.thaoTac('Nghe thử giọng $ma');
    try {
      return await DongCo.kenh.invokeMethod<String>('ltNgheThu', {'giong': ma}) ?? '';
    } catch (e) {
      return '$e';
    }
  }

  Future<void> datGiongLt({String? giong, List<String>? vong, bool? tuDong, double? toc, double? am, double? goc}) async {
    if (vong != null && vong.isNotEmpty) {                    // 1.6.9: tự sắp thứ tự — số 1 là giọng chính
      HopDen.thaoTac('Thứ tự dự phòng: ${vong.join(' > ')}');
      _vongDat = vong;
      giong = vong.first;
    } else if (giong != null && giong != giongLt) {
      _vongDat = [giong, ...vongLt.where((x) => x != giong)];   // chạm giọng → lên số 1
    }
    if (giong != null && giong != giongLt) HopDen.thaoTac('Đổi giọng lồng tiếng → $giong');
    giongLt = giong ?? giongLt;
    tuOnDinh = tuDong ?? tuOnDinh;
    tocGiong = toc ?? tocGiong;
    amGiong = am ?? amGiong;
    gocKhiNoi = goc ?? gocKhiNoi;
    _guiCauHinhLt();
    _bao();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('giongLt', giongLt);
      await p.setStringList('vongLt', _vongDat);
      await p.setBool('tuOnDinh', tuOnDinh);
      await p.setDouble('tocGiong', tocGiong);
      await p.setDouble('amGiong', amGiong);
      await p.setDouble('gocKhiNoi', gocKhiNoi);
    } catch (_) {}
  }

  Future<void> datTuPhatTiep(bool bat) async {
    tuPhatTiep = bat;
    if (!bat) _dungDem();
    HopDen.thaoTac(bat ? 'Bật tự phát tiếp' : 'Tắt tự phát tiếp');
    _bao();
    try {
      await (await SharedPreferences.getInstance()).setBool('tuPhatTiep', bat);
    } catch (_) {}
  }

  /// Báo lại cho các nơi đang vẽ (thanh nhỏ vừa bấm dừng / phát tiếp).
  void baoDoi() => _bao();

  /// Báo đổi; đang giữa lúc vẽ (vd màn phát mở) thì đợi vẽ xong mới báo, tránh lỗi "setState during build".
  bool _choBao = false;
  void _bao() {
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      if (_choBao) return;
      _choBao = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _choBao = false;
        notifyListeners();
      });
      return;
    }
    notifyListeners();
  }

  /// Rời màn phát: trình phát không quảng cáo thì chạy tiếp ở thanh nhỏ; trình phát chính thức thì đóng (S3).
  void roiMan(KhungPhat cuaMan) {
    _soManMo = (_soManMo - 1).clamp(0, 99);
    if (!identical(cuaMan, khung)) return; // màn này đã nhường cho video khác
    if (manMo) return;
    moTiepTrenMan = null;
    final t = them;
    if (t == null || !t.laGoc) {
      dong();
      return;
    }
    if (video != null) LichSu.ghi(video!, ms);
    HopDen.ghi('TT', 'Rời màn phát → thanh phát nhỏ (${video?.id})');
    _bao();
  }

  void vaoMan() {
    _soManMo++;
    _bao();
  }

  void _dongKhung() {
    _nghe?.cancel();
    _nghe = null;
    _ngheHet?.cancel();
    _ngheHet = null;
    _dungDem();
    if (video != null && khung != null && !clip) LichSu.ghi(video!, ms); // clip lướt qua không ghi lịch sử
    khung?.dong();
    khung = null;
  }

  void dong() {
    if (khung == null && video == null) return;
    HopDen.ghi('TT', 'Đóng video ${video?.id}');
    _hoiLt?.cancel();
    ltTT = const {};
    _dongKhung();
    video = null;
    pd = null;
    hangCho.clear();
    doiHangCho++;
    datHenGio(0);
    _bao();
  }

  // 1.9.9 X8: hàng chờ đến từ một danh sách phát (album, Xem sau, danh sách tự tạo). Người dùng mở một video
  //  ngoài danh sách đó (Trang chủ, Tìm kiếm…) → bỏ phần còn lại, để bài sau đó là video liên quan chứ không bị kéo về album cũ.
  //  Không bỏ khi: mở bài lấy từ hàng chờ, mở lại bài đang phát, bấm Video trước, mở bài đang nằm trong hàng chờ.
  bool hangChoTuDs = false;
  /// Tăng mỗi khi hàng chờ được làm mới hoặc bị bỏ (để việc nối trang sau của danh sách cũ biết mà dừng).
  int doiHangCho = 0;
  String? _layTuHangCho;

  /// Lấy bài đầu hàng chờ (tự phát tiếp, nút Video tiếp theo).
  VideoYt layDauHangCho() {
    final v = hangCho.removeAt(0);
    _layTuHangCho = v.id;
    if (hangCho.isEmpty) hangChoTuDs = false;
    return v;
  }

  void moNgoaiHangCho(String id, {bool lui = false}) {
    if (lui) return;
    if (id == _layTuHangCho || id == video?.id || hangCho.any((x) => x.id == id)) return;
    doiHangCho++; // L9: việc nối trang sau của danh sách cũ dừng lại
    if (!hangChoTuDs) return;
    HopDen.ghi('TT', 'Mở video ngoài danh sách phát → bỏ ${hangCho.length} bài còn lại của danh sách');
    hangCho.clear();
    hangChoTuDs = false;
    _bao();
  }

  void themHangCho(VideoYt v) {
    hangCho.removeWhere((x) => x.id == v.id);
    hangCho.add(v);
    HopDen.thaoTac('Phát tiếp theo: ${v.id} (hàng chờ ${hangCho.length})');
    _bao();
  }

  // ---------- cài đặt ----------
  Future<void> datTocDo(double t) async {
    tocDo = t;
    them?.tocDo(t);
    HopDen.thaoTac('Tốc độ ${t}x');
    _bao();
    try {
      final p = await SharedPreferences.getInstance();
      if (nhoTocVideo) {
        tocRieng[id] = t; // Đ4
        await p.setString('tocRieng', vietTocRieng(tocRieng));
      } else {
        _tocChung = t;
        await p.setDouble('tocDoPhat', t);
      }
    } catch (_) {}
  }

  /// Đ4: bật = nhớ tốc độ đang dùng cho video này; tắt = về tốc độ chung.
  Future<void> datNhoToc(bool bat) async {
    if (id.isEmpty) return;
    HopDen.thaoTac(bat ? 'Nhớ tốc độ ${tocDo}x cho $id' : 'Bỏ nhớ tốc độ cho $id');
    if (bat) {
      tocRieng.remove(id);
      tocRieng[id] = tocDo; // đưa xuống cuối (mới nhất)
      while (tocRieng.length > 200) {
        tocRieng.remove(tocRieng.keys.first);
      }
    } else {
      tocRieng.remove(id);
      tocDo = _tocChung;
      them?.tocDo(tocDo);
    }
    _bao();
    try {
      await (await SharedPreferences.getInstance()).setString('tocRieng', vietTocRieng(tocRieng));
    } catch (_) {}
  }

  Future<void> datPdTrenHinh(bool bat) async {
    pdTrenHinh = bat;
    HopDen.thaoTac(bat ? 'Bật phụ đề trên hình' : 'Tắt phụ đề trên hình');
    _bao();
    try {
      await (await SharedPreferences.getInstance()).setBool('pdTrenHinh', bat);
    } catch (_) {}
  }

  Future<void> datGiaiMa(String che) async {
    giaiMa = che;
    DongCoKenh.goi('pgGiaiMa', {'che': che});
    HopDen.thaoTac('Giải mã: $che');
    _bao();
    try {
      await (await SharedPreferences.getInstance()).setString('giaiMa', che);
    } catch (_) {}
  }

  Future<void> datUuTienHdr(bool bat) async {
    uuTienHdr = bat;
    DongCoKenh.goi('pgUuTienHdr', {'co': bat});
    HopDen.thaoTac(bat ? 'Bật ưu tiên HDR' : 'Tắt ưu tiên HDR');
    _bao();
    try {
      await (await SharedPreferences.getInstance()).setBool('uuTienHdr', bat);
    } catch (_) {}
  }

  Future<void> datBoIm(bool bat) async {
    boIm = bat;
    DongCoKenh.goi('pgBoIm', {'co': bat});
    HopDen.thaoTac(bat ? 'Bật bỏ qua im lặng' : 'Tắt bỏ qua im lặng');
    _bao();
    try {
      await (await SharedPreferences.getInstance()).setBool('boIm', bat);
    } catch (_) {}
  }

  Future<void> datLechAm(int ms) async {
    lechAm = ms.clamp(-2000, 2000);
    DongCoKenh.goi('pgLechTieng', {'ms': lechAm});
    HopDen.thaoTac('Lệch tiếng ${lechAm}ms');
    _bao();
    try {
      await (await SharedPreferences.getInstance()).setInt('lechAm', lechAm);
    } catch (_) {}
  }

  void datLechPd(int ms) {
    if (id.isEmpty) return;
    _lechPd[id] = ms.clamp(-30000, 30000);
    HopDen.thaoTac('Lệch phụ đề ${_lechPd[id]}ms ($id)');
    _bao();
  }

  Future<void> datPhuDe(bool bat) async {
    phuDeBat = bat;
    HopDen.thaoTac(bat ? 'Bật phụ đề' : 'Tắt phụ đề');
    _bao();
    try {
      await (await SharedPreferences.getInstance()).setBool('phuDeBat', bat);
    } catch (_) {}
  }

  void _guiCanBang(bool co) {
    try {
      DongCoKenh.goi('pgCanBang', {'co': co});
    } catch (_) {}
  }

  Future<void> datCanBang(bool bat) async {
    canBang = bat;
    _guiCanBang(bat);
    HopDen.thaoTac(bat ? 'Bật cân bằng tiếng nói' : 'Tắt cân bằng tiếng nói');
    _bao();
    try {
      await (await SharedPreferences.getInstance()).setBool('canBang', bat);
    } catch (_) {}
  }

  Future<void> datHocTap(bool bat) async {
    hocTap = bat;
    HopDen.thaoTac(bat ? 'Bật chế độ học' : 'Tắt chế độ học');
    _bao();
    try {
      await (await SharedPreferences.getInstance()).setBool('hocTap', bat);
    } catch (_) {}
  }

  /// S5: 0 tắt, -1 hết video, > 0 số phút.
  void datHenGio(int phut) {
    _hen?.cancel();
    _hen = null;
    henGio = phut;
    _henLuc = null;
    if (phut > 0) {
      _henLuc = DateTime.now().add(Duration(minutes: phut));
      _hen = Timer(Duration(minutes: phut), () {
        HopDen.ghi('TT', 'Hẹn giờ tắt: hết $phut phút → tạm dừng');
        _dungDem(bao: false); // 1.9.9 X5: đang đếm 5 giây phát tiếp thì huỷ luôn, không tự phát bài mới sau khi đã tắt
        them?.chay(false);
        henGio = 0;
        _henLuc = null;
        _bao();
      });
    }
    if (phut != 0) HopDen.thaoTac('Hẹn giờ tắt: ${phut == -1 ? 'hết video' : '$phut phút'}');
    _bao();
  }

  /// Còn bao lâu tới giờ tắt (để hiện "Tắt sau 28 phút").
  String get conHenGio {
    if (henGio == -1) return 'hết video';
    final l = _henLuc;
    if (l == null) return '';
    final p = l.difference(DateTime.now()).inMinutes + 1;
    return '$p phút';
  }

  /// Câu phụ đề tại [m] để hiện ở thanh nhỏ: tiếng Việt nếu có, không thì câu gốc.
  String cauTai(int m) {
    final p = pd;
    if (p == null || !phuDeBat) return '';
    final b = DichBai.ban.cua(p.id);
    final ds = b?.cau ?? p.doan;
    final i = cauDangNoi(ds, m);
    if (i < 0 || i >= ds.length) return '';
    final vi = b != null && i < b.vi.length ? b.vi[i] : '';
    return vi.isNotEmpty ? vi : ds[i].chu;
  }

  /// Bài kiểm tra: về trạng thái đầu.
  @visibleForTesting
  void datLai() {
    _dongKhung();
    _choDoiMan = null;
    video = null;
    pd = null;
    _soManMo = 0;
    clip = false;
    hangCho.clear();
    hangChoTuDs = false;
    _layTuHangCho = null;
    _hen?.cancel();
    henGio = 0;
    tocDo = 1;
    _tocChung = 1;
    tocRieng = {};
    _lechPd.clear();
    boIm = false;
    lechAm = 0;
    giaiMa = 'tu';
    uuTienHdr = true;
    pdTrenHinh = false;
    phuDeBat = true;
    canBang = false;
    hocTap = false;
    tuPhatTiep = true;
    lienQuan = const [];
    moTiepTrenMan = null;
    _dungDem();
    _daBaoHet = false;
  }
}

/// Dùng lại cho mọi nơi cần mở video có lệnh đặc biệt sau khi mở (menu ⋮: phát nền / cửa sổ nhỏ).
enum CheDoMo { thuong, nen, nho }


/// Gọi lõi không chờ (lỗi kênh trong bài kiểm tra thì bỏ qua).
class DongCoKenh {
  static void goi(String ham, [Map<String, Object?>? ts]) => DongCo.kenh.invokeMethod(ham, ts).catchError((_) => null);
}


// ---------- 1.6.8: giọng lồng tiếng (giữ giống VongGiong.kt) ----------
String tenGiongLt(String ma) => ma.startsWith('gem:') ? ma.substring(4) : 'Giọng máy ${(int.tryParse(ma.split(':').last) ?? 0) + 1}';

/// Vòng giọng: giọng chọn + (tự động) 2 giọng Gemini cùng giới + giọng máy kế bên. Giọng máy luôn cuối.
List<String> vongGiongLt(String chon, int soMay, bool tuDong) {
  final c = chon.startsWith('gem:') || chon.startsWith('may:') ? chon : 'may:0';
  if (!tuDong) return [c];
  final n = soMay < 1 ? 1 : soMay;
  final kq = [c];
  final laGem = c.startsWith('gem:');
  if (laGem) {
    final gt = kGiongGemini.where((g) => g.ten == c.substring(4)).map((g) => g.gioiTinh).firstOrNull ?? 'nu';
    kq.addAll(kGiongGemini.where((g) => g.gioiTinh == gt && g.ten != c.substring(4)).take(2).map((g) => 'gem:${g.ten}'));
  }
  final dau = laGem ? 0 : (int.tryParse(c.substring(4)) ?? 0);
  final may = [for (var i = 0; i < n; i++) 'may:$i'].where((m) => !kq.contains(m)).toList()
    ..sort((a, b) => ((int.parse(a.substring(4)) - dau + 100) % n).compareTo((int.parse(b.substring(4)) - dau + 100) % n));
  if (may.isNotEmpty) kq.add(may.first);
  return kq;
}

/// Đ4: "id=1.25;id2=0.75" (thứ tự = cũ → mới).
Map<String, double> docTocRieng(String? s) {
  final m = <String, double>{};
  for (final p in (s ?? '').split(';')) {
    final i = p.lastIndexOf('=');
    if (i <= 0) continue;
    final v = double.tryParse(p.substring(i + 1));
    if (v != null && v >= 0.25 && v <= 3) m[p.substring(0, i)] = v;
  }
  return m;
}

String vietTocRieng(Map<String, double> m) => [for (final e in m.entries) '${e.key}=${e.value}'].join(';');


/// 1.9.4: chọn video tự phát tiếp — bỏ chính video vừa xem và video trùng tên (bản đăng lại),
/// ưu tiên video chưa có trong lịch sử; tất cả đã xem thì lấy video đầu tiên hợp lệ.
VideoYt? chonTiep(List<VideoYt> lienQuan, VideoYt cu, Set<String> daXem) {
  String chuan(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
  final ten = chuan(cu.ten);
  final hopLe = lienQuan.where((x) => x.id != cu.id && (ten.isEmpty || chuan(x.ten) != ten)).toList();
  return hopLe.where((x) => !daXem.contains(x.id)).firstOrNull ?? hopLe.firstOrNull;
}
