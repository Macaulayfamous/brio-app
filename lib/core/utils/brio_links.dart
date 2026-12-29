import 'package:flutter/material.dart';

import '../../features/events/screens/boxer/boxer_event_detail_screen.dart';
import '../../features/events/screens/organizer/organizer_event_detail_screen.dart';
import '../../features/events/services/event_service.dart';
import '../../features/social/screens/social_feed_screen.dart'
    show openBrioProfile;
import '../localization/app_locale.dart';
import '../services/viewer.dart';
import '../widgets/app_snackbar.dart';

/// BR-UAT-V7-002 / V7-003: open the exact event or profile behind an
/// approval record. Coming back returns to the same record (the approval
/// screen is not rebuilt or reset).

/// Opens the full detail screen of [eventId].
Future<void> openBrioEvent(BuildContext context, String eventId) async {
  final id = eventId.trim();
  if (id.isEmpty) {
    _unavailable(context, event: true);
    return;
  }
  final service = EventService();
  try {
    final event = await service.getEvent(id);
    if (!context.mounted) return;
    final isOwner = event.organizerUserId == Viewer.userId;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => isOwner
            ? OrganizerEventDetailScreen(initialEvent: event)
            : BoxerEventDetailScreen(event: event),
      ),
    );
  } catch (_) {
    if (context.mounted) _unavailable(context, event: true);
  } finally {
    service.dispose();
  }
}

/// Opens the profile of [userId] (boxer, promoter or trainer).
Future<void> openBrioUser(BuildContext context, String userId) async {
  if (userId.trim().isEmpty) {
    _unavailable(context, event: false);
    return;
  }
  await openBrioProfile(context, userId);
}

void _unavailable(BuildContext context, {required bool event}) {
  AppSnackbar.auto(context, message: event
              ? tr(
                  'This event is no longer available.',
                  'Este evento ya no está disponible.',
                )
              : tr(
                  'This profile is no longer available.',
                  'Este perfil ya no está disponible.',
                ));
}

/// Text that looks and acts like a link (underlined on tap target).
class BrioLinkText extends StatelessWidget {
  const BrioLinkText(
    this.text, {
    super.key,
    required this.onTap,
    this.style,
    this.maxLines,
  });

  final String text;
  final VoidCallback onTap;
  final TextStyle? style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final base = style ?? DefaultTextStyle.of(context).style;
    return Semantics(
      link: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text(
            text,
            maxLines: maxLines,
            overflow: maxLines == null ? null : TextOverflow.ellipsis,
            style: base.copyWith(
              decoration: TextDecoration.underline,
              decorationColor: (base.color ?? Colors.black).withValues(
                alpha: 0.35,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
