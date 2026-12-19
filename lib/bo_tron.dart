// BỘ CHỈNH ÂM THANH: 2 cột – tiếng gốc (video) và giọng dịch. Mỗi cột có vạch đo mức âm thật + thanh kéo âm lượng.
import 'dart:async';
import 'package:flutter/material.dart';
import 'cau_hinh.dart';
import 'chu.dart';
import 'dong_co.dart';
import 'hop_den.dart';

class BoTron extends StatefulWidget {
  final bool dangChay;
  const BoTron({super.key, required this.dangChay});
  @override
  State<BoTron> createState() => _BoTronState();
}

class _BoTronState extends State<BoTron> {
  Timer? _hen;
  double _goc = 0, _doc = 0, _mucGoc = 0, _mucDoc = 0;
  bool _keoGoc = false, _keoDoc = false; // đang kéo thì không ghi đè bằng số đọc từ máy
  double? _truocTatGoc, _truocTatDoc;

  @override
  void initState() {
    super.initState();
    _hen = Timer.periodic(const Duration(milliseconds: KichThuoc.nhipTronMs), (_) => _doc1());
  }

  @override
  void dispose() {
    _hen?.cancel();
    super.dispose();
  }

  Future<void> _doc1() async {
    if (!widget.dangChay || !mounted) return;
    final t = await DongCo.layTron();
    if (t == null || !mounted) return;
    setState(() {
      if (!_keoGoc) _goc = t.goc;
      if (!_keoDoc) _doc = t.doc;
      _mucGoc = t.mucGoc > _mucGoc ? t.mucGoc : _mucGoc * 0.8 + t.mucGoc * 0.2; // lên nhanh, xuống chậm
      _mucDoc = t.mucDoc > _mucDoc ? t.mucDoc : _mucDoc * 0.8 + t.mucDoc * 0.2;
    });
  }

  void _dat({double? goc, double? doc}) => DongCo.datTron(goc: goc, doc: doc);

  Widget _cot({
    required String ten,
    required IconData icon,
    required double giaTri,
    required double muc,
    required bool laGoc,
  }) {
    final bat = widget.dangChay;
    final mauMuc = muc > 0.9 ? Mau.loi : (muc > 0.7 ? Mau.dich : Mau.ok);
    return Expanded(
      child: Column(children: [
        Text(ten, style: Theme.of(context).textTheme.labelLarge, textAlign: TextAlign.center),
        Text(bat ? '${(giaTri * 100).round()}%' : '–', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        SizedBox(
          height: KichThuoc.caoCotTron,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            // vạch đo mức âm đang phát
            Container(
              key: Key(laGoc ? 'vachGoc' : 'vachDoc'),
              width: 12,
              decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(6)),
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                heightFactor: bat ? muc.clamp(0.0, 1.0) : 0,
                child: Container(decoration: BoxDecoration(color: mauMuc, borderRadius: BorderRadius.circular(6))),
              ),
            ),
            // thanh kéo âm lượng (dọc)
            RotatedBox(
              quarterTurns: 3,
              child: SizedBox(
                width: KichThuoc.caoCotTron,
                child: Slider(
                  key: Key(laGoc ? 'keoGoc' : 'keoDoc'),
                  value: giaTri.clamp(0.0, 1.0),
                  onChanged: !bat
                      ? null
                      : (v) {
                          setState(() {
                            if (laGoc) {
                              _goc = v;
                              _keoGoc = true;
                            } else {
                              _doc = v;
                              _keoDoc = true;
                            }
                          });
                          laGoc ? _dat(goc: v) : _dat(doc: v);
                        },
                  onChangeEnd: (v) {
                    HopDen.thaoTac('Bộ chỉnh: ${laGoc ? 'tiếng gốc' : 'giọng dịch'} = ${(v * 100).round()}%');
                    setState(() {
                      if (laGoc) {
                        _keoGoc = false;
                      } else {
                        _keoDoc = false;
                      }
                    });
                  },
                ),
              ),
            ),
          ]),
        ),
        IconButton(
          key: Key(laGoc ? 'tatGoc' : 'tatDoc'),
          tooltip: giaTri == 0 ? 'Bật lại' : 'Tắt tiếng',
          icon: Icon(giaTri == 0 ? Icons.volume_off : icon),
          onPressed: !bat
              ? null
              : () {
                  final moi = giaTri == 0 ? ((laGoc ? _truocTatGoc : _truocTatDoc) ?? 0.5) : 0.0;
                  if (giaTri > 0 && laGoc) _truocTatGoc = giaTri;
                  if (giaTri > 0 && !laGoc) _truocTatDoc = giaTri;
                  HopDen.thaoTac('Bộ chỉnh: ${laGoc ? 'tiếng gốc' : 'giọng dịch'} ${moi == 0 ? 'tắt' : 'bật'}');
                  setState(() {
                    if (laGoc) {
                      _goc = moi;
                    } else {
                      _doc = moi;
                    }
                  });
                  laGoc ? _dat(goc: moi) : _dat(doc: moi);
                },
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const Key('boTron'),
      child: Padding(
        padding: const EdgeInsets.all(KichThuoc.le),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.tune),
            const SizedBox(width: 8),
            Expanded(child: Text(Chu.boTron, style: Theme.of(context).textTheme.titleMedium)),
          ]),
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _cot(ten: Chu.tiengGocCot, icon: Icons.movie_outlined, giaTri: _goc, muc: _mucGoc, laGoc: true),
            _cot(ten: Chu.giongDichCot, icon: Icons.record_voice_over_outlined, giaTri: _doc, muc: _mucDoc, laGoc: false),
          ]),
          if (!widget.dangChay) Text(Chu.boTronChuaChay, style: Theme.of(context).textTheme.bodySmall), // 1.9.11: bỏ chữ nhỏ giải thích (nút, thanh kéo, biểu tượng đã đủ hiểu)
        ]),
      ),
    );
  }
}
