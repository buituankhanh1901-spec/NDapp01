// MÀN PHÁT VIDEO TRONG APP (1.6.1): 3 kiểu A/B/C dùng chung một khung phát, nút đổi kiểu, phụ đề khớp giờ.
// Mẫu đã duyệt: mau-trinh-phat-2.png. Phụ đề và nút luôn nằm NGOÀI khung video.
// 1.6.2: có bản dịch thì dùng câu đã gộp + dòng tiếng Việt (tiếng Việt to, câu gốc nhỏ bên dưới); câu chưa dịch hiện câu gốc.
// Đang dịch ở nền thì câu dịch xong hiện ngay, không cần mở lại.
// 1.6.5 (mẫu đã duyệt HgRWvMJAXVHd4ik4TKVcnh): trình phát không quảng cáo (tự về trình phát chính thức khi lỗi),
// hàng 4 nút icon dưới video (Dịch, Thu nhỏ, Phát nền, Kiểu), xem ngang có phụ đề 1 hoặc 2 dòng, cửa sổ nhỏ.
// LỖI DỰ KIẾN 1.6.5 (test/trinh_phat_test.dart, mã M…):
//  M1 mở từ trang chủ chưa có phụ đề → video phát ngay, phụ đề lấy ở nền; không có phụ đề → nút Dịch báo bằng lời
//  M2 mở từ Chia sẻ (tuDich) → lấy phụ đề xong tự bấm Dịch một lần
//  M3 xem ngang: video phủ kín, phụ đề đè đáy video, chạm để hiện/ẩn nút (tự ẩn sau 3 giây), nhớ 1/2 dòng
//  M4 đang ở cửa sổ nhỏ → chỉ vẽ video + phụ đề (không nút, không danh sách)
//  M5 ghi lịch sử xem (chỗ đang xem) mỗi 10 giây và lúc đóng, để có "Xem tiếp"
//  M6 rời màn phát → trả lại xoay màn hình và thanh hệ thống như cũ
// 1.6.6: trình phát nằm ở PhienPhat (rời màn vẫn chạy ở thanh nhỏ); thẻ Phụ đề | Tiếp theo; dòng kênh + Theo dõi;
// nút ⋮; nút phụ đề (CC); bánh răng (tốc độ, hẹn giờ, bỏ qua tài trợ); dịch ưu tiên chỗ đang xem.
//  M7 tắt phụ đề → ẩn chữ trên video (ngang, cửa sổ nhỏ, thanh nhỏ) và danh sách câu; bản dịch vẫn chạy
//  M8 thông tin kênh / video liên quan lỗi → vẫn xem được, thẻ Tiếp theo báo bằng lời
//  M9 đang dịch: mỗi 10 giây báo lõi chỗ đang xem để dịch trước khoảng phía trước (cuốn chiếu)
//  M10 mở bằng menu "Phát nền" / "Cửa sổ nhỏ" → bật đúng chế độ khi trình phát đã chạy
//  M11 chạm 2 lần nửa trái video → lùi 5 giây, nửa phải → tới 5 giây (chạm liên tiếp thì cộng dồn 10, 15…); không lùi quá 0
// 1.6.6.1:
//  M12 giữ ngón tay trên video → phát 2x, thả ra → về tốc độ đang chọn
//  M13 xem ngang: vuốt dọc cạnh trái chỉnh độ sáng, cạnh phải chỉnh âm lượng máy (khúc giữa không ăn vuốt)
//  M14 khoá màn: chặn mọi chạm và nút Quay lại; chạm thì hiện nút mở khoá 3 giây
//  M15 giữ tay vào một câu → bảng: Lặp câu này / Lặp từ câu đang lặp tới đây (A–B) / Lưu vào sổ tay / Chép câu;
//      đang lặp mà tua ra xa quá 3 giây sau đoạn → thôi lặp
//  M16 chế độ học: ẩn tiếng Việt, che một từ tiếng Anh dài nhất; nút mắt để xem từng câu
//  M17 lượt thích / không thích (Return YouTube Dislike) dưới tên kênh; lỗi → không hiện
import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'dart:typed_data';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'bao_nhe.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cau_hinh.dart';
import 'chu.dart';
import 'dich_bai.dart';
import 'dong_co.dart';
import 'hop_den.dart';
import 'khung_phat_goc.dart';
import 'man_hinh_youtube.dart' show moVideoYt;
import 'menu_video.dart';
import 'giong_lt.dart';
import 'phien_phat.dart';
import 'phu_de_truot.dart';
import 'srt.dart';
import 'thanh_tien_do_k.dart';
import 'man_hinh_video.dart' show gioPhut;
import 'trinh_phat.dart';
import 'youtube.dart';
import 'k_dich_vu.dart';
import 'thu_vien.dart';
import 'man_thu_vien.dart' show chuyenVaoRiengTu;
import 'cai_dat_phien_dich.dart' show CaiDatPhienDich;
import 'trang_k.dart' show MauK;
import 'man_hinh_youtube.dart' show chuDeToi;
import 'anh_mang.dart';

part 'man_hinh_phat_k.dart';
part 'man_hinh_phat_dot1.dart';
part 'man_hinh_phat_dot2.dart';
part 'man_hinh_phat_dot3.dart';

class ManHinhPhat extends StatefulWidget {
  final PhuDeVideo pd;
  final int batDauMs;
  final String dich;
  final TaoKhungPhat?
      taoKhung; // null = taoKhungMacDinh (bài kiểm tra thay bằng khung giả)
  final String goc; // tiếng trong video (để lấy phụ đề khi mở chưa có)
  final VideoYt?
      video; // tên, kênh, ảnh, độ dài (từ trang chủ / tìm kiếm) để ghi lịch sử
  final bool tuDich; // M2
  final CheDoMo cheDo; // M10
  const ManHinhPhat(
      {super.key,
      required this.pd,
      this.batDauMs = 0,
      this.dich = 'vi',
      this.taoKhung,
      this.goc = 'en',
      this.video,
      this.tuDich = false,
      this.cheDo = CheDoMo.thuong});
  @override
  State<ManHinhPhat> createState() => _ManHinhPhatState();
}

class _ManHinhPhatState extends State<ManHinhPhat> {
  late PhuDeVideo _pd = widget.pd;
  bool _dangLayPhuDe = false;
  late final KhungPhat _khung;
  KhungPhatThem? get _them =>
      _khung is KhungPhatThem ? _khung as KhungPhatThem : null;
  bool _ngangBat = false; // bấm nút xem ngang
  bool _vuaNgang = false; // lần vẽ gần nhất là màn ngang (điện thoại xoay)
  bool _haiDong = false; // M3
  bool _hienNut = true;
  // 1.8.0 đợt 1
  bool _chop = false; // chớp trắng khi chụp khung hình
  double _pdNang = 0; // phụ đề trên video (xem ngang): đã kéo lên bao nhiêu px so với chỗ mặc định
  bool _keoPd = false;
  double _pdNangLuc = 0;
  double _pdNangDoc = 0, _pdNangDocLuc = 0; // 1.9.1: phụ đề trên hình ở màn dọc
  int _nhay = 0; // vừa vuốt nhảy câu: -1 câu trước, 1 câu sau (hiện giờ của câu giữa màn)
  Timer? _nhayHen;
  static bool _daHoi4g = false;
  MucDaXem? _truocLs; // 1.9.2: video trước lấy từ Lịch sử khi phiên chưa có
  // 1.9.0
  Map _tv = const {}; // đang phát trên TV (TruyenTv)
  Timer? _hoiTvT;
  bool _tvPhuDe = true;
  Map _tepTT = const {}; // dịch file (NgheTep)
  Timer? _hoiTepT;
  static Map _khaNang = const {};
  Timer? _anNut;
  Timer? _ghiLs;
  final _pp = PhienPhat.ban;
  ThongTinVideo? _tt;
  bool _ttLoi = false;
  DateTime _uuTienLuc = DateTime.fromMillisecondsSinceEpoch(0);
  bool _daApCheDo = false;
  final List<StreamSubscription> _nghe = [];
  final _cuon = ScrollController();
  final Map<int, GlobalKey> _khoa = {};
  KieuPhat _kieu = KieuPhat.a; // 1.7.3.2: 3 kiểu hiện phụ đề trong thẻ Song ngữ (A danh sách, B rạp phim, C câu to)
  // ---- 1.7.3 trang xem K (man_hinh_phat_k.dart) ----
  String _theK = 'songngu';
  final _oTimLoi = TextEditingController();
  String _tuTim = '';
  int _khopDang = 0; // B7b: chỗ khớp đang đứng (0-based)
  ThemK? _themK;
  bool _moTaMo = false, _moTaGoc = false;
  String _moTaVi = '';
  String? _tomTat;
  bool _tomTatDang = false;
  String _tomTatLoi = '';
  List<ChuongK> _chuongAi = const [];
  bool _chuongDang = false;
  String _chuongLoi = '';
  List<BinhLuanK>? _bl;
  String? _blTiep;
  bool _blTat = false, _blDang = false;
  String _blLoi = '';
  double _keoXuong = 0;
  final _khoaTheK = GlobalKey(debugLabel: 'theTabK');
  final _khoaDsK = GlobalKey(debugLabel: 'dsK');

  /// Hàng thẻ còn nằm trong khung danh sách (người dùng đang ở phần đầu trang).
  bool get _dangODauK {
    final the = _khoaTheK.currentContext?.findRenderObject();
    final ds = _khoaDsK.currentContext?.findRenderObject();
    if (the is! RenderBox || ds is! RenderBox || !the.attached || !ds.attached) return false;
    final day = the.localToGlobal(Offset(0, the.size.height)).dy;
    return day > ds.localToGlobal(Offset.zero).dy;
  }
  final List<TapGestureRecognizer> _nhanTu = [];
  int _nhanTuCau = -1;
  void _datK(VoidCallback f) {
    if (mounted) setState(f);
  }
  int _ms = 0;
  int _i = -1;
  double _amLuong = 100;
  String _loi = '';
  DateTime _tuCuonLuc = DateTime.fromMillisecondsSinceEpoch(0);
  final _moLuc = DateTime.now();
  bool _daBaoChay = false;

  List<Cau> _ds = const [];
  List<String> _vi = const [];
  List<String> _ngat = const []; // 1.6.6.3: bản dịch còn dấu ngắt vế (kiểu B)
  int _soViDaHien = -1;
  List<DoanHien> _doanB = const [];
  Object? _doanBTu; // dựng lại đoạn khi danh sách câu / bản dịch đổi

  /// Đoạn hiện cho kiểu B (PT1–PT3), dựng lại khi câu hoặc số câu đã dịch đổi.
  List<DoanHien> get _doanHien {
    final khoa = (identityHashCode(_ds), identityHashCode(_ngat), _ngat.where((v) => v.isNotEmpty).length);
    if (_doanBTu != khoa) {
      _doanB = dungDoan(_ds, _ngat, identical(_ds, _pd.doan) ? const [] : _pd.doan);
      _doanBTu = khoa;
    }
    return _doanB;
  }
  final _db = DichBai.ban;

  /// Câu tiếng Việt của câu i ('' = chưa dịch).
  String _viCua(int i) => i >= 0 && i < _vi.length ? _vi[i] : '';

  void _apBanDich(BanDich? b) {
    if (b != null && b.cau.isNotEmpty) {
      _ds = b.cau;
      _vi = b.vi;
      _ngat = b.ngat;
      _soViDaHien = b.xong;
    } else {
      _ds = _pd.doan;
      _vi = const [];
      _ngat = const [];
    }
  }

