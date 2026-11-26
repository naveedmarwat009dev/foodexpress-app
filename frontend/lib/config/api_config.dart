import 'package:flutter/foundation.dart';

/// Where the Rust API lives.
///
/// * Chrome / Windows / macOS / iOS simulator -> http://localhost:8080/api
/// * Android emulator                          -> http://10.0.2.2:8080/api
/// * Real phone: run with
///   `flutter run --dart-define=API_URL=http://<your-PC-IP>:8080/api`
class ApiConfig {
  static const String _override = String.fromEnvironment('API_URL');

  static String get baseUrl {
    if (_override.isNotEmpty) return _override;
    if (kIsWeb) return 'http://localhost:8080/api';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080/api';
    }
    return 'http://localhost:8080/api';
  }

  static const Duration timeout = Duration(seconds: 15);
  static const Duration orderPollInterval = Duration(seconds: 5);
}
