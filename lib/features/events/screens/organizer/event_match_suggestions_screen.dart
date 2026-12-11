import '../../../../core/ui/brio_ui.dart';
import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';

import '../../../../core/theme/app_colors.dart';
import '../../models/event_match.dart';
import '../../services/event_match_service.dart';

class _AcceptedMatchInput {
  const _AcceptedMatchInput({
    required this.message,
    required this.contractedWeightKg,
    required this.weightClass,
  });

  final String message;
  final double contractedWeightKg;
  final String weightClass;
}

String _weightText(double value) {
  if (value == value.roundToDouble()) return value.toInt().toString();
  return value.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
}

class EventMatchSuggestionsScreen extends StatefulWidget {
  const EventMatchSuggestionsScreen({
    required this.eventId,
    required this.eventName,
    super.key,
  });

  final String eventId;
  final String eventName;

  @override
  State<EventMatchSuggestionsScreen> createState() {
    return _EventMatchSuggestionsScreenState();
  }
}

class _EventMatchSuggestionsScreenState
    extends State<EventMatchSuggestionsScreen> {
  late final EventMatchService _matchService;

  List<EventMatch> _matches = const <EventMatch>[];

  final Set<String> _updatingMatchIds = <String>{};

  bool _isLoading = true;
  bool _isGenerating = false;
  String? _errorMessage;
  String _selectedFilter = 'ALL';

  static const List<_MatchFilter> _filters = [
    _MatchFilter(value: 'ALL', label: 'All'),
    _MatchFilter(value: 'SUGGESTED', label: 'Suggested'),
    _MatchFilter(value: 'PENDING_TRAINER_APPROVAL', label: 'Trainer review'),
    _MatchFilter(value: 'CONFIRMED', label: 'Confirmed'),
    _MatchFilter(value: 'REJECTED', label: 'Rejected'),
  ];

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

  List<EventMatch> get _filteredMatches {
    if (_selectedFilter == 'ALL') {
      return _matches;
    }

    return _matches.where((match) {
      return match.status.toUpperCase() == _selectedFilter;
    }).toList();
  }

  int _countForStatus(String status) {
    if (status == 'ALL') {
      return _matches.length;
    }

    return _matches.where((match) {
      return match.status.toUpperCase() == status;
    }).length;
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
        eventId: widget.eventId,
      );

      matches.sort((first, second) {
        if (first.isSuggested && !second.isSuggested) {
          return -1;
        }

        if (!first.isSuggested && second.isSuggested) {
          return 1;
        }

        return second.compatibility.score.compareTo(first.compatibility.score);
      });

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

  Future<void> _generateSuggestions() async {
    if (_isGenerating) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const BrioText('Generate match suggestions?'),
          content: const BrioText(
            'Brio will compare approved fighters using age, weight, boxing level, gender, location and fight records.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const BrioText('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              icon: const Icon(Icons.auto_awesome_rounded),
              label: const BrioOneLine('Generate'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    setState(() {
      _isGenerating = true;
    });

    try {
      final suggestions = await _matchService.generateSuggestions(
        widget.eventId,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _isGenerating = false;
      });

      await _loadMatches(showLoading: false);

      if (!mounted) {
        return;
      }

      _showMessage(
        suggestions.isEmpty
            ? 'No compatible new matches were found.'
            : tr(
                '${suggestions.length} match ${suggestions.length == 1 ? 'suggestion' : 'suggestions'} generated.',
                '${suggestions.length == 1 ? 'Se generó 1 sugerencia' : 'Se generaron ${suggestions.length} sugerencias'} de combate.',
              ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isGenerating = false;
      });

      _showMessage(_cleanError(error));
    }
  }

  Future<void> _acceptSuggestion(EventMatch match) async {
    final messageController = TextEditingController();
    final contractedWeightController = TextEditingController(
      text: _weightText(
        match.contractedWeightKg > 0
            ? match.contractedWeightKg
            : match.fighterA.division.weightKg,
      ),
    );
    final weightClassController = TextEditingController(
      text: match.weightClass.isNotEmpty
          ? match.weightClass
          : match.fighterA.division.weightClass,
    );

    final input = await showDialog<_AcceptedMatchInput?>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const BrioText('Accept this match?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BrioText(
                '${match.fighterA.boxer.displayName} vs ${match.fighterB.boxer.displayName}',
              ),
              const SizedBox(height: 9),
              const BrioText(
                'The match will be sent to any required trainers for approval.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: contractedWeightController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: translateUi('Contracted fight weight (kg) *'),
                  hintText: translateUi('Example: 50'),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: weightClassController,
                decoration: InputDecoration(
                  labelText: translateUi('Weight class'),
                  hintText: translateUi('Example: 50 kg'),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: messageController,
                maxLines: 3,
                maxLength: 500,
                decoration: InputDecoration(
                  labelText: translateUi('Message to trainers (optional)'),
                  hintText: translateUi(
                    'Add rules or important match information',
                  ),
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
                final contractedWeight = double.tryParse(
                  contractedWeightController.text.trim(),
                );
                if (contractedWeight == null ||
                    contractedWeight < 20 ||
                    contractedWeight > 300) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: BrioText(
                        'Enter a contracted weight from 20 to 300 kg.',
                      ),
                    ),
                  );
                  return;
                }
                Navigator.of(dialogContext).pop(
                  _AcceptedMatchInput(
                    message: messageController.text.trim(),
                    contractedWeightKg: contractedWeight,
                    weightClass: weightClassController.text.trim().isEmpty
                        ? '${_weightText(contractedWeight)} kg'
                        : weightClassController.text.trim(),
                  ),
                );
              },
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              child: const BrioText('Accept match'),
            ),
          ],
        );
      },
    );

    messageController.dispose();
    contractedWeightController.dispose();
    weightClassController.dispose();

    if (input == null) {
      return;
    }

    await _respondToSuggestion(
      match: match,
      accept: true,
      message: input.message,
      contractedWeightKg: input.contractedWeightKg,
      weightClass: input.weightClass,
    );
  }

  Future<void> _rejectSuggestion(EventMatch match) async {
    final reasonController = TextEditingController();

    final reason = await showDialog<String?>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const BrioText('Reject suggestion?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BrioText(
                '${match.fighterA.boxer.displayName} vs ${match.fighterB.boxer.displayName}',
              ),
              const SizedBox(height: 14),
              TextField(
                controller: reasonController,
                maxLines: 3,
                maxLength: 500,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: translateUi('Rejection reason'),
                  hintText: translateUi(
                    'Explain why this pairing is unsuitable',
                  ),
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
                final reason = reasonController.text.trim();

                if (reason.isEmpty) {
                  return;
                }

                Navigator.of(dialogContext).pop(reason);
              },
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: const BrioText('Reject'),
            ),
          ],
        );
      },
    );

    reasonController.dispose();

    if (reason == null || reason.trim().isEmpty) {
      return;
    }

    await _respondToSuggestion(match: match, accept: false, message: reason);
  }

  Future<void> _respondToSuggestion({
    required EventMatch match,
    required bool accept,
    required String message,
    double? contractedWeightKg,
    String? weightClass,
  }) async {
    if (_updatingMatchIds.contains(match.eventMatchId)) {
      return;
    }

    setState(() {
      _updatingMatchIds.add(match.eventMatchId);
    });

    try {
      final updated = await _matchService.respondToSuggestion(
        eventId: widget.eventId,
        eventMatchId: match.eventMatchId,
        accept: accept,
        message: message,
        contractedWeightKg: contractedWeightKg,
        weightClass: weightClass,
      );

      if (!mounted) {
        return;
      }

      _replaceMatch(updated);

      _showMessage(
        accept
            ? updated.isPendingTrainerApproval
                  ? 'Match sent to trainers for approval.'
                  : 'Match accepted and confirmed.'
            : 'Match suggestion rejected.',
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      _showMessage(_cleanError(error));
    } finally {
      if (mounted) {
        setState(() {
          _updatingMatchIds.remove(match.eventMatchId);
        });
      }
    }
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

  String _cleanError(Object error) {
    final value = error.toString().replaceFirst('ApiException: ', '').trim();

    return value.isEmpty ? 'Something went wrong.' : value;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: BrioText(message)));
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
          'Match suggestions',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _isLoading || _isGenerating ? null : _loadMatches,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            _EventHeader(
              eventName: widget.eventName,
              matchCount: _matches.length,
              suggestedCount: _countForStatus('SUGGESTED'),
              confirmedCount: _countForStatus('CONFIRMED'),
              isGenerating: _isGenerating,
              onGenerate: _generateSuggestions,
            ),

            _FilterBar(
              filters: _filters,
              selectedFilter: _selectedFilter,
              countForFilter: _countForStatus,
              onSelected: (value) {
                setState(() {
                  _selectedFilter = value;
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
        title: 'Could not load matches',
        message: _errorMessage!,
        buttonLabel: 'Try again',
        onPressed: _loadMatches,
      );
    }

    if (_matches.isEmpty) {
      return _StateView(
        icon: Icons.auto_awesome_outlined,
        title: 'No match suggestions yet',
        message:
            'Approve eligible fighters, then let Brio automatically suggest compatible matches.',
        buttonLabel: 'Generate suggestions',
        onPressed: _generateSuggestions,
      );
    }

    if (_filteredMatches.isEmpty) {
      return const _StateView(
        icon: Icons.filter_alt_off_outlined,
        title: 'No matches found',
        message: 'There are no matches in this category.',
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
        itemCount: _filteredMatches.length,
        separatorBuilder: (_, __) {
          return const SizedBox(height: 13);
        },
        itemBuilder: (context, index) {
          final match = _filteredMatches[index];

          return _MatchCard(
            match: match,
            isUpdating: _updatingMatchIds.contains(match.eventMatchId),
            onAccept: () {
              _acceptSuggestion(match);
            },
            onReject: () {
              _rejectSuggestion(match);
            },
          );
        },
      ),
    );
  }
}

class _EventHeader extends StatelessWidget {
  const _EventHeader({
    required this.eventName,
    required this.matchCount,
    required this.suggestedCount,
    required this.confirmedCount,
    required this.isGenerating,
    required this.onGenerate,
  });

  final String eventName;
  final int matchCount;
  final int suggestedCount;
  final int confirmedCount;
  final bool isGenerating;
  final VoidCallback onGenerate;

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BrioText(
            eventName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 13),

          Row(
            children: [
              Expanded(
                child: _HeaderValue(value: matchCount, label: 'Total'),
              ),
              Expanded(
                child: _HeaderValue(value: suggestedCount, label: 'Suggested'),
              ),
              Expanded(
                child: _HeaderValue(value: confirmedCount, label: 'Confirmed'),
              ),
            ],
          ),

          const SizedBox(height: 14),

          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: isGenerating ? null : onGenerate,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              icon: isGenerating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.white,
                      ),
                    )
                  : const Icon(Icons.auto_awesome_rounded),
              label: BrioOneLine(
                isGenerating ? 'Generating...' : 'Generate suggestions',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderValue extends StatelessWidget {
  const _HeaderValue({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        BrioText(
          '$value',
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        BrioText(
          label,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 9.5),
        ),
      ],
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.filters,
    required this.selectedFilter,
    required this.countForFilter,
    required this.onSelected,
  });

  final List<_MatchFilter> filters;
  final String selectedFilter;
  final int Function(String) countForFilter;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        scrollDirection: Axis.horizontal,
        itemCount: filters.length,
        separatorBuilder: (_, __) {
          return const SizedBox(width: 8);
        },
        itemBuilder: (context, index) {
          final filter = filters[index];

          final selected = selectedFilter == filter.value;

          return ChoiceChip(
            selected: selected,
            showCheckmark: false,
            label: BrioText('${filter.label} ${countForFilter(filter.value)}'),
            onSelected: (_) {
              onSelected(filter.value);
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

class _MatchCard extends StatelessWidget {
  const _MatchCard({
    required this.match,
    required this.isUpdating,
    required this.onAccept,
    required this.onReject,
  });

  final EventMatch match;
  final bool isUpdating;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  Color get _statusColor {
    if (match.isConfirmed) {
      return Colors.green;
    }

    if (match.isPendingTrainerApproval) {
      return Colors.orange;
    }

    if (match.status == 'REJECTED') {
      return Colors.red;
    }

    return AppColors.primary;
  }

  Color get _scoreColor {
    if (match.compatibility.score >= 80) {
      return Colors.green;
    }

    if (match.compatibility.score >= 60) {
      return Colors.orange;
    }

    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor;
    final scoreColor = _scoreColor;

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

              const Spacer(),

              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: scoreColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: BrioText(
                  tr(
                    '${match.compatibility.score}% match',
                    '${match.compatibility.score}% compatible',
                  ),
                  style: TextStyle(
                    color: scoreColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _FighterView(fighter: match.fighterA, side: 'A'),
              ),

              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 28),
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
                child: _FighterView(fighter: match.fighterB, side: 'B'),
              ),
            ],
          ),

          const SizedBox(height: 16),

          _ComparisonGrid(match: match),

          if (match.compatibility.warnings.isNotEmpty) ...[
            const SizedBox(height: 13),

            _MessageBox(
              icon: Icons.warning_amber_rounded,
              color: Colors.orange,
              title: 'Warnings',
              messages: match.compatibility.warnings,
            ),
          ],

          if (match.compatibility.reasons.isNotEmpty) ...[
            const SizedBox(height: 10),

            _MessageBox(
              icon: Icons.check_circle_outline,
              color: Colors.green,
              title: 'Compatibility',
              messages: match.compatibility.reasons,
            ),
          ],

          if (match.rejectionReason?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 10),

            _MessageBox(
              icon: Icons.cancel_outlined,
              color: Colors.red,
              title: 'Rejected',
              messages: [match.rejectionReason!],
            ),
          ],

          const SizedBox(height: 14),

          const Divider(height: 1, color: AppColors.border),

          const SizedBox(height: 12),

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
          else if (match.isSuggested)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onReject,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                    ),
                    child: const BrioText('Reject'),
                  ),
                ),

                const SizedBox(width: 9),

                Expanded(
                  child: FilledButton(
                    onPressed: onAccept,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.white,
                    ),
                    child: const BrioText('Accept'),
                  ),
                ),
              ],
            )
          else
            _TrainerStatus(match: match),
        ],
      ),
    );
  }
}

