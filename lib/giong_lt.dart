import 'package:flutter/material.dart';
import 'cau_hinh.dart';
import 'chu.dart';
import 'hop_den.dart';
import 'phien_phat.dart';

/// 1.6.9 — KHO GIỌNG LỒNG TIẾNG + TỰ SẮP THỨ TỰ DỰ PHÒNG (mockup ThuTuDuPhong duyệt 29/11).
///  G1 kho = giọng máy (theo số giọng tiếng Việt trong máy) + 30 giọng Gemini; mỗi giọng có nguồn, giới tính, tính cách
///  G2 tìm không dấu theo tên + mô tả; lọc nhanh Tất cả / Đang dùng / Trong máy / Gemini / Nữ / Nam; chỉ hiện 40 giọng đầu
///  G3 chạm giọng → lên số 1 (giọng chính); thêm giọng → chèn trước giọng máy đầu tiên (để còn tới lượt)
///  G4 luôn giữ ≥1 giọng máy; giọng đứng sau giọng máy đầu tiên → "không tới lượt"
const kToiDaHien = 40;

class GiongLt {
  final String ma, ten, nguon, gt, tc;
  const GiongLt(this.ma, this.ten, this.nguon, this.gt, this.tc);
  bool get laMay => nguon == 'may';
  String get moTa => [
        gt == 'nu' ? Chu.ltNu : (gt == 'nam' ? Chu.ltNam : ''),
        tc,
        laMay ? Chu.ltTrongMay : Chu.ltGeminiNgan,
      ].where((x) => x.isNotEmpty).join(' · ');
}

/// G1
List<GiongLt> khoGiong(int soMay) => [
      for (var i = 0; i < (soMay < 1 ? 1 : soMay); i++) GiongLt('may:$i', tenGiongLt('may:$i'), 'may', '', ''),
      for (final g in kGiongGemini) GiongLt('gem:${g.ten}', g.ten, 'gem', g.gioiTinh, g.tinhCach),
    ];

String boDau(String s) {
  const co = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
  const khong = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
  final t = s.toLowerCase();
  final b = StringBuffer();
  for (final c in t.split('')) {
    final i = co.indexOf(c);
    b.write(i >= 0 ? khong[i] : c);
  }
  return b.toString();
}

/// G2
List<GiongLt> locGiong(List<GiongLt> ds, String q, String loc, List<String> vong) {
  final k = boDau(q.trim());
  return ds.where((g) {
    if (loc == 'may' && !g.laMay) return false;
    if (loc == 'gem' && g.nguon != 'gem') return false;
    if (loc == 'nu' && g.gt != 'nu') return false;
    if (loc == 'nam' && g.gt != 'nam') return false;
    if (loc == 'dung' && !vong.contains(g.ma)) return false;
    return k.isEmpty || boDau('${g.ten} ${g.moTa}').contains(k);
  }).toList();
}

/// G3
List<String> lenSo1(List<String> v, String ma) => [ma, ...v.where((x) => x != ma)];
List<String> themVaoVong(List<String> v, String ma) {
  if (v.contains(ma)) return v;
  final n = [...v];
  final d = n.indexWhere((x) => x.startsWith('may:'));
  n.insert(d < 0 ? n.length : d, ma);
  return n;
}

/// G4
bool boDuoc(List<String> v, String ma) => !(ma.startsWith('may:') && v.where((x) => x.startsWith('may:')).length <= 1);
List<String> boKhoiVong(List<String> v, String ma) => boDuoc(v, ma) ? v.where((x) => x != ma).toList() : v;
int dauMay(List<String> v) => v.indexWhere((x) => x.startsWith('may:'));
List<String> doiCho(List<String> v, int i, int j) {
  if (i < 0 || j < 0 || i >= v.length || j >= v.length) return v;
  final n = [...v];
  final t = n[i];
  n[i] = n[j];
  n[j] = t;
  return n;
}

String chuoiToiLuot(List<String> v) {
  final d = dauMay(v);
  final ds = d < 0 ? v : v.sublist(0, d + 1);
  return [for (var i = 0; i < ds.length; i++) '${i + 1}. ${tenGiongLt(ds[i])}'].join('   ›   ');
}

