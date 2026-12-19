// MENU ⋮ CỦA MỖI VIDEO + TRANG KÊNH + TRANG DANH SÁCH PHÁT (1.6.6, mẫu đã duyệt).
//
// LỖI DỰ KIẾN (bài kiểm tra: test/menu_video_test.dart, mã N…):
//  N1 "Phát tiếp theo" khi chưa có video nào đang phát → mở luôn video đó
//  N2 thêm vào danh sách phát: trùng tên → dùng danh sách có sẵn; video đã có → báo "đã có", không thêm lần 2
//  N3 trang kênh tải lỗi → chữ báo + Thử lại; cuộn gần cuối → tải trang sau một lần
//  N4 menu mở từ màn phát của chính video đó → "Phát nền"/"Cửa sổ nhỏ" áp dụng ngay, không mở lại video
import 'package:flutter/material.dart';
import 'bao_nhe.dart';
import 'anh_mang.dart';
import 'chu.dart';
import 'hop_den.dart';
import 'man_hinh_youtube.dart';
import 'phien_phat.dart';
import 'youtube.dart';
export 'man_hinh_kenh.dart';

void baoNhanh(BuildContext context, String chu) {
  baoNhe(context, chu);
}

/// 1.9.9 X30: bấm ⋮ hai lần nhanh → không mở hai lần; chạm thứ hai rơi vào nền mờ ngay sau khi mở không đóng mất menu.
///  Cờ chỉ giữ trong lúc menu ĐANG CHUẨN BỊ (đọc Xem sau…) — bảng hiện lên là thả cờ, nên không thể kẹt.
bool _menuDangMo = false;
DateTime _lucMoMenu = DateTime(2000);

Future<void> moMenuVideo(BuildContext context, VideoYt v, {String goc = 'en', String dich = 'vi', void Function(CheDoMo)? apDungTaiCho}) async {
  if (_menuDangMo) return;
  _menuDangMo = true;
  try {
    await _moMenuVideo(context, v, goc: goc, dich: dich, apDungTaiCho: apDungTaiCho);
  } finally {
    _menuDangMo = false;
  }
}

Future<void> _moMenuVideo(BuildContext context, VideoYt v, {String goc = 'en', String dich = 'vi', void Function(CheDoMo)? apDungTaiCho}) async {
  HopDen.thaoTac('Mở menu ⋮ của ${v.id}');
  final xemSau = (await KhoRieng.xemSau()).any((x) => x.id == v.id);
  if (!context.mounted) return;
  Widget muc(String khoa, IconData icon, String chu, VoidCallback bam) => ListTile(
        key: Key('menu_$khoa'),
        leading: Icon(icon),
        title: Text(chu, style: const TextStyle(fontSize: 15.5)),
        minTileHeight: 52,
        onTap: bam,
      );
  _lucMoMenu = DateTime.now();
  _menuDangMo = false; // bảng sắp hiện: chạm thứ hai rơi vào nền mờ đã có PopScope lo
  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true, // 1.9.9 MN9: bảng cao vừa đủ mọi mục (trước bị giới hạn 9/16 màn → mục cuối khuất)
    backgroundColor: const Color(0xFF2A2B30),
    builder: (ctx) {
      void dongRoi(void Function() f) {
        Navigator.of(ctx).pop();
        f();
      }

      // X30: chạm vào nền mờ / nút Quay lại trong 0,25 giây đầu (thường là chạm thứ hai của cú bấm đúp) không đóng menu
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (daDong, _) {
          if (!daDong && DateTime.now().difference(_lucMoMenu) > const Duration(milliseconds: 250)) Navigator.of(ctx).pop();
        },
        child: Theme(
        data: chuDeToi(),
        child: SafeArea(
          child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(v.ten.isEmpty ? 'Video ${v.id}' : v.ten, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                if (v.kenh.isNotEmpty) Text(v.kenh, style: const TextStyle(fontSize: 13, color: MauYt.chuPhu)),
              ]),
            ),
            muc('nen', Icons.headphones_outlined, Chu.nutPhatNen, () => dongRoi(() => _moVoiCheDo(context, v, CheDoMo.nen, goc, dich, apDungTaiCho))),
            muc('nho', Icons.picture_in_picture_alt_outlined, Chu.cuaSoNho, () => dongRoi(() => _moVoiCheDo(context, v, CheDoMo.nho, goc, dich, apDungTaiCho))),
            muc('tiep', Icons.queue_play_next, Chu.phatTiepTheo, () => dongRoi(() => _phatTiep(context, v, goc, dich))),
            muc('ds', Icons.playlist_add, Chu.themVaoDs, () => dongRoi(() => chonDanhSach(context, v))),
            muc('xemSau', xemSau ? Icons.watch_later : Icons.watch_later_outlined, xemSau ? Chu.boXemSau : Chu.xemSau, () => dongRoi(() async {
                  final co = await KhoRieng.doiXemSau(v);
                  if (context.mounted) baoNhanh(context, co ? Chu.daThemXemSau : Chu.daBoXemSau);
                })),
            muc('youtube', Icons.smart_display_outlined, Chu.moTrenYoutube, () => dongRoi(() {
                  final dangXem = PhienPhat.ban.id == v.id;
                  if (dangXem) PhienPhat.ban.them?.chay(false);
                  NguonThem.moYoutube(v.id, giay: dangXem ? PhienPhat.ban.ms ~/ 1000 : 0);
                })),
            muc('chiaSe', Icons.share_outlined, Chu.chiaSe, () => dongRoi(() => NguonThem.chiaSe(v))),
            const Divider(height: 8, color: Color(0xFF3A3B40)),
            // mục 8: như YouTube — ẩn khỏi đề xuất, có Hoàn tác
            muc('khongQuanTam', Icons.not_interested, Chu.khongQuanTam, () => dongRoi(() async {
                  await AnK.anVideo(v, true);
                  if (context.mounted) _baoHoanTac(context, Chu.daAnVideo, () => AnK.anVideo(v, false));
                })),
            if (AnK.khoaKenh(v).isNotEmpty)
              muc('khongKenh', Icons.do_not_disturb_on_outlined, Chu.khongDeXuatKenh, () => dongRoi(() async {
                    await AnK.anKenh(v, true);
                    if (context.mounted) _baoHoanTac(context, '${Chu.daAnKenh} ${v.kenh}', () => AnK.anKenh(v, false));
                  })),
          ])),
        ),
      ));
    },
  );
}

