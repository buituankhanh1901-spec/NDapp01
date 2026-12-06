// Soát thanh điện thoại: không nút nào bị thanh điều hướng / tai thỏ che, không chữ nào tràn.
// Thêm màn hình hoặc bảng trượt mới thì thêm vào danh sách `manHinh` bên dưới.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dich_song_ngu/main.dart';
import 'widget_test.dart' as w;

class KieuMay {
  final String ten;
  final Size co;
  final double tren, duoi, chu, banPhim;
  const KieuMay(this.ten, this.co, this.tren, this.duoi, [this.chu = 1.0, this.banPhim = 0]);
}

const kieuMay = [
  KieuMay('3 nút', Size(392, 850), 30, 48),
  KieuMay('vuốt + tai thỏ', Size(392, 850), 52, 24),
  KieuMay('máy nhỏ chữ to', Size(320, 640), 24, 48, 1.3),
];

/// Màn hình có ô nhập: soát thêm khi bàn phím đang mở.
const kieuBanPhim = KieuMay('bàn phím mở', Size(320, 640), 24, 48, 1.3, 300);

/// Mỗi màn hình: tên + cách mở nó từ app.
final manHinh = <String, Future<void> Function(WidgetTester)>{
  'Màn hình chính (chưa tải)': (t) async {},
  'Màn hình chính (đang chạy)': (t) async {
    await t.tap(find.byKey(const Key('nutBatDau')));
    await t.pumpAndSettle();
  },
  'Màn hình chính (bật đọc to)': (t) async {
    await t.scrollUntilVisible(find.byKey(const Key('congTacDoc')), 200);
    await t.ensureVisible(find.byKey(const Key('congTacDoc')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('congTacDoc')));
    await t.pumpAndSettle();
  },
  'Màn hình chính (dịch bằng AI)': (t) async {
    await t.tap(find.text('Online – Google dịch (cần mạng)'));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('AI – hiểu ngữ cảnh').last);
    await t.pumpAndSettle();
  },
  'Cổng AI': (t) async {
    await _moCongAi(t);
  },
  'Thư viện giọng': (t) async {
    await t.scrollUntilVisible(find.byKey(const Key('congTacDoc')), 200);
    await t.ensureVisible(find.byKey(const Key('congTacDoc')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('congTacDoc')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('theGiong')), 200);
    await t.ensureVisible(find.byKey(const Key('theGiong')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('theGiong')));
    await t.pumpAndSettle();
  },
  'Phiên dịch viên': (t) async {
    await t.scrollUntilVisible(find.byKey(const Key('thePhienDich')), 150, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.byKey(const Key('thePhienDich')));
    await t.tap(find.byKey(const Key('thePhienDich')));
    await t.pumpAndSettle();
  },
  'Bảng xem skill': (t) async {
    await t.scrollUntilVisible(find.byKey(const Key('thePhienDich')), 150, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.byKey(const Key('thePhienDich')));
    await t.tap(find.byKey(const Key('thePhienDich')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('nutXemSkill')), 200, scrollable: w.cuonDoc());
    await t.tap(find.byKey(const Key('nutXemSkill')));
    await t.pumpAndSettle();
  },
  'Bảng sổ thuật ngữ': (t) async {
    await t.scrollUntilVisible(find.byKey(const Key('thePhienDich')), 150, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.byKey(const Key('thePhienDich')));
    await t.tap(find.byKey(const Key('thePhienDich')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('moSoThuatNgu')), 200, scrollable: w.cuonDoc());
    await t.tap(find.byKey(const Key('moSoThuatNgu')));
    await t.pumpAndSettle();
  },
  'Trang chủ YouTube': (t) async {
    await t.tap(find.byKey(const Key('theVideo')));
    await t.pumpAndSettle();
  },
  'Màn video (có phụ đề)': (t) async {
    await w.moManVideo(t);
    await t.enterText(find.byKey(const Key('oLink')), 'https://youtu.be/GJLlxj_dtq8');
    await t.tap(find.byKey(const Key('nutLayPhuDe')));
    await t.pumpAndSettle();
  },
  'Màn video (báo lỗi)': (t) async {
    await w.moManVideo(t);
    await t.enterText(find.byKey(const Key('oLink')), 'abc');
    await t.tap(find.byKey(const Key('nutLayPhuDe')));
    await t.pumpAndSettle();
  },
  'Bảng hộp đen': (t) async {
    await t.tap(find.byIcon(Icons.bug_report_outlined));
    await t.pumpAndSettle();
  },
};

Future<void> _moCongAi(WidgetTester t) async {
  final p = await SharedPreferences.getInstance();
  await p.setString('cachDich', 'ai');
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(const UngDung());
  await t.pumpAndSettle();
  await t.scrollUntilVisible(find.byKey(const Key('theAi')), 150, scrollable: find.byType(Scrollable).first);
  await t.tap(find.byKey(const Key('theAi')));
  await t.pumpAndSettle();
}

bool _baBam(Widget wg) =>
    (wg is InkResponse && (wg.onTap != null || wg.onLongPress != null)) ||
    (wg is GestureDetector && wg.onTap != null) ||
    wg is Slider ||
    wg is EditableText ||
    wg is Switch;

