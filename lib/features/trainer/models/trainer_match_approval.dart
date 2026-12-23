import '../../../core/localization/app_locale.dart';

class TrainerMatchApproval {
  const TrainerMatchApproval({
    required this.matchRequestId,
    required this.status,
    required this.matchType,
    required this.proposedDate,
    required this.proposedTime,
    required this.proposedVenue,
    required this.city,
    required this.state,
    required this.numberOfRounds,
    required this.roundDurationSeconds,
    required this.restDurationSeconds,
    required this.sparringPrice,
    required this.currency,
    required this.additionalMessage,
    required this.challenger,
    required this.defender,
    required this.currentTrainerApproval,
    required this.createdAt,
    required this.updatedAt,
    this.canDecide = false,
    this.myApprovals = const <TrainerApprovalDecision>[],
    this.trainerApprovals = const <TrainerApprovalDecision>[],
    this.opponentAcceptance = '',
    this.rejectionReason = '',
  });

  final String matchRequestId;
  final String status;

  final String matchType;

  final String proposedDate;
  final String proposedTime;
  final String proposedVenue;

  final String city;
  final String state;

  final int numberOfRounds;

  final int roundDurationSeconds;
  final int restDurationSeconds;

  final double sparringPrice;
  final String currency;

  final String additionalMessage;

  final MatchApprovalBoxerSnapshot challenger;

  final MatchApprovalBoxerSnapshot defender;

  final TrainerApprovalDecision currentTrainerApproval;

  final String createdAt;
  final String updatedAt;

  // BR-UAT-V6-005
  /// True while this trainer still has to decide.
  final bool canDecide;

  /// This trainer's records (two when they coach both boxers).
  final List<TrainerApprovalDecision> myApprovals;

  /// Every required trainer approval on the request.
  final List<TrainerApprovalDecision> trainerApprovals;

  /// PENDING / ACCEPTED / REJECTED for Boxer B.
  final String opponentAcceptance;

  final String rejectionReason;

  bool get isPending => canDecide;

  String get shortId {
    final id = matchRequestId.replaceAll('-', '');
    return id.length <= 8 ? id.toUpperCase() : id.substring(0, 8).toUpperCase();
  }

  /// Boxers this trainer reviews (their own affiliated boxers).
  List<MatchApprovalBoxerSnapshot> get reviewedBoxers {
    final ids = myApprovals.map((a) => a.boxerUserId).toSet();
    return <MatchApprovalBoxerSnapshot>[challenger, defender]
        .where((b) => ids.contains(b.userId))
        .toList();
  }

  /// Opponent (Boxer B) decision, also for requests saved before V6.
  String get opponentDecision {
    if (opponentAcceptance.isNotEmpty) return opponentAcceptance;
    switch (status) {
      case 'PENDING':
        return 'PENDING';
      case 'DECLINED':
        return 'REJECTED';
      default:
        return 'ACCEPTED';
    }
  }

  String get sessionLabel {
    return <String>[proposedDate, proposedTime]
        .where((v) => v.trim().isNotEmpty)
        .join(' · ');
  }

  String get formattedMatchType {
    return matchType
        .replaceAll('_', ' ')
        .toLowerCase()
        .split(' ')
        .where((word) => word.isNotEmpty)
        .map(
          (word) =>
              '${word[0].toUpperCase()}'
              '${word.substring(1)}',
        )
        .join(' ');
  }

  String get formattedRoundDuration {
    return _formatDuration(roundDurationSeconds);
  }

  String get formattedRestDuration {
    return _formatDuration(restDurationSeconds);
  }

  String get formattedPrice {
    if (sparringPrice <= 0) {
      return 'Free';
    }

    final price = sparringPrice == sparringPrice.roundToDouble()
        ? sparringPrice.toStringAsFixed(0)
        : sparringPrice.toStringAsFixed(2);

    return '$currency $price';
  }

  String get location {
    return <String>[
      proposedVenue,
      city,
      state,
    ].where((value) => value.trim().isNotEmpty).join(', ');
  }