void _baoHoanTac(BuildContext context, String chu, Future<void> Function() hoanTac) {
  baoNhe(context, chu, nut: Chu.hoanTac, bamNut: hoanTac);
}

void _moVoiCheDo(BuildContext context, VideoYt v, CheDoMo c, String goc, String dich, void Function(CheDoMo)? taiCho) {
  if (taiCho != null && PhienPhat.ban.id == v.id) return taiCho(c); // N4
  moVideoYt(context, v, goc: goc, dich: dich, cheDo: c);
}

void _phatTiep(BuildContext context, VideoYt v, String goc, String dich) {
  if (PhienPhat.ban.khung == null) return _moVoiCheDo(context, v, CheDoMo.thuong, goc, dich, null); // N1
  if (PhienPhat.ban.id == v.id) return baoNhanh(context, Chu.dangPhatVideoNay); // 1.9.9 MN4: không xếp video đang phát vào hàng chờ của chính nó
  PhienPhat.ban.themHangCho(v);
  baoNhanh(context, '${Chu.daThemHangCho} (${PhienPhat.ban.hangCho.length})');
}

/// N2: chọn hoặc tạo danh sách phát rồi thêm video vào.
Future<void> chonDanhSach(BuildContext context, VideoYt v) async {
  final m = await KhoRieng.danhSach();
  if (!context.mounted) return;
  final ten = await showModalBottomSheet<String>(
    isScrollControlled: true,
    context: context,
    useSafeArea: true,
    backgroundColor: const Color(0xFF2A2B30),
    builder: (ctx) => Theme(
      data: chuDeToi(),
      child: SafeArea(
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(padding: EdgeInsets.fromLTRB(22, 4, 22, 6), child: Text(Chu.chonDs, style: TextStyle(fontSize: 13, color: MauYt.chuPhu))),
          for (final e in m.entries)
            ListTile(leading: const Icon(Icons.playlist_play), title: Text(e.key), subtitle: Text('${e.value.length} video'), onTap: () => Navigator.of(ctx).pop(e.key)),
          ListTile(
            key: const Key('taoDsMoi'),
            leading: const Icon(Icons.add),
            title: const Text(Chu.taoDsMoi),
            onTap: () async {
              final o = TextEditingController();
              final t = await showDialog<String>(
                context: ctx,
                builder: (d) => AlertDialog(
                  title: const Text(Chu.taoDsMoi),
                  content: TextField(key: const Key('oTenDs'), controller: o, autofocus: true, decoration: const InputDecoration(hintText: Chu.tenDs)),
                  actions: [
                    TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text(Chu.huyBo)),
                    TextButton(key: const Key('nutTaoDs'), onPressed: () => Navigator.of(d).pop(o.text), child: const Text(Chu.tao)),
                  ],
                ),
              );
              if (ctx.mounted) Navigator.of(ctx).pop(t);
            },
          ),
        ])),
      ),
    ),
  );
  if (ten == null || ten.trim().isEmpty) return;
  final moi = await KhoRieng.themVaoDs(ten, v);
  if (context.mounted) baoNhanh(context, moi ? '${Chu.daThemVao} "${ten.trim()}"' : '${Chu.daCoTrong} "${ten.trim()}"');
}

