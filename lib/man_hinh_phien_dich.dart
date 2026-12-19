// MÀN HÌNH PHIÊN DỊCH VIÊN: nghe bằng gì (Whisper/Vosk), khoá Groq, thể loại, xưng hô, từ điển riêng, xem skill.
import 'package:flutter/material.dart';
import 'bao_nhe.dart';
import 'cai_dat_phien_dich.dart';
import 'cau_hinh.dart';
import 'chu.dart';
import 'dong_co.dart';
import 'hop_den.dart';
import 'hop_den_sheet.dart';

class ManHinhPhienDich extends StatefulWidget {
  final CaiDatPhienDich caiDat;
  final String goc;
  final String dich;
  const ManHinhPhienDich({super.key, required this.caiDat, this.goc = 'en', this.dich = 'vi'});
  @override
  State<ManHinhPhienDich> createState() => _ManHinhPhienDichState();
}

class _ManHinhPhienDichState extends State<ManHinhPhienDich> {
  late final CaiDatPhienDich c = widget.caiDat;
  late final _khoa = TextEditingController(text: c.khoaGroq);
  late final _tuDien = TextEditingController(text: c.tuDien);
  bool _anKhoa = true;
  bool _dangThu = false;
  String _ketQua = '';
  bool _ok = false;

  @override
  void dispose() {
    _khoa.dispose();
    _tuDien.dispose();
    super.dispose();
  }

  Future<void> _luu() async {
    c.khoaGroq = _khoa.text;
    c.tuDien = _tuDien.text;
    await c.luu();
  }

  Future<void> _thuKhoa() async {
    await _luu();
    if (!mounted) return;
    setState(() {
      _dangThu = true;
      _ketQua = '';
    });
    final r = await DongCo.thuWhisper(c.khoaGroq);
    if (!mounted) return;
    setState(() {
      _dangThu = false;
      _ok = r.ok;
      _ketQua = r.ok ? Chu.khoaGroqOk : r.loi;
    });
  }

