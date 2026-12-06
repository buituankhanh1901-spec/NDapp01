// 1.6.1: trình phát trong app — logic tìm câu, đổi kiểu, tua, lỗi, và soát thanh điện thoại cho cả 3 kiểu.
// Dùng khung phát giả nên chạy được không cần YouTube.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/chu.dart';
import 'package:dich_song_ngu/dong_co.dart';
import 'package:dich_song_ngu/hop_den.dart';
import 'package:dich_song_ngu/man_hinh_phat.dart';
import 'package:dich_song_ngu/man_hinh_video.dart';
import 'package:dich_song_ngu/trinh_phat.dart';
import 'thanh_dien_thoai_test.dart' as th;
import 'widget_test.dart' as w;

class KhungGia implements KhungPhat {
  static int soLanTao = 0;
  static KhungGia? cuoi;
  final vt = StreamController<int>.broadcast();
  final l = StreamController<String>.broadcast();
  final List<int> daTua = [];
  int amLuong = -1;
  bool daDong = false;
  final int batDau;
  KhungGia(String id, this.batDau) {
    soLanTao++;
    cuoi = this;
  }
  static KhungPhat tao(String id, int bd) => KhungGia(id, bd);
  @override
  Widget khung() => const AspectRatio(aspectRatio: 16 / 9, child: ColoredBox(key: Key('khungGia'), color: Colors.black));
  @override
  Stream<int> get viTriMs => vt.stream;
  @override
  Stream<String> get loi => l.stream;
  @override
  void tuaToi(int ms) => daTua.add(ms);
  @override
  void datAmLuong(int p) => amLuong = p;
  @override
  void dong() => daDong = true;
}

PhuDeVideo pdGia(int n) => PhuDeVideo(
      id: 'GJLlxj_dtq8',
      ma: 'en',
      doan: [for (var i = 0; i < n; i++) (bd: 10000 + i * 4000, kt: 10000 + i * 4000 + 3500, chu: 'This is spoken line number $i and it can be fairly long sometimes')],
    );

Future<void> moPhat(WidgetTester t, {int n = 300, int batDau = 0}) async {
  await t.pumpWidget(MaterialApp(home: ManHinhPhat(pd: pdGia(n), batDauMs: batDau, taoKhung: KhungGia.tao)));
  await t.pumpAndSettle();
}