// ---------------- giao diện dùng chung ----------------
const kLoc = [('tat', Chu.ltLocTat), ('dung', Chu.ltLocDung), ('may', Chu.ltTrongMay), ('gem', Chu.ltGeminiNgan), ('nu', Chu.ltNu), ('nam', Chu.ltNam)];

class OTimGiong extends StatelessWidget {
  final String q, loc;
  final ValueChanged<String> doiQ, doiLoc;
  final String khoa;
  const OTimGiong({super.key, required this.q, required this.loc, required this.doiQ, required this.doiLoc, this.khoa = 'timGiong'});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 2),
          child: TextField(
            key: Key(khoa),
            onChanged: doiQ,
            style: const TextStyle(color: MauRap.chu, fontSize: 15),
            decoration: InputDecoration(
              isDense: true,
              hintText: Chu.ltTimGiong,
              hintStyle: const TextStyle(color: MauRap.chuPhu),
              prefixIcon: const Icon(Icons.search, color: MauRap.chuPhu),
              filled: true,
              fillColor: MauRap.the,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
            ),
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6), children: [
            for (final (k, t) in kLoc)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(key: Key('loc_$k'), label: Text(t), selected: loc == k, showCheckmark: false, onSelected: (_) => doiLoc(k)),
              ),
          ]),
        ),
      ]);
}

Widget nutNgheThu(BuildContext context, PhienPhat pp, String ma, void Function(String) bao) => IconButton(
      key: Key('nghe_$ma'),
      tooltip: Chu.ltNgheThu,
      icon: const Icon(Icons.play_circle_outline, color: MauRap.chuPhu),
      onPressed: () async {
        bao('${Chu.ltDangNghe}${tenGiongLt(ma)}');
        final loi = await pp.ngheThuLt(ma);
        if (loi.isNotEmpty) bao('${tenGiongLt(ma)}: $loi');
      },
    );

// ---------------- màn Thứ tự dự phòng ----------------
class ManHinhThuTu extends StatefulWidget {
  const ManHinhThuTu({super.key});
  @override
  State<ManHinhThuTu> createState() => _ManHinhThuTuState();
}

class _ManHinhThuTuState extends State<ManHinhThuTu> {
  final _pp = PhienPhat.ban;

  void _dat(List<String> v) => _pp.datGiongLt(vong: v);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _pp,
        builder: (context, _) {
          final v = _pp.vongLt;
          final d = dauMay(v);
          return Scaffold(
            backgroundColor: MauRap.nen,
            appBar: AppBar(
              backgroundColor: MauRap.nen,
              title: const Text(Chu.ltThuTu),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilledButton(key: const Key('xongThuTu'), onPressed: () => Navigator.pop(context), child: const Text(Chu.ltXong)),
                ),
              ],
            ),
            body: SafeArea(
              top: false,
              child: ListView(key: const Key('dsThuTu'), padding: const EdgeInsets.fromLTRB(12, 0, 4, 16), children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: Text(Chu.ltThuTuGiaiThich, style: TextStyle(color: MauRap.chuPhu, fontSize: 13, height: 1.4)),
                ),
                for (var i = 0; i < v.length; i++)
                  Opacity(
                    key: Key('vong_${v[i]}'),
                    opacity: d < 0 || i <= d ? 1 : 0.7,
                    child: Row(children: [
                      Container(
                        width: 26,
                        height: 26,
                        margin: const EdgeInsets.only(left: 8, right: 12),
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(color: MauRap.chu, shape: BoxShape.circle),
                        child: Text('${i + 1}', style: const TextStyle(color: MauRap.nen, fontSize: 13, fontWeight: FontWeight.w600)),
                      ),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(tenGiongLt(v[i]), style: const TextStyle(color: MauRap.chu, fontSize: 15, fontWeight: FontWeight.w500)),
                          Text(
                            d >= 0 && i > d
                                ? Chu.ltKhongToiLuot
                                : '${i == 0 ? Chu.ltGiongChinh : ''}${khoGiong(_pp.soGiongMay).where((g) => g.ma == v[i]).map((g) => g.moTa).firstOrNull ?? ''}',
                            style: const TextStyle(color: MauRap.chuPhu, fontSize: 12.5),
                          ),
                        ]),
                      ),
                      IconButton(key: Key('len_${v[i]}'), tooltip: Chu.ltLen, onPressed: i == 0 ? null : () => _dat(doiCho(v, i, i - 1)), icon: const Icon(Icons.keyboard_arrow_up)),
                      IconButton(key: Key('xuong_${v[i]}'), tooltip: Chu.ltXuong, onPressed: i == v.length - 1 ? null : () => _dat(doiCho(v, i, i + 1)), icon: const Icon(Icons.keyboard_arrow_down)),
                      IconButton(key: Key('bo_${v[i]}'), tooltip: Chu.ltBo, onPressed: boDuoc(v, v[i]) ? () => _dat(boKhoiVong(v, v[i])) : null, icon: const Icon(Icons.close, size: 20)),
                    ]),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 10, 8, 6),
                  child: OutlinedButton.icon(
                    key: const Key('themGiong'),
                    onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ManHinhThemGiong())),
                    icon: const Icon(Icons.add, color: MauRap.xanh),
                    label: const Text(Chu.ltThemGiong),
                  ),
                ),
                Container(
                  margin: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: MauRap.the, borderRadius: BorderRadius.circular(12)),
                  child: const Text(Chu.ltLuonGiuMay, style: TextStyle(color: MauRap.chuPhu, fontSize: 12.5, height: 1.4)),
                ),
              ]),
            ),
          );
        },
      );
}

