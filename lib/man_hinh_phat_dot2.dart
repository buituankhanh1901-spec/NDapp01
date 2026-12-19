// BẢN 1.9.0 TRÊN MÀN PHÁT — mẫu đã duyệt: https://claude.ai/artifact/C6MDLLGJy87WMjX6M71CpN
// Bài kiểm tra: test/thu_vien_test.dart.
//
// LỖI DỰ KIẾN:
//  P1 file (mã tep_): không gọi máy chủ video (thông tin, phụ đề, bình luận, tải về, chia sẻ link)
//  P2 Dịch file: thiếu khoá Groq → báo bằng lời; đang dịch → nút hiện "Dịch nn%"; tua → nghe chỗ mới trước
//  P3 Phát lên TV: tạm dừng máy, TV phát từ đúng giây đang xem; nút chạy / tua / thanh tua điều khiển TV; phụ đề trên điện thoại chạy theo TV
//  P4 Ngắt TV / mất TV → máy phát tiếp ở đúng chỗ TV đang chiếu
//  P5 Giải mã: đổi → nạp lại bộ giải mã đúng chỗ; HDR: hiện máy có gì (xanh) / không có (gạch)
part of 'man_hinh_phat.dart';

extension _Dot2 on _ManHinhPhatState {
  bool get _laTep => _pd.id.startsWith('tep_');
  bool get _tvDang => _tv['dang'] == true;

  /// Mọi lần tua đi qua đây (P2, P3).
  void _tuaToi(int ms) {
    if (_tvDang) {
      ThuVienApi.lenhTv('tua', ms);
    } else {
      _khung.tuaToi(ms);
    }
    if (_laTep) ThuVienApi.dichUuTien(_pd.id, ms);
  }

  // ---------- P2: dịch file ----------
  Future<void> _dichTep() async {
    if (_tepTT['dang'] == true) return;
    final pd = await CaiDatPhienDich.doc();
    if (pd.khoaGroq.trim().isEmpty) return _baoNhanh(Chu.canKhoaGroqTep);
    HopDen.thaoTac('Dịch file từ ${gioPhut(_ms)}');
    await ThuVienApi.dich(_pd.id, _ms, pd.khoaGroq.trim(), widget.dich);
    _hoiTepT?.cancel();
    _hoiTepT = Timer.periodic(const Duration(milliseconds: 1500), (_) => _hoiTep());
    _hoiTep();
  }

  Future<void> _hoiTep() async {
    final tt = await ThuVienApi.dichTT();
    if (!mounted) return;
    await _db.nap(_pd.id, 'auto', widget.dich);
    if (!mounted) return;
    _datK(() => _tepTT = tt);
    if (tt['dang'] != true) {
      _hoiTepT?.cancel();
      final l = '${tt['loi'] ?? ''}';
      if (l == 'khoa') _baoNhanh(Chu.canKhoaGroqTep);
      if (l == 'khongTieng') _baoNhanh(Chu.khongCoTieng);
    }
  }

  String get _nhanDichTep {
    if (_tepTT['dang'] != true) return Chu.nutDich;
    final tong = (_tepTT['tongMs'] as num?)?.toInt() ?? 0;
    final vung = (_tepTT['vung'] as List?) ?? const [];
    var xong = 0;
    for (final v in vung) {
      xong += ((v as List)[1] as num).toInt() - (v[0] as num).toInt();
    }
    return tong > 0 ? '${Chu.nutDich} ${(xong * 100 / tong).clamp(0, 99).round()}%' : Chu.nutDich;
  }

  // ---------- P3, P4: TV ----------
  Widget _nutTv({Color mau = Colors.white}) => IconButton(
        key: const Key('nutTv'),
        tooltip: Chu.phatLenTv,
        color: _tvDang ? MauK.tim : mau,
        icon: Icon(_tvDang ? Icons.cast_connected : Icons.cast),
        onPressed: _moTv,
      );