  factory TrainerMatchApproval.fromJson(Map<String, dynamic> json) {
    final matchTerms = _mapValue(json['matchTerms']);

    return TrainerMatchApproval(
      matchRequestId: _stringValue(json['matchRequestId']),

      status: _stringValue(
        json['status'],
        fallback: 'PENDING_TRAINER_APPROVAL',
      ).toUpperCase(),

      matchType: _stringValue(
        json['matchType'] ?? matchTerms['matchType'],
        fallback: 'SPARRING',
      ).toUpperCase(),

      proposedDate: _stringValue(
        json['proposedDate'] ?? matchTerms['proposedDate'],
      ),

      proposedTime: _stringValue(
        json['proposedTime'] ?? matchTerms['proposedTime'],
      ),

      proposedVenue: _stringValue(
        json['proposedVenue'] ?? matchTerms['proposedVenue'],
      ),

      city: _stringValue(json['city'] ?? matchTerms['city']),

      state: _stringValue(json['state'] ?? matchTerms['state']),

      numberOfRounds: _intValue(
        json['numberOfRounds'] ?? matchTerms['numberOfRounds'],
      ),

      roundDurationSeconds: _intValue(
        json['roundDurationSeconds'] ?? matchTerms['roundDurationSeconds'],
      ),

      restDurationSeconds: _intValue(
        json['restDurationSeconds'] ?? matchTerms['restDurationSeconds'],
      ),

      sparringPrice: _doubleValue(
        json['sparringPrice'] ?? matchTerms['sparringPrice'],
      ),

      currency: _stringValue(
        json['currency'] ?? matchTerms['currency'],
        fallback: 'MXN',
      ).toUpperCase(),

      additionalMessage: _stringValue(
        json['additionalMessage'] ??
            matchTerms['additionalMessage'] ??
            json['message'],
      ),

      challenger: MatchApprovalBoxerSnapshot.fromJson(
        _mapValue(json['challenger']),
      ),

      defender: MatchApprovalBoxerSnapshot.fromJson(
        _mapValue(json['defender']),
      ),

      currentTrainerApproval: TrainerApprovalDecision.fromJson(
        _mapValue(json['currentTrainerApproval']),
      ),

      createdAt: _stringValue(json['createdAt']),

      updatedAt: _stringValue(json['updatedAt']),

      canDecide: json.containsKey('canDecide')
          ? json['canDecide'] == true
          : _stringValue(json['status']).toUpperCase() ==
                    'PENDING_TRAINER_APPROVAL' &&
                TrainerApprovalDecision.fromJson(
                  _mapValue(json['currentTrainerApproval']),
                ).isPending,

      myApprovals: _decisions(json['myApprovals']),

      trainerApprovals: _decisions(json['trainerApprovals']),

      opponentAcceptance: _stringValue(
        json['opponentAcceptance'],
      ).toUpperCase(),

      rejectionReason: _stringValue(json['rejectionReason']),
    );
  }
}

List<TrainerApprovalDecision> _decisions(dynamic value) {
  if (value is! List) return const <TrainerApprovalDecision>[];
  return value
      .whereType<Map>()
      .map(
        (item) =>
            TrainerApprovalDecision.fromJson(Map<String, dynamic>.from(item)),
      )
      .toList();
}

/// EN / ES overall status of a direct sparring request (V6-005).
String directRequestStatusLabel(String status) {
  switch (status.toUpperCase()) {
    case 'PENDING':
      return tr('Pending opponent acceptance', 'Pendiente de aceptación del oponente');
    case 'PENDING_TRAINER_APPROVAL':
      return tr('Pending trainer approval', 'Pendiente de aprobación del entrenador');
    case 'MATCH_READY':
    case 'CONFIRMED':
      return tr('Confirmed', 'Confirmado');
    case 'DECLINED':
    case 'TRAINER_DECLINED':
      return tr('Rejected', 'Rechazado');
    case 'CANCELLED':
    case 'WITHDRAWN':
      return tr('Withdrawn', 'Retirado');
    case 'TRAINER_CHANGES_REQUESTED':
      return tr('Changes requested', 'Cambios solicitados');
    default:
      return status;
  }
}

class MatchApprovalBoxerSnapshot {
  const MatchApprovalBoxerSnapshot({
    required this.userId,
    required this.fullName,
    required this.ringName,
    required this.age,
    required this.ageDivision,
    required this.boxingLevel,
    required this.weight,
    required this.weightClass,
    required this.city,
    required this.state,
    required this.country,
    required this.gym,
    required this.trainer,
    required this.profilePhotoUrl,
    required this.record,
  });

  final String userId;

  final String fullName;
  final String ringName;

  final int age;
  final String ageDivision;

  final String boxingLevel;

  final String weight;
  final String weightClass;

  final String city;
  final String state;
  final String country;

