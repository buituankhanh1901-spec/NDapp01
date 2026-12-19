// 1.9.0 THƯ VIỆN — màn Trong máy, Trong thư mục, Máy tính & ổ mạng, Riêng tư (mã PIN + vân tay), ô Thư viện ở Của tôi.
// Mẫu đã duyệt: https://claude.ai/artifact/C6MDLLGJy87WMjX6M71CpN. Bài kiểm tra: test/thu_vien_test.dart.
// LỖI DỰ KIẾN:
//  TL1 chưa có quyền đọc video → nút Cho phép; từ chối → vẫn ở màn, bấm lại được
//  TL2 máy chưa có video → báo trống, không màn trắng
//  TL3 ổ mạng sai mật khẩu / không kết nối → báo bằng lời, giữ ô nhập để sửa
//  TL4 mã PIN: lần đầu đặt (nhập 2 lần, phải khớp); sai 5 lần → chờ 30 giây; vân tay chỉ hiện khi máy có
//  TL5 rời màn Riêng tư → khoá lại
//  TL6 đang chép vào Riêng tư → thanh tiến độ mini, không cho mở lần nữa
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:shared_preferences/shared_preferences.dart';
import 'bao_nhe.dart';
import 'chu.dart';
import 'hop_den.dart';
import 'man_hinh_video.dart' show gioPhut;
import 'man_hinh_youtube.dart' show moVideoYt, chuDeToi;
import 'thu_vien.dart';
import 'trang_k.dart' show MauK, chuaCuoi;
import 'k_dich_vu.dart' show TaiVeK, MucTai;
import 'dong_co.dart';
import 'phien_phat.dart';
import 'youtube.dart';

/// Đỏ của lỗi / xoá, nhạt hơn MauK.doK một chút để chữ nhỏ đọc rõ trên nền thẻ (4,5:1).
const _doChu = Color(0xFFFF8A8D);

/// Mở một file bằng trình phát (mã tep_).
Future<void> moTep(BuildContext context, {required String id, required String ten, required String nhan, String anh = '', int ms = 0, String dich = 'vi'}) {
  HopDen.thaoTac('Mở file ($nhan)');
  return moVideoYt(context, VideoYt(id: id, ten: ten, kenh: nhan, anh: anh), goc: 'auto', dich: dich, ms: ms);
}

Widget _anhNho(String anh, {double rong = 132, String? goc}) => ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: rong,
        height: rong * 9 / 16,
        child: Stack(fit: StackFit.expand, children: [
          const ColoredBox(color: MauK.the2),
          if (anh.isNotEmpty) Image.network(anh, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          if (goc != null && goc.isNotEmpty)
            Positioned(
              right: 5,
              bottom: 5,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.8), borderRadius: BorderRadius.circular(4)),
                child: Text(goc, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white)),
              ),
            ),
        ]),
      ),
    );

Widget _dauMan(BuildContext context, String ten, {List<Widget> phai = const []}) => Padding(
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
      child: SizedBox(
        height: 56,
        child: Row(children: [
          IconButton(tooltip: Chu.quayLai, icon: const Icon(Icons.arrow_back_ios_new, size: 20), onPressed: () => Navigator.of(context).maybePop()),
          Expanded(child: Text(ten, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700))),
          ...phai,
        ]),
      ),
    );

Widget _dongTep(TepMay t, VoidCallback bam, {Widget? phai}) => InkWell(
      key: Key('tep_${t.id}'),
      onTap: bam,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _anhNho(t.anh, goc: t.ms > 0 ? gioPhut(t.ms) : null),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.ten, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5, height: 1.35, color: MauK.chu)),
              const SizedBox(height: 4),
              Text([if (t.kt > 0) coTep(t.kt), doNetTep(t.rong, t.cao)].where((s) => s.isNotEmpty).join(' · '), style: const TextStyle(fontSize: 12.5, color: MauK.phu)),
            ]),
          ),
          if (phai != null) phai,
        ]),
      ),
    );

/// Ô Thư viện ở đầu Của tôi.
class OThuVien extends StatefulWidget {
  final String dich;
  const OThuVien({super.key, this.dich = 'vi'});
  @override
  State<OThuVien> createState() => _OThuVienState();
}

class _OThuVienState extends State<OThuVien> {
  int? _soVideo;
  int _soMay = 0;
  int _soDrive = 0;

  @override
  void initState() {
    super.initState();
    _nap();
  }

  Future<void> _nap() async {
    final may = await ThuVienApi.dsMay();
    final dr = await ThuVienApi.dsNhan(Chu.googleDrive);
    int? so;
    if (await ThuVienApi.coQuyen()) so = (await ThuVienApi.thuMuc()).tong;
    if (mounted) setState(() => (_soMay = may.length, _soVideo = so, _soDrive = dr.length));
  }

