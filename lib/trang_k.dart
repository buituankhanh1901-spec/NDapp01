// TRANG YOUTUBE KIỂU K (1.7.3). Mẫu đã duyệt: https://claude.ai/artifact/Rz2c2XA49SkFwxvCaKEXNc
// Thanh 4 thẻ: Trang chủ, Clip, Kênh, Của tôi. Lỗi dự kiến C1–C9 trong KE-HOACH-1.7.3.md; bài kiểm tra test/trang_k_test.dart.
//  C1 thanh thẻ không bị thanh điều hướng điện thoại che; thanh phát nhỏ nằm ngay trên nó (ThanhPhatNho.chanDuoi)
//  C2 trang chủ: video nổi bật + hàng Xem tiếp / Kênh bạn theo dõi / Thịnh hành / Đã dịch
//  C3 hàng lỗi / trống → ẩn hàng; tất cả trống mà có lỗi → chữ báo + Thử lại
//  C4 chủ đề → màn tìm với từ khoá chủ đề
//  C5 Clip: lướt dọc video ngắn; chạm → xem
//  C6 Kênh: dải kênh + video mới của kênh theo dõi
//  C7 Của tôi: Lịch sử (tạm dừng ghi), Xem sau, Đã tải, Sổ từ, Đã dịch, Hộp đen, Lọc đề xuất
//  C9 Đề xuất sạch (mặc định tắt): ẩn Shorts + tiêu đề giật tít
import 'man_cho.dart' show kPhienBan;
import 'dart:async';
import 'package:flutter/material.dart';
import 'bao_nhe.dart';
import 'anh_mang.dart';
import 'co_man.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cau_hinh.dart';
import 'chu.dart';
import 'man_thu_vien.dart' show OThuVien, moTep;
import 'thu_vien.dart' show ThuVienApi;
import 'dong_co.dart';
import 'hop_den.dart';
import 'ung_ho.dart' show NutUngHoDap;
import 'tim_kenh.dart';
import 'hop_den_sheet.dart';
import 'k_dich_vu.dart';
import 'kenh_theo_doi.dart';
import 'man_hinh_kenh.dart';
import 'man_hinh_youtube.dart' show ManHinhTim, moVideoYt, chuDeToi, NhanLive;
import 'menu_video.dart' show ManHinhDanhSach, ManHinhSoTay, moBangLuu, moMenuVideo;
import 'phien_phat.dart';
import 'khung_phat_goc.dart' show CoThoiLuong, taoKhungMacDinh;
import 'man_hinh_video.dart' show gioPhut;
import 'trinh_phat.dart' show KhungPhat;
import 'thanh_phat_nho.dart';
import 'youtube.dart';
import 'tai_khoan.dart';
import 'logo.dart';
import 'the_tai_khoan.dart';

class MauK {
  static const nen = Color(0xFF141416);
  static const the = Color(0xFF1F2024);
  static const the2 = Color(0xFF26272C);
  static const vien = Color(0xFF2A2A2E);
  static const chu = Color(0xFFF2F2F2);
  static const phu = Color(0xFFB8B8BE); // 9,3:1 trên nền
  static const mo = Color(0xFF9A9AA0); // 6,6:1
  // 1.7.6 BẢNG MÀU THEO LOGO VẸT — mỗi màu MỘT vai trò (sửa màu chỉ sửa ở đây):
  //  tím (nền logo)   = thương hiệu, trạng thái ĐANG CHỌN / ĐANG BẬT (thẻ dưới, chủ đề, nút Dịch đang bật)
  //  xanh lá (lông)   = TIẾN ĐỘ phát (thanh tua, vạch đã xem, thanh phát nhỏ)
  //  cam (mỏ vẹt)     = GIỌNG CON VẸT: mọi thứ thuộc về dịch (nhãn "Đã dịch", đang dịch, câu dịch, sổ từ) + tải về
  //  đỏ               = chỉ cho lỗi, xoá, tim yêu thích
  static const tim = Color(0xFFB48CFF); // 7,1:1 trên nền
  static const timNen = Color(0xFF3A2A5C); // nền thẻ đang chọn; chữ tím trên đó 6:1
  static const timDam = Color(0xFF6A3FC0); // nền nút đặc, chữ trắng 6,8:1
  static const tienDo = Color(0xFF65B53F); // 7,2:1
  static const cam = Color(0xFFF08A3C); // 7,4:1
  static const camNen = Color(0xFF3A2414); // chữ cam trên đó 5,8:1
  static const camMo = Color(0xFFC77A3E); // 5,5:1
  static const doK = Color(0xFFE5484D);
}

const kCaoThanhThe = 60.0;

/// C9: Đề xuất sạch (mặc định TẮT).
class DeXuatSach {
  static bool bat = false;
  static final doi = ValueNotifier<int>(0); // 1.9.9 L2B-18: đổi công tắc → Trang chủ tải lại ngay
  static Future<void> nap() async {
    try {
      bat = (await SharedPreferences.getInstance()).getBool('deXuatSach') ?? false;
    } catch (_) {}
    await AnK.nap();
  }

  static Future<void> dat(bool b) async {
    bat = b;
    HopDen.thaoTac('Đề xuất sạch: $b');
    try {
      await (await SharedPreferences.getInstance()).setBool('deXuatSach', b);
    } catch (_) {}
    doi.value++;
  }

  static List<VideoYt> loc(List<VideoYt> ds) {
    final con = AnK.loc(ds); // mục 8: video / kênh đã báo "không quan tâm"
    return bat ? con.where((v) => !v.ngan && !laGiatTit(v.ten)).toList() : con;
  }
}

class TrangK extends StatefulWidget {
  final String goc, dich;
  final int tabDau;
  const TrangK({super.key, this.goc = 'en', this.dich = 'vi', this.tabDau = 0});
  @override
  State<TrangK> createState() => _TrangKState();
}

class _TrangKState extends State<TrangK> {
  late int _tab = widget.tabDau;
  final _daMo = <int>{};
  StreamSubscription<String>? _nghe;
  static int _soTrang = 0; // số trang K đang mở (thay trang cũ bằng trang mới trong cùng khung hình)

  /// C1: báo cho thanh phát nhỏ sau khi vẽ xong khung hình (không đổi giá trị giữa lúc đang dựng giao diện).
  static void _baoChanDuoi() => WidgetsBinding.instance.addPostFrameCallback((_) {
        ThanhPhatNho.chanDuoi.value = _soTrang > 0 ? kCaoThanhThe : 0;
      });

  @override
  void initState() {
    super.initState();
    _daMo.add(_tab);
    _soTrang++;
    _baoChanDuoi();
    TaiVeK.ban.nap();
    _nghe = TaiVeK.ban.suKien.stream.listen((s) {
      if (mounted) baoNhe(context, s);
    });
  }

  @override
  void dispose() {
    _nghe?.cancel();
    _soTrang--;
    _baoChanDuoi();
    super.dispose();
  }

  void _chon(int i) {
    if (i == _tab) return;
    HopDen.thaoTac('Thẻ dưới: ${const ['Trang chủ', 'Clip', 'Kênh', 'Của tôi'][i]}');
    setState(() {
      _tab = i;
      _daMo.add(i);
    });
  }

  @override
  Widget build(BuildContext context) {
    final duoi = MediaQuery.paddingOf(context).bottom;
    Widget nut(int i, IconData ic, String chu) => Expanded(
          child: InkWell(
            key: Key('theK_$i'),
            onTap: () => _chon(i),
            child: SizedBox(
              height: kCaoThanhThe,
              // chữ hệ thống phóng to → thu cả nút cho vừa thanh, không tràn
              child: FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisSize: MainAxisSize.min, children: [
                // 1.7.6: thẻ đang chọn = viên tím (màu thương hiệu từ logo)
                Container(
                  width: 56,
                  height: 30,
                  decoration: BoxDecoration(color: _tab == i ? MauK.timNen : null, borderRadius: BorderRadius.circular(15)),
                  child: Icon(ic, size: 24, color: _tab == i ? MauK.tim : MauK.phu),
                ),
                const SizedBox(height: 3),
                Text(chu, style: TextStyle(fontSize: 11.5, color: _tab == i ? MauK.chu : MauK.phu, fontWeight: _tab == i ? FontWeight.w600 : FontWeight.w400)),
              ])),
            ),
          ),
        );
    Widget trang(int i, Widget Function() tao) => _daMo.contains(i) ? tao() : const SizedBox.shrink();
    final ben = CoMan.thanhBen(context); // CM3
    Widget nutBen(int i, IconData ic, String chu) => InkWell(
          key: Key('theK_$i'),
          onTap: () => _chon(i),
          child: SizedBox(
            width: 84,
            height: 64,
            child: FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 52,
                height: 30,
                decoration: BoxDecoration(color: _tab == i ? MauK.timNen : null, borderRadius: BorderRadius.circular(15)),
                child: Icon(ic, size: 22, color: _tab == i ? MauK.tim : MauK.phu),
              ),
              const SizedBox(height: 4),
              Text(chu, style: TextStyle(fontSize: 11.5, color: _tab == i ? MauK.chu : MauK.phu, fontWeight: _tab == i ? FontWeight.w600 : FontWeight.w400)),
            ])),
          ),
        );
    final the = [
      (0, Icons.home_outlined, Chu.kTrangChu),
      (1, Icons.play_circle_outline, Chu.kClip),
      (2, Icons.subscriptions_outlined, Chu.kKenh),
      (3, Icons.person_outline, Chu.kCuaToi),
    ];
    return Theme(
      data: chuDeToi(),
      child: Scaffold(
        backgroundColor: MauK.nen,
        body: Row(children: [
          if (ben)
            Container(
              key: const Key('thanhTheBenK'),
              padding: EdgeInsets.only(left: MediaQuery.paddingOf(context).left),
              decoration: const BoxDecoration(color: MauK.nen, border: Border(right: BorderSide(color: MauK.the2))),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [for (final t in the) nutBen(t.$1, t.$2, t.$3)]),
            ),
          Expanded(child: Stack(children: [
          IndexedStack(index: _tab, children: [
            trang(0, () => _TrangChu(goc: widget.goc, dich: widget.dich)),
            trang(1, () => _TrangClip(goc: widget.goc, dich: widget.dich, dangXem: _tab == 1)),
            trang(2, () => _TrangKenh(goc: widget.goc, dich: widget.dich)),
            trang(3, () => _TrangToi(goc: widget.goc, dich: widget.dich)),
          ]),
          // 1.7.3.2: dải nền dưới thanh trạng thái → nội dung cuộn lên không chen chữ vào giờ, pin
          Positioned(top: 0, left: 0, right: 0, height: MediaQuery.paddingOf(context).top, child: const IgnorePointer(child: ColoredBox(key: Key('daiTrangThai'), color: Color(0xF2141416)))),
        ])),
        ]),
        bottomNavigationBar: ben ? null : Container(
          key: const Key('thanhTheK'),
          padding: EdgeInsets.only(bottom: duoi),
          decoration: const BoxDecoration(color: MauK.nen, border: Border(top: BorderSide(color: MauK.the2))),
          child: Row(children: [
            nut(0, Icons.home_outlined, Chu.kTrangChu),
            nut(1, Icons.play_circle_outline, Chu.kClip),
            nut(2, Icons.subscriptions_outlined, Chu.kKenh),
            nut(3, Icons.person_outline, Chu.kCuaToi),
          ]),
        ),
      ),
    );
  }
}

