import '../../../../core/ui/brio_ui.dart';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';

import '../../../../core/network/api_client.dart';

import '../../../../core/theme/app_colors.dart';

import '../../../events/models/event_match.dart';

import '../../../events/services/event_match_service.dart';

import '../../models/achievement.dart';

import '../../services/achievement_service.dart';

class EventAchievementsScreen extends StatefulWidget {
  const EventAchievementsScreen({
    required this.eventId,

    required this.eventName,

    super.key,
  });

  final String eventId;

  final String eventName;

  @override
  State<EventAchievementsScreen> createState() =>
      _EventAchievementsScreenState();
}

class _EventAchievementsScreenState extends State<EventAchievementsScreen> {
  late final AchievementService _achievementService;

  late final EventMatchService _matchService;

  List<Achievement> _achievements = const <Achievement>[];

  List<EventMatch> _matches = const <EventMatch>[];

  bool _loading = true;

  String? _error;

  @override
  void initState() {
    super.initState();

    _achievementService = AchievementService();

    _matchService = EventMatchService();

    _load();
  }

  @override
  void dispose() {
    _achievementService.dispose();

    _matchService.dispose();

    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;

        _error = null;
      });
    }

    try {
      final values = await Future.wait<dynamic>(<Future<dynamic>>[
        _achievementService.getEventAchievements(widget.eventId),

        _matchService.getEventMatches(
          eventId: widget.eventId,

          status: 'COMPLETED',
        ),
      ]);

      if (!mounted) return;

      setState(() {
        _achievements = values[0] as List<Achievement>;

        _matches = values[1] as List<EventMatch>;

        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;

        _error = _message(error);
      });
    }
  }

  Future<void> _issue() async {
    if (_matches.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: BrioText(
            'Complete a fight and record its official result first.',
          ),
        ),
      );

      return;
    }

    final created = await Navigator.of(context).push<Achievement>(
      MaterialPageRoute<Achievement>(
        builder: (_) => IssueAchievementScreen(
          eventId: widget.eventId,

          eventName: widget.eventName,

          matches: _matches,
        ),
      ),
    );

    if (created != null) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BrioText('Verified achievements'),

        actions: <Widget>[
          IconButton(
            onPressed: _loading ? null : _load,

            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: _loading ? null : _issue,

        icon: const Icon(Icons.workspace_premium_outlined),

        label: const BrioText('Issue achievement'),
      ),

      body: _body(),
    );
  }

  /// UAT V3-002: the organizer can withdraw an award (kept for audit).
  Future<void> _revoke(Achievement achievement) async {
    final reason = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: BrioText(tr('Revoke this award?', '¿Revocar este reconocimiento?')),
        content: TextField(
          controller: reason,
          maxLength: 500,
          decoration: InputDecoration(
            labelText: tr('Reason (optional)', 'Motivo (opcional)'),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: BrioText(tr('Cancel', 'Cancelar')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: BrioText(tr('Revoke', 'Revocar')),
          ),
        ],
      ),
    );
    final text = reason.text;
    reason.dispose();
    if (confirmed != true || !mounted) return;
    try {
      await _achievementService.revokeAchievement(
        eventId: widget.eventId,
        achievementId: achievement.achievementId,
        reason: text,
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: BrioText(error is ApiException ? error.message : '$error')),
        );
    }
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return _MessageState(
        icon: Icons.error_outline,

        title: 'Could not load achievements',

        message: _error!,

        action: _load,
      );
    }

    if (_achievements.isEmpty) {
      return _MessageState(
        icon: Icons.workspace_premium_outlined,

        title: 'No achievements issued',

        message: _matches.isEmpty
            ? 'Complete a fight and record its official result before issuing an achievement.'
            : 'Issue a Brio Verified achievement from a completed official fight.',

        action: _matches.isEmpty ? null : _issue,
      );
    }

    return RefreshIndicator(
      onRefresh: _load,

      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 110),

        itemCount: _achievements.length,

        separatorBuilder: (_, __) => const SizedBox(height: 12),

        itemBuilder: (_, index) {
          final achievement = _achievements[index];
          return Stack(
            children: [
              Opacity(
                opacity: achievement.isRevoked ? .45 : 1,
                child: AchievementCard(achievement: achievement),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: achievement.isRevoked
                    ? Padding(
                        padding: const EdgeInsets.all(10),
                        child: BrioText(
                          tr('Revoked', 'Revocado'),
                          style: const TextStyle(
                            color: AppColors.error,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      )
                    : PopupMenuButton<String>(
                        icon: const Icon(Icons.more_vert_rounded),
                        onSelected: (_) => _revoke(achievement),
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'revoke',
                            child: BrioText(tr('Revoke award', 'Revocar reconocimiento')),
                          ),
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class IssueAchievementScreen extends StatefulWidget {
  const IssueAchievementScreen({
    required this.eventId,

    required this.eventName,

    required this.matches,

    super.key,
  });

  final String eventId;

  final String eventName;

  final List<EventMatch> matches;

  @override
  State<IssueAchievementScreen> createState() => _IssueAchievementScreenState();
}

class _IssueAchievementScreenState extends State<IssueAchievementScreen> {
  static const List<String> _types = <String>[
    'WIN',

    'MEDAL',

    'BELT',

    'TITLE',

    'TROPHY',

    'CERTIFICATE',

    'PARTICIPATION',

    'OTHER',
  ];

  final _formKey = GlobalKey<FormState>();

  final _title = TextEditingController();

  final _issuer = TextEditingController();

  final _certifier = TextEditingController();

  final _notes = TextEditingController();

  late final AchievementService _service;

  late EventMatch _match;

  late EventMatchFighter _fighter;

  String _type = 'WIN';

  DateTime _date = DateTime.now();

  bool _saving = false;

  String? _awardPhotoPath;
  String? _awardPhotoName;
  int? _awardPhotoSize;
  String? _awardPhotoContentType;

  @override
  void initState() {
    super.initState();

    _service = AchievementService();

    _match = widget.matches.first;

    _fighter = _defaultFighter(_match);

    _title.text = _typeTitle(_type);
  }

  EventMatchFighter _defaultFighter(EventMatch match) {
    final winner = match.result?.winnerBoxerUserId ?? '';

    return winner == match.fighterB.boxerUserId
        ? match.fighterB
        : match.fighterA;
  }

  @override
  void dispose() {
    _title.dispose();

    _issuer.dispose();

    _certifier.dispose();

    _notes.dispose();

    _service.dispose();

    super.dispose();
  }

  String _fighterName(EventMatchFighter fighter) => fighter.boxer.displayName;

  Future<void> _pickAwardPhoto() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: <String>['jpg', 'jpeg', 'png', 'webp'],
        allowMultiple: false,
        withData: false,
      );

      if (result == null || result.files.isEmpty) return;

      final file = result.files.single;
      final path = file.path;

      if (path == null || path.trim().isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: BrioText('Could not access the selected photo.'),
          ),
        );
        return;
      }

      final extension = (file.extension ?? path.split('.').last).toLowerCase();

      final contentType = switch (extension) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'webp' => 'image/webp',
        _ => null,
      };

      if (contentType == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: BrioText('Please select a JPEG, PNG, or WebP image.'),
          ),
        );
        return;
      }

      final localFile = File(path);
      final size = await localFile.length();

      if (size <= 0 || size > 10 * 1024 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: BrioText('Award photo must be 10 MB or smaller.'),
          ),
        );
        return;
      }

      if (!mounted) return;

      setState(() {
        _awardPhotoPath = path;
        _awardPhotoName = file.name;
        _awardPhotoSize = size;
        _awardPhotoContentType = contentType;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: BrioText(
            tr(
              'Could not select the award photo: $error',
              'No se pudo seleccionar la foto del premio: $error',
            ),
          ),
        ),
      );
    }
  }

  void _removeAwardPhoto() {
    setState(() {
      _awardPhotoPath = null;
      _awardPhotoName = null;
      _awardPhotoSize = null;
      _awardPhotoContentType = null;
    });
  }

  String _formatPhotoSize(int? bytes) {
    if (bytes == null) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) {
      return;
    }

    setState(() => _saving = true);

    // ============================================================

    // DEBUG INFORMATION

    // ============================================================

    debugPrint('==============================================');

    debugPrint('BRIO ACHIEVEMENT ISSUE DEBUG');

    debugPrint('==============================================');

    debugPrint('ACHIEVEMENT EVENT ID: ${widget.eventId}');

    debugPrint('ACHIEVEMENT MATCH ID: ${_match.eventMatchId}');

    debugPrint('ACHIEVEMENT FIGHTER ID: ${_fighter.boxerUserId}');

    debugPrint('ACHIEVEMENT FIGHTER NAME: ${_fighter.boxer.displayName}');

    debugPrint('ACHIEVEMENT TYPE: $_type');

    debugPrint('ACHIEVEMENT TITLE: ${_title.text}');

    debugPrint('ACHIEVEMENT ISSUER: ${_issuer.text}');

    debugPrint('ACHIEVEMENT CERTIFIER: ${_certifier.text}');

    debugPrint(
      'ACHIEVEMENT DATE: '
      '${DateTime(_date.year, _date.month, _date.day).toUtc().toIso8601String()}',
    );

    debugPrint(
      'ACHIEVEMENT WEIGHT: '
      '${_match.contractedWeightKg > 0 ? _match.contractedWeightKg : null}',
    );

    debugPrint('ACHIEVEMENT DIVISION: ${_match.weightClass}');

    debugPrint('ACHIEVEMENT NOTES: ${_notes.text}');

    debugPrint('==============================================');

    debugPrint('CALLING POST /events/{eventId}/achievements');

    debugPrint('==============================================');

    try {
      final value = await _service.issueAchievement(
        eventId: widget.eventId,

        fighterUserId: _fighter.boxerUserId,

        eventMatchId: _match.eventMatchId,

        type: _type,

        officialTitle: _title.text,

        issuingOrganization: _issuer.text,

        certifyingOrganization: _certifier.text,

        dateWon: DateTime(
          _date.year,

          _date.month,

          _date.day,
        ).toUtc().toIso8601String(),

        competitionWeight: _match.contractedWeightKg > 0
            ? _match.contractedWeightKg
            : null,

        division: _match.weightClass,

        notes: _notes.text,
      );

      Achievement finalAchievement = value;

      if (_awardPhotoPath != null && _awardPhotoContentType != null) {
        debugPrint('==============================================');
        debugPrint('UPLOADING REAL AWARD PHOTO');
        debugPrint('ACHIEVEMENT ID: ${value.achievementId}');
        debugPrint('PHOTO PATH: $_awardPhotoPath');
        debugPrint('PHOTO CONTENT TYPE: $_awardPhotoContentType');
        debugPrint('PHOTO SIZE: $_awardPhotoSize');
        debugPrint('==============================================');

        final uploaded = await _service.uploadAndAttachAchievementPhoto(
          achievementId: value.achievementId,
          filePath: _awardPhotoPath!,
          contentType: _awardPhotoContentType!,
          label: 'Real award',
        );

        finalAchievement = uploaded;

        debugPrint('==============================================');
        debugPrint('REAL AWARD PHOTO ATTACHED SUCCESSFULLY');
        debugPrint('ACHIEVEMENT ID: ${uploaded.achievementId}');
        debugPrint('==============================================');
      }

      debugPrint('==============================================');
      debugPrint('ACHIEVEMENT CREATED SUCCESSFULLY');
      debugPrint('ACHIEVEMENT ID: ${finalAchievement.achievementId}');
      debugPrint('==============================================');

      if (mounted) {
        Navigator.of(context).pop(finalAchievement);
      }
    } catch (error) {
      // ==========================================================

      // DETAILED ERROR DEBUGGING

      // ==========================================================

      debugPrint('==============================================');

      debugPrint('ACHIEVEMENT ISSUE FAILED');

      debugPrint('==============================================');

      debugPrint('ERROR TYPE: ${error.runtimeType}');

      debugPrint('ERROR: $error');

      if (error is ApiException) {
        debugPrint('HTTP STATUS CODE: ${error.statusCode}');

        debugPrint('API ERROR MESSAGE: ${error.message}');

        debugPrint('API RESPONSE BODY: ${error.responseBody}');
      }

      debugPrint('==============================================');

      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: BrioText(_message(error))));

      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const BrioText('Issue achievement')),

      body: Form(
        key: _formKey,

        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),

          children: <Widget>[
            BrioText(
              widget.eventName,

              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),

            const SizedBox(height: 18),

            DropdownButtonFormField<EventMatch>(
              initialValue: _match,

              decoration: InputDecoration(
                labelText: translateUi('Completed fight'),
              ),

              items: widget.matches
                  .map(
                    (match) => DropdownMenuItem<EventMatch>(
                      value: match,

                      child: BrioText(
                        '${_fighterName(match.fighterA)} '
                        'vs '
                        '${_fighterName(match.fighterB)}',

                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),

              onChanged: (match) {
                if (match == null) return;

                setState(() {
                  _match = match;

                  _fighter = _defaultFighter(match);
                });
              },
            ),

            const SizedBox(height: 14),

            DropdownButtonFormField<String>(
              key: ValueKey<String>(_match.eventMatchId),

              initialValue: _fighter.boxerUserId,

              decoration: InputDecoration(
                labelText: translateUi('Recipient fighter'),
              ),

              items: <EventMatchFighter>[_match.fighterA, _match.fighterB]
                  .map(
                    (fighter) => DropdownMenuItem<String>(
                      value: fighter.boxerUserId,

                      child: BrioText(_fighterName(fighter)),
                    ),
                  )
                  .toList(),

              onChanged: (id) {
                setState(() {
                  _fighter = id == _match.fighterB.boxerUserId
                      ? _match.fighterB
                      : _match.fighterA;
                });
              },
            ),

            const SizedBox(height: 14),

            DropdownButtonFormField<String>(
              initialValue: _type,

              decoration: InputDecoration(
                labelText: translateUi('Achievement type'),
              ),

              items: _types
                  .map(
                    (value) => DropdownMenuItem<String>(
                      value: value,

                      child: BrioText(_typeTitle(value)),
                    ),
                  )
                  .toList(),

              onChanged: (value) {
                if (value == null) return;

                setState(() {
                  _type = value;

                  _title.text = _typeTitle(value);
                });
              },
            ),

            const SizedBox(height: 14),

            TextFormField(
              controller: _title,

              decoration: InputDecoration(
                labelText: translateUi('Official title'),
              ),

              validator: (value) {
                return (value ?? '').trim().length < 2
                    ? 'Enter the official title.'
                    : null;
              },
            ),

            const SizedBox(height: 14),

            TextFormField(
              controller: _issuer,

              decoration: InputDecoration(
                labelText: translateUi('Issuing organization'),
              ),

              validator: (value) {
                return (value ?? '').trim().length < 2
                    ? 'Enter the issuing organization.'
                    : null;
              },
            ),

            const SizedBox(height: 14),

            TextFormField(
              controller: _certifier,

              decoration: InputDecoration(
                labelText: translateUi('Certifying organization (optional)'),
              ),
            ),

            const SizedBox(height: 14),

            ListTile(
              contentPadding: EdgeInsets.zero,

              title: const BrioText('Date won'),

              subtitle: BrioText('${_date.day}/${_date.month}/${_date.year}'),

              trailing: const Icon(Icons.calendar_month_outlined),

              onTap: () async {
                final value = await showDatePicker(
                  context: context,

                  initialDate: _date,

                  firstDate: DateTime(2000),

                  lastDate: DateTime.now(),
                );

                if (value != null) {
                  setState(() => _date = value);
                }
              },
            ),

            const SizedBox(height: 8),

            TextFormField(
              controller: _notes,

              minLines: 3,

              maxLines: 5,

              maxLength: 1000,

              decoration: InputDecoration(
                labelText: translateUi('Official notes (optional)'),

                alignLabelWithHint: true,
              ),
            ),

            const SizedBox(height: 18),

            _AwardPhotoSection(
              path: _awardPhotoPath,
              fileName: _awardPhotoName,
              fileSize: _formatPhotoSize(_awardPhotoSize),
              onPick: _pickAwardPhoto,
              onRemove: _removeAwardPhoto,
            ),

            const SizedBox(height: 18),

            FilledButton.icon(
              onPressed: _saving ? null : _save,

              icon: _saving
                  ? const SizedBox.square(
                      dimension: 18,

                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.verified_outlined),

              label: BrioOneLine(
                _saving ? 'Issuing…' : 'Issue Brio Verified achievement',
              ),
            ),

            const SizedBox(height: 12),

            const BrioText(
              'This creates an official, verified record linked to this event, fight, fighter and issuing account.',

              textAlign: TextAlign.center,

              style: TextStyle(
                color: AppColors.textSecondary,

                fontSize: 12,

                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AwardPhotoSection extends StatelessWidget {
  const _AwardPhotoSection({
    required this.path,
    required this.fileName,
    required this.fileSize,
    required this.onPick,
    required this.onRemove,
  });

  final String? path;
  final String? fileName;
  final String fileSize;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final hasPhoto = path != null && path!.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const BrioText(
            'Real award photo',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const BrioText(
            'Add a clear photo of the actual trophy, belt, medal or certificate that was awarded.',
            style: TextStyle(color: AppColors.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 14),
          if (hasPhoto) ...<Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(
                File(path!),
                width: double.infinity,
                height: 190,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                const Icon(Icons.image_outlined, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      BrioText(
                        fileName ?? 'Award photo',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (fileSize.isNotEmpty)
                        BrioText(
                          fileSize,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onRemove,
                  tooltip: translateUi('Remove photo'),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          OutlinedButton.icon(
            onPressed: onPick,
            icon: Icon(
              hasPhoto ? Icons.refresh : Icons.add_photo_alternate_outlined,
            ),
            label: BrioOneLine(hasPhoto ? 'Replace photo' : 'Choose photo'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 50),
            ),
          ),
          const SizedBox(height: 8),
          const BrioText(
            'JPEG, PNG or WebP • Maximum 10 MB',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class AchievementCard extends StatelessWidget {
  const AchievementCard({required this.achievement, super.key});

  final Achievement achievement;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: <Widget>[
            const CircleAvatar(
              backgroundColor: Color(0xFFFFF3D6),

              foregroundColor: Color(0xFFB77900),

              child: Icon(Icons.workspace_premium_outlined),
            ),

            const SizedBox(width: 13),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: <Widget>[
                  BrioText(
                    achievement.officialTitle,

                    style: const TextStyle(
                      fontWeight: FontWeight.w700,

                      fontSize: 15,
                    ),
                  ),

                  const SizedBox(height: 4),

                  BrioText(
                    achievement.fighterName,

                    style: const TextStyle(color: AppColors.textSecondary),
                  ),

                  const SizedBox(height: 8),

                  Wrap(
                    spacing: 7,

                    runSpacing: 7,

                    children: <Widget>[
                      _Chip(achievement.typeLabel),

                      if (achievement.isVerified)
                        const _Chip('Brio Verified', verified: true),
                    ],
                  ),

                  const SizedBox(height: 9),

                  BrioText(
                    '${achievement.issuingOrganization} • '
                    '${achievement.formattedDate}',

                    style: const TextStyle(
                      color: AppColors.textSecondary,

                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.label, {this.verified = false});

  final String label;

  final bool verified;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),

      decoration: BoxDecoration(
        color: verified ? const Color(0xFFE8F7EE) : AppColors.background,

        borderRadius: BorderRadius.circular(20),
      ),

      child: BrioText(
        label,

        style: TextStyle(
          color: verified ? const Color(0xFF187A3D) : AppColors.textSecondary,

          fontSize: 10.5,

          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.icon,

    required this.title,

    required this.message,

    this.action,
  });

  final IconData icon;

  final String title;

  final String message;

  final Future<void> Function()? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: <Widget>[
            Icon(icon, size: 50, color: AppColors.textSecondary),

            const SizedBox(height: 14),

            BrioText(
              title,

              textAlign: TextAlign.center,

              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),

            const SizedBox(height: 8),

            BrioText(
              message,

              textAlign: TextAlign.center,

              style: const TextStyle(
                color: AppColors.textSecondary,

                height: 1.4,
              ),
            ),

            if (action != null) ...<Widget>[
              const SizedBox(height: 18),

              FilledButton(
                onPressed: action,

                child: const BrioText('Continue'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _typeTitle(String type) {
  return type
      .split('_')
      .map(
        (part) =>
            '${part[0].toUpperCase()}'
            '${part.substring(1).toLowerCase()}',
      )
      .join(' ');
}

String _message(Object error) {
  if (error is ApiException) {
    return 'HTTP ${error.statusCode}\n'
        '${error.message}\n'
        '${error.responseBody}';
  }

  return error.toString().replaceFirst('Exception: ', '');
}
