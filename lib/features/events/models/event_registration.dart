import 'brio_event.dart';
import '../../../core/localization/app_locale.dart';

class EventRegistration {
  const EventRegistration({
    required this.registrationId,
    required this.eventId,
    required this.organizerUserId,
    required this.boxerUserId,
    required this.status,
    required this.division,
    required this.boxer,
    required this.trainerUserId,
    required this.trainerApprovalRequired,
    required this.message,
    required this.recordUploadUrl,
    required this.rejectionReason,
    required this.reviewedBy,
    required this.createdAt,
    required this.updatedAt,
    required this.isMinor,
    required this.guardianDocumentStatus,
    this.guardian,
    this.paymentId,
    this.paymentStatus,
    this.reviewedAt,
    this.withdrawnAt,
    this.withdrawalReason,
    this.eventMatchId,
    this.event,
    this.documentsStatus = 'NOT_REQUIRED',
    this.promoterDecision = '',
    this.trainerDecision = '',
    this.promoterRejectionReason = '',
    this.trainerRejectionReason = '',
  });

  // BR-UAT-V6-004: independent promoter and trainer decisions.
  final String promoterDecision;
  final String trainerDecision;
  final String promoterRejectionReason;
  final String trainerRejectionReason;

  /// Promoter decision, also for registrations saved before V6.
  String get effectivePromoterDecision {
    if (promoterDecision.isNotEmpty) return promoterDecision;
    if (isApproved) return 'APPROVED';
    if (isRejected) return 'REJECTED';
    return 'PENDING';
  }

  /// Trainer decision, NOT_REQUIRED when the boxer has no confirmed trainer.
  String get effectiveTrainerDecision {
    if (!trainerApprovalRequired || trainerUserId.isEmpty) return 'NOT_REQUIRED';
    if (trainerDecision.isNotEmpty) return trainerDecision;
    return isApproved ? 'NOT_REQUIRED' : 'PENDING';
  }

  /// The promoter can still approve or reject.
  bool get promoterCanDecide =>
      isPending && effectivePromoterDecision == 'PENDING';

  /// EVT-UAT-002: NOT_REQUIRED, MISSING (upload needed before approval) or
  /// SUBMITTED.
  final String documentsStatus;

  bool get needsDocuments => documentsStatus == 'MISSING';

  final String registrationId;
  final String eventId;
  final String organizerUserId;
  final String boxerUserId;
  final String status;

  final RegistrationDivision division;
  final RegistrationBoxerSnapshot boxer;

  final String trainerUserId;
  final bool trainerApprovalRequired;

  final String message;
  final String recordUploadUrl;
  final String rejectionReason;
  final String reviewedBy;

  final String? reviewedAt;
  final String? withdrawnAt;
  final String? withdrawalReason;
  final String? eventMatchId;

  final String createdAt;
  final String updatedAt;
  final String? paymentId;
  final String? paymentStatus;
  final bool isMinor;
  final GuardianDetails? guardian;
  final String guardianDocumentStatus;

  final BrioEvent? event;

  /// Any "still in review" status (V6-004 adds the trainer/promoter ones).
  bool get isPending {
    return const <String>{
      'PENDING',
      'PENDING_TRAINER_APPROVAL',
      'PENDING_PROMOTER_APPROVAL',
    }.contains(status.toUpperCase());
  }

  bool get isPendingPayment {
    return status.toUpperCase() == 'PENDING_PAYMENT';
  }

  bool get needsGuardianDocument =>
      isMinor &&
      !<String>{
        'APPROVED',
        'PENDING_REVIEW',
      }.contains(guardianDocumentStatus.toUpperCase());

  bool get isPaymentFailed {
    return status.toUpperCase() == 'PAYMENT_FAILED';
  }

  bool get isApproved {
    return status.toUpperCase() == 'APPROVED';
  }

  bool get isRejected {
    return status.toUpperCase() == 'REJECTED';
  }

  bool get isWithdrawn {
    return status.toUpperCase() == 'WITHDRAWN';
  }

  bool get hasMatch {
    return eventMatchId != null && eventMatchId!.trim().isNotEmpty;
  }

  String get statusLabel {
    switch (status.toUpperCase()) {
      case 'PENDING':
        return tr('Pending review', 'Por revisar');
      case 'PENDING_TRAINER_APPROVAL':
        return tr('Pending trainer approval', 'Pendiente de aprobación del entrenador');
      case 'PENDING_PROMOTER_APPROVAL':
        return tr('Pending promoter approval', 'Pendiente de aprobación del promotor');
      case 'APPROVED':
        return tr('Approved', 'Aprobado');
      case 'REJECTED':
        return tr('Rejected', 'Rechazado');
      case 'WITHDRAWN':
        return tr('Withdrawn', 'Retirado');
    }
    return _labelFromCode(status);
  }

