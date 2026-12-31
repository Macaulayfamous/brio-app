import '../../../../core/ui/brio_ui.dart';
import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';
import 'package:flutter_3d_controller/flutter_3d_controller.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../events/models/brio_event.dart';
import '../../../events/screens/boxer/boxer_event_detail_screen.dart';
import '../../../events/services/event_service.dart';
import '../../models/achievement.dart';
import '../../services/achievement_service.dart';

class TrophyGalleryScreen extends StatefulWidget {
  const TrophyGalleryScreen({super.key});
  @override
  State<TrophyGalleryScreen> createState() => _TrophyGalleryScreenState();
}

class _TrophyGalleryScreenState extends State<TrophyGalleryScreen> {
  late final AchievementService _service;
  List<Achievement> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = AchievementService();
    _load();
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final value = await _service.getMyAchievements();
      if (mounted)
        setState(() {
          _items = value;
          _loading = false;
        });
    } catch (error) {
      if (mounted)
        setState(() {
          _loading = false;
          _error = _message(error);
        });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF6F8FC),
    appBar: AppBar(
      backgroundColor: const Color(0xFFF6F8FC),
      foregroundColor: AppColors.textPrimary,
      title: const BrioText('Digital trophy gallery'),
      actions: [
        IconButton(
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: _body(),
  );

  Widget _body() {
    if (_loading)
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF1238C8)),
      );
    if (_error != null) return _Message('Gallery unavailable', _error!, _load);
    if (_items.isEmpty)
      return const _Message(
        'Your gallery is waiting',
        'BRIMX Verified achievements issued after official events will appear here automatically.',
      );
    return Column(
      children: [
        const SizedBox(height: 10),
        const BrioText(
          'YOUR OFFICIAL COLLECTION',
          style: TextStyle(
            color: Color(0xFF1238C8),
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 2,
          ),
        ),
        const SizedBox(height: 5),
        BrioText(
          tr(
            '${_items.length} verified ${_items.length == 1 ? 'achievement' : 'achievements'}',
            '${_items.length} ${_items.length == 1 ? 'logro verificado' : 'logros verificados'}',
          ),
          style: const TextStyle(color: Color(0xFF5B6880), fontSize: 12),
        ),
        Expanded(
          child: PageView.builder(
            controller: PageController(viewportFraction: .9),
            itemCount: _items.length,
            itemBuilder: (_, i) => Padding(
              padding: const EdgeInsets.fromLTRB(7, 8, 7, 20),
              child: _MuseumCard(
                achievement: _items[i],
                onRecord: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => OfficialAchievementRecordScreen(
                      achievementId: _items[i].achievementId,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(22, 0, 22, 20),
          child: BrioText(
            'Drag horizontally for 360° • Drag vertically to inspect • Pinch to zoom',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF5B6880), fontSize: 10.5),
          ),
        ),
      ],
    );
  }
}

class _MuseumCard extends StatefulWidget {
  const _MuseumCard({required this.achievement, required this.onRecord});
  final Achievement achievement;
  final VoidCallback onRecord;
  @override
  State<_MuseumCard> createState() => _MuseumCardState();
}

class _MuseumCardState extends State<_MuseumCard> {
  final Flutter3DController _controller = Flutter3DController();
  double _progress = 0;
  String? _error;

  String get _model => switch (widget.achievement.type) {
    'BELT' || 'TITLE' => 'assets/models/brio_belt.glb',
    'MEDAL' => 'assets/models/brio_medal.glb',
    'CERTIFICATE' || 'PARTICIPATION' => 'assets/models/brio_certificate.glb',
    _ => 'assets/models/brio_trophy.glb',
  };

