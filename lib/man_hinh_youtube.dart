// MÀN YOUTUBE TRONG APP (1.6.5) — mẫu đã duyệt: Trang chủ ghép A + B (ô tìm trên cùng, dải "Xem tiếp",
// 3 nút Thịnh hành / Đã xem / Đã dịch, danh sách ảnh to) và màn Tìm kiếm (từ đã tìm, gợi ý, kết quả).
// Luôn dùng bộ màu tối như mẫu.
//
// LỖI DỰ KIẾN (bài kiểm tra: test/man_hinh_youtube_test.dart):
//  U1 tải lỗi → hiện chữ báo + nút Thử lại, không màn trắng
//  U2 cuộn gần cuối Thịnh hành / kết quả tìm → tải trang sau một lần (không tải trùng khi cuộn tiếp)
//  U3 dán link YouTube vào ô tìm → mở thẳng video, không tìm
//  U4 gõ nhanh → gợi ý chỉ lấy theo chữ gõ sau cùng
//  U5 bấm Giữ lại → đổi icon ngay, nhớ sau khi mở lại app
//  U6 thanh điều hướng của điện thoại không che nội dung cuối danh sách
import 'dart:async';
import 'package:flutter/material.dart';
import 'bao_nhe.dart';
import 'anh_mang.dart';
import 'co_man.dart';
import 'cau_hinh.dart';
import 'chu.dart';
import 'dong_co.dart';
import 'hop_den.dart';
import 'man_hinh_phat.dart';
import 'menu_video.dart';
import 'phien_phat.dart';
import 'trang_k.dart';
import 'man_hinh_kenh.dart' show ManHinhKenh, DongDsPhat;
import 'youtube.dart';
import 'man_hinh_live.dart';

ThemeData chuDeToi() => ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(seedColor: Mau.nhan, brightness: Brightness.dark, surface: MauYt.nen),
      scaffoldBackgroundColor: MauYt.nen,
    );

class MauYt {
  static const nen = Color(0xFF141416);
  static const o = Color(0xFF26272C); // ô tìm, nút chưa chọn
  static const the = Color(0xFF1D1E22);
  static const chu = Color(0xFFE7E7EA);
  static const chuPhu = Color(0xFFA3A5AD); // 7,6:1 trên nền
  static const vach = Color(0xFF3A3B40);
  static const nhan = Color(0xFFB48CFF); // 1.7.6: tím logo
  static const nhanNen = Color(0xFF6A3FC0); // 1.7.6 tím đậm: chữ trắng 6,8:1
}

