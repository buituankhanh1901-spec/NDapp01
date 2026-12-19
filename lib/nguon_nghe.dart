// 1.7.8 NGUỒN NGHE DỰ PHÒNG CHO LIVE
// Mẫu duyệt: cài đặt claude.ai/artifact/HKAykMPuvKncK5w95kZTEG · hiển thị A (nhãn góc dưới video) claude.ai/artifact/5wdk31oSQqbwf7eR3cns1v
//  - CauHinhNguon: thứ tự + bật/tắt + chuông của groq | gemini | may, "tự quay về nguồn số 1". Lưu máy (SharedPreferences).
//  - NhanNguon: nhãn có chữ + màu riêng từng nguồn (Groq xanh lá, Gemini tím, Trên máy cam).
//  - ToNguonNghe: tờ cài đặt — kéo tay nắm đổi thứ tự, chuông, công tắc, trạng thái từng nguồn.
//
// LỖI DỰ KIẾN:
//  NG1 chuỗi lưu bị hỏng → về mặc định groq → gemini → máy
//  NG2 tắt hết nguồn → vẫn cho lưu (live sẽ báo cần khoá), không chặn người dùng
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'bao_nhe.dart';
import 'chu.dart';
import 'trang_k.dart' show MauK;

class NguonMuc {
  final String id;
  bool bat, bao;
  NguonMuc(this.id, {this.bat = true, this.bao = true});
}

class CauHinhNguon {
  List<NguonMuc> ds;
  bool quayVe;
  CauHinhNguon(this.ds, {this.quayVe = true});

  static const _k = 'liveNguon', _kQv = 'liveQuayVe';
  static const macDinh = 'groq:1:0,gemini:1:1,may:1:1';

  /// NG1
  static List<NguonMuc> docChuoi(String? s) {
    final ra = <NguonMuc>[];
    for (final m in (s ?? '').split(',')) {
      final p = m.trim().split(':');
      if (p.length == 3 && const ['groq', 'gemini', 'may'].contains(p[0]) && ra.every((x) => x.id != p[0])) {
        ra.add(NguonMuc(p[0], bat: p[1] == '1', bao: p[2] == '1'));
      }
    }
    if (ra.isEmpty) return docChuoi(macDinh);
    for (final id in const ['groq', 'gemini', 'may']) {
      if (ra.every((x) => x.id != id)) ra.add(NguonMuc(id, bat: false));
    }
    return ra;
  }

  String get chuoi => ds.map((n) => '${n.id}:${n.bat ? 1 : 0}:${n.bao ? 1 : 0}').join(',');

  static Future<CauHinhNguon> doc() async {
    final p = await SharedPreferences.getInstance();
    return CauHinhNguon(docChuoi(p.getString(_k)), quayVe: p.getBool(_kQv) ?? true);
  }

  Future<void> luu() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_k, chuoi);
    await p.setBool(_kQv, quayVe);
  }
}

/// Tên, biểu tượng, màu chữ, màu nền của từng nguồn.
({String ten, IconData ic, Color chu, Color nen}) veNguon(String id) => switch (id) {
      'groq' => (ten: Chu.nguonGroq, ic: Icons.graphic_eq_rounded, chu: const Color(0xFF8FD16C), nen: const Color(0xFF1F3318)),
      'gemini' => (ten: Chu.nguonGemini, ic: Icons.auto_awesome_outlined, chu: MauK.tim, nen: MauK.timNen),
      _ => (ten: Chu.nguonMay, ic: Icons.smartphone_rounded, chu: MauK.cam, nen: MauK.camNen),
    };

/// Nhãn nguồn đang nghe (cách A: góc dưới video).
class NhanNguon extends StatelessWidget {
  final String id;
  const NhanNguon(this.id, {super.key});
  @override
  Widget build(BuildContext context) {
    final v = veNguon(id);
    return Container(
      key: Key('nhanNguon_$id'),
      padding: const EdgeInsets.fromLTRB(7, 3, 9, 3),
      decoration: BoxDecoration(color: v.nen, borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(v.ic, size: 14, color: v.chu),
        const SizedBox(width: 5),
        Text(v.ten, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: v.chu)),
      ]),
    );
  }
}

/// Tờ "Nguồn nghe". doi(cauHinh) gọi mỗi khi người dùng đổi gì đó.
class ToNguonNghe extends StatefulWidget {
  final CauHinhNguon cauHinh;
  final Map trangThai; // id → ok | het | thieu | tai
  final ValueChanged<CauHinhNguon> doi;
  const ToNguonNghe({super.key, required this.cauHinh, required this.trangThai, required this.doi});
  @override
  State<ToNguonNghe> createState() => _ToNguonNgheState();
}