  factory EventRegistration.fromJson(Map<String, dynamic> json) {
    final eventJson = _nullableMapValue(json['event']);

    return EventRegistration(
      registrationId: _stringValue(json['registrationId']),
      eventId: _stringValue(json['eventId']),
      organizerUserId: _stringValue(json['organizerUserId']),
      boxerUserId: _stringValue(json['boxerUserId']),
      status: _stringValue(json['status'], fallback: 'PENDING').toUpperCase(),
      division: RegistrationDivision.fromJson(_mapValue(json['division'])),
      boxer: RegistrationBoxerSnapshot.fromJson(_mapValue(json['boxer'])),
      trainerUserId: _stringValue(json['trainerUserId']),
      trainerApprovalRequired: _boolValue(
        json['trainerApprovalRequired'],
        fallback: false,
      ),
      message: _stringValue(json['message']),
      recordUploadUrl: _stringValue(json['recordUploadUrl']),
      rejectionReason: _stringValue(json['rejectionReason']),
      reviewedBy: _stringValue(json['reviewedBy']),
      reviewedAt: _nullableStringValue(json['reviewedAt']),
      withdrawnAt: _nullableStringValue(json['withdrawnAt']),
      withdrawalReason: _nullableStringValue(json['withdrawalReason']),
      eventMatchId: _nullableStringValue(
        json['eventMatchId'] ?? json['activeEventMatchId'],
      ),
      createdAt: _stringValue(json['createdAt']),
      updatedAt: _stringValue(json['updatedAt']),
      paymentId: _nullableStringValue(json['paymentId']),
      paymentStatus: _nullableStringValue(json['paymentStatus'])?.toUpperCase(),
      isMinor: _boolValue(json['isMinor'], fallback: false),
      promoterDecision: _stringValue(json['promoterDecision']).toUpperCase(),
      trainerDecision: _stringValue(json['trainerDecision']).toUpperCase(),
      promoterRejectionReason: _stringValue(json['promoterRejectionReason']),
      trainerRejectionReason: _stringValue(json['trainerRejectionReason']),
      documentsStatus: _stringValue(
        json['documentsStatus'],
        fallback: 'NOT_REQUIRED',
      ).toUpperCase(),
      guardianDocumentStatus: _stringValue(
        json['guardianDocumentStatus'],
        fallback: 'NOT_REQUIRED',
      ).toUpperCase(),
      guardian: json['guardian'] is Map
          ? GuardianDetails.fromJson(
              Map<String, dynamic>.from(json['guardian'] as Map),
            )
          : null,
      event: eventJson == null ? null : BrioEvent.fromJson(eventJson),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'registrationId': registrationId,
      'eventId': eventId,
      'organizerUserId': organizerUserId,
      'boxerUserId': boxerUserId,
      'status': status,
      'isMinor': isMinor,
      'guardianDocumentStatus': guardianDocumentStatus,
      'guardian': guardian?.toJson(),
      'division': division.toJson(),
      'boxer': boxer.toJson(),
      'trainerUserId': trainerUserId,
      'trainerApprovalRequired': trainerApprovalRequired,
      'message': message,
      'recordUploadUrl': recordUploadUrl,
      'rejectionReason': rejectionReason,
      'reviewedBy': reviewedBy,
      'reviewedAt': reviewedAt,
      'withdrawnAt': withdrawnAt,
      'withdrawalReason': withdrawalReason,
      'eventMatchId': eventMatchId,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'paymentId': paymentId,
      'paymentStatus': paymentStatus,
      if (event != null) 'event': event!.toJson(),
    };
  }
}

class RegistrationDivision {
  const RegistrationDivision({
    required this.boxingLevel,
    required this.gender,
    required this.age,
    required this.ageGroup,
    required this.weightClass,
    required this.weightKg,
    required this.weightUnit,
  });

  final String boxingLevel;
  final String gender;
  final int age;
  final String ageGroup;
  final String weightClass;
  final double weightKg;
  final String weightUnit;

  String get boxingLevelLabel {
    return _labelFromCode(boxingLevel);
  }

  String get genderLabel {
    return _labelFromCode(gender);
  }

