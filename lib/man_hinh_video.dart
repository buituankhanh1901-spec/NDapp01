// MÀN HÌNH VIDEO YOUTUBE: nhận link → lấy phụ đề có sẵn kèm mốc giờ (1.6.0) → bấm Dịch cả bài (1.6.2) → danh sách song ngữ.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'cau_hinh.dart';
import 'chu.dart';
import 'dich_bai.dart';
import 'dong_co.dart';
import 'hop_den.dart';
import 'hop_den_sheet.dart';
import 'man_hinh_phat.dart';
import 'trinh_phat.dart';

/// mm:ss hoặc h:mm:ss
String gioPhut(int ms) {
  final s = ms ~/ 1000, h = s ~/ 3600, m = s ~/ 60 % 60, g = s % 60;
  String hai(int x) => x.toString().padLeft(2, '0');
  return h > 0 ? '$h:${hai(m)}:${hai(g)}' : '${hai(m)}:${hai(g)}';
}

class ManHinhVideo extends StatefulWidget {
  final String goc;
  final String dich;
  final String? link;
  final TaoKhungPhat? taoKhung; // bài kiểm tra thay bằng khung giả
  const ManHinhVideo({super.key, required this.goc, this.dich = 'vi', this.link, this.taoKhung});
  @override
  State<ManHinhVideo> createState() => _ManHinhVideoState();
}

class _ManHinhVideoState extends State<ManHinhVideo> {
  final _o = TextEditingController();
  bool _dangLay = false;
  PhuDeVideo? _kq;
  bool? _coKhoaAi; // null = chưa kiểm
  final _db = DichBai.ban;

  @override
  void initState() {
    super.initState();
    _db.addListener(_doiDich);
    if (widget.link != null && widget.link!.trim().isNotEmpty) {
      _o.text = widget.link!.trim();
      WidgetsBinding.instance.addPostFrameCallback((_) => _lay());
    }
  }

  @override
  void dispose() {
    _db.removeListener(_doiDich);
    _o.dispose();
    super.dispose();
  }

  Future<void> _dan() async {
    final d = await Clipboard.getData(Clipboard.kTextPlain);
    if (d?.text != null && mounted) setState(() => _o.text = d!.text!.trim());
    HopDen.thaoTac('Dán link (${_o.text.length} ký tự)');
  }