class _ToNguonNgheState extends State<ToNguonNghe> {
  CauHinhNguon get _c => widget.cauHinh;

  void _bao() {
    setState(() {});
    widget.doi(_c);
  }

  static ({String chu, Color mau, Color nen}) _tt(String? t) => switch (t) {
        'het' => (chu: Chu.nguonHetLuot, mau: MauK.cam, nen: MauK.camNen),
        'thieu' => (chu: Chu.nguonThieuKhoa, mau: const Color(0xFFFF8A8E), nen: const Color(0xFF3A1E20)),
        'tai' => (chu: Chu.nguonChuaTai, mau: MauK.phu, nen: MauK.nen),
        _ => (chu: Chu.nguonSanSang, mau: const Color(0xFF8FD16C), nen: const Color(0xFF1F3318)),
      };

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 16, 6),
            child: Row(children: const [
              Expanded(child: Text(Chu.nguonNghe, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: MauK.chu))),
              Icon(Icons.notifications_none_rounded, size: 18, color: MauK.phu),
              SizedBox(width: 30),
              Icon(Icons.check_circle_outline_rounded, size: 18, color: MauK.phu),
              SizedBox(width: 14),
            ]),
          ),
          ReorderableListView(
            key: const Key('dsNguon'),
            shrinkWrap: true,
            buildDefaultDragHandles: false,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            proxyDecorator: (w, _, __) => Material(color: Colors.transparent, elevation: 8, borderRadius: BorderRadius.circular(14), child: w),
            onReorderItem: (cu, moi) {
              final n = _c.ds.removeAt(cu);
              _c.ds.insert(moi, n);
              _bao();
            },
            children: [
              for (var i = 0; i < _c.ds.length; i++) _dong(i, _c.ds[i]),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 12, 6),
            child: Row(children: [
              const Icon(Icons.graphic_eq_rounded, size: 20, color: Color(0xFF8FD16C)),
              const SizedBox(width: 10),
              const Expanded(child: Text(Chu.nguonQuayVe, style: TextStyle(fontSize: 14.5, color: MauK.chu))),
              Switch(
                key: const Key('nguonQuayVe'),
                value: _c.quayVe,
                activeThumbColor: MauK.tim,
                activeTrackColor: MauK.timNen,
                onChanged: (v) {
                  _c.quayVe = v;
                  _bao();
                },
              ),
            ]),
          ),
        ]),
      );

  Widget _dong(int i, NguonMuc n) {
    final v = veNguon(n.id);
    final t = _tt(widget.trangThai[n.id] as String?);
    return Padding(
      key: ValueKey(n.id),
      padding: const EdgeInsets.only(bottom: 8),
      child: Opacity(
        opacity: n.bat ? 1 : 0.55,
        child: Container(
          key: Key('nguon_${n.id}'),
          decoration: BoxDecoration(color: MauK.the2, borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.fromLTRB(0, 6, 4, 6),
          child: Row(children: [
            ReorderableDragStartListener(
              index: i,
              child: SizedBox(
                key: Key('keoNguon_${n.id}'),
                width: 40,
                height: 48,
                child: const Icon(Icons.drag_indicator_rounded, color: Color(0xFF9A9AA0)),
              ),
            ),
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: MauK.nen, shape: BoxShape.circle),
              child: Text('${i + 1}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: MauK.phu)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(v.ic, size: 16, color: v.chu),
                  const SizedBox(width: 6),
                  Flexible(child: Text(v.ten, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: MauK.chu))),
                ]),
                const SizedBox(height: 3),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: t.nen, borderRadius: BorderRadius.circular(10)),
                  child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(t.chu, maxLines: 1, style: TextStyle(fontSize: 12.5, color: t.mau))),
                ),
              ]),
            ),
            IconButton(
              key: Key('chuongNguon_${n.id}'),
              tooltip: Chu.nguonBaoKhiChuyen,
              color: n.bao ? MauK.tim : const Color(0xFF9A9AA0),
              icon: Icon(n.bao ? Icons.notifications_active_outlined : Icons.notifications_off_outlined),
              onPressed: () {
                n.bao = !n.bao;
                _bao();
              },
            ),
            Switch(
              key: Key('batNguon_${n.id}'),
              value: n.bat,
              activeThumbColor: MauK.tim,
              activeTrackColor: MauK.timNen,
              onChanged: (b) {
                // 1.9.9 L2B-24: không cho tắt nguồn cuối cùng (tắt hết thì live không có tiếng dịch mà không báo gì)
                if (!b && _c.ds.where((x) => x.bat).length <= 1) {
                  baoNhe(context, Chu.canMotNguon);
                  return;
                }
                n.bat = b;
                _bao();
              },
            ),
          ]),
        ),
      ),
    );
  }
}
