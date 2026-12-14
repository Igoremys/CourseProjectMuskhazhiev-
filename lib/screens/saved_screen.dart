import 'package:material_ui/material_ui.dart';

import '../models/guide_route.dart';
import '../navigation/app_page_route.dart';
import '../theme/app_theme.dart';
import '../widgets/route_card.dart';
import 'route_detail_screen.dart';

class SavedScreen extends StatelessWidget {
  const SavedScreen({
    required this.routes,
    required this.onToggleSaved,
    super.key,
  });

  final List<GuideRoute> routes;
  final Future<bool> Function(GuideRoute route) onToggleSaved;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Сохранённое',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Маршруты, добавленные в ваш список',
                  style: TextStyle(color: AppColors.muted, fontSize: 13),
                ),
                const SizedBox(height: 19),
                if (routes.isEmpty)
                  Expanded(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 35),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 74,
                              height: 74,
                              decoration: const BoxDecoration(
                                color: AppColors.mint,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.bookmark_add_outlined,
                                color: AppColors.green,
                                size: 32,
                              ),
                            ),
                            const SizedBox(height: 17),
                            const Text(
                              'Пока ничего нет',
                              style: TextStyle(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w800,
                                fontSize: 17,
                              ),
                            ),
                            const SizedBox(height: 7),
                            const Text(
                              'Добавь маршрут в сохранённое, чтобы быстро вернуться к нему позже.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.muted,
                                fontSize: 13,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: ListView.separated(
                      itemCount: routes.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final route = routes[index];
                        return RouteCard(
                          route: route,
                          saved: true,
                          onTap: () => Navigator.of(context).push(
                            appPageRoute<void>(
                              (_) => RouteDetailScreen(
                                route: route,
                                isSaved: true,
                                onToggleSaved: () => onToggleSaved(route),
                              ),
                            ),
                          ),
                          onSaveTap: () {
                            onToggleSaved(route);
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