  void _doiBanDich() {
    final b = _db.cua(_pd.id);
    if (!mounted) return;
    if (b == null || b.cau.isEmpty) {
      setState(() {}); // tiến độ đổi
      return;
    }
    if (identical(b.cau, _ds) && b.xong == _soViDaHien) {
      setState(() {});
      return;
    }
    final doiDs =
        b.cau.length != _ds.length || !identical(_vi, b.vi) && _vi.isEmpty;
    setState(() {
      _apBanDich(b);
      if (doiDs) _khoa.clear();
      _i = cauDangNoi(_ds, _msPd);
    });
    if (doiDs) WidgetsBinding.instance.addPostFrameCallback((_) => _theoCau());
  }

  @override
  void initState() {
    super.initState();
    _apBanDich(_db.cua(_pd.id));
    _db.addListener(_doiBanDich);
    if (_db.cua(_pd.id) == null)
      _db.nap(_pd.id, _pd.ma.isEmpty ? 'en' : _pd.ma, widget.dich);
    if (widget.batDauMs > 0) _db.uuTien(_pd.id, widget.batDauMs);
    if (_vi.isNotEmpty)
      HopDen.ghi(
          'TT', 'Trình phát có bản dịch: $_soViDaHien/${_ds.length} câu');
    final dungLai = _pp.khung != null && _pp.id == _pd.id;
    _khung = _pp.moKhung(
        _video, widget.batDauMs, widget.taoKhung ?? taoKhungMacDinh);
    _pp.vaoMan();
    _pp.goc = widget.goc;
    _pp.dich = widget.dich;
    if (_pd.doan.isNotEmpty) _pp.pd = _pd;
    _ms = dungLai ? _pp.ms : widget.batDauMs;
    _pp.moTiepTrenMan =
        (v) => moVideoYt(context, v, goc: widget.goc, dich: widget.dich);
    _pp.addListener(_doiPhien);
    _nghe.add(_pp.suKien.listen(_suKienPhien));
    _napThongTin();
    _i = cauDangNoi(_ds, _msPd);
    HopDen.ghi('TT',
        'Mở trình phát ${_pd.id} từ ${gioPhut(widget.batDauMs)}, ${_ds.length} câu');
    _nghe.add(_khung.viTriMs.listen(_doiViTri));
    _nghe.add(_khung.loi.listen((l) {
      if (l.isNotEmpty && l != 'thuTk') HopDen.loi('Trình phát lỗi: $l');
      if (mounted) setState(() => _loi = l);
    }));
    _napCaiDat();
    DongCo.dangThuNho.addListener(_doiThuNho);
    _ghiLs =
        Timer.periodic(const Duration(seconds: 10), (_) => _ghiLichSu()); // M5
    _napTruocLs(); // 1.9.2
    _ghiLichSu();
    if (_pd.doan.isEmpty && _pd.loi.isEmpty) _layPhuDe(); // M1
    _henAnNut();
  }

  void _doiThuNho() {
    if (mounted) setState(() {});
  }

  void _doiPhien() {
    if (mounted) setState(() {});
  }

  void _suKienPhien(({String chu, String? nutChu, VoidCallback? nut}) e) {
    if (!mounted) return;
    baoNhe(context, e.chu, nut: e.nut == null ? null : (e.nutChu ?? Chu.hoanTac), bamNut: e.nut, lau: e.nut == null ? const Duration(seconds: 3) : null);
  }

  Future<void> _napThongTin() async {
    if (_laTep) return; // 1.9.0 P1
    thichKhong(_pd.id).then((k) {
      if (mounted && k != null) setState(() => _thich = k); // M17
    });
    final t = await NguonThem.thongTin(_pd.id);
    if (!mounted) return;
    setState(() {
      _tt = t;
      _ttLoi = t == null; // M8
      _lq = LocVideo.loc(t?.lienQuan ?? const []).map(LocVideo.daLam).toList();
    });
    _napK(); // 1.7.3: mô tả, chương, tóm tắt đã lưu
    if (_pp.id == _pd.id) _pp.lienQuan = _lq; // S8
    // 1.7.3.9 chuẩn bị trước: video sẽ phát kế tiếp (hàng chờ, nếu không có thì video liên quan đầu tiên)
    final ke = _pp.hangCho.isNotEmpty ? _pp.hangCho.first : (AnK.loc(_lq).isNotEmpty ? AnK.loc(_lq).first : null);
    if (ke != null) DongCo.kenh.invokeMethod<bool>('ytChuanBi', {'id': ke.id}).catchError((Object _) => false);
    LocVideo.lamDep(_lq).then((x) {
      if (mounted) setState(() => _lq = x);
      if (_pp.id == _pd.id) _pp.lienQuan = x;
    });
    if (t != null && (widget.video?.ten.isEmpty ?? true)) {
      _pp.video = t.v;
      _ghiLichSu();
    }
  }

  // ---------- 1.7.6: nút Video tiếp theo (theo mẫu người dùng gửi) ----------
  /// Video kế: hàng chờ trước, không có thì video liên quan đầu tiên (giống lúc tự phát tiếp).
  VideoYt? get _videoKe => _pp.hangCho.isNotEmpty ? _pp.hangCho.first : AnK.loc(_lq).where((x) => x.id != _pd.id).firstOrNull;

  void _bamKe() {
    final v = _videoKe;
    if (v == null) return;
    HopDen.thaoTac('Bấm Video tiếp theo: ${v.id}');
    if (_pp.hangCho.isNotEmpty && _pp.hangCho.first.id == v.id) _pp.layDauHangCho();
    moVideoYt(context, v, goc: widget.goc, dich: widget.dich);
  }

  /// 1.7.9 Video trước: đã xem quá 3 giây → về đầu video (như các trình phát quen thuộc); còn không → video xem ngay trước đó.
  /// 1.9.2: phiên này chưa có video trước (mới mở app, mở từ Trang chủ…) → lấy video gần nhất trong Lịch sử xem, mở đúng chỗ đã xem dở.
  bool get _coTruoc => _pp.daQua.isNotEmpty || _truocLs != null || _ms > 3000;

  Future<void> _napTruocLs() async {
    final ds = await LichSu.doc();
    final m = ds.where((x) => x.v.id != _video.id && x.v.id != _pd.id).firstOrNull;
    if (mounted && m != null) setState(() => _truocLs = m);
  }

  void _bamTruoc() {
    if (_ms > 3000 || (_pp.daQua.isEmpty && _truocLs == null)) {
      HopDen.thaoTac('Bấm Video trước → về đầu video');
      _tuaToi(0);
      return;
    }
    if (_pp.daQua.isNotEmpty) {
      final v = _pp.daQua.removeLast();
      HopDen.thaoTac('Bấm Video trước: ${v.id}');
      moVideoYt(context, v, goc: widget.goc, dich: widget.dich, lui: true);
      return;
    }
    final m = _truocLs!;
    HopDen.thaoTac('Bấm Video trước (từ Lịch sử): ${m.v.id}');
    moVideoYt(context, m.v, goc: widget.goc, dich: widget.dich, lui: true, ms: m.ms);
  }

  Widget _nutTruoc({double co = 52}) => !_coTruoc
      ? SizedBox(width: co, height: co)
      : Material(
          color: Colors.black.withValues(alpha: 0.55),
          shape: const CircleBorder(),
          child: InkWell(
            key: const Key('nutVideoTruoc'),
            customBorder: const CircleBorder(),
            onTap: _bamTruoc,
            child: Tooltip(
                message: Chu.videoTruoc,
                child: SizedBox(width: co, height: co, child: Icon(Icons.skip_previous_rounded, color: Colors.white, size: co * 0.55))),
          ));

  /// Vòng tròn tối mờ, bấm được 52px; chưa có video kế thì ẩn hẳn (không để nút chết).
  Widget _nutKe({double co = 52}) => _videoKe == null
      ? SizedBox(width: co, height: co)
      : Material(
          color: Colors.black.withValues(alpha: 0.55),
          shape: const CircleBorder(),
          child: InkWell(
            key: const Key('nutVideoKe'),
            customBorder: const CircleBorder(),
            onTap: _bamKe,
            child: Tooltip(
                message: Chu.videoKe,
                child: SizedBox(width: co, height: co, child: Icon(Icons.skip_next_rounded, color: Colors.white, size: co * 0.55))),
          ));

  /// M10: mở từ menu ⋮ với Phát nền / Cửa sổ nhỏ → bật khi trình phát đã chạy.
  void _apCheDo() {
    if (_daApCheDo || widget.cheDo == CheDoMo.thuong) return;
    final t = _them;
    if (t == null || !t.laGoc) return;
    _daApCheDo = true;
    if (widget.cheDo == CheDoMo.nen && !t.nen) _bamPhatNen();
    if (widget.cheDo == CheDoMo.nho) _bamThuNho();
  }

  void _apCheDoTaiCho(CheDoMo c) {
    if (c == CheDoMo.nen) {
      if (!(_them?.nen ?? true)) _bamPhatNen();
    } else if (c == CheDoMo.nho) {
      _bamThuNho();
    }
  }

  VideoYt get _video {
    final v = widget.video ?? _tt?.v;
    final ten = (v?.ten.isNotEmpty ?? false) ? v!.ten : _pd.ten;
    return VideoYt(
        id: _pd.id,
        ten: ten,
        kenh: v?.kenh ?? '',
        anh: v?.anh ?? '',
        giay: (v?.giay ?? 0) > 0 ? v!.giay : (_pd.daiMs ~/ 1000),
        luc: v?.luc ?? '',
        xem: v?.xem ?? 0);
  }

  // 1.9.9 L8: lúc nền bài đã tự chuyển sang video khác mà màn này chưa kịp đổi → ghi bài ĐANG phát (không ghi video cũ lên đầu Lịch sử)
  Future<void> _ghiLichSu() async {
    final dang = _pp.video;
    if (dang != null && dang.id != _video.id) return LichSu.ghi(dang, _pp.ms);
    await LichSu.ghi(_video, _ms);
  }

  Future<void> _layPhuDe() async {
    if (_laTep) return; // 1.9.0 P1
    setState(() => _dangLayPhuDe = true);
    final r = await DongCo.layPhuDeYoutube(
        'https://www.youtube.com/watch?v=${_pd.id}', widget.goc);
    if (!mounted) return;
    HopDen.ghi(
        'TT',
        r.loi.isEmpty
            ? 'Phụ đề ${r.ma}: ${r.doan.length} đoạn'
            : 'Không có phụ đề: ${r.loi}');
    setState(() {
      _dangLayPhuDe = false;
      if (r.loi.isEmpty || r.doan.isNotEmpty) {
        _pd = r;
        if (_db.cua(_pd.id) == null || _vi.isEmpty) _apBanDich(_db.cua(_pd.id));
        _i = cauDangNoi(_ds, _msPd);
      } else {
        _pd = PhuDeVideo(id: _pd.id, ten: _pd.ten, loi: r.loi, lyDo: r.lyDo);
      }
    });
    if (r.loi.isEmpty) _pp.pd = _pd;
    if (r.loi.isEmpty) {
      await _db.nap(_pd.id, _pd.ma.isEmpty ? widget.goc : _pd.ma, widget.dich);
      if (widget.tuDich && mounted) _bamDich(tuDong: true); // M2
    }
  }