  @override
  Widget build(BuildContext context) {
    final item = widget.achievement;
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFE4E9F2)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F0A1E66),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE5F5EC),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.verified,
                          color: Color(0xFF278457),
                          size: 14,
                        ),
                        SizedBox(width: 5),
                        Flexible(
                          child: BrioText(
                            'BRIMX VERIFIED',
                            style: TextStyle(
                              color: Color(0xFF278457),
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: BrioText(
                      item.typeLabel.toUpperCase(),
                      style: const TextStyle(
                        color: Color(0xFF5B6880),
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Positioned(
                      left: 30,
                      right: 30,
                      bottom: 20,
                      height: 90,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            colors: [
                              Color(0x99E8B943),
                              Color(0x224B3914),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 55,
                      right: 55,
                      bottom: 25,
                      height: 28,
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFF6F8FC),
                          borderRadius: BorderRadius.circular(50),
                          border: Border.all(color: const Color(0xFFE4E9F2)),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x141238C8),
                              blurRadius: 18,
                              spreadRadius: 0,
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Flutter3DViewer(
                        controller: _controller,
                        src: _model,
                        activeGestureInterceptor: true,
                        enableTouch: true,
                        progressBarColor: Colors.transparent,
                        onProgress: (v) {
                          if (mounted) setState(() => _progress = v);
                        },
                        onLoad: (_) {
                          if (mounted)
                            setState(() {
                              _progress = 1;
                              _error = null;
                            });
                        },
                        onError: (e) {
                          if (mounted) setState(() => _error = e);
                        },
                      ),
                    ),
                    if (_progress < 1 && _error == null)
                      CircularProgressIndicator(
                        value: _progress <= 0 ? null : _progress,
                        color: const Color(0xFF1238C8),
                      ),
                    if (_error != null)
                      const BrioText(
                        'The 3D award could not be displayed.',
                        style: TextStyle(color: Color(0xFF5B6880)),
                      ),
                  ],
                ),
              ),
              BrioText(
                item.officialTitle,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              BrioText(
                '${item.issuingOrganization} • ${item.formattedDate}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF5B6880), fontSize: 11),
              ),
              const SizedBox(height: 15),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: widget.onRecord,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF1238C8),
                    side: const BorderSide(color: Color(0xFFE4E9F2)),
                  ),
                  icon: const Icon(Icons.verified_outlined, size: 17),
                  label: const BrioOneLine('View official record'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class OfficialAchievementRecordScreen extends StatefulWidget {
  const OfficialAchievementRecordScreen({
    required this.achievementId,
    super.key,
  });
  final String achievementId;
  @override
  State<OfficialAchievementRecordScreen> createState() =>
      _OfficialAchievementRecordScreenState();
}

class _OfficialAchievementRecordScreenState
    extends State<OfficialAchievementRecordScreen> {
  late final AchievementService _achievements;
  late final EventService _events;
  Achievement? _item;
  BrioEvent? _event;
  String? _error;

  @override
  void initState() {
    super.initState();
    _achievements = AchievementService();
    _events = EventService();
    _load();
  }

  @override
  void dispose() {
    _achievements.dispose();
    _events.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final item = await _achievements.getAchievement(widget.achievementId);
      final event = await _events.getEvent(item.eventId);
      if (mounted)
        setState(() {
          _item = item;
          _event = event;
        });
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const BrioText('Official achievement')),
    body: _error != null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: BrioText(_error!, textAlign: TextAlign.center),
            ),
          )
        : _item == null || _event == null
        ? const Center(child: CircularProgressIndicator())
        : _details(),
  );

  Widget _details() {
    final a = _item!;
    final e = _event!;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Icon(Icons.verified, color: Color(0xFF187A3D), size: 58),
        const BrioText(
          'BRIMX VERIFIED',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Color(0xFF187A3D),
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 20),
        BrioText(
          a.officialTitle,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 20),
        _Row('Fighter', a.fighterName),
        _Row('Achievement', a.typeLabel),
        _Row('Date won', a.formattedDate),
        _Row('Event', e.eventName),
        _Row('Event ID', a.eventId),
        _Row('Issued by', a.issuingOrganization),
        _Row('Certified by', a.certifyingOrganization),
        const _Row('Verification', 'BRIMX Verified'),
        if (a.division != null) _Row('Division', a.division!),
        if (a.competitionWeight != null)
          _Row(
            'Competition weight',
            '${a.competitionWeight!.toStringAsFixed(1)} ${a.competitionWeightUnit.toLowerCase()}',
          ),
        if (a.opponentName != null) _Row('Opponent', a.opponentName!),
        if (a.eventMatchId != null) _Row('Bout ID', a.eventMatchId!),
        _Row('Verification ID', a.achievementId),
        if (a.notes != null) _Row('Official notes', a.notes!),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => BoxerEventDetailScreen(event: e)),
          ),
          icon: const Icon(Icons.event_outlined),
          label: const BrioOneLine('View official event'),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 14),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: AppColors.divider)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BrioText(
          label,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
        ),
        const SizedBox(height: 4),
        SelectableText(
          value,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message(this.title, this.message, [this.action]);
  final String title, message;
  final Future<void> Function()? action;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.emoji_events_outlined,
            size: 62,
            color: Color(0xFF1238C8),
          ),
          const SizedBox(height: 16),
          BrioText(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 9),
          BrioText(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF5B6880), height: 1.5),
          ),
          if (action != null) ...[
            const SizedBox(height: 18),
            FilledButton(onPressed: action, child: const BrioText('Try again')),
          ],
        ],
      ),
    ),
  );
}

String _message(Object error) => error is ApiException
    ? error.message
    : error.toString().replaceFirst('Exception: ', '');
