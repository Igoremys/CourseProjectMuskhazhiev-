import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../models/guide_route.dart';

class PedestrianRoute {
  const PedestrianRoute({
    required this.points,
    required this.distanceKm,
  });

  final List<LatLng> points;
  final double distanceKm;
}

class PedestrianRoutingException implements Exception {
  const PedestrianRoutingException(this.message);

  final String message;

  @override
  String toString() => message;
}

class PedestrianRouteService {
  static final Map<String, Future<PedestrianRoute>> _cache = {};

  Future<PedestrianRoute> getRoute(List<GuideStop> stops) async {
    if (stops.length < 2) {
      throw ArgumentError.value(stops.length, 'stops', 'At least two stops are required.');
    }

    final key = stops
        .map((stop) => '${stop.longitude},${stop.latitude}')
        .join(';');
    final request = _cache.putIfAbsent(key, () => _fetchRoute(stops));
    try {
      return await request;
    } catch (_) {
      if (identical(_cache[key], request)) {
        _cache.remove(key);
      }
      rethrow;
    }
  }

  Future<PedestrianRoute> _fetchRoute(List<GuideStop> stops) async {
    final coordinates = stops
        .map((stop) => '${stop.longitude},${stop.latitude}')
        .join(';');
    final uri = Uri.https(
      'routing.openstreetmap.de',
      '/routed-foot/route/v1/driving/$coordinates',
      const {
        'overview': 'full',
        'geometries': 'geojson',
        'steps': 'false',
      },
    );
    final response = await http
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw PedestrianRoutingException(
        'Сервис пешей маршрутизации ответил с кодом ${response.statusCode}.',
      );
    }
    return decodeResponse(response.body);
  }

  static PedestrianRoute decodeResponse(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Ответ сервиса маршрутизации имеет неверный формат.');
    }

    final code = decoded['code'];
    if (code != 'Ok') {
      final message = switch (code) {
        'NoRoute' => 'Не удалось найти пеший путь между всеми остановками.',
        'NoSegment' => 'Одна из остановок не привязана к пешеходной сети.',
        'TooBig' => 'Слишком много остановок для построения маршрута.',
        _ => 'Сервис не смог построить пеший маршрут.',
      };
      throw PedestrianRoutingException(message);
    }

    final routes = decoded['routes'];
    if (routes is! List || routes.isEmpty || routes.first is! Map<String, dynamic>) {
      throw const FormatException('В ответе сервиса нет маршрута.');
    }

    final route = routes.first as Map<String, dynamic>;
    final distanceMeters = route['distance'];
    final geometry = route['geometry'];
    if (distanceMeters is! num || geometry is! Map<String, dynamic>) {
      throw const FormatException('В ответе сервиса отсутствуют длина или геометрия.');
    }
    final coordinates = geometry['coordinates'];
    if (coordinates is! List) {
      throw const FormatException('В ответе сервиса отсутствуют точки маршрута.');
    }

    final points = <LatLng>[];
    for (final coordinate in coordinates) {
      if (coordinate is! List ||
          coordinate.length < 2 ||
          coordinate[0] is! num ||
          coordinate[1] is! num) {
        throw const FormatException('В ответе есть некорректная точка маршрута.');
      }
      final longitude = (coordinate[0] as num).toDouble();
      final latitude = (coordinate[1] as num).toDouble();
      if (!longitude.isFinite ||
          !latitude.isFinite ||
          longitude < -180 ||
          longitude > 180 ||
          latitude < -90 ||
          latitude > 90) {
        throw const FormatException('В ответе есть координаты за пределами карты.');
      }
      points.add(LatLng(latitude, longitude));
    }

    if (points.length < 2 || !distanceMeters.isFinite || distanceMeters <= 0) {
      throw const FormatException('Сервис вернул пустой или нулевой маршрут.');
    }

    return PedestrianRoute(
      points: List.unmodifiable(points),
      distanceKm: distanceMeters.toDouble() / 1000,
    );
  }
}
