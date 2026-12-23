import 'package:material_ui/material_ui.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../models/guide_route.dart';
import '../navigation/app_page_route.dart';
import '../services/narration_settings.dart';
import '../services/pedestrian_route_service.dart';
import '../services/route_offline_content_service.dart';
import '../services/route_progress_store.dart';
import '../theme/app_theme.dart';
import '../widgets/route_map.dart';
import '../widgets/route_photo.dart';
import 'ar_screen.dart';

class RouteDetailScreen extends StatefulWidget {
  const RouteDetailScreen({
    required this.route,
    required this.isSaved,
    required this.onToggleSaved,
    super.key,
  });

  final GuideRoute route;
  final bool isSaved;
  final Future<bool> Function() onToggleSaved;

  @override
  State<RouteDetailScreen> createState() => _RouteDetailScreenState();
}

class _RouteDetailScreenState extends State<RouteDetailScreen> {
  final _speech = FlutterTts();
  final _pedestrianRouteService = PedestrianRouteService();
  final _progressStore = RouteProgressStore();
  final _offlineContentService = RouteOfflineContentService();
  final _narrationSettings = NarrationSettingsStore();
  final Set<String> _completedStops = <String>{};
  bool _saved = false;
  String? _speakingStopId;
  double? _routedDistanceKm;
  bool _isDownloadingOfflineContent = false;
  String? _offlineContentStatus;

  @override
  void initState() {
    super.initState();
    _saved = widget.isSaved;
    _speech.setCompletionHandler(() {
      if (mounted) setState(() => _speakingStopId = null);
    });
    _speech.setCancelHandler(() {
      if (mounted) setState(() => _speakingStopId = null);
    });
    _loadProgress();
    if (widget.route.isWalkingRoute) _loadRoutedDistance();
  }

  Future<void> _loadRoutedDistance() async {
    try {
      final pedestrianRoute = await _pedestrianRouteService.getRoute(
        widget.route.stops,
      );
      if (!mounted) return;
      setState(() => _routedDistanceKm = pedestrianRoute.distanceKm);
    } catch (error, stackTrace) {
      debugPrint('Pedestrian route distance unavailable: $error\n$stackTrace');
    }
  }

