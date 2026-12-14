import 'package:material_ui/material_ui.dart';

import 'screens/app_shell.dart';
import 'theme/app_theme.dart';
import 'widgets/landmark_sketch_background.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AudioGuideApp());
}

class AudioGuideApp extends StatelessWidget {
  const AudioGuideApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Путевод',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      builder: (context, child) => ColoredBox(
        color: AppColors.canvas,
        child: Stack(
          children: [
            const Positioned.fill(child: LandmarkSketchBackground()),
            if (child != null) Positioned.fill(child: child),
          ],
        ),
      ),
      home: const AppShell(),
    );
  }
}
