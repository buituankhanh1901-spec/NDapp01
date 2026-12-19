// Trang kênh giống YouTube (1.6.6.2).
//  KN1 đầu trang: ảnh bìa, ảnh kênh, tên, @tên, người đăng ký, một dòng mô tả "…xem thêm" (bấm → thẻ Giới thiệu), Theo dõi
//  KN2 thẻ: Trang chủ (tự ghép) · Video · Shorts · Trực tiếp · Danh sách phát · Giới thiệu — chỉ hiện thẻ kênh có
//  KN3 mỗi thẻ tự tải khi mở, cuộn gần cuối thì tải trang sau, giữ nguyên khi đổi qua lại
//  KN4 Trang chủ: video mới nhất to ở trên, rồi các hàng Video / Shorts / Danh sách phát cuộn ngang, bấm "›" sang thẻ đó
//  KN5 video đang phát trực tiếp → 1.7.7: mở màn xem live trong app (trước đây mở app gốc)
//  KN6 Giới thiệu: mô tả đầy đủ, nút dịch sang tiếng Việt, nút xem Bài đăng của kênh trên YouTube
//  KN7 Danh sách phát: trang riêng, "Phát tất cả" = mở video đầu + đưa các video còn lại vào hàng chờ
//  KN8 (1.7.3.8 mục 12) kính lúp trên đầu trang kênh → tìm video CHỈ trong kênh này
//  KN9 (mục 13) Danh sách phát: "Trộn bài" = phát theo thứ tự ngẫu nhiên
import 'package:flutter/material.dart';
import 'bao_nhe.dart';
import 'anh_mang.dart';
import 'chu.dart';
import 'dong_co.dart';
import 'hop_den.dart';
import 'man_hinh_youtube.dart';
import 'menu_video.dart';
import 'phien_phat.dart';
import 'youtube.dart';

const _tenThe = {'videos': Chu.theKenhVideo, 'shorts': Chu.theShorts, 'livestreams': Chu.theTrucTiep, 'playlists': Chu.theDanhSach};

double _dayDuoi(BuildContext c) => MediaQuery.paddingOf(c).bottom + (PhienPhat.ban.coMini ? 84 : 16);

class ManHinhKenh extends StatefulWidget {
  final KenhYt kenh;
  final String goc, dich;
  const ManHinhKenh({super.key, required this.kenh, this.goc = 'en', this.dich = 'vi'});
  @override
  State<ManHinhKenh> createState() => _ManHinhKenhState();
}

class _ManHinhKenhState extends State<ManHinhKenh> {
  Map? _tt;
  bool _loi = false;

  @override
  void initState() {
    super.initState();
    HopDen.thaoTac('Mở kênh ${widget.kenh.ten}');
    KhoRieng.ghiThay(widget.kenh.url, NguonThem.moiNhatKenh[widget.kenh.url] ?? const []); // 1.6.12 M2: mở kênh → hết "mới"
    _tai();
  }

  Future<void> _tai() async {
    setState(() => _loi = false);
    final r = await NguonThem.kenh(widget.kenh.url);
    if (!mounted) return;
    setState(() {
      _tt = r;
      _loi = r == null;
    });
  }

  /// Thứ tự thẻ: Trang chủ, các thẻ kênh có (đúng thứ tự YouTube), Giới thiệu.
  List<(String loai, String ma)> get _cacThe {
    final the = [for (final t in ((_tt?['the'] as List?) ?? const [])) ((t as Map)['loai'] as String, t['ma'] as String)];
    the.sort((a, b) => _tenThe.keys.toList().indexOf(a.$1).compareTo(_tenThe.keys.toList().indexOf(b.$1)));
    return [('trangChu', ''), ...the, ('gioiThieu', '')];
  }

