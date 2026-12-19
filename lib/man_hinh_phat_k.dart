// TRANG XEM KIỂU K (1.7.3) — phần vẽ dọc của ManHinhPhat. Mẫu đã duyệt: https://claude.ai/artifact/Rz2c2XA49SkFwxvCaKEXNc
// Lỗi dự kiến B1–B11 (KE-HOACH-1.7.3.md). Bài kiểm tra: test/trang_xem_k_test.dart.
part of 'man_hinh_phat.dart';

extension _TrangXemK on _ManHinhPhatState {
  // ---------- nạp thêm ----------
  Future<void> _napK() async {
    final t = await NguonK.them(_pd.id);
    if (!mounted || t == null) return;
    _datK(() => _themK = t);
    if (t.moTa.isNotEmpty) {
      final vi = await NguonK.dich(t.moTa.length > 3000 ? t.moTa.substring(0, 3000) : t.moTa);
      if (mounted) _datK(() => _moTaVi = vi); // B5: lỗi dịch → '' → hiện bản gốc
    }
    final tt = await AiK.daLuu('tomTat', _pd.id);
    final ch = await AiK.daLuu('chuong', _pd.id);
    if (!mounted) return;
    _datK(() {
      _tomTat = tt;
      if (ch != null) _chuongAi = AiK.docChuong(ch, _tongMs);
    });
  }

  // ---------- B1: vuốt xuống thu nhỏ ----------
  void _keoTiep(double dy) => _datK(() => _keoXuong = (_keoXuong + dy).clamp(0.0, 600.0));
  void _keoXong() {
    if (_keoXuong > 110) {
      HopDen.thaoTac('Vuốt xuống → thu nhỏ');
      Navigator.of(context).maybePop();
    }
    _datK(() => _keoXuong = 0);
  }

  // ---------- B4: hàng nút ----------
  Future<void> _bamLongTiengK() async {
    final bat = !_pp.longTieng;
    if (bat) {
      final b = _db.cua(_pd.id);
      if (!_db.dangDich(_pd.id) && (b == null || b.xong == 0)) await _bamDich(); // chưa dịch → dịch trước
    }
    await _pp.datLongTieng(bat);
    if (mounted) _datK(() {});
  }