  Future<void> _di(Widget man) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => Theme(data: chuDeToi(), child: man)));
    _nap();
  }

  Widget _o(String khoa, IconData ic, String ten, String phu, VoidCallback bam, {bool tim = false}) => Expanded(
        child: Material(
          color: MauK.the,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            key: Key(khoa),
            borderRadius: BorderRadius.circular(16),
            onTap: bam,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: MauK.the2, borderRadius: BorderRadius.circular(12)),
                    child: Icon(ic, size: 22, color: tim ? MauK.tim : MauK.chu)),
                const SizedBox(height: 10),
                Text(ten, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: MauK.chu)),
                const SizedBox(height: 2),
                Text(phu, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: MauK.phu)),
              ]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Padding(
        key: const Key('oThuVien'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(padding: EdgeInsets.fromLTRB(0, 12, 0, 8), child: Text(Chu.thuVien, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
          Row(children: [
            _o('oTrongMay', Icons.smartphone, Chu.trongMay, _soVideo == null ? Chu.choPhep : '$_soVideo video', () => _di(ManTrongMay(dich: widget.dich))),
            const SizedBox(width: 10),
            _o('oMayTinh', Icons.computer, Chu.mayTinhOMang, '$_soMay ${Chu.may}', () => _di(ManMayTinh(dich: widget.dich))),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            _o('oDrive', Icons.add_to_drive, Chu.googleDrive, _soDrive > 0 ? '$_soDrive file' : Chu.chonFile, () => _di(ManDrive(dich: widget.dich))),
            const SizedBox(width: 10),
            _o('oRiengTu', Icons.lock_outline, Chu.riengTu, Chu.daKhoa, () => _di(ManRiengTu(dich: widget.dich)), tim: true),
          ]),
          const SizedBox(height: 10),
          // 1.9.11: file tải về nằm trong Thư viện (trước là mục riêng ở cuối trang Của tôi)
          ListenableBuilder(
            listenable: TaiVeK.ban,
            builder: (_, __) {
              final tv = TaiVeK.ban;
              final phu = tv.dangTai.isNotEmpty ? '${Chu.kDangTaiNgan} ${tv.dangTai.length}' : '${tv.daTai.length} file';
              return Row(children: [_o('oDaTai', Icons.download_done_rounded, Chu.kDaTai, phu, () => _di(TrangDaTaiK(dich: widget.dich)))]);
            },
          ),
        ]),
      );
}

/// 1.9.11: Thư viện → Đã tải: video / âm thanh đã tải (đang tải thì có thanh tiến độ, huỷ được).
class TrangDaTaiK extends StatelessWidget {
  final String dich;
  const TrangDaTaiK({super.key, this.dich = 'vi'});

  Future<void> _phat(BuildContext context, MucTai m) async {
    HopDen.thaoTac('Phát file đã tải ${m.id}');
    // 1.9.9 MT1: mở bằng trình phát đầy đủ như file trong máy
    final id = await ThuVienApi.dangKy(m.uri, m.ten, Chu.kDaTaiNut);
    if (!context.mounted) return;
    if (id.isNotEmpty) {
      await moTep(context, id: id, ten: m.ten, nhan: Chu.kDaTaiNut, dich: dich);
      return;
    }
    try {
      await DongCo.kenh.invokeMethod('phatTep', {'uri': m.uri, 'ten': m.ten, 'ms': 0});
    } catch (e) {
      HopDen.loi('Phát file: $e');
    }
    if (context.mounted) baoNhe(context, m.amThanh ? Chu.kDangNgheTep : Chu.kDangPhatTep);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: MauK.nen,
        body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _dauMan(context, Chu.kDaTai),
          Expanded(
            child: ListenableBuilder(
              listenable: TaiVeK.ban,
              builder: (context, _) {
                final tv = TaiVeK.ban;
                return ListView(key: const Key('dsDaTai'), padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + chuaCuoi()), children: [
                  for (final m in tv.dangTai)
                    ListTile(
                      key: Key('dangTai_${m.ma}'),
                      leading: const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)),
                      title: Text(m.ten.isEmpty ? m.id : m.ten, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: LinearProgressIndicator(value: m.pt / 100, color: MauK.cam, backgroundColor: MauK.the2),
                      trailing: IconButton(tooltip: Chu.kHuyTai, icon: const Icon(Icons.close), onPressed: () => tv.huy(m.ma)),
                    ),
                  if (tv.daTai.isEmpty && tv.dangTai.isEmpty)
                    const Padding(padding: EdgeInsets.all(32), child: Center(child: Icon(Icons.download_outlined, size: 48, color: MauK.phu))),
                  for (final m in tv.daTai)
                    ListTile(
                      key: Key('daTai_${m.ma}'),
                      leading: Icon(m.amThanh ? Icons.music_note_outlined : Icons.movie_outlined, color: MauK.phu),
                      title: Text(m.ten.isEmpty ? m.id : m.ten, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${m.amThanh ? Chu.kChiAmThanh : Chu.kVideo} · ${m.moTa}${m.byte > 0 ? ' · ${(m.byte / 1048576).toStringAsFixed(0)} MB' : ''}',
                          style: const TextStyle(color: MauK.phu, fontSize: 12.5)),
                      onTap: () => _phat(context, m),
                      trailing: IconButton(
                          tooltip: Chu.kXoaTep,
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            if (!await hoiChac(context, Chu.kHoiXoaTep)) return;
                            // 1.9.9 X28: đang phát đúng file này → tắt trước khi xoá
                            final pp = PhienPhat.ban;
                            if (pp.video?.kenh == Chu.kDaTaiNut && pp.video?.ten == m.ten) pp.dong();
                            await tv.xoa(m);
                          }),
                    ),
                ]);
              },
            ),
          ),
        ]),
      );
}

// ---------------- Google Drive (1.9.1) ----------------
/// File đã mở từ Drive (trình chọn file của máy, chọn được nhiều file) — mở lại không cần chọn lại.
class ManDrive extends StatefulWidget {
  final String dich;
  const ManDrive({super.key, this.dich = 'vi'});
  @override
  State<ManDrive> createState() => _ManDriveState();
}

class _ManDriveState extends State<ManDrive> {
  List<({String id, String ten, String uri})>? _ds;
  @override
  void initState() {
    super.initState();
    _nap();
  }

  Future<void> _nap() async {
    final d = await ThuVienApi.dsNhan(Chu.googleDrive);
    if (mounted) setState(() => _ds = d);
  }

  Future<void> _them() async {
    HopDen.thaoTac('Drive: chọn file');
    final ds = await ThuVienApi.chonTep();
    if (!mounted || ds.isEmpty) return;
    if (ds.length == 1) await moTep(context, id: ds.first.id, ten: ds.first.ten, nhan: ds.first.nhan, dich: widget.dich);
    _nap();
  }