  Future<void> _bamDich({bool tuDong = false}) async {
    if (!tuDong) HopDen.thaoTac('Bấm Dịch');
    if (_laTep) return _dichTep(); // 1.9.0 P2
    if (_db.dangDich(_pd.id)) return;
    if (_pd.doan.isEmpty) {
      _baoNhanh(_dangLayPhuDe ? Chu.dangLayPhuDe : Chu.khongCoPhuDe);
      return;
    }
    // 1.9.5 (hộp đen 17/12: bấm Dịch 5 lần, video tiếng Việt bị "dịch" vi→vi mà không thấy gì đổi):
    // video đã sẵn ngôn ngữ đích → không dịch, bật phụ đề gốc; đã dịch xong → bật phụ đề + báo, không im lặng nữa
    if (_pd.ma.split(RegExp('[-_]')).first.toLowerCase() == widget.dich) {
      HopDen.ghi('TT', 'Bấm Dịch: phụ đề đã là ${_pd.ma}, không cần dịch → bật phụ đề');
      if (!_pp.phuDeBat) _pp.datPhuDe(true);
      _baoNhanh(Chu.daSanNgonNgu);
      return;
    }
    final b = _db.cua(_pd.id);
    if (b != null && b.hoanTat) {
      if (!_pp.phuDeBat) _pp.datPhuDe(true);
      _baoNhanh(Chu.daDichXong);
      return;
    }
    await _db.batDau(_pd, widget.dich);
    _db.uuTien(_pd.id, _ms); // M9: dịch chỗ đang xem trước
    _uuTienLuc = DateTime.now();
    if (mounted) setState(() {});
  }

  void _baoNhanh(String s) {
    baoNhe(context, s);
  }

  Future<void> _bamThuNho() async {
    HopDen.thaoTac('Bấm Thu nhỏ');
    final t = _them;
    if (t == null) return;
    final r = await t.thuNho();
    if (r != 'ok' && mounted) _baoNhanh(Chu.khongThuNho);
  }

  Future<void> _bamPhatNen() async {
    final t = _them;
    if (t == null) return;
    final bat = !t.nen;
    HopDen.thaoTac('${bat ? 'Bật' : 'Tắt'} phát nền');
    final ok = await t.datNen(bat);
    if (!mounted) return;
    setState(() {});
    _baoNhanh(!ok ? Chu.khongPhatNen : (bat ? Chu.batPhatNen : Chu.tatPhatNen));
  }

  void _henAnNut() {
    _anNut?.cancel();
    _anNut = Timer(const Duration(seconds: 3), () {
      if (mounted && (_them?.dangChay ?? true))
        setState(() => _hienNut = false);
    });
  }

  // 1.6.6.1
  bool _giu2x = false; // M12
  final _khoaKhungVideoK = GlobalKey(); // 1.7.3.11
  bool _keoTua = false; // mục 16: đang kéo thanh tua → hiện ảnh xem trước
  AnhTuaK? _anhTua;
  ({bool trai, double gt})? _vuot; // M13: đang vuốt cạnh nào, giá trị 0..1
  bool _khoaMan = false; // M14
  bool _hienMoKhoa = false;
  Timer? _anMoKhoa;
  int _demKhoa = 0; // 1.9.11: mỗi lần khoá / chạm khi đang khoá → biểu tượng ổ khoá hiện lên giữa màn một nhịp
  (int, int)? _lap; // M15: lặp từ câu a tới câu b
  final Set<int> _daMo = {}; // M16: câu đã bấm xem nghĩa
  (int, int)? _thich; // M17
  List<VideoYt> _lq = const []; // video liên quan đã lọc + làm đẹp tiêu đề

  // M11: chạm 2 lần để tua
  Offset? _diemCham;
  int _nhayGiay = 0; // > 0 tới, < 0 lùi (để hiện "+10 giây")
  Timer? _anNhay;
  DateTime _nhayLuc = DateTime.fromMillisecondsSinceEpoch(0);