/// Mở một video trong app. tuDich = bấm Dịch luôn (đường Chia sẻ từ app YouTube).
Future<void> moVideoYt(BuildContext context, VideoYt v, {String goc = 'en', String dich = 'vi', int ms = 0, bool tuDich = false, CheDoMo cheDo = CheDoMo.thuong, bool lui = false}) async {
  // 1.9.9 L2B-5: chạm cùng một video 2 lần nhanh (Thư viện chờ lõi 0,3 giây…) → không mở 2 màn phát chồng nhau
  final bayGio = DateTime.now();
  //  Chỉ bỏ khi màn phát của CHÍNH video đó vừa mở và vẫn đang ở trên cùng (thu nhỏ rồi mở lại ngay vẫn được).
  final rc = _moCuoi.$3;
  if (_moCuoi.$1 == '${v.id}|${v.live}' && bayGio.difference(_moCuoi.$2) < const Duration(milliseconds: 800) && rc != null && rc.isActive && rc.isCurrent) {
    HopDen.ghi('TT', 'Bỏ lần mở trùng ${v.id} (chạm 2 lần nhanh)');
    return;
  }
  _moCuoi = ('${v.id}|${v.live}', bayGio, null);
  PhienPhat.ban.moNgoaiHangCho(v.id, lui: lui); // 1.9.9 X8
  HopDen.thaoTac('Mở video ${v.id}${tuDich ? ' (chia sẻ, tự dịch)' : ''}${cheDo != CheDoMo.thuong ? ' (${cheDo.name})' : ''}${v.live ? ' (trực tiếp)' : ''}');
  if (v.live) {
    // 1.9.9 X15: đang có video ở thanh phát nhỏ → đóng lại (ghi chỗ đang xem), không để hai tiếng phát chồng nhau
    final pp = PhienPhat.ban;
    if (pp.khung != null) {
      if (pp.video != null) LichSu.ghi(pp.video!, pp.ms);
      HopDen.ghi('TT', 'Mở live → đóng video ở thanh phát nhỏ ${pp.video?.id}');
      pp.dong();
    }
    // 1.7.7: video đang phát trực tiếp → màn xem live riêng (xem trễ 30 giây, phụ đề khớp từng câu)
    final rl = MaterialPageRoute<void>(settings: const RouteSettings(name: 'live'), builder: (_) => ManHinhLive(video: v, goc: goc, dich: dich));
    final tuPhat = _veManPhat(context);
    final nv = tuPhat ? Navigator.of(context) : (khoaDieuHuong.currentState ?? Navigator.of(context));
    _moCuoi = ('${v.id}|${v.live}', bayGio, rl);
    await (tuPhat ? nv.pushReplacement(rl) : nv.push(rl));
    return;
  }
  // 1.9.0: file (mã tep_) không có phụ đề sẵn → bản dịch lưu theo tiếng 'auto' (Whisper tự nhận tiếng)
  final pd = PhienPhat.ban.pd?.id == v.id ? PhienPhat.ban.pd! : PhuDeVideo(id: v.id, ten: v.ten, ma: v.id.startsWith('tep_') ? 'auto' : '');
  final r = MaterialPageRoute<void>(settings: const RouteSettings(name: 'phat'), builder: (_) => ManHinhPhat(pd: pd, batDauMs: ms, dich: dich, goc: goc, video: v, tuDich: tuDich, cheDo: cheDo));
  final tuManPhat = _veManPhat(context);
  // 1.7.9: nhớ video vừa rời để nút Video trước quay lại được (bấm Video trước thì không ghi thêm)
  // 1.9.2: ghi cả khi mở video mới từ Trang chủ, Tìm kiếm, Thư viện… (trước chỉ ghi khi chuyển ngay trong màn phát)
  final cu = PhienPhat.ban.video;
  if (!lui && cu != null && cu.id != v.id) {
    final dq = PhienPhat.ban.daQua..removeWhere((x) => x.id == cu.id)..add(cu);
    if (dq.length > 30) dq.removeAt(0);
  }
  final nav = tuManPhat ? Navigator.of(context) : (khoaDieuHuong.currentState ?? Navigator.of(context));
  // đang ở màn phát mà mở video khác → thay màn (không chồng nhiều màn phát)
  _moCuoi = ('${v.id}|${v.live}', bayGio, r);
  await (tuManPhat ? nav.pushReplacement(r) : nav.push(r));
}

(String, DateTime, Route<void>?) _moCuoi = ('', DateTime(2000), null);

/// Đang gọi từ màn phát / màn live? Có bảng (bánh răng, menu ⋮…) đang mở trên màn đó thì đóng bảng trước.
/// 1.9.9 L6: trước đây chỉ tính khi màn phát ở trên cùng → bài tự chuyển lúc đang mở bảng thì chồng thêm màn phát thứ hai.
bool _veManPhat(BuildContext context) {
  final route = ModalRoute.of(context);
  final la = route != null && route.isActive && (route.settings.name == 'phat' || route.settings.name == 'live');
  if (la && !route.isCurrent) Navigator.of(context).popUntil((r) => r == route);
  return la;
}

/// 1.9.9 DS1 / X8: phát một danh sách (album, danh sách phát của kênh, Xem sau, danh sách tự tạo) từ bài [tu];
/// các bài sau nó vào hàng chờ đúng thứ tự. Hàng chờ được đánh dấu "từ danh sách" để mở video khác ngoài danh sách thì bỏ.
void phatDanhSachYt(BuildContext context, List<VideoYt> ds, int tu, {String goc = 'en', String dich = 'vi'}) {
  if (tu < 0 || tu >= ds.length) return;
  final p = PhienPhat.ban;
  p.doiHangCho++;
  p.hangCho
    ..clear()
    ..addAll(ds.skip(tu + 1));
  p.hangChoTuDs = false;
  moVideoYt(context, ds[tu], goc: goc, dich: dich);
  p.hangChoTuDs = p.hangCho.isNotEmpty; // đặt sau khi gọi: moVideoYt kiểm tra X8 ngay lúc gọi
}

