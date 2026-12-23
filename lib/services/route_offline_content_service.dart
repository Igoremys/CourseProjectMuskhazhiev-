import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'route_catalog_service.dart';

class OfflineMediaAsset {
  const OfflineMediaAsset({
    required this.stopId,
    required this.kind,
    required this.file,
    required this.sizeBytes,
    required this.sha256,
  });

  final String stopId;
  final String kind;
  final File file;
  final int sizeBytes;
  final String sha256;
}

class OfflineDownloadResult {
  const OfflineDownloadResult({required this.assets, required this.totalBytes});

  final List<OfflineMediaAsset> assets;
  final int totalBytes;
}

class RouteOfflineContentService {
  RouteOfflineContentService({
    http.Client? client,
    Future<Directory> Function()? supportDirectoryProvider,
    List<String>? baseUrls,
  }) : _client = client ?? http.Client(),
       _supportDirectoryProvider =
           supportDirectoryProvider ?? getApplicationSupportDirectory,
       _baseUrls = baseUrls ?? RouteCatalogService.baseUrls;

  static const _requestTimeout = Duration(seconds: 20);
  static const _maxRouteBytes = 250 * 1024 * 1024;
  final http.Client _client;
  final Future<Directory> Function() _supportDirectoryProvider;
  final List<String> _baseUrls;

  Future<OfflineDownloadResult> downloadRoute(String routeId) async {
    Object? lastTransportError;
    for (final baseUrl in _baseUrls) {
      final baseUri = Uri.parse(baseUrl);
      final manifestUri = baseUri.replace(
        path:
            '${baseUri.path}/api/v1/routes/${Uri.encodeComponent(routeId)}/manifest',
      );
      late final http.Response response;
      try {
        response = await _client.get(manifestUri).timeout(_requestTimeout);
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
          'Offline manifest request failed with HTTP ${response.statusCode}',
          uri: manifestUri,
        );
      }

      return _downloadManifest(
        baseUri: baseUri,
        manifest: jsonDecode(utf8.decode(response.bodyBytes)),
      );
    }
    if (lastTransportError != null) throw lastTransportError;
    throw const HttpException('Offline manifest is unavailable from the API');
  }

  Future<OfflineDownloadResult> _downloadManifest({
    required Uri baseUri,
    required Object? manifest,
  }) async {
    if (manifest is! Map<String, dynamic> ||
        manifest['files'] is! List ||
        manifest['total_bytes'] is! int) {
      throw const FormatException('Offline manifest has an invalid shape');
    }

    final files = (manifest['files'] as List).whereType<Map>().toList();
    final declaredBytes = manifest['total_bytes'] as int;
    if (declaredBytes < 0 ||
        declaredBytes > _maxRouteBytes ||
        files.any(
          (entry) =>
              entry['size_bytes'] is! int || (entry['size_bytes'] as int) < 0,
        )) {
      throw const FormatException('Offline manifest exceeds supported limits');
    }
    final measuredBytes = files.fold<int>(
      0,
      (total, entry) => total + (entry['size_bytes'] as int),
    );
    if (measuredBytes != declaredBytes) {
      throw const FormatException(
        'Offline manifest size does not match its files',
      );
    }

    final routeId = manifest['route_id']?.toString();
    if (routeId == null || routeId.isEmpty) {
      throw const FormatException('Offline manifest has no route ID');
    }
    final supportDirectory = await _supportDirectoryProvider();
    final routeKey = sha256.convert(utf8.encode(routeId)).toString();
    final directory = Directory(
      '${supportDirectory.path}${Platform.pathSeparator}route_media_cache${Platform.pathSeparator}$routeKey',
    );
    await directory.create(recursive: true);

    final assets = <OfflineMediaAsset>[];
    var totalBytes = 0;
    for (final entry in files) {
      final stopId = entry['stop_id']?.toString();
      final kind = entry['kind']?.toString();
      final url = entry['url']?.toString();
      final expectedSha = entry['sha256']?.toString().toLowerCase();
      final size = entry['size_bytes'] as int;
      if (stopId == null ||
          kind == null ||
          url == null ||
          expectedSha == null ||
          !RegExp(r'^[a-f0-9]{64}$').hasMatch(expectedSha)) {
        throw const FormatException(
          'Offline manifest contains an invalid media entry',
        );
      }

      final fileUri = Uri.parse(url);
      if (fileUri.scheme != baseUri.scheme ||
          fileUri.host != baseUri.host ||
          fileUri.port != baseUri.port) {
        throw const FormatException('Media URL does not match the API host');
      }
      final mediaResponse = await _client.get(fileUri).timeout(_requestTimeout);
      if (mediaResponse.statusCode != 200) {
        throw HttpException(
          'Media download failed with HTTP ${mediaResponse.statusCode}',
          uri: fileUri,
        );
      }
      final bytes = mediaResponse.bodyBytes;
      if (bytes.length != size ||
          sha256.convert(bytes).toString() != expectedSha) {
        throw const FormatException(
          'Downloaded media failed size or SHA-256 verification',
        );
      }

      final fileKey = sha256
          .convert(utf8.encode('$stopId|$kind|$url'))
          .toString();
      final file = File(
        '${directory.path}${Platform.pathSeparator}$fileKey.media',
      );
      final temporaryFile = File('${file.path}.part');
      await temporaryFile.writeAsBytes(bytes, flush: true);
      if (await file.exists()) await file.delete();
      await temporaryFile.rename(file.path);
      assets.add(
        OfflineMediaAsset(
          stopId: stopId,
          kind: kind,
          file: file,
          sizeBytes: bytes.length,
          sha256: expectedSha,
        ),
      );
      totalBytes += bytes.length;
    }

    final indexFile = File(
      '${directory.path}${Platform.pathSeparator}manifest.json',
    );
    await indexFile.writeAsString(
      jsonEncode({
        'route_id': routeId,
        'files': assets
            .map(
              (asset) => {
                'stop_id': asset.stopId,
                'kind': asset.kind,
                'path': asset.file.path,
                'size_bytes': asset.sizeBytes,
                'sha256': asset.sha256,
              },
            )
            .toList(),
      }),
      flush: true,
    );
    return OfflineDownloadResult(assets: assets, totalBytes: totalBytes);
  }

  Future<List<OfflineMediaAsset>> cachedAssets(String routeId) async {
    final supportDirectory = await _supportDirectoryProvider();
    final routeKey = sha256.convert(utf8.encode(routeId)).toString();
    final indexFile = File(
      '${supportDirectory.path}${Platform.pathSeparator}route_media_cache'
      '${Platform.pathSeparator}$routeKey${Platform.pathSeparator}manifest.json',
    );
    if (!await indexFile.exists()) return const [];

    final decoded = jsonDecode(await indexFile.readAsString());
    if (decoded is! Map<String, dynamic> || decoded['files'] is! List) {
      throw const FormatException('Offline media index is invalid');
    }
    final assets = <OfflineMediaAsset>[];
    for (final entry in (decoded['files'] as List).whereType<Map>()) {
      final path = entry['path']?.toString();
      if (path == null) continue;
      final file = File(path);
      if (!await file.exists()) continue;
      assets.add(
        OfflineMediaAsset(
          stopId: entry['stop_id']?.toString() ?? '',
          kind: entry['kind']?.toString() ?? '',
          file: file,
          sizeBytes: entry['size_bytes'] as int? ?? 0,
          sha256: entry['sha256']?.toString() ?? '',
        ),
      );
    }
    return assets;
  }

  void close() => _client.close();
}