  void _chamHaiLan(double rong) {
    final p = _diemCham;
    if (p == null) return;
    final toi = p.dx > rong / 2;
    final lienTiep =
        DateTime.now().difference(_nhayLuc).inMilliseconds < 1200 &&
            (_nhayGiay > 0) == toi &&
            _nhayGiay != 0;
    _nhayLuc = DateTime.now();
    final ms =
        (_ms + (toi ? 5000 : -5000)).clamp(0, _tongMs > 0 ? _tongMs : 1 << 31);
    HopDen.thaoTac(
        'Chạm 2 lần: ${toi ? 'tới' : 'lùi'} 5 giây → ${gioPhut(ms)}');
    _tuaToi(ms);
    _db.uuTien(_pd.id, ms);
    _anNhay?.cancel();
    setState(() {
      _ms = ms;
      _nhayGiay = lienTiep ? _nhayGiay + (toi ? 5 : -5) : (toi ? 5 : -5);
    });
    _anNhay = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _nhayGiay = 0);
    });
  }

  /// Vòng mờ + "−5 giây" / "+10 giây" ở nửa video vừa chạm.
  Widget _lopNhay() {
    if (_nhayGiay == 0) return const SizedBox.shrink();
    final toi = _nhayGiay > 0;
    return Positioned.fill(
      child: IgnorePointer(
        child: Align(
          alignment: toi ? Alignment.centerRight : Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: 0.4,
            heightFactor: 1,
            child: DecoratedBox(
              key: const Key('lopNhay'),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: toi
                    ? const BorderRadius.horizontal(left: Radius.circular(400))
                    : const BorderRadius.horizontal(
                        right: Radius.circular(400)),
              ),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(
                      toi
                          ? Icons.fast_forward_rounded
                          : Icons.fast_rewind_rounded,
                      color: Colors.white,
                      size: 30),
                  Text('${toi ? '+' : '−'}${_nhayGiay.abs()} giây',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _vungCham({required Widget child, bool ngang = false}) => Builder(
        builder: (ctx) => Semantics( // 1.6.14 Q9: TalkBack đọc được vùng chạm video
          button: true,
          label: Chu.nhanVungVideo,
          onTap: _chamVideo,
          child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _chamVideo,
          onDoubleTapDown: (d) => _diemCham = d.localPosition,
          onDoubleTap: () => _chamHaiLan(ctx.size?.width ?? 0),
          onLongPressStart: (_) => _batGiu2x(true),
          onLongPressEnd: (_) => _batGiu2x(false),
          onLongPressCancel: () => _batGiu2x(false),
          onVerticalDragStart: ngang
              ? (d) => _batDauVuot(d.localPosition.dx, ctx.size?.width ?? 1)
              : null,
          onVerticalDragUpdate: ngang
              ? (d) => _vuotTiep(d.delta.dy, ctx.size?.height ?? 1)
              : (d) => _keoTiep(d.delta.dy), // 1.7.3 B1: dọc → vuốt xuống thu nhỏ
          onVerticalDragEnd: ngang ? (_) => _hetVuot() : (_) => _keoXong(),
          onVerticalDragCancel: ngang ? null : () => _datK(() => _keoXuong = 0),
          child: child,
        ),
        ),
      );

  // M12
  void _batGiu2x(bool co) {
    final t = _them;
    if (t == null || _giu2x == co) return;
    t.tocDo(co ? 2 : _pp.tocDo);
    HopDen.thaoTac(co ? 'Giữ tay: phát 2x' : 'Thả tay: về ${_pp.tocDo}x');
    setState(() => _giu2x = co);
  }

  // M13
  Future<void> _batDauVuot(double x, double rong) async {
    final trai = x < rong * 0.35;
    if (!trai && x < rong * 0.65) return; // khúc giữa
    double gt = 0.5;
    try {
      gt = ((await DongCo.kenh.invokeMethod<double>(
                  trai ? 'sangManHinh' : 'amLuongMay', const {})) ??
              0.5)
          .clamp(0.0, 1.0);
    } catch (_) {}
    if (mounted) setState(() => _vuot = (trai: trai, gt: gt));
  }

  void _vuotTiep(double dy, double cao) {
    final v = _vuot;
    if (v == null) return;
    final gt = (v.gt - dy / (cao * 0.8)).clamp(0.0, 1.0);
    setState(() => _vuot = (trai: v.trai, gt: gt));
    DongCo.kenh.invokeMethod(v.trai ? 'sangManHinh' : 'amLuongMay',
        {'gt': gt}).catchError((_) => null);
  }

  void _hetVuot() {
    final v = _vuot;
    if (v == null) return;
    HopDen.thaoTac(
        'Vuốt ${v.trai ? 'độ sáng' : 'âm lượng'} → ${(v.gt * 100).round()}%');
    setState(() => _vuot = null);
  }

  Widget _lopVuotVa2x() {
    final v = _vuot;
    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(children: [
          if (_giu2x)
            Align(
              alignment: const Alignment(0, -0.8),
              child: Container(
                key: const Key('lop2x'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(16)),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('2x',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w700)),
                  SizedBox(width: 4),
                  Icon(Icons.fast_forward_rounded,
                      color: Colors.white, size: 18),
                ]),
              ),
            ),
          if (v != null)
            Align(
              alignment: Alignment.center,
              child: Container(
                key: const Key('lopVuot'),
                width: 150,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Icon(v.trai ? Icons.brightness_6 : Icons.volume_up,
                      color: Colors.white),
                  const SizedBox(width: 10),
                  Expanded(
                      child: LinearProgressIndicator(
                          value: v.gt,
                          minHeight: 4,
                          color: Colors.white,
                          backgroundColor: Colors.white24)),
                ]),
              ),
            ),
        ]),
      ),
    );
  }

  // M14 (1.9.11 làm lại cho tinh tế):
  //  - khoá: rung nhẹ, ổ khoá hiện giữa màn rồi mờ đi (trước nút điều khiển biến mất, không biết đã khoá chưa)
  //  - mở: GIỮ nút 0,6 giây, vòng tròn chạy quanh ổ khoá; chạm nhanh không mở (trẻ con / chạm nhầm không mở được)
  //  - đang khoá mà vuốt Quay lại: hiện nút mở thay vì im lặng
  void _doiKhoa(bool khoa) {
    HopDen.thaoTac(khoa ? 'Khoá màn hình' : 'Mở khoá màn hình');
    _anMoKhoa?.cancel();
    HapticFeedback.mediumImpact();
    setState(() {
      _khoaMan = khoa;
      _hienMoKhoa = false;
      _demKhoa++; // ổ khoá đóng / mở hiện giữa màn một nhịp
      _hienNut = !khoa; // mở khoá xong → nút điều khiển hiện lại để thấy đã mở
    });
  }

  void _hienNutMo() {
    _anMoKhoa?.cancel();
    if (!_hienMoKhoa) HapticFeedback.selectionClick();
    setState(() => _hienMoKhoa = true);
    _henAnNutMo();
  }

  void _henAnNutMo() {
    _anMoKhoa?.cancel();
    _anMoKhoa = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _hienMoKhoa = false);
    });
  }

  Widget _lopKhoa() => Positioned.fill(
        child: GestureDetector(
          key: const Key('lopKhoa'),
          behavior: HitTestBehavior.opaque,
          onTap: _hienNutMo,
          child: Stack(children: [
            Align(
              alignment: const Alignment(0, 0.7),
              child: AnimatedOpacity(
                opacity: _hienMoKhoa ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: IgnorePointer(
                  ignoring: !_hienMoKhoa,
                  child: _NutGiuMo(
                    key: const Key('nutMoKhoa'),
                    dangGiu: () => _anMoKhoa?.cancel(),
                    thaRa: _henAnNutMo,
                    mo: () => _doiKhoa(false),
                  ),
                ),
              ),
            ),
          ]),
        ),
      );

  /// Ổ khoá hiện giữa màn một nhịp mỗi lần khoá / mở (không chặn chạm).
  Widget _nhayKhoa() => Positioned.fill(
        child: Stack(children: [
            // ổ khoá giữa màn: hiện lên rồi mờ dần (mỗi lần khoá)
            Center(
              child: IgnorePointer(
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(_demKhoa),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 1100),
                  builder: (_, v, __) {
                    final hien = v < 0.25 ? v / 0.25 : (v > 0.7 ? (1 - v) / 0.3 : 1.0);
                    return Opacity(
                      opacity: hien.clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: 0.85 + 0.15 * Curves.easeOutBack.transform((v / 0.25).clamp(0.0, 1.0)),
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: const BoxDecoration(color: Color(0x99000000), shape: BoxShape.circle),
                          child: Icon(_khoaMan ? Icons.lock_rounded : Icons.lock_open_rounded, color: Colors.white, size: 32),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
        ]),
      );

  Widget _nutKhoa() => IconButton(
      key: const Key('nutKhoa'),
      tooltip: Chu.khoaMan,
      color: Colors.white,
      icon: const Icon(Icons.lock_outline),
      onPressed: () => _doiKhoa(true));

  // M15: giữ tay vào câu
  Future<void> _giuCau(int i) async {
    if (i < 0 || i >= _ds.length) return;
    HopDen.thaoTac('Giữ tay vào câu ${i + 1}');
    final lap = _lap;
    final chon = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text(_viCua(i).isNotEmpty ? _viCua(i) : _ds[i].chu,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w500)),
            ),
            ListTile(
                key: const Key('cau_lap'),
                leading: const Icon(Icons.repeat_one),
                title: const Text(Chu.lapCau),
                onTap: () => Navigator.pop(ctx, 'lap')),
            if (lap != null && lap.$1 != i)
              ListTile(
                  key: const Key('cau_lapAB'),
                  leading: const Icon(Icons.repeat),
                  title: Text(
                      '${Chu.lapTu} ${gioPhut(_ds[lap.$1].bd)} ${Chu.denDay}'),
                  onTap: () => Navigator.pop(ctx, 'ab')),
            ListTile(
                key: const Key('cau_luu'),
                leading: const Icon(Icons.bookmark_add_outlined),
                title: const Text(Chu.luuSoTay),
                onTap: () => Navigator.pop(ctx, 'luu')),
            ListTile(
                key: const Key('cau_chep'),
                leading: const Icon(Icons.copy),
                title: const Text(Chu.chepCau),
                onTap: () => Navigator.pop(ctx, 'chep')),
          ]),
        ),
      ),
    );
    if (!mounted || chon == null) return;
    switch (chon) {
      case 'lap':
        setState(() => _lap = (i, i));
        _tuaToi(_ds[i].bd);
        HopDen.thaoTac('Lặp câu ${i + 1}');
      case 'ab':
        final a = lap!.$1 < i ? lap.$1 : i, b = lap.$1 < i ? i : lap.$1;
        setState(() => _lap = (a, b));
        _tuaToi(_ds[a].bd);
        HopDen.thaoTac('Lặp câu ${a + 1}–${b + 1}');
      case 'luu':
        final moi = await SoTay.them(CauLuu(
            id: _pd.id,
            ten: _video.ten,
            en: _ds[i].chu,
            vi: _viCua(i),
            ms: _ds[i].bd,
            luc: DateTime.now().millisecondsSinceEpoch));
        _baoNhanh(moi ? Chu.daLuuSoTay : Chu.daCoSoTay);
      case 'chep':
        await Clipboard.setData(ClipboardData(
            text:
                [_viCua(i), _ds[i].chu].where((x) => x.isNotEmpty).join('\n')));
        _baoNhanh(Chu.daChep);
    }
  }

  /// M15: trong _doiViTri — hết đoạn lặp thì quay về đầu đoạn.
  void _kiemLap(int ms) {
    final l = _lap;
    if (l == null || l.$2 >= _ds.length) return;
    final kt = _ds[l.$2].kt, bd = _ds[l.$1].bd;
    if (ms > kt + 3000 || ms < bd - 3000) {
      setState(() => _lap = null); // tua ra xa → thôi lặp
      HopDen.ghi('TT', 'Tua ra ngoài đoạn lặp → thôi lặp');
      return;
    }
    if (ms >= kt) _tuaToi(bd);
  }

  Widget _chipLap() {
    final l = _lap;
    if (l == null || l.$2 >= _ds.length) return const SizedBox.shrink();
    return Padding(
      key: const ValueKey('chipLap'),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      child: InputChip(
        avatar: const Icon(Icons.repeat, size: 18),
        label: Text(
            '${Chu.dangLap} ${gioPhut(_ds[l.$1].bd)}–${gioPhut(_ds[l.$2].kt)}'),
        onDeleted: () {
          HopDen.thaoTac('Thôi lặp');
          setState(() => _lap = null);
        },
      ),
    );
  }


  // M11: chạm 2 lần để tua

  void _chamVideo() {
    setState(() => _hienNut = !_hienNut);
    if (_hienNut) _henAnNut();
  }

  Future<void> _vaoNgang() async {
    HopDen.thaoTac('Xem ngang');
    setState(() {
      _ngangBat = true;
      _hienNut = true;
    });
    _henAnNut();
    try {
      await SystemChrome.setPreferredOrientations(
          [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
      // 1.7.3 A5: xoay theo cảm biến cả 2 chiều ngang (kể cả khi máy đang khoá xoay)
      await DongCo.kenh.invokeMethod('xoayNgang', {'co': true});
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } catch (_) {}
  }

  Future<void> _raNgang() async {
    HopDen.thaoTac('Thoát xem ngang');
    setState(() => _ngangBat = false);
    try {
      await SystemChrome.setPreferredOrientations(
          [DeviceOrientation.portraitUp]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } catch (_) {}
  }

  Future<void> _doiHaiDong() async {
    setState(() => _haiDong = !_haiDong);
    HopDen.thaoTac('Phụ đề xem ngang: ${_haiDong ? 2 : 1} dòng');
    _henAnNut();
    try {
      await (await SharedPreferences.getInstance())
          .setBool('phuDeHaiDong', _haiDong);
    } catch (_) {}
  }

  Future<void> _napCaiDat() async {
    try {
      final p = await SharedPreferences.getInstance();
      final k = KieuPhat.tu(p.getString('kieuPhat'));
      final am = (p.getDouble('amLuongVideo') ?? 100).clamp(0.0, 200.0);
      final hai = p.getBool('phuDeHaiDong') ?? false;
      final nang = p.getDouble('pdNangNgang') ?? 0;
      final nangDoc = p.getDouble('pdNangDoc') ?? 0;
      if (!mounted) return;
      setState(() {
        _haiDong = hai;
        _kieu = k; // 1.7.3.2: nhớ kiểu đã chọn
        _amLuong = am;
        _pdNang = nang;
        _pdNangLuc = nang;
        _pdNangDoc = nangDoc;
        _pdNangDocLuc = nangDoc;
      });
      _khung.datAmLuong(am.round());
      HopDen.ghi('TT', 'Kiểu phát ${k.name}, tiếng video ${am.round()}%');
    } catch (e) {
      HopDen.loi('Nạp cài đặt trình phát: $e');
    }
  }

  @override
  void dispose() {
    for (final r in _nhanTu) {
      r.dispose();
    }
    _oTimLoi.dispose();
    _anNut?.cancel();
    _anNhay?.cancel();
    _anMoKhoa?.cancel();
    _hoiTepT?.cancel();
    if (_tvDang) _ngatTv(); // P4: rời màn phát → máy phát tiếp, TV dừng
    if (_giu2x) _them?.tocDo(_pp.tocDo);
    _ghiLs?.cancel();
    _ghiLichSu();
    DongCo.dangThuNho.removeListener(_doiThuNho);
    if (_ngangBat || _vuaNgang)
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge); // M6
    SystemChrome.setPreferredOrientations([]);
    _db.removeListener(_doiBanDich);
    for (final s in _nghe) {
      s.cancel();
    }
    _pp.removeListener(_doiPhien);
    _pp.roiMan(_khung);
    _cuon.dispose();
    HopDen.ghi('TT', 'Đóng trình phát ở ${gioPhut(_ms)}');
    super.dispose();
  }

  void _doiViTri(int ms) {
    if (_tvDang) return; // 1.9.0 P3: TV báo giờ
    if (ms > 0) _apCheDo();
    if (_lap != null && mounted) _kiemLap(ms);
    if (_db.dangDich(_pd.id) &&
        DateTime.now().difference(_uuTienLuc).inSeconds >= 10) {
      _uuTienLuc = DateTime.now();
      _db.uuTien(_pd.id, ms); // M9
    }
    if (!_daBaoChay && ms > 0) {
      _daBaoChay = true;
      _hoi4g();
      HopDen.ghi('TT',
          'Trình phát chạy sau ${DateTime.now().difference(_moLuc).inMilliseconds}ms');
    }
    final i = cauDangNoi(_ds, ms - _pp.lechPd);
    if (!mounted) return;
    if (i != _i) {
      setState(() {
        _ms = ms;
        _i = i;
      });
      _theoCau();
    } else if (_kieu == KieuPhat.b && _doanDoi(ms)) {
      setState(() => _ms = ms); // 1.6.6.3: kiểu B đổi đoạn trong cùng một câu
    } else {
      _ms = ms;
    }
  }

  /// Kiểu B: giờ mới có sang đoạn phụ đề khác không (chỉ vẽ lại khi cần).
  bool _doanDoi(int ms) {
    final ds = _doanHien;
    return doanDangNoi(ds, ms - _pp.lechPd) != doanDangNoi(ds, _msPd);
  }

  /// L1: tự cuộn danh sách theo câu đang nói, trừ khi người dùng vừa tự cuộn.
  void _theoCau() {
    if (_kieu != KieuPhat.a || _i < 0 || !_cuon.hasClients) return;
    if (DateTime.now().difference(_tuCuonLuc) < KichThuoc.choTheoCauSauKhiCuon)
      return;
    // 1.7.3 trang K: hàng thẻ còn trên màn (người dùng đang đọc phần đầu: tên, nút, mô tả) → không kéo trang xuống,
    // kể cả khi câu đang nói đã hiện bên dưới; đã cuộn vào phần câu → theo câu như cũ
    if (!_vuaNgang && (_theK != 'songngu' || _dangODauK)) return;
    final ctx = _khoa[_i]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx,
          alignment: 0.25, duration: const Duration(milliseconds: 250));
      return;
    }
    // câu chưa được dựng (ở xa): nhảy gần đúng theo tỉ lệ rồi căn lại
    final p = _cuon.position;
    _cuon.jumpTo(
        (p.maxScrollExtent * _i / _ds.length).clamp(0.0, p.maxScrollExtent));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _khoa[_i]?.currentContext;
      if (c != null) Scrollable.ensureVisible(c, alignment: 0.25);
    });
  }

  void _tua(int i, String vi) {
    if (i < 0 || i >= _ds.length) return;
    HopDen.thaoTac('Tua ($vi) ${gioPhut(_ms)} → ${gioPhut(_ds[i].bd)}');
    _tuCuonLuc = DateTime.fromMillisecondsSinceEpoch(0);
    _tuaToi(_ds[i].bd + _pp.lechPd);
    _db.uuTien(_pd.id, _ds[i].bd); // đang dịch ở nền → dịch chỗ vừa tua trước
    setState(() {
      _i = i;
      _ms = _ds[i].bd + _pp.lechPd;
    });
    _theoCau();
  }


  Future<void> _luuAmLuong(double v) async {
    HopDen.thaoTac('Tiếng video ${v.round()}%');
    try {
      final p = await SharedPreferences.getInstance();
      await p.setDouble('amLuongVideo', v);
    } catch (_) {}
  }

  // ---------- phần dùng chung ----------
  bool get _toi => _kieu == KieuPhat.b;






  Widget _baoLoi() => _loi == 'thuTk'
      ? Padding(
          key: const ValueKey('thuTk'),
          padding: const EdgeInsets.fromLTRB(KichThuoc.le, 10, KichThuoc.le, 4),
          child: Row(children: [
            const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 10),
            Text(Chu.tkThuBangTk, style: TextStyle(color: _toi ? Colors.white : null)),
          ]))
      : Container(
        key: const ValueKey('loiPhat'),
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(KichThuoc.le, 10, KichThuoc.le, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_loi == 'hoiVien' ? (_videoKe != null ? Chu.loiHoiVienKe : Chu.loiHoiVien) : (laBiChan(_loi) ? Chu.loiBiChan : Chu.loiPhat),
              style: TextStyle(color: _toi ? Mau.loi : Mau.chuLoi(context))),
          if (_khung is KhungPhatTuDong && _loi != 'hoiVien')
            TextButton.icon(
              key: const Key('nutThuLaiPhat'),
              onPressed: () => _khung.thuLai(),
              icon: const Icon(Icons.refresh),
              label: const Text(Chu.thuLai),
            ),
          TextButton.icon(
            key: const Key('nutMoYoutube'),
            onPressed: () {
              HopDen.thaoTac('Mở video bằng app YouTube');
              DongCo.moLink(
                  'https://www.youtube.com/watch?v=${_pd.id}&t=${_ms ~/ 1000}s');
            },
            icon: const Icon(Icons.open_in_new),
            label: const Text(Chu.moBangYoutube),
          ),
        ]),
      );


  // ---------- 1.6.5: điều khiển video, hàng nút, xem ngang, cửa sổ nhỏ ----------
  final _khoaVideo =
      GlobalKey(); // cùng một khung video ở mọi bố cục → không tải lại khi xoay
  Widget get _video_ => KeyedSubtree(key: _khoaVideo, child: RepaintBoundary(key: _khoaHinh, child: _khung.khung())); // 1.9.5: _khoaHinh để chụp dự phòng
  final _khoaHinh = GlobalKey(debugLabel: 'hinhVideo');
  int get _tongMs {
    if (_video.giay > 0) return _video.giay * 1000;
    final k = _khung;
    if (k is CoThoiLuong && (k as CoThoiLuong).tongMs > 0) return (k as CoThoiLuong).tongMs; // trình phát báo
    return _ds.isEmpty ? 0 : _ds.last.kt;
  }

  void _doiChay() {
    if (_tvDang) {
      final chay = _tv['chay'] == true;
      HopDen.thaoTac(chay ? 'TV: tạm dừng' : 'TV: phát tiếp');
      ThuVienApi.lenhTv(chay ? 'dung' : 'chay');
      setState(() => _tv = {..._tv, 'chay': !chay});
      return;
    }
    final t = _them;
    if (t == null) return;
    HopDen.thaoTac(t.dangChay ? 'Tạm dừng' : 'Phát tiếp');
    t.chay(!t.dangChay);
    setState(() {});
    _henAnNut();
  }

  /// B3: vùng chạm cao 32, kéo thì hiện bong bóng giờ, vạch chương trên thanh.
  Widget _thanhTua({double cao = 3}) {
    final tong = _tongMs;
    final chuong = tong <= 0 ? const <ChuongK>[] : [for (final c in _chuongK) if (c.ms > 0 && c.ms < tong) c];
    final thanh = SliderTheme(
      data: SliderTheme.of(context).copyWith(
          trackHeight: cao,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
          overlayShape: SliderComponentShape.noOverlay,
          activeTrackColor: MauK.tienDo,
          inactiveTrackColor: Colors.transparent, // 1.9.4: nền thanh + lớp cam "đã dịch tới" vẽ riêng bên dưới
          thumbColor: MauK.tienDo,
          showValueIndicator: ShowValueIndicator.onDrag,
          valueIndicatorColor: const Color(0xEE1F2024),
          valueIndicatorTextStyle: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
      child: Slider(
        key: const Key('thanhTua'),
        value: tong <= 0 ? 0 : (_ms / tong).clamp(0.0, 1.0),
        label: gioPhut(_ms),
        onChangeStart: tong <= 0
            ? null
            : (_) {
                setState(() => _keoTua = true);
                AnhTuaK.lay(_pd.id).then((a) {
                  if (mounted && a != null) setState(() => _anhTua = a);
                });
              },
        onChanged:
            tong <= 0 ? null : (v) => setState(() => _ms = (v * tong).round()),
        onChangeEnd: tong <= 0
            ? null
            : (v) {
                setState(() => _keoTua = false);
                final ms = (v * tong).round();
                HopDen.thaoTac('Kéo tua tới ${gioPhut(ms)}');
                _tuaToi(ms);
                _db.uuTien(_pd.id, ms);
                _henAnNut();
              },
      ),
    );
    // 1.6.11: bỏ vạch đoạn tài trợ (SponsorBlock không cho thương mại)
    final at = _keoTua && tong > 0 ? _anhTua?.khung(_ms) : null;
    return SizedBox(
      height: 32,
      child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
        _nenThanhDich(tong, cao), // 1.9.4 mẫu B
        thanh,
        if (at != null)
          Positioned.fill(
            child: IgnorePointer(
              child: LayoutBuilder(builder: (_, c) {
                final a = _anhTua!;
                final x = (c.maxWidth * (_ms / tong).clamp(0.0, 1.0) - a.rong / 2).clamp(0.0, (c.maxWidth - a.rong).clamp(0.0, double.infinity));
                return Stack(clipBehavior: Clip.none, children: [
                  Positioned(
                    left: x,
                    bottom: 34,
                    child: Container(
                      key: const Key('anhTua'),
                      decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 1.5), borderRadius: BorderRadius.circular(6)),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: SizedBox(
                          width: a.rong.toDouble(),
                          height: a.cao.toDouble(),
                          child: Stack(clipBehavior: Clip.hardEdge, children: [
                            Positioned(
                              left: -at.$2 * a.rong.toDouble(),
                              top: -at.$3 * a.cao.toDouble(),
                              width: a.x * a.rong.toDouble(),
                              height: a.y * a.cao.toDouble(),
                              child: Image.network(at.$1, fit: BoxFit.fill, gaplessPlayback: true, errorBuilder: (_, __, ___) => const ColoredBox(color: Colors.black)),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ]);
              }),
            ),
          ),
        if (chuong.isNotEmpty)
          Positioned.fill(
              child: IgnorePointer(
                  child: LayoutBuilder(
                      builder: (_, c) => Stack(children: [
                            for (final ch in chuong)
                              Positioned(
                                  left: 7 + (c.maxWidth - 14) * ch.ms / tong - 1,
                                  top: (c.maxHeight - cao - 2) / 2,
                                  child: Container(key: Key('vachChuong_${ch.ms}'), width: 2, height: cao + 2, color: Colors.black)),
                          ])))),
      ]),
    );
  }

  Widget _nhanVideo(String chu) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(6)),
        child: Text(chu,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600)),
      );

  /// Nhãn nhỏ góc trên trái video: tốc độ, hẹn giờ.
  Widget _nhanGoc() => Positioned(
        left: 10,
        top: 10,
        child: IgnorePointer(
          child: Row(children: [
            if (_pp.tocDo != 1) _nhanVideo('${_soDep(_pp.tocDo)}x'),
            if (_pp.tocDo != 1 && _pp.henGio != 0) const SizedBox(width: 6),
            if (_pp.henGio != 0) _nhanVideo('${Chu.tatSau} ${_pp.conHenGio}'),
          ]),
        ),
      );

  String _soDep(double x) =>
      (x == x.roundToDouble() ? x.toStringAsFixed(0) : x.toString())
          .replaceAll('.', ',');

  Widget _nutCC({Color mau = Colors.white}) => IconButton(
        key: const Key('nutPhuDe'),
        tooltip: _pp.phuDeBat ? Chu.tatPhuDe : Chu.batPhuDe,
        color: _pp.phuDeBat ? mau : mau.withValues(alpha: 0.55),
        icon: Icon(_pp.phuDeBat
            ? Icons.closed_caption
            : Icons.closed_caption_off_outlined),
        onPressed: () {
          _pp.datPhuDe(!_pp.phuDeBat);
          _baoNhanh(_pp.phuDeBat ? 'Đã bật phụ đề' : 'Đã tắt phụ đề');
          _henAnNut();
        },
      );

  Widget _nutBanhRang({Color mau = Colors.white}) => IconButton(
      key: const Key('nutCaiDat'),
      tooltip: Chu.caiDatPhat,
      color: mau,
      icon: const Icon(Icons.settings_outlined),
      onPressed: _moCaiDat);

  /// A6: đổi độ nét → trình phát lấy luồng mới, phát tiếp đúng chỗ.
  Future<void> _doiDoNet(int cao) async {
    final k = _khung;
    if (k is! CoDoNet) return;
    await (k as CoDoNet).doiDoNet(cao);
    if (mounted) setState(() {});
  }

  /// Bánh răng: phụ đề, tốc độ, hẹn giờ tắt, bỏ qua tài trợ (mẫu đã duyệt).
  void _moCaiDat() {
    HopDen.thaoTac('Mở cài đặt phát');
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: const Color(0xFF2A2B30),
      builder: (ctx) => ListenableBuilder(
        listenable: Listenable.merge([_pp, CoDoNet.chon]),
        builder: (_, __) {
          Widget chip(String chu, bool chon, VoidCallback bam, String khoa) =>
              ChoiceChip(
                key: Key(khoa),
                label: Text(chu),
                selected: chon,
                showCheckmark: false,
                onSelected: (_) => bam(),
              );
          Widget tieuDe(IconData ic, String chu) => Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
                child: Row(children: [
                  Icon(ic, size: 22, color: MauRap.chuPhu),
                  const SizedBox(width: 16),
                  Text(chu, style: const TextStyle(fontSize: 15.5, color: Colors.white))
                ]),
              );
          return Theme(
            data: ThemeData(
                useMaterial3: true,
                brightness: Brightness.dark,
                colorScheme: ColorScheme.fromSeed(
                    seedColor: Mau.nhan, brightness: Brightness.dark)),
            child: SafeArea(
              child: SingleChildScrollView(
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    SwitchListTile(
                      key: const Key('ccPhuDe'),
                      secondary: const Icon(Icons.closed_caption_outlined),
                      title: const Text(Chu.tabPhuDe),
                      value: _pp.phuDeBat,
                      onChanged: (b) => _pp.datPhuDe(b),
                    ),
                    if (_pp.phuDeBat)
                      SwitchListTile(
                        key: const Key('ccPdTrenHinh'), // 1.9.1: phụ đề nằm trên hình ở màn dọc
                        contentPadding: const EdgeInsets.only(left: 58, right: 16),
                        title: const Text(Chu.pdTrenHinh, style: TextStyle(fontSize: 14.5, color: MauRap.chuPhu)),
                        value: _pp.pdTrenHinh,
                        onChanged: (b) => _pp.datPdTrenHinh(b),
                      ),
                    // A6: độ nét đúng những gì video có (cao nhất trước) + Tự động
                    if (_khung is CoDoNet && (_khung as CoDoNet).doNet.isNotEmpty) ...[
                      tieuDe(Icons.high_quality_outlined, Chu.kDoNet),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(58, 0, 16, 4),
                        child: Wrap(spacing: 8, runSpacing: 4, children: [
                          chip(Chu.kTuDong, CoDoNet.chon.value == 0, () => _doiDoNet(0), 'doNet_0'),
                          for (final c in (_khung as CoDoNet).doNet)
                            chip('${c}p', CoDoNet.chon.value == c, () => _doiDoNet(c), 'doNet_$c'),
                        ]),
                      ),
                    ],
                    // mục 7: lặp lại video
                    StatefulBuilder(
                      builder: (_, dat) => SwitchListTile(
                        key: const Key('lapVideo'),
                        secondary: const Icon(Icons.repeat_one, color: Colors.white),
                        title: const Text(Chu.lapLaiVideo, style: TextStyle(color: Colors.white, fontSize: 15.5)),
                        value: _pp.lapLai,
                        onChanged: (b) {
                          HopDen.thaoTac(b ? 'Bật lặp lại video' : 'Tắt lặp lại video');
                          _pp.lapLai = b;
                          dat(() {});
                        },
                      ),
                    ),
                    tieuDe(Icons.speed, '${Chu.tocDo} · ${_soDep(_pp.tocDo)}x'),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(58, 0, 16, 4),
                      child: Wrap(spacing: 8, runSpacing: 4, children: [
                        for (final t in const [0.75, 1.0, 1.25, 1.5, 2.0])
                          chip(
                              t == 1 ? Chu.thuong : '${_soDep(t)}x',
                              _pp.tocDo == t,
                              () => _pp.datTocDo(t),
                              'tocDo_$t'),
                      ]),
                    ),
                    // A7: chỉnh mịn từng 0,05 (0,25–3)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(46, 0, 8, 0),
                      child: Slider(
                        key: const Key('tocDoMin'),
                        value: _pp.tocDo.clamp(0.25, 3.0),
                        min: 0.25,
                        max: 3,
                        divisions: 55,
                        label: '${_soDep(_pp.tocDo)}x',
                        onChanged: (v) {
                          final t = (v * 20).round() / 20;
                          if (t != _pp.tocDo) _pp.datTocDo(t);
                        },
                      ),
                    ),
                    SwitchListTile(
                      key: const Key('ccNhoToc'),
                      contentPadding: const EdgeInsets.only(left: 58, right: 16),
                      title: const Text(Chu.nhoChoVideo, style: TextStyle(fontSize: 14.5, color: MauRap.chuPhu)),
                      value: _pp.nhoTocVideo,
                      onChanged: (b) => _pp.datNhoToc(b),
                    ),
                    tieuDe(Icons.bedtime_outlined, Chu.henGioTat),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(58, 0, 16, 4),
                      child: Wrap(spacing: 8, runSpacing: 4, children: [
                        for (final (g, chu) in const [
                          (0, Chu.tat),
                          (15, '15 phút'),
                          (30, '30 phút'),
                          (60, '60 phút'),
                          (-1, Chu.hetVideo)
                        ])
                          chip(chu, _pp.henGio == g, () => _pp.datHenGio(g),
                              'henGio_$g'),
                      ]),
                    ),
                    SwitchListTile(
                      key: const Key('ccLongTieng'),
                      secondary: const Icon(Icons.mic_none),
                      title: const Text(Chu.longTieng),
                      subtitle: const Text(Chu.longTiengPhu),
                      value: _pp.longTieng,
                      onChanged: (b) => _pp.datLongTieng(b),
                    ),
                    SwitchListTile(
                      key: const Key('ccTuPhat'),
                      secondary: const Icon(Icons.skip_next),
                      title: const Text(Chu.tuPhatTiep),
                      subtitle: const Text(Chu.tuPhatTiepPhu),
                      value: _pp.tuPhatTiep,
                      onChanged: (b) => _pp.datTuPhatTiep(b),
                    ),
                    SwitchListTile(
                      key: const Key('ccBoIm'),
                      secondary: const Icon(Icons.fast_forward_outlined),
                      title: const Text(Chu.boQuaIm),
                      value: _pp.boIm,
                      onChanged: (b) => _pp.datBoIm(b),
                    ),
                    ListTile(
                      key: const Key('ccChinhLech'),
                      leading: const Icon(Icons.sync_alt),
                      title: const Text(Chu.chinhLech),
                      trailing: Text(_tomTatLech(), style: TextStyle(fontSize: 14, color: _pp.lechPd != 0 || _pp.lechAm != 0 ? MauK.tim : MauRap.chuPhu, fontWeight: _pp.lechPd != 0 || _pp.lechAm != 0 ? FontWeight.w600 : FontWeight.w400)),
                      onTap: _moChinhLech,
                    ),
                    ..._phanGiaiMa(tieuDe, chip), // 1.9.0
                    SwitchListTile(
                      key: const Key('ccCanBang'),
                      secondary: const Icon(Icons.graphic_eq),
                      title: const Text(Chu.canBang),
                      subtitle: const Text(Chu.canBangPhu),
                      value: _pp.canBang,
                      onChanged: (b) => _pp.datCanBang(b),
                    ),
                    SwitchListTile(
                      key: const Key('ccHocTap'),
                      secondary: const Icon(Icons.school_outlined),
                      title: const Text(Chu.cheDoHoc),
                      subtitle: const Text(Chu.cheDoHocPhu),
                      value: _pp.hocTap,
                      onChanged: (b) => _pp.datHocTap(b),
                    ),
                  ])),
            ),
          );
        },
      ),
    );
  }



  /// 1.6.8: góc trái trên video — giọng đang đọc, "(tạm)" khi Tự động ổn định đang dùng giọng dự phòng.
  Widget _nhanGiong() {
    final g = '${_pp.ltTT['giong'] ?? ''}';
    if (!_pp.longTieng || g.isEmpty) return const SizedBox.shrink();
    return Positioned(
      left: 10,
      top: 10,
      child: IgnorePointer(
        child: Container(
          key: const Key('nhanGiong'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(14)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.volume_up_outlined, size: 14, color: MauRap.chu),
            const SizedBox(width: 6),
            Text('${tenGiongLt(g)}${g != _pp.giongLt ? Chu.ltTam : ''}', style: const TextStyle(color: MauRap.chu, fontSize: 13)),
          ]),
        ),
      ),
    );
  }

  /// 1.6.9: Giọng — Tự động ổn định, thứ tự dự phòng (Sắp xếp), tìm + lọc giọng (mockup ThuTuDuPhong duyệt 29/11).
  List<Widget> _phanGiong(({String q, String loc, String bao}) tt, void Function({String? q, String? loc, String? bao}) doi) {
    final v = _pp.vongLt;
    final loc = locGiong(khoGiong(_pp.soGiongMay), tt.q, tt.loc, v);
    return [
      SwitchListTile(
        key: const Key('ccTuOnDinh'),
        contentPadding: const EdgeInsets.only(left: 4),
        title: const Text(Chu.ltTuOnDinh, style: TextStyle(color: MauRap.chu, fontSize: 15)),
        value: _pp.tuOnDinh,
        onChanged: (b) => _pp.datGiongLt(tuDong: b),
      ),
      if (_pp.tuOnDinh)
        Container(
          key: const Key('duPhongGiong'),
          margin: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 10),
          decoration: BoxDecoration(color: MauRap.the, borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Expanded(child: Text(Chu.ltThuTu, style: TextStyle(color: MauRap.chuPhu, fontSize: 13))),
              OutlinedButton.icon(
                key: const Key('nutSapXep'),
                onPressed: () {
                  HopDen.thaoTac('Mở Thứ tự dự phòng');
                  Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ManHinhThuTu()));
                },
                icon: const Icon(Icons.swap_vert, size: 18),
                label: const Text(Chu.ltSapXep),
              ),
            ]),
            const SizedBox(height: 6),
            Text(chuoiToiLuot(v), key: const Key('chuoiVong'), style: const TextStyle(color: MauRap.chu, fontSize: 14, height: 1.5)),
          ]),
        ),
      OTimGiong(q: tt.q, loc: tt.loc, doiQ: (s) => doi(q: s), doiLoc: (s) => doi(loc: s)),
      Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 2),
        child: Text(tt.bao.isNotEmpty ? tt.bao : '${loc.length} / ${khoGiong(_pp.soGiongMay).length} giọng${Chu.ltChamLenSo1}',
            key: const Key('ghiChuGiong'), style: TextStyle(color: tt.bao.isNotEmpty ? MauRap.phuDe : MauRap.chuPhu, fontSize: 12.5)),
      ),
      for (final g in loc.take(kToiDaHien))
        Row(children: [
          Expanded(
            child: InkWell(
              key: Key('giong_${g.ma}'),
              onTap: g.nguon == 'gem' && !_pp.coKhoaGem
                  ? () => doi(bao: Chu.ltChuaKhoaGem)
                  : () {
                      _pp.datGiongLt(giong: g.ma);
                      doi(bao: '${g.ten}${Chu.ltLaGiongChinh}');
                    },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 10, 0, 10),
                child: Row(children: [
                  Container(
                    width: 26,
                    height: 26,
                    margin: const EdgeInsets.only(right: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: v.indexOf(g.ma) == 0 ? MauRap.chu : (v.contains(g.ma) ? MauRap.the : Colors.transparent), shape: BoxShape.circle),
                    child: Text(v.contains(g.ma) ? '${v.indexOf(g.ma) + 1}' : '',
                        style: TextStyle(color: v.indexOf(g.ma) == 0 ? MauRap.nen : MauRap.chu, fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(g.ten, style: const TextStyle(color: MauRap.chu, fontSize: 15, fontWeight: FontWeight.w500)),
                      Text(g.moTa, style: const TextStyle(color: MauRap.chuPhu, fontSize: 12.5)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
          nutNgheThu(context, _pp, g.ma, (s) => doi(bao: s)),
        ]),
      if (loc.length > kToiDaHien)
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text('${Chu.ltGoThem}${loc.length - kToiDaHien}${Chu.ltGiongChuaHien}', style: const TextStyle(color: MauRap.chuPhu, fontSize: 13)),
        ),
    ];
  }

  /// 1.6.7: bảng Âm thanh — lồng tiếng + tiếng video (mockup đã duyệt 29/11).
  void _moAmLuong() {
    HopDen.thaoTac('Mở bảng Âm thanh');
    if (_pp.dsGiongMay.isEmpty) _pp.taiDsGiongMay();
    var tt = (q: '', loc: 'tat', bao: '');
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: MauRap.nen,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, datLai) => ListenableBuilder(
        listenable: _pp,
        builder: (ctx, _) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 12, 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _thanhAmLuong(datLai), // 1.8.0: tới 200%
              SwitchListTile(
                key: const Key('ccNgheRo'),
                contentPadding: const EdgeInsets.only(left: 4),
                secondary: const Icon(Icons.record_voice_over_outlined, color: MauRap.chuPhu),
                title: const Text(Chu.canBang, style: TextStyle(color: MauRap.chu)),
                value: _pp.canBang,
                onChanged: (b) => _pp.datCanBang(b),
              ),
              const Divider(color: MauRap.vien, height: 12),
              SwitchListTile(
                key: const Key('ccLongTiengBang'),
                contentPadding: const EdgeInsets.only(left: 4),
                title: const Text(Chu.longTieng, style: TextStyle(color: MauRap.chu, fontWeight: FontWeight.w600)),
                subtitle: const Text(Chu.longTiengPhu, style: TextStyle(color: MauRap.chuPhu, fontSize: 12)),
                value: _pp.longTieng,
                onChanged: (b) => _pp.datLongTieng(b),
              ),
              _thanhTruot('tocGiong', Chu.tocGiong, '${_pp.tocGiong.toStringAsFixed(2).replaceAll('.', ',')}×', _pp.tocGiong, 0.8, 1.2, 8, (v) => _pp.datGiongLt(toc: v)),
              _thanhTruot('amGiong', Chu.amGiong, '${(_pp.amGiong * 100).round()}%', _pp.amGiong, 0, 1, 20, (v) => _pp.datGiongLt(am: v)),
              _thanhTruot('gocKhiNoi', Chu.gocKhiNoi, '${(_pp.gocKhiNoi * 100).round()}%', _pp.gocKhiNoi, 0, 0.6, 12, (v) => _pp.datGiongLt(goc: v)),
              const Divider(color: MauRap.vien, height: 20),
              Align(alignment: Alignment.centerLeft, child: Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 2),
                child: Text(Chu.giong, key: const Key('chonGiong'), style: const TextStyle(color: MauRap.chu, fontSize: 16, fontWeight: FontWeight.w600)),
              )),
              ..._phanGiong(tt, ({q, loc, bao}) => datLai(() => tt = (q: q ?? tt.q, loc: loc ?? tt.loc, bao: bao ?? ''))),
            ]),
          ),
        ),
      )),
    );
  }

  Widget _thanhTruot(String khoa, String ten, String giaTri, double v, double min, double max, int chia, ValueChanged<double> doi, {ValueChanged<double>? xong}) => Padding(
        padding: const EdgeInsets.only(left: 4),
        child: Row(children: [
          Expanded(
            flex: 5,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ten, style: const TextStyle(color: MauRap.chu, fontSize: 14)),
              Text(giaTri, key: Key('${khoa}_so'), style: const TextStyle(color: MauRap.chuPhu, fontSize: 12)),
            ]),
          ),
          Expanded(
            flex: 6,
            child: Slider(key: Key(khoa), value: v.clamp(min, max), min: min, max: max, divisions: chia, onChanged: doi, onChangeEnd: xong),
          ),
        ]),
      );


  /// Kiểu B: một dòng gồm người theo dõi, lượt thích, tiến độ dịch (+ Dừng).
  Widget _dongPhuKenh(String sub, Color mauPhu) {
    final td = _db.tienDo;
    final dang = _db.dangDich(_pd.id);
    final coGiong = _pp.longTieng && ((_pp.ltTT['tong'] as num?) ?? 0) > 0;
    final st = TextStyle(fontSize: 12, color: mauPhu);
    return Padding(
      key: const Key('dongPhuKenh'),
      padding: const EdgeInsets.only(top: 2),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (sub.isNotEmpty) Flexible(child: Text('$sub ${Chu.nguoiTheoDoi}', maxLines: 1, overflow: TextOverflow.ellipsis, style: st)),
          if (_thich != null) ...[
            Text('  ·  ', style: st),
            Icon(Icons.thumb_up_outlined, size: 13, color: mauPhu),
            Text(' ${soGon(_thich!.$1)}', key: const Key('dongThich'), style: st),
          ],
        ]),
        if ((dang && td.tong > 0) || coGiong)
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (dang && td.tong > 0) Text('${Chu.daDichCau} ${td.xong}/${td.tong}${coGiong ? '' : ' ${Chu.cau}'}${td.duoiAi}', key: const Key('dongTienDo'), style: st),
            if (dang && td.tong > 0 && coGiong) Text('  ·  ', style: st),
            if (coGiong)
              Text('${Chu.giongDaTao} ${_pp.ltTT['daTao']}/${_pp.ltTT['tong']}${_pp.ltTT['coTu'] == true ? '' : ' (${Chu.gioCau})'}', key: const Key('dongGiong'), style: st),
            if (dang && td.tong > 0)
              InkWell(
                key: const Key('nutDungDich'),
                onTap: _db.dung,
                child: const Padding(padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4), child: Text(Chu.dungDich, style: TextStyle(fontSize: 12, color: Mau.nhan, fontWeight: FontWeight.w600))),
              ),
          ]),
      ]),
    );
  }

  // ---------- dòng kênh, thẻ Phụ đề | Tiếp theo ----------
  Widget _dongKenh({bool gon = false, bool k = false}) {
    final t = _tt;
    final ten = t?.v.kenh ?? _video.kenh;
    if (t == null && ten.isEmpty) {
      // chưa biết kênh: kiểu B vẫn hiện dòng tiến độ dịch / giọng
      return gon ? Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 6), child: _dongPhuKenh('', MauRap.chuPhu)) : const SizedBox.shrink();
    }
    final kenh = KenhYt(url: t?.kenhUrl ?? '', ten: ten, anh: t?.kenhAnh ?? '');
    final sub = soGon(t?.kenhSub ?? 0);
    final mauPhu =
        _toi ? MauRap.chuPhu : Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      key: const ValueKey('dongKenh'),
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 4),
      child: Row(children: [
        Expanded(
          child: InkWell(
            key: const Key('moKenh'),
            onTap: kenh.url.isEmpty
                ? null
                : () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ManHinhKenh(
                        kenh: kenh, goc: widget.goc, dich: widget.dich))),
            child: Row(children: [
              AnhKenh(anh: kenh.anh, ten: ten),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(ten,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                              color: _toi ? MauRap.chu : null)),
                      if (gon) _dongPhuKenh(sub, mauPhu),
                      if (!gon && sub.isNotEmpty)
                        Text('$sub ${Chu.nguoiTheoDoi}',
                            style: TextStyle(fontSize: 12, color: mauPhu)),
                      if (!gon && _thich != null)
                        Padding(
                          key: const Key('dongThich'),
                          padding: const EdgeInsets.only(top: 2),
                          child: Row(children: [
                            Icon(Icons.thumb_up_outlined,
                                size: 13, color: mauPhu),
                            Text(' ${soGon(_thich!.$1)}   ',
                                style: TextStyle(fontSize: 12, color: mauPhu)),
                            Icon(Icons.thumb_down_outlined,
                                size: 13, color: mauPhu),
                            Text(' ${soGon(_thich!.$2)}',
                                style: TextStyle(fontSize: 12, color: mauPhu)),
                          ]),
                        ),
                    ]),
              ),
            ]),
          ),
        ),
        if (!k) NutLuu(key: ValueKey('luu_${_video.id}'), v: _video), // 1.6.12 (trang K: Lưu ở hàng nút)
        if (!k) const SizedBox(width: 8),
        if (kenh.url.isNotEmpty)
          NutTheoDoi(key: ValueKey(kenh.url), kenh: kenh),
      ]),
    );
  }


  List<Widget> _dsTiepCon() {
    final ds = AnK.loc(_lq); // mục 8: bỏ video / kênh đã báo không quan tâm
    final mauPhu =
        _toi ? MauRap.chuPhu : Theme.of(context).colorScheme.onSurfaceVariant;
    return [
          const SizedBox(height: 8),
          if (_pp.hangCho.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                  '${Chu.hangCho}: ${_pp.hangCho.length} video sẽ phát sau video này',
                  style: TextStyle(fontSize: 13, color: mauPhu)),
            ),
          for (final v in _pp.hangCho) _dongTiep(v),
          if (_tt == null && !_ttLoi && !_laTep)
            const Padding(
                padding: EdgeInsets.all(24),
                child:
                    Center(child: CircularProgressIndicator(strokeWidth: 2.5))),
          if (_ttLoi)
            Padding(
                padding: const EdgeInsets.all(24),
                child: Text(Chu.chuaCoLienQuan,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: mauPhu))),
          for (final v in ds) _dongTiep(v),
          SizedBox(height: MediaQuery.paddingOf(context).bottom + 8),
        ];
  }

  Widget _dongTiep(VideoYt v) => DongVideo(
      v: v,
      onTap: () => moVideoYt(context, v, goc: widget.goc, dich: widget.dich),
      cuoi: NutMenu(v: v, goc: widget.goc, dich: widget.dich));


  Widget _phuDeTat() => Padding(
        key: const ValueKey('phuDeTat'),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          decoration: BoxDecoration(
              color: _toi
                  ? MauRap.vien
                  : Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Icon(Icons.closed_caption_off_outlined,
                color: _toi ? MauRap.chuPhu : null),
            const SizedBox(width: 12),
            Expanded(
                child: Text(Chu.phuDeDangTat,
                    style: TextStyle(color: _toi ? MauRap.chu : null))),
            FilledButton(
                key: const Key('batLaiPhuDe'),
                onPressed: () => _pp.datPhuDe(true),
                child: const Text(Chu.batLai)),
          ]),
        ),
      );

  /// Video dọc: trình phát không quảng cáo có lớp điều khiển riêng (chạm để hiện); trình phát chính thức dùng nút của nó.
  Widget _khungDoc() {
    final t = _them;
    if (t == null || !t.laGoc) return _video_;
    // vùng chạm chỉ là lớp video bên dưới; các nút nằm trên nên bấm nút không phải chờ xem có chạm 2 lần không
    return Stack(alignment: Alignment.center, children: [
      _vungCham(
          child: Stack(
              alignment: Alignment.center,
              children: [_video_, _lopNhay(), _lopVuotVa2x()])),
      if (_tvDang) _lopTv(), // 1.9.0
      _nhanGoc(),
      if (_hienNut) ...[
        Positioned(right: 0, top: 0, child: _nutBanhRang()),
        Positioned(right: 44, top: 0, child: IconButton(key: const Key('menuDangXem'), tooltip: Chu.them, color: Colors.white, icon: const Icon(Icons.more_vert),
            onPressed: () => moMenuVideo(context, _video, goc: widget.goc, dich: widget.dich, apDungTaiCho: _apCheDoTaiCho))),
        // 1.7.3 B2: mũi tên xuống = thu nhỏ trong app (thanh phát nhỏ), không bật cửa sổ nổi
        Positioned(left: 0, top: 0, child: IconButton(key: const Key('nutThuXuong'), tooltip: Chu.kThuNhoTrongApp, color: Colors.white, icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 28),
            onPressed: () { HopDen.thaoTac('Bấm mũi tên xuống → thu nhỏ'); Navigator.of(context).maybePop(); })),
        Positioned(left: 0, top: 44, child: _nutKhoa()),
        Positioned(right: 88, top: 0, child: _nutChup()),
        Positioned(right: 132, top: 0, child: _nutTv()), // 1.9.0
        Positioned(right: 44, bottom: 8, child: _nutCC()),
        Positioned.fill(
            child: IgnorePointer(
                child:
                    ColoredBox(color: Colors.black.withValues(alpha: 0.25)))),
        Row(mainAxisSize: MainAxisSize.min, children: [
          _nutTruoc(),
          const SizedBox(width: 28),
          Material(
            color: Colors.white.withValues(alpha: 0.92),
            shape: const CircleBorder(),
            child: IconButton(
              key: const Key('nutChay'),
              iconSize: 40,
              padding: const EdgeInsets.all(12),
              tooltip: t.dangChay ? Chu.tamDung : Chu.tiepTuc,
              color: const Color(0xFF141416),
              icon: Icon((_tvDang ? _tv['chay'] == true : t.dangChay) ? Icons.pause_rounded : Icons.play_arrow_rounded),
              onPressed: _doiChay,
            ),
          ),
          const SizedBox(width: 28),
          _nutKe(),
        ]),
        Positioned(
          right: 0,
          bottom: 8,
          child: IconButton(
              key: const Key('nutXemNgang'),
              tooltip: Chu.xemNgang,
              color: Colors.white,
              icon: const Icon(Icons.fullscreen),
              onPressed: _vaoNgang),
        ),
        Positioned(left: 8, right: 96, bottom: 14, child: _thanhTua()),
        // 1.7.3.4: thời gian đã xem / tổng (khôi phục)
        Positioned(
            left: 16,
            right: 96,
            bottom: 44,
            child: IgnorePointer(
                child: Text('$_truocGio${gioPhut(_ms)} / ${_tongMs > 0 ? gioPhut(_tongMs) : '--:--'}',
                    key: const Key('thoiGianDoc'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()], shadows: [Shadow(blurRadius: 4)])))),
      ],
      if (_pp.pdTrenHinh && !_tvDang && !_hienNut) // 1.9.1 (ẩn khi đang hiện nút để không đè nút): phụ đề trên hình ở màn dọc — giữ rồi kéo, vuốt ngang nhảy câu
        Positioned.fill(child: LayoutBuilder(builder: (_, c) => Stack(children: [
              AnimatedPositioned(
                duration: Duration(milliseconds: _keoPd ? 0 : 200),
                left: 12,
                right: 12,
                bottom: 8 + _pdNangDoc,
                child: _cuChiPhuDe(
                    DecoratedBox(
                        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(6)),
                        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), child: _phuDeTren(co: 14, choPhepHai: false))),
                    doc: true,
                    caoKhung: c.maxHeight),
              ),
              if (_nhay != 0) Center(child: IgnorePointer(child: _nhanNhay())),
            ]))),
      if (_chop) _lopChop(),
    ]);
  }



  Widget? _baoPhuDe() {
    if (_ds.isNotEmpty) return null;
    final chu = _dangLayPhuDe
        ? Chu.dangLayPhuDe
        : (_pd.loi.isNotEmpty ? Chu.khongCoPhuDe : '');
    if (chu.isEmpty) return null;
    return Padding(
      key: const ValueKey('baoPhuDe'),
      padding: const EdgeInsets.all(KichThuoc.le),
      child: Text(chu,
          style: TextStyle(
              color: _toi
                  ? MauRap.chuPhu
                  : Theme.of(context).colorScheme.onSurfaceVariant)),
    );
  }

  /// Câu phụ đề hiện trên video (xem ngang, cửa sổ nhỏ).
  Widget _phuDeTren({required double co, bool choPhepHai = true}) {
    if (!_pp.phuDeBat || _i < 0 || _i >= _ds.length)
      return const SizedBox.shrink(); // M7
    final vi =
        _pp.hocTap ? '' : _viCua(_i); // M16: chế độ học chỉ hiện tiếng Anh
    final goc = _ds[_i].chu;
    Widget o(String chu, TextStyle st) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(4)),
          child: Text(chu, textAlign: TextAlign.center, style: st),
        );
    final chinh = TextStyle(
        color: MauRap.phuDe,
        fontSize: co,
        fontWeight: FontWeight.w600,
        height: 1.35);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (choPhepHai && _haiDong && vi.isNotEmpty) ...[
        o(goc, TextStyle(color: MauRap.chu, fontSize: co * 0.72, height: 1.35)),
        const SizedBox(height: 4)
      ],
      o(vi.isNotEmpty ? vi : goc, chinh),
    ]);
  }

  Widget _veThuNho() => Scaffold(
        key: const Key('manThuNho'),
        backgroundColor: Colors.black,
        body: Stack(children: [
          Center(child: _video_),
          Positioned(
              left: 6,
              right: 6,
              bottom: 6,
              child: _phuDeTren(co: 12, choPhepHai: false)),
        ]),
      );

  Widget _veNgang() {
    final t = _them;
    final goc = t != null && t.laGoc;
    final le = MediaQuery.paddingOf(context);
    final nutHang = Row(children: [
      if (goc && _coTruoc)
        IconButton(key: const Key('nutVideoTruocNgang'), tooltip: Chu.videoTruoc, color: Colors.white, icon: const Icon(Icons.skip_previous_rounded), onPressed: _bamTruoc),
      if (goc)
        IconButton(
            tooltip: t.dangChay ? Chu.tamDung : Chu.tiepTuc,
            color: Colors.white,
            icon: Icon(
                t.dangChay ? Icons.pause_rounded : Icons.play_arrow_rounded),
            onPressed: _doiChay),
      if (goc && _videoKe != null)
        IconButton(key: const Key('nutVideoKeNgang'), tooltip: Chu.videoKe, color: Colors.white, icon: const Icon(Icons.skip_next_rounded), onPressed: _bamKe),
      Text('${gioPhut(_ms)} / ${gioPhut(_tongMs)}',
          style: const TextStyle(color: MauRap.chu, fontSize: 13)),
      // 1.9.1: máy nhỏ nằm ngang không đủ chỗ cho mọi nút → hàng nút bên phải vuốt ngang được, không tràn
      Expanded(
        child: Align(
          alignment: Alignment.centerRight,
          child: SingleChildScrollView(
            key: const Key('hangNutNgang'),
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                    key: const Key('nutDichNgang'),
                    tooltip: Chu.nutDich,
                    color: _db.dangDich(_pd.id) || _vi.isNotEmpty
                        ? Mau.nhanSang
                        : Colors.white,
                    icon: const Icon(Icons.translate),
                    onPressed: _bamDich),
                _nutTv(),
                _nutChup(),
                _nutCC(),
                _nutBanhRang(),
                _nutKhoa(),
                TextButton.icon(
                  key: const Key('nutHaiDong'),
                  onPressed: _doiHaiDong,
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  icon: Icon(_haiDong ? Icons.subtitles : Icons.subtitles_outlined),
                  label: Text(_haiDong ? '2' : '1',
                      semanticsLabel: _haiDong ? Chu.haiDong : Chu.motDong,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                IconButton(
                    key: const Key('nutThoatNgang'),
                    tooltip: Chu.thoatNgang,
                    color: Colors.white,
                    icon: const Icon(Icons.fullscreen_exit),
                    onPressed: _raNgang),
            ]),
          ),
        ),
      ),
    ]);
    if (!goc) {
      // trình phát chính thức: phụ đề và nút nằm ngoài khung video (quy định YouTube)
      return Scaffold(
        key: const Key('manNgang'),
        backgroundColor: Colors.black,
        body: Padding(
          padding: EdgeInsets.fromLTRB(le.left + 8, 0, le.right + 8, 0),
          child: Column(children: [
            Expanded(child: Center(child: _video_)),
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: _phuDeTren(co: 17)),
            nutHang,
          ]),
        ),
      );
    }
    return Scaffold(
      key: const Key('manNgang'),
      backgroundColor: Colors.black,
      body: Stack(fit: StackFit.expand, children: [
        _vungCham(
            ngang: true,
            child: Stack(fit: StackFit.expand, children: [
              Center(child: _video_),
              _lopNhay(),
              _lopVuotVa2x()
            ])),
        _lopTiepTheo(), // 1.9.4 màn kết thúc (màn ngang)
        AnimatedPositioned(
          duration: Duration(milliseconds: _keoPd ? 0 : 200),
          left: le.left + 90,
          right: le.right + 90,
          bottom: (_hienNut ? 96 : 24) + _pdNang,
          child: _cuChiPhuDe(_phuDeTren(co: 21)), // 1.8.0: giữ rồi kéo lên xuống, vuốt ngang nhảy câu
        ),
        if (_nhay != 0) Center(child: IgnorePointer(child: _nhanNhay())),
        if (_chop) _lopChop(),
        if (_hienNut) ...[
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xC0000000), Color(0x00000000)])),
              child: Padding(
                padding:
                    EdgeInsets.fromLTRB(le.left + 16, 8, le.right + 16, 16),
                child: Row(children: [
                  IconButton(
                      tooltip: Chu.thoatNgang,
                      color: Colors.white,
                      icon: const Icon(Icons.arrow_back),
                      onPressed: _raNgang),
                  Expanded(
                      child: Text(_video.ten,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w500))),
                ]),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Color(0xCC000000), Color(0x00000000)])),
              child: Padding(
                padding:
                    EdgeInsets.fromLTRB(le.left + 16, 16, le.right + 16, 4),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: _thanhTua(cao: 4)),
                  nutHang
                ]),
              ),
            ),
          ),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = _veTatCa(context);
    // M14: khoá màn → lớp chặn chạm phủ lên trên, nút Quay lại cũng không ăn
    return PopScope(
      canPop: !_khoaMan,
      onPopInvokedWithResult: (daRoi, _) {
        if (!daRoi && _khoaMan) _hienNutMo(); // 1.9.11: vuốt Quay lại khi đang khoá → hiện nút mở
      },
      child: Stack(children: [w, if (_khoaMan) _lopKhoa(), if (_demKhoa > 0) _nhayKhoa()]),
    );
  }

  Widget _veTatCa(BuildContext context) {
    if (DongCo.dangThuNho.value) return _veThuNho(); // M4
    // điện thoại xoay ngang (màn thấp) → xem ngang; máy tính bảng nằm ngang vẫn đủ chỗ cho bố cục thường
    final co = MediaQuery.sizeOf(context);
    final ngang = _ngangBat || (co.width > co.height && co.height < 500);
    _vuaNgang = ngang;
    if (ngang) return _veNgang(); // M3
    return _veK(context); // 1.7.3 trang K
  }
}