  @override
  Widget build(BuildContext context) {
    final t = _tt;
    final ten = (t?['ten'] as String?) ?? widget.kenh.ten;
    final anh = (t?['anh'] as String?)?.isNotEmpty == true ? t!['anh'] as String : widget.kenh.anh;
    final kenh = KenhYt(url: widget.kenh.url, ten: ten, anh: anh);
    final the = t == null ? const <(String, String)>[] : _cacThe;
    return Theme(
      data: chuDeToi(),
      child: DefaultTabController(
        key: ValueKey(the.length),
        length: the.length,
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: MauYt.nen,
            title: Text(ten, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
            actions: [
              IconButton(
                  key: const Key('kenhTim'),
                  tooltip: Chu.timTrongKenh,
                  icon: const Icon(Icons.search),
                  onPressed: () {
                    HopDen.thaoTac('Mở tìm trong kênh $ten');
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => TimTrongKenh(kenh: kenh, goc: widget.goc, dich: widget.dich)));
                  }),
              IconButton(key: const Key('kenhMoYoutube'), tooltip: Chu.moTrenYoutube, icon: const Icon(Icons.smart_display_outlined), onPressed: () => NguonThem.moTrangYoutube(widget.kenh.url)),
            ],
          ),
          body: ListenableBuilder(
            listenable: PhienPhat.ban,
            builder: (context, _) {
              if (t == null) {
                return ListView(key: const Key('dsKenh'), children: [
                  _DauKenh(kenh: kenh, tt: null),
                  if (_loi)
                    Padding(
                      key: const Key('baoLoiKenh'),
                      padding: const EdgeInsets.all(24),
                      child: Column(children: [
                        const Text(Chu.khongTai, textAlign: TextAlign.center, style: TextStyle(color: MauYt.chuPhu)),
                        const SizedBox(height: 8),
                        OutlinedButton(onPressed: _tai, child: const Text(Chu.thuLai)),
                      ]),
                    )
                  else
                    const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator(strokeWidth: 2.5))),
                ]);
              }
              return NestedScrollView(
                key: const Key('dsKenh'),
                headerSliverBuilder: (_, __) => [
                  SliverToBoxAdapter(child: _DauKenh(kenh: kenh, tt: t, xemThem: () => DefaultTabController.of(context).animateTo(the.length - 1))),
                  SliverPersistentHeader(pinned: true, delegate: _GhimThe(the.map((x) => x.$1).toList())),
                ],
                body: TabBarView(children: [
                  for (final (loai, ma) in the)
                    switch (loai) {
                      'trangChu' => _TrangChu(key: const PageStorageKey('kenh_trangChu'), tt: t, cacThe: the, goc: widget.goc, dich: widget.dich),
                      'gioiThieu' => _GioiThieu(key: const PageStorageKey('kenh_gioiThieu'), tt: t, url: widget.kenh.url),
                      _ => _TheKenh(key: PageStorageKey('kenh_$loai'), loai: loai, ma: ma, goc: widget.goc, dich: widget.dich),
                    }
                ]),
              );
            },
          ),
        ),
      ),
    );
  }
}

// ---------------- KN1 đầu trang ----------------
class _DauKenh extends StatelessWidget {
  final KenhYt kenh;
  final Map? tt;
  final VoidCallback? xemThem;
  const _DauKenh({required this.kenh, required this.tt, this.xemThem});
  @override
  Widget build(BuildContext context) {
    final bia = (tt?['bia'] as String?) ?? '';
    final sub = soGon(((tt?['sub'] as num?) ?? 0).toInt());
    final handle = (tt?['handle'] as String?) ?? '';
    final moTa = ((tt?['mota'] as String?) ?? '').trim().split('\n').firstWhere((s) => s.trim().isNotEmpty, orElse: () => '');
    final phu = [handle, if (sub.isNotEmpty) '$sub ${Chu.nguoiDangKy}'].where((s) => s.isNotEmpty).join(' · ');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (bia.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: ClipRRect(borderRadius: BorderRadius.circular(14), child: AspectRatio(aspectRatio: 6.2, child: Image.network(bia, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: MauYt.o)))),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Row(children: [
          AnhKenh(anh: kenh.anh, ten: kenh.ten, co: 72),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(kenh.ten, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: MauYt.chu))),
                if (tt?['xacMinh'] == true) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.verified, size: 18, color: MauYt.chuPhu)),
              ]),
              if (phu.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text(phu, style: const TextStyle(fontSize: 13, color: MauYt.chuPhu))),
            ]),
          ),
        ]),
      ),
      if (moTa.isNotEmpty)
        InkWell(
          key: const Key('kenhXemThem'),
          onTap: xemThem,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: moTa.length > 70 ? '${moTa.substring(0, 70)}…' : moTa),
                const TextSpan(text: '  ${Chu.xemThem}', style: TextStyle(color: MauYt.chu, fontWeight: FontWeight.w600)),
              ]),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: MauYt.chuPhu),
            ),
          ),
        ),
      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: NutTheoDoi(kenh: kenh, to: true)),
    ]);
  }
}

