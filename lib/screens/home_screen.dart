import 'package:material_ui/material_ui.dart';

import '../models/guide_route.dart';
import '../navigation/app_page_route.dart';
import '../theme/app_theme.dart';
import 'route_detail_screen.dart';
import 'voice_settings_screen.dart';
import '../widgets/route_card.dart';
import '../widgets/route_photo.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    required this.routes,
    required this.savedRouteIds,
    required this.onToggleSaved,
    this.loadedFromApi = false,
    super.key,
  });

  final List<GuideRoute> routes;
  final Set<String> savedRouteIds;
  final Future<bool> Function(GuideRoute route) onToggleSaved;
  final bool loadedFromApi;

  @override
  Widget build(BuildContext context) {
    final featured = routes.first;
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    Row(
                      children: [
                        const Icon(
                          Icons.graphic_eq_rounded,
                          color: AppColors.green,
                          size: 24,
                        ),
                        const SizedBox(width: 10),
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Путевод',
                              style: TextStyle(
                                color: AppColors.ink,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'АУДИОГИД ПО СТАВРОПОЛЮ',
                              style: TextStyle(
                                color: AppColors.muted,
                                fontSize: 9,
                                letterSpacing: 0.8,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Голос рассказчика',
                          onPressed: () => _openVoiceSettings(context),
                          icon: const Icon(Icons.tune_rounded),
                          style: IconButton.styleFrom(
                            foregroundColor: AppColors.ink,
                            backgroundColor: Colors.white,
                            side: const BorderSide(color: AppColors.line),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 48),
                    const Text(
                      'МАРШРУТЫ ДЛЯ ПРОГУЛОК',
                      style: TextStyle(
                        color: AppColors.green,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Ставрополь —\nв своём ритме.',
                      style: TextStyle(
                        fontSize: 38,
                        height: 1.08,
                        letterSpacing: -1.4,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Неспешные прогулки, городские истории и места, которые стоит увидеть.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          loadedFromApi
                              ? Icons.cloud_done_rounded
                              : Icons.cloud_off_rounded,
                          size: 14,
                          color: AppColors.green,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          loadedFromApi
                              ? 'Каталог обновлен с сервера'
                              : 'Локальный каталог',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    _FeaturedRoute(
                      route: featured,
                      onTap: () => _openRoute(context, featured),
                    ),
                    const SizedBox(height: 16),
                    _ElephantNote(onTap: () => _openRoute(context, featured)),
                    const SizedBox(height: 34),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Все маршруты',
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${routes.length.toString().padLeft(2, '0')} маршрута',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    for (final route in routes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: RouteCard(
                          route: route,
                          saved: savedRouteIds.contains(route.id),
                          useHero: route.id != featured.id,
                          onTap: () => _openRoute(context, route),
                          onSaveTap: () {
                            onToggleSaved(route);
                          },
                        ),
                      ),
                    const SizedBox(height: 18),
                    const _OfflineNote(),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openRoute(BuildContext context, GuideRoute route) {
    Navigator.of(context).push(
      appPageRoute<void>(
        (context) => RouteDetailScreen(
          route: route,
          isSaved: savedRouteIds.contains(route.id),
          onToggleSaved: () => onToggleSaved(route),
        ),
      ),
    );
  }

  void _openVoiceSettings(BuildContext context) {
    Navigator.of(context)
        .push(appPageRoute<void>((_) => const VoiceSettingsScreen()));
  }
}

class _FeaturedRoute extends StatelessWidget {
  const _FeaturedRoute({required this.route, required this.onTap});

  final GuideRoute route;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (route.coverImageSource != null)
              SizedBox(
                height: 184,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(
                      tag: 'route-cover-${route.id}',
                      child: RoutePhoto(
                        asset: route.coverImageSource!,
                        alignment: const Alignment(0, -0.3),
                        semanticLabel: 'Тифлисские ворота в Ставрополе',
                      ),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x00000000), Color(0x55000000)],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      top: 15,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.canvas.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Text(
                            'МАРШРУТ ДНЯ',
                            style: TextStyle(
                              color: AppColors.greenDark,
                              fontSize: 9,
                              letterSpacing: 0.8,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (route.coverImageCredit != null)
                      Positioned(
                        right: 12,
                        bottom: 8,
                        child: Text(
                          route.coverImageCredit!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 8,
                            shadows: [
                              Shadow(blurRadius: 4, color: Colors.black87),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(19),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        route.category.toUpperCase(),
                        style: const TextStyle(
                          color: AppColors.green,
                          fontSize: 10,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Icon(route.icon, size: 19, color: AppColors.green),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    route.title,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 22,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    route.subtitle,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 17),
                  Row(
                    children: [
                      _FeatureMeta(
                        icon: Icons.route_outlined,
                        text: '${route.distanceKm.toStringAsFixed(1)} км',
                      ),
                      const SizedBox(width: 17),
                      _FeatureMeta(
                        icon: Icons.schedule_outlined,
                        text: '${route.durationMinutes} мин',
                      ),
                      const Spacer(),
                      const Text(
                        'Открыть',
                        style: TextStyle(
                          color: AppColors.greenDark,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 5),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        color: AppColors.green,
                        size: 17,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ElephantNote extends StatelessWidget {
  const _ElephantNote({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.mint,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              SizedBox(
                width: 40,
                height: 40,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.canvas,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Icon(
                      Icons.pets_outlined,
                      color: AppColors.green,
                      size: 21,
                    ),
                  ),
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ставрополье — родина слонов',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Узнайте о древних находках в краеведческом музее.',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8),
              Icon(
                Icons.arrow_forward_rounded,
                color: AppColors.green,
                size: 17,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureMeta extends StatelessWidget {
  const _FeatureMeta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: AppColors.green),
        const SizedBox(width: 5),
        Text(
          text,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _OfflineNote extends StatelessWidget {
  const _OfflineNote();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: AppColors.muted, size: 18),
          SizedBox(width: 9),
          Expanded(
            child: Text(
              'Описания маршрутов встроены. Карта, фотографии и системное озвучивание могут требовать интернет.',
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 11,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