// ---------- 1.6.12: nút Lưu dưới video đang phát ----------
//  LU1 bảng "Lưu video vào": tích/bỏ Xem sau và từng danh sách, ghi ngay khi bấm
//  LU2 tạo danh sách mới ngay trong bảng → video được thêm vào danh sách đó
//  LU3 đóng bảng → nút Lưu tô xanh nếu video nằm trong ít nhất một chỗ
//  LU4 bấm nhanh 2 lần vào một ô → chỉ tính 1 lần
//  LU5 đổi video nhanh → nút không hiện trạng thái của video cũ

/// Video [id] đang nằm trong Xem sau không, và trong những danh sách nào.
Future<({bool xemSau, Set<String> ds})> choLuuCua(String id) async {
  final xs = (await KhoRieng.xemSau()).any((x) => x.id == id);
  final m = await KhoRieng.danhSach();
  return (xemSau: xs, ds: {for (final e in m.entries) if (e.value.any((x) => x.id == id)) e.key});
}

Future<String?> _hoiTenDs(BuildContext ctx) {
  final o = TextEditingController();
  return showDialog<String>(
    context: ctx,
    builder: (d) => AlertDialog(
      title: const Text(Chu.taoDsMoi),
      content: TextField(key: const Key('oTenDs'), controller: o, autofocus: true, decoration: const InputDecoration(hintText: Chu.tenDs)),
      actions: [
        TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text(Chu.huyBo)),
        TextButton(key: const Key('nutTaoDs'), onPressed: () => Navigator.of(d).pop(o.text), child: const Text(Chu.tao)),
      ],
    ),
  );
}

/// LU1–LU2: bảng chọn chỗ lưu.
Future<void> moBangLuu(BuildContext context, VideoYt v) async {
  HopDen.thaoTac('Mở bảng Lưu cho ${v.id}');
  var m = await KhoRieng.danhSach();
  var co = await choLuuCua(v.id);
  var ban = false; // LU4: đang ghi thì bỏ qua lần bấm tiếp, tránh bấm nhanh 2 lần bật rồi tắt nhầm
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF2A2B30),
    builder: (ctx) => Theme(
      data: chuDeToi(),
      child: StatefulBuilder(builder: (ctx, dat) {
        Future<void> napLai() async {
          final m2 = await KhoRieng.danhSach();
          final co2 = await choLuuCua(v.id);
          if (ctx.mounted) {
            dat(() {
              m = m2; // gán cùng lúc để không hiện nửa cũ nửa mới
              co = co2;
            });
          }
        }

        Widget o(String k, String ten, bool on, String? phu, Future<void> Function() bam) => CheckboxListTile(
              key: Key(k),
              value: on,
              onChanged: (_) async {
                if (ban) return;
                ban = true;
                try {
                  await bam();
                  await napLai();
                } finally {
                  ban = false;
                }
              },
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(ten, maxLines: 1, overflow: TextOverflow.ellipsis),
              secondary: phu == null ? null : Text(phu, style: const TextStyle(fontSize: 12, color: MauYt.chuPhu)),
            );

        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.7),
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.fromLTRB(20, 4, 20, 6), child: Text(Chu.luuVao, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                o('luuO_xemSau', Chu.xemSau, co.xemSau, null, () => KhoRieng.doiXemSau(v).then((_) {})),
                for (final e in m.entries)
                  o('luuO_${e.key}', e.key, co.ds.contains(e.key), '${e.value.length} video', () async {
                    if (co.ds.contains(e.key)) {
                      await KhoRieng.boKhoiDs(e.key, v.id);
                      HopDen.thaoTac('Bỏ ${v.id} khỏi danh sách "${e.key}"');
                    } else {
                      await KhoRieng.themVaoDs(e.key, v);
                    }
                  }),
                ListTile(
                  key: const Key('luuTaoDs'),
                  leading: const Icon(Icons.add, color: Color(0xFF6FA0FF)), // 5,5:1 trên nền bảng
                  title: const Text(Chu.taoDsMoi, style: TextStyle(color: Color(0xFF6FA0FF), fontWeight: FontWeight.w600)),
                  onTap: () async {
                    final t = await _hoiTenDs(ctx);
                    if (t == null || t.trim().isEmpty) return;
                    await KhoRieng.themVaoDs(t, v);
                    await napLai();
                  },
                ),
              ]),
            ),
          ),
        );
      }),
    ),
  );
}

