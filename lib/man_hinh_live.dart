// 1.7.7 MÀN XEM LIVE — hướng A "Rạp chiếu" (mẫu duyệt: claude.ai/artifact/5aGTMF66mGpHovz2CHGj9K)
// Video chạy SAU trực tiếp 30 giây; trong lúc đó lõi (NgheLive.kt) nghe trước + dịch, mỗi câu gắn giờ thật lúc nói.
// Màn này hỏi lõi mỗi 0,4 giây: giờ thật đang chiếu → câu đúng lúc đó → hiện dưới video (tiếng Việt to, câu gốc nhỏ).
//
// LỖI DỰ KIẾN:
//  LI1 buổi live không cho tua lại (chậm chưa đủ 25 giây) → dừng hình, vòng cam đếm ngược tới khi đủ, rồi phát
//  LI2 bấm "Trực tiếp" → sát trực tiếp, phụ đề dạng nhanh (câu mới nhất, chạy sau lời nói); "Khớp phụ đề" → lùi lại cho khớp
//  LI3 thiếu khoá Groq → ô "Cần khoá AI để dịch" + "Nhập khoá" (mở Cổng nối AI), nhập xong bật lại phần nghe
//  LI4 buổi live kết thúc → "Buổi live đã kết thúc" + "Xem lại"
//  LI5 rời màn → dừng nghe, dừng đọc, đóng trình phát
//  LI6 Lồng tiếng bật → mỗi câu mới đọc tiếng Việt, tiếng gốc nhỏ lại 30%; tắt → trả tiếng gốc 100%
//  LI7 lỗi kênh native → không văng, ghi hộp đen
// 1.7.8 NGUỒN NGHE DỰ PHÒNG (lib/nguon_nghe.dart):
//  LI8 nhãn nguồn đang nghe có chữ + màu ở góc dưới video (cách A đã chốt)
//  LI9 chuyển nguồn → thẻ "Đã chuyển sang …" + "Đổi" (chỉ khi nguồn đó bật chuông); quay về nguồn số 1 → "Đã quay về …"
//  LI10 còn mỗi nghe trên máy mà chưa có gói → thẻ "Cần tải gói nghe … · NN MB" + "Tải" → thanh tải nhỏ màu cam
import 'dart:async';
import 'package:flutter/material.dart';
import 'bao_nhe.dart';
import 'phien_phat.dart';
import 'package:flutter/services.dart';
import 'cai_dat_ai.dart';
import 'cai_dat_phien_dich.dart';
import 'cau_hinh.dart';
import 'chu.dart';
import 'dong_co.dart';
import 'hop_den.dart';
import 'man_hinh_ai.dart';
import 'man_hinh_youtube.dart' show moVideoYt;
import 'kho_khoa.dart';
import 'nguon_nghe.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'trang_k.dart' show MauK;
import 'youtube.dart';

const int kDoTreMs = 30000;
const _mauLive = Color(0xFFC42A31); // nhãn TRỰC TIẾP, chữ trắng 5,6:1
const _mauPd = Color(0xFFFFE27A); // phụ đề vàng (giữ như phụ đề thường)

class ManHinhLive extends StatefulWidget {
  final VideoYt video;
  final String goc, dich;
  const ManHinhLive({super.key, required this.video, this.goc = 'en', this.dich = 'vi'});
  @override
  State<ManHinhLive> createState() => _ManHinhLiveState();
}

class _ManHinhLiveState extends State<ManHinhLive> {
  int? _tex;
  String _hls = '';
  String _loiMo = '';
  Timer? _nhip, _demNguoc;
  Map _tt = const {};
  bool _khop = true, _dich = true, _long = false, _hienNut = false, _toan = false, _daKiemDem = false, _theo = false;
  int _dem = 0; // LI1
  String _goc = 'auto';
  int _bdDaDoc = -1;
  CauHinhNguon _nguon = CauHinhNguon(CauHinhNguon.docChuoi(null));
  int _skDaXem = -1; // LI9: số sự kiện chuyển nguồn đã hiện
  ({String id, bool quayVe})? _baoNguon;
  Timer? _anBao;
  Map? _goi2; // LI10: tiến độ tải gói nghe

