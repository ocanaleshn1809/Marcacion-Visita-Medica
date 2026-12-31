import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../core/config/app_config.dart';
import '../data/app_release_api.dart';
import '../domain/app_release.dart';

/// Avisa cuando hay una versión nueva, con la misma lógica que Interactive
/// Core: un aviso pequeño una sola vez por versión o, si es urgente, una
/// ventana obligatoria.
///
/// Android no puede cambiar la app sola como se recarga una página: actualizar
/// abre el enlace de descarga.
class AppUpdateController extends ChangeNotifier with WidgetsBindingObserver {
  AppUpdateController({
    required AppReleaseGateway gateway,
    required AnnouncedVersionStore store,
    this.installedVersion = AppConfig.appVersion,
  }) : _gateway = gateway,
       _store = store;

  static const _checkInterval = Duration(minutes: 5);
  static const _noticeTime = Duration(seconds: 8);

  final AppReleaseGateway _gateway;
  final AnnouncedVersionStore _store;
  final String installedVersion;

  AppRelease? _release;
  Timer? _checkTimer;
  Timer? _noticeTimer;
  bool _checking = false;
  bool _noticeVisible = false;
  bool _disposed = false;

  bool get isUrgent => _release?.isRequiredFor(installedVersion) ?? false;
  bool get isNoticeVisible => _noticeVisible && !isUrgent;

  /// Enlace para actualizar, mientras haya una versión nueva.
  Uri? get downloadUrl {
    final release = _release;
    if (release == null) return null;
    return isUrgent || release.isNewerThan(installedVersion)
        ? release.downloadUrl
        : null;
  }

  void start() {
    WidgetsBinding.instance.addObserver(this);
    _checkTimer = Timer.periodic(_checkInterval, (_) => check());
    check();
  }

  Future<void> check() async {
    final state = WidgetsBinding.instance.lifecycleState;
    if (_checking || (state != null && state != AppLifecycleState.resumed)) {
      return;
    }
    _checking = true;
    try {
      final release = await _gateway.latest();
      if (_disposed || release == null) return;
      _release = release;
      notifyListeners();
      if (!isUrgent && release.isNewerThan(installedVersion)) {
        await _announceOnce(release.version);
      }
    } catch (_) {
      // Sin señal o servidor caído: se intenta de nuevo en la próxima revisión.
    } finally {
      _checking = false;
    }
  }

  Future<void> _announceOnce(String version) async {
    try {
      if (await _store.read() == version) return;
      await _store.save(version);
    } catch (_) {
      // Sin almacenamiento se anuncia igual, una vez mientras siga abierta.
      if (_announcedHere == version) return;
    }
    if (_disposed) return;
    _announcedHere = version;
    _noticeVisible = true;
    notifyListeners();
    _noticeTimer?.cancel();
    _noticeTimer = Timer(_noticeTime, dismissNotice);
  }

  String? _announcedHere;

  void dismissNotice() {
    _noticeTimer?.cancel();
    if (!_noticeVisible) return;
    _noticeVisible = false;
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) check();
  }

  /// Con la ventana obligatoria, «Atrás» no cierra lo que hay debajo.
  @override
  Future<bool> didPopRoute() async => isUrgent;

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _checkTimer?.cancel();
    _noticeTimer?.cancel();
    super.dispose();
  }
}
