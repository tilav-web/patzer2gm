import 'package:material_ui/material_ui.dart';

/// Logodagi piyoda va undov. Faqat to'q yashil fonda ishlatiladi.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/mark.png',
    width: size,
    height: size,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
  );
}
