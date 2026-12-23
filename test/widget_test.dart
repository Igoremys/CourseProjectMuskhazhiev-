import 'package:flutter_test/flutter_test.dart';

import 'package:audio_guide_ar/main.dart';

void main() {
  testWidgets('AudioGuideApp renders catalog shell', (tester) async {
    await tester.pumpWidget(const AudioGuideApp());
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 5));

    expect(find.byType(AudioGuideApp), findsOneWidget);
    expect(find.text('Маршруты'), findsOneWidget);
    expect(find.text('Карта'), findsOneWidget);
    expect(find.text('Сохранено'), findsOneWidget);
    expect(find.text('Ставрополье — родина слонов'), findsNothing);
  });
}
