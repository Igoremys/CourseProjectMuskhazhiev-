import 'dart:async';
import 'dart:math' as math;

import 'package:ar_flutter_plugin_plus/ar_flutter_plugin_plus.dart';
import 'package:ar_flutter_plugin_plus/datatypes/config_planedetection.dart';
import 'package:ar_flutter_plugin_plus/datatypes/hittest_result_types.dart';
import 'package:ar_flutter_plugin_plus/datatypes/node_types.dart';
import 'package:ar_flutter_plugin_plus/managers/ar_anchor_manager.dart';
import 'package:ar_flutter_plugin_plus/managers/ar_object_manager.dart';
import 'package:ar_flutter_plugin_plus/managers/ar_session_manager.dart';
import 'package:ar_flutter_plugin_plus/models/ar_anchor.dart';
import 'package:ar_flutter_plugin_plus/models/ar_hittest_result.dart';
import 'package:ar_flutter_plugin_plus/models/ar_node.dart';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';
import 'package:vector_math/vector_math_64.dart' hide Colors;

import '../models/guide_route.dart';
import '../services/location_service.dart';
import '../theme/app_theme.dart';

class ArScreen extends StatefulWidget {
  const ArScreen({
    required this.route,
    required this.stop,
    super.key,
  });

  final GuideRoute route;
  final GuideStop stop;

  @override
  State<ArScreen> createState() => _ArScreenState();
}

