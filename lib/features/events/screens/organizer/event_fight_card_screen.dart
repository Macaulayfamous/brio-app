import '../../../../core/ui/brio_ui.dart';
import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';

import '../../../../core/theme/app_colors.dart';
import '../../models/brio_event.dart';
import '../../models/corner_view.dart';
import '../../models/event_match.dart';
import '../../services/event_match_service.dart';
import 'event_match_result_screen.dart';

class EventFightCardScreen extends StatefulWidget {
  const EventFightCardScreen({required this.event, super.key});

  final BrioEvent event;

  @override
  State<EventFightCardScreen> createState() {
    return _EventFightCardScreenState();
  }
}

class _EventFightCardScreenState extends State<EventFightCardScreen> {
  late final EventMatchService _matchService;

  List<EventMatch> _matches = const <EventMatch>[];

  final Set<String> _updatingIds = <String>{};

  bool _isLoading = true;
  String? _errorMessage;
  String _selectedRing = 'ALL';

  @override
  void initState() {
    super.initState();

    _matchService = EventMatchService();

    _loadMatches();
  }

  @override
  void dispose() {
    _matchService.dispose();

    super.dispose();
  }

  List<EventMatch> get _fightCardMatches {
    final matches = _matches.where((match) {
      if (match.isRemoved ||
          match.isSuggested ||
          match.status == 'REJECTED' ||
          match.isPendingTrainerApproval ||
          match.isTrainerChangesRequested) {
        return false;
      }

      if (_selectedRing == 'ALL') {
        return true;
      }

      return match.ringName == _selectedRing || match.ringId == _selectedRing;
    }).toList();

    matches.sort((first, second) {
      final firstOrder = first.fightOrder ?? 999999;

      final secondOrder = second.fightOrder ?? 999999;

      final orderComparison = firstOrder.compareTo(secondOrder);

      if (orderComparison != 0) {
        return orderComparison;
      }

      final firstTime =
          '${first.scheduledDate ?? ''}'
          '${first.scheduledTime ?? ''}';

      final secondTime =
          '${second.scheduledDate ?? ''}'
          '${second.scheduledTime ?? ''}';

      return firstTime.compareTo(secondTime);
    });

    return matches;
  }

  List<String> get _ringNames {
    final configured = widget.event.ringConfiguration.ringNames
        .where((name) => name.trim().isNotEmpty)
        .toList();

    if (configured.isNotEmpty) {
      return configured;
    }

    return List<String>.generate(
      widget.event.ringConfiguration.numberOfRings,
      (index) => 'Ring ${index + 1}',
    );
  }