Future<void> chay(WidgetTester t, int ms) async {
  KhungGia.cuoi!.vt.add(ms);
  await t.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    w.giaLapLoi();
    KhungGia.soLanTao = 0;
  });

  // ---------- T: tìm câu đang nói ----------
  final ds = <Cau>[(bd: 1000, kt: 2000, chu: 'a'), (bd: 2000, kt: 3000, chu: 'b'), (bd: 5000, kt: 6000, chu: 'c')];
  test('T1 trước câu đầu → -1', () => expect(cauDangNoi(ds, 500), -1));
  test('T2 khoảng lặng giữa hai câu → giữ câu vừa nói', () => expect(cauDangNoi(ds, 4000), 1));
  test('T3 sau câu cuối → câu cuối', () => expect(cauDangNoi(ds, 99999), 2));
  test('T4 danh sách rỗng', () => expect(cauDangNoi(const [], 1000), -1));
  test('T5 đúng ở mép đầu câu', () {
    expect(cauDangNoi(ds, 1000), 0);
    expect(cauDangNoi(ds, 2000), 1);
    expect(cauDangNoi(ds, 5000), 2);
  });
  test('T5 3.000 câu: tìm đúng mọi vị trí, nhanh', () {
    final lon = [for (var i = 0; i < 3000; i++) (bd: i * 4000, kt: i * 4000 + 3000, chu: '$i')];
    final sw = Stopwatch()..start();
    for (var ms = 0; ms < 12000000; ms += 997) {
      expect(cauDangNoi(lon, ms), ms ~/ 4000);
    }
    expect(sw.elapsedMilliseconds, lessThan(2000));
  });
  test('T6 tua lùi tìm lại đúng câu', () {
    expect(cauDangNoi(ds, 5500), 2);
    expect(cauDangNoi(ds, 1500), 0);
  });

  // ---------- K: kiểu ----------
  test('K1 đổi kiểu vòng A→B→C→A, giá trị lạ → A', () {
    expect(KieuPhat.a.tiep, KieuPhat.b);
    expect(KieuPhat.b.tiep, KieuPhat.c);
    expect(KieuPhat.c.tiep, KieuPhat.a);
    expect(KieuPhat.tu('c'), KieuPhat.c);
    expect(KieuPhat.tu('zz'), KieuPhat.a);
    expect(KieuPhat.tu(null), KieuPhat.a);
  });

  testWidgets('P1 câu đang nói được tô theo vị trí phát; chạm câu → tua tới câu đó', (t) async {
    await moPhat(t);
    await chay(t, 18500); // câu 2
    await t.dragUntilVisible(find.text('This is spoken line number 2 and it can be fairly long sometimes'), find.byKey(const Key('dsCauPhat')), const Offset(0, -60));
    await t.pumpAndSettle();
    expect(find.text('This is spoken line number 2 and it can be fairly long sometimes'), findsOneWidget);
    // 1.7.3: đang ở phần đầu trang thì không tự kéo xuống → người dùng tự cuộn tới câu
    await t.dragUntilVisible(find.text('This is spoken line number 3 and it can be fairly long sometimes'), find.byKey(const Key('dsCauPhat')), const Offset(0, -60));
    await t.pumpAndSettle();
    await t.tap(find.text('This is spoken line number 3 and it can be fairly long sometimes'));
    await t.pump();
    expect(KhungGia.cuoi!.daTua.last, 22000);
    expect(HopDen.dong.any((d) => d.contains('Tua (chạm câu)')), true);
  });

  testWidgets('L1 tự cuộn theo câu khi phát tới câu xa; người dùng vừa cuộn tay thì không giật lại', (t) async {
    String cau(int n) => 'This is spoken line number $n and it can be fairly long sometimes';
    await moPhat(t, n: 600);
    // 1.7.3 trang K: đang xem phần đầu (mô tả, nút) thì không bị kéo xuống
    await chay(t, 10000 + 400 * 4000 + 100);
    expect(find.text(cau(400)), findsNothing);
    // cuộn vào phần câu → câu sau tự theo
    await t.drag(find.byKey(const Key('dsCauPhat')), const Offset(0, -900));
    await t.pumpAndSettle();
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 3100))); // chờ hết khoảng "người dùng vừa cuộn" (đồng hồ thật)
    await chay(t, 10000 + 401 * 4000 + 100);
    await t.pumpAndSettle();
    expect(find.text(cau(401)), findsOneWidget);
    // vừa cuộn tay lên đầu → không giật lại
    await t.drag(find.byKey(const Key('dsCauPhat')), const Offset(0, 30000));
    await t.pumpAndSettle();
    await chay(t, 10000 + 402 * 4000 + 100);
    expect(find.text(cau(402)), findsNothing);
  });

  testWidgets('L2 trình phát báo lỗi → báo bằng lời, có nút mở bằng app YouTube đúng giây đang xem', (t) async {
    await moPhat(t);
    await chay(t, 65000);
    KhungGia.cuoi!.l.add('notEmbeddable');
    await t.pumpAndSettle();
    expect(find.text(Chu.loiPhat), findsOneWidget);
    await t.tap(find.byKey(const Key('nutMoYoutube')));
    await t.pump();
    final g = w.daGoi.lastWhere((c) => c.method == 'moLink').arguments as Map;
    expect(g['url'], 'https://www.youtube.com/watch?v=GJLlxj_dtq8&t=65s');
    expect(HopDen.dong.any((d) => d.contains('Trình phát lỗi: notEmbeddable')), true);
  });

  testWidgets('D1 thoát màn phát → đóng khung phát (không chạy ngầm tốn mạng)', (t) async {
    await moPhat(t);
    await t.pumpWidget(const MaterialApp(home: SizedBox()));
    expect(KhungGia.cuoi!.daDong, true);
  });

  testWidgets('V1 màn video: nút Xem trong app và chạm một câu → mở trình phát đúng giây', (t) async {
    await t.pumpWidget(MaterialApp(home: ManHinhVideo(goc: 'en', link: 'https://youtu.be/GJLlxj_dtq8', taoKhung: KhungGia.tao)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('nutXemTrongApp')));
    await t.pumpAndSettle();
    expect(KhungGia.cuoi!.batDau, 0);
    // 1.7.3: trang K không có thanh tiêu đề → mũi tên xuống trên video để rời (chạm video cho hiện nút nếu đang ẩn)
    if (find.byKey(const Key('nutThuXuong')).hitTestable().evaluate().isEmpty) {
      await t.tap(find.byKey(const Key('khungGia')));
      await t.pump(const Duration(milliseconds: 350));
    }
    await t.tap(find.byKey(const Key('nutThuXuong')));
    await t.pumpAndSettle();
    await t.tap(find.text('00:08'));
    await t.pumpAndSettle();
    expect(KhungGia.cuoi!.batDau, 8000);
    expect(find.byKey(const Key('khungGia')), findsOneWidget);
  });

  // ---------- soát thanh điện thoại: trang xem K (1.7.3) ----------
  for (final m in th.kieuMay) {
    for (final k in [KieuPhat.a]) {
      testWidgets('[${m.ten}] Trình phát trang K', (t) async {
        SharedPreferences.setMockInitialValues({'kieuPhat': k.name});
        await th.datMay(t, m);
        await moPhat(t, n: 80);
        await chay(t, 30000);
        final loi = await th.soat(t, m);
        expect(t.takeException(), isNull, reason: 'chữ bị tràn hoặc lỗi vẽ');
        expect(loi, isEmpty, reason: loi.join('\n'));
      });
    }
  }
}
