import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../models/guide_route.dart';
import '../services/map_tile_config.dart';
import '../services/map_tile_cache_manager.dart';
import '../services/pedestrian_route_service.dart';
import '../theme/app_theme.dart';

class CachedTileProvider extends TileProvider {
  CachedTileProvider()
    : super(headers: const {'User-Agent': MapTileConfig.userAgent});

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    final url = getTileUrl(coordinates, options);
    return CachedNetworkImageProvider(
      url,
      cacheKey: MapTileConfig.cacheKeyFor(url),
      headers: headers,
      cacheManager: MapTileCacheManager.instance,
    );
  }
}

class RouteMap extends StatefulWidget {
  const RouteMap({
    required this.route,
    this.selectedStopId,
    this.userPosition,
    this.onStopTap,
    super.key,
  });

  final GuideRoute route;
  final String? selectedStopId;
  final Position? userPosition;
  final ValueChanged<GuideStop>? onStopTap;

  @override
  State<RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<RouteMap> {
  final _routeService = PedestrianRouteService();
  PedestrianRoute? _walkingRoute;
  String? _routingError;
  bool _isRouting = true;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _loadWalkingRoute();
  }

  @override
  void didUpdateWidget(covariant RouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.route.id != widget.route.id) {
      _loadWalkingRoute();
    }
  }

  Future<void> _loadWalkingRoute() async {
    final requestId = ++_requestId;
    final route = widget.route;
    if (!route.isWalkingRoute || route.stops.length < 2) {
      setState(() {
        _walkingRoute = null;
        _routingError = null;
        _isRouting = false;
      });
      return;
    }

    setState(() {
      _walkingRoute = null;
      _routingError = null;
      _isRouting = true;
    });
    try {
      final walkingRoute = await _routeService.getRoute(route.stops);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _walkingRoute = walkingRoute;
        _isRouting = false;
      });
    } catch (error, stackTrace) {
      if (!mounted || requestId != _requestId) return;
      debugPrint('Pedestrian route request failed: $error\n$stackTrace');
      setState(() {
        _routingError = error.toString();
        _isRouting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    final center = route.stops.isEmpty
        ? const LatLng(45.043, 41.972)
        : LatLng(route.stops.first.latitude, route.stops.first.longitude);
    final routePoints = route.stops
        .map((stop) => LatLng(stop.latitude, stop.longitude))
        .toList();
    final mapPoints = [
      ...routePoints,
      if (_walkingRoute != null) ..._walkingRoute!.points,
      if (widget.userPosition != null)
        LatLng(widget.userPosition!.latitude, widget.userPosition!.longitude),
    ];
    final markers = <Marker>[
      for (var index = 0; index < route.stops.length; index++)
        Marker(
          point: routePoints[index],
          width: 44,
          height: 44,
          child: _StopMarker(
            number: index + 1,
            selected: route.stops[index].id == widget.selectedStopId,
            onTap: widget.onStopTap == null
                ? null
                : () => widget.onStopTap!(route.stops[index]),
          ),
        ),
      if (widget.userPosition != null)
        Marker(
          point: LatLng(
            widget.userPosition!.latitude,
            widget.userPosition!.longitude,
          ),
          width: 30,
          height: 30,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF3788E5),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
          ),
        ),
    ];

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        children: [
          FlutterMap(
            key: ValueKey(
              '${route.id}-${widget.userPosition?.latitude}-${widget.userPosition?.longitude}',
            ),
            options: MapOptions(
              initialCenter: widget.userPosition == null
                  ? center
                  : LatLng(
                      widget.userPosition!.latitude,
                      widget.userPosition!.longitude,
                    ),
              initialZoom: 15,
              minZoom: 12,
              maxZoom: 18,
              initialCameraFit:
                  widget.userPosition == null && mapPoints.length > 1
                  ? CameraFit.coordinates(
                      coordinates: mapPoints,
                      padding: const EdgeInsets.all(54),
                      maxZoom: 15,
                    )
                  : null,
            ),
            children: [
              TileLayer(
                urlTemplate: MapTileConfig.onlineUrlTemplate,
                userAgentPackageName: 'com.example.audio_guide_ar',
                tileProvider: CachedTileProvider(),
              ),
              if (_walkingRoute != null && _walkingRoute!.points.length > 1)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _walkingRoute!.points,
                      strokeWidth: 5,
                      color: AppColors.green,
                    ),
                  ],
                ),
              MarkerLayer(markers: markers),
            ],
          ),
          Positioned(
            left: 12,
            top: 12,
            right: 12,
            child: Align(
              alignment: Alignment.topLeft,
              child: Tooltip(
                message: _routingError ?? 'Пешеходный маршрут по уличной сети',
                child: Material(
                  color: Colors.white.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    onTap: _routingError == null ? null : _loadWalkingRoute,
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_isRouting)
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.green,
                              ),
                            )
                          else
                            Icon(
                              _routingError != null
                                  ? Icons.refresh_rounded
                                  : route.isWalkingRoute
                                  ? Icons.directions_walk_rounded
                                  : Icons.directions_transit_rounded,
                              size: 16,
                              color: AppColors.green,
                            ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              _routeStatusLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 7,
            bottom: 3,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: Colors.white70,
                borderRadius: BorderRadius.all(Radius.circular(4)),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                child: Text(
                  MapTileConfig.attribution,
                  style: const TextStyle(fontSize: 9, color: AppColors.ink),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String get _routeStatusLabel {
    if (!widget.route.isWalkingRoute) {
      return 'Отдельные поездки · ${widget.route.stops.length} точек';
    }
    if (_isRouting) return 'Прокладываем пеший маршрут…';
    if (_routingError != null) return 'Нет пешего маршрута · повторить';
    final walkingRoute = _walkingRoute;
    if (walkingRoute == null) return 'Пешеходный маршрут';
    return '${walkingRoute.distanceKm.toStringAsFixed(1)} км · пешком';
  }
}

class _StopMarker extends StatelessWidget {
  const _StopMarker({
    required this.number,
    required this.selected,
    required this.onTap,
  });

  final int number;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: selected ? 40 : 34,
        height: selected ? 40 : 34,
        decoration: BoxDecoration(
          color: selected ? AppColors.orange : AppColors.green,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          '$number',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