  Future<T?> _goi<T>(String m, [Map<String, Object?>? a]) async {
    try {
      return await DongCo.kenh.invokeMethod<T>(m, a);
    } catch (e) {
      HopDen.loi('Live $m: $e'); // LI7
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    HopDen.thaoTac('Mở live ${widget.video.id}');
    _mo();
    if (widget.video.kenhUrl.isNotEmpty) KhoRieng.dangTheoDoi(widget.video.kenhUrl).then((v) => mounted ? setState(() => _theo = v) : null);
  }

  Future<void> _mo() async {
    final r = await _goi<Map>('pgMo', {'id': widget.video.id, 'ms': 0}) ?? const {'ok': false, 'loi': 'không trả lời'};
    if (!mounted) return;
    if (r['ok'] != true || r['live'] != true) {
      setState(() => _loiMo = (r['loi'] as String?) ?? 'không phát được');
      HopDen.loi('Live: không mở được ${widget.video.id}: $_loiMo');
      return;
    }
    setState(() {
      _tex = (r['tex'] as num?)?.toInt();
      _hls = (r['hls'] as String?) ?? '';
    });
    await _batNghe();
    _nhip = Timer.periodic(const Duration(milliseconds: 400), (_) => _hoi());
  }

  /// "Tiếng Anh" → "tiếng Anh" (giữa câu).
  String get _tenNho => _ngonNguMay.ten.replaceFirst('Tiếng', 'tiếng');

  /// Gói nghe trên máy theo tiếng gốc (Tự nhận → tiếng Anh).
  NgonNgu get _ngonNguMay => kNgonNguGoc.firstWhere((n) => n.ma == (_goc == 'auto' ? 'en' : _goc), orElse: () => kNgonNguGoc.first);

  Future<void> _batNghe() async {
    final ai = await CaiDatAi.doc();
    final pd = await CaiDatPhienDich.doc();
    _nguon = await CauHinhNguon.doc();
    final khoaGemini = await KhoKhoa.doc(await SharedPreferences.getInstance(), 'aiKhoa_gemini');
    final tt = await _goi<String>('liveBat', {
      'hls': _hls,
      'goc': _goc,
      'dich': widget.dich,
      ...ai.thamSo(),
      ...await pd.thamSo(),
      'khoaGemini': khoaGemini,
      'nguonNghe': _nguon.chuoi,
      'quayVe': _nguon.quayVe,
      'vosk': _ngonNguMay.vosk,
    });
    _skDaXem = -1;
    HopDen.ghi('TT', 'Live: phần nghe → $tt (tiếng gốc $_goc)');
  }

  Future<void> _hoi() async {
    final m = await _goi<Map>('liveTrangThai');
    if (m == null || !mounted) return;
    // LI1: chậm chưa đủ → dừng hình đếm ngược (chỉ kiểm một lần lúc mở)
    final tre = (m['tre'] as num?)?.toInt() ?? -1;
    if (!_daKiemDem && tre >= 0 && m['dem'] != true) {
      _daKiemDem = true;
      if (tre < kDoTreMs - 5000) _batDem(((kDoTreMs - tre) / 1000).ceil());
    }
    // LI6: đọc câu mới
    final c = _cauHien(m);
    final bd = (c?['bd'] as num?)?.toInt() ?? -1;
    if (_long && c != null && bd != _bdDaDoc) {
      _bdDaDoc = bd;
      _goi('liveDoc', {'cau': c['dich']});
    }
    // LI9: sự kiện chuyển nguồn mới
    final sk = (m['suKien'] as List?)?.whereType<Map>().toList() ?? const [];
    if (_skDaXem < 0) {
      _skDaXem = sk.isEmpty ? 0 : (sk.last['so'] as num).toInt(); // lần đầu: nguồn ban đầu không cần báo
    } else {
      for (final e in sk.where((e) => (e['so'] as num).toInt() > _skDaXem)) {
        _skDaXem = (e['so'] as num).toInt();
        HopDen.ghi('TT', 'Live: chuyển nguồn nghe → ${e['id']}${e['quayVe'] == true ? ' (quay về)' : ''}');
        if (e['bao'] == true) _hienBaoNguon(e['id'] as String, e['quayVe'] == true);
      }
    }
    // LI10: đang tải gói nghe
    if (_goi2?['dangTai'] == true) {
      final g = await _goi<Map>('liveGoiTt', {'vosk': _ngonNguMay.vosk});
      if (mounted && g != null) _goi2 = g['dangTai'] == true ? g : null; // xong hoặc lỗi → ẩn thanh tải (lỗi thì thẻ Cần tải hiện lại)
      if (g?['loi'] is String && (g!['loi'] as String).isNotEmpty) HopDen.loi('Live: tải gói nghe ${g['loi']}');
    }
    setState(() => _tt = m);
  }

  void _hienBaoNguon(String id, bool quayVe) {
    _anBao?.cancel();
    setState(() => _baoNguon = (id: id, quayVe: quayVe));
    _anBao = Timer(const Duration(seconds: 5), () => mounted ? setState(() => _baoNguon = null) : null);
  }

  Future<void> _moNguon() async {
    HopDen.thaoTac('Live: mở Nguồn nghe');
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: MauK.the,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => ToNguonNghe(
        cauHinh: _nguon,
        trangThai: (_tt['nguonTt'] as Map?) ?? const {},
        doi: (c) async {
          await c.luu();
          HopDen.thaoTac('Live: nguồn nghe ${c.chuoi}${c.quayVe ? '' : ' (không tự quay về)'}');
          await _goi('liveNguon', {'nguonNghe': c.chuoi, 'quayVe': c.quayVe});
        },
      ),
    );
  }

