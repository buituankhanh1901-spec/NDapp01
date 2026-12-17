// ĐỢT 1 (1.8.0) TRÊN MÀN PHÁT — mẫu đã duyệt: https://claude.ai/artifact/RQYo1AwCkEXRzQHBfG9F5x
// Bài kiểm tra: test/dot1_test.dart.
//
// LỖI DỰ KIẾN:
//  Đ5 chỉnh lệch phụ đề: + = phụ đề chậm lại. Câu đang nói tính theo (giờ video − độ lệch); chạm câu → tua tới (đầu câu + độ lệch)
//  Đ6 khớp nhanh: hiện câu SẮP nói; bấm đúng lúc nghe câu đó → độ lệch = giờ bấm − đầu câu (làm tròn 0,1 giây)
//  Đ7 chưa có phụ đề → khớp nhanh ẩn, vẫn chỉnh tay được
//  Đ8 âm lượng video 0–200%; kéo gần 100% thì hít về đúng 100%; phần quá 100% màu cam
//  Đ9 chụp khung hình: chớp trắng, thẻ "Đã lưu ảnh mm:ss" có Xem và Chia sẻ; chưa có hình (phát nền) → báo, không lưu ảnh đen
//  Đ10 chia sẻ: mặc định bật "Bắt đầu từ <giờ đang xem>"; tắt → link từ đầu
//  Đ11 4G: hỏi một lần khi video bắt đầu chạy, chỉ khi đang dùng mạng di động và độ nét đang chọn > 480p;
//      đã trả lời → không hỏi lại trong lần mở app này; "Không hỏi lại hôm nay" → nhớ tới hết ngày
//  Đ12 phụ đề trên video (xem ngang): giữ ~0,3 giây rồi kéo lên xuống để đổi chỗ (nhớ lâu); vuốt ngang → câu trước / câu sau
part of 'man_hinh_phat.dart';

extension _Dot1 on _ManHinhPhatState {
  int get _msPd => _ms - _pp.lechPd;

  String _soLech(int ms) {
    final s = (ms.abs() / 1000).toStringAsFixed(ms % 100 == 0 ? 1 : 2).replaceAll('.', ',');
    return '${ms > 0 ? '+' : ms < 0 ? '−' : ''}$s ${Chu.giay}';
  }

  String _tomTatLech() {
    if (_pp.lechPd != 0) return _soLech(_pp.lechPd);
    if (_pp.lechAm != 0) return _soLech(_pp.lechAm);
    return Chu.lechKhop;
  }

