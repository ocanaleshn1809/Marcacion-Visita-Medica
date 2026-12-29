import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/common.dart';

/// La sesión ya no sirve: la única salida es volver al inicio de sesión.
class SessionExpiredDialog extends StatelessWidget {
  const SessionExpiredDialog({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        icon: CircleAvatar(
          backgroundColor: context.colors.warningSurface,
          foregroundColor: context.colors.warningInk,
          child: const Icon(Icons.lock_clock_outlined),
        ),
        title: const Text('Tu sesión expiró', textAlign: TextAlign.center),
        content: const SingleChildScrollView(
          child: Text(
            'Inicia sesión de nuevo para continuar. Si tenías una visita en '
            'curso, la encontrarás al entrar.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14),
          ),
        ),
        actions: [PrimaryButton(label: 'Reintentar', onPressed: onRetry)],
      ),
    );
  }
}