  Future<void> _taiGoi() async {
    HopDen.thaoTac('Live: tải gói nghe ${_ngonNguMay.ma}');
    setState(() => _goi2 = {'dangTai': true, 'phanTram': 0});
    await _goi('liveTaiGoi', {'vosk': _ngonNguMay.vosk});
  }

  void _batDem(int giay) {
    HopDen.ghi('TT', 'Live: chậm chưa đủ → chờ $giay giây cho khớp phụ đề');
    _goi('pgChay', {'co': false});
    setState(() => _dem = giay);
    _demNguoc = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _dem--);
      if (_dem <= 0) {
        t.cancel();
        _goi('pgChay', {'co': true});
      }
    });
  }

  Map? _cauHien(Map m) => (_khop ? m['cau'] : m['cauMoi']) as Map?;

  bool get _het => _tt['tt'] == 'het' || _tt['hetLive'] == true;

  void _doiKhop() {
    HopDen.thaoTac(_khop ? 'Live: về trực tiếp' : 'Live: khớp phụ đề');
    _goi(_khop ? 'liveTrucTiep' : 'liveKhop');
    setState(() => _khop = !_khop);
  }

  void _doiLong() {
    setState(() => _long = !_long);
    HopDen.thaoTac('Live: lồng tiếng ${_long ? 'bật' : 'tắt'}');
    _goi('pgAmLuong', {'phanTram': _long ? 30 : 100});
    if (!_long) _goi('liveNgungDoc');
  }

  Future<void> _chonTieng() async {
    final ds = [('auto', Chu.tuNhanTieng), for (final n in kNgonNguGoc.where((n) => n.ma != widget.dich)) (n.ma, n.ten)];
    final chon = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: MauK.the,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text(Chu.kTiengGoc, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: MauK.chu))),
          for (final (ma, ten) in ds)
            ListTile(
              key: Key('tiengLive_$ma'),
              title: Text(ten, style: const TextStyle(color: MauK.chu)),
              trailing: ma == _goc ? const Icon(Icons.check, color: MauK.tim) : null,
              onTap: () => Navigator.pop(c, ma),
            ),
        ]),
      ),
    );
    if (chon == null || chon == _goc || !mounted) return;
    HopDen.thaoTac('Live: tiếng gốc $chon');
    setState(() => _goc = chon);
    await _batNghe();
  }

  Future<void> _nhapKhoa() async {
    final ai = await CaiDatAi.doc();
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ManHinhAi(caiDat: ai, goc: widget.goc, dich: widget.dich)));
    if (mounted) await _batNghe(); // LI3
  }

  void _toanMan() {
    setState(() => _toan = !_toan);
    if (_toan) {
      SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  @override
  void dispose() {
    _nhip?.cancel();
    _demNguoc?.cancel();
    _anBao?.cancel();
    _goi('liveDung'); // LI5
    _goi('liveNgungDoc');
    // 1.9.9 L2B-1: Xem lại / mở video khác từ Live → màn video mới đã dùng trình phát trước khi màn này đóng → không đóng nhầm
    if (PhienPhat.ban.khung == null) _goi('pgDong');
    if (_toan) {
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  // ---------------- giao diện ----------------
  @override
  Widget build(BuildContext context) {
    final video = _khungVideo();
    // 1.9.9 X31: xoay ngang → video chiếm cả màn (như màn phát video), không đẩy nội dung tràn khỏi màn
    final cm = MediaQuery.sizeOf(context);
    if (!_toan && cm.width > cm.height && cm.height < 480) { // điện thoại xoay ngang (máy tính bảng ngang vẫn đủ chỗ)
      return Scaffold(backgroundColor: Colors.black, body: Center(child: video));
    }
    if (_toan) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (daPop, _) => daPop ? null : _toanMan(),
        child: Scaffold(backgroundColor: Colors.black, body: Center(child: video)),
      );
    }
    return Scaffold(
      backgroundColor: MauK.nen,
      body: Stack(children: [
        SafeArea(
        bottom: false,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          video,
          if (_tt['tt'] == 'khoa') _oKhoa() else if (_dich && !_het) _dongPhuDe(),
          Expanded(
            child: ListView(padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 16), children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text(widget.video.ten, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.35, color: MauK.chu)),
              ),
              _dongKenh(),
              _hangNut(),
            ]),
          ),
        ]),
      ),
        Positioned(left: 12, right: 12, bottom: MediaQuery.paddingOf(context).bottom + 18, child: _theDay()),
      ]),
    );
  }

  /// Thẻ ở đáy màn: tải gói nghe (LI10) > cần tải (LI10) > đã chuyển nguồn (LI9).
  Widget _theDay() {
    final g = _goi2;
    if (g != null && g['dangTai'] == true) {
      final pt = ((g['phanTram'] as num?) ?? 0).toInt().clamp(0, 100);
      return _the(
        key: const Key('theTaiGoi'),
        bieu: Icons.download_rounded,
        mau: MauK.cam,
        nen: MauK.camNen,
        chu: '${Chu.nguonGoiNghe} ${_tenNho}',
        phai: Text('$pt%', style: const TextStyle(fontSize: 13, color: MauK.phu, fontFeatures: [FontFeature.tabularFigures()])),
        duoi: ClipRRect(borderRadius: BorderRadius.circular(2), child: LinearProgressIndicator(value: pt / 100, minHeight: 3, color: MauK.cam, backgroundColor: MauK.the2)),
      );
    }
    if (_tt['tt'] == 'tai') {
      return _the(
        key: const Key('theCanTai'),
        bieu: Icons.smartphone_rounded,
        mau: MauK.cam,
        nen: MauK.camNen,
        chu: '${Chu.nguonCanTai} ${_tenNho} · ${_ngonNguMay.mb}\u00A0MB',
        phai: TextButton(key: const Key('nutTaiGoi'), onPressed: _taiGoi, child: const Text(Chu.nguonTai, style: TextStyle(color: MauK.tim, fontWeight: FontWeight.w600))),
      );
    }
    final b = _baoNguon;
    if (b == null) return const SizedBox.shrink();
    final v = veNguon(b.id);
    return _the(
      key: Key('baoNguon_${b.id}'),
      bieu: v.ic,
      mau: v.chu,
      nen: v.nen,
      chu: '${b.quayVe ? Chu.nguonDaQuayVe : Chu.nguonDaChuyen} ${v.ten}',
      phai: b.quayVe ? null : TextButton(key: const Key('nutDoiNguon'), onPressed: _moNguon, child: const Text(Chu.nguonDoi, style: TextStyle(color: MauK.tim, fontWeight: FontWeight.w600))),
    );
  }

  Widget _the({required Key key, required IconData bieu, required Color mau, required Color nen, required String chu, Widget? phai, Widget? duoi}) => Material(
        key: key,
        color: MauBao.nen, // 1.9.8: cùng kiểu thông báo nhẹ
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: MauBao.vien, width: 0.5)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 6, 6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Container(width: 30, height: 30, decoration: BoxDecoration(color: nen, shape: BoxShape.circle), child: Icon(bieu, size: 17, color: mau)),
              const SizedBox(width: 10),
              Expanded(child: Text(chu, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: MauBao.chu, height: 1.3))),
              if (phai != null) phai,
            ]),
            if (duoi != null) Padding(padding: const EdgeInsets.fromLTRB(0, 10, 4, 0), child: duoi),
          ]),
        ),
      );

  Widget _khungVideo() {
    final chu = _khop && !_het;
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: GestureDetector(
        onTap: () => setState(() => _hienNut = !_hienNut),
        child: Stack(fit: StackFit.expand, children: [
          ColoredBox(
            color: Colors.black,
            child: _tex != null
                ? Texture(key: const Key('textureLive'), textureId: _tex!)
                : _loiMo.isNotEmpty
                    ? Center(
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(Chu.khongPhatDuoc, style: const TextStyle(color: Colors.white)),
                        const SizedBox(height: 10),
                        // 1.9.9 L2B-12: mở live lỗi (mất mạng…) → có nút Thử lại, không phải thoát ra vào lại
                        TextButton.icon(
                          key: const Key('nutThuLaiLive'),
                          style: TextButton.styleFrom(foregroundColor: Colors.white),
                          onPressed: () {
                            HopDen.thaoTac('Thử lại mở live ${widget.video.id}');
                            setState(() => _loiMo = '');
                            _mo();
                          },
                          icon: const Icon(Icons.refresh),
                          label: const Text(Chu.thuLai),
                        ),
                      ]))
                    : const Center(child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))),
          ),
          if (_toan && _dich) Positioned(left: 24, right: 24, bottom: 24, child: _phuDeTrenHinh()),
          if (_dich && !_het && _tt['nguon'] is String) Positioned(left: 10, bottom: 12, child: NhanNguon(_tt['nguon'] as String)), // LI8
          if (_dem > 0) _vongDem(),
          if (_het) _ketThuc(),
          if (_hienNut && _dem <= 0 && !_het)
            Center(
              child: Material(
                color: Colors.white.withValues(alpha: 0.92),
                shape: const CircleBorder(),
                child: IconButton(
                  key: const Key('nutChayLive'),
                  iconSize: 36,
                  padding: const EdgeInsets.all(12),
                  color: const Color(0xFF141416),
                  tooltip: _tt['chay'] == true ? Chu.tamDung : Chu.tiepTuc,
                  icon: Icon(_tt['chay'] == true ? Icons.pause_rounded : Icons.play_arrow_rounded),
                  onPressed: () => _goi('pgChay', {'co': _tt['chay'] != true}),
                ),
              ),
            ),
          Positioned(
            left: 10,
            top: 10,
            child: Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(color: _mauLive, borderRadius: BorderRadius.circular(4)),
                child: const Text(Chu.nhanLive, style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.3)),
              ),
              if (chu) ...[
                const SizedBox(width: 6),
                Container(
                  key: const Key('nhanTreLive'),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.65), borderRadius: BorderRadius.circular(4)),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.timer_outlined, size: 13, color: Colors.white),
                    SizedBox(width: 4),
                    Text(Chu.liveTre, style: TextStyle(color: Colors.white, fontSize: 12)),
                  ]),
                ),
              ],
            ]),
          ),
          Positioned(
            left: 0,
            top: 36,
            child: IconButton(
                key: const Key('nutThuNhoLive'),
                tooltip: Chu.dong,
                color: Colors.white,
                icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 28),
                onPressed: () => _toan ? _toanMan() : Navigator.of(context).maybePop()),
          ),
          if (_dem <= 0 && !_het)
            Positioned(
              right: 50,
              top: 8,
              child: Material(
                color: _khop ? Colors.black.withValues(alpha: 0.65) : MauK.timNen,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  key: const Key('nutKhopLive'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: _doiKhop,
                  child: SizedBox(
                    height: 32,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 11),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(_khop ? Icons.skip_next_rounded : Icons.timer_outlined, size: 15, color: _khop ? Colors.white : MauK.tim),
                        const SizedBox(width: 5),
                        Text(_khop ? Chu.liveVeTrucTiep : Chu.liveKhop,
                            style: TextStyle(fontSize: 12.5, color: _khop ? Colors.white : MauK.tim, fontWeight: _khop ? FontWeight.w400 : FontWeight.w600)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            right: 0,
            top: 2,
            child: IconButton(
                key: const Key('nutToanManLive'),
                tooltip: Chu.toanManHinh,
                color: Colors.white,
                icon: Icon(_toan ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded),
                onPressed: _toanMan),
          ),
          Positioned(left: 0, right: 0, bottom: 0, height: 3, child: _thanhTienDo(chu)),
        ]),
      ),
    );
  }

  /// Phần xanh lá = chỗ đang xem; đoạn gạch cam = 30 giây đang nghe + dịch trước.
  Widget _thanhTienDo(bool khop) => LayoutBuilder(builder: (_, c) {
        final duoi = khop ? c.maxWidth * 0.07 : 0.0;
        return Stack(children: [
          Positioned.fill(child: ColoredBox(color: Colors.white.withValues(alpha: 0.2))),
          Positioned(left: 0, top: 0, bottom: 0, width: c.maxWidth - duoi, child: const ColoredBox(color: MauK.tienDo)),
          if (khop) Positioned(right: 0, top: 0, bottom: 0, width: duoi, child: const CustomPaint(painter: _VeGach())),
        ]);
      });

  Widget _vongDem() => ColoredBox(
        key: const Key('demLive'),
        color: Colors.black.withValues(alpha: 0.45),
        child: Center(
          child: SizedBox(
            width: 64,
            height: 64,
            child: Stack(alignment: Alignment.center, children: [
              TweenAnimationBuilder<double>(
                tween: Tween(end: _dem / (kDoTreMs / 1000)),
                duration: const Duration(milliseconds: 900),
                builder: (_, v, __) => CircularProgressIndicator(value: 1 - v.clamp(0, 1), strokeWidth: 4, color: MauK.cam, backgroundColor: Colors.white24),
              ),
              Text('$_dem', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
            ]),
          ),
        ),
      );

  Widget _ketThuc() => ColoredBox(
        key: const Key('hetLive'),
        color: Colors.black.withValues(alpha: 0.6),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Text(Chu.liveHet, style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('nutXemLaiLive'),
            style: FilledButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.92), foregroundColor: const Color(0xFF141416), shape: const StadiumBorder()),
            onPressed: () => moVideoYt(context, widget.video.doi(live: false), goc: widget.goc, dich: widget.dich),
            icon: const Icon(Icons.replay_rounded),
            label: const Text(Chu.liveXemLai, style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ]),
      );

  Widget _dongPhuDe() {
    final c = _cauHien(_tt);
    final dangCho = c == null;
    return Container(
      key: const Key('phuDeLive'),
      color: Colors.black,
      constraints: const BoxConstraints(minHeight: 96),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      alignment: Alignment.center,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: dangCho
            ? const _SongCho(key: ValueKey('cho'))
            : Column(key: ValueKey(c['bd']), mainAxisSize: MainAxisSize.min, children: [
                Text('${c['dich']}',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _khop ? _mauPd : const Color(0xFFE8E2C0), fontSize: 18, height: 1.4, fontWeight: FontWeight.w500)),
                if (_khop) ...[
                  const SizedBox(height: 4),
                  Text('${c['goc']}', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF9A9AA0), fontSize: 14, height: 1.35)),
                ],
              ]),
      ),
    );
  }

  Widget _phuDeTrenHinh() {
    final c = _cauHien(_tt);
    if (c == null) return const SizedBox.shrink();
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        color: Colors.black.withValues(alpha: 0.72),
        child: Text('${c['dich']}', textAlign: TextAlign.center, style: const TextStyle(color: _mauPd, fontSize: 20, height: 1.4)),
      ),
    );
  }

  Widget _oKhoa() => Container(
        key: const Key('oKhoaLive'),
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: MauK.the, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(color: MauK.camNen, shape: BoxShape.circle),
            child: const Icon(Icons.key_rounded, color: MauK.cam, size: 22),
          ),
          const SizedBox(width: 12),
          const Expanded(child: Text(Chu.liveCanKhoa, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: MauK.chu))),
          FilledButton(
            key: const Key('nutNhapKhoaLive'),
            style: FilledButton.styleFrom(backgroundColor: MauK.chu, foregroundColor: MauK.nen, shape: const StadiumBorder()),
            onPressed: _nhapKhoa,
            child: const Text(Chu.liveNhapKhoa, style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ]),
      );

  Widget _dongKenh() {
    final v = widget.video;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(children: [
        CircleAvatar(radius: 19, backgroundColor: MauK.the2, child: Text(v.kenh.isEmpty ? '' : v.kenh.characters.first.toUpperCase(), style: const TextStyle(color: MauK.chu))),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(v.kenh, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: MauK.chu)),
            if (v.xem > 0) Text('${_so(v.xem)} ${Chu.liveDangXem}', style: const TextStyle(fontSize: 12.5, color: MauK.phu)),
          ]),
        ),
        if (v.kenhUrl.isNotEmpty)
          FilledButton(
            key: const Key('nutTheoDoiLive'),
            style: FilledButton.styleFrom(
                backgroundColor: _theo ? MauK.the2 : MauK.chu, foregroundColor: _theo ? MauK.chu : MauK.nen, shape: const StadiumBorder(), minimumSize: const Size(0, 36)),
            onPressed: () async {
              await KhoRieng.theoDoi(KenhYt(url: v.kenhUrl, ten: v.kenh), !_theo);
              if (mounted) setState(() => _theo = !_theo);
            },
            child: Text(_theo ? Chu.daTheoDoi : Chu.theoDoi, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
      ]),
    );
  }

  static String _so(int n) {
    final s = n.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
      b.write(s[i]);
    }
    return b.toString();
  }

  Widget _hangNut() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(children: [
          _nut(Icons.subtitles_outlined, Chu.nutDich, _dich, 'nutDichLive', () {
            HopDen.thaoTac('Live: phụ đề ${_dich ? 'tắt' : 'bật'}');
            setState(() => _dich = !_dich);
          }),
          _nut(_tt['nguon'] is String ? veNguon(_tt['nguon'] as String).ic : Icons.mic_none_rounded, Chu.nguonNghe, false, 'nutNguonLive', _moNguon),
          _nut(Icons.record_voice_over_outlined, Chu.longTieng, _long, 'nutLongLive', _doiLong),
          _nut(Icons.translate_rounded, _goc == 'auto' ? Chu.kTiengGoc : (kNgonNguGoc.where((n) => n.ma == _goc).firstOrNull?.ten ?? _goc), false, 'nutTiengGocLive', _chonTieng),
        ]),
      );

  Widget _nut(IconData ic, String chu, bool bat, String khoa, VoidCallback bam) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Material(
          color: bat ? MauK.timNen : MauK.the2,
          borderRadius: BorderRadius.circular(19),
          child: InkWell(
            key: Key(khoa),
            borderRadius: BorderRadius.circular(19),
            onTap: bam,
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              child: Row(children: [
                Icon(ic, size: 17, color: bat ? MauK.tim : MauK.chu),
                const SizedBox(width: 6),
                Text(chu, style: TextStyle(fontSize: 13.5, color: bat ? MauK.tim : MauK.chu, fontWeight: bat ? FontWeight.w600 : FontWeight.w400)),
              ]),
            ),
          ),
        ),
      );
}

/// Ba vạch cam nhún nhảy: đang nghe, câu sắp tới.
class _SongCho extends StatefulWidget {
  const _SongCho({super.key});
  @override
  State<_SongCho> createState() => _SongChoState();
}

class _SongChoState extends State<_SongCho> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat();
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _a,
        builder: (_, __) => Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < 3; i++)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              width: 3,
              height: 3 + 11 * (0.5 + 0.5 * (1 - ((_a.value + i * 0.15) % 1 * 2 - 1).abs())),
              decoration: BoxDecoration(color: MauK.cam, borderRadius: BorderRadius.circular(2)),
            ),
        ]),
      );
}

class _VeGach extends CustomPainter {
  const _VeGach();
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = MauK.cam;
    for (double x = 0; x < s.width; x += 7) {
      c.drawRect(Rect.fromLTWH(x, 0, 4, s.height), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