class _GhimThe extends SliverPersistentHeaderDelegate {
  final List<String> loai;
  _GhimThe(this.loai);
  @override
  double get minExtent => 48;
  @override
  double get maxExtent => 48;
  @override
  bool shouldRebuild(_GhimThe o) => o.loai.join() != loai.join();
  @override
  Widget build(BuildContext context, double _, bool __) => Container(
        color: MauYt.nen,
        child: TabBar(
          key: const Key('theKenh'),
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: MauYt.chu,
          unselectedLabelColor: MauYt.chuPhu,
          indicatorColor: MauYt.chu,
          dividerColor: MauYt.vach,
          labelStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          tabs: [for (final l in loai) Tab(key: Key('the_$l'), text: switch (l) { 'trangChu' => Chu.theTrangChu, 'gioiThieu' => Chu.theGioiThieu, _ => _tenThe[l] ?? l })],
        ),
      );
}

// ---------------- KN3 một thẻ (Video / Shorts / Trực tiếp / Danh sách phát) ----------------
class _TheKenh extends StatefulWidget {
  final String loai, ma, goc, dich;
  const _TheKenh({super.key, required this.loai, required this.ma, required this.goc, required this.dich});
  @override
  State<_TheKenh> createState() => _TheKenhState();
}

class _TheKenhState extends State<_TheKenh> with AutomaticKeepAliveClientMixin {
  final List<VideoYt> _video = [];
  final List<DsPhatYt> _ds = [];
  final Set<String> _truc = {};
  String? _tiep;
  bool _dangTai = false, _loi = false, _xong = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _tai();
  }

  Future<void> _tai({bool tiep = false}) async {
    if (_dangTai || (tiep && _tiep == null)) return;
    setState(() {
      _dangTai = true;
      _loi = false;
    });
    final r = await NguonThem.theKenh(widget.ma, trang: tiep ? _tiep : null);
    if (!mounted) return;
    if (r == null) {
      setState(() {
        _dangTai = false;
        _loi = !tiep;
      });
      return;
    }
    final muc = ((r['muc'] as List?) ?? const []).cast<Map>();
    final moi = muc.map(VideoYt.tuMap).map(LocVideo.daLam).where((v) => !_video.any((c) => c.id == v.id)).toList();
    setState(() {
      _dangTai = false;
      _xong = true;
      _truc.addAll(muc.where((m) => m['truc'] == true).map((m) => m['id'] as String));
      _video.addAll(moi);
      _ds.addAll(((r['ds'] as List?) ?? const []).map((m) => DsPhatYt.tuMap(m as Map)));
      _tiep = r['tiep'] as String?;
    });
    if (moi.isNotEmpty) {
      LocVideo.lamDep(moi).then((x) {
        if (!mounted) return;
        final m = {for (final v in x) v.id: v};
        setState(() {
          for (var i = 0; i < _video.length; i++) {
            _video[i] = m[_video[i].id] ?? _video[i];
          }
        });
      });
    }
  }

  void _mo(VideoYt v) => moVideoYt(context, _truc.contains(v.id) ? v.doi(live: true) : v, goc: widget.goc, dich: widget.dich); // 1.7.7: live xem trong app

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final rong = !_dangTai && _xong && _video.isEmpty && _ds.isEmpty;
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.pixels > n.metrics.maxScrollExtent - 700) _tai(tiep: true);
        return false;
      },
      child: CustomScrollView(key: PageStorageKey('cuon_${widget.loai}'), slivers: [
        const SliverToBoxAdapter(child: SizedBox(height: 8)),
        if (widget.loai == 'shorts')
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 9 / 16),
              delegate: SliverChildBuilderDelegate((_, i) => TheShort(v: _video[i], onTap: () => _mo(_video[i])), childCount: _video.length),
            ),
          )
        else if (widget.loai == 'playlists')
          SliverList.builder(itemCount: _ds.length, itemBuilder: (_, i) => DongDsPhat(d: _ds[i], goc: widget.goc, dich: widget.dich))
        else
          SliverList.builder(
            itemCount: _video.length,
            itemBuilder: (_, i) {
              final v = _video[i];
              final truc = _truc.contains(v.id);
              return DongVideo(
                v: v,
                meta: truc ? Chu.dangTrucTiep : [luotXem(v.xem), v.luc].where((s) => s.isNotEmpty).join(' · '),
                onTap: () => _mo(v),
              );
            },
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(bottom: _dayDuoi(context)),
            child: _loi
                ? Padding(
                    key: Key('loiThe_${widget.loai}'),
                    padding: const EdgeInsets.all(24),
                    child: Column(children: [
                      const Text(Chu.khongTai, textAlign: TextAlign.center, style: TextStyle(color: MauYt.chuPhu)),
                      const SizedBox(height: 8),
                      OutlinedButton(onPressed: _tai, child: const Text(Chu.thuLai)),
                    ]),
                  )
                : _dangTai
                    ? const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)))
                    : rong
                        ? const Padding(padding: EdgeInsets.all(32), child: Text(Chu.theRong, textAlign: TextAlign.center, style: TextStyle(color: MauYt.chuPhu)))
                        : const SizedBox.shrink(),
          ),
        ),
      ]),
    );
  }
}

