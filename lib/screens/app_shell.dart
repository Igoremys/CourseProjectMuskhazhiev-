import 'package:material_ui/material_ui.dart';

import '../data/sample_routes.dart';
import '../models/guide_route.dart';
import '../services/route_progress_store.dart';
import '../theme/app_theme.dart';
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
  final Set<String> _savedRouteIds = <String>{};
  late PageController _pageController;
  int _selectedIndex = 0;
  bool _isLoading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _selectedIndex);
    _loadSavedRoutes();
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

  Future<void> _loadSavedRoutes() async {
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
      _savedRouteIds
        ..clear()
        ..addAll(saved);
      _loadError = null;
      _isLoading = false;
    });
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

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeScreen(
        routes: sampleRoutes,
        savedRouteIds: _savedRouteIds,
        onToggleSaved: _toggleSaved,
      ),
      MapScreen(
        routes: sampleRoutes,
        savedRouteIds: _savedRouteIds,
        onToggleSaved: _toggleSaved,
      ),
      SavedScreen(
        routes: sampleRoutes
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
                            _loadSavedRoutes();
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

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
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
