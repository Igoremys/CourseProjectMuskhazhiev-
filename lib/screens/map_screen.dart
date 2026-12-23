import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';

import '../data/sample_routes.dart';
import '../models/guide_route.dart';
import '../navigation/app_page_route.dart';
import '../services/geofence_service.dart';
import '../services/location_service.dart';
import '../services/map_tile_config.dart';
import '../services/offline_map_service.dart';
import '../theme/app_theme.dart';
import '../widgets/route_map.dart';
import 'route_detail_screen.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({
    required this.routes,
    required this.savedRouteIds,
    required this.onToggleSaved,
    super.key,
  });

  final List<GuideRoute> routes;
  final Set<String> savedRouteIds;
  final Future<bool> Function(GuideRoute route) onToggleSaved;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final _locationService = LocationService();
  final _offlineMapService = OfflineMapService();
  late GuideRoute _selectedRoute;
  Position? _position;
  bool _isLocating = false;
  bool _isCachingMap = false;
  String? _locationError;
  String? _offlineMapStatus;
  GuideStop? _selectedStop;
  final Set<String> _notifiedStopKeys = <String>{};

  @override
  void initState() {
    super.initState();
    _selectedRoute = widget.routes.isEmpty
        ? sampleRoutes.first
        : widget.routes.first;
  }

  @override
  void didUpdateWidget(covariant MapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.routes.isEmpty) {
      _selectedRoute = sampleRoutes.first;
    } else if (!widget.routes.any((route) => route.id == _selectedRoute.id)) {
      _selectedRoute = widget.routes.first;
    }
  }

  Future<void> _locateMe() async {
    setState(() {
      _isLocating = true;
      _locationError = null;
    });
    try {
      final position = await _locationService.currentPosition();
      if (!mounted) return;
      GuideStop? nearbyStop;
      for (final stop in _selectedRoute.stops) {
        final key = '${_selectedRoute.id}:${stop.id}';
        final distance = Geolocator.distanceBetween(
          position.latitude,
          position.longitude,
          stop.latitude,
          stop.longitude,
        );
        if (shouldNotifyStop(
          distanceMeters: distance,
          horizontalAccuracyMeters: position.accuracy,
          radiusMeters: stop.radiusMeters,
          alreadyNotified: _notifiedStopKeys.contains(key),
        )) {
          nearbyStop = stop;
          break;
        }
      }
      setState(() {
        _position = position;
        if (nearbyStop != null) {
          _selectedStop = nearbyStop;
          _notifiedStopKeys.add('${_selectedRoute.id}:${nearbyStop.id}');
        }
      });
      if (nearbyStop != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Вы рядом: ${nearbyStop.title}'),
            action: SnackBarAction(label: 'ПОНЯТНО', onPressed: () {}),
          ),
        );
      }
    } on LocationServiceException catch (error) {
      if (mounted) setState(() => _locationError = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _locationError =
              'Не удалось получить координаты. Попробуйте ещё раз.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<void> _downloadOfflineMap() async {
    setState(() {
      _isCachingMap = true;
      _offlineMapStatus = null;
    });
    try {
      final downloaded = await _offlineMapService.downloadRoute(
        route: _selectedRoute,
      );
      if (!mounted) return;
      setState(() {
        _offlineMapStatus = 'Кэшировано тайлов маршрута: $downloaded';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _offlineMapStatus =
            'Не удалось подготовить офлайн-карту. Повторите загрузку.';
      });
    } finally {
      if (mounted) setState(() => _isCachingMap = false);
    }
  }

  void _openRoute() {
    Navigator.of(context).push(
      appPageRoute<void>(
        (_) => RouteDetailScreen(
          route: _selectedRoute,
          isSaved: widget.savedRouteIds.contains(_selectedRoute.id),
          onToggleSaved: () => widget.onToggleSaved(_selectedRoute),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.routes.isEmpty) {
      return const SafeArea(
        child: Center(
          child: Text(
            'Карта появится, когда будут добавлены маршруты.',
            style: TextStyle(color: AppColors.muted),
          ),
        ),
      );
    }
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 19, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Карта маршрута',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Остановки и ваше местоположение',
                  style: TextStyle(color: AppColors.muted, fontSize: 13),
                ),
                const SizedBox(height: 15),
                DropdownButtonFormField<GuideRoute>(
                  initialValue: _selectedRoute,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 4,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  items: widget.routes
                      .map(
                        (route) => DropdownMenuItem(
                          value: route,
                          child: Text(
                            route.title,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (route) {
                    if (route == null) return;
                    setState(() {
                      _selectedRoute = route;
                      _selectedStop = null;
                      _notifiedStopKeys.clear();
                    });
                  },
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed:
                          _isCachingMap ||
                              !MapTileConfig.supportsOfflineDownloads
                          ? null
                          : _downloadOfflineMap,
                      icon: _isCachingMap
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.download_for_offline_rounded),
                      label: Text(
                        _isCachingMap
                            ? 'Кэширование...'
                            : MapTileConfig.supportsOfflineDownloads
                            ? 'Скачать карту офлайн'
                            : 'Офлайн-карта не настроена',
                      ),
                    ),
                    if (_offlineMapStatus != null)
                      Text(
                        _offlineMapStatus!,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: RouteMap(
                    route: _selectedRoute,
                    selectedStopId: _selectedStop?.id,
                    userPosition: _position,
                    onStopTap: (stop) => setState(() => _selectedStop = stop),
                  ),
                ),
                const SizedBox(height: 13),
                if (_locationError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _locationError!,
                      style: const TextStyle(
                        color: Color(0xFFB63D32),
                        fontSize: 12,
                      ),
                    ),
                  ),
                if (_selectedStop != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 9),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.place_rounded, color: AppColors.green),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _selectedStop!.title,
                                style: const TextStyle(
                                  color: AppColors.ink,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                _selectedStop!.subtitle,
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isLocating ? null : _locateMe,
                        icon: _isLocating
                            ? const SizedBox(
                                width: 17,
                                height: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.my_location_rounded, size: 18),
                        label: Text(
                          _position == null ? 'Моё место' : 'Обновить позицию',
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.greenDark,
                          minimumSize: const Size.fromHeight(48),
                          side: const BorderSide(color: AppColors.line),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _openRoute,
                        icon: const Icon(Icons.headphones_rounded, size: 18),
                        label: const Text('Маршрут'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.green,
                          minimumSize: const Size.fromHeight(48),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
