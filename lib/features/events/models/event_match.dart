import 'corner_view.dart';
import 'event_registration.dart';

class EventMatch {
  const EventMatch({
    required this.eventMatchId,
    required this.eventId,
    required this.organizerUserId,
    required this.source,
    required this.suggestionNumber,
    required this.status,
    required this.fighterA,
    required this.fighterB,
    required this.compatibility,
    required this.matchType,
    required this.numberOfRounds,
    required this.roundDurationSeconds,
    required this.restDurationSeconds,
    this.contractedWeightKg = 0,
    this.weightClass = '',
    required this.requiredTrainerUserIds,
    required this.trainerApprovals,
    required this.ringId,
    required this.ringName,
    required this.organizerMessage,
    required this.createdAt,
    required this.updatedAt,
    this.trainerAUserId,
    this.trainerBUserId,
    this.fightOrder,
    this.scheduledDate,
    this.scheduledTime,
    this.result,
    this.rejectionReason,
    this.acceptedAt,
    this.rejectedAt,
    this.completedAt,
    this.removedAt,
    this.cornerView,
  });

  /// GT-UAT-013: corner colours and winning corner (amateur bouts only).
  final CornerView? cornerView;

  final String eventMatchId;
  final String eventId;
  final String organizerUserId;

  final String source;
  final int suggestionNumber;
  final String status;

  final EventMatchFighter fighterA;
  final EventMatchFighter fighterB;
  final MatchCompatibility compatibility;

  final String matchType;
  final int numberOfRounds;
  final int roundDurationSeconds;
  final int restDurationSeconds;
  final double contractedWeightKg;
  final String weightClass;

  final List<String> requiredTrainerUserIds;
  final List<EventTrainerApproval> trainerApprovals;

  final String? trainerAUserId;
  final String? trainerBUserId;

  final String ringId;
  final String ringName;
  final int? fightOrder;

  final String? scheduledDate;
  final String? scheduledTime;

  final String organizerMessage;
  final MatchResult? result;
  final String? rejectionReason;

  final String? acceptedAt;
  final String? rejectedAt;
  final String? completedAt;
  final String? removedAt;

  final String createdAt;
  final String updatedAt;

  bool get isSuggested {
    return status == 'SUGGESTED';
  }

  bool get isPendingTrainerApproval {
    return status == 'PENDING_TRAINER_APPROVAL';
  }

  bool get isTrainerChangesRequested {
    return status == 'TRAINER_CHANGES_REQUESTED';
  }

  bool get isConfirmed {
    return status == 'CONFIRMED';
  }

  bool get isScheduled {
    return status == 'SCHEDULED';
  }

  bool get isCompleted {
    return status == 'COMPLETED';
  }

  bool get isRemoved {
    return status == 'REMOVED';
  }

  String get statusLabel {
    return _labelFromCode(status);
  }

  String get matchTypeLabel {
    return _labelFromCode(matchType);
  }

  String get roundDurationLabel {
    return _durationLabel(roundDurationSeconds);
  }

  String get restDurationLabel {
    return _durationLabel(restDurationSeconds);
  }