class ManHinhYoutube extends StatefulWidget {
  final String goc, dich;
  const ManHinhYoutube({super.key, this.goc = 'en', this.dich = 'vi'});
  @override
  State<ManHinhYoutube> createState() => _ManHinhYoutubeState();
}

/// 1.7.3: trang YouTube dùng giao diện K (trang_k.dart). Màn cũ (thẻ Đề xuất / Thịnh hành / Đã xem…) đã thay.
class _ManHinhYoutubeState extends State<ManHinhYoutube> {
  @override
  Widget build(BuildContext context) => TrangK(goc: widget.goc, dich: widget.dich);
}

class _DangTai extends StatelessWidget {
  const _DangTai();
  @override
  Widget build(BuildContext context) => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)));
}

/// Ảnh video 16:9 bo góc + độ dài + nhãn "Đã dịch".
class AnhVideo extends StatelessWidget {
  final VideoYt v;
  final double bo;
  final bool daDich;
  const AnhVideo({super.key, required this.v, this.bo = 14, this.daDich = false});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(bo),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(fit: StackFit.expand, children: [
            AnhMang(v.anhNho, nen: MauYt.o),
            if (v.live) const Positioned(left: 6, bottom: 6, child: NhanLive()),
            if (v.giay > 0)
              Positioned(
                right: 6,
                bottom: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.8), borderRadius: BorderRadius.circular(4)),
                  child: Text(doDai(v.giay), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500)),
                ),
              ),
            if (daDich)
              Positioned(
                left: 6,
                bottom: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: MauYt.nhanNen, borderRadius: BorderRadius.circular(4)),
                  child: const Text(Chu.daDich, style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ),
          ]),
        ),
      );
}

/// Một video trong danh sách: ảnh to, chữ cái đầu tên kênh, tên 2 dòng, dòng phụ.
class TheVideo extends StatelessWidget {
  final VideoYt v;
  final bool daDich;
  final String? meta;
  final VoidCallback onTap;
  final Widget? cuoi;
  const TheVideo({super.key, required this.v, required this.onTap, this.daDich = false, this.meta, this.cuoi});
  @override
  Widget build(BuildContext context) {
    final phu = meta ?? [v.kenh, luotXem(v.xem), v.luc].where((s) => s.isNotEmpty).join(' · ');
    return Padding(
      key: Key('video_${v.id}'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(borderRadius: BorderRadius.circular(14), onTap: onTap, child: AnhVideo(v: v, daDich: daDich)),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(radius: 17, backgroundColor: MauYt.o, child: Text(v.kenh.isEmpty ? '' : v.kenh.characters.first.toUpperCase(), style: const TextStyle(color: MauYt.chu, fontSize: 14))),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              onTap: onTap,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(v.ten, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, height: 1.35)),
                if (phu.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text(phu, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: MauYt.chuPhu))),
              ]),
            ),
          ),
          if (cuoi != null) cuoi!,
          NutMenu(v: v),
        ]),
      ]),
    );
  }
}

// ================= TÌM KIẾM =================
class ManHinhTim extends StatefulWidget {
  final String goc, dich;
  final String? tuKhoa; // 1.7.3 C4: mở từ hàng chủ đề → tìm luôn
  const ManHinhTim({super.key, this.goc = 'en', this.dich = 'vi', this.tuKhoa});
  @override
  State<ManHinhTim> createState() => _ManHinhTimState();
}

class _ManHinhTimState extends State<ManHinhTim> {
  final _o = TextEditingController();
  final _cuon = ScrollController();
  List<String> _ls = [];
  List<String> _goiY = [];
  List<VideoYt>? _kq; // null = chưa tìm (đang hiện gợi ý)
  String? _tiep;
  String _loi = '';
  bool _dangTai = false;
  Timer? _hen;
  int _luotGoiY = 0;
  LocTimK _loc = LocTimK(); // 1.7.3.8: bộ lọc tìm của YouTube (thay lọc thời lượng trong máy)
  List<KenhTimK> _kenh = [];
  List<DsPhatYt> _dsPhat = [];

