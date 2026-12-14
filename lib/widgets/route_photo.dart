import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class RoutePhoto extends StatelessWidget {
  const RoutePhoto({
    required this.asset,
    this.alignment = Alignment.center,
    this.fit = BoxFit.cover,
    this.semanticLabel,
    super.key,
  });

  final String asset;
  final Alignment alignment;
  final BoxFit fit;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    if (asset.startsWith('https://')) {
      return Image.network(
        asset,
        alignment: alignment,
        fit: fit,
        semanticLabel: semanticLabel,
        errorBuilder: _imageErrorBuilder,
      );
    }
    return Image.asset(
      asset,
      alignment: alignment,
      fit: fit,
      semanticLabel: semanticLabel,
      errorBuilder: _imageErrorBuilder,
    );
  }
}

Widget _imageErrorBuilder(
  BuildContext context,
  Object error,
  StackTrace? stackTrace,
) {
  return const ColoredBox(
    color: AppColors.mint,
    child: Center(
      child: Icon(Icons.image_not_supported_outlined, color: AppColors.muted),
    ),
  );
}
