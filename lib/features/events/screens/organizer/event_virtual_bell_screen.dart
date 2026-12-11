import '../../../../core/ui/brio_ui.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/theme/app_colors.dart';
import '../../models/brio_event.dart';
import '../../models/event_match.dart';
import '../../models/live_ring.dart';
import '../../services/live_ring_service.dart';
import '../../services/display_session_service.dart';

class EventVirtualBellScreen extends StatefulWidget {
  const EventVirtualBellScreen({
    required this.event,
    required this.ringId,
    required this.ringName,
    super.key,
  });

  final BrioEvent event;
  final String ringId;
  final String ringName;

  @override
  State<EventVirtualBellScreen> createState() => _EventVirtualBellScreenState();
}

class _EventVirtualBellScreenState extends State<EventVirtualBellScreen> {
  late final LiveRingService _service;
  late final DisplaySessionService _displaySessionService;

  LiveRingResponse? _response;
  Timer? _clockTimer;
  Timer? _refreshTimer;

  bool _isLoading = true;
  bool _isControlling = false;
  bool _isPairingDisplay = false;
  String? _errorMessage;
  int _displaySeconds = 0;

  LiveRing? get _ring => _response?.ring;

  @override
  void initState() {
    super.initState();
    _service = LiveRingService();
    _displaySessionService = DisplaySessionService();
    _loadRing();

    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());

