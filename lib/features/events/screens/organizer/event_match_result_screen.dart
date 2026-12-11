import '../../../../core/ui/brio_ui.dart';
import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';

import '../../../../core/theme/app_colors.dart';
import '../../models/event_match.dart';
import '../../services/event_match_service.dart';

class EventMatchResultScreen extends StatefulWidget {
  const EventMatchResultScreen({
    required this.eventId,
    required this.match,
    super.key,
  });

  final String eventId;
  final EventMatch match;

  @override
  State<EventMatchResultScreen> createState() {
    return _EventMatchResultScreenState();
  }
}

class _EventMatchResultScreenState extends State<EventMatchResultScreen> {
  late final EventMatchService _matchService;

  late final TextEditingController _roundController;

  late final TextEditingController _minutesController;

  late final TextEditingController _secondsController;

  late final TextEditingController _notesController;

  String _resultType = 'WIN';
  String _method = 'DECISION';
  String _winnerBoxerUserId = '';
  bool _isSubmitting = false;

  static const List<_ResultOption> _resultTypes = [
    _ResultOption(
      value: 'WIN',
      label: 'Win',
      icon: Icons.emoji_events_outlined,
    ),
    _ResultOption(value: 'DRAW', label: 'Draw', icon: Icons.balance_outlined),
    _ResultOption(
      value: 'NO_CONTEST',
      label: 'No contest',
      icon: Icons.block_outlined,
    ),
  ];

  static const List<_MethodOption> _winMethods = [
    _MethodOption(value: 'DECISION', label: 'Decision'),
    _MethodOption(value: 'UNANIMOUS_DECISION', label: 'Unanimous decision'),
    _MethodOption(value: 'SPLIT_DECISION', label: 'Split decision'),
    _MethodOption(value: 'MAJORITY_DECISION', label: 'Majority decision'),
    _MethodOption(value: 'KO', label: 'Knockout (KO)'),
    _MethodOption(value: 'TKO', label: 'Technical knockout (TKO)'),
    _MethodOption(value: 'RSC', label: 'Referee stopped contest'),
    _MethodOption(value: 'REFEREE_STOPPAGE', label: 'Referee stoppage'),
    _MethodOption(value: 'DOCTOR_STOPPAGE', label: 'Doctor stoppage'),
    _MethodOption(value: 'RETIREMENT', label: 'Retirement'),
    _MethodOption(value: 'DISQUALIFICATION', label: 'Disqualification'),
    _MethodOption(value: 'WALKOVER', label: 'Walkover'),
    _MethodOption(value: 'OTHER', label: 'Other'),
  ];

  @override
  void initState() {
    super.initState();

    _matchService = EventMatchService();

    final existingResult = widget.match.result;

    if (existingResult != null) {
      _resultType = existingResult.resultType;

      _method = existingResult.method;

      _winnerBoxerUserId = existingResult.winnerBoxerUserId;
    }

    _roundController = TextEditingController(
      text: existingResult?.round.toString() ?? '1',
    );

    final existingSeconds = existingResult?.timeSeconds ?? 0;

    _minutesController = TextEditingController(
      text: '${existingSeconds ~/ 60}',
    );

    _secondsController = TextEditingController(text: '${existingSeconds % 60}');

    _notesController = TextEditingController(text: existingResult?.notes ?? '');

    if (_resultType == 'WIN' && _winnerBoxerUserId.isEmpty) {
      _winnerBoxerUserId = widget.match.fighterA.boxerUserId;
    }

    if (_resultType == 'DRAW') {
      _method = 'DRAW';
    }

    if (_resultType == 'NO_CONTEST') {
      _method = 'NO_CONTEST';
    }
  }

  @override
  void dispose() {
    _matchService.dispose();

    _roundController.dispose();
    _minutesController.dispose();
    _secondsController.dispose();
    _notesController.dispose();

    super.dispose();
  }

  List<_MethodOption> get _methods {
    if (_resultType == 'DRAW') {
      return const [_MethodOption(value: 'DRAW', label: 'Draw')];
    }

    if (_resultType == 'NO_CONTEST') {
      return const [_MethodOption(value: 'NO_CONTEST', label: 'No contest')];
    }

    return _winMethods;
  }