  Future<void> _loadMatches({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final matches = await _matchService.getEventMatches(
        eventId: widget.event.eventId,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _matches = matches;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _errorMessage = _cleanError(error);
      });
    }
  }

  String _cleanError(Object error) {
    final value = error.toString().replaceFirst('ApiException: ', '').trim();

    return value.isEmpty ? 'Could not load the fight card.' : value;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: BrioText(message)));
  }

  void _replaceMatch(EventMatch updated) {
    setState(() {
      _matches = _matches.map((match) {
        if (match.eventMatchId == updated.eventMatchId) {
          return updated;
        }

        return match;
      }).toList();
    });
  }

  Future<void> _scheduleMatch(EventMatch match) async {
    final initialDate =
        DateTime.tryParse(
          match.scheduledDate ?? widget.event.schedule.eventDate,
        ) ??
        DateTime.now();

    DateTime selectedDate = initialDate;

    TimeOfDay selectedTime =
        _parseTime(match.scheduledTime ?? widget.event.schedule.startTime) ??
        TimeOfDay.now();

    String selectedRing = match.ringName.trim().isNotEmpty
        ? match.ringName
        : _ringNames.first;

    int selectedFightOrder =
        match.fightOrder ?? (_fightCardMatches.indexOf(match) + 1);

    if (selectedFightOrder < 1) {
      selectedFightOrder = 1;
    }

    final result = await showDialog<_ScheduleResult>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const BrioText('Schedule match'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BrioText(
                      '${match.fighterA.boxer.displayName} vs ${match.fighterB.boxer.displayName}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),

                    const SizedBox(height: 18),

                    _DialogSelectionTile(
                      icon: Icons.calendar_today_outlined,
                      label: 'Date',
                      value: _formatDate(selectedDate),
                      onTap: () async {
                        final date = await showDatePicker(
                          context: dialogContext,
                          initialDate: selectedDate,
                          firstDate: DateTime.now().subtract(
                            const Duration(days: 365),
                          ),
                          lastDate: DateTime.now().add(
                            const Duration(days: 1825),
                          ),
                        );

                        if (date != null) {
                          setDialogState(() {
                            selectedDate = date;
                          });
                        }
                      },
                    ),

                    const SizedBox(height: 10),

                    _DialogSelectionTile(
                      icon: Icons.schedule_outlined,
                      label: 'Time',
                      value: _formatTime(selectedTime),
                      onTap: () async {
                        final time = await showTimePicker(
                          context: dialogContext,
                          initialTime: selectedTime,
                        );

                        if (time != null) {
                          setDialogState(() {
                            selectedTime = time;
                          });
                        }
                      },
                    ),

                    const SizedBox(height: 14),

                    DropdownButtonFormField<String>(
                      value: selectedRing,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: translateUi('Ring'),
                        border: OutlineInputBorder(),
                      ),
                      items: _ringNames.map((ringName) {
                        return DropdownMenuItem<String>(
                          value: ringName,
                          child: BrioText(ringName),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            selectedRing = value;
                          });
                        }
                      },
                    ),

                    const SizedBox(height: 14),

                    TextFormField(
                      initialValue: selectedFightOrder.toString(),
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: translateUi('Fight order'),
                        helperText: translateUi(
                          'Enter 1 for the first fight, 2 for the second, and so on.',
                        ),
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (value) {
                        selectedFightOrder = int.tryParse(value.trim()) ?? 0;
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                  },
                  child: const BrioText('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    if (selectedFightOrder < 1) {
                      ScaffoldMessenger.of(dialogContext)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          const SnackBar(
                            content: BrioText(
                              'Fight order must be a positive number.',
                            ),
                          ),
                        );

                      return;
                    }

                    Navigator.of(dialogContext).pop(
                      _ScheduleResult(
                        date: _formatDate(selectedDate),
                        time: _formatTime(selectedTime),
                        ringName: selectedRing,
                        fightOrder: selectedFightOrder,
                      ),
                    );
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                  ),
                  child: const BrioText('Save schedule'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result == null) {
      return;
    }

    await _runMatchUpdate(
      match: match,
      action: () {
        final ringIndex = _ringNames.indexOf(result.ringName);

        return _matchService.scheduleMatch(
          eventId: widget.event.eventId,
          eventMatchId: match.eventMatchId,
          scheduledDate: result.date,
          scheduledTime: result.time,
          ringId: 'ring-${ringIndex + 1}',
          ringName: result.ringName,
          fightOrder: result.fightOrder,
        );
      },
      successMessage: 'Match scheduled successfully.',
    );
  }

  Future<void> _moveMatch(EventMatch match, String action) async {
    await _runMatchUpdate(
      match: match,
      action: () {
        return _matchService.reorderMatch(
          eventId: widget.event.eventId,
          eventMatchId: match.eventMatchId,
          action: action,
        );
      },
      successMessage: 'Fight order updated.',
      reloadAfter: true,
    );
  }

  /// GT-UAT-013: pick corner colours or swap the fighters' corners.
  Future<void> _editCorners(EventMatch match) async {
    final corners = match.cornerView;
    if (corners == null) return;
    final choice = await showModalBottomSheet<_CornerChoice>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (_) => _CornerSheet(match: match, corners: corners),
    );
    if (choice == null || !mounted) return;
    await _runMatchUpdate(
      match: match,
      action: () async {
        await _matchService.setCorners(
          eventId: widget.event.eventId,
          eventMatchId: match.eventMatchId,
          colorA: choice.a,
          colorB: choice.b,
          swap: choice.swap,
        );
        return match;
      },
      successMessage: tr('Corners updated.', 'Esquinas actualizadas.'),
      reloadAfter: true,
    );
  }

  Future<void> _removeMatch(EventMatch match) async {
    final reasonController = TextEditingController();

    final reason = await showDialog<String?>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const BrioText('Remove match?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BrioText(
                tr(
                  '${match.fighterA.boxer.displayName} vs ${match.fighterB.boxer.displayName} will be removed from the fight card.',
                  '${match.fighterA.boxer.displayName} vs ${match.fighterB.boxer.displayName} se eliminará de la cartelera.',
                ),
              ),

              const SizedBox(height: 14),

              TextField(
                controller: reasonController,
                maxLines: 3,
                maxLength: 500,
                decoration: InputDecoration(
                  labelText: translateUi('Reason (optional)'),
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              child: const BrioText('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(reasonController.text.trim());
              },
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: const BrioText('Remove'),
            ),
          ],
        );
      },
    );

    reasonController.dispose();

    if (reason == null) {
      return;
    }

    await _runMatchUpdate(
      match: match,
      action: () {
        return _matchService.removeMatch(
          eventId: widget.event.eventId,
          eventMatchId: match.eventMatchId,
          reason: reason,
        );
      },
      successMessage: 'Match removed from the fight card.',
    );
  }

  Future<void> _runMatchUpdate({
    required EventMatch match,
    required Future<EventMatch> Function() action,
    required String successMessage,
    bool reloadAfter = false,
  }) async {
    if (_updatingIds.contains(match.eventMatchId)) {
      return;
    }

    setState(() {
      _updatingIds.add(match.eventMatchId);
    });

    try {
      final updated = await action();

      if (!mounted) {
        return;
      }

      _replaceMatch(updated);

      if (reloadAfter) {
        await _loadMatches(showLoading: false);
      }

      if (!mounted) {
        return;
      }

      _showMessage(successMessage);
    } catch (error) {
      if (!mounted) {
        return;
      }

      _showMessage(_cleanError(error));
    } finally {
      if (mounted) {
        setState(() {
          _updatingIds.remove(match.eventMatchId);
        });
      }
    }
  }

  Future<void> _openResult(EventMatch match) async {
    final updated = await Navigator.of(context).push<EventMatch>(
      MaterialPageRoute<EventMatch>(
        builder: (_) {
          return EventMatchResultScreen(
            eventId: widget.event.eventId,
            match: match,
          );
        },
      ),
    );

    if (!mounted || updated == null) {
      return;
    }

    _replaceMatch(updated);

    await _loadMatches(showLoading: false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: AppColors.background,
        elevation: 0,
        title: const BrioText(
          'Fight card',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _loadMatches,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            _FightCardHeader(
              eventName: widget.event.eventName,
              matchCount: _fightCardMatches.length,
              ringCount: widget.event.ringConfiguration.numberOfRings,
            ),

            _RingFilter(
              ringNames: _ringNames,
              selectedRing: _selectedRing,
              onSelected: (value) {
                setState(() {
                  _selectedRing = value;
                });
              },
            ),

            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            color: AppColors.primary,
          ),
        ),
      );
    }

    if (_errorMessage != null) {
      return _StateView(
        icon: Icons.cloud_off_outlined,
        title: 'Could not load fight card',
        message: _errorMessage!,
        buttonLabel: 'Try again',
        onPressed: _loadMatches,
      );
    }

    if (_fightCardMatches.isEmpty) {
      return const _StateView(
        icon: Icons.format_list_numbered_rounded,
        title: 'Fight card is empty',
        message: 'Accepted and trainer-approved matches will appear here.',
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () {
        return _loadMatches(showLoading: false);
      },
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
        itemCount: _fightCardMatches.length,
        separatorBuilder: (_, __) {
          return const SizedBox(height: 13);
        },
        itemBuilder: (context, index) {
          final match = _fightCardMatches[index];

          return _FightCardItem(
            position: match.fightOrder ?? index + 1,
            match: match,
            isUpdating: _updatingIds.contains(match.eventMatchId),
            onSchedule: () {
              _scheduleMatch(match);
            },
            onMoveUp: () {
              _moveMatch(match, 'MOVE_UP');
            },
            onMoveDown: () {
              _moveMatch(match, 'MOVE_DOWN');
            },
            onRemove: () {
              _removeMatch(match);
            },
            onRecordResult: () {
              _openResult(match);
            },
            onCorners: () {
              _editCorners(match);
            },
          );
        },
      ),
    );
  }
}