    _refreshTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _loadRing(showLoading: false, silent: true),
    );
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _refreshTimer?.cancel();
    _service.dispose();
    _displaySessionService.dispose();
    super.dispose();
  }

  void _tick() {
    final ring = _ring;

    if (!mounted || ring == null) {
      return;
    }

    if ((ring.isRoundActive || ring.isRestPeriod) && _displaySeconds > 0) {
      setState(() {
        _displaySeconds--;
      });
    }
  }

  Future<void> _loadRing({bool showLoading = true, bool silent = false}) async {
    if (showLoading && mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final response = await _service.getLiveRing(
        eventId: widget.event.eventId,
        ringId: widget.ringId,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _response = response;
        _displaySeconds = response.ring.remainingSeconds;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (error) {
      if (!mounted || silent) {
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

    return value.isEmpty ? 'Could not load the virtual bell.' : value;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: BrioText(message)));
  }

  Future<void> _connectDisplay() async {
    if (_isPairingDisplay) {
      return;
    }

    final sessionId = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const _DisplayQrScannerScreen()),
    );

    if (sessionId == null || sessionId.trim().isEmpty || !mounted) {
      return;
    }

    setState(() {
      _isPairingDisplay = true;
    });

    try {
      await _displaySessionService.pairDisplaySession(
        sessionId: sessionId,
        eventId: widget.event.eventId,
        ringId: widget.ringId,
      );

      if (mounted) {
        _showMessage(
          tr(
            '${widget.ringName} is now connected to the display.',
            '${widget.ringName} ya está conectado a la pantalla.',
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        _showMessage(_cleanError(error));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isPairingDisplay = false;
        });
      }
    }
  }

  Future<void> _control(
    Future<LiveRing> Function() action, {
    required String successMessage,
  }) async {
    if (_isControlling) {
      return;
    }

    setState(() {
      _isControlling = true;
    });

    try {
      final updatedRing = await action();

      if (!mounted) {
        return;
      }

      final current = _response;

      if (current != null) {
        setState(() {
          _response = LiveRingResponse(
            isOrganizer: current.isOrganizer,
            event: current.event,
            ring: updatedRing,
            currentMatch: current.currentMatch,
            nextMatch: current.nextMatch,
          );
          _displaySeconds = updatedRing.remainingSeconds;
        });
      }

      await _loadRing(showLoading: false, silent: true);

      if (mounted) {
        _showMessage(successMessage);
      }
    } catch (error) {
      if (mounted) {
        _showMessage(_cleanError(error));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isControlling = false;
        });
      }
    }
  }

  Future<void> _addTime() async {
    final seconds = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        return SimpleDialog(
          title: const BrioText('Add extra time'),
          children: [15, 30, 60, 120].map((value) {
            return SimpleDialogOption(
              onPressed: () {
                Navigator.of(dialogContext).pop(value);
              },
              child: BrioText(
                value < 60
                    ? tr('$value seconds', '$value segundos')
                    : tr(
                        '${value ~/ 60} ${value == 60 ? 'minute' : 'minutes'}',
                        '${value ~/ 60} ${value == 60 ? 'minuto' : 'minutos'}',
                      ),
              ),
            );
          }).toList(),
        );
      },
    );

    if (seconds == null) {
      return;
    }

    await _control(
      () => _service.addTime(
        eventId: widget.event.eventId,
        ringId: widget.ringId,
        seconds: seconds,
      ),
      successMessage: 'Extra time added.',
    );
  }

  Future<void> _confirmEndMatch() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const BrioText('End this match?'),
          content: const BrioText(
            'The timer will stop and the match will wait for its result.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const BrioText('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: const BrioText('End match'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    await _control(
      () => _service.endMatch(
        eventId: widget.event.eventId,
        ringId: widget.ringId,
      ),
      successMessage: 'Match ended.',
    );
  }

  String get _formattedTime {
    final safeSeconds = _displaySeconds < 0 ? 0 : _displaySeconds;
    final minutes = safeSeconds ~/ 60;
    final seconds = safeSeconds % 60;

    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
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
          'Virtual Bell',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: translateUi('Connect display'),
            onPressed: _isLoading || _isPairingDisplay ? null : _connectDisplay,
            icon: _isPairingDisplay
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                    ),
                  )
                : const Icon(Icons.cast_connected_rounded),
          ),
          IconButton(
            onPressed: _isLoading ? null : () => _loadRing(showLoading: false),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(top: false, child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: AppColors.primary,
          strokeWidth: 2.3,
        ),
      );
    }

    if (_errorMessage != null || _response == null) {
      return _StateView(
        icon: Icons.notifications_off_outlined,
        title: 'Could not load the ring',
        message: _errorMessage ?? 'The live ring is unavailable.',
        onRetry: _loadRing,
      );
    }

    final response = _response!;
    final ring = response.ring;

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => _loadRing(showLoading: false),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 34),
        children: [
          _EventHeader(
            eventName: response.event.eventName,
            ringName: ring.ringName.trim().isEmpty
                ? widget.ringName
                : ring.ringName,
            phase: ring.phaseLabel,
          ),
          const SizedBox(height: 16),
          _CurrentMatchCard(match: response.currentMatch),
          const SizedBox(height: 16),
          _TimerCard(
            time: _formattedTime,
            phase: ring.phaseLabel,
            round: ring.currentRound,
            rounds: ring.numberOfRounds,
            warning:
                ring.finalWarningActive ||
                (ring.isRoundActive &&
                    _displaySeconds > 0 &&
                    _displaySeconds <= ring.finalWarningSeconds),
          ),
          const SizedBox(height: 16),
          if (_isControlling)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 15),
              child: Center(
                child: CircularProgressIndicator(
                  color: AppColors.primary,
                  strokeWidth: 2.2,
                ),
              ),
            )
          else if (!response.isOrganizer)
            const _NoticeCard(
              message:
                  'You can watch this live ring, but only the organizer can control the bell.',
            )
          else
            _buildControls(ring),
          const SizedBox(height: 18),
          _NextMatchCard(
            match: response.nextMatch,
            enabled: response.isOrganizer && !_isControlling,
            onLoad: () => _control(
              () => _service.loadNextMatch(
                eventId: widget.event.eventId,
                ringId: widget.ringId,
              ),
              successMessage: 'Next match loaded.',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControls(LiveRing ring) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _ControlButton(
                icon: ring.isPaused
                    ? Icons.play_arrow_rounded
                    : ring.isRoundActive || ring.isRestPeriod
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
                label: ring.isPaused
                    ? 'Resume'
                    : ring.isRoundActive || ring.isRestPeriod
                    ? 'Pause'
                    : 'Start match',
                primary: true,
                onPressed: () {
                  if (ring.isPaused) {
                    _control(
                      () => _service.resume(
                        eventId: widget.event.eventId,
                        ringId: widget.ringId,
                      ),
                      successMessage: 'Timer resumed.',
                    );
                  } else if (ring.isRoundActive || ring.isRestPeriod) {
                    _control(
                      () => _service.pause(
                        eventId: widget.event.eventId,
                        ringId: widget.ringId,
                      ),
                      successMessage: 'Timer paused.',
                    );
                  } else {
                    _control(
                      () => _service.startMatch(
                        eventId: widget.event.eventId,
                        ringId: widget.ringId,
                      ),
                      successMessage: 'Match started.',
                    );
                  }
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ControlButton(
                icon: Icons.notifications_active_outlined,
                label: 'Sound bell',
                primary: true,
                onPressed: () => _control(
                  () => _service.soundBell(
                    eventId: widget.event.eventId,
                    ringId: widget.ringId,
                  ),
                  successMessage: 'Bell sounded.',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 9,
            crossAxisSpacing: 9,
            mainAxisExtent: 100,
          ),
          children: [
            _SmallControl(
              icon: Icons.stop_circle_outlined,
              label: 'End round',
              onPressed: () => _control(
                () => _service.endRound(
                  eventId: widget.event.eventId,
                  ringId: widget.ringId,
                ),
                successMessage: 'Round ended.',
              ),
            ),
            _SmallControl(
              icon: Icons.skip_next_rounded,
              label: 'Next round',
              onPressed: () => _control(
                () => _service.nextRound(
                  eventId: widget.event.eventId,
                  ringId: widget.ringId,
                ),
                successMessage: 'Next round started.',
              ),
            ),
            _SmallControl(
              icon: Icons.fast_forward_rounded,
              label: 'Skip rest',
              onPressed: () => _control(
                () => _service.skipRest(
                  eventId: widget.event.eventId,
                  ringId: widget.ringId,
                ),
                successMessage: 'Rest period skipped.',
              ),
            ),
            _SmallControl(
              icon: Icons.more_time_rounded,
              label: 'Add time',
              onPressed: _addTime,
            ),
            _SmallControl(
              icon: Icons.restart_alt_rounded,
              label: 'Reset timer',
              onPressed: () => _control(
                () => _service.resetTimer(
                  eventId: widget.event.eventId,
                  ringId: widget.ringId,
                ),
                successMessage: 'Timer reset.',
              ),
            ),
            _SmallControl(
              icon: Icons.flag_outlined,
              label: 'End match',
              color: Colors.red,
              onPressed: _confirmEndMatch,
            ),
          ],
        ),
      ],
    );
  }
}

