import 'package:flutter/foundation.dart';

/// Build settings. Map keys and explicit demo-build passwords are public once
/// included in an app; backend server credentials never belong in these values.
class AppConfig {
  static const _api = String.fromEnvironment('API_BASE_URL');
  static const mapKey = String.fromEnvironment('GEOAPIFY_MAP_KEY');
  static const _style = String.fromEnvironment('MAP_STYLE_URL');
  static const demoBuild = bool.fromEnvironment(
    'DEMO_MODE',
    defaultValue: false,
  );
  static const demoPassword = String.fromEnvironment('DEMO_PASSWORD');
  static const demoOperatorEmail = 'operator@demo.sarathy.app';
  static const demoCrewPhones = ['9999000001', '9999000002'];

  static String get apiBaseUrl => _api.isNotEmpty
      ? _api.replaceFirst(RegExp(r'/$'), '')
      : (!kIsWeb && defaultTargetPlatform == TargetPlatform.android
            ? 'http://10.0.2.2:8000/api/v1'
            : 'http://localhost:8000/api/v1');

  static bool get usesHostedApi => Uri.parse(apiBaseUrl).scheme == 'https';

  static String get mapStyleUrl => _style.isNotEmpty
      ? _style
      : mapKey.isNotEmpty
      ? 'https://maps.geoapify.com/v1/styles/osm-bright/style.json?apiKey=${Uri.encodeComponent(mapKey)}'
      : 'https://tiles.openfreemap.org/styles/liberty';
}