/// Khoảng chừa cuối danh sách cho thanh phát nhỏ.
double chuaCuoi() => PhienPhat.ban.coMini ? 70 : 12;

// ====================== Ô VIDEO, TIÊU ĐỀ HÀNG ======================
class OVideoK extends StatelessWidget {
  final VideoYt v;
  final double rong;
  final double phan; // 0..1 đã xem
  final VoidCallback onTap;
  final bool daDich;
  final bool coMenu; // 1.7.3.2: nút ⋮ + giữ lâu → Phát tiếp theo, Thêm vào danh sách phát, Xem sau…
  final String goc, dich;
  const OVideoK({super.key, required this.v, required this.onTap, this.rong = 150, this.phan = 0, this.daDich = false, this.coMenu = true, this.goc = 'en', this.dich = 'vi'});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: rong,
        child: InkWell(
          key: Key('oK_${v.id}'),
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          onLongPress: coMenu ? () => moMenuVideo(context, v, goc: goc, dich: dich) : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(fit: StackFit.expand, children: [
                  AnhMang(v.anhNho, nen: MauK.the2),
                  if (v.live) const Positioned(left: 5, bottom: 5, child: NhanLive()),
                  if (v.giay > 0)
                    Positioned(
                        right: 5,
                        bottom: 5,
                        child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.82), borderRadius: BorderRadius.circular(4)),
                            child: Text(doDai(v.giay), style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600)))),
                  if (daDich)
                    Positioned(
                        left: 5,
                        top: 5,
                        child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(color: MauK.camNen, borderRadius: BorderRadius.circular(4)),
                            child: const Text(Chu.daDich, style: TextStyle(color: MauK.cam, fontSize: 11.5, fontWeight: FontWeight.w700)))),
                  if (phan > 0) Positioned(left: 0, bottom: 0, height: 3, width: rong * phan.clamp(0.0, 1.0), child: const ColoredBox(color: MauK.tienDo)),
                ]),
              ),
            ),
            const SizedBox(height: 6),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(v.ten, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, height: 1.3, color: MauK.chu)),
                if (v.kenh.isNotEmpty) Text(v.kenh, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: MauK.phu)),
              ])),
              if (coMenu && v.ten.isNotEmpty) NutMenuK(v: v, goc: goc, dich: dich),
            ]),
          ]),
        ),
      );
}

class HangK extends StatelessWidget {
  final String ten;
  final String? phai;
  final VoidCallback? bamPhai;
  final List<Widget> o;
  final double cao;
  const HangK({super.key, required this.ten, required this.o, this.phai, this.bamPhai, this.cao = 150});
  @override
  Widget build(BuildContext context) {
    // E2: chữ hệ thống to → hàng cao thêm cho 2 dòng tên + tên kênh, không tràn
    final to = (MediaQuery.textScalerOf(context).scale(13) / 13 - 1).clamp(0.0, 2.0);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
          child: Row(children: [
            Expanded(child: Text(ten, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: MauK.chu))),
            if (phai != null) TextButton(onPressed: bamPhai, child: Text(phai!, style: const TextStyle(fontSize: 13, color: MauK.phu))),
          ]),
        ),
        SizedBox(
          height: cao + to * 52,
          child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: o.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) => o[i]),
        ),
      ]);
  }
}

// ====================== TRANG CHỦ ======================
class _TrangChu extends StatefulWidget {
  final String goc, dich;
  const _TrangChu({required this.goc, required this.dich});
  @override
  State<_TrangChu> createState() => _TrangChuState();
}

class _TrangChuState extends State<_TrangChu> {
  List<VideoYt>? _dx;
  List<VideoYt> _th = [];
  List<MucDaXem> _ls = [];
  List<VideoYt> _daDich = [];
  Set<String> _luu = {};
  String _loi = '';
  bool _dangTai = true;
  int _luotTai = 0; // bấm Thử lại / kéo làm mới giữa chừng → bỏ kết quả lượt cũ
  bool _cu = false; // đang hiện danh sách lần trước

  static const _chuDe = [Chu.kTatCa, 'Lịch sử', 'Khoa học', 'Kinh doanh', 'Âm nhạc', 'Học tiếng Anh', 'Công nghệ'];

  @override
  void initState() {
    super.initState();
    AnK.doi.addListener(_anDoi);
    DeXuatSach.doi.addListener(_sachDoi);
    _tai();
  }

  void _sachDoi() {
    if (mounted) _tai();
  }

  @override
  void dispose() {
    AnK.doi.removeListener(_anDoi);
    DeXuatSach.doi.removeListener(_sachDoi);
    super.dispose();
  }

  /// Mục 8: vừa báo "không quan tâm" → bỏ ngay khỏi các hàng đang hiện.
  void _anDoi() {
    if (!mounted) return;
    setState(() {
      if (_dx != null) _dx = AnK.loc(_dx!);
      _th = AnK.loc(_th);
    });
  }

  static const _choToiDa = Duration(seconds: 15); // mạng chậm / YouTube không trả lời → thôi chờ (đã có danh sách cũ hiện sẵn)

  /// 1.7.3.5: hiện dần — phần trong máy (Xem tiếp, Đã dịch) hiện ngay; phần cần mạng (Đề xuất, Thịnh hành)
  /// hiện khi về tới, mỗi phần chờ tối đa 25 giây. Hộp đen ghi thời gian + lỗi từng phần.
  Future<void> _tai() async {
    final luot = ++_luotTai;
    setState(() {
      _dangTai = true;
      _loi = '';
    });
    final t0 = DateTime.now();
    String ms() => '${DateTime.now().difference(t0).inMilliseconds}ms';
    try {
      await DeXuatSach.nap();
      await LocVideo.nap();
      final ls = await LichSu.doc();
      final bd = await NguonYt.dsBanDich().timeout(const Duration(seconds: 5), onTimeout: () => const []);
      final luu = await KhoRieng.xemSau();
      if (!mounted || luot != _luotTai) return;
      final daDichId = {for (final b in bd) b.id};
      setState(() {
        _ls = ls;
        _daDich = [for (final m in ls) if (daDichId.contains(m.v.id)) m.v];
        _luu = {for (final v in luu) v.id};
      });
    } catch (e) {
      HopDen.loi('Trang chủ K: phần trong máy lỗi: $e');
    }
    // BN1: danh sách lần trước hiện ngay
    final cuDx = await NhoTamK.doc('deXuat');
    final cuTh = await NhoTamK.doc('thinhHanh');
    if (mounted && luot == _luotTai) {
      setState(() {
        if (cuDx != null && (_dx == null || _dx!.isEmpty)) _dx = DeXuatSach.loc(LocVideo.loc(cuDx.ds));
        if (cuTh != null && _th.isEmpty) _th = DeXuatSach.loc(LocVideo.loc(cuTh.ds));
        _cu = cuDx != null || cuTh != null;
      });
      if (_cu) HopDen.ghi('TT', 'Trang chủ K: hiện danh sách lần trước (${cuDx?.ds.length ?? 0} đề xuất, ${cuTh?.ds.length ?? 0} thịnh hành) sau ${ms()}');
    }
    final dxF = NguonThem.deXuat().timeout(_choToiDa).then((dx) {
      if (!mounted || luot != _luotTai) return;
      final l = DeXuatSach.loc(LocVideo.loc(dx));
      if (dx.isNotEmpty) {
        setState(() => _dx = l);
        NhoTamK.ghi('deXuat', dx);
      }
      HopDen.ghi('TT', 'Trang chủ K: đề xuất ${l.length} sau ${ms()}');
      LocVideo.lamDep(l).then((x) => mounted && luot == _luotTai ? setState(() => _dx = x) : null);
    }).catchError((Object e) {
      HopDen.loi('Trang chủ K: đề xuất ${e is TimeoutException ? 'quá 15 giây không về' : 'lỗi: $e'} (${ms()})');
      if (mounted && luot == _luotTai) {
        setState(() {
          _dx ??= const [];
          if (_loi.isEmpty) _loi = 'đề xuất chưa về';
        });
      }
    });
    final thF = NguonYt.thinhHanh().timeout(_choToiDa).then((th) {
      if (!mounted || luot != _luotTai) return;
      setState(() {
        if (th.ds.isNotEmpty) _th = DeXuatSach.loc(LocVideo.loc(th.ds));
        if (th.loi.isNotEmpty) _loi = th.loi;
      });
      if (th.ds.isNotEmpty) NhoTamK.ghi('thinhHanh', th.ds);
      HopDen.ghi('TT', 'Trang chủ K: thịnh hành ${_th.length}${th.loi.isEmpty ? '' : ' (lỗi: ${th.loi})'} sau ${ms()}');
      LocVideo.lamDep(_th).then((x) => mounted && luot == _luotTai ? setState(() => _th = x) : null);
    }).catchError((Object e) {
      HopDen.loi('Trang chủ K: thịnh hành ${e is TimeoutException ? 'quá 15 giây không về' : 'lỗi: $e'} (${ms()})');
      if (mounted && luot == _luotTai) setState(() => _loi = e is TimeoutException ? 'hết giờ chờ' : '$e');
    });
    await Future.wait([dxF, thF]);
    if (!mounted || luot != _luotTai) return;
    setState(() => _dangTai = false);
    HopDen.ghi('TT', 'Trang chủ K: đề xuất ${_dx?.length ?? 0}, thịnh hành ${_th.length}, xem tiếp ${_ls.length}, đã dịch ${_daDich.length} (${ms()})');
  }


  void _mo(VideoYt v, {int ms = 0}) => moVideoYt(context, v, goc: widget.goc, dich: widget.dich, ms: ms);

  VideoYt? get _noiBat => (_dx?.isNotEmpty == true ? _dx!.first : null) ?? (_th.isNotEmpty ? _th.first : null);

