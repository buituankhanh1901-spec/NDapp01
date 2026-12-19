// 1.7.6 Ô TÀI KHOẢN ở đầu tab "Của tôi" (mẫu đã duyệt: claude.ai/artifact/TuHURaeSgjUhQjQz1NK9DQ)
//  - Chưa đăng nhập: ảnh trống + "Chưa đăng nhập" + nút "Đăng nhập Google"
//  - Bấm nút: hộp nhắc "Nên dùng tài khoản Google phụ" (Huỷ / Tiếp tục) → trang đăng nhập của Google
//  - Đã đăng nhập: chữ cái đầu, tên, email, nút đăng xuất, công tắc "Khi bị chặn" | "Luôn dùng"
import 'package:flutter/material.dart';
import 'bao_nhe.dart';
import 'chu.dart';
import 'hop_den.dart';
import 'tai_khoan.dart';
import 'trang_k.dart' show MauK;

class TheTaiKhoan extends StatelessWidget {
  const TheTaiKhoan({super.key});

  static const _mauAnh = Color(0xFF3B5BA9);

  Future<void> _bamDangNhap(BuildContext context) async {
    HopDen.thaoTac('Bấm Đăng nhập Google');
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              key: const Key('hopTkPhu'),
              backgroundColor: MauK.the,
              icon: Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(color: MauK.camNen, shape: BoxShape.circle),
                child: const Icon(Icons.warning_amber_rounded, color: MauK.cam, size: 26),
              ),
              title: const Text(Chu.tkNenDungPhu, textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: MauK.chu)),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text(Chu.huy, style: TextStyle(color: MauK.phu))),
                TextButton(key: const Key('nutTkTiepTuc'), onPressed: () => Navigator.pop(c, true), child: const Text(Chu.tiepTucDn)),
              ],
            ));
    if (ok != true) return;
    final kq = await TaiKhoan.ban.dangNhap();
    if (!context.mounted) return;
    if (kq == 'chan') {
      baoNhe(context, Chu.tkBiChan);
    } else if (kq == 'loi') {
      baoNhe(context, Chu.tkLoi);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: TaiKhoan.ban,
        builder: (context, _) {
          final tk = TaiKhoan.ban;
          return Container(
            key: const Key('theTaiKhoan'),
            margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: MauK.the, borderRadius: BorderRadius.circular(16)),
            child: tk.daDangNhap ? _daVao(context, tk) : _chuaVao(context),
          );
        },
      );

  Widget _chuaVao(BuildContext context) => Column(children: [
        const Row(children: [
          CircleAvatar(radius: 22, backgroundColor: MauK.the2, child: Icon(Icons.person_outline, color: MauK.phu)),
          SizedBox(width: 12),
          Expanded(child: Text(Chu.tkChuaVao, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
        ]),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 44,
          child: FilledButton.icon(
            key: const Key('nutDangNhapGoogle'),
            style: FilledButton.styleFrom(backgroundColor: MauK.chu, foregroundColor: MauK.nen, shape: const StadiumBorder()),
            onPressed: () => _bamDangNhap(context),
            icon: const _ChuG(),
            label: const Text(Chu.tkDangNhap, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          ),
        ),
      ]);

  Widget _daVao(BuildContext context, TaiKhoan tk) => Column(children: [
        Row(children: [
          CircleAvatar(radius: 22, backgroundColor: _mauAnh, child: Text(tk.chuDau, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700))),
          const SizedBox(width: 12),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tk.ten.isEmpty ? Chu.tkMacDinh : tk.ten, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            if (tk.email.isNotEmpty) Text(tk.email, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: MauK.phu)),
          ])),
          IconButton(key: const Key('nutDangXuat'), tooltip: Chu.tkDangXuat, color: MauK.phu, icon: const Icon(Icons.logout), onPressed: () async {
            if (await hoiChac(context, Chu.hoiDangXuat, nut: Chu.tkDangXuat)) await tk.dangXuat(); // 1.9.9 L2B-23
          }),
        ]),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: MauK.nen, borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            _nutCheDo(tk, CheDoTk.khiBiChan, Icons.shield_outlined, Chu.tkKhiBiChan, 'cheDoKhiBiChan'),
            _nutCheDo(tk, CheDoTk.luonDung, Icons.bolt_outlined, Chu.tkLuonDung, 'cheDoLuonDung'),
          ]),
        ),
      ]);

  Widget _nutCheDo(TaiKhoan tk, CheDoTk c, IconData ic, String chu, String khoa) {
    final on = tk.cheDo == c;
    return Expanded(
      child: Material(
        color: on ? MauK.the2 : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: Key(khoa),
          borderRadius: BorderRadius.circular(10),
          onTap: () => tk.doiCheDo(c),
          child: SizedBox(
            height: 40,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(ic, size: 18, color: on ? MauK.chu : MauK.phu),
              const SizedBox(width: 6),
              Text(chu, style: TextStyle(fontSize: 14, color: on ? MauK.chu : MauK.phu, fontWeight: on ? FontWeight.w600 : FontWeight.w400)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Chữ G bốn màu của nút đăng nhập Google (vẽ tay, không cần ảnh).
class _ChuG extends StatelessWidget {
  const _ChuG();
  @override
  Widget build(BuildContext context) => const SizedBox(width: 20, height: 20, child: CustomPaint(painter: _VeG()));
}

class _VeG extends CustomPainter {
  const _VeG();
  @override
  void paint(Canvas c, Size s) {
    final r = Rect.fromLTWH(s.width * .1, s.height * .1, s.width * .8, s.height * .8);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * .18;
    const pi = 3.14159265;
    void cung(double tu, double quet, Color m) => c.drawArc(r, tu, quet, false, p..color = m);
    cung(-pi * .25, -pi * .5, const Color(0xFFEA4335)); // đỏ trên
    cung(-pi * .75, -pi * .5, const Color(0xFFFBBC05)); // vàng trái
    cung(pi * .75, -pi * .5, const Color(0xFF34A853)); // xanh lá dưới
    cung(pi * .25, -pi * .25, const Color(0xFF4285F4)); // xanh dương phải
    c.drawLine(Offset(s.width * .5, s.height * .5), Offset(s.width * .9, s.height * .5), p..color = const Color(0xFF4285F4));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
