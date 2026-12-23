import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:audio_guide_ar/services/account_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('registration stores its token and restores the user profile', () async {
    final requests = <http.Request>[];
    final service = AccountService(
      client: MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/api/v1/auth/register') {
          expect(jsonDecode(request.body), {
            'display_name': 'Alex Tourist',
            'username': 'alex.tourist',
            'password': 'secure-user-password',
          });
          return http.Response(jsonEncode({'access_token': 'user-token'}), 201);
        }
        if (request.url.path == '/api/v1/me') {
          expect(request.headers['authorization'], 'Bearer user-token');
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
    addTearDown(service.close);

    final profile = await service.registerUser(
      displayName: 'Alex Tourist',
      username: 'alex.tourist',
      password: 'secure-user-password',
    );

    expect(profile['role'], 'user');
    expect(service.token, 'user-token');
    expect(requests.map((request) => request.url.path), [
      '/api/v1/auth/register',
      '/api/v1/me',
    ]);

    expect(await service.restoreSession(), profile);
    await service.signOut();
    expect(await service.restoreSession(), isNull);
  });

  test('route and stop edits use their protected patch endpoints', () async {
    SharedPreferences.setMockInitialValues({
      'audio_guide_access_token': 'admin-token',
    });
    final requests = <http.Request>[];
    final service = AccountService(
      client: MockClient((request) async {
        requests.add(request);
        return http.Response('{}', 200);
      }),
    );
    addTearDown(service.close);
    await service.restoreSession();
    requests.clear();

    await service.updateRoute('route-1', {'title': 'Updated'});
    await service.updateStop('route-1', 'stop-1', {'title': 'New stop'});

    expect(requests.map((request) => '${request.method} ${request.url.path}'), [
      'PATCH /api/v1/routes/route-1',
      'PATCH /api/v1/routes/route-1/stops/stop-1',
    ]);
    expect(requests.map((request) => request.headers['authorization']), [
      'Bearer admin-token',
      'Bearer admin-token',
    ]);
  });
}
