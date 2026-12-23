import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../events/services/event_match_service.dart';
import '../../trainer_relationships/services/trainer_relationship_service.dart';
import 'trainer_match_approval_service.dart';
import 'trainer_registration_approval_service.dart';

/// GT-UAT-004: one shared source for a trainer/gym's waiting items, so the
/// bottom-bar badges, the dashboard alerts and the quick-access tiles always
/// show the same numbers as the roster and approval lists.
class TrainerPendingCounts extends ChangeNotifier {
  TrainerPendingCounts._();

  static final TrainerPendingCounts instance = TrainerPendingCounts._();

  /// Boxers asking to join the team.
  int teamRequests = 0;

  /// Direct (boxer-to-boxer) match requests waiting for this trainer.
  int directApprovals = 0;

  /// Event bouts and event registrations (V6-004) waiting for this trainer.
  int eventApprovals = 0;

  int get approvals => directApprovals + eventApprovals;

  Future<void>? _inFlight;

  Future<void> refresh() => _inFlight ??= _load().whenComplete(() {
    _inFlight = null;
  });

  void clear() {
    teamRequests = 0;
    directApprovals = 0;
    eventApprovals = 0;
    notifyListeners();
  }

  Future<void> _load() async {
    final relationships = TrainerRelationshipService();
    final direct = TrainerMatchApprovalService();
    final events = EventMatchService();
    final registrations = TrainerRegistrationApprovalService();
    try {
      final results = await Future.wait<int?>([
        relationships
            .getMyRelationships()
            .then<int?>((r) => r.incomingRequests.length)
            .catchError((Object _) => null),
        direct
            .getPendingApprovals()
            .then<int?>((r) => r.length)
            .catchError((Object _) => null),
        Future.wait<int?>([
          events
              .getPendingTrainerApprovals()
              .then<int?>((r) => r.length)
              .catchError((Object _) => null),
          registrations.getPendingCount().then<int?>((r) => r).catchError(
            (Object _) => null,
          ),
        ]).then<int?>((parts) {
          if (parts.every((p) => p == null)) return null;
          return parts.fold<int>(0, (sum, p) => sum + (p ?? 0));
        }),
      ]);
      var changed = false;
      void apply(int? value, int current, void Function(int) set) {
        if (value != null && value != current) {
          set(value);
          changed = true;
        }
      }

      apply(results[0], teamRequests, (v) => teamRequests = v);
      apply(results[1], directApprovals, (v) => directApprovals = v);
      apply(results[2], eventApprovals, (v) => eventApprovals = v);
      if (changed) notifyListeners();
    } finally {
      relationships.dispose();
      direct.dispose();
      events.dispose();
      registrations.dispose();
    }
  }
}
