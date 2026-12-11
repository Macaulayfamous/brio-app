import '../../../../../core/ui/brio_ui.dart';
import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../models/event_form_data.dart';

class EventTimerStep extends StatefulWidget {
  const EventTimerStep({
    required this.data,
    required this.onChanged,
    super.key,
  });

  final EventFormData data;
  final VoidCallback onChanged;

  @override
  State<EventTimerStep> createState() {
    return _EventTimerStepState();
  }
}

class _EventTimerStepState extends State<EventTimerStep> {
  static const List<_DurationOption> _roundDurations = [
    _DurationOption(seconds: 60, label: '1 minute'),
    _DurationOption(seconds: 90, label: '1 minute 30 seconds'),
    _DurationOption(seconds: 120, label: '2 minutes'),
    _DurationOption(seconds: 180, label: '3 minutes'),
  ];

  static const List<_DurationOption> _restDurations = [
    _DurationOption(seconds: 30, label: '30 seconds'),
    _DurationOption(seconds: 45, label: '45 seconds'),
    _DurationOption(seconds: 60, label: '1 minute'),
    _DurationOption(seconds: 90, label: '1 minute 30 seconds'),
  ];

  static const List<_TextOption> _bellSounds = [
    _TextOption(
      value: 'CLASSIC_BOXING_BELL',
      label: 'Classic boxing bell',
      subtitle: 'Traditional boxing ring sound',
    ),
    _TextOption(
      value: 'DIGITAL_BELL',
      label: 'Digital bell',
      subtitle: 'Clean electronic bell sound',
    ),
    _TextOption(
      value: 'WHISTLE',
      label: 'Whistle',
      subtitle: 'Short referee-style whistle',
    ),
  ];

  static const List<_TextOption> _timerScopes = [
    _TextOption(
      value: 'ENTIRE_EVENT',
      label: 'Entire event',
      subtitle: 'Use these settings for every match.',
    ),
    _TextOption(
      value: 'PER_MATCH',
      label: 'Per match',
      subtitle: 'Allow the organizer to adjust individual matches.',
    ),
  ];

  void _update(VoidCallback update) {
    update();

    widget.onChanged();

    setState(() {});
  }

  void _changeRounds(int difference) {
    final nextValue = widget.data.numberOfRounds + difference;

    if (nextValue < 1 || nextValue > 20) {
      return;
    }

    _update(() {
      widget.data.numberOfRounds = nextValue;
    });
  }

  void _setRoundDuration(int? value) {
    if (value == null) {
      return;
    }

    _update(() {
      widget.data.roundDurationSeconds = value;
    });
  }

  void _setRestDuration(int? value) {
    if (value == null) {
      return;
    }

    _update(() {
      widget.data.restDurationSeconds = value;
    });
  }

  void _changeWarningSeconds(int difference) {
    final nextValue = widget.data.finalWarningSeconds + difference;

    if (nextValue < 5 || nextValue > 60) {
      return;
    }

    _update(() {
      widget.data.finalWarningSeconds = nextValue;
    });
  }

  void _setBellSound(String value) {
    _update(() {
      widget.data.bellSound = value;
    });
  }

  void _setTimerScope(String value) {
    _update(() {
      widget.data.timerScope = value;
    });
  }

  String _durationLabel(int seconds) {
    final match = <_DurationOption>[
      ..._roundDurations,
      ..._restDurations,
    ].where((option) => option.seconds == seconds);

    if (match.isNotEmpty) {
      return match.first.label;
    }

    if (seconds % 60 == 0) {
      final minutes = seconds ~/ 60;

      return minutes == 1 ? '1 minute' : '$minutes minutes';
    }

    return '$seconds seconds';
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
      children: [
        const BrioText(
          'Rounds & timer',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 21,
            fontWeight: FontWeight.w800,
          ),
        ),

        const SizedBox(height: 7),

        const BrioText(
          'Configure the default round structure and virtual bell for this event.',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12.5,
            height: 1.45,
          ),
        ),

        const SizedBox(height: 26),

        const _SectionLabel(
          title: 'Number of rounds',
          subtitle: 'The default number of rounds for each match.',
          requiredField: true,
        ),

        const SizedBox(height: 10),