  Future<void> _xemSkill() async {
    HopDen.thaoTac('Xem skill phiên dịch viên');
    final s = await CaiDatPhienDich.skill();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => KhungDuoi(
        tieuDe: Chu.phienDich,
        noiDung: SingleChildScrollView(child: SelectableText(s.replaceFirst(RegExp(r'^---[\s\S]*?---\s*'), ''), key: const Key('noiDungSkill'))),
        nut: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text(Chu.dong))],
      ),
    );
  }

  int _soMuc = 0;

  @override
  void initState() {
    super.initState();
    _demSo();
  }

  Future<void> _demSo() async {
    final l = await DongCo.soThuatNgu(widget.goc, widget.dich);
    if (mounted) setState(() => _soMuc = l.length);
  }

  Future<void> _moSo() async {
    HopDen.thaoTac('Mở sổ thuật ngữ');
    var ds = await DongCo.soThuatNgu(widget.goc, widget.dich);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, datLai) => KhungDuoi(
          tieuDe: '${Chu.soThuatNgu} (${ds.length})',
          noiDung: ds.isEmpty
              ? const Padding(padding: EdgeInsets.all(KichThuoc.le), child: Text(Chu.soTrong))
              : ListView(shrinkWrap: true, children: [
                  for (final m in ds)
                    ListTile(
                      key: Key('thuatNgu_${m.goc}'),
                      dense: true,
                      title: Text('${m.goc} = ${m.dich}'),
                      subtitle: Text('${m.lan} lần'),
                      trailing: IconButton(
                        key: Key('xoaThuatNgu_${m.goc}'),
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          await DongCo.xoaThuatNgu(widget.goc, widget.dich, muc: m.goc);
                          ds = await DongCo.soThuatNgu(widget.goc, widget.dich);
                          datLai(() {});
                        },
                      ),
                    ),
                ]),
          nut: [
            if (ds.isNotEmpty)
              TextButton(
                key: const Key('nutXoaHetThuatNgu'),
                onPressed: () async {
                  if (!await hoiChac(context, Chu.hoiXoaThuatNgu)) return; // 1.9.9 L2B-9
                  await DongCo.xoaThuatNgu(widget.goc, widget.dich);
                  ds = await DongCo.soThuatNgu(widget.goc, widget.dich);
                  datLai(() {});
                },
                child: const Text(Chu.xoaHet),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text(Chu.dong)),
          ],
        ),
      ),
    );
    _demSo();
  }

  Widget _chon(String khoa, String nhan, String giaTri, Map<String, String> ds, ValueChanged<String> doi) => DropdownButtonFormField<String>(
        key: Key(khoa),
        initialValue: giaTri,
        isExpanded: true,
        decoration: InputDecoration(labelText: nhan, border: const OutlineInputBorder()),
        items: [for (final e in ds.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
        onChanged: (v) {
          if (v == null) return;
          HopDen.thaoTac('$nhan = $v');
          setState(() => doi(v));
          _luu();
        },
      );

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (_, __) => _luu(),
      child: Scaffold(
        appBar: AppBar(title: const Text(Chu.phienDich)),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(KichThuoc.le),
            children: [
              _chon('chonNghe', Chu.ngheBang, c.nghe, kNgheBang, (v) => c.nghe = v),
              const SizedBox(height: KichThuoc.khe),
              TextField(
                key: const Key('oKhoaGroq'),
                controller: _khoa,
                obscureText: _anKhoa,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: Chu.khoaGroq,
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(_anKhoa ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => _anKhoa = !_anKhoa),
                  ),
                ),
                onChanged: (_) => _luu(),
              ),
              Wrap(spacing: 8, children: [
                TextButton.icon(
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: const Text(Chu.layKhoa),
                  onPressed: () => DongCo.moLink('https://console.groq.com/keys'),
                ),
                TextButton(key: const Key('nutThuGroq'), onPressed: _dangThu ? null : _thuKhoa, child: Text(_dangThu ? '…' : Chu.thuKhoaGroq)),
              ]),
              if (_ketQua.isNotEmpty) Text(_ketQua, style: TextStyle(color: _ok ? Mau.ok : Mau.loi)),
              const SizedBox(height: KichThuoc.khe),
              _chon('chonTheLoai', Chu.theLoai, c.theLoai, kTheLoai, (v) => c.theLoai = v),
              const SizedBox(height: KichThuoc.khe),
              _chon('chonXungHo', Chu.xungHo, c.xungHo, kXungHo, (v) => c.xungHo = v),
              const SizedBox(height: KichThuoc.khe),
              TextField(
                key: const Key('oTuDien'),
                controller: _tuDien,
                minLines: 3,
                maxLines: 8,
                decoration: const InputDecoration(labelText: Chu.tuDien, hintText: Chu.tuDienGoiY, border: OutlineInputBorder(), alignLabelWithHint: true),
                onChanged: (_) => _luu(),
              ),
              const SizedBox(height: KichThuoc.khe),
              SwitchListTile(
                key: const Key('batLuuSrt'),
                contentPadding: EdgeInsets.zero,
                title: const Text(Chu.luuSrt),
                subtitle: const Text(Chu.luuSrtGhiChu),
                value: c.luuSrt,
                onChanged: (v) {
                  HopDen.thaoTac('Lưu phụ đề = $v');
                  setState(() => c.luuSrt = v);
                  _luu();
                },
              ),
              ListTile(
                key: const Key('moSoThuatNgu'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.auto_stories_outlined),
                title: Text('${Chu.soThuatNgu} ($_soMuc)'),
                subtitle: const Text(Chu.soThuatNguGhiChu),
                trailing: const Icon(Icons.chevron_right),
                onTap: _moSo,
              ),
              const SizedBox(height: KichThuoc.khe),
              OutlinedButton.icon(
                key: const Key('nutXemSkill'),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: _xemSkill,
                icon: const Icon(Icons.menu_book_outlined),
                label: const Text(Chu.xemSkill),
              ),
              const SizedBox(height: KichThuoc.khe),
              Text(Chu.phienDichGhiChu, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
