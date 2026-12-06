// Bảng trượt lên hiển thị hộp đen + nút copy.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'cau_hinh.dart';
import 'chu.dart';
import 'dong_co.dart';
import 'hop_den.dart';

Future<void> moHopDen(BuildContext context) async {
  HopDen.thaoTac('Mở hộp đen');
  final may = await DongCo.thongTinMay();
  final loi = await DongCo.nhatKyLoi();
  final noiDung = HopDen.gop(thongTinMay: may, nhatKyLoi: loi);
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => KhungDuoi(
      tieuDe: Chu.hopDen,
      noiDung: SingleChildScrollView(
        child: SelectableText(noiDung, style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
      ),
      nut: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text(Chu.dong)),
        FilledButton.icon(
          icon: const Icon(Icons.copy),
          label: const Text(Chu.copy),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: noiDung));
            if (ctx.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(Chu.daCopy)));
              Navigator.pop(ctx);
            }
          },
        ),
      ],
    ),
  );
}

/// Khung dùng chung cho mọi bảng trượt lên: tự chừa thanh điều hướng và bàn phím.
class KhungDuoi extends StatelessWidget {
  final String tieuDe;
  final Widget noiDung;
  final List<Widget> nut;
  const KhungDuoi({super.key, required this.tieuDe, required this.noiDung, required this.nut});

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: KichThuoc.le,
        right: KichThuoc.le,
        top: KichThuoc.le,
        bottom: KichThuoc.le + mq.padding.bottom + mq.viewInsets.bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: mq.size.height * 0.75),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tieuDe, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: KichThuoc.khe),
            Flexible(child: noiDung),
            const SizedBox(height: KichThuoc.khe),
            Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: nut),
          ],
        ),
      ),
    );
  }
}
