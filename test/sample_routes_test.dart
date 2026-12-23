import 'package:flutter_test/flutter_test.dart';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:audio_guide_ar/data/sample_routes.dart';
import 'package:audio_guide_ar/services/narration_settings.dart';
import 'package:audio_guide_ar/services/pedestrian_route_service.dart';
import 'package:audio_guide_ar/services/offline_map_service.dart';
import 'package:audio_guide_ar/services/route_catalog_service.dart';
import 'package:audio_guide_ar/models/guide_route.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('sample routes have unique ids and valid stop coordinates', () {
    final routeIds = sampleRoutes.map((route) => route.id).toSet();
    expect(routeIds.length, sampleRoutes.length);

    for (final route in sampleRoutes) {
      expect(route.distanceKm, greaterThan(0));
      expect(route.stops, isNotEmpty);
      expect(
        route.stops.map((stop) => stop.id).toSet().length,
        route.stops.length,
      );
      expect(route.sourceUrl, contains('tourister.ru'));
      for (final stop in route.stops) {
        expect(stop.latitude, inInclusiveRange(-90, 90));
        expect(stop.longitude, inInclusiveRange(-180, 180));
      }
    }
  });

  test(
    'the central walk follows the article from the station to the cathedral',
    () {
      final centralRoute = sampleRoutes.first;
      expect(centralRoute.stops.first.id, 'railway-station');
      expect(centralRoute.stops.first.latitude, closeTo(45.0554891, 0.000001));
      expect(centralRoute.stops.first.longitude, closeTo(42.0000896, 0.000001));
      expect(centralRoute.stops[2].id, 'tiflis-gates');
      expect(centralRoute.stops[6].id, 'soldier-square');
      expect(
        centralRoute.stops[centralRoute.stops.length - 2].id,
        'andrew-cathedral',
      );
      expect(centralRoute.stops.last.id, 'komsomol-pond');
      expect(centralRoute.stops.last.latitude, closeTo(45.0500186, 0.000001));
      expect(centralRoute.stops.last.longitude, closeTo(41.9551631, 0.000001));
    },
  );

  test('the nature itinerary warns that distant points require transport', () {
    final natureRoute = sampleRoutes.last;
    expect(natureRoute.travelNote, contains('транспорте'));
    expect(natureRoute.isWalkingRoute, isFalse);
    expect(
      natureRoute.stops.any((stop) => stop.id == 'tatar-hillfort'),
      isTrue,
    );
    expect(
      natureRoute.stops.any((stop) => stop.id == 'sengileevskoye-reservoir'),
      isTrue,
    );
  });

  test('speech voice parsing keeps the selected Russian voice metadata', () {
    final voice = SpeechVoice.tryParse({
      'name': 'Russian Enhanced',
      'locale': 'ru-RU',
      'quality': 'enhanced',
      'identifier': 'ru-enhanced',
      'network_required': '0',
    });

    expect(voice, isNotNull);
    expect(voice!.key, 'ru-enhanced');
    expect(voice.qualityLabel, 'Высокое качество');
    expect(voice.toPluginMap(), {
      'name': 'Russian Enhanced',
      'locale': 'ru-RU',
      'identifier': 'ru-enhanced',
    });
  });

  test('speech voice parsing recognizes Android quality metadata', () {
    final voice = SpeechVoice.tryParse({
      'name': 'Russian Premium',
      'locale': 'ru-RU',
      'quality': 500,
      'network_required': false,
    });

    expect(voice, isNotNull);
    expect(voice!.qualityLabel, 'Высокое качество');
    expect(voice.networkRequired, isFalse);
  });

  test(
    'speech rate uses a browser-friendly default and preserves native rates',
    () {
      expect(normalizeSpeechRate(0.44, isWeb: true), 0.9);
      expect(normalizeSpeechRate(null, isWeb: true), 0.9);
      expect(normalizeSpeechRate(0.44, isWeb: false), 0.44);
      expect(normalizeSpeechRate(0.9, isWeb: false), 0.6);
    },
  );

  test('pedestrian routing decodes GeoJSON coordinates in latitude-longitude order', () {
    final route = PedestrianRouteService.decodeResponse(
      '{"code":"Ok","routes":[{"distance":1250,'
      '"geometry":{"type":"LineString","coordinates":'
      '[[41.1,45.1],[41.2,45.2],[41.3,45.3]]}}]}',
    );

    expect(route.distanceKm, 1.25);
    expect(route.points, const [
      LatLng(45.1, 41.1),
      LatLng(45.2, 41.2),
      LatLng(45.3, 41.3),
    ]);
  });

  test('pedestrian routing reports when a waypoint cannot be routed', () {
    expect(
      () => PedestrianRouteService.decodeResponse('{"code":"NoSegment"}'),
      throwsA(isA<PedestrianRoutingException>()),
    );
  });

  test(
    'offline map preparation returns zero for a route without stops',
    () async {
      const route = GuideRoute(
        id: 'empty',
        title: 'Empty',
        subtitle: 'Test route',
        description: 'Test',
        distanceKm: 1,
        durationMinutes: 10,
        category: 'Test',
        colorValue: 0xFF37886F,
        icon: Icons.route,
        stops: [],
      );

      final downloaded = await OfflineMapService().downloadRoute(route: route);
      expect(downloaded, 0);
    },
  );

  test('API route catalog merges remote metadata with local route content', () {
    final service = RouteCatalogService();
    addTearDown(service.close);
    final local = sampleRoutes.first;
    final merged = service.mergeRoute(local, {
      'id': local.id,
      'title': 'Маршрут из API',
      'description': 'Описание из серверного каталога',
      'distance_m': 6500,
      'duration_min': 210,
      'stops': [
        {
          'id': 'railway-station',
          'latitude': 45.0555,
          'longitude': 41.999,
          'radius_m': 75,
          'narration_text': 'Серверный текст остановки',
        },
      ],
    });

    expect(merged.title, 'Маршрут из API');
    expect(merged.description, 'Описание из серверного каталога');
    expect(merged.distanceKm, 6.5);
    expect(merged.durationMinutes, 210);
    expect(merged.stops.length, local.stops.length);
    expect(merged.stops.first.latitude, closeTo(45.0555, 0.000001));
    expect(merged.stops.first.radiusMeters, 75);
    expect(merged.stops.first.description, 'Серверный текст остановки');
  });

  test(
    'API route catalog does not restore routes deleted on the server',
    () async {
      final service = RouteCatalogService(
        client: MockClient((_) async => http.Response('[]', 200)),
      );
      addTearDown(service.close);

      final result = await service.loadRoutes();

      expect(result.loadedFromApi, isTrue);
      expect(result.routes, isEmpty);
    },
  );
}