  /// Lọc video (khôi phục từ bản cũ): ẩn Shorts, độ dài, dịch tiêu đề. Đóng bảng → tải lại.
  /// 1.9.3: máy dưới 430 thu nút icon từ 48 xuống 40 để hàng đầu trang không tràn.
  Widget _hangDau(Widget hang) => MediaQuery.sizeOf(context).width >= 430
      ? hang
      : IconButtonTheme(data: IconButtonThemeData(style: IconButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.all(8))), child: hang);

  /// 1.9.3: nút sang trang Dịch (màn đầu tiên của app); trang Dịch có nút ngược lại về đây.
  void _sangDich() {
    HopDen.thaoTac('Bấm sang trang Dịch');
    Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
  }

  void _moLoc() {
    HopDen.thaoTac('Mở lọc video');
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: const Color(0xFF2A2B30),
      builder: (ctx) => Theme(
        data: chuDeToi(),
        child: StatefulBuilder(
          builder: (ctx, dat) {
            Future<void> doi(void Function() f) async {
              dat(f);
              await LocVideo.luu();
            }

            return SafeArea(
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Padding(padding: EdgeInsets.fromLTRB(20, 12, 20, 4), child: Text(Chu.locVideo, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: MauK.chu))),
                  SwitchListTile(key: const Key('locShorts'), secondary: const Icon(Icons.smartphone), title: const Text(Chu.anShorts), value: LocVideo.anShorts, onChanged: (b) => doi(() => LocVideo.anShorts = b)),
                  const Padding(padding: EdgeInsets.fromLTRB(20, 8, 20, 6), child: Text(Chu.doDai, style: TextStyle(fontSize: 15, color: MauK.chu))),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                    child: Wrap(spacing: 8, runSpacing: 4, children: [
                      for (final (g, chu) in const [(0, Chu.tatCa), (1, Chu.duoi4), (2, Chu.tu4den20), (3, Chu.tren20)])
                        ChoiceChip(key: Key('doDai_$g'), label: Text(chu), selected: LocVideo.doDai == g, showCheckmark: false, onSelected: (_) => doi(() => LocVideo.doDai = g)),
                    ]),
                  ),
                  SwitchListTile(key: const Key('locDich'), secondary: const Icon(Icons.translate), title: const Text(Chu.dichTieuDe), value: LocVideo.dichTieuDe, onChanged: (b) => doi(() => LocVideo.dichTieuDe = b)),
                  if (AnK.video.isNotEmpty || AnK.kenh.isNotEmpty)
                    ListTile(
                      key: const Key('dongDaAn'),
                      leading: const Icon(Icons.not_interested),
                      title: Text('${Chu.daAnTom}: ${AnK.video.length} video, ${AnK.kenh.length} kênh'),
                      trailing: TextButton(key: const Key('boAnHet'), onPressed: () async {
                        await AnK.boHet();
                        dat(() {});
                      }, child: const Text(Chu.boAnHet)),
                    ),
                ]),
              ),
            );
          },
        ),
      ),
    ).then((_) => _tai());
  }

  Widget _hero(VideoYt v) {
    // CM2: màn rộng → ảnh đầu trang thấp lại để thấy được lưới video
    final caoMan = MediaQuery.sizeOf(context).height;
    final cao = MediaQuery.paddingOf(context).top + (CoMan.rong(context) ? (caoMan * 0.36).clamp(260.0, 420.0) : 420);
    final daLuu = _luu.contains(v.id);
    return SizedBox(
      key: const Key('heroK'),
      height: cao,
      child: Stack(fit: StackFit.expand, children: [
        AnhMang('https://i.ytimg.com/vi/${v.id}/hqdefault.jpg', nen: MauK.the2, choTai: false),
        const DecoratedBox(
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0, 0.22, 0.5, 1],
                    colors: [Color(0x99000000), Color(0x00000000), Color(0x00000000), MauK.nen]))),
        Positioned(
          left: 16,
          right: 4,
          top: MediaQuery.paddingOf(context).top + 6,
          child: _hangDau(Row(children: [
            const ClipOval(child: LogoVet(co: 32)), // 1.7.6: logo của bạn ở đầu trang
            const SizedBox(width: 10),
            const Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(Chu.tenApp, maxLines: 1, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: MauK.chu)))), // 1.9.3: máy hẹp không xuống dòng
            if (kHopDen) IconButton(tooltip: Chu.hopDen, icon: const Icon(Icons.bug_report_outlined, color: MauK.chu), onPressed: () => moHopDen(context)),
            NutUngHoDap(gon: MediaQuery.sizeOf(context).width < 430), // 1.9.3 mẫu A
            const SizedBox(width: 2),
            IconButton(key: const Key('nutLoc'), tooltip: Chu.locVideo, icon: const Icon(Icons.tune, color: MauK.chu), onPressed: _moLoc),
            IconButton(key: const Key('timK'), tooltip: Chu.kTim, icon: const Icon(Icons.search, color: MauK.chu), onPressed: () => _moTim()),
            IconButton(key: const Key('sangDich'), tooltip: Chu.sangDich, icon: const Icon(Icons.translate, color: MauK.chu), onPressed: _sangDich), // 1.9.3
          ])),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: MediaQuery.paddingOf(context).top + 56,
          height: 40,
          child: _hangChuDe(),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 14,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (v.kenh.isNotEmpty) Text(v.kenh.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.4, color: MauK.cam)),
            const SizedBox(height: 4),
            Text(v.ten, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 23, height: 1.15, fontWeight: FontWeight.w800, color: MauK.chu)),
            const SizedBox(height: 6),
            Text([doDai(v.giay), luotXem(v.xem), v.luc].where((s) => s.isNotEmpty).join(' · '), style: const TextStyle(fontSize: 13, color: Color(0xFFD0D0D4))),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                  child: SizedBox(
                      height: 46,
                      child: FilledButton.icon(
                          key: const Key('heroXem'),
                          style: FilledButton.styleFrom(backgroundColor: MauK.chu, foregroundColor: MauK.nen, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                          onPressed: () => _mo(v),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text(Chu.kXem, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700))))),
              const SizedBox(width: 10),
              Expanded(
                  child: SizedBox(
                      height: 46,
                      child: FilledButton.icon(
                          key: const Key('heroLuu'),
                          style: FilledButton.styleFrom(backgroundColor: const Color(0xB3505056), foregroundColor: MauK.chu, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                          onPressed: () async {
                            final co = await KhoRieng.doiXemSau(v);
                            if (!mounted) return;
                            setState(() => co ? _luu.add(v.id) : _luu.remove(v.id));
                          },
                          icon: Icon(daLuu ? Icons.bookmark : Icons.bookmark_border),
                          label: Text(daLuu ? Chu.kDaLuu : Chu.kLuu, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))))),
              const SizedBox(width: 8),
              SizedBox(
                  width: 46,
                  height: 46,
                  child: IconButton.filled(
                      key: const Key('heroMenu'),
                      tooltip: Chu.them,
                      style: IconButton.styleFrom(backgroundColor: const Color(0xB3505056), foregroundColor: MauK.chu, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                      onPressed: () => moMenuVideo(context, v, goc: widget.goc, dich: widget.dich),
                      icon: const Icon(Icons.more_vert))),
            ]),
          ]),
        ),
      ]),
    );
  }

  Future<void> _moTim({String? tuKhoa}) async {
    HopDen.thaoTac(tuKhoa == null ? 'Mở tìm kiếm' : 'Chủ đề: $tuKhoa');
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ManHinhTim(goc: widget.goc, dich: widget.dich, tuKhoa: tuKhoa)));
  }

  Widget _hangChuDe() => ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _chuDe.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => i == 0
                ? Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(color: MauK.tim, borderRadius: BorderRadius.circular(18)),
                    child: Text(_chuDe[i], style: const TextStyle(color: MauK.nen, fontWeight: FontWeight.w600, fontSize: 13)))
                : InkWell(
                    key: Key('chuDe_$i'),
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => _moTim(tuKhoa: _chuDe[i]),
                    child: Container(
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(color: const Color(0xB3141416), border: Border.all(color: const Color(0x59FFFFFF)), borderRadius: BorderRadius.circular(18)),
                        child: Text(_chuDe[i], style: const TextStyle(color: MauK.chu, fontSize: 13))),
                  ),
          );

  /// CM2: lưới video cho màn rộng (thay hàng cuộn ngang).
  Widget _luoi(String khoa, String ten, List<VideoYt> ds) => Column(key: Key(khoa), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 16, 8, 10), child: Text(ten, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: MauK.chu))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: LayoutBuilder(builder: (_, c) {
            final cot = CoMan.soCot(c.maxWidth);
            const khe = 14.0;
            final o = ((c.maxWidth - khe * (cot - 1)) / cot).floorToDouble();
            return Wrap(spacing: khe, runSpacing: 18, children: [for (final v in ds) OVideoK(v: v, rong: o, goc: widget.goc, dich: widget.dich, onTap: () => _mo(v))]);
          }),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    final rong = CoMan.rong(context);
    final khongHero = CoMan.thap(context); // CM4: màn thấp → không có ảnh lớn đầu trang
    final nb = khongHero ? null : _noiBat;
    final oRong = rong ? 220.0 : 150.0;
    final caoHang = rong ? oRong * 9 / 16 + 64 : 150.0;
    final dxCon = (_dx ?? const <VideoYt>[]).where((v) => v.id != nb?.id).toList();
    final xemTiep = _ls.where((m) => m.phan < 0.95).take(15).toList();
    final hang = <Widget>[
      if (xemTiep.isNotEmpty)
        HangK(key: const Key('hangXemTiep'), ten: Chu.xemTiep, cao: caoHang, o: [for (final m in xemTiep) OVideoK(v: m.v, rong: oRong, phan: m.phan, goc: widget.goc, dich: widget.dich, onTap: () => _mo(m.v, ms: m.ms))]),
      if (dxCon.isNotEmpty) HangK(key: const Key('hangDeXuat'), ten: Chu.deXuat, /* L2B-27: hàng này gồm video kênh theo dõi + video liên quan tới video vừa xem → tên cũ "Kênh bạn theo dõi" sai */ cao: caoHang, o: [for (final v in dxCon.take(20)) OVideoK(v: v, rong: oRong, goc: widget.goc, dich: widget.dich, onTap: () => _mo(v))]),
      if (_th.isNotEmpty && rong) _luoi('hangThinhHanh', Chu.thinhHanh, _th.where((v) => v.id != nb?.id).take(24).toList()),
      if (_th.isNotEmpty && !rong) HangK(key: const Key('hangThinhHanh'), ten: Chu.thinhHanh, cao: 190, o: [for (final v in _th.where((v) => v.id != nb?.id).take(20)) OVideoK(v: v, rong: 220, goc: widget.goc, dich: widget.dich, onTap: () => _mo(v))]),
      if (_daDich.isNotEmpty) HangK(key: const Key('hangDaDich'), ten: Chu.daDich, cao: caoHang, o: [for (final v in _daDich.take(15)) OVideoK(v: v, rong: oRong, daDich: true, goc: widget.goc, dich: widget.dich, onTap: () => _mo(v))]),
    ];
    return RefreshIndicator(
      onRefresh: _tai,
      child: ListView(key: const Key('dsTrangChuK'), padding: EdgeInsets.only(bottom: chuaCuoi()), children: [
        if (nb != null) _hero(nb) else SizedBox(height: MediaQuery.paddingOf(context).top + (khongHero ? 56 : 64), child: Align(alignment: Alignment.bottomLeft, child: Padding(padding: const EdgeInsets.fromLTRB(16, 0, 4, 4), child: _hangDau(Row(children: [const ClipOval(child: LogoVet(co: 32)), const SizedBox(width: 10), const Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(Chu.tenApp, maxLines: 1, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)))), NutUngHoDap(gon: MediaQuery.sizeOf(context).width < 430), const SizedBox(width: 2), IconButton(key: const Key('nutLoc'), tooltip: Chu.locVideo, icon: const Icon(Icons.tune), onPressed: _moLoc), IconButton(key: const Key('timK'), icon: const Icon(Icons.search), onPressed: _moTim), IconButton(key: const Key('sangDich'), tooltip: Chu.sangDich, icon: const Icon(Icons.translate), onPressed: _sangDich)]))))),
        if (nb == null && khongHero) SizedBox(height: 40, child: _hangChuDe()), // CM4: màn thấp vẫn có chủ đề
        if (_dangTai && nb == null && hang.isEmpty) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(strokeWidth: 2.5))),
        if (_dangTai && (nb != null || hang.isNotEmpty))
          const LinearProgressIndicator(key: Key('dangLamMoi'), minHeight: 2, color: MauK.cam, backgroundColor: Colors.transparent),
        if (!_dangTai && _loi.isNotEmpty && (nb != null || hang.isNotEmpty))
          Padding(
            key: const Key('chuaLamMoi'),
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
            child: Row(children: [
              const Icon(Icons.cloud_off, size: 16, color: MauK.phu),
              const SizedBox(width: 6),
              const Expanded(child: Text(Chu.kChuaLamMoi, style: TextStyle(fontSize: 12.5, color: MauK.phu))),
              TextButton(onPressed: _tai, child: const Text(Chu.thuLai)),
            ]),
          ),
        if (!_dangTai && hang.isEmpty && nb == null) // C3
          Padding(
            key: const Key('trangChuLoi'),
            padding: const EdgeInsets.all(32),
            child: Column(children: [
              Text(_loi.isNotEmpty ? (_loi.contains('chưa về') || _loi.contains('hết giờ') ? Chu.kMangCham : Chu.khongTai) : Chu.kChuaCoGi, textAlign: TextAlign.center, style: const TextStyle(color: MauK.phu, fontSize: 15)),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _tai, child: const Text(Chu.thuLai)),
            ]),
          ),
        ...hang,
      ]),
    );
  }
}