  // ---------- Đ5–Đ7: Chỉnh lệch ----------
  void _moChinhLech() {
    HopDen.thaoTac('Mở Chỉnh lệch');
    var daKhop = false;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: MauK.the,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, datLai) => ListenableBuilder(
          listenable: _pp,
          builder: (ctx, _) {
            final sau = cauDangNoi(_ds, _msPd) + 1; // câu sắp nói
            final coCau = sau >= 0 && sau < _ds.length;
            final vi = coCau ? _viCua(sau) : '';
            Widget buoc(String khoa, String ten, int gt, int b, String nhanTang, String nhanGiam, ValueChanged<int> dat) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 6), child: Text(ten, style: const TextStyle(fontSize: 15, color: MauK.chu))),
                    Row(children: [
                      _nutBuoc('${khoa}Giam', '−${_soGon(b)}', () => dat(gt - b)),
                      Expanded(
                        child: Column(children: [
                          Text(_soLech(gt), key: Key('${khoa}So'), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: gt != 0 ? MauK.tim : MauK.chu, fontFeatures: const [FontFeature.tabularFigures()])),
                          Text(gt > 0 ? nhanTang : gt < 0 ? nhanGiam : Chu.dangKhop, style: const TextStyle(fontSize: 12.5, color: MauK.mo)),
                        ]),
                      ),
                      _nutBuoc('${khoa}Tang', '+${_soGon(b)}', () => dat(gt + b)),
                    ]),
                  ],
                );
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    const Expanded(child: Text(Chu.chinhLech, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: MauK.chu))),
                    TextButton(
                      key: const Key('nutVeKhong'),
                      onPressed: () {
                        _pp.datLechPd(0);
                        _pp.datLechAm(0);
                        datLai(() => daKhop = false);
                        _apLechPd();
                      },
                      child: const Text(Chu.veKhong, style: TextStyle(color: MauK.tim, fontWeight: FontWeight.w600)),
                    ),
                  ]),
                  if (coCau || daKhop) // Đ7
                    Container(
                      key: const Key('oKhopNhanh'),
                      margin: const EdgeInsets.only(top: 4, bottom: 6),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: MauK.the2, borderRadius: BorderRadius.circular(16)),
                      child: Column(children: [
                        Text(daKhop ? Chu.daKhop : (vi.isNotEmpty ? vi : _ds[sau].chu),
                            key: const Key('cauKhop'), textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16, height: 1.45, color: MauRap.phuDe)),
                        if (!daKhop && vi.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(_ds[sau].chu, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: MauK.mo)),
                          ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          key: const Key('nutKhopNhanh'),
                          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46), backgroundColor: MauK.chu, foregroundColor: MauK.nen, shape: const StadiumBorder()),
                          icon: Icon(daKhop ? Icons.check : Icons.touch_app_outlined, size: 20),
                          label: Text(daKhop ? Chu.xong : Chu.bamKhiNghe, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                          onPressed: () {
                            if (daKhop) return Navigator.pop(ctx);
                            final lech = khopNhanh(_ms, _ds[sau].bd); // Đ6
                            HopDen.thaoTac('Khớp nhanh câu ${sau + 1}: lệch ${lech}ms');
                            _pp.datLechPd(lech);
                            _apLechPd();
                            datLai(() => daKhop = true);
                          },
                        ),
                      ]),
                    ),
                  buoc('lechPd', Chu.lechPhuDe, _pp.lechPd, 100, Chu.chamLai, Chu.somHon, (v) {
                    _pp.datLechPd(v);
                    _apLechPd();
                  }),
                  const SizedBox(height: 6),
                  buoc('lechAm', Chu.lechTieng, _pp.lechAm, 50, Chu.tiengChamLai, Chu.tiengSomHon, (v) => _pp.datLechAm(v)),
                ]),
              ),
            );
          },
        ),
      ),
    );
  }

  String _soGon(int ms) => (ms / 1000).toString().replaceAll('.', ',');

  Widget _nutBuoc(String khoa, String chu, VoidCallback bam) => SizedBox(
        width: 60,
        height: 46,
        child: FilledButton(
          key: Key(khoa),
          style: FilledButton.styleFrom(padding: EdgeInsets.zero, backgroundColor: MauK.the2, foregroundColor: MauK.chu, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          onPressed: bam,
          child: Text(chu, style: const TextStyle(fontSize: 15)),
        ),
      );

  void _apLechPd() => _datK(() => _i = cauDangNoi(_ds, _msPd));

  // ---------- Đ8: âm lượng video tới 200% ----------
  Widget _thanhAmLuong([StateSetter? lai]) {
    final p = _amLuong.round();
    final qua = p > 100;
    return Padding(
      key: const Key('oAmLuongVideo'),
      padding: const EdgeInsets.fromLTRB(4, 4, 0, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Expanded(child: Text(Chu.amLuongVideo, style: TextStyle(color: MauRap.chu, fontSize: 15))),
          Text('$p%', key: const Key('amLuongVideo_so'), style: TextStyle(color: qua ? MauK.cam : MauRap.chu, fontSize: 15, fontWeight: FontWeight.w600, fontFeatures: const [FontFeature.tabularFigures()])),
          const SizedBox(width: 12),
        ]),
        SliderTheme(
          data: SliderThemeData(
            activeTrackColor: qua ? MauK.cam : MauRap.chu,
            thumbColor: Colors.white,
            inactiveTrackColor: const Color(0xFF3A3B42),
            overlayColor: Colors.white24,
          ),
          child: Slider(
            key: const Key('amLuongVideo'),
            value: _amLuong.clamp(0, 200),
            min: 0,
            max: 200,
            divisions: 40,
            onChanged: (v) {
              final h = hitAmLuong(v);
              _datK(() => _amLuong = h);
              lai?.call(() {});
              _khung.datAmLuong(h.round());
            },
            onChangeEnd: (v) => _luuAmLuong(hitAmLuong(v)),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('0', style: TextStyle(fontSize: 12, color: MauK.mo)),
            Text('100%', style: TextStyle(fontSize: 12, color: MauK.mo)),
            Text('200%', style: TextStyle(fontSize: 12, color: MauK.mo)),
          ]),
        ),
      ]),
    );
  }

  // ---------- Đ9: chụp khung hình ----------
  Widget _nutChup() => IconButton(
        key: const Key('nutChup'),
        tooltip: Chu.chupKhung,
        color: Colors.white,
        icon: const Icon(Icons.photo_camera_outlined),
        onPressed: _chup,
      );

  Widget _lopChop() => Positioned.fill(
        child: IgnorePointer(
          child: TweenAnimationBuilder<double>(
            key: const Key('lopChop'),
            tween: Tween(begin: 0.85, end: 0),
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOut,
            builder: (_, v, __) => ColoredBox(color: Colors.white.withValues(alpha: v)),
          ),
        ),
      );

  /// CK6: chụp RepaintBoundary quanh khung video (Flutter vẽ cả lớp hình của trình phát), bỏ ảnh đen tuyền.
  Future<Map?> _chupDuPhong(int ms) async {
    try {
      final ro = _khoaHinh.currentContext?.findRenderObject();
      if (ro is! RenderRepaintBoundary || ro.size.isEmpty) return {'loi': 'chuaCoHinh'};
      final dai = ro.size.longestSide;
      final tiLe = (1920 / dai).clamp(1.0, MediaQuery.devicePixelRatioOf(context));
      final anh = await ro.toImage(pixelRatio: tiLe);
      final tho = await anh.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (tho == null || laAnhDen(tho.buffer.asUint8List())) {
        anh.dispose();
        HopDen.ghi('TT', 'Chụp dự phòng: ảnh đen tuyền → bỏ');
        return {'loi': 'chuaCoHinh'};
      }
      final png = await anh.toByteData(format: ui.ImageByteFormat.png);
      anh.dispose();
      if (png == null) return null;
      return await DongCo.kenh.invokeMethod<Map>('pgLuuAnh', {'anh': png.buffer.asUint8List(), 'id': _video.id, 'ms': ms});
    } catch (e) {
      HopDen.loi('Chụp khung hình (dự phòng): $e');
      return null;
    }
  }

  Future<void> _chup() async {
    final ms = _ms;
    HopDen.thaoTac('Chụp khung hình ở ${gioPhut(ms)}');
    Map? r;
    try {
      r = await DongCo.kenh.invokeMethod<Map>('pgChup');
    } catch (e) {
      HopDen.loi('Chụp khung hình: $e');
    }
    if (!mounted) return;
    // 1.9.5 CK6: PixelCopy lỗi (hộp đen 17/12: "PixelCopy 3" trên Xiaomi Android 15) → vẽ lại khung video bằng Flutter rồi lưu
    if ((r?['loi'] as String?)?.startsWith('pixelCopy') == true) {
      HopDen.ghi('TT', 'Chụp khung hình: ${r?['loi']} → thử đường dự phòng');
      r = await _chupDuPhong(ms) ?? r;
      if (!mounted) return;
    }
    final uri = r?['uri'] as String?;
    if (uri == null) {
      _baoNhanh(r?['loi'] == 'chuaCoHinh' ? Chu.chuaCoHinh : Chu.chupLoi);
      return;
    }
    _datK(() => _chop = true);
    Timer(const Duration(milliseconds: 380), () => _datK(() => _chop = false));
    final nho = r?['nho'];
    final m = ScaffoldMessenger.maybeOf(context);
    m?.hideCurrentSnackBar();
    m?.showSnackBar(SnackBar(
      key: const Key('theDaChup'),
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF2B2C32),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
      duration: const Duration(seconds: 4),
      content: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(width: 64, height: 36, child: nho is Uint8List && nho.isNotEmpty ? Image.memory(nho, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Colors.black)) : const ColoredBox(color: Colors.black)),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text('${Chu.daLuuAnh} ${gioPhut(ms)}', style: const TextStyle(color: MauK.chu, fontSize: 14.5, fontWeight: FontWeight.w500))),
        TextButton(
          key: const Key('nutXemAnh'),
          onPressed: () => DongCo.kenh.invokeMethod('anhXem', {'uri': uri}).catchError((_) => null),
          child: const Text(Chu.xem, style: TextStyle(color: MauK.tim, fontWeight: FontWeight.w600)),
        ),
        IconButton(
          key: const Key('nutChiaSeAnh'),
          tooltip: Chu.kChiaSe,
          color: MauK.tim,
          icon: const Icon(Icons.share_outlined, size: 20),
          onPressed: () => DongCo.kenh.invokeMethod('anhChiaSe', {'uri': uri}).catchError((_) => null),
        ),
      ]),
    ));
  }

  // ---------- Đ10: chia sẻ đúng giây ----------
  void _moChiaSe() {
    HopDen.thaoTac('Mở Chia sẻ');
    final giay = _ms ~/ 1000;
    var tuDay = giay > 0;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: MauK.the,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, datLai) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 4), child: Text(Chu.kChiaSe, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: MauK.chu))),
              SwitchListTile(
                key: const Key('ccTuGiay'),
                secondary: const Icon(Icons.schedule, color: MauK.phu),
                title: Text('${Chu.batDauTu} ${gioPhut(giay * 1000)}', style: const TextStyle(color: MauK.chu, fontSize: 15)),
                value: tuDay,
                onChanged: giay > 0 ? (b) => datLai(() => tuDay = b) : null,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('nutGuiLink'),
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46), backgroundColor: MauK.chu, foregroundColor: MauK.nen, shape: const StadiumBorder()),
                      icon: const Icon(Icons.send_outlined, size: 18),
                      label: const Text(Chu.guiLink, style: TextStyle(fontWeight: FontWeight.w600)),
                      onPressed: () {
                        Navigator.pop(ctx);
                        NguonThem.chiaSe(_video, giay: tuDay ? giay : 0);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('nutChepLink'),
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46), backgroundColor: MauK.the2, foregroundColor: MauK.chu, shape: const StadiumBorder()),
                      icon: const Icon(Icons.link, size: 18),
                      label: const Text(Chu.chepLink),
                      onPressed: () async {
                        Navigator.pop(ctx);
                        HopDen.thaoTac('Chép link ${_video.id}${tuDay ? ' từ ${giay}s' : ''}');
                        await Clipboard.setData(ClipboardData(text: NguonThem.link(_video, giay: tuDay ? giay : 0)));
                        _baoNhanh(Chu.daChepLink);
                      },
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  // ---------- Đ11: cảnh báo 4G ----------
  Future<void> _hoi4g() async {
    final k = _khung;
    if (_ManHinhPhatState._daHoi4g || k is! CoDoNet) return;
    final chon = CoDoNet.chon.value;
    if (chon != 0 && chon <= 480) return;
    try {
      final p = await SharedPreferences.getInstance();
      if (p.getString('khongHoi4g') == homNay()) return;
      final diDong = await DongCo.kenh.invokeMethod<bool>('mangDiDong') ?? false;
      if (!diDong || !mounted) return;
      _ManHinhPhatState._daHoi4g = true;
      HopDen.thaoTac('Đang dùng mạng di động → hỏi độ nét');
      var khongHoi = false;
      final cao = chon == 0 ? 1080 : chon;
      final kq = await showDialog<int>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, datLai) => Dialog(
            backgroundColor: MauK.the,
            insetPadding: const EdgeInsets.symmetric(horizontal: 24),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 10),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: const BoxDecoration(color: MauK.camNen, shape: BoxShape.circle),
                    child: const Icon(Icons.signal_cellular_alt, color: MauK.cam),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(Chu.dang4g, textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: MauK.chu)),
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('nutXem480'),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46), backgroundColor: MauK.chu, foregroundColor: MauK.nen, shape: const StadiumBorder()),
                  onPressed: () => Navigator.pop(ctx, 480),
                  child: const Text(Chu.xem480, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  key: const Key('nutVanXem'),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46), backgroundColor: MauK.the2, foregroundColor: MauK.chu, shape: const StadiumBorder()),
                  onPressed: () => Navigator.pop(ctx, 0),
                  child: Text('${Chu.vanXem} ${cao}p', style: const TextStyle(fontSize: 15)),
                ),
                const SizedBox(height: 6),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Flexible(child: Text(Chu.khongHoiHomNay, style: TextStyle(fontSize: 14, color: MauK.phu))),
                  const SizedBox(width: 8),
                  Switch(key: const Key('ccKhongHoi4g'), value: khongHoi, onChanged: (b) => datLai(() => khongHoi = b)),
                ]),
              ]),
            ),
          ),
        ),
      );
      if (khongHoi) await p.setString('khongHoi4g', homNay());
      HopDen.thaoTac(kq == 480 ? '4G: chọn 480p' : '4G: vẫn xem ${cao}p');
      if (kq == 480 && mounted) await _doiDoNet(480);
    } catch (e) {
      HopDen.loi('Hỏi 4G: $e');
    }
  }

  // ---------- Đ12: cử chỉ trên phụ đề (xem ngang) ----------
  /// Đ12 (+1.9.1 màn dọc): [doc] = phụ đề trên hình ở màn dọc (vị trí nhớ riêng, không lên quá 60% khung video).
  Widget _cuChiPhuDe(Widget pd, {bool doc = false, double caoKhung = 0}) => GestureDetector(
        key: Key(doc ? 'cuChiPhuDeDoc' : 'cuChiPhuDe'),
        behavior: HitTestBehavior.translucent,
        onLongPressStart: (_) {
          HopDen.thaoTac('Giữ phụ đề để kéo');
          _datK(() => _keoPd = true);
        },
        onLongPressMoveUpdate: (d) => _datK(() {
          if (doc) {
            _pdNangDoc = (_pdNangDocLuc - d.offsetFromOrigin.dy).clamp(-8.0, caoKhung * 0.6);
          } else {
            _pdNang = gioiHanNang(_pdNangLuc - d.offsetFromOrigin.dy, MediaQuery.sizeOf(context).height);
          }
        }),
        onLongPressEnd: (_) {
          _datK(() => _keoPd = false);
          if (doc) {
            _pdNangDocLuc = _pdNangDoc;
          } else {
            _pdNangLuc = _pdNang;
          }
          final v = doc ? _pdNangDoc : _pdNang;
          SharedPreferences.getInstance().then((p) => p.setDouble(doc ? 'pdNangDoc' : 'pdNangNgang', v)).catchError((_) => true);
          HopDen.thaoTac('Đặt phụ đề cao thêm ${v.round()}px${doc ? ' (dọc)' : ''}');
        },
        onHorizontalDragEnd: _vuotNhayCau,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          decoration: BoxDecoration(
            border: Border.all(color: _keoPd ? MauK.tim : Colors.transparent, width: 2),
            borderRadius: BorderRadius.circular(8),
          ),
          padding: const EdgeInsets.all(4),
          child: pd,
        ),
      );

  /// Vuốt ngang → câu trước / câu sau (dùng chung cho phụ đề trên hình, Rạp phim, Câu to).
  void _vuotNhayCau(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    if (v.abs() < 200 || _ds.isEmpty) return;
    final huong = v < 0 ? 1 : -1; // vuốt sang trái = câu sau
    final i = (cauDangNoi(_ds, _msPd) + huong).clamp(0, _ds.length - 1);
    HopDen.thaoTac('Vuốt phụ đề → ${huong > 0 ? 'câu sau' : 'câu trước'}');
    _tua(i, huong > 0 ? 'vuốt câu sau' : 'vuốt câu trước');
    _nhayHen?.cancel();
    _datK(() => _nhay = huong);
    _nhayHen = Timer(const Duration(milliseconds: 700), () => _datK(() => _nhay = 0));
  }

  /// 1.9.1: bọc Rạp phim / Câu to ở màn dọc để vuốt ngang nhảy câu.
  Widget _vuotNhay(Widget con) => GestureDetector(key: const Key('vuotNhayCau'), behavior: HitTestBehavior.translucent, onHorizontalDragEnd: _vuotNhayCau, child: con);

  Widget _nhanNhay() => Container(
        key: const Key('nhanNhay'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(16)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (_nhay < 0) const Icon(Icons.chevron_left, color: Colors.white, size: 18),
          Text(gioPhut(_i >= 0 && _i < _ds.length ? _ds[_i].bd : _ms), style: const TextStyle(color: Colors.white, fontSize: 13, fontFeatures: [FontFeature.tabularFigures()])),
          if (_nhay > 0) const Icon(Icons.chevron_right, color: Colors.white, size: 18),
        ]),
      );
}

