/// Versión publicada de la app, según el servidor.
class AppRelease {
  const AppRelease({required this.version, this.minVersion, this.downloadUrl});

  factory AppRelease.fromJson(Map<String, dynamic> json) {
    final url = Uri.tryParse('${json['download_url'] ?? ''}');
    return AppRelease(
      version: _text(json['version']) ?? '',
      minVersion: _text(json['min_version']),
      downloadUrl: url != null && url.isScheme('https') && url.host.isNotEmpty
          ? url
          : null,
    );
  }

  final String version;

  /// Las versiones anteriores a esta no pueden seguir sin actualizar.
  final String? minVersion;
  final Uri? downloadUrl;

  bool isNewerThan(String installed) => _isOlder(installed, version);

  /// Sin enlace de descarga nunca bloquea: no habría forma de salir.
  bool isRequiredFor(String installed) =>
      downloadUrl != null && _isOlder(installed, minVersion ?? '');

  static String? _text(Object? value) {
    final text = value is String ? value.trim() : '';
    return text.isEmpty ? null : text;
  }

  /// Compara por números (1.10 es posterior a 1.9). Una versión mal escrita
  /// no avisa nada.
  static bool _isOlder(String installed, String other) {
    final a = _parts(installed), b = _parts(other);
    if (a == null || b == null) return false;
    for (var i = 0; i < 3; i++) {
      if (a[i] != b[i]) return a[i] < b[i];
    }
    return false;
  }

  static List<int>? _parts(String version) {
    final match = RegExp(
      r'^(\d{1,9})\.(\d{1,9})(?:\.(\d{1,9}))?(?:\+\d+)?$',
    ).firstMatch(version);
    if (match == null) return null;
    return [for (var i = 1; i <= 3; i++) int.parse(match[i] ?? '0')];
  }
}
