import '../../../core/ui/brio_ui.dart';
import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';

import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../../../core/services/viewer.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../messaging/screens/messages_screen.dart';
import '../../social/screens/social_feed_screen.dart';
import '../../trainer/services/trainer_pending_counts.dart';
import '../models/trainer_relationship.dart';
import '../services/trainer_relationship_service.dart';

class TrainerRelationshipsScreen extends StatefulWidget {
  const TrainerRelationshipsScreen({super.key, this.viewerRole = 'boxer'});

  final String viewerRole;

  @override
  State<TrainerRelationshipsScreen> createState() {
    return _TrainerRelationshipsScreenState();
  }
}

class _TrainerRelationshipsScreenState
    extends State<TrainerRelationshipsScreen> {
  late final TrainerRelationshipService _service;

  TrainerRelationshipsResponse? _response;

  bool _isLoading = true;
  bool _isRefreshing = false;
  String? _errorMessage;
  String? _updatingRelationshipId;

  bool get _isTrainer {
    return widget.viewerRole.trim().toLowerCase() == 'trainer';
  }

  @override
  void initState() {
    super.initState();

    _service = TrainerRelationshipService();
    _loadRelationships();
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  Future<void> _loadRelationships({bool refresh = false}) async {
    if (refresh) {
      setState(() {
        _isRefreshing = true;
      });
    } else {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final response = await _service.getMyRelationships();

      if (!mounted) {
        return;
      }

      setState(() {
        _response = response;
        _errorMessage = null;
      });
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = error.message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = 'Trainer relationships could not be loaded.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isRefreshing = false;
        });
      }
    }
  }

  Future<void> _respond({
    required TrainerRelationship relationship,
    required bool accept,
  }) async {
    if (_updatingRelationshipId != null) {
      return;
    }

    setState(() {
      _updatingRelationshipId = relationship.relationshipId;
    });

    try {
      await _service.respondToRequest(
        relationshipId: relationship.relationshipId,
        accept: accept,
      );

      if (!mounted) {
        return;
      }

      _showMessage(
        accept ? 'Boxer added successfully.' : 'Trainer request declined.',
      );

      await _loadRelationships(refresh: true);
      // GT-UAT-004: the badge and dashboard counts follow the decision.
      TrainerPendingCounts.instance.refresh();
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      _showMessage(error.message);
    } finally {
      if (mounted) {
        setState(() {
          _updatingRelationshipId = null;
        });
      }
    }
  }

  Future<void> _cancelRequest(TrainerRelationship relationship) async {
    if (_updatingRelationshipId != null) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const BrioText('Cancel trainer request?'),
          content: const BrioText(
            'This pending request will be cancelled. You can choose another trainer afterward.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const BrioText('Keep request'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const BrioText('Cancel request'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() {
      _updatingRelationshipId = relationship.relationshipId;
    });

    try {
      await _service.cancelRequest(relationshipId: relationship.relationshipId);

      if (!mounted) return;
      _showMessage('Trainer request cancelled.');
      await _loadRelationships(refresh: true);
    } on ApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } finally {
      if (mounted) {
        setState(() {
          _updatingRelationshipId = null;
        });
      }
    }
  }

  Future<void> _disconnect(TrainerRelationship relationship) async {
    if (_updatingRelationshipId != null) {
      return;
    }

    final otherPerson = _isTrainer
        ? relationship.boxer.displayName
        : relationship.trainer.displayName;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const BrioText('End trainer relationship?'),
          content: BrioText(
            tr(
              'Your active relationship with $otherPerson will end.',
              'Tu relación activa con $otherPerson terminará.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const BrioText('Keep relationship'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const BrioText('Disconnect'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() {
      _updatingRelationshipId = relationship.relationshipId;
    });

    try {
      await _service.disconnectRelationship(
        relationshipId: relationship.relationshipId,
      );

      if (!mounted) return;
      _showMessage('Trainer relationship disconnected.');
      await _loadRelationships(refresh: true);
    } on ApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } finally {
      if (mounted) {
        setState(() {
          _updatingRelationshipId = null;
        });
      }
    }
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
      body: SafeArea(child: _buildBody(context)),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading) {
      return const _LoadingView();
    }

    if (_errorMessage != null && _response == null) {
      return _ErrorView(message: _errorMessage!, onRetry: _loadRelationships);
    }

    final response = _response;

    if (response == null) {
      return const SizedBox.shrink();
    }

    final visiblePending = _isTrainer
        ? response.incomingRequests
        : response.outgoingRequests;

    final hasContent =
        visiblePending.isNotEmpty ||
        response.acceptedRelationships.isNotEmpty ||
        response.previousRelationships.isNotEmpty;

    return RefreshIndicator(
      onRefresh: () {
        return _loadRelationships(refresh: true);
      },
      color: AppColors.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 36),
        children: [
          Row(
            children: [
              Expanded(
                child: BrioText(
                  _isTrainer ? 'Boxer requests' : 'My trainer',
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
              ),
              if (_isRefreshing)
                const SizedBox(
                  width: 19,
                  height: 19,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 9),
          BrioText(
            _isTrainer
                ? 'Review boxers who want you in their corner.'
                : 'Manage your trainer request and confirmed coaching relationship.',
            style: Theme.of(
              context,
            ).textTheme.bodyLarge?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 28),
          if (!hasContent)
            _EmptyRelationshipsView(isTrainer: _isTrainer)
          else ...[
            if (visiblePending.isNotEmpty) ...[
              _SectionTitle(
                title: _isTrainer
                    ? 'Awaiting your response'
                    : 'Pending request',
                count: visiblePending.length,
              ),
              const SizedBox(height: 12),
              ...visiblePending.map(
                (relationship) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _RelationshipCard(
                    relationship: relationship,
                    viewerIsTrainer: _isTrainer,
                    showActions: _isTrainer,
                    isUpdating:
                        _updatingRelationshipId == relationship.relationshipId,
                    onAccept: () {
                      _respond(relationship: relationship, accept: true);
                    },
                    onDecline: () {
                      _respond(relationship: relationship, accept: false);
                    },
                    onCancel: _isTrainer
                        ? null
                        : () => _cancelRequest(relationship),
                    onDisconnect: null,
                  ),
                ),
              ),
              const SizedBox(height: 22),
            ],
            if (response.acceptedRelationships.isNotEmpty) ...[
              _SectionTitle(
                title: _isTrainer ? 'Active boxers' : 'Confirmed trainer',
                count: response.acceptedRelationships.length,
              ),
              const SizedBox(height: 12),
              ...response.acceptedRelationships.map(
                (relationship) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _RelationshipCard(
                    relationship: relationship,
                    viewerIsTrainer: _isTrainer,
                    showActions: false,
                    isUpdating: false,
                    onAccept: null,
                    onDecline: null,
                    onCancel: null,
                    onDisconnect: () => _disconnect(relationship),
                  ),
                ),
              ),
              const SizedBox(height: 22),
            ],
            if (response.previousRelationships.isNotEmpty) ...[
              _SectionTitle(
                title: 'Previous requests',
                count: response.previousRelationships.length,
              ),
              const SizedBox(height: 12),
              ...response.previousRelationships.map(
                (relationship) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _RelationshipCard(
                    relationship: relationship,
                    viewerIsTrainer: _isTrainer,
                    showActions: false,
                    isUpdating: false,
                    onAccept: null,
                    onDecline: null,
                    onCancel: null,
                    onDisconnect: null,
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _RelationshipCard extends StatelessWidget {
  const _RelationshipCard({
    required this.relationship,
    required this.viewerIsTrainer,
    required this.showActions,
    required this.isUpdating,
    required this.onAccept,
    required this.onDecline,
    required this.onCancel,
    required this.onDisconnect,
  });

  final TrainerRelationship relationship;
  final bool viewerIsTrainer;
  final bool showActions;
  final bool isUpdating;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;
  final VoidCallback? onCancel;
  final VoidCallback? onDisconnect;

  @override
  Widget build(BuildContext context) {
    final displayName = viewerIsTrainer
        ? relationship.boxer.displayName
        : relationship.trainer.displayName;

    final initials = viewerIsTrainer
        ? relationship.boxer.initials
        : relationship.trainer.initials;

    final photoUrl = viewerIsTrainer
        ? relationship.boxer.profilePhotoUrl
        : relationship.trainer.profilePhotoUrl;

    final location = viewerIsTrainer
        ? relationship.boxer.location
        : relationship.trainer.location;

    // GT-UAT-006: the other side of this relationship (canonical account id).
    final otherUserId = viewerIsTrainer
        ? relationship.boxerUserId
        : relationship.trainerUserId;
    void openProfile() => openBrioProfile(context, otherUserId);

    final secondaryInformation = viewerIsTrainer
        ? <String>[
            relationship.boxer.weightClass,
            relationship.boxer.boxingLevel,
          ].where((value) => value.isNotEmpty).join(' • ')
        : <String>[
            if (relationship.trainer.gym.isNotEmpty) relationship.trainer.gym,
            if (relationship.trainer.yearsExperience > 0)
              tr(
                '${relationship.trainer.yearsExperience} years experience',
                '${relationship.trainer.yearsExperience} años de experiencia',
              ),
          ].join(' • ');

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: relationship.isAccepted
              ? const Color(0xFFCFE3D7)
              : AppColors.border,
        ),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                button: true,
                label: tr('Open profile', 'Abrir perfil'),
                child: GestureDetector(
                  onTap: openProfile,
                  child: _RelationshipAvatar(
                    imageUrl: photoUrl,
                    initials: initials,
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: openProfile,
                            child: BrioText(
                              displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                decoration: TextDecoration.underline,
                                decorationColor: AppColors.border,
                              ),
                            ),
                          ),
                        ),
                        _StatusBadge(status: relationship.status),
                      ],
                    ),
                    if (secondaryInformation.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      BrioText(
                        secondaryInformation,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                    if (location.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 14,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: BrioText(
                              location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 10.8,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          // GT-UAT-007: only an ACCEPTED relationship can message or call.
          if (relationship.isAccepted) ...[
            const SizedBox(height: 14),
            _ContactActions(
              otherUserId: otherUserId,
              displayName: displayName,
              avatarUrl: photoUrl,
              otherRole: viewerIsTrainer ? 'BOXER' : 'TRAINER',
            ),
          ],
          if (showActions) ...[
            const SizedBox(height: 17),
            const Divider(height: 1),
            const SizedBox(height: 15),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 43,
                    child: OutlinedButton(
                      onPressed: isUpdating ? null : onDecline,
                      child: const BrioText('Decline'),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 43,
                    child: ElevatedButton(
                      onPressed: isUpdating ? null : onAccept,
                      child: isUpdating
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.white,
                              ),
                            )
                          : const BrioText('Accept'),
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (onCancel != null || onDisconnect != null) ...[
            const SizedBox(height: 15),
            const Divider(height: 1),
            const SizedBox(height: 11),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: isUpdating ? null : (onCancel ?? onDisconnect),
                icon: isUpdating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        onCancel != null
                            ? Icons.close_rounded
                            : Icons.link_off_rounded,
                        size: 18,
                      ),
                label: BrioOneLine(
                  onCancel != null ? 'Cancel request' : 'Disconnect',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Message / Call for an accepted trainer–boxer relationship.
///
/// The phone number comes from the server only for accepted team members
/// (GET /social/profiles/{id}/contact); Call stays disabled when none is
/// shared. Message opens the one existing conversation for the pair.
class _ContactActions extends StatefulWidget {
  const _ContactActions({
    required this.otherUserId,
    required this.displayName,
    required this.avatarUrl,
    required this.otherRole,
  });

  final String otherUserId;
  final String displayName;
  final String avatarUrl;
  final String otherRole;

  @override
  State<_ContactActions> createState() => _ContactActionsState();
}

class _ContactActionsState extends State<_ContactActions> {
  static final Map<String, String?> _phones = {};
  final _api = ApiClient();
  String? _phone;
  bool _known = false;

  @override
  void initState() {
    super.initState();
    if (_phones.containsKey(widget.otherUserId)) {
      _phone = _phones[widget.otherUserId];
      _known = true;
    } else {
      _loadPhone();
    }
  }

  @override
  void dispose() {
    _api.close();
    super.dispose();
  }

  Future<void> _loadPhone() async {
    try {
      final token = (await SessionService.getIdToken())?.trim() ?? '';
      final r = await _api.get(
        '${ApiEndpoints.baseUrl}/social/profiles/${Uri.encodeComponent(widget.otherUserId)}/contact',
        accessToken: token,
      );
      final phone = '${r['phoneNumber'] ?? ''}'.trim();
      _phones[widget.otherUserId] = phone.isEmpty ? null : phone;
      if (mounted) {
        setState(() {
          _phone = phone.isEmpty ? null : phone;
          _known = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _known = true);
    }
  }

  Future<void> _message() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => DirectChatScreen(
          targetUserId: widget.otherUserId,
          currentUserId: Viewer.userId,
          displayName: widget.displayName,
          role: widget.otherRole,
          avatarUrl: widget.avatarUrl.isEmpty ? null : widget.avatarUrl,
        ),
      ),
    );
  }

  Future<void> _call() async {
    final phone = _phone;
    if (phone == null) return;
    final uri = Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[\s()-]'), ''));
    final opened = await launchUrl(uri).catchError((_) => false);
    if (!opened && mounted) {
      AppSnackbar.error(
        context,
        message: tr('Could not open the phone app.', 'No se pudo abrir el teléfono.'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final canCall = _phone != null;
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 40,
            child: FilledButton.icon(
              onPressed: _message,
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
              label: BrioOneLine(tr('Send message', 'Enviar mensaje')),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SizedBox(
            height: 40,
            child: OutlinedButton.icon(
              onPressed: canCall ? _call : null,
              icon: const Icon(Icons.call_outlined, size: 18),
              label: BrioOneLine(
                !_known || canCall
                    ? tr('Call', 'Llamar')
                    : tr('No phone', 'Sin teléfono'),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RelationshipAvatar extends StatelessWidget {
  const _RelationshipAvatar({required this.imageUrl, required this.initials});

  final String imageUrl;
  final String initials;

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          imageUrl,
          width: 58,
          height: 58,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) {
            return _InitialsAvatar(initials: initials);
          },
        ),
      );
    }

    return _InitialsAvatar(initials: initials);
  }
}

class _InitialsAvatar extends StatelessWidget {
  const _InitialsAvatar({required this.initials});

  final String initials;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 58,
      height: 58,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.accentBlue,
        shape: BoxShape.circle,
      ),
      child: BrioText(
        initials,
        style: const TextStyle(
          color: AppColors.primary,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final normalized = status.toUpperCase();

    Color background;
    Color foreground;
    String label;

    switch (normalized) {
      case 'ACCEPTED':
        background = const Color(0xFFE1F3E8);
        foreground = const Color(0xFF276B45);
        label = 'Connected';

      case 'DECLINED':
        background = const Color(0xFFF1F1F3);
        foreground = AppColors.textSecondary;
        label = 'Declined';

      // An affiliation that was confirmed and later ended.
      case 'DISCONNECTED':
        background = const Color(0xFFF1F1F3);
        foreground = AppColors.textSecondary;
        label = 'Unlinked';

      // A request the boxer withdrew before it was answered.
      case 'CANCELLED':
        background = const Color(0xFFF1F1F3);
        foreground = AppColors.textSecondary;
        label = 'Withdrawn';

      default:
        background = AppColors.accentCream;
        foreground = const Color(0xFF8A651E);
        label = 'Pending';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(100),
      ),
      child: BrioText(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: BrioText(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontSize: 18),
          ),
        ),
        BrioText(
          '$count',
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _EmptyRelationshipsView extends StatelessWidget {
  const _EmptyRelationshipsView({required this.isTrainer});

  final bool isTrainer;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 42, 24, 42),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: const BoxDecoration(
              color: AppColors.background,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.handshake_outlined,
              color: AppColors.primary,
              size: 31,
            ),
          ),
          const SizedBox(height: 20),
          BrioText(
            isTrainer ? 'No boxer requests' : 'No trainer relationship yet',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 9),
          BrioText(
            isTrainer
                ? 'Requests from boxers who want you in their corner will appear here.'
                : 'After you select a trainer, your request and relationship status will appear here.',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(
        strokeWidth: 2.3,
        color: AppColors.primary,
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 42,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 15),
            BrioText(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 140,
              child: ElevatedButton(
                onPressed: onRetry,
                child: const BrioText('Try again'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
