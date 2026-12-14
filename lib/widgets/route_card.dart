import 'package:material_ui/material_ui.dart';

import '../models/guide_route.dart';
import '../theme/app_theme.dart';
import 'route_photo.dart';

class RouteCard extends StatelessWidget {
  const RouteCard({
    required this.route,
    required this.saved,
    required this.onTap,
    required this.onSaveTap,
    this.useHero = true,
    super.key,
  });

  final GuideRoute route;
  final bool saved;
  final VoidCallback onTap;
  final VoidCallback onSaveTap;
  final bool useHero;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 64,
                  height: 58,
                  child: route.coverImageSource == null
                      ? ColoredBox(
                          color: AppColors.mint,
                          child: Icon(
                            route.icon,
                            size: 22,
                            color: AppColors.green,
                          ),
                        )
                      : useHero
                      ? Hero(
                          tag: 'route-cover-${route.id}',
                          child: RoutePhoto(
                            asset: route.coverImageSource!,
                            semanticLabel: 'Фото для маршрута «${route.title}»',
                          ),
                        )
                      : RoutePhoto(
                          asset: route.coverImageSource!,
                          semanticLabel: 'Фото для маршрута «${route.title}»',
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      route.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      route.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${route.distanceKm.toStringAsFixed(1)} км  ·  ${route.durationMinutes} мин',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.muted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: saved
                    ? 'Убрать из сохранённого'
                    : 'Добавить в сохранённое',
                onPressed: onSaveTap,
                icon: Icon(
                  saved ? Icons.bookmark_rounded : Icons.bookmark_add_outlined,
                  color: saved ? AppColors.green : AppColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