        _CounterCard(
          value: widget.data.numberOfRounds,
          valueLabel: widget.data.numberOfRounds == 1 ? 'round' : 'rounds',
          onDecrease: () {
            _changeRounds(-1);
          },
          onIncrease: () {
            _changeRounds(1);
          },
        ),

        const SizedBox(height: 26),

        const _SectionLabel(
          title: 'Round duration',
          subtitle: 'How long each active boxing round lasts.',
          requiredField: true,
        ),

        const SizedBox(height: 10),

        DropdownButtonFormField<int>(
          value:
              _roundDurations.any(
                (option) => option.seconds == widget.data.roundDurationSeconds,
              )
              ? widget.data.roundDurationSeconds
              : 180,
          isExpanded: true,
          decoration: _decoration(
            hint: 'Select duration',
            prefixIcon: Icons.timer_outlined,
          ),
          items: _roundDurations.map((option) {
            return DropdownMenuItem<int>(
              value: option.seconds,
              child: BrioText(option.label),
            );
          }).toList(),
          onChanged: _setRoundDuration,
        ),

        const SizedBox(height: 12),

        _InformationCard(
          icon: Icons.schedule_rounded,
          title: 'Round length',
          value: _durationLabel(widget.data.roundDurationSeconds),
        ),

        const SizedBox(height: 26),

        const _SectionLabel(
          title: 'Rest duration',
          subtitle: 'Recovery time between rounds.',
          requiredField: true,
        ),

        const SizedBox(height: 10),

        DropdownButtonFormField<int>(
          value:
              _restDurations.any(
                (option) => option.seconds == widget.data.restDurationSeconds,
              )
              ? widget.data.restDurationSeconds
              : 60,
          isExpanded: true,
          decoration: _decoration(
            hint: 'Select rest duration',
            prefixIcon: Icons.pause_circle_outline,
          ),
          items: _restDurations.map((option) {
            return DropdownMenuItem<int>(
              value: option.seconds,
              child: BrioText(option.label),
            );
          }).toList(),
          onChanged: _setRestDuration,
        ),

        const SizedBox(height: 12),

        _InformationCard(
          icon: Icons.self_improvement_rounded,
          title: 'Rest period',
          value: _durationLabel(widget.data.restDurationSeconds),
        ),

        const SizedBox(height: 26),

        const _SectionLabel(
          title: 'Final round warning',
          subtitle: 'Alert the timekeeper shortly before a round ends.',
        ),

        const SizedBox(height: 10),

        _SwitchTile(
          icon: Icons.notifications_active_outlined,
          title: 'Enable final warning',
          subtitle: 'The virtual bell displays and sounds a warning.',
          value: widget.data.finalWarningEnabled,
          onChanged: (value) {
            _update(() {
              widget.data.finalWarningEnabled = value;
            });
          },
        ),

        if (widget.data.finalWarningEnabled) ...[
          const SizedBox(height: 12),

          const _SectionLabel(
            title: 'Warning time',
            subtitle: 'How many seconds before the round ends.',
          ),

          const SizedBox(height: 10),

          _CounterCard(
            value: widget.data.finalWarningSeconds,
            valueLabel: 'seconds left',
            onDecrease: () {
              _changeWarningSeconds(-5);
            },
            onIncrease: () {
              _changeWarningSeconds(5);
            },
          ),
        ],

        const SizedBox(height: 26),

        const _SectionLabel(
          title: 'Bell sound',
          subtitle: 'Select the sound used when rounds start and finish.',
          requiredField: true,
        ),

        const SizedBox(height: 10),

        ..._bellSounds.map((option) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: _RadioOptionTile(
              icon: Icons.notifications_outlined,
              title: option.label,
              subtitle: option.subtitle,
              selected: widget.data.bellSound == option.value,
              onTap: () {
                _setBellSound(option.value);
              },
            ),
          );
        }),

        const SizedBox(height: 17),

        const _SectionLabel(
          title: 'Timer settings apply to',
          subtitle: 'Choose whether every match shares these settings.',
          requiredField: true,
        ),

        const SizedBox(height: 10),

        ..._timerScopes.map((option) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: _RadioOptionTile(
              icon: option.value == 'ENTIRE_EVENT'
                  ? Icons.event_available_outlined
                  : Icons.sports_mma_outlined,
              title: option.label,
              subtitle: option.subtitle,
              selected: widget.data.timerScope == option.value,
              onTap: () {
                _setTimerScope(option.value);
              },
            ),
          );
        }),

        const SizedBox(height: 17),

        _TimerSummaryCard(
          rounds: widget.data.numberOfRounds,
          roundDuration: _durationLabel(widget.data.roundDurationSeconds),
          restDuration: _durationLabel(widget.data.restDurationSeconds),
          warningEnabled: widget.data.finalWarningEnabled,
          warningSeconds: widget.data.finalWarningSeconds,
        ),
      ],
    );
  }
}