class _ArScreenState extends State<ArScreen> {
  final _locationService = LocationService();
  CameraController? _cameraController;
  StreamSubscription<CompassEvent>? _compassSubscription;
  ARSessionManager? _arSessionManager;
  ARObjectManager? _arObjectManager;
  ARAnchorManager? _arAnchorManager;
  final List<ARAnchor> _anchors = [];
  final List<ARNode> _nodes = [];
  Position? _position;
  double? _heading;
  String? _cameraError;
  bool _isStarting = true;
  bool _isLocating = false;
  bool _isAddingMarker = false;
  String? _arStatus;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      _startCamera();
    } else {
      _isStarting = false;
    }
    _compassSubscription = FlutterCompass.events?.listen((event) {
      if (mounted && event.heading != null) {
        setState(() => _heading = event.heading);
      }
    });
  }

  Future<void> _startCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw CameraException('no-camera', 'Камера не найдена.');
      }
      final controller = CameraController(
        cameras.first,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _cameraController = controller;
        _isStarting = false;
      });
    } on CameraException catch (error) {
      if (!mounted) return;
      setState(() {
        _cameraError = _cameraMessage(error);
        _isStarting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _cameraError = 'Не удалось запустить камеру. Проверьте разрешение в настройках.';
        _isStarting = false;
      });
    }
  }

  String _cameraMessage(CameraException error) {
    if (error.code == 'CameraAccessDenied' || error.code == 'cameraPermission') {
      return 'Разрешите доступ к камере, чтобы открыть AR-подсказку.';
    }
    return 'Камера недоступна на этом устройстве.';
  }

  Future<void> _updateLocation() async {
    setState(() => _isLocating = true);
    try {
      final position = await _locationService.currentPosition();
      if (mounted) setState(() => _position = position);
    } on LocationServiceException catch (error) {
      if (mounted) _showMessage(error.message);
    } catch (_) {
      if (mounted) _showMessage('Не удалось определить ваше местоположение.');
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  double? get _bearing {
    final position = _position;
    if (position == null) return null;
    return Geolocator.bearingBetween(
      position.latitude,
      position.longitude,
      widget.stop.latitude,
      widget.stop.longitude,
    );
  }

  double? get _relativeBearing {
    final bearing = _bearing;
    final heading = _heading;
    if (bearing == null || heading == null) return null;
    var angle = (bearing - heading) % 360;
    if (angle < 0) angle += 360;
    return angle;
  }

  double? get _distanceMeters {
    final position = _position;
    if (position == null) return null;
    return Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      widget.stop.latitude,
      widget.stop.longitude,
    );
  }

  @override
  void dispose() {
    _compassSubscription?.cancel();
    _cameraController?.dispose();
    _arSessionManager?.dispose();
    super.dispose();
  }

  void _onARViewCreated(
    ARSessionManager sessionManager,
    ARObjectManager objectManager,
    ARAnchorManager anchorManager,
    dynamic locationManager,
  ) {
    _arSessionManager = sessionManager;
    _arObjectManager = objectManager;
    _arAnchorManager = anchorManager;
    sessionManager.onInitialize(
      showAnimatedGuide: true,
      autoHideCoachingOverlay: false,
      showFeaturePoints: false,
      showPlanes: true,
      showWorldOrigin: false,
    );
    objectManager.onInitialize();
    sessionManager.onTrackingStateChanged = (state, reason) {
      if (!mounted) return;
      setState(() {
        _arStatus = state == 'NORMAL'
            ? 'Поверхность найдена. Коснитесь плоскости для размещения метки.'
            : 'Двигайте устройство для определения поверхности.';
      });
    };
    sessionManager.onPlaneOrPointTap = _onPlaneOrPointTap;
  }

  Future<void> _onPlaneOrPointTap(
    List<ARHitTestResult> hitTestResults,
  ) async {
    if (_isAddingMarker) return;

    ARHitTestResult? planeHit;
    for (final hit in hitTestResults) {
      if (hit.type == ARHitTestResultType.plane) {
        planeHit = hit;
        break;
      }
    }
    if (planeHit == null) {
      _arSessionManager?.onError(
        'Нет плоскости для размещения метки. Медленно перемещайте устройство.',
      );
      return;
    }

    setState(() {
      _isAddingMarker = true;
      _arStatus = 'Размещаем метку остановки…';
    });

    try {
      final anchor = ARPlaneAnchor(transformation: planeHit.worldTransform);
      final didAddAnchor = await _arAnchorManager?.addAnchor(anchor) ?? false;
      if (!didAddAnchor) {
        throw Exception('Не удалось создать AR-якорь.');
      }

      final node = ARNode(
        type: NodeType.localGLTF2,
        uri: 'assets/models/stop_marker.gltf',
        position: Vector3(0, 0.08, 0),
        scale: Vector3(0.08, 0.08, 0.08),
      );
      final didAddNode = await _arObjectManager?.addNode(
            node,
            planeAnchor: anchor,
          ) ??
          false;
      if (!didAddNode) {
        await _arAnchorManager?.removeAnchor(anchor);
        throw Exception('Не удалось разместить 3D-модель.');
      }

      _anchors.add(anchor);
      _nodes.add(node);
      if (mounted) {
        setState(() {
          _isAddingMarker = false;
          _arStatus = 'Метка остановки размещена.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _isAddingMarker = false;
          _arStatus = 'Не удалось разместить метку. Повторите попытку.';
        });
      }
      _arSessionManager?.onError(error.toString());
    }
  }

  Future<void> _removeMarkers() async {
    for (final node in _nodes) {
      await _arObjectManager?.removeNode(node);
    }
    for (final anchor in _anchors) {
      await _arAnchorManager?.removeAnchor(anchor);
    }
    _nodes.clear();
    _anchors.clear();
    if (mounted) {
      setState(() => _arStatus = 'Метки остановок удалены.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final camera = _cameraController;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (!kIsWeb)
            ARView(
              onARViewCreated: _onARViewCreated,
              planeDetectionConfig: PlaneDetectionConfig.horizontalAndVertical,
            )
          else if (camera != null && camera.value.isInitialized)
            CameraPreview(camera)
          else
            const ColoredBox(color: Color(0xFF26332D)),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.48),
                  Colors.transparent,
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.76),
                ],
                stops: const [0, 0.25, 0.5, 1],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 18, 0),
                  child: Row(
                    children: [
                      IconButton.filled(
                        onPressed: () => Navigator.of(context).pop(),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black.withValues(alpha: 0.35),
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.close_rounded),
                      ),
                      const SizedBox(width: 7),
                      const Expanded(
                        child: Text(
                          'AR-ПОДСКАЗКА',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            letterSpacing: 1,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const Icon(Icons.explore_rounded, color: Colors.white70),
                    ],
                  ),
                ),
                const Spacer(),
                if (kIsWeb && camera == null)
                  _CameraStatus(
                    isStarting: _isStarting,
                    message: _cameraError,
                  ),
                if (kIsWeb && camera != null)
                  _DirectionMarker(angle: _relativeBearing),
                if (!kIsWeb)
                  _ArStatusCard(
                    status: _arStatus,
                    isAddingMarker: _isAddingMarker,
                    hasMarkers: _nodes.isNotEmpty,
                    onRemove: _removeMarkers,
                  ),
                const Spacer(),
                _StopInfoPanel(
                  route: widget.route,
                  stop: widget.stop,
                  distanceMeters: _distanceMeters,
                  headingAvailable: _heading != null,
                  isLocating: _isLocating,
                  onLocate: _updateLocation,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ArStatusCard extends StatelessWidget {
  const _ArStatusCard({
    required this.status,
    required this.isAddingMarker,
    required this.hasMarkers,
    required this.onRemove,
  });

  final String? status;
  final bool isAddingMarker;
  final bool hasMarkers;
  final Future<void> Function() onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 28),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isAddingMarker)
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            ),
          if (status != null) ...[
            if (isAddingMarker) const SizedBox(height: 8),
            Text(
              status!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                height: 1.3,
                fontSize: 12,
              ),
            ),
          ] else
            const Text(
              'Наведите камеру на горизонтальную поверхность.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, height: 1.3),
            ),
          if (hasMarkers) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: onRemove,
              child: const Text(
                'УДАЛИТЬ МЕТКУ',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CameraStatus extends StatelessWidget {
  const _CameraStatus({required this.isStarting, required this.message});

  final bool isStarting;
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 35),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.58),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          if (isStarting)
            const CircularProgressIndicator(color: Colors.white)
          else
            const Icon(Icons.camera_alt_outlined, color: Colors.white, size: 32),
          const SizedBox(height: 12),
          Text(
            isStarting ? 'Запускаем камеру…' : (message ?? 'Камера недоступна'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, height: 1.4),
          ),
          if (!isStarting) ...[
            const SizedBox(height: 8),
            const Text(
              'Остановка и аудиорассказ доступны в обычном режиме маршрута.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}

class _DirectionMarker extends StatelessWidget {
  const _DirectionMarker({required this.angle});

  final double? angle;

  @override
  Widget build(BuildContext context) {
    final radians = angle == null ? 0.0 : angle! * math.pi / 180;
    return Column(
      children: [
        Transform.rotate(
          angle: radians,
          child: Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              color: AppColors.green,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 16,
                ),
              ],
            ),
            child: Icon(
              angle == null ? Icons.place_rounded : Icons.navigation_rounded,
              size: 32,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.56),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            angle == null ? 'Нужны геопозиция и компас' : 'Направление к остановке',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _StopInfoPanel extends StatelessWidget {
  const _StopInfoPanel({
    required this.route,
    required this.stop,
    required this.distanceMeters,
    required this.headingAvailable,
    required this.isLocating,
    required this.onLocate,
  });

  final GuideRoute route;
  final GuideStop stop;
  final double? distanceMeters;
  final bool headingAvailable;
  final bool isLocating;
  final VoidCallback onLocate;

  String get _distanceLabel {
    final distance = distanceMeters;
    if (distance == null) return 'Определите местоположение';
    if (distance < 1000) return '${distance.round()} м до остановки';
    return '${(distance / 1000).toStringAsFixed(1)} км до остановки';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 0, 18, 16),
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            route.title.toUpperCase(),
            style: const TextStyle(
              color: AppColors.green,
              fontSize: 10,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            stop.title,
            style: const TextStyle(
              color: AppColors.ink,
              fontWeight: FontWeight.w800,
              fontSize: 21,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            _distanceLabel,
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          if (!headingAvailable && distanceMeters != null) ...[
            const SizedBox(height: 5),
            const Text(
              'Компас недоступен — направление приблизительное.',
              style: TextStyle(color: AppColors.muted, fontSize: 11),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: isLocating ? null : onLocate,
                  icon: isLocating
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.my_location_rounded, size: 18),
                  label: const Text('Моё место'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.green,
                    minimumSize: const Size.fromHeight(46),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              IconButton.filledTonal(
                tooltip: 'Вернуться к маршруту',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.map_outlined),
              ),
            ],
          ),
          const SizedBox(height: 9),
          const Text(
            'Это ориентир на камере, а не точная навигация. Остановитесь в безопасном месте.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, fontSize: 10, height: 1.35),
          ),
        ],
      ),
    );
  }
}