  factory EventMatch.fromJson(Map<String, dynamic> json) {
    final resultJson = _nullableMapValue(json['result']);

    return EventMatch(
      eventMatchId: _stringValue(json['eventMatchId']),
      eventId: _stringValue(json['eventId']),
      organizerUserId: _stringValue(json['organizerUserId']),
      source: _stringValue(json['source'], fallback: 'ORGANIZER').toUpperCase(),
      suggestionNumber: _intValue(json['suggestionNumber']),
      status: _stringValue(json['status'], fallback: 'SUGGESTED').toUpperCase(),
      fighterA: EventMatchFighter.fromJson(_mapValue(json['fighterA'])),
      fighterB: EventMatchFighter.fromJson(_mapValue(json['fighterB'])),
      compatibility: MatchCompatibility.fromJson(
        _mapValue(json['compatibility']),
      ),
      matchType: _stringValue(
        json['matchType'],
        fallback: 'SPARRING',
      ).toUpperCase(),
      numberOfRounds: _intValue(json['numberOfRounds'], fallback: 3),
      roundDurationSeconds: _intValue(
        json['roundDurationSeconds'],
        fallback: 180,
      ),
      restDurationSeconds: _intValue(json['restDurationSeconds'], fallback: 60),
      contractedWeightKg:
          _doubleValue(json['contractedWeightKg']) ??
          _doubleValue(
            _mapValue(json['fighterA'])['division'] is Map
                ? _mapValue(_mapValue(json['fighterA'])['division'])['weightKg']
                : null,
          ) ??
          0,
      weightClass: _stringValue(
        json['weightClass'],
        fallback: _stringValue(
          _mapValue(_mapValue(json['fighterA'])['division'])['weightClass'],
        ),
      ),
      requiredTrainerUserIds: _stringList(json['requiredTrainerUserIds']),
      trainerApprovals: _approvalList(json['trainerApprovals']),
      trainerAUserId: _nullableStringValue(json['trainerAUserId']),
      trainerBUserId: _nullableStringValue(json['trainerBUserId']),
      ringId: _stringValue(json['ringId']),
      ringName: _stringValue(json['ringName']),
      fightOrder: _nullableIntValue(json['fightOrder']),
      scheduledDate: _nullableStringValue(json['scheduledDate']),
      scheduledTime: _nullableStringValue(json['scheduledTime']),
      organizerMessage: _stringValue(json['organizerMessage']),
      result: resultJson == null ? null : MatchResult.fromJson(resultJson),
      rejectionReason: _nullableStringValue(json['rejectionReason']),
      acceptedAt: _nullableStringValue(json['acceptedAt']),
      rejectedAt: _nullableStringValue(json['rejectedAt']),
      completedAt: _nullableStringValue(json['completedAt']),
      removedAt: _nullableStringValue(json['removedAt']),
      cornerView: CornerView.maybe(json['cornerView']),
      createdAt: _stringValue(json['createdAt']),
      updatedAt: _stringValue(json['updatedAt']),
    );
  }
}

class EventMatchFighter {
  const EventMatchFighter({
    required this.registrationId,
    required this.boxerUserId,
    required this.trainerUserId,
    required this.trainerApprovalRequired,
    required this.boxer,
    required this.division,
  });

  final String registrationId;
  final String boxerUserId;
  final String trainerUserId;
  final bool trainerApprovalRequired;

  final RegistrationBoxerSnapshot boxer;
  final RegistrationDivision division;

  factory EventMatchFighter.fromJson(Map<String, dynamic> json) {
    return EventMatchFighter(
      registrationId: _stringValue(json['registrationId']),
      boxerUserId: _stringValue(json['boxerUserId']),
      trainerUserId: _stringValue(json['trainerUserId']),
      trainerApprovalRequired: _boolValue(
        json['trainerApprovalRequired'],
        fallback: false,
      ),
      boxer: RegistrationBoxerSnapshot.fromJson(_mapValue(json['boxer'])),
      division: RegistrationDivision.fromJson(_mapValue(json['division'])),
    );
  }
}

class MatchCompatibility {
  const MatchCompatibility({
    required this.compatible,
    required this.score,
    required this.ageDifference,
    required this.weightDifferenceKg,
    required this.recordDifference,
    required this.sameLevel,
    required this.sameGender,
    required this.sameCity,
    required this.sameState,
    required this.warnings,
    required this.reasons,
  });

  final bool compatible;
  final int score;
  final int ageDifference;
  final double? weightDifferenceKg;
  final int recordDifference;

  final bool sameLevel;
  final bool sameGender;
  final bool sameCity;
  final bool sameState;

  final List<String> warnings;
  final List<String> reasons;

  factory MatchCompatibility.fromJson(Map<String, dynamic> json) {
    return MatchCompatibility(
      compatible: _boolValue(json['compatible'], fallback: false),
      score: _intValue(json['score']),
      ageDifference: _intValue(json['ageDifference']),
      weightDifferenceKg: _doubleValue(json['weightDifferenceKg']),
      recordDifference: _intValue(json['recordDifference']),
      sameLevel: _boolValue(json['sameLevel'], fallback: false),
      sameGender: _boolValue(json['sameGender'], fallback: false),
      sameCity: _boolValue(json['sameCity'], fallback: false),
      sameState: _boolValue(json['sameState'], fallback: false),
      warnings: _stringList(json['warnings']),
      reasons: _stringList(json['reasons']),
    );
  }
}

