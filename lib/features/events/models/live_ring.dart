import 'event_match.dart';

class LiveRingResponse {
  const LiveRingResponse({
    required this.isOrganizer,
    required this.event,
    required this.ring,
    this.currentMatch,
    this.nextMatch,
  });

  final bool isOrganizer;
  final LiveEventSummary event;
  final LiveRing ring;
  final EventMatch? currentMatch;
  final EventMatch? nextMatch;

  factory LiveRingResponse.fromJson(Map<String, dynamic> json) {
    final data = _responseData(json);

    final currentMatchJson = _nullableMapValue(data['currentMatch']);

    final nextMatchJson = _nullableMapValue(data['nextMatch']);

    return LiveRingResponse(
      isOrganizer: _boolValue(data['isOrganizer'], fallback: false),
      event: LiveEventSummary.fromJson(_mapValue(data['event'])),
      ring: LiveRing.fromJson(_mapValue(data['ring'])),
      currentMatch: currentMatchJson == null
          ? null
          : EventMatch.fromJson(currentMatchJson),
      nextMatch: nextMatchJson == null
          ? null
          : EventMatch.fromJson(nextMatchJson),
    );
  }
}

class LiveEventSummary {
  const LiveEventSummary({
    required this.eventId,
    required this.eventName,
    required this.eventType,
    required this.status,
    required this.schedule,
    required this.location,
    required this.organizer,
  });

  final String eventId;
  final String eventName;
  final String eventType;
  final String status;

  final Map<String, dynamic> schedule;
  final Map<String, dynamic> location;
  final Map<String, dynamic> organizer;

  factory LiveEventSummary.fromJson(Map<String, dynamic> json) {
    return LiveEventSummary(
      eventId: _stringValue(json['eventId']),
      eventName: _stringValue(json['eventName']),
      eventType: _stringValue(json['eventType']).toUpperCase(),
      status: _stringValue(json['status']).toUpperCase(),
      schedule: _mapValue(json['schedule']),
      location: _mapValue(json['location']),
      organizer: _mapValue(json['organizer']),
    );
  }
}

class LiveRing {
  const LiveRing({
    required this.ringStateId,
    required this.eventId,
    required this.organizerUserId,
    required this.ringId,
    required this.ringName,
    required this.phase,
    required this.currentRound,
    required this.numberOfRounds,
    required this.roundDurationSeconds,
    required this.restDurationSeconds,
    required this.remainingMilliseconds,
    required this.remainingSeconds,
    required this.finalWarningEnabled,
    required this.finalWarningSeconds,
    required this.finalWarningActive,
    required this.timerExpired,
    required this.bellSound,
    required this.version,
    required this.serverTime,
    required this.createdAt,
    required this.updatedAt,
    this.currentEventMatchId,
    this.nextEventMatchId,
    this.phaseStartedAt,
    this.pausedAt,
    this.matchStartedAt,
    this.matchEndedAt,
  });

  final String ringStateId;
  final String eventId;
  final String organizerUserId;

  final String ringId;
  final String ringName;
  final String phase;

  final String? currentEventMatchId;
  final String? nextEventMatchId;

  final int currentRound;
  final int numberOfRounds;
  final int roundDurationSeconds;
  final int restDurationSeconds;

  final int remainingMilliseconds;
  final int remainingSeconds;

  final bool finalWarningEnabled;
  final int finalWarningSeconds;
  final bool finalWarningActive;
  final bool timerExpired;

  final String bellSound;
  final int version;

  final String? phaseStartedAt;
  final String? pausedAt;
  final String? matchStartedAt;
  final String? matchEndedAt;

  final String serverTime;
  final String createdAt;
  final String updatedAt;

  bool get isReady {
    return phase == 'READY';
  }

  bool get isRoundActive {
    return phase == 'ROUND_ACTIVE';
  }

  bool get isRestPeriod {
    return phase == 'REST_PERIOD';
  }

  bool get isPaused {
    return phase == 'PAUSED';
  }

  bool get isAwaitingResult {
    return phase == 'AWAITING_RESULT';
  }

  bool get isEventCompleted {
    return phase == 'EVENT_COMPLETED';
  }

  bool get hasCurrentMatch {
    return currentEventMatchId != null && currentEventMatchId!.isNotEmpty;
  }

