import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:audio_guide_ar/data/sample_routes.dart';
import 'package:audio_guide_ar/screens/saved_screen.dart';
import 'package:audio_guide_ar/widgets/route_card.dart';

void main() {
  testWidgets('SavedScreen renders the empty state', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SavedScreen(routes: const [], onToggleSaved: (_) async => true),
      ),
    );

    expect(find.text('Сохранённое'), findsOneWidget);
    expect(find.text('Пока ничего нет'), findsOneWidget);
  });

  testWidgets('RouteCard shows route data and save action', (tester) async {
    var saveRequests = 0;
    final route = sampleRoutes.first;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RouteCard(
            route: route,
            saved: false,
            useHero: false,
            onTap: () {},
            onSaveTap: () => saveRequests++,
          ),
        ),
      ),
    );

    expect(find.text(route.title), findsOneWidget);
    expect(find.textContaining('км'), findsOneWidget);
    await tester.tap(find.byTooltip('Добавить в сохранённое'));
    await tester.pump();
    expect(saveRequests, 1);
  });
}