/// M16: che từ tiếng Anh dài nhất (≥ 4 chữ cái) bằng dấu gạch.
String cheTuTiengAnh(String s) {
  final m = RegExp(r"[A-Za-z']{4,}").allMatches(s).toList();
  if (m.isEmpty) return s;
  m.sort((a, b) => (b.end - b.start).compareTo(a.end - a.start));
  final w = m.first;
  return s.replaceRange(w.start, w.end, '_' * (w.end - w.start).clamp(3, 8));
}


/// 1.9.11 M14: nút mở khoá màn hình — giữ 0,6 giây, vòng tròn chạy quanh ổ khoá; thả sớm thì vòng lùi về.
class _NutGiuMo extends StatefulWidget {
  final VoidCallback mo, dangGiu, thaRa;
  const _NutGiuMo({super.key, required this.mo, required this.dangGiu, required this.thaRa});
  @override
  State<_NutGiuMo> createState() => _NutGiuMoState();
}

class _NutGiuMoState extends State<_NutGiuMo> with SingleTickerProviderStateMixin {
  late final _ac = AnimationController(vsync: this, duration: const Duration(milliseconds: 600))
    ..addStatusListener((st) {
      if (st == AnimationStatus.completed) widget.mo();
    });

  @override
  void dispose() {
    _ac.dispose();
    super.dispose();
  }

