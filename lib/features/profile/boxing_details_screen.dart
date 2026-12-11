import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/localization/app_locale.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/brio_art.dart';
import '../../core/ui/brio_ui.dart';
import '../../core/network/api_client.dart';
import '../social/screens/social_feed_screen.dart' show openBrioProfile;
import 'profile_models.dart';
import 'profile_service.dart';
import 'weight_input.dart';

/// Full boxing details behind the ••• control: physical details, record
/// split, sparring offer and every completed fight. The owner can edit.
class BoxingDetailsScreen extends StatefulWidget {
  const BoxingDetailsScreen({
    super.key,
    required this.userId,
    required this.displayName,
    this.initial,
    this.editable = false,
  });

  final String userId;
  final String displayName;
  final BoxingDetails? initial;
  final bool editable;

  @override
  State<BoxingDetailsScreen> createState() => _BoxingDetailsScreenState();
}

class _BoxingDetailsScreenState extends State<BoxingDetailsScreen> {
  final ProfileService _service = ProfileService();
  BoxingDetails? _details;
  List<FightResult>? _fights;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _details = widget.initial;
    _load();
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait<Object?>([
        _service.boxing(widget.userId),
        _service.fights(widget.userId).catchError((_) => <FightResult>[]),
      ]);
      if (!mounted) return;
      setState(() {
        _details = results[0] as BoxingDetails? ?? _details;
        _fights = results[1] as List<FightResult>;
      });
    } catch (_) {
      if (mounted) setState(() => _fights ??= const <FightResult>[]);
    }
  }

  Future<void> _edit() async {
    final d = _details;
    if (d == null) return;
    var levelChanged = false;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _EditBoxingSheet(
        details: d,
        service: _service,
        onLevelChanged: () => levelChanged = true,
      ),
    );
    if (saved == true || levelChanged) {
      _changed = true;
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _details;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: BrioText(tr('Boxing details', 'Detalles de boxeo')),
          actions: [
            if (widget.editable && d != null)
              TextButton.icon(
                onPressed: _edit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: BrioOneLine(tr('Edit', 'Editar')),
              ),
          ],
        ),
        body: d == null
            ? Center(
                child: BrioEmptyState(
                  icon: Icons.sports_mma_rounded,
                  title: tr('No boxing details', 'Sin detalles de boxeo'),
                  message: tr(
                    'This account is not a boxer profile.',
                    'Esta cuenta no es un perfil de boxeador.',
                  ),
                ),
              )
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  children: [
                    BrioArtPanel(
                      radius: 20,
                      motif: BrioArtMotif.belt,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          BrioText(
                            widget.displayName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          BrioText(
                            [
                              if (d.weightClass != null)
                                translateUi(d.weightClass!),
                              if (d.boxingLevel != null)
                                translateUi(d.boxingLevel!),
                            ].join(' · '),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: BrioStat(
                                  value: '${d.record.wins}',
                                  label: tr('Wins', 'Victorias'),
                                  light: true,
                                ),
                              ),
                              Expanded(
                                child: BrioStat(
                                  value: '${d.record.losses}',
                                  label: tr('Losses', 'Derrotas'),
                                  light: true,
                                ),
                              ),
                              Expanded(
                                child: BrioStat(
                                  value: '${d.record.draws}',
                                  label: tr('Draws', 'Empates'),
                                  light: true,
                                ),
                              ),
                              Expanded(
                                child: BrioStat(
                                  value: '${d.record.kos}',
                                  label: 'KO',
                                  light: true,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    BrioSectionTitle(tr('Physical', 'Físico')),
                    BrioCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          _Row(tr('Weight', 'Peso'), d.weightLabel),
                          _Row(
                            tr('Weight class', 'Categoría'),
                            d.weightClass == null
                                ? null
                                : translateUi(d.weightClass!),
                          ),
                          _Row(tr('Height', 'Estatura'), d.height),
                          _Row(
                            tr('Stance', 'Guardia'),
                            d.stance == null ? null : _stance(d.stance!),
                          ),
                          _Row(
                            tr('Age division', 'División de edad'),
                            d.ageDivision,
                            last: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    BrioSectionTitle(
                      tr('Team & location', 'Equipo y ubicación'),
                    ),
                    BrioCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          // GT-UAT-008: an accepted team links to the
                          // trainer's profile; otherwise the typed text.
                          if (d.affiliation != null) ...[
                            _LinkRow(
                              label: tr('Trainer', 'Entrenador'),
                              value: d.affiliation!.trainerName,
                              onTap: () => openBrioProfile(
                                context,
                                d.affiliation!.trainerUserId,
                              ),
                            ),
                            _LinkRow(
                              label: tr('Gym', 'Gimnasio'),
                              value:
                                  d.affiliation!.gymName ?? (d.gym ?? ''),
                              onTap: () => openBrioProfile(
                                context,
                                d.affiliation!.trainerUserId,
                              ),
                            ),
                          ] else ...[
                            _Row(tr('Gym', 'Gimnasio'), d.gym),
                            _Row(tr('Trainer', 'Entrenador'), d.trainer),
                          ],
                          _Row(
                            tr('Location', 'Ubicación'),
                            d.location,
                            last: true,
                          ),
                        ],
                      ),
                    ),
                    if (d.amateurRecord != null ||
                        d.professionalRecord != null) ...[
                      const SizedBox(height: 18),
                      BrioSectionTitle(tr('Record', 'Récord')),
                      BrioCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: [
                            if (d.amateurRecord != null)
                              _Row(
                                tr('Amateur (W–L–D)', 'Amateur (G–P–E)'),
                                d.amateurRecord!.wld,
                              ),
                            _Row(
                              tr('Professional (W–L–D)', 'Profesional (G–P–E)'),
                              d.professionalRecord?.wld,
                              last: true,
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (d.priceLabel != null) ...[
                      const SizedBox(height: 18),
                      BrioSectionTitle(tr('Paid sparring', 'Sparring pagado')),
                      BrioCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: [
                            _Row(tr('Price', 'Precio'), d.priceLabel),
                            _Row(
                              tr('Rounds included', 'Rounds incluidos'),
                              d.sparringRounds?.toString(),
                              last: true,
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    BrioSectionTitle(
                      tr('Fight history', 'Historial de peleas'),
                    ),
                    _fightsSection(),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _fightsSection() {
    final fights = _fights;
    if (fights == null) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (fights.isEmpty) {
      return BrioCard(
        child: BrioText(
          tr(
            'No Brio fights recorded yet. Results appear here after an event records them.',
            'Aún no hay peleas registradas en Brio. Los resultados aparecen aquí cuando un evento los registra.',
          ),
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
      );
    }
    return Column(
      children: [
        for (final f in fights)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: BrioCard(
              child: Row(
                children: [
                  _ResultBadge(f.result),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        BrioText(
                          f.opponentName == null
                              ? tr('Opponent', 'Rival')
                              : 'vs ${f.opponentName}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        BrioText(
                          [
                            if (f.method != null) f.method!,
                            if (f.round != null) 'R${f.round}',
                            if (f.eventName != null) f.eventName!,
                          ].join(' · '),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (f.date != null)
                    BrioText(
                      '${f.date!.day}/${f.date!.month}/${f.date!.year}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  String _stance(String s) {
    switch (s.toLowerCase()) {
      case 'orthodox':
        return tr('Orthodox', 'Ortodoxa');
      case 'southpaw':
        return tr('Southpaw', 'Zurda');
      case 'switch':
        return tr('Switch', 'Cambiante');
      default:
        return s;
    }
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.last = false});
  final String label;
  final String? value;
  final bool last;

  @override
  Widget build(BuildContext context) => BrioInfoRow(
    label: label,
    value: value,
    divider: !last,
    emptyText: tr('Not added', 'Sin agregar'),
  );
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.label, required this.value, required this.onTap});
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: value.trim().isEmpty ? null : onTap,
    child: BrioInfoRow(
      label: label,
      divider: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Flexible(
            child: BrioText(
              value.trim().isEmpty ? tr('Not added', 'Sin agregar') : value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 4),
          const Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: AppColors.primary,
          ),
        ],
      ),
    ),
  );
}

class _ResultBadge extends StatelessWidget {
  const _ResultBadge(this.result);
  final String result;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (result) {
      'WIN' => (tr('W', 'G'), AppColors.success),
      'LOSS' => (tr('L', 'P'), AppColors.error),
      'DRAW' => (tr('D', 'E'), AppColors.textSecondary),
      _ => ('NC', AppColors.textMuted),
    };
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: BrioText(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w900,
          fontSize: 15,
        ),
      ),
    );
  }
}

/// Section label inside the edit sheet.
class _SheetSection extends StatelessWidget {
  const _SheetSection(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: BrioText(
      title,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w800,
        color: AppColors.textSecondary,
        letterSpacing: .2,
      ),
    ),
  );
}

/// Owner edit: physical details, then team (gym, trainer) and location.
class _EditBoxingSheet extends StatefulWidget {
  const _EditBoxingSheet({
    required this.details,
    required this.service,
    required this.onLevelChanged,
  });
  final BoxingDetails details;
  final ProfileService service;

  /// Called once the move to Professional is saved (even if the sheet is
  /// then closed without pressing Save).
  final VoidCallback onLevelChanged;

  @override
  State<_EditBoxingSheet> createState() => _EditBoxingSheetState();
}

class _EditBoxingSheetState extends State<_EditBoxingSheet> {
  final _form = GlobalKey<FormState>();
  late final _height = TextEditingController(text: widget.details.height ?? '');
  late final _gym = TextEditingController(text: widget.details.gym ?? '');
  late final _trainer = TextEditingController(
    text: widget.details.trainer ?? '',
  );
  late final _city = TextEditingController(text: widget.details.city ?? '');
  late final _state = TextEditingController(text: widget.details.state ?? '');
  late final _country = TextEditingController(
    text: widget.details.country ?? '',
  );
  late WeightEntry _weight = WeightEntry(
    value: widget.details.weightValue,
    unit: widget.details.weightUnit ?? 'KG',
  );
  late String? _class = widget.details.weightClass;
  late String? _stance = widget.details.stance?.toLowerCase();

  /// PR-UAT-V4-006: Amateur → Professional only, never back.
  late bool _isProfessional = (widget.details.boxingLevel ?? '')
      .toLowerCase()
      .contains('professional');
  bool _savingLevel = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _height.dispose();
    _gym.dispose();
    _trainer.dispose();
    _city.dispose();
    _state.dispose();
    _country.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.updateBoxerDetails({
        'height': _height.text.trim(),
        'weightValue': _weight.value,
        'weightUnit': _weight.unit,
        if (_class != null) 'weightClass': _class,
        if (_stance != null) 'stance': _stance,
        // UAT V2-003: team and location are editable here too.
        'gym': _gym.text.trim(),
        'trainer': _trainer.text.trim(),
        'city': _city.text.trim(),
        'state': _state.text.trim(),
        'country': _country.text.trim(),
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      // Keep everything typed; just say what went wrong.
      if (mounted) {
        setState(
          () => _error = e is ApiException
              ? translateUi(e.message)
              : tr(
                  'Could not save. Check your connection and try again.',
                  'No se pudo guardar. Revisa tu conexión e inténtalo de nuevo.',
                ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _becomeProfessional() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(
          Icons.workspace_premium_rounded,
          color: AppColors.goldDark,
          size: 34,
        ),
        title: BrioText(tr('Become professional?', '¿Pasar a profesional?')),
        content: BrioText(
          tr(
            'This change is permanent. Once you are Professional you cannot go back to Amateur. Your amateur record stays on your profile.',
            'Este cambio es permanente. Una vez que seas Profesional no podrás volver a Amateur. Tu récord amateur se mantiene en tu perfil.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: BrioText(tr('Cancel', 'Cancelar')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: BrioText(tr('Yes, become professional', 'Sí, pasar a profesional')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _savingLevel = true;
      _error = null;
    });
    try {
      await widget.service.updateBoxerDetails({
        'boxingLevel': 'Professional',
        'confirmProfessional': true,
      });
      if (!mounted) return;
      setState(() {
        _isProfessional = true;
      });
      widget.onLevelChanged();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: BrioText(
              tr('You are now Professional.', 'Ahora eres Profesional.'),
            ),
          ),
        );
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is ApiException
              ? translateUi(e.message)
              : tr(
                  'Could not save. Check your connection and try again.',
                  'No se pudo guardar. Revisa tu conexión e inténtalo de nuevo.',
                ),
        );
      }
    } finally {
      if (mounted) setState(() => _savingLevel = false);
    }
  }

  Widget _levelSection() => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              _isProfessional
                  ? Icons.lock_outline_rounded
                  : Icons.sports_mma_rounded,
              size: 18,
              color: AppColors.textSecondary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: BrioText(
                _isProfessional
                    ? tr('Professional', 'Profesional')
                    : tr('Amateur', 'Amateur'),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        BrioText(
          _isProfessional
              ? tr(
                  'Professional is permanent and can’t be changed back to Amateur.',
                  'Profesional es permanente y no se puede volver a Amateur.',
                )
              : tr(
                  'You can move up to Professional once. It can’t be undone.',
                  'Puedes pasar a Profesional una sola vez. No se puede deshacer.',
                ),
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textSecondary,
            height: 1.4,
          ),
        ),
        if (!_isProfessional) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _savingLevel || _saving ? null : _becomeProfessional,
            icon: _savingLevel
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.workspace_premium_outlined, size: 18),
            label: BrioOneLine(tr('Become professional', 'Pasar a profesional')),
          ),
        ],
      ],
    ),
  );

  Widget _field(TextEditingController c, String label, IconData icon) =>
      TextFormField(
        controller: c,
        textCapitalization: TextCapitalization.words,
        inputFormatters: [LengthLimitingTextInputFormatter(120)],
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 20),
        ),
      );

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      left: 20,
      right: 20,
      top: 18,
      bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
    ),
    child: Form(
      key: _form,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            BrioText(
              tr('Edit boxing details', 'Editar detalles de boxeo'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            _SheetSection(tr('Level', 'Nivel')),
            _levelSection(),
            const SizedBox(height: 20),
            _SheetSection(tr('Physical', 'Físico')),
            WeightInput(initial: _weight, onChanged: (w) => _weight = w),
            const SizedBox(height: 12),
            TextFormField(
              controller: _height,
              decoration: InputDecoration(
                labelText: tr('Height (optional)', 'Estatura (opcional)'),
                hintText: tr('e.g. 175 cm', 'ej. 175 cm'),
              ),
              inputFormatters: [LengthLimitingTextInputFormatter(20)],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: kWeightClasses.contains(_class) ? _class : null,
              decoration: InputDecoration(
                labelText: tr('Weight class', 'Categoría de peso'),
              ),
              items: [
                for (final c in kWeightClasses)
                  DropdownMenuItem(value: c, child: BrioText(translateUi(c))),
              ],
              onChanged: (v) => setState(() => _class = v),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue:
                  const ['orthodox', 'southpaw', 'switch'].contains(_stance)
                  ? _stance
                  : null,
              decoration: InputDecoration(labelText: tr('Stance', 'Guardia')),
              items: [
                DropdownMenuItem(
                  value: 'orthodox',
                  child: BrioText(tr('Orthodox', 'Ortodoxa')),
                ),
                DropdownMenuItem(
                  value: 'southpaw',
                  child: BrioText(tr('Southpaw', 'Zurda')),
                ),
                DropdownMenuItem(
                  value: 'switch',
                  child: BrioText(tr('Switch', 'Cambiante')),
                ),
              ],
              onChanged: (v) => setState(() => _stance = v),
            ),
            const SizedBox(height: 20),
            _SheetSection(tr('Team & location', 'Equipo y ubicación')),
            _field(_gym, tr('Gym', 'Gimnasio'), Icons.fitness_center_rounded),
            const SizedBox(height: 12),
            _field(_trainer, tr('Trainer', 'Entrenador'), Icons.sports_rounded),
            const SizedBox(height: 12),
            _field(_city, tr('City', 'Ciudad'), Icons.place_outlined),
            const SizedBox(height: 12),
            _field(_state, tr('State', 'Estado'), Icons.map_outlined),
            const SizedBox(height: 12),
            _field(_country, tr('Country', 'País'), Icons.public_rounded),
            if (_error != null) ...[
              const SizedBox(height: 12),
              BrioText(_error!, style: const TextStyle(color: AppColors.error)),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: BrioText(
                _saving ? tr('Saving…', 'Guardando…') : tr('Save', 'Guardar'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