// ====================== CLIP (C5) ======================
class _TrangClip extends StatefulWidget {
  final String goc, dich;
  final bool dangXem;
  const _TrangClip({required this.goc, required this.dich, required this.dangXem});
  @override
  State<_TrangClip> createState() => _TrangClipState();
}

class _TrangClipState extends State<_TrangClip> {
  List<VideoYt>? _ds;
  // ---- 1.7.3.3: tự phát (C5) ----
  //  CP1 mở thẻ Clip → phát ngay clip đang hiện; lướt sang clip khác → phát clip đó (mỗi lúc chỉ một)
  //  CP2 hết clip → phát lại từ đầu (không nhảy hàng chờ)   CP3 chạm video → tạm dừng / chạy tiếp
  //  CP4 rời thẻ Clip / đóng trang → tắt clip, không để lại ở thanh phát nhỏ, không ghi lịch sử
  //  CP5 bấm Xem → mở trang xem đầy đủ, phát tiếp đúng chỗ
  int _trang = 0;
  KhungPhat? _kh;
  bool _giu = false; // đang giữ phiên phát (đếm như một màn phát đang mở → không hiện thanh nhỏ)

  @override
  void initState() {
    super.initState();
    _tai();
  }

  @override
  void didUpdateWidget(_TrangClip cu) {
    super.didUpdateWidget(cu);
    if (cu.dangXem != widget.dangXem) widget.dangXem ? _phat() : _tha();
  }

  @override
  void dispose() {
    _tha(veLai: false);
    super.dispose();
  }

  void _phat() {
    final ds = _ds;
    if (!widget.dangXem || ds == null || ds.isEmpty || !mounted) return;
    final pp = PhienPhat.ban;
    if (!_giu) {
      pp.vaoMan();
      _giu = true;
    }
    pp.clip = true;
    _tamDung = false;
    final v = ds[_trang.clamp(0, ds.length - 1)];
    final cu = pp.video; // 1.9.9 X21: video đang nghe ở thanh nhỏ bị Clip thay → ghi chỗ đang xem để Xem tiếp không mất
    if (cu != null && !pp.clip && cu.id != v.id && pp.khung != null) {
      LichSu.ghi(cu, pp.ms);
      HopDen.ghi('TT', 'Mở Clip → dừng video ở thanh nhỏ ${cu.id} (đã ghi chỗ đang xem ${pp.ms ~/ 1000}s)');
    }
    HopDen.ghi('TT', 'Clip tự phát ${v.id} (${_trang + 1}/${ds.length})');
    final k = pp.moKhung(v, 0, taoKhungMacDinh);
    pp.them?.chay(true);
    _batDongHo();
    setState(() => _kh = k);
  }

  void _tha({bool veLai = true}) {
    if (!_giu) return;
    _giu = false;
    final pp = PhienPhat.ban;
    final k = _kh;
    if (pp.clip) {
      pp.dong(); // còn là clip → tắt hẳn
      pp.clip = false;
    }
    if (k != null) pp.roiMan(k);
    _kh = null;
    _dongHo?.cancel();
    _dongHo = null;
    if (veLai && mounted) setState(() {});
  }

  void _doiTrang(int i) {
    HopDen.thaoTac('Clip ${i + 1}/${_ds?.length ?? 0}');
    _trang = i;
    _phat();
  }

  Future<void> _xemDu(VideoYt v) async {
    HopDen.thaoTac('Clip → mở trang xem ${v.id}');
    PhienPhat.ban.clip = false; // trang xem lo phần phát tiếp, lịch sử
    await moVideoYt(context, v, goc: widget.goc, dich: widget.dich, ms: PhienPhat.ban.id == v.id ? PhienPhat.ban.ms : 0);
    if (!mounted) return;
    if (widget.dangXem && PhienPhat.ban.id == v.id) PhienPhat.ban.clip = true; // quay lại thẻ Clip
  }

  bool _tamDung = false;
  bool _khongChu = false; // mục 9: Clip không chữ — chỉ còn video
  bool _giu2x = false; // mục 10: giữ tay → 2x
  Timer? _dongHo; // cập nhật thanh thời gian clip
  int? _keoMs; // đang kéo thanh

  void _batDongHo() {
    _dongHo ??= Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted && _kh != null && _keoMs == null) setState(() {});
    });
  }

  int get _tongClip {
    final k = _kh;
    final v = _ds != null && _trang < _ds!.length ? _ds![_trang] : null;
    if (k is CoThoiLuong && (k as CoThoiLuong).tongMs > 0) return (k as CoThoiLuong).tongMs;
    return (v?.giay ?? 0) * 1000;
  }

  /// CP6: thanh tiến độ clip, kéo để tua (vùng chạm cao, chấm to khi kéo), có giờ.
  Widget _thanhClip(VideoYt v) {
    final tong = _tongClip;
    final ms = _keoMs ?? PhienPhat.ban.ms;
    return Padding(
      key: const Key('thanhClip'),
      padding: const EdgeInsets.fromLTRB(4, 0, 12, 0),
      child: Row(children: [
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
                trackHeight: _keoMs == null ? 2.5 : 4,
                thumbShape: RoundSliderThumbShape(enabledThumbRadius: _keoMs == null ? 5 : 8),
                overlayShape: SliderComponentShape.noOverlay,
                activeTrackColor: MauK.tienDo,
                inactiveTrackColor: Colors.white24,
                thumbColor: MauK.tienDo),
            child: SizedBox(
              height: 32,
              child: Slider(
                key: const Key('tuaClip'),
                value: tong <= 0 ? 0 : (ms / tong).clamp(0.0, 1.0),
                onChangeStart: tong <= 0 ? null : (x) => setState(() => _keoMs = (x * tong).round()),
                onChanged: tong <= 0 ? null : (x) => setState(() => _keoMs = (x * tong).round()),
                onChangeEnd: tong <= 0
                    ? null
                    : (x) {
                        final t = (x * tong).round();
                        HopDen.thaoTac('Clip: tua tới ${gioPhut(t)}');
                        _kh?.tuaToi(t);
                        PhienPhat.ban.ms = t;
                        setState(() => _keoMs = null);
                      },
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text('${gioPhut(ms)} / ${tong > 0 ? gioPhut(tong) : '--:--'}',
            key: const Key('gioClip'), style: const TextStyle(fontSize: 12, color: Color(0xFFD8D8DC), fontFeatures: [FontFeature.tabularFigures()])),
      ]),
    );
  }

  Future<void> _moKenhClip(VideoYt v) async {
    HopDen.thaoTac('Clip → mở kênh ${v.kenh}');
    final t = PhienPhat.ban.them;
    t?.chay(false); // sang trang kênh thì tạm dừng clip
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ManHinhKenh(kenh: KenhYt(url: v.kenhUrl, ten: v.kenh), goc: widget.goc, dich: widget.dich)));
    if (!mounted) return;
    if (widget.dangXem && !_tamDung && PhienPhat.ban.id == v.id) PhienPhat.ban.them?.chay(true);
  }

  Widget _lopPhat(VideoYt v) {
    final k = _kh;
    if (k == null || PhienPhat.ban.id != v.id) return const SizedBox.shrink();
    final t = PhienPhat.ban.them;
    return GestureDetector(
      key: const Key('clipPhat'),
      behavior: HitTestBehavior.opaque,
      onLongPressStart: t == null
          ? null
          : (_) {
              HopDen.thaoTac('Clip: giữ tay → 2x');
              t.tocDo(2);
              setState(() => _giu2x = true);
            },
      onLongPressEnd: t == null
          ? null
          : (_) {
              t.tocDo(PhienPhat.ban.tocDo);
              setState(() => _giu2x = false);
            },
      onTap: t == null
          ? null
          : () {
              final dung = !_tamDung;
              HopDen.thaoTac(dung ? 'Clip: tạm dừng' : 'Clip: chạy tiếp');
              t.chay(!dung);
              setState(() => _tamDung = dung);
            },
      child: Stack(fit: StackFit.expand, children: [
        ColoredBox(color: Colors.black, child: Center(child: k.khung())),
        if (_tamDung) const Center(child: Icon(Icons.play_arrow_rounded, key: Key('clipDung'), size: 84, color: Color(0xDDFFFFFF))),
        if (_giu2x)
          Positioned(
              top: 12,
              left: 0,
              right: 0,
              child: Center(
                  child: Container(
                      key: const Key('clip2x'),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(color: const Color(0xB3000000), borderRadius: BorderRadius.circular(14)),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.fast_forward_rounded, size: 18, color: Colors.white),
                        SizedBox(width: 4),
                        Text('2x', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      ])))),
        if (_khongChu)
          Positioned(
            top: 4,
            right: 4,
            child: IconButton(
              key: const Key('clipHienChu'),
              tooltip: Chu.hienChu,
              style: IconButton.styleFrom(backgroundColor: const Color(0x66000000)),
              icon: const Icon(Icons.fullscreen_exit, color: Colors.white),
              onPressed: () => setState(() => _khongChu = false),
            ),
          ),
      ]),
    );
  }

  Future<void> _tai() async {
    setState(() => _ds = null);
    final ds = AnK.loc(await NguonClip.lay()); // mục 8
    if (!mounted) return;
    setState(() {
      _ds = ds;
      _trang = 0;
    });
    _phat();
    LocVideo.lamDep(ds).then((x) => mounted ? setState(() => _ds = x) : null);
  }

  @override
  Widget build(BuildContext context) {
    final ds = _ds;
    if (ds == null) return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    if (ds.isEmpty) {
      return Center(
          key: const Key('clipTrong'),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text(Chu.kClipTrong, style: TextStyle(color: MauK.phu, fontSize: 15)),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _tai, child: const Text(Chu.thuLai)),
          ]));
    }
    final tren = MediaQuery.paddingOf(context).top;
    // 1.7.3.4: video ở trên, thông tin + nút ở dưới — không chữ nào đè lên video (người dùng chê chữ che)
    return PageView.builder(
      key: const Key('dsClip'),
      scrollDirection: Axis.vertical,
      itemCount: ds.length,
      onPageChanged: _doiTrang,
      itemBuilder: (_, i) {
        final v = ds[i];
        final dang = i == _trang;
        return ColoredBox(
          color: Colors.black,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(height: tren),
            if (!_khongChu) const SizedBox(height: 44, child: Center(child: Text(Chu.kClip, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)))),
            Expanded(
              child: Stack(fit: StackFit.expand, children: [
                Image.network('https://i.ytimg.com/vi/${v.id}/hq720.jpg',
                    fit: BoxFit.contain, errorBuilder: (_, __, ___) => Image.network(v.anhNho, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox())),
                if (dang) _lopPhat(v),
              ]),
            ),
            if (dang && !_khongChu) _thanhClip(v),
            if (!_khongChu)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (v.kenh.isNotEmpty)
                  InkWell(
                    key: Key('clipKenh_${v.id}'),
                    borderRadius: BorderRadius.circular(6),
                    onTap: v.kenhUrl.isEmpty ? null : () => _moKenhClip(v),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.account_circle, size: 22, color: Color(0xFFD8D8DC)),
                        const SizedBox(width: 6),
                        Flexible(child: Text(v.kenh, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white))),
                        if (v.kenhUrl.isNotEmpty) const Icon(Icons.chevron_right, size: 20, color: Color(0xFFD8D8DC)),
                      ]),
                    ),
                  ),
                Text(v.ten, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, height: 1.3, fontWeight: FontWeight.w700, color: Colors.white)),
                const SizedBox(height: 10),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Flexible(
                    child: SizedBox(
                      height: 42,
                      child: FilledButton.icon(
                          key: Key('clipXem_${v.id}'),
                          style: FilledButton.styleFrom(backgroundColor: MauK.chu, foregroundColor: MauK.nen, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                          onPressed: () => _xemDu(v),
                          icon: const Icon(Icons.open_in_full, size: 18),
                          label: const FittedBox(child: Text(Chu.kXemDu, style: TextStyle(fontWeight: FontWeight.w700)))))),
                  const SizedBox(width: 8),
                  IconButton(key: Key('clipLuu_${v.id}'), color: Colors.white, tooltip: Chu.kLuu, icon: const Icon(Icons.bookmark_border), onPressed: () => moBangLuu(context, v)),
                  IconButton(color: Colors.white, tooltip: Chu.kChiaSe, icon: const Icon(Icons.share_outlined), onPressed: () => NguonThem.chiaSe(v)),
                  IconButton(
                      key: Key('clipKhongChu_${v.id}'),
                      color: Colors.white,
                      tooltip: Chu.anChu,
                      icon: const Icon(Icons.fullscreen),
                      onPressed: () {
                        HopDen.thaoTac('Clip: không chữ');
                        setState(() => _khongChu = true);
                      }),
                  IconButton(key: Key('clipMenu_${v.id}'), color: Colors.white, tooltip: Chu.them, icon: const Icon(Icons.more_vert), onPressed: () => moMenuVideo(context, v, goc: widget.goc, dich: widget.dich)),
                ]),
                if (i == 0) const Padding(padding: EdgeInsets.only(top: 4), child: Text('${Chu.kVuotClip} · ${Chu.giu2x}', style: TextStyle(fontSize: 12, color: Color(0xFFC8C8CC)))),
              ]),
            ),
          ]),
        );
      },
    );
  }
}