  final String gym;
  final String trainer;

  final String profilePhotoUrl;

  final MatchApprovalBoxerRecord record;

  String get displayName {
    if (ringName.isNotEmpty) {
      return ringName;
    }

    return fullName.isEmpty ? 'Boxer' : fullName;
  }

  String get initials {
    final words = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();

    if (words.isEmpty) {
      return 'BR';
    }

    if (words.length == 1) {
      return words.first.substring(0, 1).toUpperCase();
    }

    return '${words.first.substring(0, 1)}'
            '${words.last.substring(0, 1)}'
        .toUpperCase();
  }

  String get formattedRecord {
    return '${record.wins}-'
        '${record.losses}-'
        '${record.draws}';
  }

  String get location {
    return <String>[
      city,
      state,
      country,
    ].where((value) => value.isNotEmpty).join(', ');
  }

  factory MatchApprovalBoxerSnapshot.fromJson(Map<String, dynamic> json) {
    return MatchApprovalBoxerSnapshot(
      userId: _stringValue(json['userId']),

      fullName: _stringValue(json['fullName']),

      ringName: _stringValue(json['ringName']),

      age: _intValue(json['age']),

      ageDivision: _stringValue(json['ageDivision']),

      boxingLevel: _stringValue(json['boxingLevel']),

      weight: _stringValue(json['weight']),

      weightClass: _stringValue(json['weightClass']),

      city: _stringValue(json['city']),

      state: _stringValue(json['state']),

      country: _stringValue(json['country']),

      gym: _stringValue(json['gym']),

      trainer: _stringValue(json['trainer']),

      profilePhotoUrl: _stringValue(json['profilePhotoUrl']),

      record: MatchApprovalBoxerRecord.fromJson(_mapValue(json['record'])),
    );
  }
}

class MatchApprovalBoxerRecord {
  const MatchApprovalBoxerRecord({
    required this.fights,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.kos,
  });

  final int fights;
  final int wins;
  final int losses;
  final int draws;
  final int kos;

  factory MatchApprovalBoxerRecord.fromJson(Map<String, dynamic> json) {
    return MatchApprovalBoxerRecord(
      fights: _intValue(json['fights']),

      wins: _intValue(json['wins']),

      losses: _intValue(json['losses']),

      draws: _intValue(json['draws']),

      kos: _intValue(json['kos']),
    );
  }
}

class TrainerApprovalDecision {
  const TrainerApprovalDecision({
    required this.trainerUserId,
    required this.boxerUserId,
    required this.boxerSide,
    required this.status,
    required this.respondedAt,
    required this.responseMessage,
    this.rejectionReason = '',
  });

  final String rejectionReason;

  final String trainerUserId;
  final String boxerUserId;

  final String boxerSide;
  final String status;

  final String respondedAt;
  final String responseMessage;

  bool get isPending {
    return status.toUpperCase() == 'PENDING';
  }

  factory TrainerApprovalDecision.fromJson(Map<String, dynamic> json) {
    return TrainerApprovalDecision(
      trainerUserId: _stringValue(json['trainerUserId']),

      boxerUserId: _stringValue(json['boxerUserId']),

      boxerSide: _stringValue(json['boxerSide']),

      status: _stringValue(json['status'], fallback: 'PENDING').toUpperCase(),

      respondedAt: _stringValue(json['respondedAt']),

      responseMessage: _stringValue(json['responseMessage']),

      rejectionReason: _stringValue(json['rejectionReason']),
    );
  }
}

String _formatDuration(int seconds) {
  if (seconds <= 0) {
    return translateUi('Not set');
  }

  final minutes = seconds ~/ 60;

  final remainingSeconds = seconds % 60;

  return '$minutes:'
      '${remainingSeconds.toString().padLeft(2, '0')}';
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

String _stringValue(dynamic value, {String fallback = ''}) {
  if (value == null) {
    return fallback;
  }

  final result = value.toString().trim();

  return result.isEmpty ? fallback : result;
}

int _intValue(dynamic value) {
  if (value is int) {
    return value;
  }

  if (value is num) {
    return value.toInt();
  }

  return int.tryParse(value?.toString().trim() ?? '') ?? 0;
}

double _doubleValue(dynamic value) {
  if (value is double) {
    return value;
  }

  if (value is num) {
    return value.toDouble();
  }

  return double.tryParse(value?.toString().trim() ?? '') ?? 0;
}
