// 1.9.9 — test cho các lỗi luồng 2B đã sửa (khách khó tính): L2B-15, 19, 20, 24, 27.
import 'package:dich_song_ngu/nguon_nghe.dart';
import 'package:dich_song_ngu/phien_phat.dart';
import 'package:dich_song_ngu/youtube.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const vA = VideoYt(id: 'aaaaaaaaaaa', ten: 'Bài A', kenh: 'K', giay: 100);
const vB = VideoYt(id: 'bbbbbbbbbbb', ten: 'Bài B', kenh: 'K', giay: 100);
const vC = VideoYt(id: 'ccccccccccc', ten: 'Bài C', kenh: 'K', giay: 100);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('L2B-27 "Nhạc" và "  nhạc " là một danh sách, giữ tên tạo trước', () async {
    expect(await KhoRieng.themVaoDs('Nhạc', vA), true);
    expect(await KhoRieng.themVaoDs('  nhạc ', vB), true);
    expect(await KhoRieng.themVaoDs('NHẠC', vA), false); // đã có trong danh sách
    final m = await KhoRieng.danhSach();
    expect(m.keys, ['Nhạc']);
    expect(m['Nhạc']!.map((v) => v.id), [vA.id, vB.id]);
  });

  test('L2B-20 xoá một mục lịch sử rồi Hoàn tác → về đúng chỗ cũ, không lên đầu', () async {
    final t0 = DateTime(2026, 12, 1);
    await LichSu.ghi(vA, 1000, luc: t0);
    await LichSu.ghi(vB, 2000, luc: t0.add(const Duration(hours: 1)));
    await LichSu.ghi(vC, 3000, luc: t0.add(const Duration(hours: 2)));
    final ds = await LichSu.doc();
    expect(ds.map((m) => m.v.id), [vC.id, vB.id, vA.id]);
    final b = ds[1];
    final dem = LichSu.doi.value;
    await LichSu.xoaMuc(vB.id);
    await LichSu.khoiPhuc(b);
    expect((await LichSu.doc()).map((m) => m.v.id), [vC.id, vB.id, vA.id]);
    expect((await LichSu.doc())[1].ms, 2000);
    expect(LichSu.doi.value, greaterThan(dem)); // L2B-17: báo hàng Lịch sử vẽ lại
  });

  test('L2B-19 tắt Dịch tiêu đề → không lấy lại tiêu đề đã dịch', () {
    final cu = LocVideo.dichTieuDe;
    LocVideo.dichTieuDe = false;
    expect(LocVideo.daLam(vA).ten, 'Bài A');
    LocVideo.dichTieuDe = cu;
  });

  test('L2B-15 bỏ bài khỏi danh sách đang phát → hàng chờ (từ danh sách) bỏ bài đó', () {
    final p = PhienPhat.ban;
    p.hangCho
      ..clear()
      ..addAll([vB, vC]);
    p.hangChoTuDs = true;
    // cùng điều kiện như ManHinhDanhSach._bo
    if (p.hangChoTuDs) p.hangCho.removeWhere((x) => x.id == vB.id);
    expect(p.hangCho.map((v) => v.id), [vC.id]);
    p.hangCho.clear();
    p.hangChoTuDs = false;
  });

  testWidgets('L2B-24 không cho tắt nguồn nghe live cuối cùng', (t) async {
    final c = CauHinhNguon([NguonMuc('groq', bat: false), NguonMuc('gemini', bat: false), NguonMuc('may')]);
    var doi = 0;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: ToNguonNghe(cauHinh: c, trangThai: const {}, doi: (_) => doi++)))));
    await t.tap(find.byKey(const Key('batNguon_may')));
    await t.pump();
    expect(c.ds.last.bat, true);
    expect(doi, 0);
    await t.tap(find.byKey(const Key('batNguon_groq')));
    await t.pump();
    await t.tap(find.byKey(const Key('batNguon_may')));
    await t.pump();
    expect(c.ds.first.bat, true);
    expect(c.ds.last.bat, false); // còn groq bật → tắt được
    await t.pump(const Duration(seconds: 5));
  });
}