class _FighterView extends StatelessWidget {
  const _FighterView({required this.fighter, required this.side});

  final EventMatchFighter fighter;
  final String side;

  @override
  Widget build(BuildContext context) {
    final boxer = fighter.boxer;

    return Column(
      children: [
        CircleAvatar(
          radius: 27,
          backgroundColor: AppColors.primary,
          backgroundImage: boxer.profilePhotoUrl.trim().isNotEmpty
              ? NetworkImage(boxer.profilePhotoUrl)
              : null,
          child: boxer.profilePhotoUrl.trim().isEmpty
              ? BrioText(
                  boxer.initials,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontWeight: FontWeight.w800,
                  ),
                )
              : null,
        ),

        const SizedBox(height: 8),

        BrioText(
          boxer.displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
          ),
        ),

        const SizedBox(height: 3),

        BrioText(
          tr('Corner $side', 'Esquina $side'),
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 9),
        ),

        const SizedBox(height: 5),

        BrioText(
          tr(
            '${boxer.age} yrs • ${fighter.division.weightClass.isEmpty ? '${fighter.division.weightKg.toStringAsFixed(1)} kg' : fighter.division.weightClass}',
            '${boxer.age} años • ${fighter.division.weightClass.isEmpty ? '${fighter.division.weightKg.toStringAsFixed(1)} kg' : translateUi(fighter.division.weightClass)}',
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 9.5),
        ),