// ====================== KÊNH (C6) ======================
/// Trang Quản lý kênh: dùng lại TheKenh, số mới cập nhật khi quay về từ trang kênh.
class _QuanLyKenh extends StatefulWidget {
  final _TrangKenhState cha;
  const _QuanLyKenh({required this.cha});
  @override
  State<_QuanLyKenh> createState() => _QuanLyKenhState();
}

class _QuanLyKenhState extends State<_QuanLyKenh> {
  @override
  Widget build(BuildContext context) {
    final c = widget.cha;
    return TheKenh(
        key: const Key('theKenh'),
        kenh: c._kenh,
        moi: c._moi,
        onMo: (k) async {
          await c._moKenh(k);
          if (mounted) setState(() {});
        },
        daDoi: () async {
          // 1.9.9 L2B-10: bỏ / hoàn tác theo dõi → cập nhật danh sách NGAY từ máy (trước phải chờ tải lại cả trang qua mạng, mạng chậm tới 15 giây)
          //  (cập nhật ngay nhờ KhoRieng.doiKenh → _doiTheoDoi; ở đây chỉ vẽ lại rồi tải lại video mới)
          if (mounted) setState(() {});
          await c._tai();
          if (mounted) setState(() {});
        });
  }
}

class _TrangKenh extends StatefulWidget {
  final String goc, dich;
  const _TrangKenh({required this.goc, required this.dich});
  @override
  State<_TrangKenh> createState() => _TrangKenhState();
}

class _TrangKenhState extends State<_TrangKenh> {
  List<KenhYt> _kenh = [];
  final _doiKenh = ValueNotifier<int>(0); // L2B-14: báo trang Quản lý kênh vẽ lại
  List<VideoYt>? _ds;
  Map<String, int> _moi = {}; // url kênh → số video mới (1.6.12 M2)
  int _soKenhTk = TaiKhoan.ban.soKenh;

  // 1.9.4 tìm trong kênh (mẫu C): kính lúp → ô tìm tại chỗ, dải kênh thành bộ lọc, hàng ngôn ngữ trượt ra
  bool _dangTim = false;
  final _oTim = TextEditingController();
  final _chonKenh = <String>{};
  String _nn = '';
  List<MucTimKenh>? _kqTim;
  int _lanTim = 0;
  Timer? _henTim;

  @override
  void initState() {
    super.initState();
    _tai();
    TaiKhoan.ban.addListener(_doiTk);
    KhoRieng.doiKenh.addListener(_doiTheoDoi);
  }

  /// 1.9.9 L2B-10/16: theo dõi / bỏ theo dõi ở đâu cũng vậy → danh sách kênh, dải lọc đổi ngay (đọc từ máy, không chờ mạng)
  Future<void> _doiTheoDoi() async {
    final ds = await KhoRieng.kenh();
    if (!mounted) return;
    setState(() {
      _kenh = ds;
      _chonKenh.removeWhere((u) => !ds.any((k) => k.url == u));
    });
    _doiKenh.value++;
  }

  @override
  void dispose() {
    KhoRieng.doiKenh.removeListener(_doiTheoDoi);
    TaiKhoan.ban.removeListener(_doiTk);
    _henTim?.cancel();
    _oTim.dispose();
    super.dispose();
  }

  void _moTimKenh() {
    HopDen.thaoTac('Bấm tìm trong kênh');
    setState(() => _dangTim = true);
    _timKenh();
  }

  void _dongTimKenh() {
    HopDen.thaoTac('Đóng tìm trong kênh');
    _henTim?.cancel();
    _lanTim++;
    setState(() {
      _dangTim = false;
      _oTim.clear();
      _chonKenh.clear();
      _nn = '';
      _kqTim = null;
    });
  }

  void _hen() {
    _henTim?.cancel();
    _henTim = Timer(const Duration(milliseconds: 500), _timKenh);
  }

  Future<void> _timKenh() async {
    final lan = ++_lanTim;
    final kenh = _chonKenh.isEmpty ? _kenh : _kenh.where((k) => _chonKenh.contains(k.url)).toList();
    setState(() => _kqTim = null);
    final kq = await TimKenh.tim(_oTim.text, kenh);
    if (!mounted || lan != _lanTim) return; // đã gõ tiếp / đổi kênh
    setState(() => _kqTim = kq);
  }

  void _chonMotKenh(KenhYt k) {
    HopDen.thaoTac('Lọc kênh: ${_chonKenh.contains(k.url) ? 'bỏ' : 'chọn'} ${k.ten}');
    setState(() => _chonKenh.contains(k.url) ? _chonKenh.remove(k.url) : _chonKenh.add(k.url));
    _timKenh();
  }

  static const _dsNn = [('', Chu.tatCa), ('vi', Chu.nnViet), ('en', Chu.nnAnh), ('zh', Chu.nnTrung), ('ko', Chu.nnHan), ('ja', Chu.nnNhat)];

