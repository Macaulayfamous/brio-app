import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';

import '../../../../core/theme/app_colors.dart';
import '../../models/event_match.dart';
import '../../models/event_weigh_in.dart';
import '../../services/event_match_service.dart';
import '../../services/event_weigh_in_service.dart';

class EventWeighInsScreen extends StatefulWidget {
  const EventWeighInsScreen({
    required this.eventId,
    required this.eventName,
    required this.eventStatus,
    super.key,
  });

  final String eventId;
  final String eventName;
  final String eventStatus;

  @override
  State<EventWeighInsScreen> createState() => _EventWeighInsScreenState();
}

class _EventWeighInsScreenState extends State<EventWeighInsScreen> {
  late final EventMatchService _matchService;
  late final EventWeighInService _weighInService;

  List<EventMatch> _matches = const [];
  List<EventWeighIn> _weighIns = const [];
  String _weighInMode = 'EVENT_DAY_ONLY';
  String _activeWeighInType = 'EVENT_DAY';
  double _toleranceKg = 0;
  Map<String, dynamic> _preEventWindow = const {};
  Map<String, dynamic> _eventDayWindow = const {};
  bool _isLoading = true;
  String? _savingKey;
  String? _error;

  bool get _canEdit {
    return const {
      'DRAFT',
      'PUBLISHED',
      'REGISTRATION_OPEN',
      'REGISTRATION_CLOSED',
    }.contains(widget.eventStatus.toUpperCase());
  }

  @override
  void initState() {
    super.initState();
    _matchService = EventMatchService();
    _weighInService = EventWeighInService();
    _load();
  }