class EventTrainerApproval {
  const EventTrainerApproval({
    required this.trainerUserId,
    required this.boxerUserId,
    required this.boxerSide,
    required this.status,
    required this.responseMessage,
    this.respondedAt,
    this.suggestedChanges,
  });

  final String trainerUserId;
  final String boxerUserId;
  final String boxerSide;
  final String status;
  final String responseMessage;
  final String? respondedAt;
  final Map<String, dynamic>? suggestedChanges;

  bool get isPending {
    return status == 'PENDING';
  }

  bool get isApproved {
    return status == 'APPROVED';
  }

  bool get isDeclined {
    return status == 'DECLINED';
  }

  bool get isChangesRequested {
    return status == 'CHANGES_REQUESTED';
  }

  factory EventTrainerApproval.fromJson(Map<String, dynamic> json) {
    return EventTrainerApproval(
      trainerUserId: _stringValue(json['trainerUserId']),
      boxerUserId: _stringValue(json['boxerUserId']),
      boxerSide: _stringValue(json['boxerSide']).toUpperCase(),
      status: _stringValue(json['status'], fallback: 'PENDING').toUpperCase(),
      responseMessage: _stringValue(json['responseMessage']),
      respondedAt: _nullableStringValue(json['respondedAt']),
      suggestedChanges: _nullableMapValue(json['suggestedChanges']),
    );
  }
}

class MatchResult {
  const MatchResult({
    required this.resultType,
    required this.method,
    required this.winnerBoxerUserId,
    required this.loserBoxerUserId,
    required this.round,
    required this.timeSeconds,
    required this.notes,
    required this.fighterAResult,
    required this.fighterBResult,
    required this.recordedBy,
    required this.recordedAt,
  });

  final String resultType;
  final String method;
  final String winnerBoxerUserId;
  final String loserBoxerUserId;
  final int round;
  final int timeSeconds;
  final String notes;
  final String fighterAResult;
  final String fighterBResult;
  final String recordedBy;
  final String recordedAt;

  bool get isDraw {
    return resultType == 'DRAW';
  }

  bool get isNoContest {
    return resultType == 'NO_CONTEST';
  }

  factory MatchResult.fromJson(Map<String, dynamic> json) {
    return MatchResult(
      resultType: _stringValue(json['resultType']).toUpperCase(),
      method: _stringValue(json['method']).toUpperCase(),
      winnerBoxerUserId: _stringValue(json['winnerBoxerUserId']),
      loserBoxerUserId: _stringValue(json['loserBoxerUserId']),
      round: _intValue(json['round']),
      timeSeconds: _intValue(json['timeSeconds']),
      notes: _stringValue(json['notes']),
      fighterAResult: _stringValue(json['fighterAResult']).toUpperCase(),
      fighterBResult: _stringValue(json['fighterBResult']).toUpperCase(),
      recordedBy: _stringValue(json['recordedBy']),
      recordedAt: _stringValue(json['recordedAt']),
    );
  }
}

List<EventTrainerApproval> _approvalList(dynamic value) {
  if (value is! List) {
    return const <EventTrainerApproval>[];
  }

  return value
      .whereType<Map>()
      .map(
        (item) =>
            EventTrainerApproval.fromJson(Map<String, dynamic>.from(item)),
      )
      .toList();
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

int? _nullableIntValue(dynamic value) {
  if (value == null || value == '') {
    return null;
  }

  return _intValue(value);
}

double? _doubleValue(dynamic value) {
  if (value is double) {
    return value;
  }

  if (value is num) {
    return value.toDouble();
  }

  return double.tryParse(value?.toString().trim() ?? '');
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

List<String> _stringList(dynamic value) {
  if (value is! List) {
    return const <String>[];
  }

  return value
      .map((item) => item.toString().trim())
      .where((item) => item.isNotEmpty)
      .toList();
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

String _durationLabel(int totalSeconds) {
  final minutes = totalSeconds ~/ 60;

  final seconds = totalSeconds % 60;

  return '$minutes:'
      '${seconds.toString().padLeft(2, '0')}';
}
