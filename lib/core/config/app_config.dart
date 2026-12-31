abstract final class AppConfig {
  /// La misma de pubspec.yaml: se compara con la publicada para avisar que hay
  /// una versión nueva (una prueba revisa que coincidan).
  static const appVersion = '1.0.0';

  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://staging-back.interactivecore.app/api/v1',
  );
}