  Future<void> _lay() async {
    if (_dangLay || _o.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _dangLay = true;
      _kq = null;
    });
    final r = await DongCo.layPhuDeYoutube(_o.text.trim(), widget.goc);
    if (mounted) {
      setState(() {
        _dangLay = false;
        _kq = r;
      });
    }
    if (r.loi.isEmpty) {
      await _db.nap(r.id, r.ma.isEmpty ? widget.goc : r.ma, widget.dich);
      final co = (await dsLanDichBai()).isNotEmpty;
      if (mounted) setState(() => _coKhoaAi = co);
    }
  }

  void _doiDich() {
    if (mounted) setState(() {});
  }

  Future<void> _dichBai() async {
    final k = _kq;
    if (k == null || k.loi.isNotEmpty) return;
    await _db.batDau(k, widget.dich);
  }

  /// Nút Dịch cả bài / tiến độ / đã xong (1.6.2).
  Widget _khuDich(PhuDeVideo k) {
    final t = Theme.of(context).textTheme;
    final b = _db.cua(k.id);
    final td = _db.tienDo;
    if (_db.dangDich(k.id)) {
      final docLuot = td.giaiDoan == 'docLuot';
      final dong = td.dong;
      return Column(key: const Key('khuDangDich'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LinearProgressIndicator(value: docLuot || td.tong == 0 ? null : td.xong / td.tong, minHeight: 6, borderRadius: BorderRadius.circular(3)),
        Row(children: [
          Expanded(child: Text(dong, key: const Key('dongTienDo'), style: t.bodyMedium)),
          TextButton(key: const Key('nutDungDich'), onPressed: _db.dung, child: const Text(Chu.dungDich)),
        ]),
      ]);
    }
    if (b != null && b.hoanTat) {
      return Row(key: const Key('daDichXong'), children: [
        Icon(Icons.check_circle, size: 20, color: Mau.chuOk(context)),
        const SizedBox(width: 8),
        Expanded(child: Text('${Chu.daDichXong} ${b.cau.length} ${Chu.cau}', style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
      ]);
    }
    final daCo = b != null && b.xong > 0;
    final loi = _db.loi;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      FilledButton.icon(
        key: const Key('nutDichBai'),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        onPressed: _dichBai,
        icon: const Icon(Icons.translate),
        label: Text(daCo ? '${Chu.dichTiep} (${b.xong}/${b.cau.length})' : Chu.dichCaBai),
      ),
      if (loi.isNotEmpty) ...[
        const SizedBox(height: 6),
        Text(Chu.loiDichBai[loi] ?? Chu.loiDichBai['loi']!, key: const Key('loiDichBai'), style: TextStyle(color: Mau.chuLoi(context))),
      ],
      if (_coKhoaAi == false) ...[
        const SizedBox(height: 6),
        Text(Chu.khongCoKhoaAi, key: const Key('ghiChuKhongKhoa'), style: t.bodySmall),
      ],
    ]);
  }

  void _moPhat(int batDauMs) {
    final k = _kq;
    if (k == null || k.loi.isNotEmpty) return;
    HopDen.thaoTac('Xem trong app từ ${gioPhut(batDauMs)}');
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ManHinhPhat(pd: k, batDauMs: batDauMs, dich: widget.dich, goc: widget.goc, taoKhung: widget.taoKhung)));
  }

  String _tenTieng(String ma) {
    final goc = ma.split('-').first;
    for (final n in kNgonNguGoc) {
      if (n.ma == goc) return n.ten;
    }
    return kNgonNguDich[goc] ?? ma;
  }

  Widget _tomTat(PhuDeVideo k) {
    final t = Theme.of(context).textTheme;
    final dong = [
      _tenTieng(k.ma),
      k.tuDong ? Chu.phuDeTuDong : Chu.phuDeNguoiLam,
      '${k.doan.length} ${Chu.doan}',
      gioPhut(k.daiMs),
      k.tuBoNho ? Chu.tuBoNho : '${(k.ms / 1000).toStringAsFixed(1).replaceAll('.', ',')} giây',
    ].join(' · ');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(dong, key: const Key('tomTatPhuDe'), style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
      if (k.cacRanh.length > 1) ...[
        const SizedBox(height: 4),
        Text('${Chu.cacTieng}: ${k.cacRanh.join(', ')}', maxLines: 2, overflow: TextOverflow.ellipsis, style: t.bodySmall),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final k = _kq;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text(Chu.manVideo),
        actions: [
          if (kHopDen) IconButton(tooltip: Chu.hopDen, icon: const Icon(Icons.bug_report_outlined), onPressed: () => moHopDen(context)),
        ],
      ),
      body: SafeArea(
        // cuộn chung cả phần trên lẫn danh sách: bàn phím mở trên máy nhỏ không bị tràn
        child: CustomScrollView(
          key: const Key('dsPhuDe'),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(KichThuoc.le, KichThuoc.le, KichThuoc.le, 8),
              sliver: SliverToBoxAdapter(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  TextField(
                    key: const Key('oLink'),
                    controller: _o,
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.go,
                    onSubmitted: (_) => _lay(),
                    decoration: InputDecoration(
                      labelText: Chu.oLink,
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(key: const Key('nutDan'), tooltip: Chu.dan, icon: const Icon(Icons.content_paste), onPressed: _dan),
                    ),
                  ),
                  const SizedBox(height: KichThuoc.khe),
                  FilledButton.icon(
                    key: const Key('nutLayPhuDe'),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: _dangLay ? null : _lay,
                    icon: _dangLay
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.subtitles_outlined),
                    label: Text(_dangLay ? Chu.dangLay : Chu.layPhuDe),
                  ),
                  const SizedBox(height: KichThuoc.khe),
                  if (k != null && k.loi.isNotEmpty)
                    Text(Chu.loiPhuDe[k.loi] ?? Chu.loiPhuDe['khongDocDuoc']!, key: const Key('loiPhuDe'), style: TextStyle(color: Mau.chuLoi(context)))
                  else if (k != null) ...[
                    _khuDich(k),
                    const SizedBox(height: KichThuoc.khe),
                    FilledButton.tonalIcon(
                      key: const Key('nutXemTrongApp'),
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      onPressed: () => _moPhat(0),
                      icon: const Icon(Icons.play_circle_outline),
                      label: const Text(Chu.xemTrongApp),
                    ),
                    const SizedBox(height: KichThuoc.khe),
                    _tomTat(k),
                    const SizedBox(height: 8),
                    const Divider(height: 1),
                  ] else
                    Text(Chu.theVideoMoTa, style: t.bodySmall), // 1.9.11: bỏ chữ nhỏ giải thích (nút, thanh kéo, biểu tượng đã đủ hiểu)
                ]),
              ),
            ),
            if (k != null && k.loi.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(KichThuoc.le, 0, KichThuoc.le, KichThuoc.le),
                sliver: SliverList.builder(
                  key: const Key('dongPhuDe'),
                  itemCount: (_db.cua(k.id)?.cau ?? k.doan).length,
                  itemBuilder: (_, i) {
                    final b = _db.cua(k.id);
                    final d = (b?.cau ?? k.doan)[i];
                    final vi = b == null ? '' : b.vi[i];
                    return InkWell(
                      onTap: () => _moPhat(d.bd),
                      child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(
                          width: 64,
                          child: Text(gioPhut(d.bd), style: t.bodySmall?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                        ),
                        Expanded(
                          child: vi.isEmpty
                              ? Text(d.chu, style: t.bodyMedium)
                              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(vi, style: t.bodyMedium),
                                  const SizedBox(height: 2),
                                  Text(d.chu, style: t.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                                ]),
                        ),
                      ]),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
