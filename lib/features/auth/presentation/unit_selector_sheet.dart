import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../domain/auth_models.dart';
import 'auth_controller.dart';

class UnitSelectorSheet extends StatelessWidget {
  const UnitSelectorSheet({super.key, required this.controller});

  final AuthController controller;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Selecciona tu unidad de trabajo',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'Elige la unidad y el rol con el que trabajarás hoy.',
                style: TextStyle(color: context.colors.textMuted, fontSize: 14),
              ),
              if (controller.errorMessage case final message?) ...[
                const SizedBox(height: 16),
                ErrorNotice(message: message),
              ],
              const SizedBox(height: 18),
              ...controller.availableUnits.map(
                (access) => _AccessTile(
                  access: access,
                  enabled: !controller.isBusy,
                  onTap: () async {
                    final navigator = Navigator.of(context);
                    final selected = await controller.chooseUnit(access);
                    if (selected && navigator.mounted) navigator.pop();
                  },
                ),
              ),
              if (controller.isBusy)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: LinearProgressIndicator(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccessTile extends StatelessWidget {
  const _AccessTile({required this.access, required this.enabled, this.onTap});

  final UnitAccess access;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        enabled: enabled,
        onTap: onTap,
        tileColor: context.colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: context.colors.border),
        ),
        title: Text(
          access.unitName,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(access.roleName),
        trailing: Icon(
          Icons.chevron_right_rounded,
          color: context.colors.iconMuted,
        ),
      ),
    );
  }
}
