// 1.6.12: kênh theo dõi — dải ảnh kênh trên Đề xuất + thẻ Kênh để quản lý.
//  KT1 dải ảnh: kênh có video mới lên đầu (chấm xanh), còn lại theo thứ tự theo dõi; tối đa 10 kênh + "Tất cả"
//  KT2 thẻ Kênh: lọc theo tên (không phân biệt hoa thường, bỏ dấu), sắp xếp 3 kiểu, số "mới"
//  KT3 bỏ theo dõi → thanh "Đã bỏ theo dõi" + Hoàn tác, kênh về đúng chỗ cũ
//  KT4 chưa theo dõi kênh nào / lọc không khớp → dòng chữ báo, không để trống
import 'package:flutter/material.dart';
import 'chu.dart';
import 'hop_den.dart';
import 'man_hinh_youtube.dart' show MauYt;
import 'menu_video.dart' show AnhKenh;
import 'youtube.dart';

/// 0 = mới theo dõi, 1 = tên A–Z, 2 = có video mới.
enum SapKenh { moiTheoDoi, az, coMoi }

const _dau = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
const _khong = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';

/// Chữ thường, bỏ dấu tiếng Việt để lọc ("dien" khớp "Điện").
String boDau(String s) {
  final t = s.toLowerCase();
  final b = StringBuffer();
  for (final c in t.split('')) {
    final i = _dau.indexOf(c);
    b.write(i < 0 ? c : _khong[i]);
  }
  return b.toString();
}

/// KT2: lọc + sắp xếp. [ds] theo thứ tự theo dõi (mới nhất đầu). Không sửa [ds].
List<KenhYt> locSapKenh(List<KenhYt> ds, String loc, SapKenh sap, Map<String, int> moi) {
  final q = boDau(loc.trim());
  final thuTu = {for (var i = 0; i < ds.length; i++) ds[i].url: i};
  final ra = ds.where((k) => q.isEmpty || boDau(k.ten).contains(q)).toList();
  switch (sap) {
    case SapKenh.moiTheoDoi:
      break;
    case SapKenh.az:
      ra.sort((a, b) => boDau(a.ten).compareTo(boDau(b.ten)));
    case SapKenh.coMoi:
      ra.sort((a, b) {
        final d = (moi[b.url] ?? 0).compareTo(moi[a.url] ?? 0);
        return d != 0 ? d : thuTu[a.url]!.compareTo(thuTu[b.url]!);
      });
  }
  return ra;
}

/// KT1: thứ tự kênh trên dải ảnh.
List<KenhYt> kenhChoDai(List<KenhYt> ds, Map<String, int> moi, {int toiDa = 10}) =>
    locSapKenh(ds, '', SapKenh.coMoi, {for (final e in moi.entries) e.key: e.value > 0 ? 1 : 0}).take(toiDa).toList();

/// Dải ảnh kênh chạy ngang trên đầu thẻ Đề xuất.
class DaiKenh extends StatelessWidget {
  final List<KenhYt> kenh;
  final Map<String, int> moi;
  final void Function(KenhYt) onMo;
  final VoidCallback onTatCa;
  /// 1.9.4 (mẫu C): đang tìm → dải kênh thành bộ lọc. null = bình thường; rỗng = mọi kênh.
  final Set<String>? chon;
  final void Function(KenhYt)? onChon;
  final VoidCallback? onBoChon;
  const DaiKenh({super.key, required this.kenh, required this.moi, required this.onMo, required this.onTatCa, this.chon, this.onChon, this.onBoChon});