/// Ô Shorts dọc 9:16: ảnh, tên đè dưới, lượt xem.
class TheShort extends StatelessWidget {
  final VideoYt v;
  final VoidCallback onTap;
  const TheShort({super.key, required this.v, required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        key: Key('short_${v.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(fit: StackFit.expand, children: [
            AnhMang(v.anhNho, nen: MauYt.o),
            const DecoratedBox(
                decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xE6000000)]))),
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(v.ten, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600, height: 1.3)),
                if (v.xem > 0) Text(luotXem(v.xem), style: const TextStyle(color: Color(0xFFE0E0E0), fontSize: 12)),
              ]),
            ),
          ]),
        ),
      );
}

/// Một dòng danh sách phát: ảnh có nhãn số video, tên, kênh.
class DongDsPhat extends StatelessWidget {
  final DsPhatYt d;
  final String goc, dich;
  final double? rong;
  const DongDsPhat({super.key, required this.d, this.goc = 'en', this.dich = 'vi', this.rong});
  @override
  Widget build(BuildContext context) {
    final anh = ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(fit: StackFit.expand, children: [
          AnhMang(d.anh, nen: MauYt.o),
          Positioned(
            right: 6,
            bottom: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(4)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.playlist_play, size: 15, color: Colors.white),
                Text(' ${d.so} ${Chu.video}', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500)),
              ]),
            ),
          ),
        ]),
      ),
    );
    void mo() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ManHinhDsPhat(d: d, goc: goc, dich: dich)));
    final chu = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(d.ten, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, height: 1.35, color: MauYt.chu)),
      Padding(padding: const EdgeInsets.only(top: 3), child: Text(Chu.xemCaDanhSach, style: const TextStyle(fontSize: 12, color: MauYt.chuPhu))),
    ]);
    if (rong != null) {
      return SizedBox(width: rong, child: InkWell(key: Key('ds_${d.url}'), onTap: mo, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [anh, const SizedBox(height: 6), chu])));
    }
    return InkWell(
      key: Key('ds_${d.url}'),
      onTap: mo,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 150, child: anh), const SizedBox(width: 10), Expanded(child: chu)]),
      ),
    );
  }
}

// ---------------- KN4 Trang chủ tự ghép ----------------
class _TrangChu extends StatefulWidget {
  final Map tt;
  final List<(String, String)> cacThe;
  final String goc, dich;
  const _TrangChu({super.key, required this.tt, required this.cacThe, required this.goc, required this.dich});
  @override
  State<_TrangChu> createState() => _TrangChuState();
}

