import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dich_song_ngu/bao_nhe.dart';
import 'package:dich_song_ngu/thanh_phat_nho.dart';

Widget _app(void Function(BuildContext) bam) => MaterialApp(
      home: Scaffold(body: Builder(builder: (c) => Center(child: TextButton(key: const Key('bam'), onPressed: () => bam(c), child: const Text('x'))))),
    );

void main() {
  testWidgets('BN1 thông báo mới thay thông báo cũ; tự ẩn', (t) async {
    var lan = 0;
    await t.pumpWidget(_app((c) => baoNhe(c, 'Thông báo ${++lan}')));
    await t.tap(find.byKey(const Key('bam')));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Thông báo 1'), findsOneWidget);
    await t.tap(find.byKey(const Key('bam')));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Thông báo 1'), findsNothing);
    expect(find.text('Thông báo 2'), findsOneWidget);
    await t.pump(BaoNhe.ngan);
    await t.pumpAndSettle();
    expect(find.text('Thông báo 2'), findsNothing);
    expect(BaoNhe.dangHien, isFalse);
  });

  testWidgets('BN2 bấm nút làm việc rồi ẩn; chạm vào chữ thông báo thì xuyên qua tới nút bên dưới', (t) async {
    var hoan = 0, duoi = 0;
    var coNut = true;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(body: Builder(builder: (c) => Column(children: [
            TextButton(key: const Key('bam'), onPressed: () => coNut ? baoNhe(c, 'Đã ẩn video', nut: 'Hoàn tác', bamNut: () => hoan++) : baoNhe(c, 'Xuyên qua'), child: const Text('x')),
            const Spacer(),
            SizedBox(width: double.infinity, height: 120, child: TextButton(key: const Key('duoi'), onPressed: () => duoi++, child: const SizedBox.expand())),
          ]))),
    ));
    await t.tap(find.byKey(const Key('bam')));
    await t.pumpAndSettle();
    await t.tap(find.text('Hoàn tác'));
    await t.pumpAndSettle();
    expect(hoan, 1);
    expect(find.text('Đã ẩn video'), findsNothing);
    coNut = false;
    await t.tap(find.byKey(const Key('bam')));
    await t.pumpAndSettle();
    await t.tap(find.text('Xuyên qua'));
    await t.pumpAndSettle();
    expect(duoi, 1);
    await t.pump(BaoNhe.ngan);
    await t.pumpAndSettle();
  });

  testWidgets('BN4 màn bị huỷ khi đang hiện → không giữ tham chiếu, không văng', (t) async {
    await t.pumpWidget(_app((c) => baoNhe(c, 'Đang hiện')));
    await t.tap(find.byKey(const Key('bam')));
    await t.pump(const Duration(milliseconds: 100));
    await t.pumpWidget(const SizedBox());
    expect(BaoNhe.dangHien, isFalse);
    BaoNhe.an();
  });

  testWidgets('BN5 thông báo nằm mép dưới, chừa thanh thẻ (chanDuoi), không che khung video phía trên', (t) async {
    ThanhPhatNho.chanDuoi.value = 56;
    await t.pumpWidget(_app((c) => baoNhe(c, 'Ở dưới')));
    await t.tap(find.byKey(const Key('bam')));
    await t.pumpAndSettle();
    final r = t.getRect(find.text('Ở dưới'));
    expect(r.top > 400, isTrue);
    expect(r.bottom < 600 - 56 - 12, isTrue);
    ThanhPhatNho.chanDuoi.value = 0;
    await t.pump(BaoNhe.ngan);
    await t.pumpAndSettle();
  });
}
