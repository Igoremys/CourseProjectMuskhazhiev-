import 'package:shared_preferences/shared_preferences.dart';

class RouteProgressStore {
  static const _savedRoutesKey = 'saved_route_ids';
  static const _completedPrefix = 'completed_stops_';

  Future<Set<String>> loadSavedRouteIds() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getStringList(_savedRoutesKey)?.toSet() ?? <String>{};
  }

  Future<void> setSaved(String routeId, bool saved) async {
    final preferences = await SharedPreferences.getInstance();
    final routeIds = preferences.getStringList(_savedRoutesKey)?.toSet() ?? <String>{};

    if (saved) {
      routeIds.add(routeId);
    } else {
      routeIds.remove(routeId);
    }

    await preferences.setStringList(_savedRoutesKey, routeIds.toList());
  }

  Future<Set<String>> loadCompletedStops(String routeId) async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getStringList('$_completedPrefix$routeId')?.toSet() ??
        <String>{};
  }

  Future<void> setStopCompleted(
    String routeId,
    String stopId,
    bool completed,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    final key = '$_completedPrefix$routeId';
    final stopIds = preferences.getStringList(key)?.toSet() ?? <String>{};

    if (completed) {
      stopIds.add(stopId);
    } else {
      stopIds.remove(stopId);
    }

    await preferences.setStringList(key, stopIds.toList());
  }
}