  @override
  Widget build(BuildContext context) {
    final ds = _ds;
    return Scaffold(
      backgroundColor: MauK.nen,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _dauMan(context, Chu.googleDrive, phai: [IconButton(key: const Key('nutThemDrive'), tooltip: Chu.themTuDrive, icon: const Icon(Icons.add), onPressed: _them)]),
        Expanded(
          child: ds == null
              ? const SizedBox.shrink()
              : ds.isEmpty
                  ? Center(
                      child: FilledButton.icon(
                        key: const Key('nutThemDriveTo'),
                        style: FilledButton.styleFrom(backgroundColor: MauK.chu, foregroundColor: MauK.nen, minimumSize: const Size(200, 48), shape: const StadiumBorder()),
                        onPressed: _them,
                        icon: const Icon(Icons.add_to_drive),
                        label: const Text(Chu.themTuDrive, style: TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    )
                  : ListView(padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 16), children: [
                      for (final f in ds)
                        ListTile(
                          key: Key('drive_${f.id}'),
                          minVerticalPadding: 10,
                          leading: Container(width: 44, height: 44, decoration: BoxDecoration(color: MauK.the2, borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.movie_outlined, color: MauK.phu)),
                          title: Text(f.ten, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, color: MauK.chu)),
                          onTap: () => moTep(context, id: f.id, ten: f.ten, nhan: Chu.googleDrive, dich: widget.dich),
                        ),
                    ]),
        ),
      ]),
    );
  }
}

// ---------------- Trong máy ----------------
class ManTrongMay extends StatefulWidget {
  final String dich;
  const ManTrongMay({super.key, this.dich = 'vi'});
  @override
  State<ManTrongMay> createState() => _ManTrongMayState();
}

class _ManTrongMayState extends State<ManTrongMay> {
  String _kieu = 'thuMuc'; // thuMuc | tatCa
  bool _dang = true;
  bool _canQuyen = false;
  List<ThuMucMay> _tm = const [];
  List<TepMay> _tat = const [];

  @override
  void initState() {
    super.initState();
    _nap();
  }

  Future<void> _nap() async {
    setState(() => _dang = true);
    final q = await ThuVienApi.coQuyen();
    if (!q) {
      if (mounted) setState(() => (_canQuyen = true, _dang = false));
      return;
    }
    final a = await ThuVienApi.thuMuc();
    final b = _kieu == 'tatCa' ? (await ThuVienApi.video()).ds : _tat;
    if (mounted) setState(() => (_canQuyen = false, _tm = a.ds, _tat = b, _dang = false));
  }

  Future<void> _xinQuyen() async {
    HopDen.thaoTac('Trong máy: xin quyền đọc video');
    if (await ThuVienApi.xinQuyen()) _nap();
  }

  Future<void> _moTep(TepMay t) async {
    final id = await ThuVienApi.dangKy(t.uri, t.ten, '${Chu.trongMay} · ${t.thuMuc}');
    if (id.isEmpty || !mounted) return;
    await moTep(context, id: id, ten: t.ten, nhan: '${Chu.trongMay} · ${t.thuMuc}', anh: t.anh, dich: widget.dich);
  }

  @override
  Widget build(BuildContext context) {
    Widget than;
    if (_dang) {
      than = const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)));
    } else if (_canQuyen) {
      than = Center(
        child: FilledButton.icon(
          key: const Key('nutChoPhep'),
          style: FilledButton.styleFrom(backgroundColor: MauK.chu, foregroundColor: MauK.nen, minimumSize: const Size(200, 48), shape: const StadiumBorder()),
          onPressed: _xinQuyen,
          icon: const Icon(Icons.video_library_outlined),
          label: const Text(Chu.choPhep, style: TextStyle(fontWeight: FontWeight.w600)),
        ),
      );
    } else if (_tm.isEmpty) {
      than = const Center(child: Text(Chu.chuaCoVideo, style: TextStyle(color: MauK.phu)));
    } else if (_kieu == 'thuMuc') {
      than = ListView(key: const Key('dsThuMuc'), padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 16), children: [
        for (final t in _tm)
          ListTile(
            key: Key('thuMuc_${t.id}'),
            minVerticalPadding: 10,
            leading: Container(width: 44, height: 44, decoration: BoxDecoration(color: MauK.the2, borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.folder_outlined, color: MauK.phu)),
            title: Text(t.ten, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: MauK.chu)),
            subtitle: Text('${t.so} video · ${coTep(t.kt)}', style: const TextStyle(fontSize: 13, color: MauK.phu)),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => Theme(data: chuDeToi(), child: ManThuMuc(tm: t, dich: widget.dich)))),
          ),
      ]);
    } else {
      than = ListView(key: const Key('dsTatCa'), padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 16), children: [for (final t in _tat) _dongTep(t, () => _moTep(t))]);
    }
    return Scaffold(
      backgroundColor: MauK.nen,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _dauMan(context, Chu.trongMay),
        if (!_canQuyen)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Wrap(spacing: 8, children: [
              for (final (k, chu) in const [('thuMuc', Chu.thuMuc), ('tatCa', Chu.tatCaVideo)])
                ChoiceChip(
                  key: Key('kieu_$k'),
                  label: Text(chu),
                  selected: _kieu == k,
                  showCheckmark: false,
                  selectedColor: MauK.tim,
                  labelStyle: TextStyle(color: _kieu == k ? MauK.nen : MauK.chu, fontWeight: _kieu == k ? FontWeight.w600 : FontWeight.w400),
                  onSelected: (_) {
                    setState(() => _kieu = k);
                    _nap();
                  },
                ),
            ]),
          ),
        Expanded(child: than),
      ]),
    );
  }
}