class _TrangChuState extends State<_TrangChu> with AutomaticKeepAliveClientMixin {
  List<VideoYt> _video = [];
  List<VideoYt> _shorts = [];
  List<DsPhatYt> _ds = [];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _video = ((widget.tt['muc'] as List?) ?? const []).map((m) => LocVideo.daLam(VideoYt.tuMap(m as Map))).where((v) => !v.ngan).toList();
    LocVideo.lamDep(_video).then((x) {
      if (mounted) setState(() => _video = x);
    });
    for (final (loai, ma) in widget.cacThe) {
      if (loai != 'shorts' && loai != 'playlists') continue;
      NguonThem.theKenh(ma).then((r) {
        if (!mounted || r == null) return;
        setState(() {
          if (loai == 'shorts') _shorts = ((r['muc'] as List?) ?? const []).map((m) => VideoYt.tuMap(m as Map)).toList();
          if (loai == 'playlists') _ds = ((r['ds'] as List?) ?? const []).map((m) => DsPhatYt.tuMap(m as Map)).toList();
        });
      });
    }
  }

  void _sang(String loai) {
    final i = widget.cacThe.indexWhere((x) => x.$1 == loai);
    if (i >= 0) DefaultTabController.of(context).animateTo(i);
  }

  Widget _tieuDe(String chu, String loai) => InkWell(
        key: Key('sang_$loai'),
        onTap: () => _sang(loai),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 8, 10),
          child: Row(children: [
            Text(chu, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: MauYt.chu)),
            const Icon(Icons.chevron_right, color: MauYt.chu),
          ]),
        ),
      );

  void _mo(VideoYt v) => moVideoYt(context, v, goc: widget.goc, dich: widget.dich);

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final dau = _video.firstOrNull;
    final rongThe = (MediaQuery.sizeOf(context).width * 0.62).clamp(180.0, 320.0);
    return ListView(key: const PageStorageKey('cuon_trangChu'), padding: EdgeInsets.only(bottom: _dayDuoi(context)), children: [
      if (dau == null) const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator(strokeWidth: 2.5))),
      if (dau != null)
        InkWell(
          key: const Key('kenhVideoDau'),
          onTap: () => _mo(dau),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AnhVideo(v: dau, bo: 0),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Text(dau.ten, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.35, color: MauYt.chu)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Text([luotXem(dau.xem), dau.luc].where((s) => s.isNotEmpty).join(' · '), style: const TextStyle(fontSize: 12, color: MauYt.chuPhu)),
            ),
          ]),
        ),
      if (_video.length > 1) ...[
        _tieuDe(Chu.theKenhVideo, 'videos'),
        SizedBox(
          height: rongThe * 9 / 16 + 62,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: (_video.length - 1).clamp(0, 12),
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final v = _video[i + 1];
              return SizedBox(
                width: rongThe,
                child: InkWell(
                  onTap: () => _mo(v),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    AnhVideo(v: v, bo: 10),
                    const SizedBox(height: 6),
                    Text(v.ten, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, height: 1.3, color: MauYt.chu)),
                  ]),
                ),
              );
            },
          ),
        ),
      ],
      if (_shorts.isNotEmpty) ...[
        _tieuDe(Chu.theShorts, 'shorts'),
        SizedBox(
          height: 250,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _shorts.length.clamp(0, 12),
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => SizedBox(width: 250 * 9 / 16, child: TheShort(v: _shorts[i], onTap: () => _mo(_shorts[i]))),
          ),
        ),
      ],
      if (_ds.isNotEmpty) ...[
        _tieuDe(Chu.theDanhSach, 'playlists'),
        SizedBox(
          height: rongThe * 9 / 16 + 70,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _ds.length.clamp(0, 12),
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) => DongDsPhat(d: _ds[i], goc: widget.goc, dich: widget.dich, rong: rongThe),
          ),
        ),
      ],
    ]);
  }
}

// ---------------- KN6 Giới thiệu ----------------
class _GioiThieu extends StatefulWidget {
  final Map tt;
  final String url;
  const _GioiThieu({super.key, required this.tt, required this.url});
  @override
  State<_GioiThieu> createState() => _GioiThieuState();
}

class _GioiThieuState extends State<_GioiThieu> with AutomaticKeepAliveClientMixin {
  String? _banDich;
  bool _dangDich = false, _xemDich = false;

  @override
  bool get wantKeepAlive => true;

  String get _moTa => ((widget.tt['mota'] as String?) ?? '').trim();

