// MÀN HÌNH CỔNG NỐI AI: chọn nhà cung cấp (miễn phí / trả phí), nhập khoá, chọn mô hình, thử dịch.
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cai_dat_ai.dart';
import 'cai_dat_phien_dich.dart';
import 'cau_hinh.dart';
import 'dich_bai.dart' show dungChoDichBai;
import 'chu.dart';
import 'dong_co.dart';
import 'hop_den.dart';
import 'hop_den_sheet.dart';
import 'kho_khoa.dart';

class ManHinhAi extends StatefulWidget {
  final CaiDatAi caiDat;
  final String goc, dich;
  const ManHinhAi({super.key, required this.caiDat, required this.goc, required this.dich});
  @override
  State<ManHinhAi> createState() => _ManHinhAiState();
}

class _ManHinhAiState extends State<ManHinhAi> {
  late final CaiDatAi c = widget.caiDat;
  late final _khoa = TextEditingController(text: c.khoa);
  late final _model = TextEditingController(text: c.model);
  late final _url = TextEditingController(text: c.urlTuNhap);
  bool _anKhoa = true;
  bool _dangThu = false;
  bool _dangLay = false;
  String _ketQua = '';
  bool _ketQuaOk = false;
  bool? _dichBai; // nhà đang chọn có dùng cho Dịch cả bài không (1.6.4)
  // 1.7.3.3: danh sách AI cùng dịch (AI1 thấy hết nhà đã có khoá + đang bật hay tắt;
  //  AI2 chạm một nhà → sửa ở phần dưới; AI3 Thêm AI → chọn nhà chưa có khoá; AI4 tắt công tắc = bớt AI)
  List<({NhaCungCapAi n, bool bat})> _dsAi = const [];
  final _khoaO = GlobalKey();

  @override
  void initState() {
    super.initState();
    _napDichBai();
    _napDs();
  }

  Future<void> _napDs() async {
    try {
      final p = await SharedPreferences.getInstance();
      final kk = await KhoKhoa.docHet(p);
      final ds = [
        for (final n in kNhaCungCapAi)
          if ((kk['aiKhoa_${n.id}'] ?? '').trim().isNotEmpty || (n.id == c.nhaCC && _khoa.text.trim().isNotEmpty)) (n: n, bat: dungChoDichBai(p, n))
      ];
      if (mounted) setState(() => _dsAi = ds);
    } catch (e) {
      HopDen.loi('Đọc danh sách AI: $e');
    }
  }