  String _daTim = '';

  @override
  void initState() {
    super.initState();
    LichSu.docTim().then((d) => mounted ? setState(() => _ls = d) : null);
    final k = widget.tuKhoa;
    if (k != null && k.trim().isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _gui(k) : null);
    _cuon.addListener(() {
      if (_kq != null && _cuon.hasClients && _cuon.position.pixels > _cuon.position.maxScrollExtent - 900) _tim(tiep: true);
    });
  }

  @override
  void dispose() {
    _hen?.cancel();
    _o.dispose();
    _cuon.dispose();
    super.dispose();
  }

  void _go(String s) {
    _hen?.cancel();
    setState(() => _kq = null);
    final q = s.trim();
    if (q.isEmpty || maVideo(q) != null) {
      setState(() => _goiY = []);
      return;
    }
    _hen = Timer(const Duration(milliseconds: 250), () async {
      final luot = ++_luotGoiY;
      final g = await NguonYt.goiY(q);
      if (mounted && luot == _luotGoiY) setState(() => _goiY = g); // U4
    });
  }

  Future<void> _gui(String s) async {
    final q = s.trim();
    if (q.isEmpty) return;
    final id = maVideo(q);
    if (id != null) {
      HopDen.thaoTac('Dán link video $id');
      await moVideoYt(context, VideoYt(id: id), goc: widget.goc, dich: widget.dich); // U3
      return;
    }
    _o.text = q;
    FocusScope.of(context).unfocus();
    await LichSu.ghiTim(q);
    _ls = await LichSu.docTim();
    _daTim = q;
    HopDen.thaoTac('Tìm "$q"');
    if (!mounted) return; // soát code: rời trang khi đang ghi lịch sử
    setState(() {
      _kq = [];
      _kenh = [];
      _dsPhat = [];
      _tiep = null;
    });
    await _tim();
  }

  /// 1.7.3.8 (6): tìm bằng giọng nói.
  Future<void> _ngheGiong() async {
    HopDen.thaoTac('Tìm bằng giọng nói');
    try {
      final r = await DongCo.kenh.invokeMethod<Map>('ngheGiong');
      final chu = (r?['chu'] as String?)?.trim() ?? '';
      if (r?['loi'] != null && mounted) {
        baoNhe(context, '${r!['loi']}');
        return;
      }
      if (chu.isEmpty || !mounted) return;
      HopDen.ghi('TT', 'Giọng nói → "$chu"');
      await _gui(chu);
    } catch (e) {
      HopDen.loi('Nhận giọng: $e');
    }
  }