  Future<void> _moTaiK() async {
    HopDen.thaoTac('Mở bảng Tải');
    final v = _video;
    final chon = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: MauK.the,
      showDragHandle: true,
      builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 4), child: Text(Chu.kTaiVe, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
        Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text(v.ten, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: MauK.phu, fontSize: 13))),
        ListTile(
            key: const Key('taiVideo'),
            minTileHeight: 56,
            leading: const Icon(Icons.movie_outlined),
            title: const Text(Chu.kTaiVideo),
            trailing: const Text('720p', style: TextStyle(color: MauK.phu)),
            onTap: () => Navigator.pop(c, 'video')),
        ListTile(
            key: const Key('taiAmThanh'),
            minTileHeight: 56,
            leading: const Icon(Icons.music_note_outlined),
            title: const Text(Chu.kTaiAmThanh),
            trailing: const Text('m4a', style: TextStyle(color: MauK.phu)),
            onTap: () => Navigator.pop(c, 'amthanh')),
        // 1.9.11: tải phụ đề .srt — bản đã dịch (lời Việt đã dịch xong) và bản gốc (nguyên phụ đề video)
        if (_vi.any((x) => x.isNotEmpty))
          ListTile(
              key: const Key('taiSrtDich'),
              minTileHeight: 56,
              leading: const Icon(Icons.translate),
              title: const Text(Chu.kSrtDaDich),
              trailing: const Text('.srt', style: TextStyle(color: MauK.phu)),
              onTap: () => Navigator.pop(c, 'srtDich')),
        ListTile(
            key: const Key('taiSrtGoc'),
            minTileHeight: 56,
            leading: const Icon(Icons.subtitles_outlined),
            title: const Text(Chu.kSrtGoc),
            trailing: const Text('.srt', style: TextStyle(color: MauK.phu)),
            onTap: () => Navigator.pop(c, 'srtGoc')),
        const SizedBox(height: 12), // 1.9.11: bỏ chữ nhỏ giải thích (nút, thanh kéo, biểu tượng đã đủ hiểu)
      ])),
    );
    if (chon == null || !mounted) return;
    if (chon == 'srtDich' || chon == 'srtGoc') return _luuSrtK(dich: chon == 'srtDich');
    // mục 15: Android 13+ cần xin quyền thông báo để hiện tiến độ tải trên thanh thông báo (chỉ hỏi 1 lần, từ chối vẫn tải)
    DongCo.kenh.invokeMethod<void>('xinThongBao').catchError((Object e) => HopDen.loi('Xin quyền thông báo: $e'));
    final r = await TaiVeK.ban.batDau(v, chon);
    if (!mounted) return;
    _baoNhanh(switch (r) {
      'ok' => chon == 'video' ? Chu.kDangTaiVideo : Chu.kDangTaiAmThanh,
      'daCo' => Chu.kDaTaiRoi,
      'dangTai' => Chu.kDangTaiRoi,
      _ => '${Chu.kTaiLoi}: $r',
    });
  }

  Future<void> _luuSrtK({required bool dich}) async {
    HopDen.thaoTac('Tải phụ đề .srt ${dich ? 'đã dịch' : 'gốc'} (${_ds.length} câu)');
    final noiDung = dungSrt(_ds, _viCua, dich: dich);
    if (noiDung.isEmpty) return _baoNhanh(Chu.kChuaCoPhuDe);
    final r = await DongCo.kenh.invokeMethod<Map>('luuSrtTep', {'ten': '${_video.ten}${dich ? ' (tiếng Việt)' : ''}', 'noiDung': noiDung}).catchError((Object e) {
      HopDen.loi('Lưu srt: $e');
      return <String, Object?>{'loi': '$e'};
    });
    if (!mounted) return;
    _baoNhanh(r?['noi'] != null ? Chu.kDaLuuSrt : Chu.kTaiLoi);
  }

  Widget _nutK(String chu, IconData ic, VoidCallback bam, {bool bat = false, String? khoa, bool chiIcon = false}) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Material(
          color: bat ? MauK.timNen : MauK.the2, // 1.7.6: đang bật = tím
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            key: khoa == null ? null : Key(khoa),
            borderRadius: BorderRadius.circular(18),
            onTap: bam,
            child: Container(
              height: 40,
              padding: EdgeInsets.symmetric(horizontal: chiIcon ? 10 : 13),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(ic, size: 18, color: bat ? MauK.tim : MauK.chu, semanticLabel: chiIcon ? chu : null),
                if (!chiIcon) ...[const SizedBox(width: 6), Text(chu, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: bat ? MauK.tim : MauK.chu))],
              ]),
            ),
          ),
        ),
      );

  /// 1.7.3.4: nút Tải hiện tiến độ ngay trên nút (vòng + %), xong thì "Đã tải".
  Widget _nutTaiK() => ListenableBuilder(
        listenable: TaiVeK.ban,
        builder: (_, __) {
          final tv = TaiVeK.ban;
          final dang = tv.dangTai.where((m) => m.id == _pd.id).firstOrNull;
          final xong = tv.daTai.any((m) => m.id == _pd.id);
          if (dang == null) return _nutK(xong ? Chu.kDaTaiNut : Chu.kTai, xong ? Icons.download_done : Icons.download_outlined, _moTaiK, khoa: 'nutTaiK', bat: xong);
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Material(
              color: MauK.camNen,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                key: const Key('nutTaiK'),
                borderRadius: BorderRadius.circular(18),
                onTap: _moTaiK,
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 13),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(key: const Key('vongTai'), value: dang.pt > 0 ? dang.pt / 100 : null, strokeWidth: 2.4, color: MauK.cam, backgroundColor: const Color(0x33FFC233))),
                    const SizedBox(width: 8),
                    Text('${Chu.kDangTai} ${dang.pt}%',
                        key: const Key('chuTai'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: MauK.cam, fontFeatures: [FontFeature.tabularFigures()])),
                  ]),
                ),
              ),
            ),
          );
        },
      );

  Widget _hangNutK() {
    final lt = _pp.longTieng;
    final t = _them;
    return SingleChildScrollView(
      key: const Key('hangNutK'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 0),
      child: Row(children: [
        _nutK(lt ? Chu.longTieng : Chu.kTiengGoc, Icons.translate, _bamLongTiengK, bat: lt, khoa: 'nutLongTiengK'),
        // 1.7.3.2: khôi phục đủ nút bản cũ — Dịch và Âm thanh luôn có
        _nutK(_laTep ? _nhanDichTep : Chu.nutDich, Icons.subtitles_outlined, _bamDich, bat: _laTep ? _tepTT['dang'] == true : _db.dangDich(_pd.id), khoa: 'nutDich'),
        if (_tvDang) _nutK(Chu.ngatTv, Icons.cast_connected, _ngatTv, bat: true, khoa: 'nutNgatTv'), // 1.9.0
        if (_coTheChuyenRieng) _nutK(Chu.chuyenRiengTu, Icons.lock_outline, _chuyenRieng, khoa: 'nutChuyenRieng'),
        _nutK(Chu.amThanh, Icons.tune, _moAmLuong, khoa: 'nutAmLuongK'),
        if (!_laTep) _nutTaiK(), // 1.9.0 P1: file đã ở trong máy
        _nutK(Chu.kLuu, Icons.bookmark_border, () => moBangLuu(context, _video), khoa: 'nutLuuK'),
        if (!_laTep) _nutK(Chu.kChiaSe, Icons.share_outlined, _moChiaSe, khoa: 'nutChiaSeK'),
        if (t != null) _nutK(Chu.nutPhatNen, Icons.headphones_outlined, _bamPhatNen, bat: t.nen, khoa: 'nutPhatNen'),
        if (t != null) _nutK(Chu.nutThuNho, Icons.picture_in_picture_alt_outlined, _bamThuNho, khoa: 'nutThuNho'),
        if (_ds.isNotEmpty) _nutK(Chu.cacCau, Icons.format_list_bulleted, _moBangCauK, khoa: 'nutBangCau'),
        _nutK(Chu.tiepTheo, Icons.playlist_play, _moTiepTheoK, khoa: 'nutTiepTheo'),
      ]),
    );
  }

  /// Bảng tất cả câu (khôi phục): chạm câu → tua, giữ câu → lưu sổ tay / chép.
  void _moBangCauK() {
    HopDen.thaoTac('Mở bảng câu');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: MauK.nen,
      builder: (ctx) => Theme(
        data: chuDeToi(),
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          maxChildSize: 0.92,
          builder: (_, c) => ListView.builder(
            key: const Key('bangCau'),
            controller: c,
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).padding.bottom + 8),
            itemCount: _ds.length,
            itemBuilder: (_, i) => _dongK(i, trongBang: true),
          ),
        ),
      ),
    );
  }

  /// Bảng Tiếp theo (khôi phục): hàng chờ + video liên quan, mỗi dòng có nút ⋮.
  void _moTiepTheoK() {
    HopDen.thaoTac('Xem Tiếp theo (bảng kéo lên)');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: MauK.nen,
      builder: (ctx) => Theme(
        data: chuDeToi(),
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          maxChildSize: 0.95,
          builder: (_, c) => ListView(key: const Key('bangTiepTheo'), controller: c, children: _dsTiepCon()),
        ),
      ),
    );
  }

  /// Tiến độ dịch và tạo giọng lồng tiếng — gọn, chỉ để biết đã tới đâu (vẫn xem bình thường khi đang dịch).
  Widget _tienDoK() {
    final dang = _db.dangDich(_pd.id);
    final td = _db.tienDo;
    final tong = ((_pp.ltTT['tong'] as num?) ?? 0).toInt();
    final daTao = ((_pp.ltTT['daTao'] as num?) ?? 0).toInt();
    final giong = _pp.longTieng && tong > 0 && daTao < tong;
    if (!dang && !giong) return const SizedBox.shrink();
    const st = TextStyle(fontSize: 12, color: MauK.phu, fontFeatures: [FontFeature.tabularFigures()]);
    final chuaBiet = td.giaiDoan == 'docLuot' || td.tong == 0;
    return Padding(
      key: const ValueKey('dongDich'),
      padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                if (dang) TextSpan(text: chuaBiet ? Chu.dangDich : '${Chu.dangDich} ${td.xong}/${td.tong}${td.duoiAi}', style: const TextStyle(color: MauK.cam)),
                if (dang && giong) const TextSpan(text: '  ·  '),
                if (giong) TextSpan(text: '${Chu.kGiong} $daTao/$tong', style: const TextStyle(color: Color(0xFF8FB4FF))),
              ]),
              key: const Key('dongTienDo'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: st,
            ),
          ),
          if (dang)
            TextButton(
                key: const Key('nutDungDich'),
                style: TextButton.styleFrom(minimumSize: const Size(48, 32), padding: const EdgeInsets.symmetric(horizontal: 10), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                onPressed: _db.dung,
                child: const Text(Chu.dungDich, style: TextStyle(fontSize: 12.5, color: MauK.cam))),
        ]),
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Column(children: [
            if (dang) ThanhTienDoK(key: const Key('dichNenPhat'), giaTri: chuaBiet ? null : td.xong / td.tong),
            if (dang && giong) const SizedBox(height: 3),
            if (giong) ThanhTienDoK(key: const Key('dongGiong'), giaTri: daTao / tong, mau: const Color(0xFF8FB4FF)),
          ]),
        ),
      ]),
    );
  }

  // ---------- B5: ô mô tả ----------
  Widget _oMoTaK() {
    final t = _themK;
    final v = _video;
    final dong1 = [luotXem(_tt?.v.xem ?? v.xem), (t?.luc ?? '').isNotEmpty ? t!.luc : v.luc, ...?t?.the.take(3).map((x) => '#$x')].where((s) => s.isNotEmpty).join(' · ');
    final goc = t?.moTa ?? '';
    final chu = (_moTaGoc || _moTaVi.isEmpty) ? goc : _moTaVi;
    if (dong1.isEmpty && chu.isEmpty) return const SizedBox.shrink();
    final kieu = const TextStyle(fontSize: 13.5, height: 1.45, color: Color(0xFFE4E4E8));
    Widget than;
    if (!_moTaMo) {
      than = Text(chu, maxLines: 2, overflow: TextOverflow.ellipsis, style: kieu);
    } else {
      // mốc giờ trong mô tả bấm được → tua
      final moc = mocGio(chu);
      final spans = <InlineSpan>[];
      var i = 0;
      for (final m in moc) {
        if (m.dau > i) spans.add(TextSpan(text: chu.substring(i, m.dau)));
        spans.add(WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: GestureDetector(
              onTap: () {
                HopDen.thaoTac('Mô tả: bấm mốc ${chu.substring(m.dau, m.dau + m.dai)}');
                _tuaToi(m.ms);
              },
              child: Text(chu.substring(m.dau, m.dau + m.dai), style: kieu.copyWith(color: const Color(0xFF8FB4FF), fontWeight: FontWeight.w600)),
            )));
        i = m.dau + m.dai;
      }
      if (i < chu.length) spans.add(TextSpan(text: chu.substring(i)));
      than = Text.rich(TextSpan(children: spans, style: kieu));
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Material(
        color: MauK.the,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: const Key('oMoTa'),
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            HopDen.thaoTac(_moTaMo ? 'Thu gọn mô tả' : 'Mở mô tả');
            _datK(() => _moTaMo = !_moTaMo);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (dong1.isNotEmpty) Text(dong1, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: MauK.chu)),
              if (chu.isNotEmpty) ...[const SizedBox(height: 6), than],
              const SizedBox(height: 6),
              Row(children: [
                Text(_moTaMo ? Chu.kThuGon : Chu.kThem, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: MauK.chu)),
                const Spacer(),
                if (_moTaMo && _moTaVi.isNotEmpty)
                  GestureDetector(
                    key: const Key('moTaGoc'),
                    onTap: () => _datK(() => _moTaGoc = !_moTaGoc),
                    child: Padding(padding: const EdgeInsets.all(4), child: Text(_moTaGoc ? Chu.kXemBanDich : Chu.kXemBanGoc, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: MauK.cam))),
                  ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  // ---------- thẻ ----------
  Widget _theTabK() => Container(
        key: _khoaTheK,
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: MauK.the2))),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (k, chu) in const [('songngu', Chu.kSongNgu), ('tomtat', Chu.kTomTat), ('chuong', Chu.kChuong), ('binhluan', Chu.kBinhLuan)])
              if (!_laTep || k != 'binhluan')
              InkWell(
                key: Key('theK_$k'),
                onTap: () {
                  HopDen.thaoTac('Thẻ $chu');
                  _datK(() => _theK = k);
                  if (k == 'binhluan' && _bl == null) _taiBinhLuan();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  margin: const EdgeInsets.only(right: 22),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: _theK == k ? MauK.chu : Colors.transparent, width: 2))),
                  child: Text(chu, style: TextStyle(fontSize: 14, fontWeight: _theK == k ? FontWeight.w700 : FontWeight.w400, color: _theK == k ? MauK.chu : MauK.phu)),
                ),
              ),
          ]),
        ),
      );

  // B6/B7: chỉ số câu hiện trong thẻ Song ngữ (lọc theo ô tìm)
  /// 1.7.3.2: tìm kiểu Ctrl+F — giữ đủ các câu, tô các chỗ khớp, nhảy lên / xuống.
  List<int> get _cauHienK => [for (var i = 0; i < _ds.length; i++) i];

  List<KhopK> get _khopK => moiChoKhop([for (final c in _ds) c.chu], [for (var i = 0; i < _ds.length; i++) _viCua(i)], _tuTim);

  void _doiTuTim(String s) {
    _datK(() {
      _tuTim = s;
      _khopDang = 0;
    });
    final k = _khopK;
    if (k.isNotEmpty) _nhayKhop(0, k);
  }

  /// Nhảy tới chỗ khớp thứ n (vòng lại khi qua đầu / cuối), cuộn câu đó lên giữa màn.
  void _nhayKhop(int n, [List<KhopK>? ds]) {
    final k = ds ?? _khopK;
    if (k.isEmpty) return;
    final m = n % k.length < 0 ? n % k.length + k.length : n % k.length;
    _datK(() => _khopDang = m);
    _tuCuonLuc = DateTime.now(); // đang tìm → không bị kéo theo câu đang nói
    final cau = k[m].cau;
    void canLai() {
      final c = _khoa[cau]?.currentContext;
      if (c != null) Scrollable.ensureVisible(c, alignment: 0.3, duration: const Duration(milliseconds: 200));
    }

    if (_khoa[cau]?.currentContext != null) {
      canLai();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_cuon.hasClients) return;
      final p = _cuon.position;
      _cuon.jumpTo((p.maxScrollExtent * cau / _ds.length).clamp(0.0, p.maxScrollExtent));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        canLai();
        WidgetsBinding.instance.addPostFrameCallback((_) => canLai()); // lần 2: câu vừa dựng xong
      });
    });
  }

  /// Chữ có tô chỗ khớp: chỗ đang đứng nền vàng chữ tối, chỗ khác nền nâu chữ trắng.
  List<InlineSpan> _toSangK(String s, int cau, bool vi, List<KhopK> k, TextStyle kieu) {
    final cua = [for (var j = 0; j < k.length; j++) if (k[j].cau == cau && k[j].vi == vi) j];
    if (cua.isEmpty) return [TextSpan(text: s)];
    final kq = <InlineSpan>[];
    var vt = 0;
    for (final j in cua) {
      final x = k[j];
      if (x.dau < vt || x.dau + x.dai > s.length) continue;
      if (x.dau > vt) kq.add(TextSpan(text: s.substring(vt, x.dau)));
      final dang = j == _khopDang;
      kq.add(TextSpan(
          text: s.substring(x.dau, x.dau + x.dai),
          style: TextStyle(
              backgroundColor: dang ? MauK.cam : const Color(0xFF5C3A1E),
              color: dang ? MauK.nen : Colors.white,
              fontWeight: FontWeight.w700)));
      vt = x.dau + x.dai;
    }
    if (vt < s.length) kq.add(TextSpan(text: s.substring(vt)));
    return kq;
  }

  /// Thanh tìm nổi ở đáy (như Ctrl+F): "3/23", lên, xuống, đóng.
  Widget _thanhTimK(List<KhopK> k) {
    final co = k.isNotEmpty;
    return Material(
      key: const Key('thanhTim'),
      color: const Color(0xFF26272C),
      elevation: 6,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 2, 2, 2),
        child: Row(children: [
          const Icon(Icons.search, size: 18, color: MauK.phu),
          const SizedBox(width: 8),
          Expanded(
              child: Text(co ? '"${_tuTim.trim()}"' : '${Chu.kKhongThayLoi} "${_tuTim.trim()}"',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, color: MauK.chu))),
          if (co)
            Text('${_khopDang + 1}/${k.length}',
                key: const Key('soKhop'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: MauK.cam, fontFeatures: [FontFeature.tabularFigures()])),
          IconButton(key: const Key('timLen'), tooltip: Chu.kKhopTruoc, onPressed: co ? () => _nhayKhop(_khopDang - 1, k) : null, icon: const Icon(Icons.keyboard_arrow_up, color: MauK.chu)),
          IconButton(key: const Key('timXuong'), tooltip: Chu.kKhopSau, onPressed: co ? () => _nhayKhop(_khopDang + 1, k) : null, icon: const Icon(Icons.keyboard_arrow_down, color: MauK.chu)),
          IconButton(
              key: const Key('timDong'),
              tooltip: Chu.kDongTim,
              onPressed: () {
                _oTimLoi.clear();
                FocusScope.of(context).unfocus();
                _doiTuTim('');
              },
              icon: const Icon(Icons.close, size: 20, color: MauK.phu)),
        ]),
      ),
    );
  }

  Widget _oTimLoiK() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: TextField(
          key: const Key('oTimLoi'),
          controller: _oTimLoi,
          onChanged: _doiTuTim,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _nhayKhop(_khopDang + 1),
          style: const TextStyle(fontSize: 14.5),
          decoration: InputDecoration(
            isDense: true,
            hintText: Chu.kTimLoi,
            hintStyle: const TextStyle(color: MauK.phu),
            prefixIcon: const Icon(Icons.search, color: MauK.phu, size: 20),
            suffixIcon: _tuTim.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Xoá chữ',
                    icon: const Icon(Icons.close, size: 18, color: MauK.phu),
                    onPressed: () {
                      _oTimLoi.clear();
                      _doiTuTim('');
                    }),
            filled: true,
            fillColor: MauK.the,
            contentPadding: const EdgeInsets.symmetric(vertical: 10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
          ),
        ),
      );

  /// B6 + B11: một câu song ngữ; chạm câu → tua; chạm từ tiếng Anh → tra nghĩa.
  Widget _dongK(int i, {bool trongBang = false, List<KhopK>? khop}) {
    final d = _ds[i];
    final dang = i == _i;
    final vi = _viCua(i);
    final hocAn = _pp.hocTap && !_daMo.contains(i);
    final mauGoc = dang ? MauK.chu : MauK.mo;
    final kieuGoc = TextStyle(fontSize: 14, height: 1.38, color: mauGoc);
    final goc = hocAn ? cheTuTiengAnh(d.chu) : d.chu;
    return InkWell(
      key: trongBang ? ValueKey('bangCau_$i') : (_khoa[i] ??= GlobalKey()), // bảng câu dựng riêng → không trùng khoá
      onTap: () => _tua(i, 'chạm câu'),
      onLongPress: () => _giuCau(i),
      child: Container(
        decoration: BoxDecoration(color: dang ? const Color(0xFF1A1A1D) : null, border: Border(left: BorderSide(color: dang ? MauK.cam : Colors.transparent, width: 3))),
        padding: const EdgeInsets.fromLTRB(13, 8, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(gioPhut(d.bd), style: TextStyle(fontSize: 11.5, color: dang ? MauK.phu : MauK.mo, fontFeatures: const [FontFeature.tabularFigures()])),
          // B11: câu đang nói gạch chân từng từ, chạm từ → tra nghĩa; câu khác chạm đâu cũng tua (như mẫu K)
          if (khop != null && !hocAn)
            Text.rich(TextSpan(style: kieuGoc, children: _toSangK(goc, i, false, khop, kieuGoc)), key: trongBang ? null : Key('goc_$i'))
          else if (dang && !hocAn && !trongBang)
            Text.rich(TextSpan(style: kieuGoc, children: _tuChamK(i, goc)), key: Key('goc_$i'))
          else
            Text(goc, key: trongBang ? null : Key('goc_$i'), style: kieuGoc),
          if (vi.isNotEmpty && !hocAn)
            () {
              final kv = TextStyle(fontSize: 14.5, height: 1.38, color: dang ? MauK.cam : MauK.camMo, fontWeight: dang ? FontWeight.w600 : FontWeight.w400);
              return khop != null ? Text.rich(TextSpan(style: kv, children: _toSangK(vi, i, true, khop, kv))) : Text(vi, style: kv);
            }(),
          if (hocAn)
            GestureDetector(
                key: Key('mo_$i'),
                onTap: () => _datK(() => _daMo.add(i)),
                child: const Padding(padding: EdgeInsets.only(top: 2), child: Text(Chu.xemNghia, style: TextStyle(fontSize: 13, color: MauK.cam)))),
        ]),
      ),
    );
  }

  /// Các từ chạm được của câu i (bộ nhận chạm giữ lại, trả khi đổi câu / đóng màn).
  List<InlineSpan> _tuChamK(int i, String goc) {
    if (_nhanTuCau != i) {
      for (final r in _nhanTu) {
        r.dispose();
      }
      _nhanTu.clear();
      _nhanTuCau = i;
    }
    var k = 0;
    final kq = <InlineSpan>[];
    for (final p in tachTu(goc)) {
      if (!p.laTu) {
        kq.add(TextSpan(text: p.chu));
        continue;
      }
      if (k >= _nhanTu.length) _nhanTu.add(TapGestureRecognizer());
      final r = _nhanTu[k++]..onTap = () => _traTuK(p.chu, goc);
      kq.add(TextSpan(text: p.chu, recognizer: r, style: const TextStyle(decoration: TextDecoration.underline, decorationColor: Color(0xFF6E6E74))));
    }
    return kq;
  }

  /// B11: bảng tra từ.
  Future<void> _traTuK(String tu, String cau) async {
    HopDen.thaoTac('Tra từ "$tu"');
    final nghia = NguonK.dich(tu);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: MauK.the,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: FutureBuilder<String>(
          future: nghia,
          builder: (c, s) {
            final n = s.data ?? '';
            return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                child: Text(tu, key: const Key('tuDangTra'), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: s.connectionState != ConnectionState.done
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(n.isEmpty ? Chu.kKhongTraDuoc : n, style: TextStyle(fontSize: 16, color: n.isEmpty ? MauK.phu : MauK.chu)),
              ),
              ListTile(minTileHeight: 52, leading: const Icon(Icons.volume_up_outlined), title: const Text(Chu.kNghePhatAm), onTap: () => NguonK.docTu(tu)),
              ListTile(
                key: const Key('luuTu'),
                minTileHeight: 52,
                leading: const Icon(Icons.bookmark_add_outlined),
                title: const Text(Chu.kLuuSoTu),
                enabled: n.isNotEmpty,
                onTap: () async {
                  final moi = await SoTuK.them((tu: tu, nghia: n, cau: cau));
                  if (c.mounted) Navigator.pop(c);
                  _baoNhanh(moi ? Chu.kDaLuuTu : Chu.kTuDaCo);
                },
              ),
            ]);
          },
        ),
      ),
    );
  }

  // ---------- B8 / B9: AI ----------
  List<({int ms, String chu})> get _loiChoAi => [for (var i = 0; i < _ds.length; i++) (ms: _ds[i].bd, chu: _ds[i].chu)];

  String _loiAiChu(String loi) => switch (loi) {
        'khongKhoa' => Chu.kCanKhoaAi,
        'khongPhuDe' => Chu.khongCoPhuDe,
        _ => '${Chu.kAiLoi}: $loi',
      };

  Future<void> _taoTomTat() async {
    _datK(() {
      _tomTatDang = true;
      _tomTatLoi = '';
    });
    final r = await AiK.viet('tomTat', _pd.id, _video.ten, _loiChoAi);
    if (!mounted) return;
    _datK(() {
      _tomTatDang = false;
      if (r.kq.isNotEmpty) _tomTat = r.kq;
      _tomTatLoi = r.loi;
    });
  }

  Future<void> _chiaChuong() async {
    _datK(() {
      _chuongDang = true;
      _chuongLoi = '';
    });
    final r = await AiK.viet('chuong', _pd.id, _video.ten, _loiChoAi);
    if (!mounted) return;
    _datK(() {
      _chuongDang = false;
      _chuongAi = AiK.docChuong(r.kq, _tongMs);
      _chuongLoi = r.loi.isNotEmpty ? r.loi : (r.kq.isNotEmpty && _chuongAi.isEmpty ? 'AI trả sai dạng' : '');
    });
  }

  Widget _nutLon(String chu, VoidCallback bam, String khoa) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: SizedBox(
          height: 44,
          child: FilledButton(
              key: Key(khoa),
              style: FilledButton.styleFrom(backgroundColor: MauK.chu, foregroundColor: MauK.nen, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
              onPressed: bam,
              child: Text(chu, style: const TextStyle(fontWeight: FontWeight.w700))),
        ),
      );

  Widget _dangChay(String chu) => Row(children: [
        const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
        const SizedBox(width: 10),
        Expanded(child: Text(chu, style: const TextStyle(color: MauK.phu))),
      ]);

  Widget _theTomTatK() => Padding(
        key: const Key('theTomTat'),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (_tomTat != null) ...[
            const Text(Chu.kTomTatAi, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.4, color: MauK.phu)),
            const SizedBox(height: 8),
            Text(_tomTat!, key: const Key('noiDungTomTat'), style: const TextStyle(fontSize: 14.5, height: 1.55, color: MauK.chu)),
          ] else if (_tomTatDang)
            _dangChay(Chu.kDangTomTat)
          else ...[
            const Text(Chu.kTomTatTat, style: TextStyle(fontSize: 14.5, height: 1.5, color: MauK.phu)),
            if (_tomTatLoi.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_loiAiChu(_tomTatLoi), style: const TextStyle(color: Color(0xFFFF8A8E)))),
            _nutLon(_tomTatLoi.isEmpty ? Chu.kTomTatNut : Chu.thuLai, _taoTomTat, 'nutTomTat'),
            const Padding(padding: EdgeInsets.only(top: 10), child: Text(Chu.kAiGhiChu, style: TextStyle(fontSize: 12.5, color: MauK.mo))),
          ],
        ]),
      );

  List<ChuongK> get _chuongK {
    final c = _themK?.chuong ?? const [];
    return c.isNotEmpty ? c : _chuongAi;
  }

  Widget _theChuongK() {
    final ds = _chuongK;
    if (ds.isEmpty) {
      return Padding(
        key: const Key('theChuong'),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (_chuongDang)
            _dangChay(Chu.kDangChiaChuong)
          else ...[
            const Text(Chu.kKhongCoChuong, style: TextStyle(fontSize: 14.5, color: MauK.phu)),
            if (_chuongLoi.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_loiAiChu(_chuongLoi), style: const TextStyle(color: Color(0xFFFF8A8E)))),
            _nutLon(Chu.kChiaChuongNut, _chiaChuong, 'nutChiaChuong'),
          ],
        ]),
      );
    }
    var hien = 0;
    for (var i = 0; i < ds.length; i++) {
      if (_ms >= ds[i].ms) hien = i;
    }
    return Column(key: const Key('theChuong'), children: [
      for (var i = 0; i < ds.length; i++)
        ListTile(
          key: Key('chuong_$i'),
          minTileHeight: 52,
          onTap: () {
            HopDen.thaoTac('Chương ${i + 1}: ${ds[i].ten}');
            _tuaToi(ds[i].ms);
          },
          leading: Text('${i + 1}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: i == hien ? MauK.cam : MauK.phu)),
          title: Text(ds[i].ten, style: TextStyle(fontSize: 14.5, fontWeight: i == hien ? FontWeight.w700 : FontWeight.w400)),
          trailing: Text(gioPhut(ds[i].ms), style: const TextStyle(color: MauK.phu, fontFeatures: [FontFeature.tabularFigures()])),
        ),
      if (_themK?.chuong.isEmpty ?? true) const Padding(padding: EdgeInsets.fromLTRB(16, 4, 16, 8), child: Text(Chu.kChuongDoAi, style: TextStyle(fontSize: 12.5, color: MauK.mo))),
    ]);
  }

  // ---------- B10: bình luận ----------
  Future<void> _taiBinhLuan({bool tiep = false}) async {
    if (_blDang || (tiep && _blTiep == null)) return;
    _datK(() {
      _blDang = true;
      _blLoi = '';
    });
    final r = await NguonK.binhLuan(_pd.id, trang: tiep ? _blTiep : null);
    if (!mounted) return;
    _datK(() {
      _blDang = false;
      _blLoi = r.loi;
      _blTat = r.tat;
      _bl = [...?(tiep ? _bl : null), ...r.ds];
      _blTiep = r.tiep;
    });
  }

  Widget _theBinhLuanK() {
    final ds = _bl ?? const <BinhLuanK>[];
    return Column(key: const Key('theBinhLuan'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_blTat) const Padding(padding: EdgeInsets.all(16), child: Text(Chu.kBinhLuanTat, style: TextStyle(color: MauK.phu))),
      if (_blLoi.isNotEmpty && ds.isEmpty)
        Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              const Text(Chu.khongTai, style: TextStyle(color: MauK.phu)),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: _taiBinhLuan, child: const Text(Chu.thuLai)),
            ])),
      for (final b in ds) _BinhLuanK(b: b),
      if (_blDang) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(strokeWidth: 2.5))),
      if (!_blDang && _blTiep != null) TextButton(key: const Key('blThem'), onPressed: () => _taiBinhLuan(tiep: true), child: const Text(Chu.kXemThemBl)),
      if (!_blDang && !_blTat && _blLoi.isEmpty && _bl != null && ds.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text(Chu.kChuaCoBl, style: TextStyle(color: MauK.phu))),
    ]);
  }

  // ---------- vẽ cả trang ----------
  // ---------- 1.7.3.2: 3 kiểu phụ đề ở đầu thẻ Song ngữ ----------
  //  KP1 bấm kiểu → đổi ngay, nhớ cho lần sau   KP2 kiểu B/C không có danh sách câu → không tự cuộn
  //  KP3 kiểu C: Câu trước / Nghe lại / Câu sau tắt khi không có câu
  void _doiKieuK(KieuPhat k) {
    if (k == _kieu) return;
    HopDen.thaoTac('Kiểu phụ đề: ${k.ten}');
    _datK(() => _kieu = k);
    SharedPreferences.getInstance().then((p) => p.setString('kieuPhat', k.name)).catchError((_) => true);
  }

  Widget _hangKieuK() {
    Widget nut(KieuPhat k, String chu) {
      final on = _kieu == k;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: OutlinedButton(
            key: Key('kieuK_${k.name}'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(40),
              padding: EdgeInsets.zero,
              backgroundColor: on ? MauK.chu : Colors.transparent,
              foregroundColor: on ? MauK.nen : MauK.chu,
              side: BorderSide(color: on ? MauK.chu : const Color(0xFF3A3B40)),
              shape: const StadiumBorder(),
            ),
            onPressed: () => _doiKieuK(k),
            child: FittedBox(child: Text(chu, style: TextStyle(fontSize: 14, fontWeight: on ? FontWeight.w600 : FontWeight.w500))),
          ),
        ),
      );
    }

    return Padding(
      key: const Key('hangKieuK'),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Row(children: [nut(KieuPhat.a, Chu.kKieuDs), nut(KieuPhat.b, Chu.kKieuRap), nut(KieuPhat.c, Chu.kKieuTo)]),
    );
  }

  /// Kiểu B: câu Việt to vàng giữa, câu gốc dưới, đoạn sau mờ (dùng lại phụ đề trượt của bản cũ).
  Widget _rapK(double caoMan) => SizedBox(
        key: const ValueKey('duoiB'),
        height: (caoMan * 0.5).clamp(320.0, 520.0),
        child: PhuDeTruot(
          key: const Key('phuDeTruot'),
          ds: _doanHien,
          ms: _msPd,
          dangLong: _pp.longTieng && _pp.ltTT['dangDoc'] == true,
          bamDoan: (d) {
            HopDen.thaoTac('Chạm đoạn phụ đề → tua ${gioPhut(d.bd)}');
            _tuaToi(d.bd + _pp.lechPd);
            _db.uuTien(_pd.id, d.bd);
            _datK(() => _ms = d.bd + _pp.lechPd);
          },
          giuDoan: (d) => _giuCau(d.cau),
        ),
      );

  /// Kiểu C: câu đang nói trong thẻ lớn, câu trước/sau nhỏ, 3 nút.
  Widget _cauToK() {
    final d = _i >= 0 && _i < _ds.length ? _ds[_i] : null;
    String chuCua(int i) => i >= 0 && i < _ds.length ? (_viCua(i).isNotEmpty ? _viCua(i) : _ds[i].chu) : '';
    Widget ben(int i, String k) => Padding(
        key: ValueKey(k),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        child: Text(chuCua(i), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, color: MauK.mo, height: 1.4)));
    Widget nut(String chu, String khoa, VoidCallback? bam) => Expanded(
        child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FilledButton(
                key: Key(khoa),
                style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: MauK.the2,
                    foregroundColor: MauK.chu,
                    disabledBackgroundColor: MauK.the,
                    disabledForegroundColor: MauK.mo,
                    shape: const StadiumBorder()),
                onPressed: bam,
                child: FittedBox(child: Text(chu)))));
    return Column(key: const ValueKey('giuaC'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ben(_i - 1, 'cauTruoc'),
      GestureDetector(
        onLongPress: _i >= 0 ? () => _giuCau(_i) : null,
        child: Container(
          key: const ValueKey('theCau'),
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: MauK.the, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFF2C2D32))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d == null ? Chu.chuaNoi : '${gioPhut(d.bd)} · ${Chu.dangNoi}',
                style: const TextStyle(fontSize: 12.5, color: MauK.cam, fontWeight: FontWeight.w700, letterSpacing: 0.4)),
            const SizedBox(height: 8),
            Text(chuCua(_i), key: const Key('cauTo'), maxLines: 5, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 22, height: 1.35, fontWeight: FontWeight.w600, color: MauK.chu)),
            if (d != null && _viCua(_i).isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(d.chu, key: const Key('cauToGoc'), maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, height: 1.4, color: MauK.phu)),
            ],
          ]),
        ),
      ),
      ben(_i + 1, 'cauSau'),
      Padding(
        key: const ValueKey('nutC'),
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
        child: Row(children: [
          nut(Chu.cauTruoc, 'nutCauTruoc', _i > 0 ? () => _tua(_i - 1, 'câu trước') : null),
          nut(Chu.ngheLai, 'nutNgheLai', _i >= 0 ? () => _tua(_i, 'nghe lại') : null),
          nut(Chu.cauSau, 'nutCauSau', _i < _ds.length - 1 ? () => _tua(_i + 1, 'câu sau') : null),
        ]),
      ),
    ]);
  }

  Widget _veK(BuildContext context) {
    final baoPd = _baoPhuDe();
    final tren = MediaQuery.paddingOf(context).top;
    final cao = MediaQuery.sizeOf(context).height;
    final ten = _video.ten;
    final song = _theK == 'songngu';
    final cau = song && _pp.phuDeBat && _kieu == KieuPhat.a ? _cauHienK : const <int>[];
    final tim = cau.isNotEmpty && _tuTim.trim().isNotEmpty;
    final khop = tim ? _khopK : const <KhopK>[];
    final dau = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(ten.isNotEmpty ? ten : Chu.manVideo, key: const Key('tenVideoK'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, height: 1.3, color: MauK.chu)),
          if (_chuongK.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('${Chu.kChuong} ${_chuongDangK + 1}: ${_chuongK[_chuongDangK].ten}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: MauK.phu)),
            ),
        ]),
      ),
      _dongKenh(k: true),
      _hangNutK(),
      _tienDoK(),
      if (_loi.isNotEmpty) _baoLoi(),
      if (baoPd != null) baoPd,
      _oMoTaK(),
    ];
    // 1.7.3.11 màn rộng (máy tính bảng nằm ngang, ≥ 840): video + thông tin bên trái, lời song ngữ bên phải
    final coMan = MediaQuery.sizeOf(context);
    final haiCot = coMan.width >= 840 && coMan.width > coMan.height;
    final dauPhai = <Widget>[
      _theTabK(),
      if (song && !_pp.phuDeBat) _phuDeTat(),
      if (song && _pp.phuDeBat) _hangKieuK(),
      if (song && _pp.phuDeBat && _kieu == KieuPhat.b) _vuotNhay(_rapK(cao)), // 1.9.1: vuốt ngang nhảy câu
      if (song && _pp.phuDeBat && _kieu == KieuPhat.c) _vuotNhay(_cauToK()),
      if (song && _pp.phuDeBat && _kieu == KieuPhat.a && _ds.isNotEmpty) _oTimLoiK(),
      if (_theK == 'tomtat') _theTomTatK(),
      if (_theK == 'chuong') _theChuongK(),
      if (_theK == 'binhluan') _theBinhLuanK(),
    ];
    final dauTrai = dau;
    final dauDs = haiCot ? dauPhai : [...dau, ...dauPhai];
    final cuoi = <Widget>[
      if (_lap != null) _chipLap(),
      if (!_laTep) Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 6), child: Text(Chu.tiepTheo, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
      ..._dsTiepCon(),
    ];
    // GlobalKey: xoay máy đổi 1 cột ↔ 2 cột vẫn giữ nguyên trình phát (không tải lại video)
    Widget khungVideo(double maxCao) => KeyedSubtree(key: _khoaKhungVideoK, child: ConstrainedBox(
                  key: const ValueKey('khungVideo'),
                  constraints: BoxConstraints(maxHeight: maxCao),
                  child: ColoredBox(
                      color: Colors.black,
                      child: Stack(children: [
                        _khungDoc(),
                        _nhanGiong(),
                        // trình phát chính thức (không có lớp nút riêng) → vẫn có mũi tên xuống để rời trang
                        if (!(_them?.laGoc ?? false))
                          Positioned(
                              left: 0,
                              top: 0,
                              child: IconButton(
                                  key: const Key('nutThuXuong'),
                                  tooltip: Chu.kThuNhoTrongApp,
                                  color: Colors.white,
                                  icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 28),
                                  onPressed: () => Navigator.of(context).maybePop())),
                        _lopTiepTheo(), // 1.9.4 màn kết thúc (màn dọc)
                      ])),
                ));
    final dsLoi = SafeArea(
                    top: false, // không để nội dung trượt xuống dưới thanh điều hướng của điện thoại
                    key: _khoaDsK,
                    child: Stack(children: [
                    NotificationListener<UserScrollNotification>(
                    onNotification: (_) {
                      _tuCuonLuc = DateTime.now();
                      return false;
                    },
                    child: ListView.builder(
                      key: const Key('dsCauPhat'), // giữ khoá cũ: danh sách câu nằm trong trang
                      controller: _cuon,
                      padding: EdgeInsets.only(bottom: tim ? 76 : 8), // chừa chỗ cho thanh tìm nổi
                      itemCount: dauDs.length + cau.length + cuoi.length,
                      itemBuilder: (_, i) {
                        if (i < dauDs.length) return dauDs[i];
                        i -= dauDs.length;
                        if (i < cau.length) return _dongK(cau[i], khop: tim ? khop : null);
                        return cuoi[i - cau.length];
                      },
                    ),
                  ),
                    // B7b: thanh tìm nổi ở đáy khi đang tìm (như Ctrl+F), luôn nhìn thấy dù cuộn đi đâu
                    if (tim) Positioned(left: 12, right: 12, bottom: 10, child: _thanhTimK(khop)),
                  ]),
                  );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Transform.translate(
        offset: Offset(0, _keoXuong),
        child: Transform.scale(
          scale: 1 - (_keoXuong.clamp(0.0, 400.0) / 2600),
          alignment: Alignment.topCenter,
          child: Theme(
            data: chuDeToi(),
            child: Scaffold(
              backgroundColor: MauK.nen,
              body: haiCot
                  ? SafeArea(
                      top: false,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(16, tren + 12, 16, 0),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(
                            flex: 62,
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              ClipRRect(borderRadius: BorderRadius.circular(14), child: khungVideo(cao * 0.62)),
                              Expanded(child: ListView(key: const Key('dsTraiK'), padding: const EdgeInsets.only(bottom: 12), children: dauTrai)),
                            ]),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 38,
                            child: ClipRRect(borderRadius: BorderRadius.circular(14), child: ColoredBox(color: MauK.the, child: dsLoi)),
                          ),
                        ]),
                      ),
                    )
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Container(height: tren, color: Colors.black),
                      khungVideo(cao * KichThuoc.videoCao),
                      Expanded(child: dsLoi),
                    ]),
            ),
          ),
        ),
      ),
    );
  }

  int get _chuongDangK {
    final ds = _chuongK;
    var h = 0;
    for (var i = 0; i < ds.length; i++) {
      if (_ms >= ds[i].ms) h = i;
    }
    return h;
  }
}