  @override
  void dispose() {
    _matchService.dispose();
    _weighInService.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final results = await Future.wait<dynamic>([
        _matchService.getEventMatches(eventId: widget.eventId),
        _weighInService.getEventWeighInData(widget.eventId),
      ]);
      final matches =
          (results[0] as List<EventMatch>)
              .where(
                (match) => const {
                  'CONFIRMED',
                  'SCHEDULED',
                  'READY',
                }.contains(match.status.toUpperCase()),
              )
              .toList()
            ..sort(
              (first, second) => (first.fightOrder ?? 999999).compareTo(
                second.fightOrder ?? 999999,
              ),
            );

      if (!mounted) return;
      setState(() {
        _matches = matches;
        final weighInData = results[1] as EventWeighInData;
        _weighIns = weighInData.weighIns;
        _weighInMode = weighInData.mode;
        _toleranceKg = weighInData.toleranceKg;
        _preEventWindow = weighInData.preEventWindow;
        _eventDayWindow = weighInData.eventDayWindow;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = _errorMessage(error);
      });
    }
  }

  EventWeighIn? _recordFor(String matchId, String boxerUserId) {
    for (final record in _weighIns) {
      if (record.eventMatchId == matchId &&
          record.boxerUserId == boxerUserId &&
          record.weighInType == _activeWeighInType) {
        return record;
      }
    }
    return null;
  }

  Future<void> _openEntry(EventMatch match, EventMatchFighter fighter) async {
    if (!_canEdit || _savingKey != null) return;
    final existing = _recordFor(match.eventMatchId, fighter.boxerUserId);
    final result = await showModalBottomSheet<_WeighInInput>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (_) => _WeighInForm(
        fighterName: fighter.boxer.displayName,
        agreedWeightKg: match.contractedWeightKg > 0
            ? match.contractedWeightKg
            : fighter.division.weightKg,
        existing: existing,
        toleranceKg: _toleranceKg,
      ),
    );
    if (result == null) return;

    final key = '${match.eventMatchId}#${fighter.boxerUserId}';
    setState(() => _savingKey = key);
    try {
      final saved = await _weighInService.saveWeighIn(
        eventId: widget.eventId,
        eventMatchId: match.eventMatchId,
        boxerUserId: fighter.boxerUserId,
        measuredWeight: result.measuredWeight,
        unit: result.unit,
        notes: result.notes,
        weighInType: _activeWeighInType,
      );

      if (!mounted) return;
      setState(() {
        _weighIns = [
          ..._weighIns.where((item) => item.weighInId != saved.weighInId),
          saved,
        ];
      });
      _showMessage(
        existing == null ? 'Weigh-in recorded.' : 'Weigh-in corrected.',
      );
    } catch (error) {
      if (mounted) _showMessage(_errorMessage(error));
    } finally {
      if (mounted) setState(() => _savingKey = null);
    }
  }

  String _errorMessage(Object error) {
    final message = error.toString().replaceFirst('ApiException: ', '').trim();
    return message.isEmpty ? 'Something went wrong.' : message;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: BrioText(message)));
  }

  @override
  Widget build(BuildContext context) {
    final completed = _matches.fold<int>(
      0,
      (count, match) =>
          count +
          (_recordFor(match.eventMatchId, match.fighterA.boxerUserId) == null
              ? 0
              : 1) +
          (_recordFor(match.eventMatchId, match.fighterB.boxerUserId) == null
              ? 0
              : 1),
    );
    final total = _matches.length * 2;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: AppColors.background,
        title: const BrioText(
          'Official weigh-ins',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _error != null
          ? _ErrorState(message: _error!, onRetry: _load)
          : RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 34),
                children: [
                  _SummaryCard(
                    eventName: widget.eventName,
                    completed: completed,
                    total: total,
                  ),
                  if (_weighInMode == 'PRE_EVENT_AND_EVENT_DAY') ...[
                    const SizedBox(height: 12),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'PRE_EVENT',
                          label: BrioText('Pre-event'),
                        ),
                        ButtonSegment(
                          value: 'EVENT_DAY',
                          label: BrioText('Event day'),
                        ),
                      ],
                      selected: <String>{_activeWeighInType},
                      onSelectionChanged: (selection) {
                        setState(() => _activeWeighInType = selection.first);
                      },
                    ),
                  ],
                  const SizedBox(height: 10),
                  _WeighInRuleCard(
                    type: _activeWeighInType,
                    toleranceKg: _toleranceKg,
                    window: _activeWeighInType == 'PRE_EVENT'
                        ? _preEventWindow
                        : _eventDayWindow,
                  ),
                  if (!_canEdit) ...[
                    const SizedBox(height: 12),
                    const _NoticeCard(
                      message:
                          'This event has started. Weigh-in records are now read-only.',
                    ),
                  ],
                  const SizedBox(height: 18),
                  if (_matches.isEmpty)
                    const _EmptyState()
                  else
                    ..._matches.map(
                      (match) => Padding(
                        padding: const EdgeInsets.only(bottom: 13),
                        child: _FightWeighInCard(
                          match: match,
                          fighterARecord: _recordFor(
                            match.eventMatchId,
                            match.fighterA.boxerUserId,
                          ),
                          fighterBRecord: _recordFor(
                            match.eventMatchId,
                            match.fighterB.boxerUserId,
                          ),
                          canEdit: _canEdit,
                          savingKey: _savingKey,
                          onFighterA: () => _openEntry(match, match.fighterA),
                          onFighterB: () => _openEntry(match, match.fighterB),
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _FightWeighInCard extends StatelessWidget {
  const _FightWeighInCard({
    required this.match,
    required this.fighterARecord,
    required this.fighterBRecord,
    required this.canEdit,
    required this.savingKey,
    required this.onFighterA,
    required this.onFighterB,
  });

  final EventMatch match;
  final EventWeighIn? fighterARecord;
  final EventWeighIn? fighterBRecord;
  final bool canEdit;
  final String? savingKey;
  final VoidCallback onFighterA;
  final VoidCallback onFighterB;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: BrioText(
                  tr(
                    'Fight ${match.fightOrder ?? '-'}',
                    'Combate ${match.fightOrder ?? '-'}',
                  ),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const Spacer(),
              Flexible(
                child: BrioText(
                  match.ringName.isEmpty ? 'Unassigned ring' : match.ringName,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _FighterWeighInRow(
            fighter: match.fighterA,
            agreedWeightKg: match.contractedWeightKg > 0
                ? match.contractedWeightKg
                : match.fighterA.division.weightKg,
            record: fighterARecord,
            enabled: canEdit,
            saving:
                savingKey ==
                '${match.eventMatchId}#${match.fighterA.boxerUserId}',
            onTap: onFighterA,
          ),
          const Divider(height: 22, color: AppColors.border),
          _FighterWeighInRow(
            fighter: match.fighterB,
            agreedWeightKg: match.contractedWeightKg > 0
                ? match.contractedWeightKg
                : match.fighterB.division.weightKg,
            record: fighterBRecord,
            enabled: canEdit,
            saving:
                savingKey ==
                '${match.eventMatchId}#${match.fighterB.boxerUserId}',
            onTap: onFighterB,
          ),
        ],
      ),
    );
  }
}

class _FighterWeighInRow extends StatelessWidget {
  const _FighterWeighInRow({
    required this.fighter,
    required this.agreedWeightKg,
    required this.record,
    required this.enabled,
    required this.saving,
    required this.onTap,
  });

  final EventMatchFighter fighter;
  final double agreedWeightKg;
  final EventWeighIn? record;
  final bool enabled;
  final bool saving;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: AppColors.background,
          backgroundImage: fighter.boxer.profilePhotoUrl.isEmpty
              ? null
              : NetworkImage(fighter.boxer.profilePhotoUrl),
          child: fighter.boxer.profilePhotoUrl.isEmpty
              ? BrioText(
                  fighter.boxer.initials,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                )
              : null,
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BrioText(
                fighter.boxer.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              BrioText(
                tr(
                  'Contracted: ${_weightLabel(agreedWeightKg)} kg',
                  'Pactado: ${_weightLabel(agreedWeightKg)} kg',
                ),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (saving)
          const SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        else if (record == null)
          SizedBox(
            width: 84,
            height: 38,
            child: OutlinedButton(
              onPressed: enabled ? onTap : null,
              style: OutlinedButton.styleFrom(
                minimumSize: Size.zero,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const BrioText(
                'Record',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
        else
          InkWell(
            onTap: enabled ? onTap : null,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  BrioText(
                    record!.measuredWeightLabel,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  _StatusBadge(record: record!),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.record});

  final EventWeighIn record;

  @override
  Widget build(BuildContext context) {
    final color = record.passed ? Colors.green : Colors.red;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: BrioText(
        record.statusLabel,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _WeighInInput {
  const _WeighInInput({
    required this.measuredWeight,
    required this.unit,
    required this.notes,
  });

  final double measuredWeight;
  final String unit;
  final String notes;
}

class _WeighInForm extends StatefulWidget {
  const _WeighInForm({
    required this.fighterName,
    required this.agreedWeightKg,
    required this.existing,
    required this.toleranceKg,
  });

  final String fighterName;
  final double agreedWeightKg;
  final EventWeighIn? existing;
  final double toleranceKg;

  @override
  State<_WeighInForm> createState() => _WeighInFormState();
}

class _WeighInFormState extends State<_WeighInForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _weightController;
  late final TextEditingController _notesController;
  late String _unit;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _unit = existing?.unit ?? 'KG';
    _weightController = TextEditingController(
      text: existing == null ? '' : _weightLabel(existing.measuredWeight),
    );
    _notesController = TextEditingController(text: existing?.notes ?? '');
  }

  @override
  void dispose() {
    _weightController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 18,
        right: 18,
        top: 18,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 22,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: BrioText(
                      widget.existing == null
                          ? 'Record weigh-in'
                          : 'Correct weigh-in',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              BrioText(
                tr(
                  '${widget.fighterName} • Agreed ${_weightLabel(widget.agreedWeightKg)} kg',
                  '${widget.fighterName} • Pactado ${_weightLabel(widget.agreedWeightKg)} kg',
                ),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 18),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'KG', label: BrioText('Kilograms')),
                  ButtonSegment(value: 'LB', label: BrioText('Pounds')),
                ],
                selected: {_unit},
                onSelectionChanged: (value) =>
                    setState(() => _unit = value.first),
              ),
              const SizedBox(height: 15),
              TextFormField(
                controller: _weightController,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: translateUi('Measured weight'),
                  suffixText: _unit.toLowerCase(),
                  border: const OutlineInputBorder(),
                ),
                validator: (value) {
                  final number = double.tryParse(value?.trim() ?? '');
                  if (number == null || number <= 0) {
                    return translateUi('Enter a valid positive weight');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 13),
              BrioText(
                tr(
                  'Allowed difference: ${_weightLabel(widget.toleranceKg)} kg • Set by the event rules',
                  'Diferencia permitida: ${_weightLabel(widget.toleranceKg)} kg • Según las reglas del evento',
                ),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 13),
              TextFormField(
                controller: _notesController,
                maxLength: 500,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: translateUi('Notes (optional)'),
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: () {
                    if (!_formKey.currentState!.validate()) return;
                    Navigator.pop(
                      context,
                      _WeighInInput(
                        measuredWeight: double.parse(
                          _weightController.text.trim(),
                        ),
                        unit: _unit,
                        notes: _notesController.text,
                      ),
                    );
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                  ),
                  child: BrioText(
                    widget.existing == null
                        ? 'Save weigh-in'
                        : 'Save correction',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeighInRuleCard extends StatelessWidget {
  const _WeighInRuleCard({
    required this.type,
    required this.toleranceKg,
    required this.window,
  });

  final String type;
  final double toleranceKg;
  final Map<String, dynamic> window;

  String get _windowLabel {
    final date = (window['date'] ?? '').toString().trim();
    final start = (window['startTime'] ?? '').toString().trim();
    final end = (window['endTime'] ?? '').toString().trim();
    final dateLabel = date.isEmpty ? 'Date not set' : date;
    if (start.isEmpty && end.isEmpty) return dateLabel;
    return '$dateLabel • ${start.isEmpty ? '--:--' : start}–${end.isEmpty ? '--:--' : end}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.rule_outlined, size: 20),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BrioText(
                  type == 'PRE_EVENT' ? 'Pre-event rules' : 'Event-day rules',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                BrioText(
                  '$_windowLabel • ±${_weightLabel(toleranceKg)} kg',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.eventName,
    required this.completed,
    required this.total,
  });

  final String eventName;
  final int completed;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            backgroundColor: AppColors.primary,
            child: Icon(Icons.monitor_weight_outlined, color: AppColors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BrioText(
                  eventName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                BrioText(
                  tr(
                    '$completed of $total fighter weigh-ins recorded',
                    '$completed de $total pesajes registrados',
                  ),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_clock_outlined, color: Colors.orange, size: 20),
          const SizedBox(width: 9),
          Expanded(
            child: BrioText(message, style: const TextStyle(fontSize: 11)),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 80, horizontal: 25),
      child: Column(
        children: [
          Icon(
            Icons.monitor_weight_outlined,
            size: 50,
            color: AppColors.textSecondary,
          ),
          SizedBox(height: 14),
          BrioText(
            'No confirmed fights',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
          ),
          SizedBox(height: 7),
          BrioText(
            'Confirm and schedule a fight before recording official weights.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded, size: 45),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: BrioText(message, textAlign: TextAlign.center),
          ),
          const SizedBox(height: 15),
          FilledButton(onPressed: onRetry, child: const BrioText('Try again')),
        ],
      ),
    );
  }
}

String _weightLabel(double value) {
  if (value == value.roundToDouble()) return value.toInt().toString();
  return value.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
}
