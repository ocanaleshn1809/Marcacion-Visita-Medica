import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/flow_entrance.dart';
import '../../../core/widgets/common.dart';
import 'app_update_controller.dart';

const _openFailure =
    'No se pudo abrir la descarga. Revisa tu conexión e inténtalo de nuevo.';

Future<bool> openDownload(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// Dibuja el aviso o la ventana de actualización encima de toda la app,
/// también sobre el acceso y sobre otras ventanas abiertas.
class AppUpdateLayer extends StatelessWidget {
  const AppUpdateLayer({
    super.key,
    required this.controller,
    required this.child,
  });

  final AppUpdateController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      child: child,
      builder: (context, child) {
        final urgent = controller.isUrgent;
        return Stack(
          children: [
            // Siempre en el mismo lugar del árbol para no perder la pantalla.
            ExcludeFocus(
              excluding: urgent,
              child: ExcludeSemantics(excluding: urgent, child: child),
            ),
            if (urgent) ...[
              const ModalBarrier(dismissible: false, color: Colors.black54),
              FlowEntrance(
                child: _RequiredUpdate(uri: controller.downloadUrl!),
              ),
            ] else if (controller.isNoticeVisible)
              Align(
                alignment: Alignment.bottomCenter,
                child: FlowEntrance(
                  duration: AppMotion.emphasis,
                  distance: AppMotion.emphasisDistance,
                  child: _UpdateNotice(
                    hasDownload: controller.downloadUrl != null,
                    onDismiss: controller.dismissNotice,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _UpdateNotice extends StatelessWidget {
  const _UpdateNotice({required this.hasDownload, required this.onDismiss});

  final bool hasDownload;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          12,
          12,
          12,
          12 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Semantics(
          liveRegion: true,
          child: Material(
            color: colors.surface,
            elevation: 6,
            shape: RoundedRectangleBorder(
              side: BorderSide(color: colors.border),
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(Icons.system_update_rounded, color: colors.brandInk),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hay una versión nueva de Core Visit Point',
                          style: TextStyle(
                            color: colors.textStrong,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (hasDownload)
                          Text(
                            'Actualízala cuando puedas desde la pantalla principal.',
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: onDismiss,
                    child: const Text('Entendido'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RequiredUpdate extends StatefulWidget {
  const _RequiredUpdate({required this.uri});

  final Uri uri;

  @override
  State<_RequiredUpdate> createState() => _RequiredUpdateState();
}

class _RequiredUpdateState extends State<_RequiredUpdate> {
  bool _failed = false;

  Future<void> _update() async {
    setState(() => _failed = false);
    final opened = await openDownload(widget.uri);
    if (mounted) setState(() => _failed = !opened);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: CircleAvatar(
        backgroundColor: context.colors.brandSurface,
        foregroundColor: context.colors.brandInk,
        child: const Icon(Icons.system_update_rounded),
      ),
      title: const Text(
        'Hay una versión nueva de Core Visit Point',
        textAlign: TextAlign.center,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Para seguir trabajando debes actualizar. Si tienes una visita '
              'en curso, la encontrarás al volver a entrar.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14),
            ),
            if (_failed) ...[
              const SizedBox(height: 14),
              const ErrorNotice(message: _openFailure),
            ],
          ],
        ),
      ),
      actions: [PrimaryButton(label: 'Actualizar ahora', onPressed: _update)],
    );
  }
}

/// Sección fija del inicio mientras haya una versión nueva: el aviso pequeño
/// solo sale una vez.
class UpdateSection extends StatelessWidget {
  const UpdateSection({super.key, required this.uri});

  final Uri uri;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.system_update_rounded, color: colors.brandInk),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hay una versión nueva de Core Visit Point',
                      style: TextStyle(
                        color: colors.textStrong,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Instálala para tener los cambios más recientes.',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              if (await openDownload(uri)) return;
              messenger.showSnackBar(
                const SnackBar(content: Text(_openFailure)),
              );
            },
            child: const Text('Actualizar'),
          ),
        ],
      ),
    );
  }
}