/// LU3: nút dấu trang. Tự đọc lại trạng thái sau khi đóng bảng.
class NutLuu extends StatefulWidget {
  final VideoYt v;
  const NutLuu({super.key, required this.v});
  @override
  State<NutLuu> createState() => _NutLuuState();
}

class _NutLuuState extends State<NutLuu> {
  bool _co = false;

  @override
  void initState() {
    super.initState();
    _doc();
  }

  @override
  void didUpdateWidget(NutLuu cu) {
    super.didUpdateWidget(cu);
    if (cu.v.id != widget.v.id) _doc();
  }

  Future<void> _doc() async {
    final id = widget.v.id; // LU5: đổi video nhanh → bỏ kết quả của video cũ
    final c = await choLuuCua(id);
    if (mounted && widget.v.id == id) setState(() => _co = c.xemSau || c.ds.isNotEmpty);
  }

  @override
  Widget build(BuildContext context) {
    final toi = Theme.of(context).brightness == Brightness.dark;
    // tối: nền #26272C, xanh #4F8CFF 4,6:1 · sáng: nền #EEEFF2, chữ #141416, xanh đậm #2058C8
    final nen = toi ? MauYt.o : const Color(0xFFEEEFF2);
    final mau = _co ? (toi ? MauYt.nhan : const Color(0xFF6A3FC0)) : (toi ? MauYt.chu : MauYt.nen);
    return IconButton(
        key: const Key('nutLuu'),
        tooltip: Chu.luu,
        style: IconButton.styleFrom(backgroundColor: nen),
        icon: Icon(_co ? Icons.bookmark : Icons.bookmark_border, color: mau),
        onPressed: () async {
          await moBangLuu(context, widget.v);
          _doc();
        },
      );
  }
}

/// Nút ⋮ dùng chung.
class NutMenu extends StatelessWidget {
  final VideoYt v;
  final String goc, dich;
  const NutMenu({super.key, required this.v, this.goc = 'en', this.dich = 'vi'});
  @override
  Widget build(BuildContext context) => IconButton(
        key: Key('nutMenu_${v.id}'),
        tooltip: Chu.them,
        icon: Icon(Icons.more_vert, color: Theme.of(context).colorScheme.onSurfaceVariant),
        onPressed: () => moMenuVideo(context, v, goc: goc, dich: dich),
      );
}

/// Một dòng video nhỏ (ảnh bên trái) cho Tiếp theo / trang kênh / danh sách phát.
class DongVideo extends StatelessWidget {
  final VideoYt v;
  final VoidCallback onTap;
  final String? meta;
  final Widget? cuoi;
  const DongVideo({super.key, required this.v, required this.onTap, this.meta, this.cuoi});
  @override
  Widget build(BuildContext context) {
    final phu = meta ?? [v.kenh, luotXem(v.xem), v.luc].where((s) => s.isNotEmpty).join(' · ');
    return Padding(
      key: Key('dong_${v.id}'),
      padding: const EdgeInsets.fromLTRB(16, 6, 0, 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 150, child: AnhVideo(v: v, bo: 10)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(v.ten, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, height: 1.35, color: Theme.of(context).colorScheme.onSurface)),
                  if (phu.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text(phu, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant))),
                ]),
              ),
            ]),
          ),
        ),
        cuoi ?? NutMenu(v: v),
      ]),
    );
  }
}

