import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/app_config.dart';
import '../domain/app_release.dart';

abstract interface class AppReleaseGateway {
  /// Null si el servidor todavía no informa la versión.
  Future<AppRelease?> latest();
}

class AppReleaseApi implements AppReleaseGateway {
  AppReleaseApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  @override
  Future<AppRelease?> latest() async {
    final response = await _client
        .get(
          Uri.parse('${AppConfig.apiBaseUrl}/mobile-app/version'),
          headers: const {'Accept': 'application/json'},
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) return null;
    final body = jsonDecode(utf8.decode(response.bodyBytes));
    return body is Map<String, dynamic> ? AppRelease.fromJson(body) : null;
  }
}

/// Recuerda qué versión ya se anunció: el aviso sale una sola vez.
abstract interface class AnnouncedVersionStore {
  Future<String?> read();
  Future<void> save(String version);
}

class SecureAnnouncedVersionStore implements AnnouncedVersionStore {
  const SecureAnnouncedVersionStore();

  static const _storage = FlutterSecureStorage(aOptions: AndroidOptions());
  static const _key = 'mercurius_announced_version';

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> save(String version) =>
      _storage.write(key: _key, value: version);
}
