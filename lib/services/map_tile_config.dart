class MapTileConfig {
  static const userAgent = 'AudioGuideAR/1.0.0 (Android; Flutter)';
  static const _defaultOnlineTemplate =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const _configuredTemplate = String.fromEnvironment(
    'MAP_TILE_URL_TEMPLATE',
  );
  static const _configuredAttribution = String.fromEnvironment(
    'MAP_TILE_ATTRIBUTION',
  );

  static String get onlineUrlTemplate =>
      _configuredTemplate.isNotEmpty && _configuredAttribution.isNotEmpty
      ? _configuredTemplate
      : _defaultOnlineTemplate;

  static String get attribution =>
      _configuredTemplate.isNotEmpty && _configuredAttribution.isNotEmpty
      ? _configuredAttribution
      : '© OpenStreetMap contributors';

  static String cacheKeyFor(String url) => '$userAgent:$url';

  static String? get offlineUrlTemplate => offlineTemplateFor(
    _configuredTemplate,
    attribution: _configuredAttribution,
  );

  static bool get supportsOfflineDownloads => offlineUrlTemplate != null;

  static String? offlineTemplateFor(
    String template, {
    required String attribution,
  }) {
    if (template.isEmpty ||
        attribution.trim().isEmpty ||
        !template.contains('{z}') ||
        !template.contains('{x}') ||
        !template.contains('{y}')) {
      return null;
    }

    final sampleUrl = template
        .replaceAll('{z}', '0')
        .replaceAll('{x}', '0')
        .replaceAll('{y}', '0');
    final uri = Uri.tryParse(sampleUrl);
    if (uri == null ||
        uri.host.isEmpty ||
        uri.host == 'tile.openstreetmap.org' ||
        uri.host.endsWith('.tile.openstreetmap.org') ||
        (uri.scheme != 'https' &&
            !(uri.scheme == 'http' && _isPrivateNetworkHost(uri.host)))) {
      return null;
    }
    return template;
  }

  static bool _isPrivateNetworkHost(String host) {
    final normalizedHost = host.toLowerCase();
    if (normalizedHost == 'localhost' ||
        normalizedHost.endsWith('.localhost') ||
        normalizedHost == '::1' ||
        normalizedHost == '10.0.2.2') {
      return true;
    }

    final octets = normalizedHost.split('.');
    if (octets.length != 4) return false;
    final address = octets.map(int.tryParse).toList();
    if (address.any((octet) => octet == null || octet < 0 || octet > 255)) {
      return false;
    }
    final first = address[0]!;
    final second = address[1]!;
    return first == 10 ||
        first == 192 && second == 168 ||
        first == 172 && second >= 16 && second <= 31 ||
        first == 127;
  }
}