  Future<void> _loadProgress() async {
    try {
      final completed = await _progressStore.loadCompletedStops(
        widget.route.id,
      );
      if (!mounted) return;
      setState(() {
        _completedStops
          ..clear()
          ..addAll(completed);
      });
    } on Object catch (error, stackTrace) {
      debugPrint('Route progress could not be loaded: $error\n$stackTrace');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось загрузить прогресс: $error')),
      );
    }
  }

  Future<void> _toggleSaved() async {
    final success = await widget.onToggleSaved();
    if (!success || !mounted) return;
    setState(() => _saved = !_saved);
  }

  Future<void> _toggleStop(GuideStop stop) async {
    final next = !_completedStops.contains(stop.id);
    try {
      final synced = await _progressStore.setStopCompleted(
        widget.route.id,
        stop.id,
        next,
      );
      if (!synced && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Прогресс сохранён на устройстве; синхронизация ожидает подключения.',
            ),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Не удалось сохранить прогресс: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (!mounted) return;
    setState(() {
      if (next) {
        _completedStops.add(stop.id);
      } else {
        _completedStops.remove(stop.id);
      }
    });
  }

  Future<void> _speak(GuideStop stop) async {
    try {
      await _speech.stop();
      setState(() => _speakingStopId = stop.id);
      await _speech.setLanguage('ru-RU');
      await _speech.setSpeechRate(await _narrationSettings.loadSpeechRate());
      final selectedVoiceKey = await _narrationSettings.loadVoiceKey();
      var selectedVoiceAvailable = selectedVoiceKey == null;
      if (selectedVoiceKey != null) {
        final rawVoices = await _speech.getVoices;
        if (rawVoices is List) {
          final selectedVoices = rawVoices
              .map(SpeechVoice.tryParse)
              .whereType<SpeechVoice>()
              .where((voice) => voice.key == selectedVoiceKey);
          if (selectedVoices.isNotEmpty) {
            await _speech.setVoice(selectedVoices.first.toPluginMap());
            selectedVoiceAvailable = true;
          }
        }
      }
      await _speech.speak('${stop.title}. ${stop.description}');
      if (!selectedVoiceAvailable && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Выбранный голос недоступен. Используется голос по умолчанию; '
              'проверьте настройки рассказчика.',
            ),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _speakingStopId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Не удалось запустить рассказ. Проверьте голосовые настройки устройства.',
          ),
        ),
      );
      debugPrint('Narration failed: $error');
    }
  }

  Future<void> _stopSpeaking() async {
    await _speech.stop();
    if (mounted) setState(() => _speakingStopId = null);
  }

  Future<void> _downloadOfflineContent() async {
    setState(() {
      _isDownloadingOfflineContent = true;
      _offlineContentStatus = null;
    });
    try {
      final result = await _offlineContentService.downloadRoute(
        widget.route.id,
      );
      if (!mounted) return;
      final megabytes = result.totalBytes / (1024 * 1024);
      setState(() {
        _offlineContentStatus = result.assets.isEmpty
            ? 'Для маршрута пока нет медиафайлов в API.'
            : 'Сохранено офлайн: ${result.assets.length} файлов '
                  '(${megabytes.toStringAsFixed(1)} МБ).';
      });
    } on Object catch (error, stackTrace) {
      debugPrint('Offline route media download failed: $error\n$stackTrace');
      if (!mounted) return;
      setState(() {
        _offlineContentStatus =
            'Не удалось скачать медиа. Проверьте подключение и повторите.';
      });
    } finally {
      if (mounted) setState(() => _isDownloadingOfflineContent = false);
    }
  }

  void _openAr(GuideStop stop) {
    Navigator.of(context).push(
      appPageRoute<void>((_) => ArScreen(route: widget.route, stop: stop)),
    );
  }

  @override
  void dispose() {
    _speech.stop();
    _progressStore.close();
    _offlineContentService.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    final progress = route.stops.isEmpty
        ? 0.0
        : _completedStops.length / route.stops.length;

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                expandedHeight: 228,
                leading: IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back_rounded),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.92),
                  ),
                ),
                actions: [
                  IconButton(
                    tooltip: _saved
                        ? 'Убрать из сохранённого'
                        : 'Добавить в сохранённое',
                    onPressed: _toggleSaved,
                    icon: Icon(
                      _saved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_add_outlined,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.92),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: _RouteCover(route: route),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 19, 20, 30),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    Row(
                      children: [
                        _Tag(label: route.category),
                        const SizedBox(width: 8),
                        if (_saved) const _Tag(label: 'СОХРАНЕНО'),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      route.title,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      route.description,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 17),
                    Row(
                      children: [
                        _Fact(
                          icon: Icons.route_rounded,
                          label:
                              '${(_routedDistanceKm ?? route.distanceKm).toStringAsFixed(1)} км',
                        ),
                        const SizedBox(width: 16),
                        _Fact(
                          icon: Icons.schedule_rounded,
                          label: '${route.durationMinutes} мин',
                        ),
                        const SizedBox(width: 16),
                        _Fact(
                          icon: Icons.place_outlined,
                          label: '${route.stops.length} точки',
                        ),
                      ],
                    ),
                    const SizedBox(height: 21),
                    SizedBox(
                      height: 190,
                      child: RouteMap(
                        route: route,
                        selectedStopId: _speakingStopId,
                        onStopTap: _speak,
                      ),
                    ),
                    const SizedBox(height: 21),
                    OutlinedButton.icon(
                      onPressed: _isDownloadingOfflineContent
                          ? null
                          : _downloadOfflineContent,
                      icon: _isDownloadingOfflineContent
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.download_for_offline_outlined),
                      label: Text(
                        _isDownloadingOfflineContent
                            ? 'Загрузка медиа...'
                            : 'Скачать медиа маршрута офлайн',
                      ),
                    ),
                    if (_offlineContentStatus != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _offlineContentStatus!,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Остановки',
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          '${_completedStops.length}/${route.stops.length}',
                          style: const TextStyle(
                            color: AppColors.green,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor: AppColors.mint,
                        color: AppColors.green,
                      ),
                    ),
                    const SizedBox(height: 14),
                    for (var index = 0; index < route.stops.length; index++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 11),
                        child: _StopCard(
                          stop: route.stops[index],
                          index: index,
                          completed: _completedStops.contains(
                            route.stops[index].id,
                          ),
                          speaking: _speakingStopId == route.stops[index].id,
                          onSpeak: () =>
                              _speakingStopId == route.stops[index].id
                              ? _stopSpeaking()
                              : _speak(route.stops[index]),
                          onComplete: () => _toggleStop(route.stops[index]),
                          onAr: () => _openAr(route.stops[index]),
                        ),
                      ),
                    const SizedBox(height: 4),
                    FilledButton.icon(
                      onPressed: _saved ? null : _toggleSaved,
                      icon: Icon(
                        _saved
                            ? Icons.check_rounded
                            : Icons.bookmark_add_outlined,
                      ),
                      label: Text(
                        _saved ? 'В сохранённом' : 'Добавить в сохранённое',
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.green,
                        minimumSize: const Size.fromHeight(52),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Текст маршрута встроен в приложение. Карта и доступность офлайн-голоса зависят от подключения и настроек устройства.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                    if (route.travelNote != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF3E4),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.info_outline_rounded,
                              color: Color(0xFF9A5A1D),
                              size: 19,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                route.travelNote!,
                                style: const TextStyle(
                                  color: Color(0xFF70451F),
                                  fontSize: 12,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (route.sourceUrl != null) ...[
                      const SizedBox(height: 14),
                      const Text(
                        'Источник маршрута',
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        route.sourceUrl!,
                        style: const TextStyle(
                          color: AppColors.greenDark,
                          fontSize: 11,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ],
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RouteCover extends StatelessWidget {
  const _RouteCover({required this.route});

  final GuideRoute route;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.mint,
      child: Stack(
        children: [
          if (route.coverImageSource != null)
            Positioned.fill(
              child: Hero(
                tag: 'route-cover-${route.id}',
                child: RoutePhoto(
                  asset: route.coverImageSource!,
                  semanticLabel: 'Фото для маршрута «${route.title}»',
                ),
              ),
            )
          else
            Positioned(
              right: -24,
              bottom: -34,
              child: Icon(
                route.icon,
                size: 184,
                color: AppColors.green.withValues(alpha: 0.11),
              ),
            ),
          if (route.coverImageSource != null)
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0x99000000)],
                  ),
                ),
              ),
            ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  route.subtitle,
                  style: TextStyle(
                    color: route.coverImageSource == null
                        ? AppColors.greenDark
                        : Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (route.coverImageCredit != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    route.coverImageCredit!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      shadows: [Shadow(blurRadius: 4, color: Colors.black87)],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.mint,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.greenDark,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.green),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _StopCard extends StatelessWidget {
  const _StopCard({
    required this.stop,
    required this.index,
    required this.completed,
    required this.speaking,
    required this.onSpeak,
    required this.onComplete,
    required this.onAr,
  });

  final GuideStop stop;
  final int index;
  final bool completed;
  final bool speaking;
  final VoidCallback onSpeak;
  final VoidCallback onComplete;
  final VoidCallback onAr;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: speaking
              ? AppColors.green.withValues(alpha: 0.45)
              : AppColors.line,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: completed ? AppColors.green : AppColors.mint,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: completed
                    ? const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 18,
                      )
                    : Text(
                        '${index + 1}',
                        style: const TextStyle(
                          color: AppColors.greenDark,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      stop.title,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${stop.subtitle} · ${stop.minutes} мин',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: speaking ? 'Остановить рассказ' : 'Слушать рассказ',
                onPressed: onSpeak,
                icon: Icon(
                  speaking
                      ? Icons.stop_circle_rounded
                      : Icons.play_circle_fill_rounded,
                  color: AppColors.green,
                  size: 32,
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          if (stop.travelHint != null) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                stop.travelHint!,
                style: const TextStyle(
                  color: Color(0xFF9A5A1D),
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
            ),
            const SizedBox(height: 7),
          ],
          if (stop.imageSource != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: double.infinity,
                height: 118,
                child: RoutePhoto(
                  asset: stop.imageSource!,
                  semanticLabel: 'Фото остановки «${stop.title}»',
                ),
              ),
            ),
            if (stop.imageCredit != null)
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    stop.imageCredit!,
                    style: const TextStyle(color: AppColors.muted, fontSize: 9),
                  ),
                ),
              ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onAr,
                  icon: const Icon(Icons.view_in_ar_rounded, size: 17),
                  label: const Text('AR-подсказка'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.greenDark,
                    visualDensity: VisualDensity.compact,
                    side: const BorderSide(color: AppColors.line),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              IconButton(
                tooltip: completed ? 'Снять отметку' : 'Отметить пройденным',
                onPressed: onComplete,
                icon: Icon(
                  completed
                      ? Icons.check_circle_rounded
                      : Icons.circle_outlined,
                  color: completed ? AppColors.green : AppColors.muted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
