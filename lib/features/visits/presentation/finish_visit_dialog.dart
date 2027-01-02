import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/flow_entrance.dart';
import '../../../core/utils/format_dates.dart';
import '../../../core/widgets/common.dart';
import '../data/visit_api.dart';
import '../domain/medical_visit.dart';
import '../domain/visit_evaluation.dart';
import 'visit_controller.dart';

/// Evaluación corta y confirmación para completar la visita en curso.
/// Devuelve el resumen cuando la visita quedó completada.
class FinishVisitDialog extends StatefulWidget {
  const FinishVisitDialog({super.key, required this.controller});

  final VisitController controller;

  @override
  State<FinishVisitDialog> createState() => _FinishVisitDialogState();
}

class _FinishVisitDialogState extends State<FinishVisitDialog> {
  late final ActiveVisit _active = widget.controller.activeVisit!;
  final _commentsController = TextEditingController();
  final _closingController = TextEditingController();
  final _errorKey = GlobalKey();

  CompletionForm? _form;
  String? _loadError;
  String? _submitError;
  bool _isSaving = false;
  bool _showErrors = false;

  int? _eventId;
  int? _levelId;
  int? _reasonId;
  int _rating = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _commentsController.dispose();
    _closingController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    CompletionForm? form;
    String? error;
    try {
      form = await widget.controller.loadCompletionForm();
    } on VisitException catch (exception) {
      error = exception.message;
    } catch (_) {
      error = 'No se pudo preparar la evaluación.';
    }
    if (!mounted) return;
    setState(() {
      _form = form;
      _eventId = form?.eventId;
      _closingController.text = form?.closingComment ?? '';
      _loadError = error;
    });
  }

  void _retry() {
    setState(() => _loadError = null);
    _load();
  }

  bool get _needsComment => _rating > 0 && _rating < VisitEvaluation.lowRating;

  String? get _eventError =>
      _eventId == null ? 'Selecciona el tipo de evento.' : null;

  String? get _levelError =>
      _levelId == null ? 'Selecciona la efectividad.' : null;

  String? get _reasonError =>
      _levelId != null && _reasonId == null ? 'Selecciona la razón.' : null;

  String? get _ratingError => _rating == 0 ? 'Califica al médico.' : null;

  String? get _commentError =>
      _needsComment &&
          _commentsController.text.trim().length < VisitEvaluation.minComment
      ? 'Explica la calificación baja con al menos '
            '${VisitEvaluation.minComment} caracteres.'
      : null;

  String? get _closingError => _closingController.text.trim().isEmpty
      ? 'Escribe el comentario de cierre.'
      : null;

  Future<void> _submit() async {
    final form = _form!;
    VisitEvaluation? evaluation;
    if (form.isPending) {
      if ([
        _eventError,
        _levelError,
        _reasonError,
        _ratingError,
        _commentError,
        _closingError,
      ].any((error) => error != null)) {
        setState(() => _showErrors = true);
        return;
      }
      evaluation = VisitEvaluation(
        eventId: _eventId!,
        reasonId: _reasonId!,
        rating: _rating,
        notes: _closingController.text.trim(),
        comments: _commentsController.text.trim(),
      );
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _isSaving = true;
      _submitError = null;
    });
    final summary = await widget.controller.finishVisit(evaluation);
    if (!mounted) return;
    if (summary != null) {
      Navigator.pop(context, summary);
      return;
    }
    setState(() {
      _isSaving = false;
      _submitError =
          widget.controller.takeError() ??
          'No fue posible finalizar la visita.';
    });
    showNotice(_errorKey);
  }

  @override
  Widget build(BuildContext context) {
    final form = _form;
    final block = (form?.isPending ?? false)
        ? widget.controller.completionBlock
        : null;
    final canSubmit =
        form != null && block == null && (form.isPending || form.isCompleted);
    return PopScope(
      canPop: !_isSaving,
      child: AlertDialog(
        title: const Text('Finalizar visita'),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_submitError case final message?) ...[
                  ErrorNotice(key: _errorKey, message: message),
                  const SizedBox(height: 16),
                ],
                InsetPanel(
                  children: [
                    InfoField(
                      icon: Icons.person_outline_rounded,
                      label: 'Médico',
                      value: _active.visit.doctorName,
                    ),
                    InfoField(
                      icon: Icons.timer_outlined,
                      label: 'Tiempo en la visita',
                      value: formatDuration(
                        widget.controller.now().difference(_active.startedAt),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_loadError case final message?)
                  ErrorNotice(message: message, onAction: _retry)
                else if (form == null)
                  const LoadingLine('Cargando la evaluación…')
                else if (block != null)
                  InfoNotice(block)
                else if (form.isPending)
                  FlowEntrance(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _evaluation(form),
                    ),
                  )
                else if (form.isCompleted)
                  const Text(
                    'Esta visita ya se completó en Interactive Core. '
                    'Solo se registrarán la hora y tu ubicación de salida.',
                    style: TextStyle(fontSize: 14),
                  )
                else
                  Text(
                    'La visita está «${form.visitStatus}» en Interactive Core '
                    'y ya no se puede completar desde la app.',
                    style: const TextStyle(fontSize: 14),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          if (_loadError == null && (form == null || canSubmit))
            DialogActions(
              confirmLabel: form?.isCompleted ?? false
                  ? 'Finalizar'
                  : 'Completar',
              busyLabel: 'Guardando…',
              busy: _isSaving,
              onConfirm: canSubmit ? _submit : null,
            )
          else
            OutlinedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cerrar'),
            ),
        ],
      ),
    );
  }

  List<Widget> _evaluation(CompletionForm form) => [
    _OptionField(
      label: '¿Qué tipo de evento se realizó?',
      hint: 'Selecciona el tipo de evento',
      options: form.events,
      value: _eventId,
      errorText: _showErrors ? _eventError : null,
      onChanged: _isSaving ? null : (value) => setState(() => _eventId = value),
    ),
    const SizedBox(height: 16),
    _OptionField(
      label: 'Efectividad de la visita',
      hint: 'Selecciona la efectividad',
      options: form.levels,
      value: _levelId,
      errorText: _showErrors ? _levelError : null,
      onChanged: _isSaving
          ? null
          : (value) => setState(() {
              if (value != _levelId) _reasonId = null;
              _levelId = value;
            }),
    ),
    if (_levelId != null) ...[
      const SizedBox(height: 16),
      FlowEntrance(
        key: ValueKey(_levelId),
        child: _OptionField(
          label: 'Razón',
          hint: 'Selecciona la razón',
          options: {
            for (final reason in form.reasons)
              if (reason.levelId == _levelId) reason.id: reason.name,
          },
          value: _reasonId,
          errorText: _showErrors ? _reasonError : null,
          onChanged: _isSaving
              ? null
              : (value) => setState(() => _reasonId = value),
        ),
      ),
    ],
    const SizedBox(height: 16),
    const FieldLabel('Calificación del médico'),
    _RatingInput(
      value: _rating,
      errorText: _showErrors ? _ratingError : null,
      onChanged: _isSaving ? null : (value) => setState(() => _rating = value),
    ),
    if (_rating > 0) ...[
      const SizedBox(height: 16),
      FlowEntrance(
        child: MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FieldLabel(
                _needsComment
                    ? 'Comentarios sobre el médico'
                    : 'Comentarios sobre el médico (opcional)',
              ),
              TextField(
                controller: _commentsController,
                enabled: !_isSaving,
                minLines: 2,
                maxLines: 4,
                maxLength: VisitEvaluation.maxComment,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) {
                  if (_showErrors) setState(() {});
                },
                decoration: InputDecoration(
                  counterText: '',
                  hintText: _needsComment
                      ? 'Explica el motivo de la calificación'
                      : null,
                  errorText: _showErrors ? _commentError : null,
                ),
              ),
            ],
          ),
        ),
      ),
    ],
    const SizedBox(height: 16),
    MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FieldLabel('Comentario de cierre'),
          TextField(
            controller: _closingController,
            enabled: !_isSaving,
            minLines: 2,
            maxLines: 4,
            maxLength: VisitEvaluation.maxClosingComment,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) {
              if (_showErrors) setState(() {});
            },
            decoration: InputDecoration(
              hintText: 'Resultados, acuerdos o pendientes de la visita',
              errorText: _showErrors ? _closingError : null,
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: 12),
    const Text(
      'La visita quedará completada en Interactive Core, con la hora y tu '
      'ubicación actual. No podrás deshacerlo desde la app.',
      style: TextStyle(fontSize: 14),
    ),
  ];
}

