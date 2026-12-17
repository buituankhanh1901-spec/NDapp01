// BẢN 1.9.4 TRÊN MÀN PHÁT — mẫu đã duyệt: https://claude.ai/artifact/3PG8gok49GZDxYXZEW2E3p (Phát tiếp B)
// Bài kiểm tra: test/dot3_test.dart.
//
// LỖI DỰ KIẾN:
//  K1 hết video → khung video tối đi, ảnh video tiếp theo ở giữa, vòng xanh đếm 5 giây quanh nút phát
//  K2 bấm vòng → phát ngay; bấm Huỷ → màn kết thúc biến mất, không tự phát
//  K3 khung thấp (màn dọc máy nhỏ) → bỏ tên video, chỉ còn ảnh + Huỷ, không tràn
//  K4 đang phát lên TV → không vẽ (TV tự lo)
part of 'man_hinh_phat.dart';

extension _Dot3 on _ManHinhPhatState {
  Widget _lopTiepTheo() {
    final v = _pp.sapTiep;
    if (v == null || _tvDang) return const SizedBox.shrink(); // K4
    return Positioned.fill(
      key: const Key('manKetThuc'),
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.72),
        child: LayoutBuilder(builder: (_, c) {
          final thap = c.maxHeight < 190; // K3
          final rong = (c.maxWidth * 0.46).clamp(120.0, 260.0);
          return TweenAnimationBuilder<double>(
            key: ValueKey('vao_${v.id}'),
            tween: Tween(begin: 0.85, end: 1),
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutBack,
            builder: (_, s, con) => Transform.scale(scale: s, child: con),
            child: Center(
              child: SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(
                    width: rong,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Stack(fit: StackFit.expand, children: [
                          AnhMang(v.anhNho, nen: MauK.the2),
                          const ColoredBox(color: Color(0x55000000)),
                          Center(child: _vongDemTiep(v)),
                        ]),
                      ),
                    ),
                  ),
                  if (!thap) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: (c.maxWidth - 48).clamp(120.0, 320.0),
                      child: Text(v.ten, key: const Key('tenTiepTheo'), maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600, height: 1.3)),
                    ),
                  ],
                  SizedBox(height: thap ? 4 : 8),
                  OutlinedButton(
                    key: const Key('huyTiepTheo'),
                    onPressed: _pp.huyPhatTiep,
                    style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Color(0xFF8A8A90)),
                        minimumSize: const Size(88, 40),
                        visualDensity: VisualDensity.compact,
                        shape: const StadiumBorder()),
                    child: const Text(Chu.huy),
                  ),
                ]),
              ),
            ),
          );
        }),
      ),
    );
  }

  /// Vòng xanh đầy dần trong 5 giây; bấm = phát ngay (K1, K2).
  Widget _vongDemTiep(VideoYt v) => Semantics(
        button: true,
        label: Chu.phatNgay,
        child: InkResponse(
          key: const Key('phatTiepNgay'),
          onTap: _pp.phatTiepNgay,
          radius: 30,
          child: SizedBox(
            width: 54,
            height: 54,
            child: Stack(alignment: Alignment.center, children: [
              const DecoratedBox(decoration: BoxDecoration(color: Color(0x99000000), shape: BoxShape.circle), child: SizedBox.expand()),
              TweenAnimationBuilder<double>(
                key: ValueKey('dem_${v.id}'),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: PhienPhat.msDemTiep),
                builder: (_, p, __) => SizedBox(width: 54, height: 54, child: CircularProgressIndicator(value: p, strokeWidth: 4, color: MauK.tienDo, backgroundColor: const Color(0x33FFFFFF))),
              ),
              const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 30),
            ]),
          ),
        ),
      );
}

// ---------- 1.9.4 Trạng thái dịch, mẫu B: vạch cam "đã dịch tới đâu" chạy trước vạch xanh đang xem ----------
//  D1 chưa có bản dịch → chỉ còn nền thanh như cũ
//  D2 đã dịch liền mạch từ câu đang xem tới câu k → cam phủ tới hết câu k
//  D3 dịch xong cả bài → cam phủ hết thanh
extension _Dot3Dich on _ManHinhPhatState {
  Widget _nenThanhDich(int tong, double cao) {
    final toi = tong <= 0 ? 0 : msDichToi(_ds, _viCua, _ms);
    return Positioned.fill(
      child: IgnorePointer(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7), // trùng chỗ thanh của Slider (bán kính nút kéo 7)
          child: LayoutBuilder(builder: (_, c) {
            final w = c.maxWidth;
            final dx = toi <= 0 ? 0.0 : (toi / tong).clamp(0.0, 1.0) * w;
            return Stack(alignment: Alignment.centerLeft, children: [
              Container(height: cao, decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(cao))),
              if (dx > 0)
                AnimatedContainer(
                  key: const Key('vachDaDich'),
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeOut,
                  width: dx,
                  height: cao,
                  decoration: BoxDecoration(color: MauK.cam.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(cao)),
                ),
            ]);
          }),
        ),
      ),
    );
  }
}

/// Mốc (ms) bản dịch đã có liền mạch tính từ câu đang xem (D1–D3). 0 = chưa có gì.
int msDichToi(List<Cau> ds, String Function(int) vi, int ms) {
  if (ds.isEmpty) return 0;
  var i = ds.indexWhere((c) => c.kt > ms);
  if (i < 0) i = ds.length - 1;
  if (vi(i).isEmpty) return 0;
  var j = i;
  while (j + 1 < ds.length && vi(j + 1).isNotEmpty) {
    j++;
  }
  return ds[j].kt;
}