class _BinhLuanK extends StatefulWidget {
  final BinhLuanK b;
  const _BinhLuanK({required this.b});
  @override
  State<_BinhLuanK> createState() => _BinhLuanKState();
}

class _BinhLuanKState extends State<_BinhLuanK> {
  String? _vi;
  bool _dang = false;
  @override
  Widget build(BuildContext context) {
    final b = widget.b;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AnhKenh(anh: b.anh, ten: b.ten),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text([if (b.ghim) Chu.kGhim, b.ten, b.luc].where((s) => s.isNotEmpty).join(' · '), style: const TextStyle(fontSize: 12.5, color: MauK.phu)),
            const SizedBox(height: 2),
            Text(_vi ?? b.chu, style: const TextStyle(fontSize: 14, height: 1.4, color: MauK.chu)),
            const SizedBox(height: 4),
            Row(children: [
              const Icon(Icons.thumb_up_outlined, size: 14, color: MauK.phu),
              Text(' ${b.thich > 0 ? soGon(b.thich) : ''}', style: const TextStyle(fontSize: 12, color: MauK.phu)),
              if (b.tim) const Padding(padding: EdgeInsets.only(left: 10), child: Icon(Icons.favorite, size: 14, color: MauK.doK)),
              if (b.traLoi > 0) Padding(padding: const EdgeInsets.only(left: 10), child: Text('${b.traLoi} ${Chu.kTraLoi}', style: const TextStyle(fontSize: 12, color: MauK.phu))),
              const Spacer(),
              if (_dang)
                const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
              else
                GestureDetector(
                  onTap: () async {
                    if (_vi != null) return setState(() => _vi = null);
                    setState(() => _dang = true);
                    final v = await NguonK.dich(b.chu);
                    if (mounted) {
                      setState(() {
                        _dang = false;
                        _vi = v.isEmpty ? null : v;
                      });
                    }
                  },
                  child: Padding(padding: const EdgeInsets.all(6), child: Text(_vi == null ? Chu.kDichBl : Chu.kXemBanGoc, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: MauK.cam))),
                ),
            ]),
          ]),
        ),
      ]),
    );
  }
}
