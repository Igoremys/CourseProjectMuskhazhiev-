import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:audio_guide_ar/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('catalog and route navigation work', (tester) async {
    await tester.pumpWidget(const AudioGuideApp());
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(find.textContaining('Ставрополь'), findsWidgets);
    expect(find.text('Все маршруты'), findsOneWidget);

    await tester.tap(find.text('Открыть').first);
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(find.text('Остановки'), findsOneWidget);
    expect(find.textContaining('Скачать медиа маршрута офлайн'), findsOneWidget);
  });

  testWidgets('bottom navigation opens map and saved screens', (
    tester,
  ) async {
    await tester.pumpWidget(const AudioGuideApp());
    await tester.pumpAndSettle(const Duration(seconds: 1));

    await tester.tap(find.text('Карта'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Карта маршрута'), findsOneWidget);

    await tester.tap(find.text('Сохранено'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Сохранённое'), findsOneWidget);
  });
}