  void _setResultType(String value) {
    setState(() {
      _resultType = value;

      if (value == 'WIN') {
        _method = 'DECISION';

        if (_winnerBoxerUserId.isEmpty) {
          _winnerBoxerUserId = widget.match.fighterA.boxerUserId;
        }
      } else if (value == 'DRAW') {
        _method = 'DRAW';
        _winnerBoxerUserId = '';
      } else {
        _method = 'NO_CONTEST';
        _winnerBoxerUserId = '';
      }
    });
  }

  Future<void> _submitResult() async {
    if (_isSubmitting) {
      return;
    }

    final round = int.tryParse(_roundController.text.trim()) ?? 0;

    final minutes = int.tryParse(_minutesController.text.trim()) ?? 0;

    final seconds = int.tryParse(_secondsController.text.trim()) ?? 0;

    if (round < 1 || round > widget.match.numberOfRounds) {
      _showMessage(
        tr(
          'Round must be between 1 and ${widget.match.numberOfRounds}.',
          'El round debe estar entre 1 y ${widget.match.numberOfRounds}.',
        ),
      );
      return;
    }

    if (minutes < 0 || seconds < 0 || seconds > 59) {
      _showMessage('Enter a valid result time.');
      return;
    }

    if (_resultType == 'WIN' && _winnerBoxerUserId.isEmpty) {
      _showMessage('Select the winning fighter.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const BrioText('Record this result?'),
          content: BrioText(_confirmationMessage()),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const BrioText('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              child: const BrioText('Record result'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final updated = await _matchService.recordResult(
        eventId: widget.eventId,
        eventMatchId: widget.match.eventMatchId,
        resultType: _resultType,
        method: _method,
        winnerBoxerUserId: _resultType == 'WIN' ? _winnerBoxerUserId : '',
        round: round,
        timeSeconds: (minutes * 60) + seconds,
        notes: _notesController.text.trim(),
      );

      if (!mounted) {
        return;
      }

      Navigator.of(context).pop(updated);
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isSubmitting = false;
      });

      _showMessage(_cleanError(error));
    }
  }

  String _confirmationMessage() {
    if (_resultType == 'DRAW') {
      return translateUi('Confirm this match ended in a draw.');
    }

    if (_resultType == 'NO_CONTEST') {
      return translateUi('Confirm this match ended as a no contest.');
    }

    final winner = _winnerBoxerUserId == widget.match.fighterA.boxerUserId
        ? widget.match.fighterA.boxer.displayName
        : widget.match.fighterB.boxer.displayName;

    return tr(
      'Confirm $winner as the winner by ${_methodLabel(_method)}.',
      'Confirma a $winner como ganador por ${translateUi(_methodLabel(_method))}.',
    );
  }

  String _cleanError(Object error) {
    final value = error.toString().replaceFirst('ApiException: ', '').trim();

    return value.isEmpty ? 'Could not record the match result.' : value;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: BrioText(message)));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSubmitting,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          surfaceTintColor: AppColors.background,
          elevation: 0,
          title: const BrioText(
            'Record result',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              _MatchHeader(match: widget.match),

              const SizedBox(height: 24),

              const _SectionLabel(title: 'Result type', requiredField: true),

              const SizedBox(height: 10),

              Row(
                children: List.generate(_resultTypes.length, (index) {
                  final option = _resultTypes[index];

                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: index == _resultTypes.length - 1 ? 0 : 8,
                      ),
                      child: _ResultTypeButton(
                        option: option,
                        selected: _resultType == option.value,
                        onTap: () {
                          _setResultType(option.value);
                        },
                      ),
                    ),
                  );
                }),
              ),

              if (_resultType == 'WIN') ...[
                const SizedBox(height: 24),

                const _SectionLabel(title: 'Winner', requiredField: true),

                const SizedBox(height: 10),

                _WinnerTile(
                  fighter: widget.match.fighterA,
                  corner: _cornerLabel(widget.match, 'A'),
                  selected:
                      _winnerBoxerUserId == widget.match.fighterA.boxerUserId,
                  onTap: () {
                    setState(() {
                      _winnerBoxerUserId = widget.match.fighterA.boxerUserId;
                    });
                  },
                ),

                const SizedBox(height: 9),

                _WinnerTile(
                  fighter: widget.match.fighterB,
                  corner: _cornerLabel(widget.match, 'B'),
                  selected:
                      _winnerBoxerUserId == widget.match.fighterB.boxerUserId,
                  onTap: () {
                    setState(() {
                      _winnerBoxerUserId = widget.match.fighterB.boxerUserId;
                    });
                  },
                ),
              ],

              const SizedBox(height: 24),

              const _SectionLabel(title: 'Result method', requiredField: true),

              const SizedBox(height: 10),

              DropdownButtonFormField<String>(
                value: _methods.any((option) => option.value == _method)
                    ? _method
                    : _methods.first.value,
                isExpanded: true,
                decoration: _decoration(hint: 'Select result method'),
                items: _methods.map((option) {
                  return DropdownMenuItem<String>(
                    value: option.value,
                    child: BrioText(option.label),
                  );
                }).toList(),
                onChanged: _resultType == 'DRAW' || _resultType == 'NO_CONTEST'
                    ? null
                    : (value) {
                        if (value != null) {
                          setState(() {
                            _method = value;
                          });
                        }
                      },
              ),

              const SizedBox(height: 24),

              const _SectionLabel(
                title: 'Round and time',
                subtitle: 'Enter when the match ended.',
              ),

              const SizedBox(height: 10),

              Row(
                children: [
                  Expanded(
                    child: _NumberField(
                      controller: _roundController,
                      label: 'Round',
                      hint: '1',
                    ),
                  ),

                  const SizedBox(width: 10),

                  Expanded(
                    child: _NumberField(
                      controller: _minutesController,
                      label: 'Minutes',
                      hint: '0',
                    ),
                  ),

                  const SizedBox(width: 10),

                  Expanded(
                    child: _NumberField(
                      controller: _secondsController,
                      label: 'Seconds',
                      hint: '0',
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              const _SectionLabel(
                title: 'Result notes',
                subtitle: 'Add any important information about the result.',
              ),

              const SizedBox(height: 10),

              TextField(
                controller: _notesController,
                maxLines: 5,
                maxLength: 1000,
                textCapitalization: TextCapitalization.sentences,
                decoration: _decoration(hint: 'Optional result notes'),
              ),

              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _isSubmitting ? null : _submitResult,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 19,
                          height: 19,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.white,
                          ),
                        )
                      : const Icon(Icons.emoji_events_outlined),
                  label: BrioOneLine(
                    _isSubmitting ? 'Recording result...' : 'Record result',
                    style: const TextStyle(fontWeight: FontWeight.w800),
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

class _MatchHeader extends StatelessWidget {
  const _MatchHeader({required this.match});

  final EventMatch match;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          BrioText(
            match.matchTypeLabel,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 14),

          Row(
            children: [
              Expanded(
                child: _HeaderFighter(
                  fighter: match.fighterA,
                  corner: _cornerLabel(match, 'A'),
                ),
              ),

              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 9),
                child: BrioText(
                  'VS',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),

              Expanded(
                child: _HeaderFighter(
                  fighter: match.fighterB,
                  corner: _cornerLabel(match, 'B'),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          BrioText(
            tr(
              '${match.numberOfRounds} rounds • ${match.roundDurationLabel}',
              '${match.numberOfRounds} rounds • ${translateUi(match.roundDurationLabel)}',
            ),
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

/// GT-UAT-013: "Blue Corner" for amateur bouts, "Corner A" otherwise.
String _cornerLabel(EventMatch match, String side) {
  final view = match.cornerView;
  if (view != null) return view.sideOf(side).cornerLabel;
  return tr('Corner $side', 'Esquina $side');
}

class _HeaderFighter extends StatelessWidget {
  const _HeaderFighter({required this.fighter, required this.corner});

  final EventMatchFighter fighter;
  final String corner;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        CircleAvatar(
          radius: 27,
          backgroundColor: AppColors.primary,
          backgroundImage: fighter.boxer.profilePhotoUrl.trim().isNotEmpty
              ? NetworkImage(fighter.boxer.profilePhotoUrl)
              : null,
          child: fighter.boxer.profilePhotoUrl.trim().isEmpty
              ? BrioText(
                  fighter.boxer.initials,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontWeight: FontWeight.w800,
                  ),
                )
              : null,
        ),

        const SizedBox(height: 7),

        BrioText(
          fighter.boxer.displayName,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),

        BrioText(
          corner,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 9),
        ),
      ],
    );
  }
}

class _WinnerTile extends StatelessWidget {
  const _WinnerTile({
    required this.fighter,
    required this.corner,
    required this.selected,
    required this.onTap,
  });

  final EventMatchFighter fighter;
  final String corner;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.background : AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: AppColors.primary,
                child: BrioText(
                  fighter.boxer.initials,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),

              const SizedBox(width: 11),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BrioText(
                      fighter.boxer.displayName,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    BrioText(
                      '$corner • ${fighter.boxer.record.formatted}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 9.5,
                      ),
                    ),
                  ],
                ),
              ),

              Icon(
                selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: selected ? AppColors.primary : AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultTypeButton extends StatelessWidget {
  const _ResultTypeButton({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final _ResultOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : AppColors.surface,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          height: 68,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                option.icon,
                color: selected ? AppColors.white : AppColors.primary,
                size: 21,
              ),
              const SizedBox(height: 5),
              BrioText(
                option.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? AppColors.white : AppColors.textPrimary,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({
    required this.title,
    this.subtitle,
    this.requiredField = false,
  });

  final String title;
  final String? subtitle;
  final bool requiredField;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: BrioText(
                title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (requiredField)
              const BrioText(
                ' *',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          BrioText(
            subtitle!,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 10,
              height: 1.35,
            ),
          ),
        ],
      ],
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.label,
    required this.hint,
  });

  final TextEditingController controller;
  final String label;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BrioText(
          label,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 9.5),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: _decoration(hint: hint),
        ),
      ],
    );
  }
}

