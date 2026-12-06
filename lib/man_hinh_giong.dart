// THƯ VIỆN GIỌNG ĐỌC: chọn máy đọc (máy / Gemini / ElevenLabs), nghe thử từng giọng với cảm xúc, gán giọng nữ / nam.
import 'package:flutter/material.dart';
import 'cai_dat_giong.dart';
import 'cau_hinh.dart';
import 'chu.dart';
import 'dong_co.dart';
import 'hop_den.dart';

/// Một giọng trong danh sách hiển thị.
class GiongHienThi {
  final String id, ten, moTa, gioiTinh;
  const GiongHienThi(this.id, this.ten, this.moTa, [this.gioiTinh = '']);
}

class ManHinhGiong extends StatefulWidget {
  final CaiDatGiong caiDat;
  final String ngonNgu;
  final double tocDo;
  const ManHinhGiong({super.key, required this.caiDat, required this.ngonNgu, required this.tocDo});
  @override
  State<ManHinhGiong> createState() => _ManHinhGiongState();
}

class _ManHinhGiongState extends State<ManHinhGiong> {
  late final CaiDatGiong c = widget.caiDat;
  late final _khoaEleven = TextEditingController(text: c.khoaEleven);
  late final _khoaGemini = TextEditingController(text: c.khoaGemini);
  List<GiongHienThi> _ds = [];
  bool _dangTai = false;
  String _thongBao = '';
  String _camXuc = 'vui';
  String? _dangNghe;

  @override
  void initState() {
    super.initState();
    _napDs();
  }

  @override
  void dispose() {
    _khoaEleven.dispose();
    _khoaGemini.dispose();
    super.dispose();
  }

  Future<void> _luu() async {
    c.khoaEleven = _khoaEleven.text;
    c.khoaGemini = _khoaGemini.text;
    await c.luu();
  }

  Future<void> _napDs() async {
    setState(() {
      _ds = [];
      _thongBao = '';
    });
    if (c.may == 'gemini') {
      setState(() => _ds = [
            for (final g in kGiongGemini)
              GiongHienThi(g.ten, g.ten, '${g.gioiTinh == 'nu' ? 'Nữ' : 'Nam'} · ${g.tinhCach}', g.gioiTinh)
          ]);
      return;
    }
    if (c.may == 'eleven' && _khoaEleven.text.trim().isEmpty) return;
    setState(() => _dangTai = true);
    if (c.may == 'heThong') {
      final ds = await DongCo.dsGiongMay(widget.ngonNgu);
      if (!mounted) return;
      var i = 0;
      setState(() => _ds = [
            const GiongHienThi('', Chu.macDinh, ''),
            for (final g in ds)
              GiongHienThi(g.ten, 'Giọng ${++i}', [
                g.mang ? Chu.canMang : Chu.offline,
                if (g.thieu) Chu.chuaTai,
                g.ten,
              ].join(' · ')),
          ]);
    } else {
      await _luu();
      final r = await DongCo.dsGiongEleven(_khoaEleven.text.trim());
      if (!mounted) return;
      setState(() {
        _thongBao = r.loi;
        _ds = [
          for (final g in r.ds)
            GiongHienThi(g['id']!, g['ten']!,
                [if (g['gioiTinh'] == 'nu') 'Nữ' else if (g['gioiTinh'] == 'nam') 'Nam', g['moTa'] ?? ''].where((x) => x.isNotEmpty).join(' · '),
                g['gioiTinh'] ?? ''),
        ];
        // Chưa chọn giọng nào → tự gán giọng nữ / nam đầu tiên
        if (c.giongNu.isEmpty) c.nu['eleven'] = _ds.firstWhere((g) => g.gioiTinh == 'nu', orElse: () => _ds.isEmpty ? const GiongHienThi('', '', '') : _ds.first).id;
        if (c.giongNam.isEmpty) c.nam['eleven'] = _ds.firstWhere((g) => g.gioiTinh == 'nam', orElse: () => const GiongHienThi('', '', '')).id;
      });
      await _luu();
    }
    if (mounted) setState(() => _dangTai = false);
  }

