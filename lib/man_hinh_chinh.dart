import 'dart:io' show Platform;
// MÀN HÌNH CHÍNH: chọn nguồn, ngôn ngữ, tải mô hình, bắt đầu/dừng.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'bo_tron.dart';
import 'cai_dat_ai.dart';
import 'cai_dat_giong.dart';
import 'cai_dat_phien_dich.dart';
import 'cau_hinh.dart';
import 'chu.dart';
import 'dong_co.dart';
import 'hop_den.dart';
import 'hop_den_sheet.dart';
import 'man_hinh_ai.dart';
import 'man_hinh_giong.dart';
import 'man_hinh_phien_dich.dart';
import 'man_hinh_video.dart';
import 'dich_bai.dart';
import 'man_hinh_youtube.dart';
import 'youtube.dart';
import 'ung_ho.dart';
import 'logo.dart';

class ManHinhChinh extends StatefulWidget {
  const ManHinhChinh({super.key});
  static const tenTrangVideo = '/video';

  /// 1.9.5: mở app vào thẳng trang Video. Bài kiểm tra (FLUTTER_TEST) giữ trang Dịch như cũ, trừ khi bật lại.
  static bool moVideoKhiMo = !Platform.environment.containsKey('FLUTTER_TEST');
  @override
  State<ManHinhChinh> createState() => _ManHinhChinhState();
}

class _ManHinhChinhState extends State<ManHinhChinh> with WidgetsBindingObserver {
  String _nguon = 'app';
  String _goc = 'en';
  String _dich = 'vi';
  String _cachDich = 'online';
  bool _docTo = false;
  double _tocDo = KichThuoc.tocDoDocMacDinh;
  String _cheDoTieng = 'long';
  double _phanTramGoc = 50;
  double _amLuongDoc = 1.0;
  CaiDatAi _ai = CaiDatAi();
  CaiDatGiong _giong = CaiDatGiong();
  CaiDatPhienDich _pd = CaiDatPhienDich();
  double _coChu = KichThuoc.coChuMacDinh;
  bool _dangChay = false;
  DateTime? _batDauLuc;          // 1.6.11 U2: đo độ dài phiên dịch
  Duration? _nhacUngHo;          // khác null → đang hiện lời nhắn ủng hộ
  bool _dangBam = false;
  String _thongBao = '';
  bool _thongBaoLoi = false;
  TrangThaiMoHinh _moHinh = const TrangThaiMoHinh();
  Timer? _hen;