class _ResultOption {
  const _ResultOption({
    required this.value,
    required this.label,
    required this.icon,
  });

  final String value;
  final String label;
  final IconData icon;
}

class _MethodOption {
  const _MethodOption({required this.value, required this.label});

  final String value;
  final String label;
}

String _methodLabel(String value) {
  final option = _winMethodsForLabel
      .where((item) => item.value == value)
      .toList();

  if (option.isNotEmpty) {
    return option.first.label;
  }

  return value.replaceAll('_', ' ');
}

const List<_MethodOption> _winMethodsForLabel = [
  _MethodOption(value: 'DECISION', label: 'Decision'),
  _MethodOption(value: 'UNANIMOUS_DECISION', label: 'Unanimous decision'),
  _MethodOption(value: 'SPLIT_DECISION', label: 'Split decision'),
  _MethodOption(value: 'MAJORITY_DECISION', label: 'Majority decision'),
  _MethodOption(value: 'KO', label: 'Knockout'),
  _MethodOption(value: 'TKO', label: 'Technical knockout'),
  _MethodOption(value: 'RSC', label: 'Referee stopped contest'),
  _MethodOption(value: 'REFEREE_STOPPAGE', label: 'Referee stoppage'),
  _MethodOption(value: 'DOCTOR_STOPPAGE', label: 'Doctor stoppage'),
  _MethodOption(value: 'RETIREMENT', label: 'Retirement'),
  _MethodOption(value: 'DISQUALIFICATION', label: 'Disqualification'),
  _MethodOption(value: 'WALKOVER', label: 'Walkover'),
  _MethodOption(value: 'OTHER', label: 'Other'),
];

InputDecoration _decoration({required String hint}) {
  return InputDecoration(
    hintText: translateUi(hint),
    filled: true,
    fillColor: AppColors.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
    ),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
  );
}