class _EventHeader extends StatelessWidget {
  const _EventHeader({
    required this.eventName,
    required this.ringName,
    required this.phase,
  });

  final String eventName;
  final String ringName;
  final String phase;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _cardDecoration,
      child: Row(
        children: [
          const CircleAvatar(
            backgroundColor: AppColors.primary,
            child: Icon(Icons.sports_mma, color: AppColors.white),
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
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                BrioText(
                  tr('$ringName • Live control', '$ringName • Control en vivo'),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          _StatusBadge(label: phase),
        ],
      ),
    );
  }
}

class _CurrentMatchCard extends StatelessWidget {
  const _CurrentMatchCard({required this.match});

  final EventMatch? match;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BrioText(
            'NOW BOXING',
            style: TextStyle(
              color: AppColors.primary,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 14),
          if (match == null)
            const BrioText(
              'No match is loaded in this ring.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
            )
          else
            Row(
              children: [
                Expanded(child: _Fighter(fighter: match!.fighterA)),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: BrioText(
                    'VS',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Expanded(child: _Fighter(fighter: match!.fighterB)),
              ],
            ),
        ],
      ),
    );
  }
}

class _Fighter extends StatelessWidget {
  const _Fighter({required this.fighter});

  final EventMatchFighter fighter;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        CircleAvatar(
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
        const SizedBox(height: 7),
        BrioText(
          fighter.boxer.displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        BrioText(
          'Age ${fighter.boxer.age}',
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 9),
        ),
      ],
    );
  }
}

class _TimerCard extends StatelessWidget {
  const _TimerCard({
    required this.time,
    required this.phase,
    required this.round,
    required this.rounds,
    required this.warning,
  });

  final String time;
  final String phase;
  final int round;
  final int rounds;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final color = warning ? Colors.red : AppColors.primary;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 25, horizontal: 18),
      decoration: _cardDecoration,
      child: Column(
        children: [
          BrioText(
            tr('Round $round of $rounds', 'Round $round de $rounds'),
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 18),
          Container(
            width: 190,
            height: 190,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 12),
              color: AppColors.background,
            ),
            child: BrioText(
              time,
              style: TextStyle(
                color: warning ? Colors.red : AppColors.textPrimary,
                fontSize: 45,
                fontWeight: FontWeight.w800,
                letterSpacing: -2,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 7),
              Flexible(
                child: BrioText(
                  warning ? 'Final warning' : phase,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      child: primary
          ? FilledButton.icon(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
              ),
              icon: Icon(icon, size: 19),
              label: BrioOneLine(label),
            )
          : OutlinedButton.icon(
              onPressed: onPressed,
              icon: Icon(icon, size: 19),
              label: BrioOneLine(label),
            ),
    );
  }
}