class ManThuMuc extends StatefulWidget {
  final ThuMucMay tm;
  final String dich;
  const ManThuMuc({super.key, required this.tm, this.dich = 'vi'});
  @override
  State<ManThuMuc> createState() => _ManThuMucState();
}

class _ManThuMucState extends State<ManThuMuc> {
  List<TepMay>? _ds;
  @override
  void initState() {
    super.initState();
    ThuVienApi.video(thuMuc: widget.tm.id).then((r) {
      if (mounted) setState(() => _ds = r.ds);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ds = _ds;
    return Scaffold(
      backgroundColor: MauK.nen,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _dauMan(context, widget.tm.ten),
        Expanded(
          child: ds == null
              ? const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)))
              : ListView(padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 16), children: [
                  for (final t in ds)
                    _dongTep(t, () async {
                      final nhan = '${Chu.trongMay} · ${widget.tm.ten}';
                      final id = await ThuVienApi.dangKy(t.uri, t.ten, nhan);
                      if (id.isNotEmpty && context.mounted) await moTep(context, id: id, ten: t.ten, nhan: nhan, anh: t.anh, dich: widget.dich);
                    }),
                ]),
        ),
      ]),
    );
  }
}

// ---------------- Máy tính, ổ mạng ----------------
class ManMayTinh extends StatefulWidget {
  final String dich;
  const ManMayTinh({super.key, this.dich = 'vi'});
  @override
  State<ManMayTinh> createState() => _ManMayTinhState();
}

class _ManMayTinhState extends State<ManMayTinh> {
  List<({String ten, String host})> _luu = const [];
  List<({String ten, String host})> _thay = const [];
  bool _dangQuet = true;

  @override
  void initState() {
    super.initState();
    _nap();
  }

  Future<void> _nap() async {
    final l = await ThuVienApi.dsMay();
    if (mounted) setState(() => _luu = l);
    final q = await ThuVienApi.quet();
    if (mounted) setState(() => (_thay = [for (final m in q) if (!_luu.any((x) => x.host == m.host)) m], _dangQuet = false));
  }

  Future<void> _them({String diaChi = '', String ten = ''}) async {
    final ok = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: MauK.the,
      builder: (_) => _ToThemMay(diaChi: diaChi, ten: ten),
    );
    if (ok != null && mounted) {
      await _nap();
      if (!mounted) return;
      final m = _luu.where((x) => x.host == ok).firstOrNull;
      if (m != null) _mo(m.ten, m.host);
    }
  }

  void _mo(String ten, String host) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => Theme(data: chuDeToi(), child: ManOMang(ten: ten, host: host, duong: '', dich: widget.dich))));

  Widget _dong(String khoa, String ten, String host, VoidCallback bam, {bool daLuu = false}) => ListTile(
        key: Key(khoa),
        minVerticalPadding: 10,
        leading: Container(width: 44, height: 44, decoration: BoxDecoration(color: MauK.the2, borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.computer, color: MauK.phu)),
        title: Text(ten, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: MauK.chu)),
        subtitle: Text(host, style: const TextStyle(fontSize: 13, color: MauK.phu)),
        trailing: daLuu
            ? IconButton(
                tooltip: Chu.xoa,
                icon: const Icon(Icons.delete_outline, color: MauK.phu),
                onPressed: () async {
                  if (!await hoiChac(context, '${Chu.hoiXoaMay} “$host”?')) return; // 1.9.9 L2B-22
                  await ThuVienApi.xoaMay(host);
                  _nap();
                })
            : null,
        onTap: bam,
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: MauK.nen,
        body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _dauMan(context, Chu.mayTinhOMang, phai: [IconButton(key: const Key('nutThemMay'), tooltip: Chu.themMay, icon: const Icon(Icons.add), onPressed: () => _them())]),
          Expanded(
            child: ListView(padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 16), children: [
              if (_luu.isNotEmpty) const Padding(padding: EdgeInsets.fromLTRB(16, 4, 16, 4), child: Text(Chu.daLuuMay, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
              for (final m in _luu) _dong('may_${m.host}', m.ten, m.host, () => _mo(m.ten, m.host), daLuu: true),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Row(children: [
                  const Expanded(child: Text(Chu.timThayTrongMang, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                  if (_dangQuet) const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: MauK.tim)),
                ]),
              ),
              for (final m in _thay) _dong('thay_${m.host}', m.ten, m.host, () => _them(diaChi: m.host, ten: m.ten)),
            ]),
          ),
        ]),
      );
}

class _ToThemMay extends StatefulWidget {
  final String diaChi, ten;
  const _ToThemMay({required this.diaChi, required this.ten});
  @override
  State<_ToThemMay> createState() => _ToThemMayState();
}

class _ToThemMayState extends State<_ToThemMay> {
  late final _dc = TextEditingController(text: widget.diaChi);
  final _ten = TextEditingController();
  final _mk = TextEditingController();
  bool _an = true;
  bool _dang = false;
  String _loi = '';

  @override
  void dispose() {
    _dc.dispose();
    _ten.dispose();
    _mk.dispose();
    super.dispose();
  }

  Future<void> _ketNoi() async {
    if (_dc.text.trim().isEmpty) return;
    setState(() => (_dang = true, _loi = ''));
    final r = await ThuVienApi.themMay(_dc.text.trim(), _ten.text.trim(), _mk.text, widget.ten);
    if (!mounted) return;
    if (r == 'ok') {
      Navigator.pop(context, _dc.text.trim().replaceAll('\\', '/').replaceFirst('smb:', '').replaceAll(RegExp(r'^/+'), '').split('/').first);
    } else {
      setState(() => (_dang = false, _loi = r == 'saiMatKhau' ? Chu.saiMatKhau : Chu.khongKetNoi));
    }
  }