        const SizedBox(height: 3),

        BrioText(
          boxer.record.formatted,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _ComparisonGrid extends StatelessWidget {
  const _ComparisonGrid({required this.match});

  final EventMatch match;

  @override
  Widget build(BuildContext context) {
    final weightDifference = match.compatibility.weightDifferenceKg;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _ComparisonValue(
                  label: 'Age difference',
                  value: '${match.compatibility.ageDifference} years',
                ),
              ),
              Expanded(
                child: _ComparisonValue(
                  label: 'Weight difference',
                  value: weightDifference == null
                      ? 'Unknown'
                      : '${weightDifference.toStringAsFixed(1)} kg',
                ),
              ),
            ],
          ),

          const SizedBox(height: 11),

          Row(
            children: [
              Expanded(
                child: _ComparisonValue(
                  label: 'Same level',
                  value: match.compatibility.sameLevel ? 'Yes' : 'No',
                ),
              ),
              Expanded(
                child: _ComparisonValue(
                  label: 'Same gender',
                  value: match.compatibility.sameGender ? 'Yes' : 'No',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ComparisonValue extends StatelessWidget {
  const _ComparisonValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BrioText(
          label,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 9),
        ),
        const SizedBox(height: 3),
        BrioText(
          value,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _MessageBox extends StatelessWidget {
  const _MessageBox({
    required this.icon,
    required this.color,
    required this.title,
    required this.messages,
  });

  final IconData icon;
  final Color color;
  final String title;
  final List<String> messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 6),
              Flexible(
                child: BrioText(
                  title,
                  style: TextStyle(
                    color: color,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ...messages.map((message) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: BrioText(
                '• $message',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 9.5,
                  height: 1.35,
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _TrainerStatus extends StatelessWidget {
  const _TrainerStatus({required this.match});

  final EventMatch match;

  @override
  Widget build(BuildContext context) {
    if (match.isConfirmed) {
      return const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle_rounded, color: Colors.green, size: 18),
          SizedBox(width: 7),
          Flexible(
            child: BrioText(
              'Match confirmed',
              style: TextStyle(
                color: Colors.green,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      );
    }

    if (match.isPendingTrainerApproval) {
      final approved = match.trainerApprovals
          .where((approval) => approval.isApproved)
          .length;

      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.hourglass_top_rounded,
            color: Colors.orange,
            size: 18,
          ),
          const SizedBox(width: 7),
          Flexible(
            child: BrioText(
              tr(
                'Waiting for trainers • $approved/${match.trainerApprovals.length} approved',
                'Esperando a los entrenadores • $approved/${match.trainerApprovals.length} aprobados',
              ),
              style: const TextStyle(
                color: Colors.orange,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      );
    }

    return BrioText(
      match.statusLabel,
      textAlign: TextAlign.center,
      style: const TextStyle(
        color: AppColors.textSecondary,
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
      ),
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
              FilledButton.icon(
                onPressed: onPressed,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.white,
                ),
                icon: const Icon(Icons.auto_awesome_rounded),
                label: BrioOneLine(buttonLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MatchFilter {
  const _MatchFilter({required this.value, required this.label});

  final String value;
  final String label;
}
