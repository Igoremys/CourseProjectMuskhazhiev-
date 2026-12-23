import 'package:material_ui/material_ui.dart';

import '../data/sample_routes.dart';
import '../models/guide_route.dart';
import '../navigation/app_page_route.dart';
import '../services/route_progress_store.dart';
import '../services/route_catalog_service.dart';
import '../theme/app_theme.dart';
import 'account_screen.dart';
import 'home_screen.dart';
import 'map_screen.dart';
import 'saved_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _progressStore = RouteProgressStore();
  final _catalogService = RouteCatalogService();
  final Set<String> _savedRouteIds = <String>{};
  List<GuideRoute> _routes = sampleRoutes;
  bool _loadedFromApi = false;
  late PageController _pageController;
  int _selectedIndex = 0;
  bool _isLoading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _selectedIndex);
    _loadRoutesAndSavedState();
  }

  void _selectTab(int index) {
    if (index == _selectedIndex) return;
    setState(() => _selectedIndex = index);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeInOutCubic,
      );
      return;
    }

    _pageController.dispose();
    _pageController = PageController(initialPage: index);
  }

  Future<void> _loadRoutesAndSavedState() async {
    RouteCatalogResult catalog;
    try {
      catalog = await _catalogService.loadRoutes();
    } catch (_) {
      catalog = const RouteCatalogResult(
        routes: sampleRoutes,
        loadedFromApi: false,
      );
    }

    late final Set<String> saved;
    try {
      saved = await _progressStore.loadSavedRouteIds();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Не удалось прочитать сохранённые маршруты: $error';
        _isLoading = false;
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _routes = catalog.routes;
      _loadedFromApi = catalog.loadedFromApi;
      _savedRouteIds
        ..clear()
        ..addAll(saved);
      _loadError = null;
      _isLoading = false;
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    _catalogService.close();
    _progressStore.close();
    super.dispose();
  }

  Future<bool> _toggleSaved(GuideRoute route) async {
    final shouldSave = !_savedRouteIds.contains(route.id);
    try {
      await _progressStore.setSaved(route.id, shouldSave);
    } catch (error) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Не удалось изменить сохранённые маршруты: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return false;
    }

    if (!mounted) return false;
    setState(() {
      if (shouldSave) {
        _savedRouteIds.add(route.id);
      } else {
        _savedRouteIds.remove(route.id);
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          shouldSave
              ? 'Маршрут добавлен в сохранённое'
              : 'Маршрут удалён из сохранённого',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
    return true;
  }

  Future<void> _refreshRoutes() async {
    try {
      final catalog = await _catalogService.loadRoutes();
      if (!mounted) return;
      setState(() {
        _routes = catalog.routes;
        _loadedFromApi = catalog.loadedFromApi;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Не удалось обновить маршруты: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _openAccount() {
    Navigator.of(context).push(
      appPageRoute<void>((_) => AccountScreen(onRoutesChanged: _refreshRoutes)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeScreen(
        routes: _routes,
        savedRouteIds: _savedRouteIds,
        onToggleSaved: _toggleSaved,
        onOpenAccount: _openAccount,
        loadedFromApi: _loadedFromApi,
      ),
      MapScreen(
        routes: _routes,
        savedRouteIds: _savedRouteIds,
        onToggleSaved: _toggleSaved,
      ),
      SavedScreen(
        routes: _routes
            .where((route) => _savedRouteIds.contains(route.id))
            .toList(),
        onToggleSaved: _toggleSaved,
      ),
    ];

    return Scaffold(
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.green),
            )
          : _loadError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_loadError!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () {
                        setState(() {
                          _isLoading = true;
                          _loadError = null;
                        });
                        _loadRoutesAndSavedState();
                      },
                      child: const Text('Повторить'),
                    ),
                  ],
                ),
              ),
            )
          : PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              onPageChanged: (index) {
                if (_selectedIndex != index) {
                  setState(() => _selectedIndex = index);
                }
              },
              children: [
                for (var index = 0; index < screens.length; index++)
                  _KeepAliveTab(
                    key: ValueKey('navigation-tab-$index'),
                    child: screens[index],
                  ),
              ],
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore_rounded),
            label: 'Маршруты',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map_rounded),
            label: 'Карта',
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmark_border_rounded),
            selectedIcon: Icon(Icons.bookmark_rounded),
            label: 'Сохранено',
          ),
        ],
      ),
    );
  }
}

class _KeepAliveTab extends StatefulWidget {
  const _KeepAliveTab({required this.child, super.key});

  final Widget child;

  @override
  State<_KeepAliveTab> createState() => _KeepAliveTabState();
}

class _KeepAliveTabState extends State<_KeepAliveTab>
    with AutomaticKeepAliveClientMixin<_KeepAliveTab> {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