class _DurationOption {
  const _DurationOption({required this.seconds, required this.label});

  final int seconds;
  final String label;
}

class _TextOption {
  const _TextOption({
    required this.value,
    required this.label,
    required this.subtitle,
  });

  final String value;
  final String label;
  final String subtitle;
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
                  fontSize: 13,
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
              fontSize: 10.5,
              height: 1.35,
            ),
          ),
        ],
      ],
    );
  }
}

class _CounterCard extends StatelessWidget {
  const _CounterCard({
    required this.value,
    required this.valueLabel,
    required this.onDecrease,
    required this.onIncrease,
  });

  final int value;
  final String valueLabel;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 66,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          _CounterButton(icon: Icons.remove_rounded, onTap: onDecrease),

          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                BrioText(
                  '$value',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 1),

                BrioText(
                  valueLabel,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 9.5,
                  ),
                ),
              ],
            ),
          ),

          _CounterButton(icon: Icons.add_rounded, onTap: onIncrease),
        ],
      ),
    );
  }
}

class _CounterButton extends StatelessWidget {
  const _CounterButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: SizedBox(
          width: 43,
          height: 43,
          child: Icon(icon, color: AppColors.primary, size: 21),
        ),
      ),
    );
  }
}

class _InformationCard extends StatelessWidget {
  const _InformationCard({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.primary),

          const SizedBox(width: 9),

          Flexible(
            child: BrioText(
              title,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ),

          const Spacer(),

          Flexible(
            child: BrioText(
              value,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  const _SwitchTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 12, 7, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 39,
            height: 39,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AppColors.primary, size: 20),
          ),

          const SizedBox(width: 11),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BrioText(
                  title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 4),

                BrioText(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),

          Switch.adaptive(
            value: value,
            activeTrackColor: AppColors.primary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _RadioOptionTile extends StatelessWidget {
  const _RadioOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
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
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 39,
                height: 39,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AppColors.primary : AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  color: selected ? AppColors.white : AppColors.primary,
                  size: 20,
                ),
              ),

              const SizedBox(width: 11),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BrioText(
                      title,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 4),

                    BrioText(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),

              Icon(
                selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: selected ? AppColors.primary : AppColors.textSecondary,
                size: 21,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimerSummaryCard extends StatelessWidget {
  const _TimerSummaryCard({
    required this.rounds,
    required this.roundDuration,
    required this.restDuration,
    required this.warningEnabled,
    required this.warningSeconds,
  });

  final int rounds;
  final String roundDuration;
  final String restDuration;
  final bool warningEnabled;
  final int warningSeconds;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.sports_mma_rounded,
                color: AppColors.primary,
                size: 20,
              ),

              SizedBox(width: 8),

              Flexible(
                child: BrioText(
                  'Timer summary',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          _SummaryRow(label: 'Rounds', value: '$rounds'),

          const SizedBox(height: 9),

          _SummaryRow(label: 'Round duration', value: roundDuration),

          const SizedBox(height: 9),

          _SummaryRow(label: 'Rest period', value: restDuration),

          const SizedBox(height: 9),

          _SummaryRow(
            label: 'Final warning',
            value: warningEnabled ? '$warningSeconds seconds' : 'Disabled',
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) =>
      BrioInfoRow(label: label, value: value, dense: true);
}

InputDecoration _decoration({required String hint, IconData? prefixIcon}) {
  return InputDecoration(
    hintText: translateUi(hint),
    hintStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
    prefixIcon: prefixIcon == null
        ? null
        : Icon(prefixIcon, color: AppColors.primary, size: 20),
    filled: true,
    fillColor: AppColors.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(11),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(11),
      borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
    ),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(11)),
  );
}
