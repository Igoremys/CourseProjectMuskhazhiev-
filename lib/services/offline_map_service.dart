import 'dart:math' as math;

import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import '../models/guide_route.dart';

class OfflineMapService {
  static const _tileUrl = 'https://tile.openstreetmap.org';
  BaseCacheManager? _cacheManager;

  OfflineMapService({this._cacheManager});

  BaseCacheManager get _activeCacheManager =>
      _cacheManager ??= DefaultCacheManager();

  Future<int> downloadRoute({
    required GuideRoute route,
    List<int> zoomLevels = const [12, 13, 14, 15],
    int maxTiles = 700,
  }) async {
    if (route.stops.isEmpty) return 0;

    var minLatitude = route.stops.first.latitude;
    var maxLatitude = route.stops.first.latitude;
    var minLongitude = route.stops.first.longitude;
    var maxLongitude = route.stops.first.longitude;

    for (final stop in route.stops) {
      minLatitude = math.min(minLatitude, stop.latitude);
      maxLatitude = math.max(maxLatitude, stop.latitude);
      minLongitude = math.min(minLongitude, stop.longitude);
      maxLongitude = math.max(maxLongitude, stop.longitude);
    }

    var downloaded = 0;
    for (final zoom in zoomLevels) {
      final first = _latLngToTile(
        latitude: maxLatitude,
        longitude: minLongitude,
        zoom: zoom,
      );
      final last = _latLngToTile(
        latitude: minLatitude,
        longitude: maxLongitude,
        zoom: zoom,
      );
      final minX = math.min(first.x, last.x);
      final maxX = math.max(first.x, last.x);
      final minY = math.min(first.y, last.y);
      final maxY = math.max(first.y, last.y);

      for (var x = minX - 1; x <= maxX + 1; x++) {
        for (var y = minY - 1; y <= maxY + 1; y++) {
          if (downloaded >= maxTiles) return downloaded;
          if (x < 0 || y < 0) continue;
          final maxIndex = (1 << zoom) - 1;
          if (x > maxIndex || y > maxIndex) continue;

          final url = '$_tileUrl/$zoom/$x/$y.png';
          try {
            await _activeCacheManager.downloadFile(
              url,
              key: 'osm_$zoom-$x-$y',
              authHeaders: const {'User-Agent': 'com.example.audio_guide_ar'},
            );
            downloaded++;
          } catch (_) {
            // Keep the remaining route tiles usable and report the successful count.
          }
        }
      }
    }
    return downloaded;
  }

  _TileCoordinate _latLngToTile({
    required double latitude,
    required double longitude,
    required int zoom,
  }) {
    final scale = 1 << zoom;
    final x = ((longitude + 180) / 360 * scale).floor();
    final sinLatitude =
        math.sin(latitude * math.pi / 180).clamp(-1.0, 1.0).toDouble();
    final y = ((1 -
                math.log((1 + sinLatitude) / (1 - sinLatitude)) /
                    (4 * math.pi)) *
            scale)
        .floor();
    return _TileCoordinate(x, y);
  }
}

class _TileCoordinate {
  const _TileCoordinate(this.x, this.y);

  final int x;
  final int y;
}