class _SmallControl extends StatelessWidget {
  const _SmallControl({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color = AppColors.textPrimary,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.all(8),
        foregroundColor: color,
        side: const BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 21),
          const SizedBox(height: 6),
          BrioText(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _NextMatchCard extends StatelessWidget {
  const _NextMatchCard({
    required this.match,
    required this.enabled,
    required this.onLoad,
  });

  final EventMatch? match;
  final bool enabled;
  final VoidCallback onLoad;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BrioText(
            'UP NEXT',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 11,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          BrioText(
            match == null
                ? 'No next match is currently assigned.'
                : '${match!.fighterA.boxer.displayName} vs '
                      '${match!.fighterB.boxer.displayName}',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              height: 1.4,
            ),
          ),
          if (match != null && enabled) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onLoad,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.textPrimary,
                  foregroundColor: AppColors.white,
                ),
                child: const BrioText('Load next match'),
              ),
            ),
          ],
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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        children: [
          const Icon(Icons.visibility_outlined, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: BrioText(
              message,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 10.5,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(18),
      ),
      child: BrioText(
        label,
        style: const TextStyle(
          color: AppColors.primary,
          fontSize: 9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _StateView extends StatelessWidget {
  const _StateView({
    required this.icon,
    required this.title,
    required this.message,
    required this.onRetry,
  });

  final IconData icon;
  final String title;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.primary, size: 48),
            const SizedBox(height: 15),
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
              ),
            ),
            const SizedBox(height: 17),
            FilledButton(
              onPressed: onRetry,
              child: const BrioText('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DisplayQrScannerScreen extends StatefulWidget {
  const _DisplayQrScannerScreen();

  @override
  State<_DisplayQrScannerScreen> createState() =>
      _DisplayQrScannerScreenState();
}

class _DisplayQrScannerScreenState extends State<_DisplayQrScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const <BarcodeFormat>[BarcodeFormat.qrCode],
  );

  bool _hasScanned = false;
  String? _errorMessage;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String? _extractSessionId(String rawValue) {
    final value = rawValue.trim();

    if (value.isEmpty) {
      return null;
    }

    final uri = Uri.tryParse(value);
    final sessionId = uri?.queryParameters['sessionId']?.trim();

    if (uri != null &&
        uri.scheme.toLowerCase() == 'brio' &&
        uri.host.toLowerCase() == 'display-pair' &&
        sessionId != null &&
        sessionId.isNotEmpty) {
      return sessionId;
    }

    return null;
  }

  Future<void> _handleDetection(BarcodeCapture capture) async {
    if (_hasScanned) {
      return;
    }

    String? sessionId;

    for (final barcode in capture.barcodes) {
      final rawValue = barcode.rawValue;

      if (rawValue == null) {
        continue;
      }

      sessionId = _extractSessionId(rawValue);

      if (sessionId != null) {
        break;
      }
    }

    if (sessionId == null) {
      if (mounted) {
        setState(() {
          _errorMessage = 'This is not a valid Brio display QR code.';
        });
      }
      return;
    }

    _hasScanned = true;
    await _controller.stop();

    if (mounted) {
      Navigator.of(context).pop(sessionId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const BrioText(
          'Scan display QR code',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: translateUi('Toggle torch'),
            onPressed: _controller.toggleTorch,
            icon: const Icon(Icons.flashlight_on_outlined),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _handleDetection,
            errorBuilder: (context, error) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(28),
                  child: BrioText(
                    'Camera access is required to scan the display QR code.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              );
            },
          ),
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 3),
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 42,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.76),
                borderRadius: BorderRadius.circular(14),
              ),
              child: BrioText(
                _errorMessage ??
                    'Point the camera at the QR code shown on the venue display.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _errorMessage == null
                      ? Colors.white
                      : Colors.redAccent,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

BoxDecoration get _cardDecoration {
  return BoxDecoration(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: AppColors.border),
  );
}