  static const _vienChon = Color(0xFFB48CFF);
  Widget _vong(Widget anh, bool on) => AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: on ? _vienChon : Colors.transparent, width: 3)),
        child: anh,
      );

  Widget _o({required Key key, required Widget anh, required String ten, required VoidCallback bam, bool cham = false, bool dam = false}) => InkWell(
        key: key,
        borderRadius: BorderRadius.circular(12),
        onTap: bam,
        child: SizedBox(
          width: 68,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              Stack(clipBehavior: Clip.none, children: [
                anh,
                if (cham)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      width: 13,
                      height: 13,
                      decoration: BoxDecoration(color: MauYt.nhan, shape: BoxShape.circle, border: Border.all(color: MauYt.nen, width: 2)),
                    ),
                  ),
              ]),
              const SizedBox(height: 6),
              Text(ten, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: dam ? MauYt.chu : MauYt.chuPhu, fontWeight: dam ? FontWeight.w700 : FontWeight.w400)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final ds = kenhChoDai(kenh, moi);
    return Container(
      key: const Key('daiKenh'),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: MauYt.vach))),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (chon != null) // 1.9.4: ô "Tất cả" đứng đầu, sáng khi chưa chọn kênh nào
            _o(
              key: const Key('locKenh_tatCa'),
              anh: _vong(Container(width: 50, height: 50, decoration: const BoxDecoration(color: MauYt.o, shape: BoxShape.circle), child: const Icon(Icons.apps_rounded, color: MauYt.chu)), chon!.isEmpty),
              ten: Chu.tatCa,
              dam: chon!.isEmpty,
              bam: () => onBoChon?.call(),
            ),
          for (final k in ds)
            if (chon != null)
              _o(
                key: Key('locKenh_${k.url}'),
                anh: _vong(AnhKenh(anh: k.anh, ten: k.ten, co: 50), chon!.contains(k.url)),
                ten: k.ten,
                dam: chon!.contains(k.url),
                bam: () => onChon?.call(k),
              )
            else
              _o(
                key: Key('daiKenh_${k.url}'),
                anh: AnhKenh(anh: k.anh, ten: k.ten, co: 54),
                ten: k.ten,
                cham: (moi[k.url] ?? 0) > 0,
                bam: () => onMo(k),
              ),
          if (chon == null)
            _o(
              key: const Key('daiKenh_tatCa'),
              anh: Container(
                width: 54,
                height: 54,
                decoration: const BoxDecoration(color: MauYt.o, shape: BoxShape.circle),
                child: const Icon(Icons.chevron_right, color: MauYt.chu),
              ),
              ten: Chu.tatCa,
              bam: onTatCa,
            ),
        ]),
      ),
    );
  }
}

/// Thẻ Kênh: danh sách đầy đủ để quản lý. Nằm trong ListView của màn YouTube.
class TheKenh extends StatefulWidget {
  final List<KenhYt> kenh;
  final Map<String, int> moi;
  final void Function(KenhYt) onMo;
  final VoidCallback daDoi; // sau khi bỏ theo dõi / hoàn tác → màn cha nạp lại
  const TheKenh({super.key, required this.kenh, required this.moi, required this.onMo, required this.daDoi});

  @override
  State<TheKenh> createState() => _TheKenhState();
}

class _TheKenhState extends State<TheKenh> {
  String _loc = '';
  SapKenh _sap = SapKenh.moiTheoDoi;
  final _o = TextEditingController();

  @override
  void dispose() {
    _o.dispose();
    super.dispose();
  }

  static const _tenSap = {SapKenh.moiTheoDoi: Chu.sapMoiTheoDoi, SapKenh.az: Chu.sapAz, SapKenh.coMoi: Chu.sapCoMoi};

