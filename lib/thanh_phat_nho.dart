// THANH PHÁT NHỎ TRONG APP (1.6.6, mẫu đã duyệt): rời màn phát video vẫn chạy, lướt / tìm video khác bình thường.
// Chạm thanh → mở lại màn phát đúng chỗ; ✕ hoặc vuốt ngang → tắt video.
//
// LỖI DỰ KIẾN (bài kiểm tra: test/phien_phat_test.dart, mã T…):
//  T1 chỉ hiện khi có video và không có màn phát nào đang mở
//  T2 nằm trên thanh điều hướng của điện thoại, không bị che, không che nút cuối danh sách (các màn chừa 84px)
//  T3 tắt phụ đề → dòng dưới tên là tên kênh thay cho câu phụ đề
// 1.7.3 (mẫu K): thanh liền mép, nằm ngay trên thanh 4 thẻ của trang YouTube (chanDuoi = chiều cao thanh thẻ),
//  vạch tiến độ đỏ trên đầu, ảnh vuông góc bên trái.
//  T4 có thanh thẻ → thanh nhỏ nằm trên nó, không che; rời trang YouTube → chanDuoi về 0
// 1.7.3.8 (mục 11): như YouTube — đổi thanh thành KHUNG NỔI, kéo đi đâu cũng được, kéo góc để đổi cỡ.
//  T5 khung nổi luôn nằm trong màn (không lọt dưới thanh trạng thái / điều hướng)
//  T6 cỡ 140–340 rộng, giữ tỉ lệ 16:9   T7 nút "thanh" đưa về dạng thanh như cũ
import 'package:flutter/material.dart';
import 'chu.dart';
import 'co_man.dart';
import 'dong_co.dart';
import 'hop_den.dart';
import 'man_hinh_phat.dart';
import 'man_hinh_youtube.dart' show MauYt;
import 'phien_phat.dart';

class ThanhPhatNho extends StatelessWidget {
  const ThanhPhatNho({super.key});
  /// T4: chiều cao thanh thẻ dưới của trang YouTube K (0 = không có).
  static final chanDuoi = ValueNotifier<double>(0);
  /// 1.9.8: phần mép dưới đang bị thanh thẻ + thanh phát nhỏ chiếm (để thông báo nhẹ nằm ngay trên, không bị che).
  static double get chiemDuoi {
    final p = PhienPhat.ban, cd = chanDuoi.value;
    final coMini = p.coMini && p.video != null && p.khung != null && !DongCo.dangThuNho.value && !noi.value;
    return coMini ? (cd > 0 ? cd + 62 : 78) : cd;
  }
  /// Mục 11: dạng khung nổi + vị trí (góc trên trái) + chiều rộng. null = chưa đặt (mặc định góc dưới phải).
  static final noi = ValueNotifier<bool>(false);
  static final viTri = ValueNotifier<Offset?>(null);
  static final rong = ValueNotifier<double>(200);
  static bool _doiCo = false;

  void _moLai() {
    final p = PhienPhat.ban;
    final v = p.video;
    final nav = khoaDieuHuong.currentState;
    if (v == null || nav == null) return;
    HopDen.thaoTac('Chạm thanh phát nhỏ → mở lại ${v.id}');
    nav.push(MaterialPageRoute(settings: const RouteSettings(name: 'phat'), builder: (_) => ManHinhPhat(pd: p.pd?.id == v.id ? p.pd! : PhuDeVideo(id: v.id, ten: v.ten), /* 1.9.9 HD1: phụ đề phải đúng video đang ở thanh nhỏ */ batDauMs: p.ms, goc: p.goc, dich: p.dich, video: v)));
  }

