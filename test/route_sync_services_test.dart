import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:audio_guide_ar/services/route_offline_content_service.dart';
import 'package:audio_guide_ar/services/route_progress_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'progress is kept locally when the API rejects an offline update',
    () async {
      SharedPreferences.setMockInitialValues({});
      final service = RouteProgressStore(
        client: MockClient((_) async => http.Response('unavailable', 503)),
        baseUrls: ['http://127.0.0.1:8000'],
      );

      final synced = await service.setStopCompleted(
        'test-route',
        'stop-1',
        true,
      );
      final preferences = await SharedPreferences.getInstance();

      expect(synced, isFalse);
      expect(preferences.getStringList('completed_stops_test-route'), [
        'stop-1',
      ]);
      expect(preferences.getString('progress_device_id'), hasLength(32));
      service.close();
    },
  );

  test('progress sync falls back to the next configured API host', () async {
    SharedPreferences.setMockInitialValues({});
    final requests = <Uri>[];
    final service = RouteProgressStore(
      baseUrls: ['http://offline:8000', 'http://available:8000'],
      client: MockClient((request) async {
        requests.add(request.url);
        if (request.url.host == 'offline') {
          throw const SocketException('Host unavailable');
        }
        return http.Response('{}', 200);
      }),
    );

    final synced = await service.setStopCompleted('route-1', 'stop-1', true);

    expect(synced, isTrue);
    expect(requests.map((uri) => uri.host), ['offline', 'available']);
    service.close();
  });

  test('newer server progress is restored to local storage', () async {
    SharedPreferences.setMockInitialValues({'progress_device_id': 'device-1'});
    final service = RouteProgressStore(
      baseUrls: ['http://available:8000'],
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.queryParameters['device_id'], 'device-1');
        expect(request.url.queryParameters['route_id'], 'route-1');
        return http.Response(
          jsonEncode({
            'device_id': 'device-1',
            'route_id': 'route-1',
            'completed_stop_ids': ['stop-2', 'stop-1'],
            'last_stop_id': 'stop-2',
            'updated_at': '2026-12-14T18:00:00Z',
          }),
          200,
        );
      }),
    );

    final completed = await service.loadCompletedStops('route-1');
    final preferences = await SharedPreferences.getInstance();

    expect(completed, {'stop-1', 'stop-2'});
    expect(preferences.getStringList('completed_stops_route-1'), [
      'stop-2',
      'stop-1',
    ]);
    service.close();
  });

  test(
    'manifest media is downloaded, verified, and indexed for offline use',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'route-media-test',
      );
      final bytes = <int>[1, 2, 3, 4];
      final digest = sha256.convert(bytes).toString();
      final service = RouteOfflineContentService(
        baseUrls: ['http://127.0.0.1:8000'],
        supportDirectoryProvider: () async => directory,
        client: MockClient((request) async {
          if (request.url.path.endsWith('/manifest')) {
            return http.Response(
              jsonEncode({
                'route_id': 'route-1',
                'version': 1,
                'total_bytes': bytes.length,
                'files': [
                  {
                    'stop_id': 'stop-1',
                    'kind': 'audio',
                    'url': 'http://127.0.0.1:8000/api/v1/media/media-1',
                    'size_bytes': bytes.length,
                    'sha256': digest,
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response.bytes(bytes, 200);
        }),
      );

      final result = await service.downloadRoute('route-1');
      final cached = await service.cachedAssets('route-1');

      expect(result.assets, hasLength(1));
      expect(result.totalBytes, bytes.length);
      expect(await result.assets.single.file.readAsBytes(), bytes);
      expect(cached.single.sha256, digest);
      service.close();
      await directory.delete(recursive: true);
    },
  );
}