/// Ảnh kênh tròn (ảnh lỗi → chữ cái đầu).
class AnhKenh extends StatelessWidget {
  final String anh, ten;
  final double co;
  const AnhKenh({super.key, required this.anh, required this.ten, this.co = 34});
  @override
  Widget build(BuildContext context) {
    final chu = Text(ten.isEmpty ? '' : ten.characters.first.toUpperCase(), style: TextStyle(color: MauYt.chu, fontSize: co * 0.42));
    return ClipOval(
      child: SizedBox(
        width: co,
        height: co,
        child: anh.isEmpty
            ? ColoredBox(color: MauYt.o, child: Center(child: chu))
            : AnhMang(anh, nen: MauYt.o, choTai: false, khiLoi: ColoredBox(color: MauYt.o, child: Center(child: chu))),
      ),
    );
  }
}

/// Nút Theo dõi / Đang theo dõi.
class NutTheoDoi extends StatefulWidget {
  final KenhYt kenh;
  final bool to;
  const NutTheoDoi({super.key, required this.kenh, this.to = false});
  @override
  State<NutTheoDoi> createState() => _NutTheoDoiState();
}

class _NutTheoDoiState extends State<NutTheoDoi> {
  bool? _co;
  @override
  void initState() {
    super.initState();
    KhoRieng.dangTheoDoi(widget.kenh.url).then((c) => mounted ? setState(() => _co = c) : null);
  }

  @override
  Widget build(BuildContext context) {
    final co = _co ?? false;
    final nut = FilledButton(
      key: const Key('nutTheoDoi'),
      style: FilledButton.styleFrom(
        backgroundColor: co ? MauYt.o : MauYt.chu,
        foregroundColor: co ? MauYt.chu : MauYt.nen,
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: widget.to ? 12 : 8),
        minimumSize: const Size(48, 36),
      ),
      onPressed: widget.kenh.url.isEmpty
          ? null
          : () async {
              setState(() => _co = !co);
              await KhoRieng.theoDoi(widget.kenh, !co);
            },
      child: Text(co ? Chu.dangTheoDoi : Chu.theoDoi, style: const TextStyle(fontWeight: FontWeight.w600)),
    );
    return widget.to ? SizedBox(width: double.infinity, child: nut) : nut;
  }
}

// ================= TRANG DANH SÁCH PHÁT / XEM SAU =================
class ManHinhDanhSach extends StatefulWidget {
  final String ten; // rỗng = Xem sau
  final String goc, dich;
  const ManHinhDanhSach({super.key, required this.ten, this.goc = 'en', this.dich = 'vi'});
  @override
  State<ManHinhDanhSach> createState() => _ManHinhDanhSachState();
}

class _ManHinhDanhSachState extends State<ManHinhDanhSach> {
  List<VideoYt> _ds = [];
  bool get _xemSau => widget.ten.isEmpty;

  @override
  void initState() {
    super.initState();
    _nap();
  }

  Future<void> _nap() async {
    final ds = _xemSau ? await KhoRieng.xemSau() : (await KhoRieng.danhSach())[widget.ten] ?? [];
    if (mounted) setState(() => _ds = ds);
  }

  Future<void> _bo(VideoYt v) async {
    _xemSau ? await KhoRieng.doiXemSau(v) : await KhoRieng.boKhoiDs(widget.ten, v.id);
    // 1.9.9 L2B-15: đang phát danh sách mà bỏ một bài → bỏ luôn bài đó khỏi hàng chờ (trước vẫn phát tới nó)
    final pp = PhienPhat.ban;
    if (pp.hangChoTuDs && pp.hangCho.any((x) => x.id == v.id)) {
      pp.hangCho.removeWhere((x) => x.id == v.id);
      HopDen.ghi('TT', 'Bỏ ${v.id} khỏi danh sách → bỏ khỏi hàng chờ (còn ${pp.hangCho.length})');
    }
    _nap();
  }

  void _phatTatCa({bool tron = false}) {
    if (_ds.isEmpty) return;
    HopDen.thaoTac('${tron ? 'Trộn bài' : 'Phát tất cả'} "${_xemSau ? Chu.xemSau : widget.ten}" (${_ds.length} video)');
    final ds = [..._ds];
    if (tron) ds.shuffle(); // mục 13
    phatDanhSachYt(context, ds, 0, goc: widget.goc, dich: widget.dich);
  }

