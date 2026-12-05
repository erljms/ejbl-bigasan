import 'package:flutter/foundation.dart';

/// Captures safe platform and access origin context for login/logout activity audits.
class DeviceContext {
  const DeviceContext._();

  static ({String platform, String deviceInfo, String locationLabel}) capture() {
    final osName = defaultTargetPlatform.name;
    if (kIsWeb) {
      final host = Uri.base.host;
      final location = host.isNotEmpty ? 'Web ($host)' : 'Web Browser';
      return (
        platform: 'Web PWA',
        deviceInfo: 'Browser ($osName)',
        locationLabel: location,
      );
    }

    final platformLabel =
        defaultTargetPlatform == TargetPlatform.android ? 'Android App' : osName;
    return (
      platform: platformLabel,
      deviceInfo: 'Flutter $osName client',
      locationLabel: 'EJBL Mobile App ($osName)',
    );
  }
}