  Future<void> _batTat(NhaCungCapAi n, bool v) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('dichBai_${n.id}', v);
    HopDen.thaoTac('${v ? 'Bật' : 'Tắt'} ${n.id} cho Dịch cả bài (danh sách)');
    if (n.id == c.nhaCC && mounted) setState(() => _dichBai = v);
    await _napDs();
  }

  Future<void> _themAi() async {
    final co = {for (final x in _dsAi) x.n.id};
    final con = [for (final n in kNhaCungCapAi) if (!co.contains(n.id)) n]..sort((a, b) => (b.mienPhi ? 1 : 0) - (a.mienPhi ? 1 : 0));
    HopDen.thaoTac('Mở Thêm AI');
    final chon = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => KhungDuoi(
        tieuDe: Chu.themAi,
        noiDung: ListView(shrinkWrap: true, children: [
          for (final n in con)
            ListTile(
              key: Key('themAi_${n.id}'),
              title: Text(n.ten),
              subtitle: Text(n.id == 'tuychinh' ? Chu.diaChi : (n.mienPhi ? Chu.mienPhi : Chu.traPhi)),
              onTap: () => Navigator.pop(ctx, n.id),
            ),
        ]),
        nut: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text(Chu.dong))],
      ),
    );
    if (chon == null) return;
    await _doiNha(chon);
    final o = _khoaO.currentContext;
    if (o != null && o.mounted) Scrollable.ensureVisible(o, alignment: 0.2, duration: const Duration(milliseconds: 250));
  }

  Widget _khoiDsAi() {
    final bat = _dsAi.where((x) => x.bat).toList();
    return Card(
      key: const Key('dsAiCung'),
      margin: const EdgeInsets.only(bottom: KichThuoc.khe),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(Chu.aiCungDich, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
              bat.isEmpty ? Chu.chuaCoAiBat : '${bat.length} AI ${Chu.dangCungDich}: ${bat.map((x) => x.n.ten.split(RegExp(r' [–(]')).first).join(', ')}. ${Chu.hetLuotChuyen}',
              key: const Key('tomTatAi'),
              style: Theme.of(context).textTheme.bodySmall),
          for (final x in _dsAi)
            ListTile(
              key: Key('dongAi_${x.n.id}'),
              contentPadding: const EdgeInsets.only(left: 4),
              dense: true,
              selected: x.n.id == c.nhaCC,
              leading: Icon(x.bat ? Icons.check_circle : Icons.pause_circle_outline, color: x.bat ? Mau.chuOk(context) : null),
              title: Text(x.n.ten, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(x.n.id == c.nhaCC ? Chu.dangSuaBenDuoi : (x.bat ? Chu.daCoKhoaDangBat : Chu.daCoKhoaDangTat)),
              trailing: Switch(key: Key('batAi_${x.n.id}'), value: x.bat, onChanged: (v) => _batTat(x.n, v)),
              onTap: x.n.id == c.nhaCC ? null : () => _doiNha(x.n.id),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(key: const Key('nutThemAi'), onPressed: _themAi, icon: const Icon(Icons.add), label: const Text(Chu.themAi)),
          ),
        ]),
      ),
    );
  }

  Future<void> _napDichBai() async {
    final p = await SharedPreferences.getInstance();
    if (mounted) setState(() => _dichBai = dungChoDichBai(p, c.ncc));
  }

  Future<void> _doiDichBai(bool v) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('dichBai_${c.nhaCC}', v);
    HopDen.thaoTac('${v ? 'Bật' : 'Tắt'} ${c.nhaCC} cho Dịch cả bài');
    if (mounted) setState(() => _dichBai = v);
    await _napDs();
  }

  @override
  void dispose() {
    _khoa.dispose();
    _model.dispose();
    _url.dispose();
    super.dispose();
  }

  Future<void> _luu() async {
    c.khoa = _khoa.text;
    c.model = _model.text;
    c.urlTuNhap = _url.text;
    await c.luu();
  }

  Future<void> _doiNha(String id) async {
    await _luu();
    await c.doiNha(id);
    HopDen.thaoTac('Chọn nhà AI $id');
    if (!mounted) return;
    setState(() {
      _khoa.text = c.khoa;
      _model.text = c.model;
      _ketQua = '';
    });
    await c.luu();
    await _napDichBai();
    await _napDs();
  }

  Future<void> _thu() async {
    await _luu();
    if (!mounted) return;
    setState(() {
      _dangThu = true;
      _ketQua = '';
    });
    final pd = await CaiDatPhienDich.doc();
    final r = await DongCo.thuPhienDich(c, pd, Chu.cauThuDai, widget.dich);
    if (!mounted) return;
    _napDs();
    if (r.moHinhMoi != null) {
      _model.text = r.moHinhMoi!;
      await _luu();
    }
    setState(() {
      _dangThu = false;
      _ketQuaOk = r.ok;
      _ketQua = [
        if (r.moHinhMoi != null) '${Chu.daDoiMoHinh} ${r.moHinhMoi}.',
        r.ok
            ? '${Chu.cauThuDai}\n→ ${r.kq}${r.conLai.isNotEmpty ? '\n${Chu.conLai}: "${r.conLai}"' : ''}\n(${r.ms} ms${r.camXuc.isNotEmpty ? ' · cảm xúc: ${r.camXuc}' : ''})'
            : r.kq,
        if (r.ok && kMoHinhNho.hasMatch(c.modelDung)) '⚠ ${c.modelDung}: ${Chu.moHinhNho}.',
      ].join('\n');
    });
  }

  Future<void> _layDs() async {
    await _luu();
    if (!mounted) return;
    setState(() => _dangLay = true);
    final r = await DongCo.dsMoHinhAi(c);
    if (!mounted) return;
    setState(() => _dangLay = false);
    if (r.loi.isNotEmpty || r.ds.isEmpty) {
      setState(() {
        _ketQuaOk = false;
        _ketQua = r.loi.isNotEmpty ? r.loi : 'Không có mô hình nào';
      });
      return;
    }
    final chon = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => KhungDuoi(
        tieuDe: Chu.chonMoHinh,
        noiDung: ListView(
          shrinkWrap: true,
          children: [
            for (final (i, m) in r.ds.indexed)
              ListTile(
                title: Text(m),
                subtitle: kMoHinhNho.hasMatch(m) ? Text('⚠ ${Chu.moHinhNho}', style: TextStyle(color: Mau.chuLoi(context))) : (i < 3 ? const Text('⭐ ${Chu.nenDung}') : null),
                onTap: () => Navigator.pop(ctx, m),
              )
          ],
        ),
        nut: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text(Chu.dong))],
      ),
    );
    if (chon != null) {
      setState(() => _model.text = chon);
      await _luu();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ncc = c.ncc;
    return PopScope(
      onPopInvokedWithResult: (_, __) => _luu(),
      child: Scaffold(
        appBar: AppBar(title: const Text(Chu.congAi)),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(KichThuoc.le),
            children: [
              _khoiDsAi(),
              KeyedSubtree(
                key: ValueKey('nha_${c.nhaCC}'), // đổi nhà từ danh sách trên → ô chọn dựng lại, hiện đúng nhà
                child: DropdownButtonFormField<String>(
                key: const Key('chonNhaAi'),
                initialValue: c.nhaCC,
                isExpanded: true,
                decoration: const InputDecoration(labelText: Chu.nhaCungCap, border: OutlineInputBorder()),
                items: [
                  for (final n in kNhaCungCapAi)
                    DropdownMenuItem(
                      value: n.id,
                      child: Text('${n.id == 'tuychinh' ? '' : (n.mienPhi ? '${Chu.mienPhi} · ' : '${Chu.traPhi} · ')}${n.ten}',
                          overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => v == null ? null : _doiNha(v),
              )),
              const SizedBox(height: KichThuoc.khe),
              if (c.nhaCC == 'tuychinh') ...[
                TextField(
                  key: const Key('oUrl'),
                  controller: _url,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(labelText: Chu.diaChi, border: OutlineInputBorder()),
                  onChanged: (_) => _luu(),
                ),
                const SizedBox(height: KichThuoc.khe),
              ],
              TextField(
                key: const Key('oKhoa'),
                onEditingComplete: () {
                  _luu().then((_) => _napDs());
                  FocusScope.of(context).unfocus();
                },
                onTapOutside: (_) => _luu().then((_) => _napDs()),
                controller: _khoa,
                obscureText: _anKhoa,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: Chu.khoa,
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(_anKhoa ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => _anKhoa = !_anKhoa),
                  ),
                ),
                onChanged: (_) => _luu(),
              ),
              SizedBox(key: _khoaO, height: 0),
              if (ncc.linkKhoa.isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: Text('${Chu.layKhoa}${ncc.mienPhi ? ' (${Chu.mienPhi.toLowerCase()})' : ''}'),
                    onPressed: () => DongCo.moLink(ncc.linkKhoa),
                  ),
                ),
              const SizedBox(height: KichThuoc.khe),
              Row(children: [
                Expanded(
                  child: TextField(
                    key: const Key('oModel'),
                    controller: _model,
                    autocorrect: false,
                    decoration: InputDecoration(labelText: Chu.moHinhAi, hintText: ncc.model, border: const OutlineInputBorder()),
                    onChanged: (_) => _luu(),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  key: const Key('nutDanhSach'),
                  onPressed: _dangLay ? null : _layDs,
                  child: Text(_dangLay ? '…' : Chu.danhSach),
                ),
              ]),
              if (_dichBai != null) ...[
                const SizedBox(height: KichThuoc.khe / 2),
                SwitchListTile(
                  key: const Key('batDichBai'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text(Chu.dungChoDichBai),
                  subtitle: Text(c.nhaCC == 'mistral' ? Chu.ghiChuMistral : (ncc.mienPhi ? Chu.dungChoDichBaiPhu : Chu.ghiChuTraPhi)),
                  value: _dichBai!,
                  onChanged: _doiDichBai,
                ),
              ],
              const SizedBox(height: KichThuoc.khe),
              FilledButton.icon(
                key: const Key('nutThuAi'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: _dangThu ? null : _thu,
                icon: const Icon(Icons.translate),
                label: Text(_dangThu ? '…' : Chu.thuDich),
              ),
              if (_ketQua.isNotEmpty) ...[
                const SizedBox(height: KichThuoc.khe),
                Text(_ketQua, style: TextStyle(color: _ketQuaOk ? Mau.chuOk(context) : Mau.chuLoi(context))),
              ],
              const SizedBox(height: KichThuoc.khe * 1.5),
              Text(Chu.aiGhiChu, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