  @override
  Widget build(BuildContext context) => Theme(
        data: chuDeToi(),
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: MauYt.nen,
            title: Text(_xemSau ? Chu.xemSau : widget.ten, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
            actions: [
              if (!_xemSau)
                IconButton(
                  tooltip: Chu.xoaDs,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (!await hoiChac(context, '${Chu.hoiXoaDs} “${widget.ten}”?')) return; // 1.9.9 L2B-8
                    await KhoRieng.xoaDs(widget.ten);
                    if (context.mounted) Navigator.of(context).maybePop();
                  },
                ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + (PhienPhat.ban.coMini ? 84 : 16)),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Row(children: [
                  Expanded(child: Text('${_ds.length} video', style: const TextStyle(color: MauYt.chuPhu))),
                  IconButton(key: const Key('tronBai'), tooltip: Chu.tronBai, onPressed: _ds.length < 2 ? null : () => _phatTatCa(tron: true), icon: const Icon(Icons.shuffle)),
                  const SizedBox(width: 4),
                  FilledButton.icon(key: const Key('phatTatCa'), onPressed: _ds.isEmpty ? null : _phatTatCa, icon: const Icon(Icons.play_arrow), label: const Text(Chu.phatTatCa)),
                ]),
              ),
              if (_ds.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Text(Chu.dsTrong, textAlign: TextAlign.center, style: TextStyle(color: MauYt.chuPhu))),
              for (final (i, v) in _ds.indexed)
                DongVideo(
                  v: v,
                  onTap: () => phatDanhSachYt(context, _ds, i, goc: widget.goc, dich: widget.dich), // 1.9.9 DS1
                  cuoi: IconButton(tooltip: Chu.boKhoiDs, icon: const Icon(Icons.close, color: MauYt.chuPhu), onPressed: () => _bo(v)),
                ),
            ],
          ),
        ),
      );
}

// ================= SỔ TAY CÂU HAY (1.6.6.1) =================
class ManHinhSoTay extends StatefulWidget {
  final String goc, dich;
  const ManHinhSoTay({super.key, this.goc = 'en', this.dich = 'vi'});
  @override
  State<ManHinhSoTay> createState() => _ManHinhSoTayState();
}

class _ManHinhSoTayState extends State<ManHinhSoTay> {
  List<CauLuu> _ds = [];
  @override
  void initState() {
    super.initState();
    _nap();
  }

  Future<void> _nap() async {
    final d = await SoTay.doc();
    if (mounted) setState(() => _ds = d);
  }

  String _gio(int ms) {
    final g = ms ~/ 1000;
    return '${g ~/ 60}:${(g % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => Theme(
        data: chuDeToi(),
        child: Scaffold(
          appBar: AppBar(backgroundColor: MauYt.nen, title: const Text(Chu.soTay, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500))),
          body: _ds.isEmpty
              ? const Padding(padding: EdgeInsets.all(32), child: Text(Chu.soTayTrong, textAlign: TextAlign.center, style: TextStyle(color: MauYt.chuPhu)))
              : ListView(
                  padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + (PhienPhat.ban.coMini ? 84 : 16)),
                  children: [
                    for (final c in _ds)
                      Dismissible(
                        key: ValueKey('${c.id}_${c.ms}'),
                        onDismissed: (_) async {
                          await SoTay.xoa(c);
                          _nap();
                          if (!context.mounted) return;
                          // 1.9.9 L2B-21: vuốt nhầm → Hoàn tác
                          baoNhe(context, Chu.daXoa, nut: Chu.hoanTac, bamNut: () async {
                            HopDen.thaoTac('Hoàn tác xoá câu sổ tay');
                            await SoTay.them(c);
                            _nap();
                          });
                        },
                        child: ListTile(
                          title: Text(c.vi.isNotEmpty ? c.vi : c.en, style: const TextStyle(fontSize: 15)),
                          subtitle: Text('${c.vi.isNotEmpty ? '${c.en}\n' : ''}${c.ten} · ${_gio(c.ms)}', style: const TextStyle(color: MauYt.chuPhu)),
                          isThreeLine: c.vi.isNotEmpty,
                          onTap: () => moVideoYt(context, VideoYt(id: c.id, ten: c.ten), goc: widget.goc, dich: widget.dich, ms: c.ms),
                        ),
                      ),
                  ],
                ),
        ),
      );
}