class _FightCardHeader extends StatelessWidget {
  const _FightCardHeader({
    required this.eventName,
    required this.matchCount,
    required this.ringCount,
  });

  final String eventName;
  final int matchCount;
  final int ringCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 8, 18, 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 45,
            height: 45,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.format_list_numbered_rounded,
              color: AppColors.white,
            ),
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
                    color: AppColors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                BrioText(
                  tr(
                    '$matchCount matches • $ringCount ${ringCount == 1 ? 'ring' : 'rings'}',
                    '$matchCount combates • $ringCount ${ringCount == 1 ? 'ring' : 'rings'}',
                  ),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10.5,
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

class _RingFilter extends StatelessWidget {
  const _RingFilter({
    required this.ringNames,
    required this.selectedRing,
    required this.onSelected,
  });

  final List<String> ringNames;
  final String selectedRing;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final values = <String>['ALL', ...ringNames];

    return SizedBox(
      height: 45,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        scrollDirection: Axis.horizontal,
        itemCount: values.length,
        separatorBuilder: (_, __) {
          return const SizedBox(width: 8);
        },
        itemBuilder: (context, index) {
          final value = values[index];

          final selected = value == selectedRing;

          return ChoiceChip(
            selected: selected,
            showCheckmark: false,
            label: BrioText(value == 'ALL' ? 'All rings' : value),
            onSelected: (_) {
              onSelected(value);
            },
            selectedColor: AppColors.primary,
            backgroundColor: AppColors.surface,
            side: BorderSide(
              color: selected ? AppColors.primary : AppColors.border,
            ),
            labelStyle: TextStyle(
              color: selected ? AppColors.white : AppColors.textPrimary,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          );
        },
      ),
    );
  }
}

