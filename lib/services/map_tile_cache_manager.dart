import 'package:flutter_cache_manager/flutter_cache_manager.dart';

class MapTileCacheManager {
  static final BaseCacheManager instance = CacheManager(
    Config(
      'audioGuideMapTiles',
      stalePeriod: const Duration(days: 365),
      maxNrOfCacheObjects: 2000,
    ),
  );
}