  /// 1.7.3.8 (1–5): bảng bộ lọc. Áp dụng → tìm lại trên YouTube.
  Future<void> _moLocTim() async {
    HopDen.thaoTac('Mở bộ lọc tìm');
    final tam = _loc.chep();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF2A2B30),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Theme(
        data: chuDeToi(),
        child: StatefulBuilder(builder: (ctx, dat) {
          Widget nhom(String ten, List<Widget> nut) => Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(ten, style: const TextStyle(fontSize: 13, color: MauYt.chuPhu)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: nut),
                ]),
              );
          Widget nut(String khoa, String chu, bool on, VoidCallback bam) => ChoiceChip(
              key: Key(khoa),
              label: Text(chu),
              selected: on,
              showCheckmark: false,
              selectedColor: MauK.tim, // 1.7.6: đang chọn = tím
              labelStyle: TextStyle(color: on ? MauYt.nen : MauYt.chu, fontWeight: on ? FontWeight.w600 : FontWeight.w500),
              onSelected: (_) => dat(bam));
          List<Widget> mot(String k, List<String> ten, int dang, void Function(int) dat2) =>
              [for (var i = 0; i < ten.length; i++) nut('loc_${k}_$i', ten[i], dang == i, () => dat2(i))];
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(child: Container(width: 36, height: 4, margin: const EdgeInsets.only(top: 10, bottom: 6), decoration: BoxDecoration(color: const Color(0xFF55565C), borderRadius: BorderRadius.circular(2)))),
                const Padding(padding: EdgeInsets.fromLTRB(20, 4, 20, 0), child: Text(Chu.boLocTim, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: MauYt.chu))),
                Flexible(
                  child: SingleChildScrollView(
                    key: const Key('bangLocTim'),
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      nhom(Chu.locLoai, mot('loai', LocTimK.tenLoai, tam.loai, (i) => tam.loai = i)),
                      nhom(Chu.locThoiLuong, mot('dai', LocTimK.tenDai, tam.dai, (i) => tam.dai = i)),
                      nhom(Chu.locNgay, mot('ngay', LocTimK.tenNgay, tam.ngay, (i) => tam.ngay = i)),
                      nhom(Chu.locUuTien, mot('uu', LocTimK.tenUu, tam.uu, (i) => tam.uu = i)),
                      nhom(Chu.locDacDiem, [
                        for (final (k, t) in LocTimK.tenDac) nut('loc_dac_$k', t, tam.dac.contains(k), () => tam.dac.contains(k) ? tam.dac.remove(k) : tam.dac.add(k)),
                      ]),
                    ]),
                  ),
                ),
                const Divider(height: 1, color: Color(0xFF3A3B40)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: Row(children: [
                    Expanded(
                        child: OutlinedButton(
                            key: const Key('locDatLai'),
                            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46), shape: const StadiumBorder(), foregroundColor: MauYt.chu, side: const BorderSide(color: MauYt.chuPhu)),
                            onPressed: () => dat(() {
                                  tam
                                    ..loai = 0
                                    ..dai = 0
                                    ..ngay = 0
                                    ..uu = 0
                                    ..dac.clear();
                                }),
                            child: const Text(Chu.datLai))),
                    const SizedBox(width: 10),
                    Expanded(
                        child: FilledButton(
                            key: const Key('locApDung'),
                            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46), shape: const StadiumBorder(), backgroundColor: MauYt.chu, foregroundColor: MauYt.nen),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text(Chu.apDung, style: TextStyle(fontWeight: FontWeight.w600)))),
                  ]),
                ),
              ]),
            ),
          );
        }),
      ),
    );
    if (ok != true || !mounted) return;
    HopDen.thaoTac('Áp dụng bộ lọc: ${tam.moTa}');
    setState(() => _loc = tam);
    if (_daTim.isNotEmpty) await _gui(_daTim);
  }

  Widget _dongKenh(KenhTimK k) => ListTile(
        key: Key('kqKenh_${k.url}'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: CircleAvatar(radius: 26, backgroundColor: MauYt.o, backgroundImage: k.anh.isEmpty ? null : NetworkImage(k.anh), child: k.anh.isEmpty ? const Icon(Icons.person) : null),
        title: Text(k.ten, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text([if (k.sub > 0) '${luotXem(k.sub).replaceAll(' lượt xem', '')} ${Chu.nguoiDangKy}', if (k.so > 0) '${k.so} ${Chu.video}'].join(' · '),
            style: const TextStyle(color: MauYt.chuPhu, fontSize: 12.5)),
        trailing: const Icon(Icons.chevron_right, color: MauYt.chuPhu),
        onTap: () {
          HopDen.thaoTac('Kết quả tìm → kênh ${k.ten}');
          Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ManHinhKenh(kenh: k.kenh, goc: widget.goc, dich: widget.dich)));
        },
      );

  // 1.9.9 L2B-4: mạng chậm, tìm từ mới (hoặc đổi/bỏ bộ lọc) khi lần trước chưa về → trước đây lần mới bị bỏ, ô ghi từ mới
  //  mà kết quả là từ cũ. Giờ: lần tìm mới luôn chạy, kết quả về muộn của lần cũ bị bỏ qua. (Tải trang sau vẫn chờ.)
  int _luotTim = 0;

  Future<void> _tim({bool tiep = false}) async {
    if ((tiep && _dangTai) || (tiep && _tiep == null)) return;
    final luot = ++_luotTim;
    setState(() {
      _dangTai = true;
      _loi = '';
    });
    final t0 = DateTime.now();
    final r = await NguonYt.timLoc(_daTim, _loc, trang: tiep ? _tiep : null);
    if (!mounted || luot != _luotTim) return;
    if (NguonYt.vuaBoLoc) baoNhe(context, Chu.locTamHong);
    HopDen.ghi('TT',
        'Tìm "$_daTim"${tiep ? ' trang sau' : ''} (lọc: ${_loc.moTa}): ${r.ds.length} video, ${r.kenh.length} kênh, ${r.dsPhat.length} danh sách sau ${DateTime.now().difference(t0).inMilliseconds}ms');
    setState(() {
      _dangTai = false;
      if (r.loi.isNotEmpty) {
        _loi = r.loi;
        return;
      }
      _kenh = tiep ? [..._kenh, ...r.kenh.where((k) => !_kenh.any((c) => c.url == k.url))] : r.kenh;
      _dsPhat = tiep ? [..._dsPhat, ...r.dsPhat.where((d) => !_dsPhat.any((c) => c.url == d.url))] : r.dsPhat;
      final moi = LocVideo.loc(r.ds).map(LocVideo.daLam).toList();
      _kq = tiep ? [...?_kq, ...moi.where((v) => !_kq!.any((c) => c.id == v.id))] : moi;
      final dang = _kq!;
      LocVideo.lamDep(dang).then((x) {
        if (mounted && identical(_kq, dang)) setState(() => _kq = x);
      });
      _tiep = r.tiep;
    });
  }

  Future<void> _xoaHetTim() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: const Text(Chu.hoiXoaHetTim),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text(Chu.huy)),
          TextButton(key: const Key('dongYXoaTim'), style: TextButton.styleFrom(foregroundColor: Theme.of(c).colorScheme.error), onPressed: () => Navigator.pop(c, true), child: const Text(Chu.xoaHet)),
        ],
      ),
    );
    if (ok != true) return;
    await LichSu.xoaHetTim();
    if (mounted) setState(() => _ls = []);
  }

  @override
  Widget build(BuildContext context) {
    final q = _o.text.trim().toLowerCase();
    final dsGoiY = [
      ..._ls.where((s) => q.isEmpty || s.toLowerCase().contains(q)).map((s) => (s, true)),
      ..._goiY.where((g) => !_ls.any((s) => s.toLowerCase() == g.toLowerCase())).map((g) => (g, false)),
    ].take(10).toList();
    final duoi = MediaQuery.paddingOf(context).bottom;
    return Theme(
      data: chuDeToi(),
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 12, 10),
              child: Row(children: [
                IconButton(tooltip: 'Quay lại', icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.of(context).maybePop()),
                Expanded(
                  child: TextField(
                    key: const Key('oTim'),
                    controller: _o,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    onChanged: _go,
                    onSubmitted: _gui,
                    style: const TextStyle(fontSize: 15),
                    decoration: InputDecoration(
                      hintText: Chu.timHoacDan,
                      hintStyle: const TextStyle(color: MauYt.chuPhu),
                      prefixIcon: const Icon(Icons.search, color: MauYt.chuPhu),
                      suffixIcon: _o.text.isEmpty
                          ? null
                          : IconButton(tooltip: 'Xoá chữ', icon: const Icon(Icons.close, color: MauYt.chuPhu), onPressed: () {
                              _o.clear();
                              _go('');
                            }),
                      filled: true,
                      fillColor: MauYt.o,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                IconButton(key: const Key('nutGiong'), tooltip: Chu.timBangGiong, icon: const Icon(Icons.mic_none), onPressed: _ngheGiong),
                Badge(
                  isLabelVisible: !_loc.trong,
                  smallSize: 8,
                  backgroundColor: MauK.tim, // 1.7.6: bộ lọc đang bật = tím
                  child: IconButton(key: const Key('nutLocTim'), tooltip: Chu.boLocTim, icon: const Icon(Icons.tune), onPressed: _moLocTim),
                ),
              ]),
            ),
            if (!_loc.trong)
              SizedBox(
                height: 44,
                child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(12, 0, 12, 8), children: [
                  for (final (k, t) in _loc.dangBat)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: InputChip(
                        key: Key('locDang_$k'),
                        label: Text(t),
                        labelStyle: const TextStyle(color: MauK.tim, fontSize: 13),
                        backgroundColor: MauK.timNen,
                        side: BorderSide.none,
                        deleteIconColor: MauK.tim,
                        onDeleted: () {
                          HopDen.thaoTac('Bỏ lọc: $t');
                          setState(() => _loc.bo(k));
                          if (_daTim.isNotEmpty) _gui(_daTim);
                        },
                      ),
                    ),
                ]),
              ),
            Expanded(
              child: _kq == null
                  ? ListView(
                      key: const Key('dsGoiY'),
                      padding: EdgeInsets.only(bottom: duoi + (PhienPhat.ban.coMini ? 84 : 16)),
                      children: [
                        if (q.isEmpty && _ls.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
                            child: Row(children: [
                              const Expanded(child: Text(Chu.lichSuTim, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: MauYt.chuPhu))),
                              TextButton(key: const Key('xoaHetTim'), onPressed: _xoaHetTim, child: const Text(Chu.xoaHet)),
                            ]),
                          ),
                        for (final (s, cu) in dsGoiY)
                          ListTile(
                            key: cu ? Key('daTim_$s') : null,
                            leading: Icon(cu ? Icons.history : Icons.search, color: MauYt.chuPhu),
                            title: Text(s, style: const TextStyle(fontSize: 15)),
                            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                              if (cu)
                                IconButton(
                                  key: Key('xoaTim_$s'),
                                  tooltip: Chu.xoa,
                                  icon: const Icon(Icons.close, size: 20, color: MauYt.chuPhu),
                                  onPressed: () async {
                                    await LichSu.xoaTim(s);
                                    final ls = await LichSu.docTim();
                                    if (mounted) setState(() => _ls = ls);
                                  },
                                ),
                              IconButton(
                                tooltip: 'Đưa lên ô tìm',
                                icon: const Icon(Icons.north_west, size: 20, color: MauYt.chuPhu),
                                onPressed: () {
                                  _o.text = s;
                                  _o.selection = TextSelection.collapsed(offset: s.length);
                                  _go(s);
                                },
                              ),
                            ]),
                            onTap: () => _gui(s),
                          ),
                      ],
                    )
                  : ListView(
                      key: const Key('dsKetQua'),
                      controller: _cuon,
                      padding: EdgeInsets.only(bottom: duoi + (PhienPhat.ban.coMini ? 84 : 16)),
                      children: [
                        if (_loi.isNotEmpty && _kq!.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(children: [
                              Text(_loi == 'chanTuoi' ? Chu.chanTuoi : Chu.khongTai, textAlign: TextAlign.center, style: const TextStyle(color: MauYt.chuPhu)), // 1.9.7
                              const SizedBox(height: 8),
                              OutlinedButton(onPressed: _tim, child: const Text(Chu.thuLai)),
                            ]),
                          ),
                        if (_kq!.isEmpty && _kenh.isEmpty && _dsPhat.isEmpty && !_dangTai && _loi.isEmpty)
                          const Padding(padding: EdgeInsets.all(32), child: Text(Chu.khongThay, textAlign: TextAlign.center, style: TextStyle(color: MauYt.chuPhu))),
                        for (final k in _kenh) _dongKenh(k),
                        for (final d in _dsPhat) Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6), child: DongDsPhat(d: d, goc: widget.goc, dich: widget.dich)),
                        // CM2: màn rộng → kết quả xếp lưới thay vì mỗi thẻ chiếm cả bề ngang
                        if (CoMan.rong(context))
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: LayoutBuilder(builder: (_, c) {
                              final cot = CoMan.soCot(c.maxWidth + 40).clamp(2, 4);
                              return Wrap(children: [
                                for (final v in _kq!) SizedBox(width: (c.maxWidth / cot).floorToDouble(), child: TheVideo(v: v, onTap: () => moVideoYt(context, v, goc: widget.goc, dich: widget.dich))),
                              ]);
                            }),
                          )
                        else
                          for (final v in _kq!) TheVideo(v: v, onTap: () => moVideoYt(context, v, goc: widget.goc, dich: widget.dich)),
                        if (_dangTai) const _DangTai(),
                      ],
                    ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// 1.7.7: nhãn đỏ "TRỰC TIẾP" trên ảnh video đang phát trực tiếp.
class NhanLive extends StatelessWidget {
  const NhanLive({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: const Color(0xFFC42A31), borderRadius: BorderRadius.circular(4)),
        child: const Text(Chu.nhanLive, style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
      );
}