  Future<void> _bo(KenhYt k) async {
    final viTri = widget.kenh.indexWhere((x) => x.url == k.url);
    await KhoRieng.theoDoi(k, false);
    widget.daDoi();
    if (!mounted) return;
    final m = ScaffoldMessenger.maybeOf(context);
    m?.hideCurrentSnackBar();
    m?.showSnackBar(SnackBar(
      key: const Key('snackBoTheoDoi'),
      content: Text('${Chu.daBoTheoDoi} ${k.ten}', maxLines: 2, overflow: TextOverflow.ellipsis),
      duration: const Duration(seconds: 6),
      action: SnackBarAction(
        label: Chu.hoanTac,
        onPressed: () async {
          HopDen.thaoTac('Hoàn tác bỏ theo dõi ${k.ten}');
          await KhoRieng.theoDoi(k, true, viTri: viTri < 0 ? 0 : viTri);
          widget.daDoi();
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.kenh.isEmpty) {
      return const Padding(
        key: Key('kenhTrong'),
        padding: EdgeInsets.all(32),
        child: Text(Chu.chuaTheoDoiKenh, textAlign: TextAlign.center, style: TextStyle(color: MauYt.chuPhu, height: 1.5)),
      );
    }
    final ds = locSapKenh(widget.kenh, _loc, _sap, widget.moi);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
        child: Row(children: [
          Expanded(child: Text('${widget.kenh.length} ${Chu.kenhDon}', key: const Key('soKenh'), style: const TextStyle(fontSize: 13, color: MauYt.chuPhu))),
          TextButton(
            key: const Key('sapKenh'),
            onPressed: () {
              setState(() => _sap = SapKenh.values[(_sap.index + 1) % SapKenh.values.length]);
              HopDen.thaoTac('Sắp xếp kênh: ${_tenSap[_sap]}');
            },
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(_tenSap[_sap]!, style: const TextStyle(fontSize: 13, color: MauYt.chu)),
              const Icon(Icons.arrow_drop_down, color: MauYt.chu),
            ]),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
        child: TextField(
          key: const Key('locKenh'),
          controller: _o,
          onChanged: (t) => setState(() => _loc = t),
          style: const TextStyle(fontSize: 14, color: MauYt.chu),
          decoration: InputDecoration(
            isDense: true,
            hintText: Chu.locKenh,
            hintStyle: const TextStyle(color: MauYt.chuPhu),
            prefixIcon: const Icon(Icons.search, size: 20, color: MauYt.chuPhu),
            suffixIcon: _loc.isEmpty
                ? null
                : IconButton(
                    key: const Key('xoaLocKenh'),
                    icon: const Icon(Icons.close, size: 18, color: MauYt.chuPhu),
                    onPressed: () => setState(() {
                      _o.clear();
                      _loc = '';
                    }),
                  ),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF6E717B))), // viền ô nhập 3,8:1
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: MauYt.nhan)),
          ),
        ),
      ),
      if (ds.isEmpty)
        Padding(
          key: const Key('kenhKhongKhop'),
          padding: const EdgeInsets.all(28),
          child: Text('${Chu.khongKhopKenh} “$_loc”.', textAlign: TextAlign.center, style: const TextStyle(color: MauYt.chuPhu)),
        ),
      for (final k in ds)
        InkWell(
          key: Key('kenh_${k.url}'),
          onTap: () => widget.onMo(k),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(children: [
              AnhKenh(anh: k.anh, ten: k.ten, co: 42),
              const SizedBox(width: 12),
              Expanded(child: Text(k.ten, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: MauYt.chu))),
              if ((widget.moi[k.url] ?? 0) > 0)
                Container(
                  key: Key('moi_${k.url}'),
                  margin: const EdgeInsets.only(left: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(color: MauYt.nhanNen, borderRadius: BorderRadius.circular(8)),
                  child: Text('${widget.moi[k.url]} ${Chu.moi}', style: const TextStyle(fontSize: 12, color: Colors.white)),
                ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                key: Key('boKenh_${k.url}'),
                style: FilledButton.styleFrom(backgroundColor: MauYt.o, foregroundColor: MauYt.chu, minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 14)),
                onPressed: () => _bo(k),
                child: const Text(Chu.dangTheoDoi, style: TextStyle(fontSize: 13)),
              ),
            ]),
          ),
        ),
    ]);
  }
}
