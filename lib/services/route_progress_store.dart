import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'route_catalog_service.dart';

class RouteProgressStore {
  static const _savedRoutesKey = 'saved_route_ids';
  static const _completedPrefix = 'completed_stops_';
  static const _progressPrefix = 'route_progress_';
  static const _deviceIdKey = 'progress_device_id';
  static const _requestTimeout = Duration(seconds: 4);

  RouteProgressStore({http.Client? client, List<String>? baseUrls})
    : _client = client ?? http.Client(),
      _baseUrls = baseUrls ?? RouteCatalogService.baseUrls;

  final http.Client _client;
  final List<String> _baseUrls;

  Future<Set<String>> loadSavedRouteIds() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getStringList(_savedRoutesKey)?.toSet() ?? <String>{};
  }

  Future<void> setSaved(String routeId, bool saved) async {
    final preferences = await SharedPreferences.getInstance();
    final routeIds =
        preferences.getStringList(_savedRoutesKey)?.toSet() ?? <String>{};

    if (saved) {
      routeIds.add(routeId);
    } else {
      routeIds.remove(routeId);
    }

    await preferences.setStringList(_savedRoutesKey, routeIds.toList());
  }

  Future<Set<String>> loadCompletedStops(String routeId) async {
    final preferences = await SharedPreferences.getInstance();
    var local = _readProgress(
      preferences.getString('$_progressPrefix$routeId'),
    );
    if (local == null) {
      final legacy = preferences.getStringList('$_completedPrefix$routeId');
      if (legacy != null) {
        local = _ProgressSnapshot(
          completedStopIds: legacy.toSet(),
          lastStopId: legacy.isEmpty ? null : legacy.last,
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        );
      }
    }

    final deviceId = await _deviceId(preferences);
    try {
      final remote = await _fetchRemoteProgress(
        deviceId: deviceId,
        routeId: routeId,
      );
      if (remote != null &&
          (local == null || remote.updatedAt.isAfter(local.updatedAt))) {
        local = remote;
        await _saveProgress(preferences, routeId, remote);
      } else if (local != null) {
        await _uploadProgress(
          deviceId: deviceId,
          routeId: routeId,
          progress: local,
        );
      }
    } on SocketException catch (error) {
      debugPrint('Progress sync deferred while offline: $error');
    } on TimeoutException catch (error) {
      debugPrint('Progress sync timed out; local progress retained: $error');
    } on http.ClientException catch (error) {
      debugPrint('Progress sync unavailable; local progress retained: $error');
    }

    return local?.completedStopIds ?? <String>{};
  }

  Future<bool> setStopCompleted(
    String routeId,
    String stopId,
    bool completed,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    final existing = _readProgress(
      preferences.getString('$_progressPrefix$routeId'),
    );
    final stopIds = existing?.completedStopIds ?? <String>{};

    if (completed) {
      stopIds.add(stopId);
    } else {
      stopIds.remove(stopId);
    }

    final progress = _ProgressSnapshot(
      completedStopIds: stopIds,
      lastStopId: stopIds.isEmpty ? null : stopIds.last,
      updatedAt: DateTime.now().toUtc(),
    );
    await _saveProgress(preferences, routeId, progress);

    final deviceId = await _deviceId(preferences);
    try {
      return await _uploadProgress(
        deviceId: deviceId,
        routeId: routeId,
        progress: progress,
      );
    } on SocketException catch (error) {
      debugPrint('Progress saved locally; API is unavailable: $error');
    } on TimeoutException catch (error) {
      debugPrint('Progress saved locally; API request timed out: $error');
    } on http.ClientException catch (error) {
      debugPrint('Progress saved locally; API client failed: $error');
    } on HttpException catch (error) {
      debugPrint('Progress saved locally; API rejected the update: $error');
    }
    return false;
  }

  Future<void> _saveProgress(
    SharedPreferences preferences,
    String routeId,
    _ProgressSnapshot progress,
  ) async {
    await preferences.setString(
      '$_progressPrefix$routeId',
      jsonEncode({
        'completed_stop_ids': progress.completedStopIds.toList(),
        'last_stop_id': progress.lastStopId,
        'updated_at': progress.updatedAt.toUtc().toIso8601String(),
      }),
    );
    await preferences.setStringList(
      '$_completedPrefix$routeId',
      progress.completedStopIds.toList(),
    );
  }

  _ProgressSnapshot? _readProgress(String? encoded) {
    if (encoded == null) return null;
    final value = jsonDecode(encoded);
    if (value is! Map<String, dynamic> ||
        value['completed_stop_ids'] is! List ||
        value['updated_at'] is! String) {
      throw const FormatException('Stored route progress has an invalid shape');
    }
    final updatedAt = _parseUtc(value['updated_at'] as String);
    return _ProgressSnapshot(
      completedStopIds: (value['completed_stop_ids'] as List)
          .whereType<String>()
          .toSet(),
      lastStopId: value['last_stop_id'] as String?,
      updatedAt: updatedAt,
    );
  }

  Future<String> _deviceId(SharedPreferences preferences) async {
    final existing = preferences.getString(_deviceIdKey);
    if (existing != null && existing.isNotEmpty) return existing;

    final random = Random.secure();
    final generated = List<int>.generate(
      16,
      (_) => random.nextInt(256),
    ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    await preferences.setString(_deviceIdKey, generated);
    return generated;
  }

  Future<_ProgressSnapshot?> _fetchRemoteProgress({
    required String deviceId,
    required String routeId,
  }) async {
    Object? lastTransportError;
    for (final baseUrl in _baseUrls) {
      final uri = Uri.parse(
        '$baseUrl/api/v1/progress',
      ).replace(queryParameters: {'device_id': deviceId, 'route_id': routeId});
      late final http.Response response;
      try {
        response = await _client.get(uri).timeout(_requestTimeout);
      } on SocketException catch (error) {
        lastTransportError = error;
        continue;
      } on TimeoutException catch (error) {
        lastTransportError = error;
        continue;
      } on http.ClientException catch (error) {
        lastTransportError = error;
        continue;
      }
      if (response.statusCode == 404) continue;
      if (response.statusCode != 200) {
        throw HttpException(
          'Progress request failed with HTTP ${response.statusCode}',
          uri: uri,
        );
      }

      final value = jsonDecode(utf8.decode(response.bodyBytes));
      if (value is! Map<String, dynamic> ||
          value['completed_stop_ids'] is! List ||
          value['updated_at'] is! String) {
        throw const FormatException(
          'Progress API returned an invalid response',
        );
      }
      return _ProgressSnapshot(
        completedStopIds: (value['completed_stop_ids'] as List)
            .whereType<String>()
            .toSet(),
        lastStopId: value['last_stop_id'] as String?,
        updatedAt: _parseUtc(value['updated_at'] as String),
      );
    }
    if (lastTransportError != null) throw lastTransportError;
    return null;
  }

  Future<bool> _uploadProgress({
    required String deviceId,
    required String routeId,
    required _ProgressSnapshot progress,
  }) async {
    Object? lastTransportError;
    for (final baseUrl in _baseUrls) {
      final uri = Uri.parse('$baseUrl/api/v1/progress');
      late final http.Response response;
      try {
        response = await _client
            .post(
              uri,
              headers: const {'content-type': 'application/json'},
              body: jsonEncode({
                'device_id': deviceId,
                'route_id': routeId,
                'completed_stop_ids': progress.completedStopIds.toList(),
                'last_stop_id': progress.lastStopId,
              }),
            )
            .timeout(_requestTimeout);
      } on SocketException catch (error) {
        lastTransportError = error;
        continue;
      } on TimeoutException catch (error) {
        lastTransportError = error;
        continue;
      } on http.ClientException catch (error) {
        lastTransportError = error;
        continue;
      }
      if (response.statusCode == 200) return true;
      if (response.statusCode != 404) {
        throw HttpException(
          'Progress upload failed with HTTP ${response.statusCode}',
          uri: uri,
        );
      }
    }
    if (lastTransportError != null) throw lastTransportError;
    return false;
  }

  DateTime _parseUtc(String value) {
    final parsed = DateTime.parse(value);
    if (parsed.isUtc) return parsed;
    return DateTime.utc(
      parsed.year,
      parsed.month,
      parsed.day,
      parsed.hour,
      parsed.minute,
      parsed.second,
      parsed.millisecond,
      parsed.microsecond,
    );
  }

  void close() => _client.close();
}

class _ProgressSnapshot {
  const _ProgressSnapshot({
    required this.completedStopIds,
    required this.lastStopId,
    required this.updatedAt,
  });

  final Set<String> completedStopIds;
  final String? lastStopId;
  final DateTime updatedAt;
}