  factory RegistrationDivision.fromJson(Map<String, dynamic> json) {
    return RegistrationDivision(
      boxingLevel: _stringValue(json['boxingLevel']).toUpperCase(),
      gender: _stringValue(json['gender']).toUpperCase(),
      age: _intValue(json['age']),
      ageGroup: _stringValue(json['ageGroup']).toUpperCase(),
      weightClass: _stringValue(json['weightClass']),
      weightKg: _doubleValue(json['weightKg']) ?? 0,
      weightUnit: _stringValue(
        json['weightUnit'],
        fallback: 'KG',
      ).toUpperCase(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'boxingLevel': boxingLevel,
      'gender': gender,
      'age': age,
      'ageGroup': ageGroup,
      'weightClass': weightClass,
      'weightKg': weightKg,
      'weightUnit': weightUnit,
    };
  }
}

class RegistrationBoxerSnapshot {
  const RegistrationBoxerSnapshot({
    required this.userId,
    required this.fullName,
    required this.ringName,
    required this.profilePhotoUrl,
    required this.gym,
    required this.city,
    required this.state,
    required this.country,
    required this.boxingLevel,
    required this.gender,
    required this.age,
    required this.weightClass,
    required this.weightKg,
    required this.stance,
    required this.record,
  });

  final String userId;
  final String fullName;
  final String ringName;
  final String profilePhotoUrl;
  final String gym;

  final String city;
  final String state;
  final String country;

  final String boxingLevel;
  final String gender;
  final int age;
  final String weightClass;
  final double weightKg;
  final String stance;

  final RegistrationBoxerRecord record;

  String get displayName {
    if (ringName.isNotEmpty) {
      return ringName;
    }

    return fullName.isEmpty ? 'Boxer' : fullName;
  }

  String get location {
    return <String>[
      city,
      state,
      country,
    ].where((value) => value.isNotEmpty).join(', ');
  }

  String get initials {
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) {
      return 'BR';
    }

    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }

    return '${parts.first.substring(0, 1)}'
            '${parts.last.substring(0, 1)}'
        .toUpperCase();
  }

  factory RegistrationBoxerSnapshot.fromJson(Map<String, dynamic> json) {
    return RegistrationBoxerSnapshot(
      userId: _stringValue(json['userId']),
      fullName: _stringValue(json['fullName']),
      ringName: _stringValue(json['ringName']),
      profilePhotoUrl: _stringValue(json['profilePhotoUrl']),
      gym: _stringValue(json['gym']),
      city: _stringValue(json['city']),
      state: _stringValue(json['state']),
      country: _stringValue(json['country']),
      boxingLevel: _stringValue(json['boxingLevel']).toUpperCase(),
      gender: _stringValue(json['gender']).toUpperCase(),
      age: _intValue(json['age']),
      weightClass: _stringValue(json['weightClass']),
      weightKg: _doubleValue(json['weightKg']) ?? 0,
      stance: _stringValue(json['stance']),
      record: RegistrationBoxerRecord.fromJson(_mapValue(json['record'])),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'userId': userId,
      'fullName': fullName,
      'ringName': ringName,
      'profilePhotoUrl': profilePhotoUrl,
      'gym': gym,
      'city': city,
      'state': state,
      'country': country,
      'boxingLevel': boxingLevel,
      'gender': gender,
      'age': age,
      'weightClass': weightClass,
      'weightKg': weightKg,
      'stance': stance,
      'record': record.toJson(),
    };
  }
}

class RegistrationBoxerRecord {
  const RegistrationBoxerRecord({
    required this.wins,
    required this.losses,
    required this.draws,
    required this.totalFights,
  });

  final int wins;
  final int losses;
  final int draws;
  final int totalFights;

  String get formatted {
    return '$wins-$losses-$draws';
  }

  factory RegistrationBoxerRecord.fromJson(Map<String, dynamic> json) {
    final wins = _intValue(json['wins']);

    final losses = _intValue(json['losses']);

    final draws = _intValue(json['draws']);

    return RegistrationBoxerRecord(
      wins: wins,
      losses: losses,
      draws: draws,
      totalFights: _intValue(
        json['totalFights'],
        fallback: wins + losses + draws,
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'wins': wins,
      'losses': losses,
      'draws': draws,
      'totalFights': totalFights,
    };
  }
}

class GuardianDetails {
  const GuardianDetails({
    required this.fullName,
    required this.relationship,
    required this.phone,
    required this.email,
    required this.consentAccepted,
    this.consentedAt,
  });

  final String fullName;
  final String relationship;
  final String phone;
  final String email;
  final bool consentAccepted;
  final String? consentedAt;

  factory GuardianDetails.fromJson(Map<String, dynamic> json) {
    return GuardianDetails(
      fullName: _stringValue(json['fullName']),
      relationship: _stringValue(json['relationship']),
      phone: _stringValue(json['phone']),
      email: _stringValue(json['email']),
      consentAccepted: _boolValue(json['consentAccepted'], fallback: false),
      consentedAt: _nullableStringValue(json['consentedAt']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'fullName': fullName,
    'relationship': relationship,
    'phone': phone,
    'email': email,
    'consentAccepted': consentAccepted,
    'consentedAt': consentedAt,
  };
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