/// Đ6: độ lệch khi bấm "Bấm khi nghe câu này" lúc video ở [msBam], câu bắt đầu ở [bdCau]. Làm tròn 0,1 giây.
int khopNhanh(int msBam, int bdCau) => (((msBam - bdCau) / 100).round() * 100).clamp(-30000, 30000);

/// Đ8: kéo gần 100% (±5) thì về đúng 100%.
double hitAmLuong(double v) => (v - 100).abs() <= 5 ? 100 : v.clamp(0, 200).toDouble();

/// Đ12: phụ đề không lên quá nửa màn, không xuống thấp hơn chỗ mặc định quá 16 px.
double gioiHanNang(double v, double caoMan) => v.clamp(-16.0, caoMan * 0.5);

/// Đ11: "2026-12-16"
String homNay([DateTime? d]) {
  final n = d ?? DateTime.now();
  return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
}


/// CK6: ảnh gần như đen tuyền (lấy mẫu ~2000 điểm) → coi như chưa có hình.
bool laAnhDen(Uint8List rgba) {
  if (rgba.length < 4) return true;
  final buoc = ((rgba.length ~/ 4) ~/ 2000).clamp(1, 1 << 30) * 4;
  var sang = 0, dem = 0;
  for (var i = 0; i + 2 < rgba.length; i += buoc) {
    if (rgba[i] > 16 || rgba[i + 1] > 16 || rgba[i + 2] > 16) sang++;
    dem++;
  }
  return sang * 100 < dem; // dưới 1% điểm có màu
}