  Future<void> _ngheThu(GiongHienThi g) async {
    await _luu();
    if (!mounted) return;
    setState(() => _dangNghe = g.id);
    final r = await DongCo.ngheThuGiong(c, g.id, widget.ngonNgu, _camXuc, kCauThuGiong[_camXuc]!.cau, widget.tocDo);
    if (!mounted) return;
    setState(() => _dangNghe = null);
    if (r != 'ok') {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(r == 'thieuGiong' ? Chu.thieuGiong : r), duration: const Duration(seconds: 6)));
    }
  }

  void _gan(GiongHienThi g, bool nu) {
    HopDen.thaoTac('Gán ${nu ? 'giọng nữ' : 'giọng nam'} = ${g.id.isEmpty ? 'mặc định' : g.id}');
    setState(() => (nu ? c.nu : c.nam)[c.may] = g.id);
    _luu();
  }

  Widget _dong(GiongHienThi g) {
    final laNu = c.giongNu == g.id, laNam = c.giongNam == g.id;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(g.ten, style: Theme.of(context).textTheme.titleSmall),
              if (g.moTa.isNotEmpty) Text(g.moTa, style: Theme.of(context).textTheme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, children: [
                FilterChip(key: Key('nu_${g.id}'), label: const Text(Chu.giongNu), selected: laNu, onSelected: (_) => _gan(g, true)),
                if (c.tuDoiGiong) FilterChip(key: Key('nam_${g.id}'), label: const Text(Chu.giongNam), selected: laNam, onSelected: (_) => _gan(g, false)),
              ]),
            ]),
          ),
          IconButton(
            key: Key('ngheThu_${g.id}'),
            tooltip: Chu.ngheThu,
            icon: _dangNghe == g.id
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.play_circle_outline),
            onPressed: _dangNghe != null ? null : () => _ngheThu(g),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (_, __) => _luu(),
      child: Scaffold(
        appBar: AppBar(title: const Text(Chu.thuVienGiong)),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(KichThuoc.le),
            children: [
              DropdownButtonFormField<String>(
                key: const Key('chonMayDoc'),
                initialValue: c.may,
                isExpanded: true,
                decoration: const InputDecoration(labelText: Chu.mayDoc, border: OutlineInputBorder()),
                items: [for (final e in kMayDoc.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
                onChanged: (v) async {
                  if (v == null) return;
                  HopDen.thaoTac('Chọn máy đọc $v');
                  setState(() => c.may = v);
                  await _luu();
                  _napDs();
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(Chu.nguDieu),
                subtitle: const Text(Chu.nguDieuMoTa),
                value: c.nguDieu,
                onChanged: (v) {
                  setState(() => c.nguDieu = v);
                  _luu();
                },
              ),
              SwitchListTile(
                key: const Key('congTacTuDoi'),
                contentPadding: EdgeInsets.zero,
                title: const Text(Chu.tuDoiGiong),
                subtitle: const Text(Chu.tuDoiGiongMoTa),
                value: c.tuDoiGiong,
                onChanged: (v) {
                  setState(() => c.tuDoiGiong = v);
                  _luu();
                },
              ),
              if (c.may == 'eleven') ...[
                TextField(
                  key: const Key('oKhoaEleven'),
                  controller: _khoaEleven,
                  obscureText: true,
                  autocorrect: false,
                  decoration: const InputDecoration(labelText: Chu.khoaEleven, border: OutlineInputBorder()),
                  onChanged: (_) => _luu(),
                ),
                Wrap(spacing: 8, children: [
                  TextButton.icon(
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: const Text('${Chu.layKhoa} (miễn phí)'),
                    onPressed: () => DongCo.moLink('https://elevenlabs.io/app/settings/api-keys'),
                  ),
                  OutlinedButton(key: const Key('nutTaiGiong'), onPressed: _dangTai ? null : _napDs, child: const Text(Chu.taiDsGiong)),
                ]),
              ],
              if (c.may == 'gemini') ...[
                TextField(
                  key: const Key('oKhoaGemini'),
                  controller: _khoaGemini,
                  obscureText: true,
                  autocorrect: false,
                  decoration: const InputDecoration(labelText: Chu.khoaGemini, border: OutlineInputBorder()),
                  onChanged: (_) => _luu(),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: const Text('${Chu.layKhoa} (miễn phí)'),
                  onPressed: () => DongCo.moLink('https://aistudio.google.com/apikey'),
                ),
              ],
              if (c.may == 'heThong')
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    icon: const Icon(Icons.download_outlined),
                    label: const Text(Chu.caiThemGiong),
                    onPressed: DongCo.caiGiongDoc,
                  ),
                ),
              const SizedBox(height: KichThuoc.khe),
              Text(Chu.camXucThu, style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final e in kCauThuGiong.entries)
                  ChoiceChip(label: Text(e.value.ten), selected: _camXuc == e.key, onSelected: (_) => setState(() => _camXuc = e.key)),
              ]),
              const SizedBox(height: KichThuoc.khe),
              if (_thongBao.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_thongBao, style: TextStyle(color: Mau.chuLoi(context)))),
              if (_dangTai) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
              for (final g in _ds) _dong(g),
              const SizedBox(height: KichThuoc.khe),
              Text(Chu.giongGhiChu, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