class _FightCardItem extends StatelessWidget {
  const _FightCardItem({
    required this.position,
    required this.match,
    required this.isUpdating,
    required this.onSchedule,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onRemove,
    required this.onRecordResult,
    required this.onCorners,
  });

  final VoidCallback onCorners;

  final int position;
  final EventMatch match;
  final bool isUpdating;

  final VoidCallback onSchedule;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onRemove;
  final VoidCallback onRecordResult;

  Color get _statusColor {
    if (match.isCompleted) {
      return Colors.green;
    }

    if (match.isScheduled) {
      return AppColors.primary;
    }

    return Colors.orange;
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor;

    return Container(
      padding: const EdgeInsets.all(15),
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
              BrioText(
                '#$position',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),

              const SizedBox(width: 9),

              Expanded(
                child: BrioText(
                  match.matchTypeLabel,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: BrioText(
                  match.statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 15),

          Row(
            children: [
              Expanded(
                child: _Fighter(
                  fighter: match.fighterA,
                  side: 'A',
                  corner: match.cornerView?.a,
                  winner: match.cornerView?.winnerSide == 'A',
                ),
              ),

              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: BrioText(
                  'VS',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),

              Expanded(
                child: _Fighter(
                  fighter: match.fighterB,
                  side: 'B',
                  corner: match.cornerView?.b,
                  winner: match.cornerView?.winnerSide == 'B',
                ),
              ),
            ],
          ),

          const SizedBox(height: 15),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Wrap(
              spacing: 13,
              runSpacing: 8,
              children: [
                _MatchInfo(
                  icon: Icons.grid_view_outlined,
                  value: match.ringName.trim().isEmpty
                      ? 'Ring not set'
                      : match.ringName,
                ),
                _MatchInfo(
                  icon: Icons.calendar_today_outlined,
                  value: match.scheduledDate ?? 'Date not set',
                ),
                _MatchInfo(
                  icon: Icons.schedule_outlined,
                  value: match.scheduledTime ?? 'Time not set',
                ),
                _MatchInfo(
                  icon: Icons.repeat_rounded,
                  value: '${match.numberOfRounds} rounds',
                ),
              ],
            ),
          ),

          const SizedBox(height: 13),

          if (isUpdating)
            const Center(
              child: SizedBox(
                width: 21,
                height: 21,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: onMoveUp,
                  icon: const Icon(Icons.arrow_upward_rounded, size: 17),
                  label: const BrioOneLine('Move up'),
                ),
                OutlinedButton.icon(
                  onPressed: onMoveDown,
                  icon: const Icon(Icons.arrow_downward_rounded, size: 17),
                  label: const BrioOneLine('Move down'),
                ),
                OutlinedButton.icon(
                  onPressed: onSchedule,
                  icon: const Icon(Icons.edit_calendar_outlined, size: 17),
                  label: BrioOneLine(
                    match.isScheduled ? 'Reschedule' : 'Schedule',
                  ),
                ),
                // GT-UAT-013: corners change until the result is recorded.
                if (match.cornerView != null && match.result == null)
                  OutlinedButton.icon(
                    onPressed: onCorners,
                    icon: const Icon(Icons.palette_outlined, size: 17),
                    label: BrioOneLine(tr('Corners', 'Esquinas')),
                  ),
                if (match.result == null)
                  FilledButton.icon(
                    onPressed: onRecordResult,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.white,
                    ),
                    icon: const Icon(Icons.emoji_events_outlined, size: 17),
                    label: const BrioOneLine('Result'),
                  ),
                OutlinedButton.icon(
                  onPressed: onRemove,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                  ),
                  icon: const Icon(Icons.delete_outline, size: 17),
                  label: const BrioOneLine('Remove'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Fighter extends StatelessWidget {
  const _Fighter({
    required this.fighter,
    required this.side,
    this.corner,
    this.winner = false,
  });

  final EventMatchFighter fighter;
  final String side;

  /// GT-UAT-013: amateur corner colour (null for professional bouts).
  final CornerColor? corner;

  /// Recorded winner (never set for draws, no contests or pending results).
  final bool winner;

  @override
  Widget build(BuildContext context) {
    final cornerColor = corner;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: winner
                  ? AppColors.success
                  : (cornerColor?.color ?? Colors.transparent),
              width: winner ? 3 : 2,
            ),
          ),
          child: CircleAvatar(
          radius: 25,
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
        ),

        const SizedBox(height: 7),

        BrioText(
          fighter.boxer.displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: winner ? AppColors.success : AppColors.textPrimary,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
          ),
        ),

        const SizedBox(height: 4),

        if (cornerColor != null) ...[
          CornerChip(corner: cornerColor, dense: true),
          if (winner) ...[
            const SizedBox(height: 4),
            BrioText(
              cornerColor.winsLabel,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.success,
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
          const SizedBox(height: 3),
          BrioText(
            tr(
              '${fighter.boxer.age} yrs',
              '${fighter.boxer.age} años',
            ),
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 8.5,
            ),
          ),
        ] else
          BrioText(
            tr(
              'Corner $side • ${fighter.boxer.age} yrs',
              'Esquina $side • ${fighter.boxer.age} años',
            ),
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 8.5,
            ),
          ),
      ],
    );
  }
}