  Future<void> _dich() async {
    if (_banDich != null) return setState(() => _xemDich = !_xemDich);
    HopDen.thaoTac('Dịch mô tả kênh');
    setState(() => _dangDich = true);
    final doan = _moTa.split('\n');
    List<String> kq = const [];
    try {
      final r = await DongCo.kenh.invokeMethod<Map>('dichTieuDe', {'ds': doan, 'dich': 'vi'});
      kq = ((r?['ds'] as List?) ?? const []).cast<String>();
    } catch (e) {
      HopDen.loi('Dịch mô tả kênh: $e');
    }
    if (!mounted) return;
    setState(() {
      _dangDich = false;
      if (kq.length == doan.length) {
        _banDich = [for (var i = 0; i < doan.length; i++) doan[i].trim().isEmpty ? '' : (kq[i].trim().isEmpty ? doan[i] : kq[i])].join('\n');
        _xemDich = true;
      }
    });
    if (_banDich == null && mounted) baoNhe(context, Chu.dichLoi);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final sub = soGon(((widget.tt['sub'] as num?) ?? 0).toInt());
    return ListView(key: const PageStorageKey('cuon_gioiThieu'), padding: EdgeInsets.fromLTRB(16, 16, 16, _dayDuoi(context)), children: [
      const Text(Chu.moTaKenh, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: MauYt.chu)),
      const SizedBox(height: 8),
      SelectableText(_moTa.isEmpty ? Chu.chuaCoMoTa : (_xemDich ? _banDich! : _moTa), key: const Key('moTaKenh'), style: const TextStyle(fontSize: 14, height: 1.5, color: MauYt.chu)),
      if (_moTa.isNotEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('dichMoTa'),
            onPressed: _dangDich ? null : _dich,
            icon: _dangDich ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.translate, size: 18),
            label: Text(_xemDich ? Chu.xemBanGoc : Chu.dichSangViet),
          ),
        ),
      if (sub.isNotEmpty) ...[
        const Divider(height: 28, color: MauYt.vach),
        Row(children: [const Icon(Icons.person_outline, size: 20, color: MauYt.chuPhu), const SizedBox(width: 12), Text('$sub ${Chu.nguoiDangKy}', style: const TextStyle(color: MauYt.chu))]),
      ],
      const Divider(height: 28, color: MauYt.vach),
      OutlinedButton.icon(
        key: const Key('xemBaiDang'),
        onPressed: () => NguonThem.moTrangYoutube('${widget.url.replaceAll(RegExp(r'/+$'), '')}/posts'),
        icon: const Icon(Icons.forum_outlined),
        label: const Text(Chu.xemBaiDang),
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), foregroundColor: MauYt.chu, side: const BorderSide(color: MauYt.chuPhu)),
      ),
      const Padding(padding: EdgeInsets.only(top: 6), child: Text(Chu.baiDangGhiChu, style: TextStyle(fontSize: 12, color: MauYt.chuPhu))),
    ]);
  }
}

// ---------------- KN7 trang danh sách phát ----------------
/// 1.9.9 L9: danh sách phát nhiều trang (album dài) — trước chỉ các bài đã tải ở trang này vào hàng chờ.
/// Giờ tải nốt các trang sau ở nền (tối đa 20 trang) rồi nối vào cuối hàng chờ; người dùng đã mở video khác
/// (hàng chờ không còn là của danh sách này) thì dừng.
Future<void> _noiTrangSau(String url, String? tiep, List<VideoYt> daCo, {bool tron = false}) async {
  final p = PhienPhat.ban;
  final luot = p.doiHangCho;
  final co = {for (final v in daCo) v.id};
  var trang = tiep;
  for (var n = 0; trang != null && n < 20; n++) {
    final r = await NguonThem.danhSachPhat(url, trang: trang);
    if (p.doiHangCho != luot) return; // đã mở video ngoài danh sách / danh sách khác / tắt video (dong cũng tăng doiHangCho)
    final moi = ((r?['muc'] as List?) ?? const []).map((m) => LocVideo.daLam(VideoYt.tuMap(m as Map))).where((v) => co.add(v.id)).toList();
    if (tron) moi.shuffle();
    if (moi.isEmpty && r == null) return;
    p.hangCho.addAll(moi);
    if (moi.isNotEmpty) p.hangChoTuDs = true;
    HopDen.ghi('TT', 'Danh sách phát: nối thêm ${moi.length} bài trang sau vào hàng chờ (${p.hangCho.length})');
    trang = r?['tiep'] as String?;
  }
}