  Widget _hangNn() => SingleChildScrollView(
        key: const Key('hangNnKenh'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Row(children: [
          for (final (ma, ten) in _dsNn)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                key: Key('nnKenh_${ma.isEmpty ? 'tatCa' : ma}'),
                label: Text(ten),
                selected: _nn == ma,
                showCheckmark: false,
                selectedColor: MauK.timNen,
                labelStyle: TextStyle(color: _nn == ma ? MauK.tim : MauK.chu, fontWeight: _nn == ma ? FontWeight.w700 : FontWeight.w400),
                side: BorderSide(color: _nn == ma ? MauK.tim : const Color(0xFF55555C)),
                backgroundColor: MauK.nen,
                onSelected: (_) {
                  HopDen.thaoTac('Lọc ngôn ngữ: $ten');
                  setState(() => _nn = ma);
                },
              ),
            ),
        ]),
      );

  List<Widget> _ketQuaTim() {
    final kq = _kqTim;
    if (kq == null) return const [Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)))];
    final loc = _nn.isEmpty ? kq : kq.where((m) => m.nn == _nn).toList();
    if (loc.isEmpty) {
      return const [Padding(key: Key('timKenhTrong'), padding: EdgeInsets.fromLTRB(24, 24, 24, 12), child: Text(Chu.khongThayKenh, style: TextStyle(color: MauK.phu, fontSize: 15)))];
    }
    final dich = LocVideo.loc([for (final m in loc) m.v]);
    return [for (final v in dich) _DongK(key: Key('kqKenh_${v.id}'), v: v, onTap: () => moVideoYt(context, v, goc: widget.goc, dich: widget.dich))];
  }

  /// 1.7.6: vừa lấy xong kênh từ tài khoản → tải lại danh sách kênh
  void _doiTk() {
    if (TaiKhoan.ban.soKenh != _soKenhTk) {
      _soKenhTk = TaiKhoan.ban.soKenh;
      _tai();
    }
  }

  Future<void> _tai() async {
    final kn = await KhoRieng.kenh();
    if (!mounted) return;
    setState(() => _kenh = kn);
    final cu = await NhoTamK.doc('kenhMoi'); // BN1: hiện ngay video mới lần trước
    if (cu != null && mounted && (_ds == null || _ds!.isEmpty)) setState(() => _ds = DeXuatSach.loc(LocVideo.loc(cu.ds)));
    final t0 = DateTime.now();
    final kq = await Future.wait([
      for (final k in kn.take(10)) NguonThem.kenhMoi(k.url).timeout(const Duration(seconds: 15)).catchError((Object e) {
        HopDen.loi('Kênh ${k.ten}: ${e is TimeoutException ? 'quá 15 giây không về' : e}');
        return <VideoYt>[];
      })
    ]);
    HopDen.ghi('TT', 'Thẻ Kênh: ${kq.where((d) => d.isNotEmpty).length}/${kq.length} kênh về sau ${DateTime.now().difference(t0).inMilliseconds}ms');
    for (var i = 0; i < kq.length; i++) {
      if (kq[i].isNotEmpty) NguonThem.moiNhatKenh[kn[i].url] = [for (final v in kq[i]) v.id];
    }
    final moi = await _demMoi();
    if (!mounted) return;
    _moi = moi;
    final ds = <VideoYt>[];
    for (var vong = 0; vong < 6; vong++) {
      for (final d in kq) {
        if (vong < d.length) ds.add(d[vong]);
      }
    }
    if (ds.isEmpty && (_ds?.isNotEmpty ?? false)) return; // BN2: giữ danh sách cũ
    setState(() => _ds = DeXuatSach.loc(LocVideo.loc(ds)));
    NhoTamK.ghi('kenhMoi', ds);
  }

  /// Số video mới của từng kênh: có trong danh sách mới nhất, lần trước chưa thấy và chưa xem.
  Future<Map<String, int>> _demMoi() async {
    final thay = await KhoRieng.daThay();
    final daXem = {for (final m in await LichSu.doc()) m.v.id};
    return {for (final e in NguonThem.moiNhatKenh.entries) e.key: KhoRieng.demMoi(e.value, thay[e.key], daXem)};
  }

  Future<void> _moKenh(KenhYt k) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ManHinhKenh(kenh: k, goc: widget.goc, dich: widget.dich)));
    final moi = await _demMoi();
    if (mounted) setState(() => _moi = moi);
  }

  /// Mục 14: nhập danh sách kênh từ Google Takeout (file subscriptions.csv).
  Future<void> _nhapTakeout() async {
    HopDen.thaoTac('Bấm Nhập từ Google Takeout');
    final r = await DongCo.kenh.invokeMethod<Map>('chonTepChu').catchError((Object e) {
      HopDen.loi('Chọn file Takeout: $e');
      return null;
    });
    if (r == null || r['huy'] == true) return;
    final chu = (r['chu'] as String?) ?? '';
    final ds = KhoRieng.docTakeout(chu);
    HopDen.ghi('TT', 'Takeout: file ${chu.length} ký tự, đọc ra ${ds.length} kênh${r['loi'] != null ? ' · lỗi ${r['loi']}' : ''}');
    if (ds.isEmpty) {
      if (mounted) baoNhe(context, Chu.takeoutKhongCo);
      return;
    }
    final them = await KhoRieng.nhapKenh(ds);
    if (mounted) baoNhe(context, '${Chu.takeoutDaThem} $them ${Chu.kenhChu}');
    final dsMoi = await KhoRieng.kenh(); // 1.9.9 L2B-14: hiện kênh mới ngay (cả trang Quản lý kênh đang mở)
    if (mounted) setState(() => _kenh = dsMoi);
    _doiKenh.value++;
    await _tai();
    _doiKenh.value++;
  }

  void _quanLy() {
    HopDen.thaoTac('Quản lý kênh theo dõi');
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => Theme(
            data: chuDeToi(),
            child: Scaffold(
                appBar: AppBar(title: const Text(Chu.kQuanLyKenh), actions: [
                  IconButton(key: const Key('nhapTakeoutQl'), tooltip: Chu.nhapTakeout, icon: const Icon(Icons.file_upload_outlined), onPressed: _nhapTakeout),
                ]),
                body: ValueListenableBuilder<int>(valueListenable: _doiKenh, builder: (_, __, ___) => _QuanLyKenh(cha: this))))));
  }

  @override
  Widget build(BuildContext context) {
    final ds = _ds;
    return RefreshIndicator(
      onRefresh: _tai,
      child: ListView(key: const Key('dsKenhK'), padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top, bottom: chuaCuoi()), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: _dangTim
                ? Row(key: const ValueKey('dauTim'), children: [
                    Expanded(
                      child: TextField(
                        key: const Key('oTimKenh'),
                        controller: _oTim,
                        autofocus: true,
                        textInputAction: TextInputAction.search,
                        onChanged: (_) => _hen(),
                        onSubmitted: (_) => _timKenh(),
                        style: const TextStyle(color: MauK.chu, fontSize: 16),
                        decoration: InputDecoration(
                          hintText: Chu.timKenhTheoDoi,
                          hintStyle: const TextStyle(color: MauK.phu),
                          prefixIcon: const Icon(Icons.search, color: MauK.phu),
                          filled: true,
                          fillColor: MauK.the2,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                        ),
                      ),
                    ),
                    IconButton(key: const Key('dongTimKenh'), tooltip: Chu.dong, icon: const Icon(Icons.close, color: MauK.chu), onPressed: _dongTimKenh),
                  ])
                : Row(key: const ValueKey('dauKenh'), children: [
                    const Expanded(child: Text(Chu.kKenh, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
                    const _NhanTkKenh(), // 1.7.6: Luôn dùng → số kênh lấy từ tài khoản
                    if (_kenh.isNotEmpty) TextButton(key: const Key('quanLyKenh'), onPressed: _quanLy, child: const Text(Chu.kQuanLy, style: TextStyle(color: MauK.phu))),
                    if (_kenh.isNotEmpty) IconButton(key: const Key('timKenhK'), tooltip: Chu.timKenhTheoDoi, icon: const Icon(Icons.search, color: MauK.chu), onPressed: _moTimKenh), // 1.9.4
                  ]),
          ),
        ),
        if (_kenh.isEmpty) ...[
          const Padding(padding: EdgeInsets.fromLTRB(24, 24, 24, 12), child: Text(Chu.kChuaTheoDoi, style: TextStyle(color: MauK.phu, fontSize: 15))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: OutlinedButton.icon(key: const Key('nhapTakeout'), onPressed: _nhapTakeout, icon: const Icon(Icons.file_upload_outlined), label: const Text(Chu.nhapTakeout)),
          ),
        ]
        else
          DaiKenh(kenh: _kenh, moi: _moi, onMo: _moKenh, onTatCa: _quanLy, chon: _dangTim ? _chonKenh : null, onChon: _chonMotKenh, onBoChon: () {
            setState(_chonKenh.clear);
            _timKenh();
          }),
        AnimatedSize(duration: const Duration(milliseconds: 250), curve: Curves.easeOut, child: _dangTim ? _hangNn() : const SizedBox(width: double.infinity)),
        if (_dangTim) ..._ketQuaTim()
        else ...[
          if (_kenh.isNotEmpty) const Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 8), child: Text(Chu.kVideoMoiKenh, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          if (_kenh.isNotEmpty && ds == null) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(strokeWidth: 2.5))),
          for (final v in ds ?? const <VideoYt>[]) _DongK(v: v, onTap: () => moVideoYt(context, v, goc: widget.goc, dich: widget.dich)),
        ],
      ]),
    );
  }
}

/// 1.7.6: nhãn nhỏ cạnh chữ "Kênh": chữ cái tài khoản + số kênh lấy từ tài khoản (chỉ ở chế độ Luôn dùng).
class _NhanTkKenh extends StatelessWidget {
  const _NhanTkKenh();
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: TaiKhoan.ban,
      builder: (context, _) {
        final tk = TaiKhoan.ban;
        if (!tk.daDangNhap || tk.cheDo != CheDoTk.luonDung || tk.soKenh == 0) return const SizedBox.shrink();
        return Container(
          key: const Key('nhanTkKenh'),
          padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
          decoration: BoxDecoration(color: MauK.the2, borderRadius: BorderRadius.circular(16)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(radius: 12, backgroundColor: const Color(0xFF3B5BA9), child: Text(tk.chuDau, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700))),
            const SizedBox(width: 8),
            Text('${tk.soKenh}', style: const TextStyle(fontSize: 13, color: MauK.chu)),
          ]),
        );
      });
}

class _DongK extends StatelessWidget {
  final VideoYt v;
  final VoidCallback onTap;
  const _DongK({super.key, required this.v, required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        key: Key('dongK_${v.id}'),
        onTap: onTap,
        onLongPress: () => moMenuVideo(context, v),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 150, child: OVideoK(v: VideoYt(id: v.id, anh: v.anh, giay: v.giay), onTap: onTap, coMenu: false)),
            const SizedBox(width: 12),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(v.ten, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.3)),
              const SizedBox(height: 4),
              Text([v.kenh, luotXem(v.xem), v.luc].where((s) => s.isNotEmpty).join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: MauK.phu)),
            ])),
            NutMenuK(v: v),
          ]),
        ),
      );
}

// ====================== CỦA TÔI (C7) ======================
class _TrangToi extends StatefulWidget {
  final String goc, dich;
  const _TrangToi({required this.goc, required this.dich});
  @override
  State<_TrangToi> createState() => _TrangToiState();
}

class _TrangToiState extends State<_TrangToi> {
  List<MucDaXem> _ls = [];
  List<VideoYt> _xemSau = [];
  List<TuK> _tu = [];
  Map<String, List<VideoYt>> _dsPhat = {};
  bool _dungGhi = false;

  @override
  void initState() {
    super.initState();
    _tai();
    LichSu.doi.addListener(_doiLs);
  }

  void _doiLs() {
    if (mounted) _tai();
  }

  @override
  void dispose() {
    LichSu.doi.removeListener(_doiLs);
    super.dispose();
  }

  Future<void> _tai() async {
    final ls = await LichSu.doc();
    final xs = await KhoRieng.xemSau();
    final tu = await SoTuK.doc();
    final dp = await KhoRieng.danhSach();
    bool dung = false;
    try {
      dung = (await SharedPreferences.getInstance()).getBool('dungGhiLichSu') ?? false;
    } catch (_) {}
    await DeXuatSach.nap();
    if (mounted) {
      setState(() {
        _ls = ls;
        _xemSau = xs;
        _tu = tu;
        _dsPhat = dp;
        _dungGhi = dung;
      });
    }
  }

  void _mo(VideoYt v, {int ms = 0}) => moVideoYt(context, v, goc: widget.goc, dich: widget.dich, ms: ms).then((_) => _tai());