Future<List<String>> soat(WidgetTester t, KieuMay m) async {
  final loi = <String>[];
  // cuộn mọi danh sách dọc tới cuối
  for (final s in find.byType(Scrollable).evaluate().toList()) {
    final st = (s as StatefulElement).state as ScrollableState;
    if (st.axisDirection == AxisDirection.down && st.position.hasContentDimensions) {
      st.position.jumpTo(st.position.maxScrollExtent);
    }
  }
  await t.pumpAndSettle();
  final h = m.co.height - m.banPhim;
  for (final e in find.byWidgetPredicate(_baBam).evaluate()) {
    final ro = e.renderObject;
    if (ro is! RenderBox || !ro.hasSize || !ro.attached) continue;
    final r = ro.localToGlobal(Offset.zero) & ro.size;
    final trongDs = Scrollable.maybeOf(e) != null;
    final vung = <Rect>[
      Rect.fromLTRB(0, h - (m.banPhim > 0 ? 0 : m.duoi), m.co.width, m.co.height),
      if (!trongDs) Rect.fromLTRB(0, 0, m.co.width, m.tren),
    ];
    for (final v in vung) {
      final giao = r.intersect(v);
      if (giao.width <= 1 || giao.height <= 1) continue;
      final kq = HitTestResult();
      WidgetsBinding.instance.hitTestInView(kq, giao.center, t.view.viewId);
      if (kq.path.any((p) => p.target == ro)) {
        loi.add('${e.widget.runtimeType} tại ${r.top.toStringAsFixed(0)}–${r.bottom.toStringAsFixed(0)} bị thanh che');
      }
    }
  }
  return loi;
}

Future<void> datMay(WidgetTester t, KieuMay m) async {
  const dpr = 2.75;
  t.view.devicePixelRatio = dpr;
  t.view.physicalSize = m.co * dpr;
  t.view.padding = FakeViewPadding(top: m.tren * dpr, bottom: m.banPhim > 0 ? 0 : m.duoi * dpr);
  t.view.viewPadding = FakeViewPadding(top: m.tren * dpr, bottom: m.duoi * dpr);
  t.view.viewInsets = FakeViewPadding(bottom: m.banPhim * dpr);
  t.platformDispatcher.textScaleFactorTestValue = m.chu;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    w.giaLapLoi();
    w.soGia = [for (var i = 0; i < 40; i++) {'goc': 'Thuật ngữ rất dài số $i', 'dich': 'Bản dịch khá dài của thuật ngữ số $i', 'lan': i}];
  });
  testWidgets('[bàn phím mở] Cổng AI: ô đang nhập và các nút không bị bàn phím che', (t) async {
    w.coMoHinh = true;
    await datMay(t, const KieuMay('thường', Size(392, 850), 30, 48));
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    await _moCongAi(t);
    await t.tap(find.byKey(const Key('oKhoa')));
    await t.pumpAndSettle();
    await datMay(t, kieuBanPhim);
    await t.pumpAndSettle();
    final loi = await soat(t, kieuBanPhim);
    expect(t.takeException(), isNull, reason: 'chữ bị tràn hoặc lỗi vẽ');
    expect(loi, isEmpty, reason: loi.join('\n'));
  });
  testWidgets('[bàn phím mở] Màn video: ô link và nút Lấy phụ đề', (t) async {
    w.coMoHinh = true;
    await datMay(t, const KieuMay('thường', Size(392, 850), 30, 48));
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    await w.moManVideo(t);
    await t.tap(find.byKey(const Key('oLink')));
    await t.pumpAndSettle();
    await datMay(t, kieuBanPhim);
    await t.pumpAndSettle();
    final loi = await soat(t, kieuBanPhim);
    expect(t.takeException(), isNull, reason: 'chữ bị tràn hoặc lỗi vẽ');
    expect(loi, isEmpty, reason: loi.join('\n'));
  });
  testWidgets('[bàn phím mở] Phiên dịch viên: ô từ điển', (t) async {
    w.coMoHinh = true;
    await datMay(t, const KieuMay('thường', Size(392, 850), 30, 48));
    await t.pumpWidget(const UngDung());
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('thePhienDich')), 150, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.byKey(const Key('thePhienDich')));
    await t.tap(find.byKey(const Key('thePhienDich')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('oTuDien')), 200, scrollable: w.cuonDoc());
    await t.tap(find.byKey(const Key('oTuDien')));
    await t.pumpAndSettle();
    await datMay(t, kieuBanPhim);
    await t.pumpAndSettle();
    final loi = await soat(t, kieuBanPhim);
    expect(t.takeException(), isNull, reason: 'chữ bị tràn hoặc lỗi vẽ');
    expect(loi, isEmpty, reason: loi.join('\n'));
  });
  for (final m in kieuMay) {
    for (final mh in manHinh.entries) {
      testWidgets('[${m.ten}] ${mh.key}', (t) async {
        w.coMoHinh = true;
        w.dangChay = false;
        w.traBatDau = 'ok';
        const dpr = 2.75;
        t.view.devicePixelRatio = dpr;
        t.view.physicalSize = m.co * dpr;
        t.view.padding = FakeViewPadding(top: m.tren * dpr, bottom: m.duoi * dpr);
        t.view.viewPadding = FakeViewPadding(top: m.tren * dpr, bottom: m.duoi * dpr);
        t.platformDispatcher.textScaleFactorTestValue = m.chu;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await t.pumpWidget(const UngDung());
        await t.pumpAndSettle();
        await mh.value(t);
        final loi = await soat(t, m);
        expect(t.takeException(), isNull, reason: 'chữ bị tràn hoặc lỗi vẽ');
        expect(loi, isEmpty, reason: loi.join('\n'));
      });
    }
  }
}