  NgonNgu get _ngonNgu => kNgonNguGoc.firstWhere((n) => n.ma == _goc, orElse: () => kNgonNguGoc.first);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    DongCo.kenh.setMethodCallHandler((c) async {
      if (c.method == 'coLinkMoi') await _xemLinkChiaSe();
      if (c.method == 'thuNho') DongCo.dangThuNho.value = c.arguments == true;
    });
    _napCaiDat().then((_) {
      // 1.9.5: màn đầu tiên là trang Video; trang Dịch nằm dưới, bấm nút chữ dịch để sang
      if (mounted && ManHinhChinh.moVideoKhiMo && !_dangMoVideo) {
        HopDen.ghi('TT', 'Mở app → vào thẳng trang Video');
        _moVideo(ngay: true);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _tuDon());
  }

  bool _dangMoVideo = false;

  /// 1.6.0: được chia sẻ link từ YouTube → 1.6.5: mở thẳng trình phát trong app và tự dịch (C).
  /// Link lạ (không phải YouTube) → màn video cũ để báo lỗi bằng lời.
  Future<void> _xemLinkChiaSe() async {
    final link = await DongCo.linkChiaSe();
    if (link == null || !mounted) return;
    final id = maVideo(link);
    HopDen.ghi('TT', 'Mở từ chia sẻ: ${id ?? 'không phải link YouTube'}');
    var conTrangVideo = false; // 1.9.5: giữ trang Video ở dưới, không chồng thêm trang thứ hai
    Navigator.of(context).popUntil((r) {
      if (r.settings.name == ManHinhChinh.tenTrangVideo) conTrangVideo = true;
      return r.isFirst || conTrangVideo;
    });
    // không chờ màn đóng: kênh từ lõi và lúc mở app không bị treo theo
    if (id == null) {
      unawaited(Navigator.of(context).push(MaterialPageRoute(builder: (_) => ManHinhVideo(goc: _goc, dich: _dich, link: link))));
      return;
    }
    if (!conTrangVideo) {
      unawaited(Navigator.of(context).push(MaterialPageRoute(settings: const RouteSettings(name: ManHinhChinh.tenTrangVideo), builder: (_) => ManHinhYoutube(goc: _goc, dich: _dich))));
    }
    unawaited(moVideoYt(context, VideoYt(id: id), goc: _goc, dich: _dich, tuDich: true));
  }

  /// Bấm nút YouTube (chặn bấm 2 lần liền).
  Future<void> _moVideo({bool ngay = false}) async {
    if (_dangMoVideo) return;
    _dangMoVideo = true;
    try {
      // 1.9.3: trượt ngang qua lại giữa trang Dịch và trang Video (mẫu đã duyệt)
      // 1.9.5: mở app thì vào thẳng trang Video (ngay = không trượt, nằm dưới màn chờ)
      await Navigator.of(context).push(PageRouteBuilder<void>(
        settings: const RouteSettings(name: ManHinhChinh.tenTrangVideo),
        transitionDuration: ngay ? Duration.zero : const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 320),
        pageBuilder: (_, __, ___) => ManHinhYoutube(goc: _goc, dich: _dich),
        transitionsBuilder: (_, a, __, con) => SlideTransition(
            position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack, reverseCurve: Curves.easeInCubic)),
            child: con),
      ));
    } finally {
      _dangMoVideo = false;
    }
  }

  /// 1.6.5: tự dọn bản dịch tuần trước, lần mở app đầu tiên từ 0 giờ thứ Hai.
  Future<void> _tuDon() async {
    final db = DichBai.ban;
    final dang = {if (db.tienDo.dang) db.tienDo.id};
    final so = await TuDon.chay(dang);
    if (so > 0 && mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text('${Chu.daXoaTuan} ($so video)')));
    }
  }

  /// Nút mở màn video trên thanh tiêu đề (không đổi bố cục màn chính đã duyệt).
  Widget _nutVideo() => IconButton(
        key: const Key('theVideo'),
        tooltip: Chu.theVideo,
        icon: const Icon(Icons.smart_display_outlined),
        onPressed: () {
          HopDen.thaoTac('Mở màn video');
          _moVideo();
        },
      );


  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hen?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      _lamMoi();
      _xemLinkChiaSe();
    }
  }

  Future<void> _napCaiDat() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _nguon = kNguon.containsKey(p.getString('nguon')) ? p.getString('nguon')! : _nguon;
        _goc = kNgonNguGoc.any((n) => n.ma == p.getString('goc')) ? p.getString('goc')! : _goc;
        _dich = kNgonNguDich.containsKey(p.getString('dich')) ? p.getString('dich')! : _dich;
        _cachDich = kCachDich.containsKey(p.getString('cachDich')) ? p.getString('cachDich')! : _cachDich;
        _docTo = p.getBool('docTo') ?? _docTo;
        _tocDo = (p.getDouble('tocDo') ?? _tocDo).clamp(KichThuoc.tocDoDocNho, KichThuoc.tocDoDocLon);
        _cheDoTieng = kCheDoTieng.containsKey(p.getString('cheDoTieng')) ? p.getString('cheDoTieng')! : _cheDoTieng;
        // Bản 1.3.0: "Tạm dừng video" từng là mặc định và gây ngắt quãng → chuyển một lần sang lồng tiếng
        if (p.getBool('daDoiCheDo130') != true) {
          if (_cheDoTieng == 'dung') {
            _cheDoTieng = 'long';
            HopDen.ghi('TT', 'Đổi chế độ tiếng gốc: tạm dừng → lồng tiếng (bản 1.3.0)');
          }
          p.setBool('daDoiCheDo130', true);
          p.setString('cheDoTieng', _cheDoTieng);
        }
        _phanTramGoc = (p.getDouble('phanTramGoc') ?? _phanTramGoc).clamp(15, 100);
        _amLuongDoc = (p.getDouble('amLuongDoc') ?? _amLuongDoc).clamp(0.3, 1.0);
        _coChu = (p.getDouble('coChu') ?? _coChu).clamp(KichThuoc.coChuNho, KichThuoc.coChuLon);
      });
    } catch (e) {
      HopDen.loi('Nạp cài đặt: $e');
    }
    try {
      final a = await CaiDatAi.doc();
      final g = await CaiDatGiong.doc();
      final pd = await CaiDatPhienDich.doc();
      if (mounted) {
        setState(() {
          _ai = a;
          _giong = g;
          _pd = pd;
        });
      }
    } catch (e) {
      HopDen.loi('Nạp cài đặt AI: $e');
    }
    await _lamMoi();
    await _xemLinkChiaSe();
  }

  Future<void> _luu() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('nguon', _nguon);
      await p.setString('goc', _goc);
      await p.setString('dich', _dich);
      await p.setString('cachDich', _cachDich);
      await p.setBool('docTo', _docTo);
      await p.setDouble('tocDo', _tocDo);
      await p.setString('cheDoTieng', _cheDoTieng);
      await p.setDouble('phanTramGoc', _phanTramGoc);
      await p.setDouble('amLuongDoc', _amLuongDoc);
      await p.setDouble('coChu', _coChu);
    } catch (e) {
      HopDen.loi('Lưu cài đặt: $e');
    }
  }

  /// Lõi đã tự đổi mô hình AI (mô hình cũ bị ngừng) → lưu vào cài đặt.
  Future<void> _nhanMoHinhDaSua() async {
    final s = await DongCo.moHinhDaSua();
    if (s == null || s.model.isEmpty || s.url != _ai.url) return;
    _ai.model = s.model;
    await _ai.luu();
    HopDen.ghi('TT', 'Lưu mô hình AI lõi đã tự đổi: ${s.model}');
    if (mounted) setState(() {});
  }

  Future<void> _lamMoi() async {
    await _nhanMoHinhDaSua();
    final m = await DongCo.trangThaiMoHinh(_ngonNgu.vosk, _goc, _dich);
    final c = await DongCo.dangChay();
    if (!mounted) return;
    setState(() {
      _moHinh = m;
      _dangChay = c;
    });
    _hen?.cancel();
    if (m.dangTai) _hen = Timer(const Duration(milliseconds: 700), _lamMoi);
  }

  void _bao(String s, {bool loi = false}) => setState(() {
        _thongBao = s;
        _thongBaoLoi = loi;
      });

  Future<void> _bamBatDau() async {
    if (_dangBam) return;
    if (_cachDich == 'ai' && !_ai.coDu) {
      _bao(Chu.canKhoaAi, loi: true);
      return;
    }
    _pd = await CaiDatPhienDich.doc();          // khoá Groq có thể vừa nhập ở Cổng nối AI
    if (_pd.thieuKhoa) {
      _bao(Chu.canKhoaGroq, loi: true);
      return;
    }
    setState(() => _dangBam = true);
    final r = await DongCo.batDau(nguon: _nguon, goc: _goc, vosk: _ngonNgu.vosk, dich: _dich, coChu: _coChu, cachDich: _cachDich,
        docTo: _docTo, tocDo: _tocDo, cheDoTieng: _cheDoTieng, phanTramGoc: _phanTramGoc.round(),
        amLuongDoc: _amLuongDoc, ai: _cachDich == 'ai' ? _ai : null, giong: _giong, pd: _pd);
    if (!mounted) return;
    setState(() => _dangBam = false);
    switch (r) {
      case KetQua.ok:
        _batDauLuc = DateTime.now();
        setState(() => _nhacUngHo = null);
        _bao(Chu.dangChay);
      case KetQua.canQuyenNoi:
        _bao(Chu.canQuyenNoi, loi: true);
      case KetQua.canMic:
        _bao(Chu.canMic, loi: true);
      case KetQua.tuChoiChup:
        _bao(Chu.tuChoiChup, loi: true);
      case KetQua.canTai:
        _bao(Chu.canTai, loi: true);
      case KetQua.canAndroid10:
        _bao(Chu.canAndroid10, loi: true);
      case KetQua.loi:
        _bao(kHopDen ? '${Chu.loi}. Mở Hộp đen để xem chi tiết.' : '${Chu.loi}.', loi: true);
    }
    await _lamMoi();
  }

  Future<void> _bamDung() async {
    await DongCo.dung();
    _bao('');
    final bd = _batDauLuc;
    _batDauLuc = null;
    if (bd != null) {
      final phien = DateTime.now().difference(bd);
      if (await UngHo.sauPhien(phien) && mounted) setState(() => _nhacUngHo = phien);
    }
    await _lamMoi();
  }

  Widget _chon<T>(String nhan, T giaTri, Map<T, String> ds, ValueChanged<T> doi) {
    return DropdownButtonFormField<T>(
      initialValue: giaTri,
      isExpanded: true,
      decoration: InputDecoration(labelText: nhan, border: const OutlineInputBorder()),
      items: ds.entries
          .map((e) => DropdownMenuItem<T>(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)))
          .toList(),
      onChanged: _dangChay
          ? null
          : (v) {
              if (v == null) return;
              HopDen.thaoTac('Chọn $nhan = $v');
              doi(v);
              _luu();
              _lamMoi();
            },
    );
  }

  void _doiDoc() {
    _luu();
    DongCo.datDoc(_docTo, _tocDo);
  }

  Widget _theDocTo() {
    return Card(
      key: const Key('theDocTo'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              key: const Key('congTacDoc'),
              secondary: const Icon(Icons.record_voice_over_outlined),
              title: const Text(Chu.docTo),
              subtitle: const Text(Chu.docToMoTa),
              value: _docTo,
              onChanged: (v) {
                HopDen.thaoTac('Đọc to = $v');
                setState(() => _docTo = v);
                _doiDoc();
              },
            ),
            if (_docTo) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: KichThuoc.le),
                child: Text('${Chu.tocDoDoc}: ${_tocDo.toStringAsFixed(1)}×'),
              ),
              Slider(
                value: _tocDo,
                min: KichThuoc.tocDoDocNho,
                max: KichThuoc.tocDoDocLon,
                divisions: 13,
                onChanged: (v) => setState(() => _tocDo = v),
                onChangeEnd: (_) => _doiDoc(),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: KichThuoc.le, vertical: 4),
                child: _chon<String>(Chu.cheDoTieng, _cheDoTieng, kCheDoTieng, (v) => setState(() => _cheDoTieng = v)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(KichThuoc.le, 4, KichThuoc.le, 0),
                child: Text(_cheDoTieng == 'long' ? Chu.longTiengGhiChu : (_cheDoTieng == 'dung' ? Chu.dungGhiChu : ''),
                    style: Theme.of(context).textTheme.bodySmall),
              ),
              ListTile(
                key: const Key('theGiong'),
                leading: const Icon(Icons.library_music_outlined),
                title: const Text(Chu.thuVienGiong),
                subtitle: Text(_giong.moTa()),
                trailing: const Icon(Icons.chevron_right),
                enabled: !_dangChay,
                onTap: () async {
                  HopDen.thaoTac('Mở thư viện giọng');
                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ManHinhGiong(caiDat: _giong, ngonNgu: _dich, tocDo: _tocDo)));
                  final g = await CaiDatGiong.doc();
                  if (mounted) setState(() => _giong = g);
                },
              ),
              if (_nguon == 'mic')
                const Padding(
                  padding: EdgeInsets.fromLTRB(KichThuoc.le, 0, KichThuoc.le, 8),
                  child: Text(Chu.docMic),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _thePhienDich() {
    final n = _pd.ngheDung;
    return Card(
      key: const Key('thePhienDich'),
      child: ListTile(
        leading: const Icon(Icons.record_voice_over_outlined),
        title: const Text(Chu.phienDich),
        subtitle: Text(
            '${n == 'whisper' ? 'Nghe: Whisper' : 'Nghe: Vosk'}${_pd.theLoai.isNotEmpty ? ' · ${_pd.theLoai}' : ''}${_pd.soTu > 0 ? ' · ${_pd.soTu} từ riêng' : ''}${_pd.thieuKhoa ? ' · ${Chu.chuaCoKhoa}' : ''}',
            style: TextStyle(color: _pd.thieuKhoa ? Mau.chuLoi(context) : null)),
        trailing: const Icon(Icons.chevron_right),
        onTap: _dangChay
            ? null
            : () async {
                HopDen.thaoTac('Mở Phiên dịch viên');
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ManHinhPhienDich(caiDat: _pd, goc: _goc, dich: _dich)));
                final pd = await CaiDatPhienDich.doc();
                final a = await CaiDatAi.doc();
                if (mounted) {
                  setState(() {
                    _pd = pd;
                    _ai = a;
                  });
                }
              },
      ),
    );
  }

  Widget _theAi() {
    return Card(
      key: const Key('theAi'),
      child: ListTile(
        leading: const Icon(Icons.smart_toy_outlined),
        title: Text('${Chu.congAi}: ${_ai.ncc.ten}'),
        subtitle: Text('${Chu.moHinhAi}: ${_ai.modelDung}${_ai.coDu ? '' : ' · ${Chu.chuaCoKhoa}'}',
            style: TextStyle(color: _ai.coDu ? null : Mau.chuLoi(context))),
        trailing: const Icon(Icons.chevron_right),
        enabled: !_dangChay,
        onTap: () async {
          HopDen.thaoTac('Mở cổng AI');
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ManHinhAi(caiDat: _ai, goc: _goc, dich: _dich)));
          final a = await CaiDatAi.doc();
          final pd = await CaiDatPhienDich.doc();
          if (mounted) {
            setState(() {
              _ai = a;
              _pd = pd;
            });
          }
        },
      ),
    );
  }

  Widget _theMoHinh() {
    final m = _moHinh;
    final Widget phai;
    if (m.daCo) {
      phai = const Chip(avatar: Icon(Icons.check_circle, color: Mau.ok), label: Text(Chu.daCo));
    } else if (m.dangTai) {
      phai = Text('${m.phanTram}%');
    } else {
      phai = FilledButton.tonal(
        onPressed: () async {
          await DongCo.taiMoHinh(_ngonNgu.vosk, _goc, _dich);
          await _lamMoi();
        },
        child: const Text(Chu.taiVe),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(KichThuoc.le),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(
                child: Text('${Chu.moHinh}\n${_ngonNgu.ten} ≈ ${_ngonNgu.mb} MB',
                    style: Theme.of(context).textTheme.bodyMedium),
              ),
              const SizedBox(width: 8),
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: phai)),
            ]),
            if (m.dangTai) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(value: m.phanTram / 100),
            ],
            if (m.loi.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(m.loi, style: TextStyle(color: Mau.chuLoi(context))),
            ],
          ],
        ),
      ),
    );
  }

  Widget _thanhDuoi() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(KichThuoc.le, 8, KichThuoc.le, KichThuoc.le),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_nhacUngHo != null && !_dangChay) ...[
              NhacUngHo(phien: _nhacUngHo!, dong: () => setState(() => _nhacUngHo = null)),
              const SizedBox(height: 8),
            ],
            if (_thongBao.isNotEmpty) ...[
              Text(_thongBao, maxLines: 4, overflow: TextOverflow.ellipsis, style: TextStyle(color: _thongBaoLoi ? Mau.chuLoi(context) : Mau.chuOk(context))),
              const SizedBox(height: 8),
            ],
            if (_dangChay)
              FilledButton.icon(
                key: const Key('nutDung'),
                style: FilledButton.styleFrom(backgroundColor: Mau.nenNutDung, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(52)),
                onPressed: _bamDung,
                icon: const Icon(Icons.stop),
                label: const Text(Chu.dung),
              )
            else
              FilledButton.icon(
                key: const Key('nutBatDau'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: _dangBam ? null : _bamBatDau,
                icon: const Icon(Icons.play_arrow),
                label: const Text(Chu.batDau),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(mainAxisSize: MainAxisSize.min, children: [LogoVet(co: 30), SizedBox(width: 10), Flexible(child: Text(Chu.tenApp, overflow: TextOverflow.ellipsis))]),
        actions: [
          _nutVideo(),
          if (kHopDen)
            IconButton(tooltip: Chu.hopDen, icon: const Icon(Icons.bug_report_outlined), onPressed: () => moHopDen(context)),
        ],
      ),
      bottomNavigationBar: _thanhDuoi(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(KichThuoc.le),
          children: [
            _chon<String>(Chu.nguon, _nguon, kNguon, (v) => setState(() => _nguon = v)),
            const SizedBox(height: KichThuoc.khe),
            _chon<String>(Chu.goc, _goc, {for (final n in kNgonNguGoc) n.ma: n.ten}, (v) => setState(() => _goc = v)),
            const SizedBox(height: KichThuoc.khe),
            _chon<String>(Chu.dich, _dich, kNgonNguDich, (v) => setState(() => _dich = v)),
            const SizedBox(height: KichThuoc.khe),
            _chon<String>(Chu.cachDich, _cachDich, kCachDich, (v) => setState(() => _cachDich = v)),
            const SizedBox(height: KichThuoc.khe),
            const TheUngHo(),
            const SizedBox(height: KichThuoc.khe),
            if (_cachDich == 'ai') ...[_theAi(), const SizedBox(height: KichThuoc.khe)],
            _thePhienDich(),
            const SizedBox(height: KichThuoc.khe),
            _theMoHinh(),
            const SizedBox(height: KichThuoc.khe),
            _theDocTo(),
            const SizedBox(height: KichThuoc.khe),
            BoTron(dangChay: _dangChay),
            const SizedBox(height: KichThuoc.khe),
            Text('${Chu.coChu}: ${_coChu.round()}'),
            Slider(
              value: _coChu,
              min: KichThuoc.coChuNho,
              max: KichThuoc.coChuLon,
              divisions: 22,
              onChanged: (v) => setState(() => _coChu = v),
              onChangeEnd: (v) {
                HopDen.thaoTac('Cỡ chữ $v');
                _luu();
                DongCo.datCoChu(v);
              },
            ),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(KichThuoc.bo)),
              child: Column(children: [
                Text('Hello, how are you today?',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: _coChu * 0.8)),
                Text('Xin chào, hôm nay bạn thế nào?',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Mau.dich, fontSize: _coChu, fontWeight: FontWeight.w600)),
              ]),
            ),
            const SizedBox(height: KichThuoc.khe * 1.5),
            Text(Chu.huongDan, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