  Future<void> _phatTep(MucTai m) async {
    HopDen.thaoTac('Phát file đã tải ${m.id}');
    // 1.9.9 MT1: mở bằng trình phát đầy đủ như file trong máy (trước chỉ phát ngầm: không có màn phát, không nút dừng,
    //  thanh phát nhỏ không hiện dù thông báo bảo mở thanh phát nhỏ, và chiếm trình phát của video đang ở thanh nhỏ)
    final id = await ThuVienApi.dangKy(m.uri, m.ten, Chu.kDaTaiNut);
    if (!mounted) return;
    if (id.isNotEmpty) {
      await moTep(context, id: id, ten: m.ten, nhan: Chu.kDaTaiNut, dich: widget.dich);
      return;
    }
    try {
      await DongCo.kenh.invokeMethod('phatTep', {'uri': m.uri, 'ten': m.ten, 'ms': 0});
    } catch (e) {
      HopDen.loi('Phát file: $e');
    }
    if (mounted) baoNhe(context, m.amThanh ? Chu.kDangNgheTep : Chu.kDangPhatTep);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: TaiVeK.ban,
        builder: (context, _) {
          final tv = TaiVeK.ban;
          return RefreshIndicator(
            onRefresh: _tai,
            child: ListView(key: const Key('dsCuaToi'), padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top, bottom: chuaCuoi()), children: [
              // 1.9.11: số phiên bản cạnh tiêu đề — màu mờ, không kéo mắt
              const Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    Expanded(child: Text(Chu.kCuaToi, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
                    Text(kPhienBan, key: Key('phienBanCuaToi'), style: TextStyle(fontSize: 14, color: MauK.phu)),
                  ])),
              const TheTaiKhoan(), // 1.7.6
              OThuVien(dich: widget.dich), // 1.9.0
              HangK(
                  key: const Key('hangLichSu'),
                  ten: Chu.kLichSu,
                  phai: Chu.kTatCa,
                  bamPhai: () => Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => Theme(data: chuDeToi(), child: TrangLichSuK(goc: widget.goc, dich: widget.dich))))
                      .then((_) => _tai()),
                  o: _ls.isEmpty
                      ? [Center(child: Text(_dungGhi ? Chu.kDangDungGhi : Chu.kChuaXem, style: const TextStyle(color: MauK.phu)))]
                      : [for (final m in _ls.take(30)) OVideoK(v: m.v, phan: m.phan, goc: widget.goc, dich: widget.dich, onTap: () => _mo(m.v, ms: m.ms))]),
              HangK(
                  key: const Key('hangXemSau'),
                  ten: Chu.kXemSau,
                  phai: _xemSau.isEmpty ? null : '${_xemSau.length} video',
                  // 1.9.9 L2B-7: bấm "N video" → trang Xem sau đầy đủ (Phát tất cả, Trộn bài, bỏ từng bài) như danh sách tự tạo
                  bamPhai: () => Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => Theme(data: chuDeToi(), child: ManHinhDanhSach(ten: '', goc: widget.goc, dich: widget.dich))))
                      .then((_) => _tai()),
                  o: _xemSau.isEmpty ? [const Center(child: Text(Chu.kChuaLuu, style: TextStyle(color: MauK.phu)))] : [for (final v in _xemSau) OVideoK(v: v, goc: widget.goc, dich: widget.dich, onTap: () => _mo(v))]),
              const Padding(padding: EdgeInsets.fromLTRB(16, 18, 16, 6), child: Text(Chu.kDaTai, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
              for (final m in tv.dangTai)
                ListTile(
                  key: Key('dangTai_${m.ma}'),
                  leading: const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)),
                  title: Text(m.ten.isEmpty ? m.id : m.ten, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: LinearProgressIndicator(value: m.pt / 100, color: MauK.cam, backgroundColor: MauK.the2),
                  trailing: IconButton(tooltip: Chu.kHuyTai, icon: const Icon(Icons.close), onPressed: () => tv.huy(m.ma)),
                ),
              if (tv.daTai.isEmpty && tv.dangTai.isEmpty) const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 4), child: Text(Chu.kChuaTai, style: TextStyle(color: MauK.phu, fontSize: 13.5))),
              for (final m in tv.daTai)
                ListTile(
                  key: Key('daTai_${m.ma}'),
                  leading: Icon(m.amThanh ? Icons.music_note_outlined : Icons.movie_outlined, color: MauK.phu),
                  title: Text(m.ten.isEmpty ? m.id : m.ten, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text('${m.amThanh ? Chu.kChiAmThanh : Chu.kVideo} · ${m.moTa}${m.byte > 0 ? ' · ${(m.byte / 1048576).toStringAsFixed(0)} MB' : ''}', style: const TextStyle(color: MauK.phu, fontSize: 12.5)),
                  onTap: () => _phatTep(m),
                  trailing: IconButton(
                      tooltip: Chu.kXoaTep,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final ok = await showDialog<bool>(
                            context: context,
                            builder: (c) => AlertDialog(content: const Text(Chu.kHoiXoaTep), actions: [
                                  TextButton(onPressed: () => Navigator.pop(c, false), child: const Text(Chu.huy)),
                                  TextButton(style: TextButton.styleFrom(foregroundColor: Theme.of(c).colorScheme.error), onPressed: () => Navigator.pop(c, true), child: const Text(Chu.xoa)),
                                ]));
                        if (ok == true) {
                          // 1.9.9 X28: đang phát đúng file này (mở từ File đã tải) → tắt trước khi xoá, không để trình phát đọc file đã mất
                          final pp = PhienPhat.ban;
                          if (pp.video?.kenh == Chu.kDaTaiNut && pp.video?.ten == m.ten) pp.dong();
                          await tv.xoa(m);
                        }
                      }),
                ),
              Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 6), child: Text('${Chu.kSoTu}${_tu.isEmpty ? '' : ' · ${_tu.length} từ'}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
              if (_tu.isEmpty) const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 4), child: Text(Chu.kSoTuTrong, style: TextStyle(color: MauK.phu, fontSize: 13.5))),
              for (final t in _tu.take(50))
                ListTile(
                  key: Key('tu_${t.tu}'),
                  dense: true,
                  title: Text(t.tu, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  subtitle: Text(t.nghia, style: const TextStyle(color: MauK.phu)),
                  onTap: () => NguonK.docTu(t.tu),
                  trailing: IconButton(
                      tooltip: Chu.xoa,
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () async {
                        await SoTuK.xoa(t.tu);
                        _tai();
                        if (!context.mounted) return;
                        // 1.9.9 L2B-21: xoá nhầm một từ → Hoàn tác
                        baoNhe(context, '${Chu.daXoa} ${t.tu}', nut: Chu.hoanTac, bamNut: () async {
                          HopDen.thaoTac('Hoàn tác xoá từ ${t.tu}');
                          await SoTuK.them(t);
                          _tai();
                        });
                      }),
                ),
              const Padding(padding: EdgeInsets.fromLTRB(16, 18, 16, 6), child: Text(Chu.kKhac, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
              ListTile(
                  key: const Key('luu_soTay'),
                  leading: const Icon(Icons.menu_book_outlined),
                  title: const Text(Chu.soTay),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => Theme(data: chuDeToi(), child: ManHinhSoTay(goc: widget.goc, dich: widget.dich))))),
              ListTile(
                  key: const Key('moDaDich'),
                  leading: const Icon(Icons.translate),
                  title: const Text(Chu.kBanDaDich),
                  subtitle: const Text(Chu.tuDonThuHai, style: TextStyle(color: MauK.phu, fontSize: 12.5)),
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => Theme(data: chuDeToi(), child: TrangDaDichK(goc: widget.goc, dich: widget.dich))))
                      .then((_) => _tai())),
              for (final e in _dsPhat.entries)
                ListTile(
                    key: Key('dsPhat_${e.key}'),
                    leading: const Icon(Icons.playlist_play),
                    title: Text(e.key),
                    subtitle: Text('${e.value.length} video', style: const TextStyle(color: MauK.phu, fontSize: 12.5)),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ManHinhDanhSach(ten: e.key, goc: widget.goc, dich: widget.dich))).then((_) => _tai())),
              SwitchListTile(
                  key: const Key('deXuatSach'),
                  secondary: const Icon(Icons.filter_alt_outlined),
                  title: const Text(Chu.kDeXuatSach),
                  subtitle: const Text(Chu.kDeXuatSachMoTa, style: TextStyle(color: MauK.phu, fontSize: 12.5)),
                  value: DeXuatSach.bat,
                  onChanged: (b) async {
                    await DeXuatSach.dat(b);
                    if (mounted) setState(() {});
                  }),
              SwitchListTile(
                  key: const Key('dichTieuDeK'),
                  secondary: const Icon(Icons.translate),
                  title: const Text(Chu.dichTieuDe),
                  value: LocVideo.dichTieuDe,
                  onChanged: (b) async {
                    LocVideo.dichTieuDe = b;
                    await LocVideo.luu();
                    if (mounted) setState(() {});
                  }),
              if (kHopDen) ListTile(leading: const Icon(Icons.bug_report_outlined), title: const Text(Chu.hopDen), subtitle: const Text(Chu.kHopDenMoTa, style: TextStyle(color: MauK.phu, fontSize: 12.5)), onTap: () => moHopDen(context)),
            ]),
          );
        },
      );
}

// ====================== BẢN ĐÃ DỊCH (giữ lại / tự dọn) ======================
//  U5 bấm Giữ lại → đổi icon ngay và nhớ; bản không giữ được tự dọn thứ Hai
class TrangDaDichK extends StatefulWidget {
  final String goc, dich;
  const TrangDaDichK({super.key, required this.goc, required this.dich});
  @override
  State<TrangDaDichK> createState() => _TrangDaDichKState();
}

class _TrangDaDichKState extends State<TrangDaDichK> {
  List<({String ten, String id, int byte, int sua})>? _bd;
  List<MucDaXem> _ls = [];
  Set<String> _giu = {};

  @override
  void initState() {
    super.initState();
    _tai();
  }

  Future<void> _tai() async {
    final bd = await NguonYt.dsBanDich();
    final ls = await LichSu.doc();
    final g = await LichSu.docGiu();
    if (!mounted) return;
    setState(() {
      _bd = bd..sort((a, b) => b.sua.compareTo(a.sua));
      _ls = ls;
      _giu = g;
    });
  }

  Future<void> _doiGiu(String id) async {
    final giu = !_giu.contains(id);
    HopDen.thaoTac(giu ? 'Giữ lại bản dịch $id' : 'Bỏ giữ bản dịch $id');
    setState(() => giu ? _giu.add(id) : _giu.remove(id));
    await LichSu.datGiu(id, giu);
  }

  @override
  Widget build(BuildContext context) {
    final bd = _bd;
    final daThay = <String>{};
    return Scaffold(
      backgroundColor: MauK.nen,
      appBar: AppBar(backgroundColor: MauK.nen, title: const Text(Chu.kBanDaDich)),
      body: bd == null
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2.5))
          : bd.isEmpty
              ? const Padding(padding: EdgeInsets.all(24), child: Text(Chu.chuaDich, style: TextStyle(color: MauK.phu, fontSize: 15)))
              : ListView(key: const Key('dsDaDich'), padding: EdgeInsets.only(bottom: chuaCuoi()), children: [
                  Container(
                    key: const Key('dongTuDon'),
                    margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(color: MauK.the, borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [
                      const Icon(Icons.delete_outline, size: 18, color: MauK.phu),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text('${Chu.tuDonThuHai} · ${bd.length} video · ${(bd.fold<int>(0, (a, f) => a + f.byte) / 1048576).toStringAsFixed(1).replaceAll('.', ',')} MB',
                              style: const TextStyle(fontSize: 13, color: MauK.phu))),
                      const Icon(Icons.bookmark, size: 16, color: MauK.cam),
                      const SizedBox(width: 4),
                      const Text('= ${Chu.giu}', style: TextStyle(fontSize: 13, color: MauK.phu)),
                    ]),
                  ),
                  for (final f in bd)
                    if (daThay.add(f.id))
                      () {
                        final cu = _ls.where((m) => m.v.id == f.id).firstOrNull;
                        final v = cu?.v ?? VideoYt(id: f.id, ten: 'Video ${f.id}');
                        final giu = _giu.contains(f.id);
                        return Row(children: [
                          Expanded(
                              child: _DongK(
                                  v: VideoYt(id: v.id, ten: v.ten, anh: v.anh, giay: v.giay, kenh: [v.kenh, '${(f.byte / 1024).ceil()} KB', if (giu) Chu.daGiuLai].where((s) => s.isNotEmpty).join(' · ')),
                                  onTap: () => moVideoYt(context, v, goc: widget.goc, dich: widget.dich, ms: cu != null && cu.phan < 0.95 ? cu.ms : 0))),
                          IconButton(
                            key: Key('giu_${f.id}'),
                            tooltip: giu ? Chu.boGiuLai : Chu.giuLai,
                            icon: Icon(giu ? Icons.bookmark : Icons.bookmark_border, color: giu ? MauK.cam : MauK.phu),
                            onPressed: () => _doiGiu(f.id),
                          ),
                        ]);
                      }(),
                ]),
    );
  }
}