class _CornerChoice {
  const _CornerChoice({this.a, this.b, this.swap = false});
  final String? a;
  final String? b;
  final bool swap;
}

/// GT-UAT-013: corner colour picker with a one-tap fighter swap.
class _CornerSheet extends StatefulWidget {
  const _CornerSheet({required this.match, required this.corners});

  final EventMatch match;
  final CornerView corners;

  @override
  State<_CornerSheet> createState() => _CornerSheetState();
}

class _CornerSheetState extends State<_CornerSheet> {
  late String _a = widget.corners.a.key;
  late String _b = widget.corners.b.key;

  Widget _row(String name, String selected, ValueChanged<String> onPick, String other) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BrioText(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in CornerColor.palette)
              ChoiceChip(
                showCheckmark: false,
                selected: selected == c.key,
                onSelected: c.key == other ? null : (_) => onPick(c.key),
                avatar: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: c.color,
                    shape: BoxShape.circle,
                    border: c.light
                        ? Border.all(color: const Color(0xFF9E9E9E))
                        : null,
                  ),
                ),
                label: BrioOneLine(c.name),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.match;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BrioText(
              tr('Corners', 'Esquinas'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            BrioText(
              tr(
                'Choose a colour for each boxer. Two boxers cannot share a colour.',
                'Elige un color para cada boxeador. Dos boxeadores no pueden compartir color.',
              ),
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            _row(m.fighterA.boxer.displayName, _a, (v) => setState(() => _a = v), _b),
            const SizedBox(height: 16),
            _row(m.fighterB.boxer.displayName, _b, (v) => setState(() => _b = v), _a),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: () =>
                  Navigator.of(context).pop(const _CornerChoice(swap: true)),
              icon: const Icon(Icons.swap_horiz_rounded),
              label: BrioOneLine(
                tr('Swap boxers between corners', 'Intercambiar boxeadores de esquina'),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: _a == _b
                  ? null
                  : () => Navigator.of(context).pop(_CornerChoice(a: _a, b: _b)),
              child: BrioOneLine(tr('Save corners', 'Guardar esquinas')),
            ),
          ],
        ),
      ),
    );
  }
}