  Future<void> _moTv() async {
    HopDen.thaoTac('Mở Phát lên TV');
    final coWifi = await ThuVienApi.timTv(); // 1.9.5: đang 4G → báo cần Wi-Fi, không quay tìm 12 giây
    if (!mounted) return;
    var ds = <({String ma, String ten, String loai})>[];
    var tim = coWifi;
    Timer? hen;
    final chon = await showModalBottomSheet<({String ma, String ten})>(
      context: context,
      backgroundColor: MauK.the,
      builder: (ctx) => StatefulBuilder(builder: (ctx, lai) {
        hen ??= Timer.periodic(const Duration(milliseconds: 700), (t) async {
          final d = await ThuVienApi.dsTv();
          if (!ctx.mounted) {
            t.cancel(); // 1.9.9 QN: màn/bảng đã bị huỷ (không đóng theo cách thường) → thôi dò TV, không chạy ngầm mãi
            ThuVienApi.dungTimTv();
            return;
          }
          lai(() {
            ds = d;
            if (t.tick > 18) tim = false;
          });
        });
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Row(children: [
                const Expanded(child: Text(Chu.phatLenTv, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: MauK.chu))),
                if (tim) const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: MauK.tim)),
              ]),
            ),
            if (!coWifi)
              const Padding(
                  key: Key('tvCanWifi'),
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Row(children: [Icon(Icons.wifi_off_rounded, color: MauK.phu), SizedBox(width: 12), Expanded(child: Text(Chu.tvCanWifi, style: TextStyle(color: MauK.chu, fontSize: 15)))]))
            else if (!tim && ds.isEmpty) const Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 8), child: Text(Chu.khongThayTv, style: TextStyle(color: MauK.phu))),
            for (final t in ds)
              ListTile(
                key: Key('tv_${t.ma}'),
                leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: _tv['ma'] == t.ma ? MauK.timNen : MauK.the2, borderRadius: BorderRadius.circular(12)),
                    child: Icon(t.loai == 'cast' ? Icons.cast : Icons.tv, color: _tv['ma'] == t.ma ? MauK.tim : MauK.phu)),
                title: Text(t.ten, style: const TextStyle(fontSize: 15, color: MauK.chu)),
                subtitle: Text(t.loai == 'cast' ? 'Chromecast' : 'DLNA', style: const TextStyle(fontSize: 13, color: MauK.phu)),
                onTap: () => Navigator.pop(ctx, (ma: t.ma, ten: t.ten)),
              ),
            const Divider(color: MauK.the2, indent: 16, endIndent: 16),
            SwitchListTile(
              key: const Key('ccPhuDeTv'),
              secondary: const Icon(Icons.subtitles_outlined, color: MauK.phu),
              title: const Text(Chu.phuDeTrenTv, style: TextStyle(fontSize: 15, color: MauK.chu)),
              value: _tvPhuDe,
              onChanged: (b) => lai(() => _tvPhuDe = b),
            ),
            if (_tvDang)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: FilledButton.icon(
                  key: const Key('nutNgatTvTo'),
                  style: FilledButton.styleFrom(backgroundColor: MauK.the2, foregroundColor: MauK.chu, minimumSize: const Size.fromHeight(46), shape: const StadiumBorder()),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _ngatTv();
                  },
                  icon: const Icon(Icons.cast_connected),
                  label: const Text(Chu.ngatTv),
                ),
              ),
          ]),
          ),
        );
      }),
    );
    hen?.cancel();
    ThuVienApi.dungTimTv();
    if (chon != null && mounted) _phatTv(chon.ma, chon.ten);
  }

  Future<void> _phatTv(String ma, String ten) async {
    HopDen.thaoTac('Phát lên TV ở ${gioPhut(_ms)}');
    _them?.chay(false);
    _datK(() => _tv = {'dang': true, 'ma': ma, 'ten': ten, 'noi': true});
    final r = await ThuVienApi.phatTv(ma: ma, id: _pd.id, ten: _video.ten, ms: _ms, goc: _pd.ma.isEmpty ? widget.goc : _pd.ma, dich: widget.dich, phuDe: _tvPhuDe);
    if (!mounted) return;
    if (r != 'ok') {
      _datK(() => _tv = const {});
      _them?.chay(true);
      _baoNhanh(Chu.khongPhatLenTv);
      return;
    }
    _hoiTvT?.cancel();
    _hoiTvT = Timer.periodic(const Duration(seconds: 1), (_) => _hoiTv());
  }

  Future<void> _hoiTv() async {
    final t = await ThuVienApi.trangThaiTv();
    if (!mounted || !_tvDang) return;
    if (t['dang'] != true) {
      if (t['loi'] != null) _baoNhanh(Chu.matTv);
      _ngatTv();
      return;
    }
    final ms = (t['ms'] as num?)?.toInt();
    _datK(() {
      _tv = {..._tv, ...t};
      if (ms != null && ms > 0) {
        _ms = ms;
        _i = cauDangNoi(_ds, _msPd);
      }
    });
  }

  void _ngatTv() {
    HopDen.thaoTac('Ngắt TV ở ${gioPhut(_ms)}');
    _hoiTvT?.cancel();
    ThuVienApi.ngatTv();
    _datK(() => _tv = const {});
    _khung.tuaToi(_ms);
    _them?.chay(true);
  }

  /// Lớp phủ trên khung video khi đang phát trên TV (tên TV hiện ở dòng giờ, không đè nút).
  Widget _lopTv() => const Positioned.fill(child: IgnorePointer(child: ColoredBox(key: Key('lopTv'), color: Color(0xFF0D0D10))));

  /// Dòng giờ dưới trái: đang phát trên TV thì thêm tên TV phía trước.
  String get _truocGio => _tvDang ? '${_tv['ten'] ?? ''}  ·  ' : '';

  // ---------- P5: giải mã, HDR (trong bánh răng) ----------
  List<Widget> _phanGiaiMa(Widget Function(IconData, String) tieuDe, Widget Function(String, bool, VoidCallback, String) chip) {
    if (_ManHinhPhatState._khaNang.isEmpty) {
      ThuVienApi.khaNang().then((k) => _datK(() => _ManHinhPhatState._khaNang = k));
    }
    final k = _ManHinhPhatState._khaNang;
    Widget the(String ten, bool co) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: MauK.the2, borderRadius: BorderRadius.circular(8)),
          child: Text(ten, style: TextStyle(fontSize: 13, color: co ? MauK.tienDo : MauK.mo, decoration: co ? null : TextDecoration.lineThrough, decorationColor: MauK.mo)),
        );
    return [
      tieuDe(Icons.memory, Chu.giaiMa),
      Padding(
        padding: const EdgeInsets.fromLTRB(58, 0, 16, 4),
        child: Wrap(spacing: 8, runSpacing: 4, children: [
          for (final (ma, chu) in const [('tu', Chu.kTuDong), ('cung', Chu.phanCung), ('mem', Chu.phanMem)]) chip(chu, _pp.giaiMa == ma, () => _pp.datGiaiMa(ma), 'giaiMa_$ma'),
        ]),
      ),
      SwitchListTile(
        key: const Key('ccHdr'),
        secondary: const Icon(Icons.hdr_on_outlined),
        title: const Text(Chu.uuTienHdr),
        value: _pp.uuTienHdr,
        onChanged: (b) => _pp.datUuTienHdr(b),
      ),
      if (k.isNotEmpty)
        Padding(
          key: const Key('khaNangMay'),
          padding: const EdgeInsets.fromLTRB(58, 0, 16, 10),
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            the('HDR10', k['hdr10'] == true),
            the('HLG', k['hlg'] == true),
            the('HDR10+', k['hdr10p'] == true),
            the('Dolby Vision', k['dv'] == true && k['dvGiai'] == true),
            the('Dolby Atmos', k['atmos'] == true),
            the('Dolby', k['dolby'] == true || k['dolbyMem'] == true), // 1.9.1: FFmpeg giải khi máy không có
            the('TrueHD', k['truehd'] == true),
            the('DTS', k['dts'] == true || k['dtsMem'] == true),
          ]),
        ),
    ];
  }

  // ---------- Chuyển vào Riêng tư (file trong máy) ----------
  bool get _coTheChuyenRieng {
    final u = ThuVienApi.uriCua[_pd.id] ?? '';
    return _laTep && u.startsWith('content://media/');
  }

  void _chuyenRieng() {
    final u = ThuVienApi.uriCua[_pd.id];
    if (u == null) return;
    HopDen.thaoTac('Bấm Chuyển vào Riêng tư');
    _them?.chay(false);
    chuyenVaoRiengTu(context, uri: u, ten: _video.ten, dich: widget.dich);
  }
}