// ---------------- màn Thêm giọng ----------------
class ManHinhThemGiong extends StatefulWidget {
  const ManHinhThemGiong({super.key});
  @override
  State<ManHinhThemGiong> createState() => _ManHinhThemGiongState();
}

class _ManHinhThemGiongState extends State<ManHinhThemGiong> {
  final _pp = PhienPhat.ban;
  String _q = '', _loc = 'tat', _bao = '';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _pp,
        builder: (context, _) {
          final con = locGiong(khoGiong(_pp.soGiongMay), _q, _loc, _pp.vongLt).where((g) => !_pp.vongLt.contains(g.ma)).toList();
          return Scaffold(
            backgroundColor: MauRap.nen,
            appBar: AppBar(backgroundColor: MauRap.nen, title: const Text(Chu.ltThemGiong)),
            body: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  OTimGiong(q: _q, loc: _loc, khoa: 'timThem', doiQ: (s) => setState(() => _q = s), doiLoc: (s) => setState(() => _loc = s)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                    child: Text(_bao.isNotEmpty ? _bao : '${con.length}${Chu.ltCoTheThem}',
                        key: const Key('demThem'), style: TextStyle(color: _bao.isNotEmpty ? MauRap.phuDe : MauRap.chuPhu, fontSize: 12.5)),
                  ),
                  Expanded(
                    child: ListView(children: [
                      for (final g in con.take(kToiDaHien))
                        Row(children: [
                          Expanded(
                            child: InkWell(
                              key: Key('them_${g.ma}'),
                              onTap: g.nguon == 'gem' && !_pp.coKhoaGem
                                  ? () => setState(() => _bao = Chu.ltChuaKhoaGem)
                                  : () {
                                      HopDen.thaoTac('Thêm giọng ${g.ma} vào thứ tự');
                                      _pp.datGiongLt(vong: themVaoVong(_pp.vongLt, g.ma));
                                      setState(() => _bao = '${Chu.ltDaThem}${g.ten}');
                                    },
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(8, 10, 0, 10),
                                child: Row(children: [
                                  const Icon(Icons.add, color: MauRap.xanh),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(g.ten, style: const TextStyle(color: MauRap.chu, fontSize: 15)),
                                      Text(g.moTa, style: const TextStyle(color: MauRap.chuPhu, fontSize: 12.5)),
                                    ]),
                                  ),
                                ]),
                              ),
                            ),
                          ),
                          nutNgheThu(context, _pp, g.ma, (s) => setState(() => _bao = s)),
                        ]),
                      if (con.length > kToiDaHien)
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text('${Chu.ltGoThem}${con.length - kToiDaHien}${Chu.ltGiongChuaHien}', style: const TextStyle(color: MauRap.chuPhu, fontSize: 13)),
                        ),
                    ]),
                  ),
                ]),
              ),
            ),
          );
        },
      );
}