class _MatchInfo extends StatelessWidget {
  const _MatchInfo({required this.icon, required this.value});

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: AppColors.primary, size: 14),
        const SizedBox(width: 5),
        Flexible(
          child: BrioText(
            value,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _DialogSelectionTile extends StatelessWidget {
  const _DialogSelectionTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: const BorderSide(color: AppColors.border),
      ),
      leading: Icon(icon, color: AppColors.primary),
      title: BrioText(
        label,
        style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
      ),
      subtitle: BrioText(
        value,
        style: const TextStyle(
          fontSize: 12,
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
    );
  }
}

class _StateView extends StatelessWidget {
  const _StateView({
    required this.icon,
    required this.title,
    required this.message,
    this.buttonLabel,
    this.onPressed,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? buttonLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.primary, size: 48),
            const SizedBox(height: 16),
            BrioText(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 7),
            BrioText(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
                height: 1.45,
              ),
            ),
            if (buttonLabel != null && onPressed != null) ...[
              const SizedBox(height: 17),
              FilledButton(onPressed: onPressed, child: BrioText(buttonLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

class _ScheduleResult {
  const _ScheduleResult({
    required this.date,
    required this.time,
    required this.ringName,
    required this.fightOrder,
  });

  final String date;
  final String time;
  final String ringName;
  final int fightOrder;
}

TimeOfDay? _parseTime(String value) {
  final parts = value.trim().split(':');

  if (parts.length < 2) {
    return null;
  }

  final hour = int.tryParse(parts[0]);

  final minute = int.tryParse(parts[1]);

  if (hour == null ||
      minute == null ||
      hour < 0 ||
      hour > 23 ||
      minute < 0 ||
      minute > 59) {
    return null;
  }

  return TimeOfDay(hour: hour, minute: minute);
}

String _formatDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');

  final day = date.day.toString().padLeft(2, '0');

  return '${date.year}-$month-$day';
}

String _formatTime(TimeOfDay time) {
  final hour = time.hour.toString().padLeft(2, '0');

  final minute = time.minute.toString().padLeft(2, '0');

  return '$hour:$minute';
}
