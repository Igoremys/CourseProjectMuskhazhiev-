import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/sample_routes.dart';
import '../models/guide_route.dart';

class RouteCatalogException implements Exception {
  const RouteCatalogException(this.message);
  final String message;

  @override
  String toString() => message;
}

class RouteCatalogResult {
  const RouteCatalogResult({
    required this.routes,
    required this.loadedFromApi,
  });

  final List<GuideRoute> routes;
  final bool loadedFromApi;
}

class RouteCatalogService {
  RouteCatalogService({http.Client? client})
      : _client = client ?? http.Client();

  static const Duration _timeout = Duration(seconds: 4);
  final http.Client _client;

  static List<String> get baseUrls {
    const configured = String.fromEnvironment('API_BASE_URL');
    if (configured.isNotEmpty) return [configured];
    return const [
      'http://127.0.0.1:8000',
      'http://10.0.2.2:8000',
    ];
  }

  Future<RouteCatalogResult> loadRoutes() async {
    for (final baseUrl in baseUrls) {
      try {
        final response = await _client
            .get(Uri.parse('$baseUrl/api/v1/routes'))
            .timeout(_timeout);
        if (response.statusCode != 200) continue;

        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is! List) continue;

        final apiRoutes = decoded
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
        if (apiRoutes.isEmpty) continue;

        final remoteIds = apiRoutes
            .map((item) => item['id']?.toString())
            .whereType<String>()
            .toSet();

        final routes = sampleRoutes.map((local) {
          final remote = apiRoutes
              .cast<Map<String, dynamic>?>()
              .firstWhere(
                (item) => item?['id']?.toString() == local.id,
                orElse: () => null,
              );
          if (remote == null) return local;
          return mergeRoute(local, remote);
        }).toList();

        for (final remote in apiRoutes) {
          final id = remote['id']?.toString();
          if (id == null ||
              remoteIds.contains(id) &&
                  sampleRoutes.any((route) => route.id == id)) {
            continue;
          }
          routes.add(convertRemoteRoute(remote));
        }

        return RouteCatalogResult(routes: routes, loadedFromApi: true);
      } on Object {
        continue;
      }
    }

    return const RouteCatalogResult(
      routes: sampleRoutes,
      loadedFromApi: false,
    );
  }

  GuideRoute mergeRoute(GuideRoute local, Map<String, dynamic> remote) {
    final remoteStops = remote['stops'];
    var stops = local.stops;
    if (remoteStops is List) {
      final remoteById = <String, Map<String, dynamic>>{};
      for (final item in remoteStops.whereType<Map>()) {
        final stop = Map<String, dynamic>.from(item);
        final id = stop['id']?.toString();
        if (id != null) remoteById[id] = stop;
      }

      stops = local.stops.map((localStop) {
        final remoteStop = remoteById[localStop.id];
        if (remoteStop == null) return localStop;
        final latitude = (remoteStop['latitude'] as num?)?.toDouble();
        final longitude = (remoteStop['longitude'] as num?)?.toDouble();
        final radius = (remoteStop['radius_m'] as num?)?.toInt();
        final narration = remoteStop['narration_text']?.toString();
        return localStop.copyWith(
          latitude: latitude,
          longitude: longitude,
          radiusMeters: radius?.toDouble(),
          description: narration?.isNotEmpty == true
              ? narration
              : localStop.description,
        );
      }).toList();
    }

    final distanceMeters = (remote['distance_m'] as num?)?.toDouble();
    final duration = (remote['duration_min'] as num?)?.toInt();
    return local.copyWith(
      title: remote['title']?.toString(),
      description: remote['description']?.toString(),
      distanceKm: distanceMeters == null ? null : distanceMeters / 1000,
      durationMinutes: duration,
      stops: stops,
    );
  }

  GuideRoute convertRemoteRoute(Map<String, dynamic> remote) {
    final id = remote['id']?.toString() ?? 'remote-route';
    final title = remote['title']?.toString() ?? 'Маршрут';
    final description = remote['description']?.toString() ?? '';
    final distanceMeters = (remote['distance_m'] as num?)?.toDouble() ?? 1000;
    final duration = (remote['duration_min'] as num?)?.toInt() ?? 30;
    final remoteStops = remote['stops'];
    final stops = <GuideStop>[];

    if (remoteStops is List) {
      for (final item in remoteStops.whereType<Map>()) {
        final stop = Map<String, dynamic>.from(item);
        final sequence = (stop['sequence_no'] as num?)?.toInt() ?? stops.length + 1;
        stops.add(
          GuideStop(
            id: stop['id']?.toString() ?? 'stop-$sequence',
            title: stop['title']?.toString() ?? 'Остановка $sequence',
            subtitle: 'Остановка $sequence',
            description: stop['narration_text']?.toString() ?? '',
            latitude: (stop['latitude'] as num?)?.toDouble() ?? 45.043,
            longitude: (stop['longitude'] as num?)?.toDouble() ?? 41.972,
            minutes: 10,
            radiusMeters:
                ((stop['radius_m'] as num?)?.toDouble() ?? 50).toDouble(),
          ),
        );
      }
    }

    return GuideRoute(
      id: id,
      title: title,
      subtitle: 'Маршрут из API',
      description: description,
      distanceKm: distanceMeters / 1000,
      durationMinutes: duration,
      category: 'API',
      colorValue: 0xFF78957C,
      icon: sampleRoutes.first.icon,
      stops: stops,
    );
  }

  void close() => _client.close();
}