class _OptionField extends StatelessWidget {
  const _OptionField({
    required this.label,
    required this.hint,
    required this.options,
    required this.value,
    required this.onChanged,
    this.errorText,
  });

  final String label;
  final String hint;
  final Map<int, String> options;
  final int? value;
  final ValueChanged<int?>? onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(label),
        DropdownButtonFormField<int>(
          initialValue: value,
          isExpanded: true,
          // Las opciones largas usan los renglones que necesiten.
          itemHeight: null,
          isDense: false,
          hint: Text(hint, maxLines: 1, overflow: TextOverflow.ellipsis),
          decoration: InputDecoration(
            errorText: errorText,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          ),
          selectedItemBuilder: (context) => [
            for (final name in options.values)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(name, style: const TextStyle(height: 1.25)),
              ),
          ],
          items: [
            for (final MapEntry(:key, value: name) in options.entries)
              DropdownMenuItem(
                value: key,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(name),
                ),
              ),
          ],
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _RatingInput extends StatelessWidget {
  const _RatingInput({
    required this.value,
    required this.onChanged,
    this.errorText,
  });

  static const _max = 5;

  final int value;
  final ValueChanged<int>? onChanged;
  final String? errorText;

  /// Mismos nombres que Interactive Core.
  String get _label => switch (value) {
    5 => 'Excelente',
    >= VisitEvaluation.lowRating => 'Bueno',
    _ => 'Necesita mejorar',
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var star = 1; star <= _max; star++)
              Semantics(
                selected: star == value,
                child: IconButton(
                  tooltip: star == 1 ? '1 estrella' : '$star estrellas',
                  onPressed: onChanged == null ? null : () => onChanged!(star),
                  iconSize: 34,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 48,
                    height: 48,
                  ),
                  color: star <= value ? colors.brandInk : colors.textMuted,
                  icon: AnimatedSwitcher(
                    duration: AppMotion.of(context, AppMotion.quick),
                    switchInCurve: AppMotion.enter,
                    transitionBuilder: (child, animation) =>
                        ScaleTransition(scale: animation, child: child),
                    child: Icon(
                      key: ValueKey(star <= value),
                      star <= value
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (value > 0)
          Text(
            '$value de $_max · $_label',
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          )
        else if (errorText case final message?)
          Text(message, style: TextStyle(color: colors.danger, fontSize: 12)),
      ],
    );
  }
}