class ManHinhDsPhat extends StatefulWidget {
  final DsPhatYt d;
  final String goc, dich;
  const ManHinhDsPhat({super.key, required this.d, this.goc = 'en', this.dich = 'vi'});
  @override
  State<ManHinhDsPhat> createState() => _ManHinhDsPhatState();
}

class _ManHinhDsPhatState extends State<ManHinhDsPhat> {
  final List<VideoYt> _video = [];
  String? _tiep;
  bool _dangTai = false, _loi = false;

  @override
  void initState() {
    super.initState();
    HopDen.thaoTac('Mở danh sách phát ${widget.d.ten}');
    _tai();
  }

  Future<void> _tai({bool tiep = false}) async {
    if (_dangTai || (tiep && _tiep == null)) return;
    setState(() {
      _dangTai = true;
      _loi = false;
    });
    final r = await NguonThem.danhSachPhat(widget.d.url, trang: tiep ? _tiep : null);
    if (!mounted) return;
    final moi = ((r?['muc'] as List?) ?? const []).map((m) => LocVideo.daLam(VideoYt.tuMap(m as Map))).where((v) => !_video.any((c) => c.id == v.id)).toList();
    setState(() {
      _dangTai = false;
      _loi = r == null && !tiep;
      _video.addAll(moi);
      _tiep = r?['tiep'] as String?;
    });
    if (moi.isNotEmpty) {
      LocVideo.lamDep(moi).then((x) {
        if (!mounted) return;
        final m = {for (final v in x) v.id: v};
        setState(() {
          for (var i = 0; i < _video.length; i++) {
            _video[i] = m[_video[i].id] ?? _video[i];
          }
        });
      });
    }
  }

  /// 1.9.9 DS1: chạm một video trong danh sách phát (album) → phát nó, các video phía sau vào hàng chờ theo đúng thứ tự.
  void _phatTu(int i) {
    HopDen.thaoTac('Phát danh sách ${widget.d.ten} từ video ${i + 1}/${_video.length}');
    phatDanhSachYt(context, _video, i, goc: widget.goc, dich: widget.dich);
    _noiTrangSau(widget.d.url, _tiep, [..._video]);
  }

  void _phatTatCa({bool tron = false}) {
    if (_video.isEmpty) return;
    HopDen.thaoTac('${tron ? 'Trộn bài' : 'Phát tất cả'} danh sách ${widget.d.ten} (${_video.length} video)');
    final ds = [..._video];
    if (tron) ds.shuffle(); // KN9
    phatDanhSachYt(context, ds, 0, goc: widget.goc, dich: widget.dich);
    _noiTrangSau(widget.d.url, _tiep, ds, tron: tron);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    return Theme(
      data: chuDeToi(),
      child: Scaffold(
        appBar: AppBar(backgroundColor: MauYt.nen, title: Text(d.ten, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500))),
        body: ListenableBuilder(
          listenable: PhienPhat.ban,
          builder: (context, _) => NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.metrics.pixels > n.metrics.maxScrollExtent - 700) _tai(tiep: true);
              return false;
            },
            child: ListView(key: const Key('dsPhatKenh'), padding: EdgeInsets.only(bottom: _dayDuoi(context)), children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: ClipRRect(borderRadius: BorderRadius.circular(14), child: AspectRatio(aspectRatio: 16 / 9, child: AnhMang(d.anh, nen: MauYt.o))),
              ),
              Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 2), child: Text(d.ten, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: MauYt.chu))),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text([d.kenh, if (d.so > 0) '${d.so} ${Chu.video}'].where((s) => s.isNotEmpty).join(' · '), style: const TextStyle(fontSize: 13, color: MauYt.chuPhu)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('phatTatCa'),
                      onPressed: _video.isEmpty ? null : _phatTatCa,
                      icon: const Icon(Icons.play_arrow),
                      label: const Text(Chu.phatTatCa),
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), backgroundColor: MauYt.chu, foregroundColor: MauYt.nen),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('tronBai'),
                      onPressed: _video.length < 2 ? null : () => _phatTatCa(tron: true),
                      icon: const Icon(Icons.shuffle),
                      label: const Text(Chu.tronBai),
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), foregroundColor: MauYt.chu, side: const BorderSide(color: MauYt.vach)),
                    ),
                  ),
                ]),
              ),
              for (final (i, v) in _video.indexed) DongVideo(v: v, onTap: () => _phatTu(i)),
              if (_loi)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(children: [
                    const Text(Chu.khongTai, textAlign: TextAlign.center, style: TextStyle(color: MauYt.chuPhu)),
                    const SizedBox(height: 8),
                    OutlinedButton(onPressed: _tai, child: const Text(Chu.thuLai)),
                  ]),
                ),
              if (_dangTai) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(strokeWidth: 2.5))),
            ]),
          ),
        ),
      ),
    );
  }
}


