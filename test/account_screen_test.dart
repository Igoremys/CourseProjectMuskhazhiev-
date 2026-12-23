import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:audio_guide_ar/screens/account_screen.dart';
import 'package:audio_guide_ar/services/account_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('user can register and receives a regular profile', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final service = AccountService(
      client: MockClient((request) async {
        if (request.url.path == '/api/v1/auth/register') {
          expect(jsonDecode(request.body), {
            'display_name': 'Alex Tourist',
            'username': 'alex.tourist',
            'password': 'secure-user-password',
          });
          return http.Response(jsonEncode({'access_token': 'user-token'}), 201);
        }
        if (request.url.path == '/api/v1/me') {
          return http.Response(
            jsonEncode({
              'id': 'user-id',
              'username': 'alex.tourist',
              'display_name': 'Alex Tourist',
              'role': 'user',
            }),
            200,
          );
        }
        fail('Unexpected request: ${request.url.path}');
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AccountScreen(onRoutesChanged: () {}, service: service),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Пользователь'), findsOneWidget);
    expect(find.text('Администратор'), findsOneWidget);

    await tester.tap(find.text('Нет аккаунта? Зарегистрироваться'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Alex Tourist');
    await tester.enterText(fields.at(1), 'alex.tourist');
    await tester.enterText(fields.at(2), 'secure-user-password');
    await tester.enterText(fields.at(3), 'secure-user-password');
    await tester.tap(find.text('Зарегистрироваться').first);
    await tester.pumpAndSettle();

    expect(find.text('Alex Tourist'), findsOneWidget);
    expect(find.text('Профиль пользователя'), findsOneWidget);
  });

  testWidgets('administrator can edit an existing route', (tester) async {
    SharedPreferences.setMockInitialValues({});
    var routeTitle = 'Старое название';
    var stopTitle = 'Остановка';
    final service = AccountService(
      client: MockClient((request) async {
        if (request.url.path == '/api/v1/auth/login') {
          return http.Response(
            jsonEncode({'access_token': 'admin-token'}),
            200,
          );
        }
        if (request.url.path == '/api/v1/me') {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'id': 'admin-id',
                'username': 'editor',
                'display_name': 'Администратор',
                'role': 'admin',
              }),
            ),
            200,
          );
        }
        if (request.url.path == '/api/v1/routes' && request.method == 'GET') {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode([
                {
                  'id': 'route-1',
                  'title': routeTitle,
                  'description': 'Описание',
                  'city': 'Ставрополь',
                  'distance_m': 1200,
                  'duration_min': 35,
                  'version': 1,
                  'stops': [
                    {
                      'id': 'stop-1',
                      'sequence_no': 1,
                      'title': stopTitle,
                      'narration_text': 'Рассказ',
                      'latitude': 45.0,
                      'longitude': 41.9,
                      'radius_m': 50,
                    },
                  ],
                },
              ]),
            ),
            200,
          );
        }
        if (request.url.path == '/api/v1/routes/route-1/stops/stop-1' &&
            request.method == 'PATCH') {
          final updates = jsonDecode(request.body) as Map<String, dynamic>;
          stopTitle = updates['title'] as String;
          return http.Response('{}', 200);
        }
        if (request.url.path == '/api/v1/routes/route-1' &&
            request.method == 'PATCH') {
          final updates = jsonDecode(request.body) as Map<String, dynamic>;
          routeTitle = updates['title'] as String;
          return http.Response('{}', 200);
        }
        fail('Unexpected request: ${request.method} ${request.url.path}');
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AccountScreen(onRoutesChanged: () {}, service: service),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Администратор').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'editor');
    await tester.enterText(find.byType(TextField).at(1), 'password');
    await tester.tap(find.text('Войти как администратор'));
    await tester.pumpAndSettle();

    expect(find.text('Старое название'), findsOneWidget);
    final editButton = find.byTooltip('Редактировать маршрут');
    await tester.ensureVisible(editButton);
    await tester.pumpAndSettle();
    await tester.tap(editButton);
    await tester.pumpAndSettle();
    final routeTitleField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(routeTitleField.first, 'Новое название');
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Сохранить'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Новое название'), findsOneWidget);
    expect(find.text('Старое название'), findsNothing);

    final editStopButton = find.byTooltip('Редактировать остановку');
    await tester.ensureVisible(editStopButton);
    await tester.pumpAndSettle();
    await tester.tap(editStopButton);
    await tester.pumpAndSettle();
    final stopFields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(stopFields.at(1), 'Новая остановка');
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Сохранить'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1. Новая остановка'), findsOneWidget);
  });
}
