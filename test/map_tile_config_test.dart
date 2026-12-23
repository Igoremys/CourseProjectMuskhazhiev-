import 'package:flutter_test/flutter_test.dart';
import 'package:audio_guide_ar/services/map_tile_config.dart';

void main() {
  test('tile cache keys are versioned separately from raw tile URLs', () {
    const url = 'https://tile.openstreetmap.org/15/20206/11780.png';

    expect(MapTileConfig.cacheKeyFor(url), isNot(url));
    expect(MapTileConfig.cacheKeyFor(url), endsWith(url));
  });

  test(
    'public OpenStreetMap tile server is not eligible for bulk downloads',
    () {
      expect(
        MapTileConfig.offlineTemplateFor(
          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          attribution: '© OpenStreetMap contributors',
        ),
        isNull,
      );
      expect(
        MapTileConfig.offlineTemplateFor(
          'https://a.tile.openstreetmap.org/{z}/{x}/{y}.png',
          attribution: '© OpenStreetMap contributors',
        ),
        isNull,
      );
    },
  );

  test(
    'offline downloads require HTTPS, tile placeholders, and attribution',
    () {
      expect(
        MapTileConfig.offlineTemplateFor(
          'http://tiles.example.com/{z}/{x}/{y}.png',
          attribution: '© Example Maps',
        ),
        isNull,
      );
      expect(
        MapTileConfig.offlineTemplateFor(
          'https://tiles.example.com/{z}/{x}.png',
          attribution: '© Example Maps',
        ),
        isNull,
      );
      expect(
        MapTileConfig.offlineTemplateFor(
          'https://tiles.example.com/{z}/{x}/{y}.png',
          attribution: '',
        ),
        isNull,
      );
    },
  );

  test(
    'private HTTP tile servers are allowed but public HTTP hosts are not',
    () {
      const attribution = '© OpenStreetMap contributors';
      expect(
        MapTileConfig.offlineTemplateFor(
          'http://10.0.2.2:8081/tile/{z}/{x}/{y}.png',
          attribution: attribution,
        ),
        'http://10.0.2.2:8081/tile/{z}/{x}/{y}.png',
      );
      expect(
        MapTileConfig.offlineTemplateFor(
          'http://192.168.1.20:8081/tile/{z}/{x}/{y}.png',
          attribution: attribution,
        ),
        'http://192.168.1.20:8081/tile/{z}/{x}/{y}.png',
      );
      expect(
        MapTileConfig.offlineTemplateFor(
          'http://tiles.example.com/{z}/{x}/{y}.png',
          attribution: attribution,
        ),
        isNull,
      );
    },
  );

  test('licensed provider configuration can enable offline tile downloads', () {
    const template = 'https://tiles.example.com/{z}/{x}/{y}.png';
    expect(
      MapTileConfig.offlineTemplateFor(template, attribution: '© Example Maps'),
      template,
    );
  });
}