  String get phaseLabel {
    return _labelFromCode(phase);
  }

  String get formattedRemainingTime {
    final safeSeconds = remainingSeconds < 0 ? 0 : remainingSeconds;

    final minutes = safeSeconds ~/ 60;

    final seconds = safeSeconds % 60;

    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  factory LiveRing.fromJson(Map<String, dynamic> json) {
    return LiveRing(
      ringStateId: _stringValue(json['ringStateId']),
      eventId: _stringValue(json['eventId']),
      organizerUserId: _stringValue(json['organizerUserId']),
      ringId: _stringValue(json['ringId']),
      ringName: _stringValue(json['ringName'], fallback: 'Ring'),
      phase: _stringValue(json['phase'], fallback: 'READY').toUpperCase(),
      currentEventMatchId: _nullableStringValue(json['currentEventMatchId']),
      nextEventMatchId: _nullableStringValue(json['nextEventMatchId']),
      currentRound: _intValue(json['currentRound'], fallback: 1),
      numberOfRounds: _intValue(json['numberOfRounds'], fallback: 3),
      roundDurationSeconds: _intValue(
        json['roundDurationSeconds'],
        fallback: 180,
      ),
      restDurationSeconds: _intValue(json['restDurationSeconds'], fallback: 60),
      remainingMilliseconds: _intValue(json['remainingMilliseconds']),
      remainingSeconds: _intValue(json['remainingSeconds']),
      finalWarningEnabled: _boolValue(
        json['finalWarningEnabled'],
        fallback: true,
      ),
      finalWarningSeconds: _intValue(json['finalWarningSeconds'], fallback: 10),
      finalWarningActive: _boolValue(
        json['finalWarningActive'],
        fallback: false,
      ),
      timerExpired: _boolValue(json['timerExpired'], fallback: false),
      bellSound: _stringValue(
        json['bellSound'],
        fallback: 'CLASSIC_BOXING_BELL',
      ).toUpperCase(),
      version: _intValue(json['version']),
      phaseStartedAt: _nullableStringValue(json['phaseStartedAt']),
      pausedAt: _nullableStringValue(json['pausedAt']),
      matchStartedAt: _nullableStringValue(json['matchStartedAt']),
      matchEndedAt: _nullableStringValue(json['matchEndedAt']),
      serverTime: _stringValue(json['serverTime']),
      createdAt: _stringValue(json['createdAt']),
      updatedAt: _stringValue(json['updatedAt']),
    );
  }
}

Map<String, dynamic> _responseData(Map<String, dynamic> json) {
  final data = json['data'];

  if (data is Map<String, dynamic>) {
    return data;
  }

  if (data is Map) {
    return Map<String, dynamic>.from(data);
  }

  return json;
}

Map<String, dynamic> _mapValue(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value;
  }

  if (value is Map) {
    return Map<String, dynamic>.from(value);
  }

  return <String, dynamic>{};
}

Map<String, dynamic>? _nullableMapValue(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value;
  }

  if (value is Map) {
    return Map<String, dynamic>.from(value);
  }

  return null;
}

String _stringValue(dynamic value, {String fallback = ''}) {
  if (value == null) {
    return fallback;
  }

  final result = value.toString().trim();

  return result.isEmpty ? fallback : result;
}

String? _nullableStringValue(dynamic value) {
  final result = _stringValue(value);

  return result.isEmpty ? null : result;
}

int _intValue(dynamic value, {int fallback = 0}) {
  if (value is int) {
    return value;
  }

  if (value is num) {
    return value.round();
  }

  return int.tryParse(value?.toString().trim() ?? '') ?? fallback;
}

bool _boolValue(dynamic value, {required bool fallback}) {
  if (value is bool) {
    return value;
  }

  if (value is num) {
    return value != 0;
  }

  final normalized = value?.toString().trim().toLowerCase();

  if (normalized == 'true') {
    return true;
  }

  if (normalized == 'false') {
    return false;
  }

  return fallback;
}

String _labelFromCode(String value) {
  return value
      .trim()
      .toLowerCase()
      .split('_')
      .where((part) => part.isNotEmpty)
      .map((part) {
        return '${part.substring(0, 1).toUpperCase()}'
            '${part.substring(1)}';
      })
      .join(' ');
}