// ---------------- KN8 tìm trong kênh ----------------
class TimTrongKenh extends StatefulWidget {
  final KenhYt kenh;
  final String goc, dich;
  const TimTrongKenh({super.key, required this.kenh, required this.goc, required this.dich});
  /// Video thuộc kênh: so đường dẫn kênh, không có thì so tên kênh.
  static bool cuaKenh(VideoYt v, KenhYt k) {
    String gon(String u) => u.replaceAll(RegExp(r'^https?://(www\.|m\.)?youtube\.com'), '').replaceAll(RegExp(r'/$'), '');
    if (v.kenhUrl.isNotEmpty && k.url.isNotEmpty) return gon(v.kenhUrl) == gon(k.url);
    return v.kenh.trim().toLowerCase() == k.ten.trim().toLowerCase();
  }

  @override
  State<TimTrongKenh> createState() => _TimTrongKenhState();
}

class _TimTrongKenhState extends State<TimTrongKenh> {
  final _o = TextEditingController();
  List<VideoYt> _kq = [];
  bool _dang = false, _da = false;
  String _loi = ''; // 1.9.9 L2B-11: lỗi mạng ≠ không có kết quả

  Future<void> _tim() async {
    final q = _o.text.trim();
    if (q.isEmpty) return;
    HopDen.thaoTac('Tìm trong kênh: "$q"');
    setState(() => _dang = true);
    final r = await NguonYt.timLoc('$q ${widget.kenh.ten}', LocTimK(loai: 1));
    if (!mounted) return;
    final ds = r.ds.where((v) => TimTrongKenh.cuaKenh(v, widget.kenh)).toList();
    HopDen.ghi('YT', 'Tìm trong kênh: ${r.ds.length} kết quả, ${ds.length} của kênh${r.loi.isEmpty ? '' : ' · lỗi ${r.loi}'}');
    setState(() {
      _dang = false;
      _da = true;
      _kq = ds;
      _loi = r.loi;
    });
  }

  @override
  void dispose() {
    _o.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Theme(
        data: chuDeToi(),
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: MauYt.nen,
            titleSpacing: 0,
            title: TextField(
              key: const Key('oTimKenh'),
              controller: _o,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _tim(),
              style: const TextStyle(color: MauYt.chu),
              decoration: InputDecoration(border: InputBorder.none, hintText: '${Chu.timTrongKenh}: ${widget.kenh.ten}', hintStyle: const TextStyle(color: MauYt.chuPhu)),
            ),
            actions: [IconButton(key: const Key('nutTimKenh'), icon: const Icon(Icons.search), onPressed: _tim)],
          ),
          body: _dang
              ? const Center(child: CircularProgressIndicator(strokeWidth: 2.5))
              : (_da && _kq.isEmpty && _loi.isNotEmpty)
                  ? Center(
                      key: const Key('kenhTimLoi'),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Text(Chu.kTaiLoi, style: TextStyle(color: MauYt.chuPhu)),
                        TextButton(key: const Key('kenhTimThuLai'), onPressed: _tim, child: const Text(Chu.thuLai)),
                      ]))
                  : (_da && _kq.isEmpty)
                  ? const Center(key: Key('kenhKhongKq'), child: Text(Chu.khongCoKq, style: TextStyle(color: MauYt.chuPhu)))
                  : ListView.builder(
                      key: const Key('dsTimKenh'),
                      padding: EdgeInsets.only(bottom: _dayDuoi(context)),
                      itemCount: _kq.length,
                      itemBuilder: (_, i) {
                        final v = _kq[i];
                        return DongVideo(v: v, meta: [luotXem(v.xem), v.luc].where((s) => s.isNotEmpty).join(' · '), onTap: () => moVideoYt(context, v, goc: widget.goc, dich: widget.dich));
                      },
                    ),
        ),
      );
}
