import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/services/viewer.dart';
import '../models/event_form_data.dart';

/// A saved, unpublished event-creation draft (PR-UAT-013).
///
/// Kept on this phone only, one per account, until it is published or
/// discarded. Drafts never appear as live events.
class EventDraft {
  const EventDraft({
    required this.data,
    required this.step,
    required this.savedAt,
  });
  final EventFormData data;
  final int step;
  final DateTime savedAt;
}

class EventDraftStore {
  EventDraftStore._();

  static const _storage = FlutterSecureStorage();
  static String get _key => 'brio_event_draft_v1_${Viewer.userId}';

  static Future<void> save(EventFormData data, int step) async {
    await _storage.write(
      key: _key,
      value: jsonEncode({
        'step': step,
        'savedAt': DateTime.now().toIso8601String(),
        'data': data.toApiJson(),
      }),
    );
  }

  static Future<EventDraft?> load() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null || raw.isEmpty) return null;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return EventDraft(
        data: EventFormData.fromEventJson(
          Map<String, dynamic>.from(json['data'] as Map),
        ),
        step: (json['step'] as num?)?.toInt() ?? 0,
        savedAt: DateTime.tryParse('${json['savedAt']}') ?? DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> clear() => _storage.delete(key: _key);
}