  InputDecoration _o(String nhan, {Widget? phai}) => InputDecoration(
        labelText: nhan,
        filled: true,
        fillColor: MauK.the2,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        suffixIcon: phai,
      );

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom + 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text(Chu.themMay, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          TextField(key: const Key('oDiaChi'), controller: _dc, decoration: _o(Chu.diaChiMay), keyboardType: TextInputType.url),
          const SizedBox(height: 10),
          TextField(key: const Key('oTenDangNhap'), controller: _ten, decoration: _o(Chu.tenDangNhap)),
          const SizedBox(height: 10),
          TextField(
            key: const Key('oMatKhau'),
            controller: _mk,
            obscureText: _an,
            decoration: _o(Chu.matKhau, phai: IconButton(icon: Icon(_an ? Icons.visibility_off_outlined : Icons.visibility_outlined), onPressed: () => setState(() => _an = !_an))),
          ),
          if (_loi.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_loi, key: const Key('loiMay'), style: const TextStyle(color: _doChu, fontSize: 14))),
          const SizedBox(height: 14),
          FilledButton(
            key: const Key('nutKetNoi'),
            style: FilledButton.styleFrom(backgroundColor: MauK.chu, foregroundColor: MauK.nen, minimumSize: const Size.fromHeight(48), shape: const StadiumBorder()),
            onPressed: _dang ? null : _ketNoi,
            child: _dang ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text(Chu.ketNoi, style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ]),
      );
}

class ManOMang extends StatefulWidget {
  final String ten, host, duong, dich;
  const ManOMang({super.key, required this.ten, required this.host, required this.duong, this.dich = 'vi'});
  @override
  State<ManOMang> createState() => _ManOMangState();
}

class _ManOMangState extends State<ManOMang> {
  ({List<MucMang> ds, String loi})? _kq;
  @override
  void initState() {
    super.initState();
    ThuVienApi.moMang(widget.host, widget.duong).then((r) {
      if (mounted) setState(() => _kq = r);
    });
  }

  @override
  Widget build(BuildContext context) {
    final kq = _kq;
    final ten = widget.duong.isEmpty ? widget.ten : widget.duong.split('/').last;
    return Scaffold(
      backgroundColor: MauK.nen,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _dauMan(context, ten),
        Expanded(
          child: kq == null
              ? const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)))
              : kq.loi.isNotEmpty
                  ? Center(child: Text(kq.loi == 'saiMatKhau' ? Chu.saiMatKhau : Chu.khongKetNoi, style: const TextStyle(color: MauK.phu)))
                  : kq.ds.isEmpty
                      ? const Center(child: Text(Chu.chuaCoVideo, style: TextStyle(color: MauK.phu)))
                      : ListView(padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 16), children: [
                          for (final m in kq.ds)
                            ListTile(
                              key: Key('om_${m.ten}'),
                              minVerticalPadding: 10,
                              leading: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(color: MauK.the2, borderRadius: BorderRadius.circular(12)),
                                  child: Icon(m.thu ? Icons.folder_outlined : Icons.movie_outlined, color: MauK.phu)),
                              title: Text(m.ten, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, color: MauK.chu)),
                              subtitle: m.thu ? null : Text(coTep(m.kt), style: const TextStyle(fontSize: 13, color: MauK.phu)),
                              onTap: () async {
                                if (m.thu) {
                                  Navigator.of(context).push(MaterialPageRoute<void>(
                                      builder: (_) => Theme(data: chuDeToi(), child: ManOMang(ten: widget.ten, host: widget.host, duong: widget.duong.isEmpty ? m.ten : '${widget.duong}/${m.ten}', dich: widget.dich))));
                                  return;
                                }
                                final id = await ThuVienApi.dangKy(m.uri, m.ten, widget.ten);
                                if (id.isNotEmpty && context.mounted) await moTep(context, id: id, ten: m.ten, nhan: widget.ten, dich: widget.dich);
                              },
                            ),
                        ]),
        ),
      ]),
    );
  }
}

// ---------------- Riêng tư ----------------
/// TL4: logic mã PIN (tách ra để test).
class LuotPin {
  int sai = 0;
  DateTime? khoaDen;
  bool get dangCho => khoaDen != null && DateTime.now().isBefore(khoaDen!);
  void baoSai() {
    sai++;
    if (sai >= 5) {
      khoaDen = DateTime.now().add(const Duration(seconds: 30));
      sai = 0;
    }
  }
}

class ManRiengTu extends StatefulWidget {
  final String dich;

  /// Mở để chuyển một file vào (từ màn phát).
  final ({String uri, String ten})? chuyen;
  const ManRiengTu({super.key, this.dich = 'vi', this.chuyen});
  @override
  State<ManRiengTu> createState() => _ManRiengTuState();
}