  void _giu() {
    widget.dangGiu();
    HapticFeedback.selectionClick();
    _ac.forward();
  }

  void _tha() {
    if (_ac.isCompleted) return;
    _ac.animateBack(0, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
    widget.thaRa();
  }

  @override
  // Listener (chạm thô), không dùng GestureDetector: lớp khoá phía sau cũng bắt chạm, hai bên tranh nhau
  //  thì "giữ" chỉ được biết khi đã thả tay — vòng tròn không chạy kịp.
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => _giu(),
        onPointerUp: (_) => _tha(),
        onPointerCancel: (_) => _tha(),
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 20, 8),
          decoration: BoxDecoration(color: const Color(0xB3000000), borderRadius: BorderRadius.circular(32)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              width: 40,
              height: 40,
              child: AnimatedBuilder(
                animation: _ac,
                builder: (_, __) => Stack(alignment: Alignment.center, children: [
                  CircularProgressIndicator(value: _ac.value, strokeWidth: 2.5, color: Colors.white, backgroundColor: const Color(0x33FFFFFF)),
                  Icon(_ac.value > 0.95 ? Icons.lock_open_rounded : Icons.lock_rounded, color: Colors.white, size: 20),
                ]),
              ),
            ),
            const SizedBox(width: 10),
            const Text(Chu.giuDeMo, style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w500)),
          ]),
        ),
      );
}