// ====================== NGUỒN CLIP (1.7.3.1) ======================
//  C5a Clip trống trên máy thật: kết quả tìm "#shorts" không có video nào được đánh dấu ngắn.
//  Lấy từ 3 nguồn, nguồn chắc trước:
//   1. thẻ Shorts của kênh bạn theo dõi (chắc chắn là Shorts)
//   2. thẻ Shorts của các kênh trong kết quả tìm / thịnh hành (nếu biết kênh)
//   3. kết quả tìm vài từ khoá: nhận video được đánh dấu ngắn hoặc dài ≤ 3 phút (Shorts nay tới 3 phút)
//  Hộp đen ghi số video từng nguồn và thời lượng kết quả tìm để lần sau biết vì sao trống.
class NguonClip {
  static const tuKhoa = ['#shorts', 'shorts khoa học', 'shorts học tiếng Anh'];
  static const toiDaGiay = 180;

  /// Kênh → thẻ Shorts (mã thẻ hết hạn sau một lúc nên lấy lại mỗi lần tải).
  static Future<List<VideoYt>> shortsKenh(String url) async {
    final c = await NguonThem.kenh(url);
    final the = (c?['the'] as List?) ?? const [];
    String? ma;
    for (final t in the) {
      if (t is Map && t['loai'] == 'shorts') ma = t['ma'] as String?;
    }
    if (ma == null) return const [];
    final r = await NguonThem.theKenh(ma);
    final ten = (c?['ten'] as String?) ?? '';
    return [
      for (final m in (r?['muc'] as List?) ?? const [])
        () {
          final v = VideoYt.tuMap(m as Map);
          // thẻ Shorts của kênh không kèm tên / link kênh → điền từ kênh đang lấy (CP7: chạm tên kênh mở được kênh)
          return VideoYt(id: v.id, ten: v.ten, kenh: v.kenh.isEmpty ? ten : v.kenh, luc: v.luc, anh: v.anh, xem: v.xem, giay: v.giay, ngan: v.ngan, kenhUrl: v.kenhUrl.isEmpty ? url : v.kenhUrl);
        }()
    ];
  }

  static bool laNgan(VideoYt v) => v.ngan || (v.giay > 0 && v.giay <= toiDaGiay);

  static Future<List<VideoYt>> lay() async {
    final gop = <String, VideoYt>{};
    final dem = <String, int>{};
    void them(String nguon, Iterable<VideoYt> ds, {bool chac = false}) {
      var n = 0;
      for (final v in ds) {
        if ((chac || laNgan(v)) && !gop.containsKey(v.id)) {
          gop[v.id] = v;
          n++;
        }
      }
      dem[nguon] = (dem[nguon] ?? 0) + n;
    }

    // 1 + 3 chạy song song
    final kenh = (await KhoRieng.kenh()).take(6).toList();
    final kq = await Future.wait([
      Future.wait([for (final k in kenh) shortsKenh(k.url).catchError((_) => <VideoYt>[])]),
      Future.wait([for (final q in tuKhoa) NguonYt.tim(q)]),
    ]);
    for (final ds in kq[0] as List<List<VideoYt>>) {
      them('kênh theo dõi', ds, chac: true);
    }
    final tim = kq[1] as List<TrangYt>;
    final giay = <int>[];
    final loi = <String>{};
    for (final t in tim) {
      giay.addAll(t.ds.map((v) => v.giay));
      if (t.loi.isNotEmpty) loi.add(t.loi);
      them('tìm', t.ds);
    }
    // 2: còn ít thì lấy thẻ Shorts của vài kênh xuất hiện trong kết quả tìm
    if (gop.length < 15) {
      final daCo = {for (final k in kenh) k.url};
      final kenhTim = <String>[];
      for (final t in tim) {
        for (final v in t.ds) {
          if (v.kenhUrl.isNotEmpty && daCo.add(v.kenhUrl) && kenhTim.length < 4) kenhTim.add(v.kenhUrl);
        }
      }
      final r = await Future.wait([for (final u in kenhTim) shortsKenh(u).catchError((_) => <VideoYt>[])]);
      for (final ds in r) {
        them('kênh từ kết quả tìm', ds, chac: true);
      }
    }
    final ds = gop.values.toList();
    giay.sort();
    HopDen.ghi('TT',
        'Clip: ${ds.length} video ngắn (${dem.entries.map((e) => '${e.key} ${e.value}').join(', ')}); ${kenh.length} kênh theo dõi; '
        'tìm ${giay.length} kết quả, đánh dấu ngắn ${tim.fold<int>(0, (a, t) => a + t.ds.where((v) => v.ngan).length)}, '
        'thời lượng ${giay.isEmpty ? '-' : '${giay.first}–${giay.last}s, giữa ${giay[giay.length ~/ 2]}s'}');
    if (ds.isEmpty) HopDen.loi('Clip trống: ${loi.isEmpty ? 'không có kết quả nào đủ ngắn' : loi.join('; ')}');
    return ds;
  }
}

/// Nút ⋮ của thẻ video (mẫu K): mở menu dùng chung (Phát nền, Cửa sổ nhỏ, Phát tiếp theo,
/// Thêm vào danh sách phát, Xem sau, Mở trên YouTube, Chia sẻ).
class NutMenuK extends StatelessWidget {
  final VideoYt v;
  final String goc, dich;
  final Color mau;
  const NutMenuK({super.key, required this.v, this.goc = 'en', this.dich = 'vi', this.mau = MauK.phu});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 32,
        height: 36,
        child: IconButton(
          key: Key('nutMenu_${v.id}'),
          padding: EdgeInsets.zero,
          tooltip: Chu.them,
          icon: Icon(Icons.more_vert, size: 20, color: mau),
          onPressed: () => moMenuVideo(context, v, goc: goc, dich: dich),
        ),
      );
}

// ====================== LỊCH SỬ XEM (khôi phục xoá) ======================
//  LS1 tạm dừng ghi   LS2 xoá một video (nút x / vuốt ngang)   LS3 xoá toàn bộ (hỏi lại trước)
class TrangLichSuK extends StatefulWidget {
  final String goc, dich;
  const TrangLichSuK({super.key, required this.goc, required this.dich});
  @override
  State<TrangLichSuK> createState() => _TrangLichSuKState();
}

class _TrangLichSuKState extends State<TrangLichSuK> {
  List<MucDaXem>? _ls;
  bool _dungGhi = false;

  @override
  void initState() {
    super.initState();
    _tai();
  }

  Future<void> _tai() async {
    final ls = await LichSu.doc();
    final p = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _ls = ls;
        _dungGhi = p.getBool('dungGhiLichSu') == true;
      });
    }
  }

  /// LS2 + 1.9.9 L2B-20: xoá một video khỏi lịch sử, có Hoàn tác (đặt lại đúng chỗ cũ).
  Future<void> _xoaLs(MucDaXem m) async {
    setState(() => _ls?.remove(m));
    await LichSu.xoaMuc(m.v.id);
    if (!mounted) return;
    baoNhe(context, Chu.daXoa, nut: Chu.hoanTac, bamNut: () async {
      HopDen.thaoTac('Hoàn tác xoá lịch sử ${m.v.id}');
      await LichSu.khoiPhuc(m);
      _tai();
    });
  }

  Future<void> _xoaHet() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: const Text(Chu.hoiXoaHetXem),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text(Chu.huy)),
          TextButton(key: const Key('dongYXoaXem'), style: TextButton.styleFrom(foregroundColor: Theme.of(c).colorScheme.error), onPressed: () => Navigator.pop(c, true), child: const Text(Chu.kXoaToanBo)),
        ],
      ),
    );
    if (ok != true) return;
    await LichSu.xoaHetXem();
    await _tai();
  }

  @override
  Widget build(BuildContext context) {
    final ls = _ls;
    return Scaffold(
      backgroundColor: MauK.nen,
      appBar: AppBar(backgroundColor: MauK.nen, title: const Text(Chu.kLichSu), actions: [
        if (ls != null && ls.isNotEmpty) TextButton(key: const Key('xoaHetXem'), onPressed: _xoaHet, child: const Text(Chu.kXoaToanBo, style: TextStyle(color: MauK.doK))),
      ]),
      body: ls == null
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2.5))
          : ListView(key: const Key('dsLichSu'), padding: EdgeInsets.only(bottom: chuaCuoi()), children: [
              SwitchListTile(
                key: const Key('dungGhiLs'),
                secondary: const Icon(Icons.pause_circle_outline),
                title: const Text(Chu.kDungGhi),
                value: _dungGhi,
                onChanged: (v) async {
                  HopDen.thaoTac(v ? 'Tạm dừng ghi lịch sử' : 'Ghi lịch sử lại');
                  try {
                    await (await SharedPreferences.getInstance()).setBool('dungGhiLichSu', v);
                  } catch (_) {}
                  if (mounted) setState(() => _dungGhi = v);
                },
              ),
              if (ls.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text(Chu.kChuaXem, style: TextStyle(color: MauK.phu))),
              for (final m in ls)
                Dismissible(
                  key: ValueKey('ls_${m.v.id}'),
                  direction: DismissDirection.horizontal,
                  background: const ColoredBox(color: Color(0xFF3A1416), child: Align(alignment: Alignment.centerLeft, child: Padding(padding: EdgeInsets.only(left: 20), child: Icon(Icons.delete_outline, color: MauK.doK)))),
                  secondaryBackground: const ColoredBox(color: Color(0xFF3A1416), child: Align(alignment: Alignment.centerRight, child: Padding(padding: EdgeInsets.only(right: 20), child: Icon(Icons.delete_outline, color: MauK.doK)))),
                  onDismissed: (_) => _xoaLs(m),
                  child: Row(children: [
                    Expanded(child: _DongK(v: m.v, onTap: () => moVideoYt(context, m.v, goc: widget.goc, dich: widget.dich, ms: m.phan < 0.95 ? m.ms : 0))),
                    IconButton(
                      key: Key('xoaLs_${m.v.id}'),
                      tooltip: Chu.xoa,
                      icon: const Icon(Icons.close, color: MauK.phu),
                      onPressed: () => _xoaLs(m),
                    ),
                  ]),
                ),
            ]),
    );
  }
}
