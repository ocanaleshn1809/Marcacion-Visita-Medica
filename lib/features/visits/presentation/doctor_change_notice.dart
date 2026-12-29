import 'package:flutter/material.dart';

import '../../../core/utils/format_dates.dart';
import '../../../core/widgets/common.dart';
import '../domain/visit_details.dart';

/// Avisa que el coordinador cambió el médico de la visita.
class DoctorChangeNotice extends StatelessWidget {
  const DoctorChangeNotice(this.change, {super.key, this.showAuthor = false});

  final DoctorChange change;

  /// Agrega quién hizo el cambio y cuándo.
  final bool showAuthor;

  @override
  Widget build(BuildContext context) {
    final author = [
      if (change.changedBy case final name?) 'por $name',
      if (change.changedAt case final date?) 'el ${formatDateTime(date)}',
    ].join(' ');
    return InfoNotice(
      [
        'Cambio de médico',
        if (change.previousDoctor case final name?) 'Antes: $name',
        if (change.reason case final reason?) 'Motivo: $reason',
        if (showAuthor && author.isNotEmpty) 'Cambiado $author',
      ].join('\n'),
      icon: Icons.swap_horiz_rounded,
    );
  }
}