  void _tat() {
    HopDen.thaoTac('Tắt video ở thanh phát nhỏ');
    PhienPhat.ban.dong();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([PhienPhat.ban, DongCo.dangThuNho, chanDuoi, noi, viTri, rong]),
        builder: (context, _) {
          final p = PhienPhat.ban;
          final v = p.video;
          final kh = p.khung;
          if (!p.coMini || v == null || kh == null || DongCo.dangThuNho.value) return const SizedBox.shrink(); // T1
          final t = p.them;
          final dangChay = t?.dangChay ?? true;
          final tong = v.giay * 1000;
          final cau = p.cauTai(p.ms);
          final duoi = MediaQuery.paddingOf(context).bottom; // T2
          final cd = chanDuoi.value;
          // 1.9.9 L2B-25: màn ngang rộng → thẻ dưới chuyển thành thanh bên trái (rộng 84) → thanh phát nhỏ sát đáy, né thanh bên
          final ben = cd > 0 && CoMan.thanhBen(context);
          if (noi.value) return _khungNoi(context, p, kh, t, dangChay);
          return Positioned(
            left: ben ? 85 + MediaQuery.paddingOf(context).left : (cd > 0 ? 0 : 8),
            right: cd > 0 ? 0 : 8,
            bottom: ben ? duoi : (cd > 0 ? duoi + cd : duoi + 8),
            height: cd > 0 ? 62 : 70,
            child: Dismissible(
              key: ValueKey('mini_${v.id}'),
              onDismissed: (_) => _tat(),
              child: Material(
                key: const Key('thanhPhatNho'),
                color: MauYt.the,
                elevation: 8,
                borderRadius: BorderRadius.circular(cd > 0 ? 0 : 14),
                clipBehavior: Clip.antiAlias,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  LinearProgressIndicator(value: tong > 0 ? (p.ms / tong).clamp(0.0, 1.0) : 0, minHeight: 2, backgroundColor: MauYt.vach, color: const Color(0xFF65B53F)), // = MauK.tienDo (1.7.6)
                  InkWell(
                    onTap: _moLai,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(6, cd > 0 ? 3 : 6, 2, cd > 0 ? 3 : 6), // thanh liền mép cao 62 = 2 vạch + 54 ảnh + 6
                      child: Row(children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(width: 96, height: 54, child: ColoredBox(color: Colors.black, child: Center(child: kh.khung()))),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                            Text(v.ten.isEmpty ? Chu.manVideo : v.ten, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: MauYt.chu)),
                            const SizedBox(height: 3),
                            Text(cau.isNotEmpty ? cau : v.kenh, maxLines: 1, overflow: TextOverflow.ellipsis, // T3
                                style: TextStyle(fontSize: 12.5, color: cau.isNotEmpty ? const Color(0xFFFFD84D) : MauYt.chuPhu)),
                          ]),
                        ),
                        if (t != null)
                          SizedBox(width: 44, height: 44, child: IconButton(
                            key: const Key('miniChay'),
                            color: MauYt.chu,
                            // không dùng tooltip: thanh nằm ngoài Navigator nên không có Overlay
                            icon: Icon(dangChay ? Icons.pause_rounded : Icons.play_arrow_rounded, semanticLabel: dangChay ? Chu.tamDung : Chu.tiepTuc),
                            onPressed: () {
                              HopDen.thaoTac(dangChay ? 'Thanh nhỏ: tạm dừng' : 'Thanh nhỏ: phát tiếp');
                              t.chay(!dangChay);
                              p.baoDoi();
                            },
                          )),
                        SizedBox(width: 40, height: 44, child: IconButton(
                          key: const Key('miniNoi'),
                          color: MauYt.chu,
                          icon: const Icon(Icons.picture_in_picture_outlined, size: 20, semanticLabel: Chu.khungNoi),
                          onPressed: () {
                            HopDen.thaoTac('Thanh nhỏ → khung nổi');
                            noi.value = true;
                          },
                        )),
                        SizedBox(width: 44, height: 44, child: IconButton(key: const Key('miniTat'), color: MauYt.chu, icon: const Icon(Icons.close, semanticLabel: Chu.tatVideo), onPressed: _tat)),
                      ]),
                    ),
                  ),
                ]),
              ),
            ),
          );
        },
      );

  /// Mục 11: khung video nổi — kéo để di chuyển, kéo góc dưới phải để đổi cỡ.
  Widget _khungNoi(BuildContext context, PhienPhat p, dynamic kh, dynamic t, bool dangChay) {
    final mq = MediaQuery.of(context);
    final w = rong.value.clamp(140.0, 340.0);
    final h = w * 9 / 16;
    final tren = mq.padding.top + 8, duoi = mq.padding.bottom + chanDuoi.value + 8;
    Offset ghim(Offset o) => Offset(o.dx.clamp(8.0, mq.size.width - w - 8), o.dy.clamp(tren, mq.size.height - h - duoi)); // T5
    final vt = ghim(viTri.value ?? Offset(mq.size.width - w - 12, mq.size.height - h - duoi - 8));
    return Positioned(
      left: vt.dx,
      top: vt.dy,
      width: w,
      height: h,
      child: GestureDetector(
        key: const Key('khungNoi'),
        // một bộ bắt cử chỉ: bắt đầu kéo ở góc dưới phải (40px) = đổi cỡ, chỗ khác = di chuyển
        onPanStart: (d) => _doiCo = d.localPosition.dx > w - 40 && d.localPosition.dy > h - 40,
        onPanUpdate: (d) {
          if (_doiCo) {
            rong.value = (rong.value.clamp(140.0, 340.0) + d.delta.dx).clamp(140.0, 340.0);
          } else {
            viTri.value = ghim((viTri.value ?? vt) + d.delta);
          }
        },
        onPanEnd: (_) {
          if (_doiCo) HopDen.thaoTac('Khung nổi đổi cỡ: ${rong.value.round()}');
          _doiCo = false;
        },
        onTap: _moLai,
        child: Material(
          elevation: 10,
          color: Colors.black,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: Stack(fit: StackFit.expand, children: [
            Center(child: kh.khung() as Widget),
            // 1.9.11: nút lùi vào trong 6, cách nhau 6 — trước dính sát mép nên bị góc bo cắt mất một phần
            Positioned(
              top: 6,
              right: 6,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                _nutNho('noiVeThanh', Icons.view_agenda_outlined, Chu.veThanh, () {
                  HopDen.thaoTac('Khung nổi → thanh');
                  noi.value = false;
                }),
                const SizedBox(width: 6),
                _nutNho('noiTat', Icons.close, Chu.tatVideo, _tat),
              ]),
            ),
            if (t != null)
              Positioned(
                left: 6,
                bottom: 6,
                child: _nutNho('noiChay', dangChay ? Icons.pause_rounded : Icons.play_arrow_rounded, dangChay ? Chu.tamDung : Chu.tiepTuc, () {
                  t.chay(!dangChay);
                  p.baoDoi();
                }),
              ),
            // T6: kéo góc để đổi cỡ
            Positioned(
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                key: const Key('noiDoiCo'),
                child: const SizedBox(width: 36, height: 36, child: Align(alignment: Alignment.bottomRight, child: Padding(padding: EdgeInsets.all(4), child: Icon(Icons.open_in_full, size: 16, color: Colors.white70)))),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _nutNho(String khoa, IconData ic, String nhan, VoidCallback bam) => SizedBox(
        width: 32,
        height: 32,
        child: IconButton(
          key: Key(khoa),
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(backgroundColor: const Color(0x80000000)),
          icon: Icon(ic, size: 18, color: Colors.white, semanticLabel: nhan),
          onPressed: bam,
        ),
      );
}
