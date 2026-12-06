// 1.6.6.3: phụ đề trượt kiểu B (PT1–PT7) và bố cục kiểu B mới.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dich_song_ngu/dich_bai.dart';
import 'package:dich_song_ngu/phu_de_truot.dart';

void main() {
  group('PT1 tách vế', () {
    test('có dấu ngắt của AI → tách đúng chỗ, bỏ khoảng trắng thừa', () {
      expect(tachVe('Hãy tưởng tượng chính bạn là người làm ra tác phẩm này. | Rồi tự hỏi nhà làm phim kể chuyện bằng cách nào, | máy quay đặt ở đâu, đứng yên hay di chuyển.'),
          ['Hãy tưởng tượng chính bạn là người làm ra tác phẩm này.', 'Rồi tự hỏi nhà làm phim kể chuyện bằng cách nào,', 'máy quay đặt ở đâu, đứng yên hay di chuyển.']);
    });
    test('vế quá ngắn gộp vào vế bên cạnh (không còn chữ lẻ loi)', () {
      final v = tachVe('Hãy tưởng tượng chính bạn là người làm ra tác phẩm này | nhé');
      expect(v.length, 1);
      expect(v.single.endsWith('nhé'), true);
    });
    test('1.6.7.2 vế kết thúc bằng từ dở nghĩa nối sang vế SAU (ảnh máy thật: "Tôi là một | người cơ hội")', () {
      expect(tachVe('Tôi không coi mình thuộc phe nào cả. | Tôi là một | người cơ hội về mặt thẩm mỹ.'),
          ['Tôi không coi mình thuộc phe nào cả.', 'Tôi là một người cơ hội về mặt thẩm mỹ.']);
      expect(noiDo(['Anh ấy đã', 'đi rất xa rồi đấy']), ['Anh ấy đã đi rất xa rồi đấy']);
      expect(noiDo(['Một câu trọn ý.', 'Câu khác.']), ['Một câu trọn ý.', 'Câu khác.']);
    });
    test('câu ngắn để nguyên', () => expect(tachVe('Máy quay đặt ở đâu?'), ['Máy quay đặt ở đâu?']));
    test('câu dài chưa có dấu ngắt → chỉ tách ở cuối câu con, không cắt theo số chữ', () {
      const s = 'Hãy tưởng tượng chính bạn là người chịu trách nhiệm tạo ra tác phẩm này. Các nhà làm phim cho chúng ta biết chuyện gì đang xảy ra như thế nào?';
      final v = tachVe(s);
      expect(v.length, 2);
      expect(v.first.endsWith('này.'), true);
      expect(v.join(' '), s, reason: 'không mất chữ nào');
    });
    test('một câu cực dài không có dấu chấm → tách ở dấu phẩy gần giữa, hai bên đều đủ dài', () {
      const s =
          'Hãy tưởng tượng mình là người chịu trách nhiệm tạo ra tác phẩm này, rồi tự hỏi các nhà làm phim đã kể cho chúng ta chuyện gì đang xảy ra bằng cách nào, máy quay được đặt ở đâu, nó di chuyển hay đứng yên';
      final v = tachVe(s);
      expect(v.length, greaterThan(1));
      expect(v.join(' '), s);
      for (final x in v) {
        expect(x.split(' ').length, greaterThanOrEqualTo(6), reason: x);
      }
    });
    test('dài mà không có chỗ ngắt hợp lý → để nguyên, không cắt ngang', () {
      final s = List.filled(30, 'chữ').join(' ');
      expect(tachVe(s), [s]);
    });
  });

  test('boNgat: BanDich.vi không còn dấu ngắt, ngat giữ nguyên cho kiểu B', () {
    final b = BanDich('x', const [(bd: 0, kt: 1000, chu: 'a')], const ['Vế một dài đủ ý ở đây nhé. | Vế hai cũng dài đủ ý.'], const ['G']);
    expect(b.vi.single, 'Vế một dài đủ ý ở đây nhé. Vế hai cũng dài đủ ý.');
    expect(b.ngat.single, contains('|'));
  });

  group('PT2/PT3 giờ và câu gốc của từng đoạn', () {
    const cau = [(bd: 10000, kt: 20000, chu: 'Imagine you made this. Then ask how they tell us.')];
    const goc = [
      (bd: 10000, kt: 14200, chu: 'Imagine you made this.'),
      (bd: 14200, kt: 20000, chu: 'Then ask how they tell us.'),
    ];
    final ds = dungDoan(cau, const ['Hãy tưởng tượng chính bạn đã làm ra cái này. | Rồi tự hỏi họ kể cho ta bằng cách nào.'], goc);
    test('hai đoạn liền nhau, phủ đúng khoảng câu, mốc giữa bám vào phụ đề gốc', () {
      expect(ds.length, 2);
      expect(ds.first.bd, 10000);
      expect(ds.last.kt, 20000);
      expect(ds.first.kt, ds.last.bd);
      expect(ds.first.kt, 14200, reason: 'bám vào mốc thật 14,2s');
      expect((ds.first.thu, ds.first.tong, ds.last.thu), (0, 2, 1));
    });
    test('1.6.7.2 dòng tiếng Anh không lấy lẫn mẩu phụ đề chỉ chạm mép đoạn', () {
      const goc2 = [(bd: 8000, kt: 10500, chu: 'not many joys in life.'), (bd: 10500, kt: 14200, chu: 'Imagine you made this.'), (bd: 14200, kt: 20000, chu: 'Then ask how.')];
      final x = dungDoan(cau, const ['Hãy tưởng tượng chính bạn đã làm ra cái này. | Rồi tự hỏi họ kể cho ta bằng cách nào.'], goc2);
      expect(x.first.en, isNot(contains('joys')));
    });
    test('dòng tiếng Anh của mỗi đoạn là phần người nói trong đúng khoảng đó', () {
      expect(ds.first.en, 'Imagine you made this.');
      expect(ds.last.en, 'Then ask how they tell us.');
    });
    test('câu chưa dịch → hiện câu gốc', () {
      final x = dungDoan(cau, const [''], goc);
      expect(x.single.vi, cau.first.chu);
      expect(x.single.en, '');
    });
    test('doanDangNoi', () {
      expect(doanDangNoi(ds, 0), 0);
      expect(doanDangNoi(ds, 15000), 1);
    });
  });

  group('PT4–PT7 vẽ', () {
    final ds = [
      for (var i = 0; i < 6; i++) DoanHien(cau: i, bd: i * 3000, kt: i * 3000 + 3000, vi: 'Đoạn số $i của phụ đề', en: 'Segment $i'),
      DoanHien(cau: 6, bd: 18000, kt: 30000, vi: List.filled(60, 'chữ dài').join(' '), en: 'very long'),
    ];
    Future<void> ve(WidgetTester t, int ms, {void Function(DoanHien)? bam}) => t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox(height: 420, width: 390, child: PhuDeTruot(ds: ds, ms: ms, bamDoan: bam ?? (_) {})))));
    testWidgets('đoạn đang nói có giờ, đoạn trước/sau vẫn hiện; đổi giờ thì đoạn trượt lên', (t) async {
      await ve(t, 3500);
      expect(t.widget<Text>(find.byKey(const Key('doanDangNoi'))).data, 'Đoạn số 1 của phụ đề');
      expect(t.widget<Text>(find.byKey(const Key('gioDoan'))).data, '00:03');
      final y1 = t.getCenter(find.text('Đoạn số 2 của phụ đề')).dy;
      await ve(t, 6500);
      await t.pump(const Duration(milliseconds: 100));
      final yGiua = t.getCenter(find.text('Đoạn số 2 của phụ đề')).dy;
      await t.pumpAndSettle();
      final y2 = t.getCenter(find.text('Đoạn số 2 của phụ đề')).dy;
      expect(yGiua < y1 && yGiua > y2 - 40, true, reason: 'đang trượt, không nhảy cóc');
      expect(t.widget<Text>(find.byKey(const Key('doanDangNoi'))).data, 'Đoạn số 2 của phụ đề');
    });
    testWidgets('PT5 đoạn cực dài vẫn hiện đủ, không tràn', (t) async {
      await ve(t, 20000);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final r = t.getRect(find.byKey(const Key('doanDangNoi')));
      expect(r.top >= 0 && r.bottom <= 420, true, reason: '$r');
    });
    testWidgets('PT7 chạm đoạn sau → tua tới đó', (t) async {
      DoanHien? d;
      await ve(t, 3500, bam: (x) => d = x);
      await t.pumpAndSettle();
      await t.tap(find.text('Đoạn số 2 của phụ đề'));
      expect(d?.bd, 6000);
    });
  });
}
