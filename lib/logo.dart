// 1.6.12: logo vẹt phiên dịch (ảnh tròn, nền trong suốt).
//  LG1 thiếu ảnh → hiện chỗ trống cùng cỡ, không văng
import 'package:flutter/material.dart';

const kLogo = 'assets/logo/vet.png';

class LogoVet extends StatelessWidget {
  final double co;
  const LogoVet({super.key, this.co = 28});

  @override
  Widget build(BuildContext context) => Image.asset(kLogo,
      key: const Key('logoVet'), width: co, height: co, filterQuality: FilterQuality.medium,
      semanticLabel: 'Logo', errorBuilder: (_, __, ___) => SizedBox(width: co, height: co));
}