class _ManRiengTuState extends State<ManRiengTu> with WidgetsBindingObserver {
  bool _mo = false;
  bool? _coPin;
  bool _vanTay = false;
  String _pin = '';
  String _pinDau = ''; // đặt PIN: lần nhập thứ nhất
  bool _sai = false;
  final _luot = LuotPin();
  /// 1.9.11 TT: dòng tiêu đề tạm thời (sai mã, hai mã chưa khớp, chưa nhận vân tay) thay cho tiêu đề thường
  String? _baoTam;
  Timer? _demNguoc; // 1.9.11: đếm ngược khi bị tạm khoá
  int _conGiay = 0; // số giây còn phải chờ (đếm bằng nhịp đồng hồ, không đọc giờ máy mỗi lần vẽ)
  List<MucRieng> _ds = const [];
  bool _dangChep = false;
  bool _dangChonTep = false;
  bool _dangMenu = false;
  double _tienDo = 0;
  Timer? _hoi;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ThuVienApi.baoMat(true); // 1.9.7 T1: không hiện trong "ứng dụng gần đây", không chụp được
    _batDau();
  }

  /// 1.9.7 T1 (báo cáo quét): app ra nền khi két đang mở → khoá NGAY (lõi) và quay về màn nhập PIN.
  /// Không đóng màn bằng pop: lúc app ở nền không có khung hình nên hoạt cảnh đóng màn (và việc khoá trong dispose)
  /// sẽ chờ tới khi mở lại app. Bỏ qua khi đang chép video vào, đang mở trình chọn file của máy, hoặc màn két
  /// không ở trên cùng (đang xem video Riêng tư ở trình phát thì để phát tiếp).
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    final r = ModalRoute.of(context);
    if ((s == AppLifecycleState.paused || s == AppLifecycleState.hidden) && _mo && !_dangChep && !_dangChonTep && ((r?.isCurrent ?? false) || _dangMenu)) {
      HopDen.ghi('TT', 'Riêng tư: app ra nền → khoá lại');
      if (_dangMenu && r != null) Navigator.of(context).popUntil((x) => x == r); // đóng bảng menu đang mở trên két
      ThuVienApi.khoa();
      // 1.9.9 L11: video Riêng tư đang ở thanh phát nhỏ → đóng luôn (không để tên file hiện trên màn nhập PIN,
      //  chạm thanh nhỏ mở lại video mà không cần PIN)
      final pp = PhienPhat.ban;
      if (pp.video?.kenh == Chu.riengTu && !pp.manMo) pp.dong();
      setState(() => (_mo = false, _pin = '', _sai = false));
    } else if ((s == AppLifecycleState.paused || s == AppLifecycleState.hidden) && _mo && !_dangChep && !_dangChonTep) {
      // 1.9.9 L2B-6: đang xem video Riêng tư (màn phát nằm trên két) mà ra nền → khoá MÀN két (quay lại phải nhập PIN);
      //  không khoá lõi để video đang xem không đứt — rời hẳn két thì dispose khoá lõi như cũ.
      HopDen.ghi('TT', 'Riêng tư: app ra nền khi đang xem video → khoá màn két, giữ video đang xem');
      setState(() => (_mo = false, _pin = '', _sai = false));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hoi?.cancel();
    _demNguoc?.cancel();
    ThuVienApi.khoa(); // TL5
    ThuVienApi.baoMat(false);
    super.dispose();
  }

  Future<void> _batDau() async {
    final co = await ThuVienApi.coPin();
    final vt = await ThuVienApi.coVanTay();
    final cho = co ? await ThuVienApi.choPin() : 0; // 1.9.7 T2: đang tạm khoá từ lần trước
    if (!mounted) return;
    if (cho > 0) _luot.khoaDen = DateTime.now().add(Duration(milliseconds: cho));
    setState(() => (_coPin = co, _vanTay = vt && co));
    _chayDemNguoc();
    if (co && vt) _thuVanTay();
  }

  /// 1.9.11: bị tạm khoá → tiêu đề đếm ngược từng giây; hết giờ tự trở lại "Nhập mã PIN" (trước đứng yên "30 giây").
  void _chayDemNguoc() {
    _demNguoc?.cancel();
    if (!_luot.dangCho) return;
    _conGiay = (_luot.khoaDen!.difference(DateTime.now()).inMilliseconds / 1000).ceil();
    _demNguoc = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() {
        _conGiay--;
        if (_conGiay <= 0) {
          t.cancel();
          _luot.khoaDen = null;
        }
      });
    });
  }

  void _baoNhanh(String chu) {
    setState(() => _baoTam = chu);
    Future<void>.delayed(const Duration(milliseconds: 1600), () {
      if (mounted && _baoTam == chu) setState(() => _baoTam = null);
    });
  }

  Future<void> _thuVanTay({bool tuBam = false}) async {
    if (await ThuVienApi.vanTay()) {
      _daMo();
    } else if (tuBam && mounted) {
      // 1.9.11: bấm vân tay mà không nhận → báo ngay ở tiêu đề (trước im lặng)
      HapticFeedback.lightImpact();
      _baoNhanh(Chu.chuaNhanVanTay);
    }
  }

  Future<void> _daMo() async {
    HopDen.thaoTac('Riêng tư: đã mở');
    HapticFeedback.lightImpact();
    // 1.9.11: chấm thứ 4 kịp sáng rồi mới chuyển (mượt, không cụt)
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (!mounted) return;
    setState(() => (_mo = true, _baoTam = null, _sai = false));
    await _napDs();
    final c = widget.chuyen;
    if (c != null) _chepVao(c.uri, c.ten);
  }

  Future<void> _napDs() async {
    final d = await ThuVienApi.dsRieng();
    if (mounted) setState(() => _ds = d);
  }

  Future<void> _go(String k) async {
    if (_luot.dangCho || _pin.length >= 4) return;
    HapticFeedback.selectionClick(); // 1.9.11: chạm phím có rung nhẹ
    setState(() => (_pin += k, _sai = false, _baoTam = null));
    if (_pin.length < 4) return;
    if (_coPin == false) {
      // TL4: đặt PIN lần đầu — nhập 2 lần
      if (_pinDau.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 150));
        setState(() => (_pinDau = _pin, _pin = ''));
        return;
      }
      if (_pin == _pinDau && await ThuVienApi.datPin(_pin)) {
        _coPin = true;
        _daMo();
        return;
      }
      HapticFeedback.heavyImpact();
      setState(() => (_sai = true, _pinDau = ''));
      _baoNhanh(Chu.haiMaChuaKhop); // 1.9.11: trước chỉ lắc, không nói vì sao
    } else {
      if (await ThuVienApi.thuPin(_pin)) {
        _daMo();
        return;
      }
      _luot.baoSai();
      final cho = await ThuVienApi.choPin(); // 1.9.7 T2: lõi đếm và khoá thật, giao diện theo lõi
      if (cho > 0) _luot.khoaDen = DateTime.now().add(Duration(milliseconds: cho));
      if (!mounted) return;
      HapticFeedback.heavyImpact(); // 1.9.11
      setState(() => _sai = true);
      if (_luot.dangCho) {
        _chayDemNguoc();
      } else {
        final con = 5 - _luot.sai;
        _baoNhanh(con <= 2 ? '${Chu.maChuaDung} · ${Chu.con} $con ${Chu.lan}' : Chu.maChuaDung);
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (mounted) setState(() => _pin = '');
  }

  Future<void> _chepVao(String uri, String ten) async {
    setState(() => (_dangChep = true, _tienDo = 0));
    _hoi = Timer.periodic(const Duration(milliseconds: 500), (_) async {
      final t = await ThuVienApi.tienDoRieng();
      final tong = (t['tong'] as num?)?.toDouble() ?? 0;
      if (mounted && tong > 0) setState(() => _tienDo = ((t['xong'] as num?)?.toDouble() ?? 0) / tong);
    });
    final r = await ThuVienApi.themRieng(uri, ten);
    _hoi?.cancel();
    if (!mounted) return;
    setState(() => _dangChep = false);
    await _napDs();
    if (!mounted) return;
    var bao = r == 'ok' ? Chu.daCatRieng : r == 'conGoc' ? Chu.daCatConGoc : Chu.khongCatDuoc;
    // 1.9.11: bỏ ô chữ nhỏ cố định "Gỡ app là mất…" dưới két; chỉ nhắc MỘT lần, gộp vào lời báo của lần cất đầu tiên
    if (r == 'ok' || r == 'conGoc') {
      try {
        final p = await SharedPreferences.getInstance();
        if (!(p.getBool('ketDaNhacGo') ?? false)) {
          await p.setBool('ketDaNhacGo', true);
          bao = '$bao. ${Chu.goAppMat}';
        }
      } catch (_) {}
    }
    if (mounted) baoNhe(context, bao);
  }

  Future<void> _themTuMay() async {
    _dangChonTep = true; // 1.9.7: trình chọn file của máy làm app "ra nền" → không được khoá két lúc này
    final List<({String id, String ten, String nhan})> ds;
    try {
      ds = await ThuVienApi.chonTep();
    } finally {
      _dangChonTep = false;
    }
    for (final r in ds) {
      final uri = ThuVienApi.uriCua[r.id];
      if (uri == null || !mounted) continue;
      await _chepVao(uri, r.ten);
    }
  }

  Future<void> _menu(MucRieng m) async {
    _dangMenu = true; // 1.9.7: bảng menu che màn két vẫn phải khoá khi app ra nền
    final c = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: MauK.the,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(key: const Key('duaRa'), leading: const Icon(Icons.lock_open_outlined), title: const Text(Chu.duaRaNgoai), onTap: () => Navigator.pop(ctx, 'ra')),
          ListTile(key: const Key('xoaRieng'), leading: const Icon(Icons.delete_outline, color: MauK.doK), title: const Text(Chu.xoa, style: TextStyle(color: _doChu)), onTap: () => Navigator.pop(ctx, 'xoa')),
        ]),
      ),
    );
    _dangMenu = false;
    if (!_mo) return; // két đã khoá trong lúc bảng đang mở (app ra nền) → không làm gì
    if (c == 'ra') await ThuVienApi.duaRa(m.id);
    if (c == 'xoa') {
      // 1.9.9 L2B-2: xoá trong két là mất hẳn file → hỏi lại
      if (!mounted || !await hoiChac(context, '${Chu.hoiXoaRieng} “${m.ten}”?')) return;
      if (!_mo) return;
      await ThuVienApi.xoaRieng(m.id);
    }
    if (c != null) _napDs();
  }

  Widget _banPhim() => LayoutBuilder(builder: (context, c) {
        // màn thấp / chữ to: phím nhỏ lại cho vừa, không tràn
        final s = ((c.maxHeight - 200 - MediaQuery.paddingOf(context).bottom) / 4 - 10).clamp(44.0, 68.0);
        return _banPhimCo(s, thap: c.maxHeight < 420); // 1.9.9 X31: xoay ngang (màn rất thấp) → bỏ biểu tượng khoá cho vừa
      });

  Widget _banPhimCo(double s, {bool thap = false}) {
    Widget phim(String k) => SizedBox(
          width: s,
          height: s,
          child: Material(
            color: MauK.the,
            shape: const CircleBorder(),
            child: InkWell(customBorder: const CircleBorder(), key: Key('phim_$k'), onTap: () => _go(k), child: Center(child: Text(k, textScaler: TextScaler.noScaling, style: TextStyle(fontSize: 26 * s / 68, color: MauK.chu)))),
          ),
        );
    Widget hang(List<Widget> c) => Padding(padding: const EdgeInsets.only(bottom: 10), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (final x in c) Padding(padding: const EdgeInsets.symmetric(horizontal: 13), child: x)]));
    final tieuDe = _luot.dangCho
        ? '${Chu.thuLaiSau} ${_conGiay.clamp(1, 9999)} ${Chu.giay}'
        : _baoTam ?? (_coPin == false ? (_pinDau.isEmpty ? Chu.datMaPin : Chu.nhapLaiMaPin) : Chu.nhapMaPin);
    final khoaPhim = _luot.dangCho;
    return Column(children: [
      SizedBox(height: s < 60 ? 0 : 8),
      if (!thap) ...[
        Container(width: 64, height: 64, decoration: const BoxDecoration(color: MauK.timNen, shape: BoxShape.circle), child: Icon(khoaPhim ? Icons.lock_clock_outlined : Icons.lock_outline, color: MauK.tim, size: 30)),
        const SizedBox(height: 14),
      ],
      // 1.9.11: tiêu đề đổi chữ bằng mờ dần (không giật); báo lỗi tô màu đỏ dịu
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: Text(tieuDe,
            key: const Key('tieuDePin'),
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: (_baoTam != null && _baoTam != Chu.chuaNhanVanTay) || khoaPhim ? MauK.doK : MauK.chu)),
        layoutBuilder: (c, cu) => Stack(alignment: Alignment.center, children: [...cu, if (c != null) c]),
      ),
      const SizedBox(height: 16),
      TweenAnimationBuilder<double>(
        key: ValueKey(_sai),
        tween: Tween(begin: _sai ? 1 : 0, end: 0),
        duration: const Duration(milliseconds: 300),
        builder: (_, v, c) => Transform.translate(offset: Offset(math.sin(v * math.pi * 4) * 8 * v, 0), child: c),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < 4; i++)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 8),
              width: 14,
              height: 14,
              decoration: BoxDecoration(shape: BoxShape.circle, color: i < _pin.length ? MauK.tim : Colors.transparent, border: Border.all(color: _sai ? MauK.doK : (i < _pin.length ? MauK.tim : MauK.phu), width: 2)),
            ),
        ]),
      ),
      const Spacer(),
      AnimatedOpacity(
        opacity: khoaPhim ? 0.35 : 1, // 1.9.11: đang tạm khoá → bàn phím mờ đi, nhìn là biết chưa bấm được
        duration: const Duration(milliseconds: 220),
        child: IgnorePointer(ignoring: khoaPhim, child: Column(children: [
      hang([phim('1'), phim('2'), phim('3')]),
      hang([phim('4'), phim('5'), phim('6')]),
      hang([phim('7'), phim('8'), phim('9')]),
      hang([
        SizedBox(width: s, height: s, child: _vanTay ? IconButton(key: const Key('nutVanTay'), tooltip: Chu.vanTay, iconSize: 32, color: MauK.tim, icon: const Icon(Icons.fingerprint), onPressed: () => _thuVanTay(tuBam: true)) : null),
        phim('0'),
        SizedBox(
            width: s,
            height: s,
            child: IconButton(
                key: const Key('nutXoaSo'),
                tooltip: Chu.xoa,
                color: MauK.chu,
                icon: const Icon(Icons.backspace_outlined),
                onPressed: () {
                  if (_pin.isNotEmpty) HapticFeedback.selectionClick();
                  setState(() => _pin = _pin.isEmpty ? '' : _pin.substring(0, _pin.length - 1));
                })),
      ]),
        ])),
      ),
      SizedBox(height: MediaQuery.paddingOf(context).bottom + 12),
    ]);
  }

  /// 1.9.11: mở / khoá két chuyển bằng mờ dần + phóng nhẹ (trước danh sách bật ra cụt lủn)
  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(a), child: c)),
        child: KeyedSubtree(key: ValueKey(_mo), child: _mo ? _manMo(context) : _manKhoa(context)),
      );

  Widget _manKhoa(BuildContext context) =>
      Scaffold(backgroundColor: MauK.nen, body: Column(children: [_dauMan(context, ''), Expanded(child: _coPin == null ? const SizedBox.shrink() : _banPhim())]));

  Widget _manMo(BuildContext context) {
    return Scaffold(
      backgroundColor: MauK.nen,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _dauMan(context, Chu.riengTu, phai: [
          IconButton(key: const Key('nutKhoaLai'), tooltip: Chu.khoaLai, color: MauK.tim, icon: const Icon(Icons.lock_outline), onPressed: () {
            // 1.9.9 KL1: khoá NGAY tại chỗ rồi mới rời màn (trước chỉ rời màn, khoá nhờ dispose — rời màn không được thì két vẫn mở)
            HopDen.thaoTac('Bấm Khoá lại két Riêng tư');
            ThuVienApi.khoa();
            HapticFeedback.lightImpact();
            // 1.9.11: rời màn luôn — trước đổi sang bàn phím PIN rồi mới đóng nên bàn phím chớp lên một nhịp.
            //  Không rời được (két là màn gốc) thì mới về màn nhập PIN.
            final nav = Navigator.of(context);
            if (nav.canPop()) {
              nav.pop();
            } else {
              setState(() => (_mo = false, _pin = '', _sai = false));
            }
          }),
          IconButton(key: const Key('nutThemRieng'), tooltip: Chu.themVideo, icon: const Icon(Icons.add), onPressed: _dangChep ? null : _themTuMay),
        ]),
        if (_dangChep) LinearProgressIndicator(key: const Key('tienDoChep'), value: _tienDo > 0 ? _tienDo : null, minHeight: 2, color: MauK.tim, backgroundColor: MauK.the2),
        Expanded(
          child: ListView(padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 16), children: [
            for (final m in _ds)
              InkWell(
                key: Key('rieng_${m.id}'),
                onTap: () async {
                  final id = await ThuVienApi.phatRieng(m.id, m.ten);
                  if (id.isNotEmpty && context.mounted) await moTep(context, id: id, ten: m.ten, nhan: Chu.riengTu, dich: widget.dich);
                },
                onLongPress: () => _menu(m),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _anhNho(m.anh, goc: m.ms > 0 ? gioPhut(m.ms) : null),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(m.ten, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5, height: 1.35, color: MauK.chu)),
                        const SizedBox(height: 4),
                        Text(coTep(m.kt), style: const TextStyle(fontSize: 12.5, color: MauK.phu)),
                      ]),
                    ),
                    IconButton(tooltip: Chu.them, color: MauK.phu, icon: const Icon(Icons.more_vert), onPressed: () => _menu(m)),
                  ]),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// Từ màn phát: Chuyển vào Riêng tư (mở khoá nếu cần rồi chép).
Future<void> chuyenVaoRiengTu(BuildContext context, {required String uri, required String ten, String dich = 'vi'}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => Theme(data: chuDeToi(), child: ManRiengTu(dich: dich, chuyen: (uri: uri, ten: ten)))));
