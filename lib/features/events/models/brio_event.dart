import '../../../core/localization/app_locale.dart';

class BrioEvent {
  const BrioEvent({
    required this.eventId,
    required this.organizerUserId,
    required this.organizer,
    required this.eventName,
    required this.description,
    required this.eventType,
    required this.status,
    required this.schedule,
    required this.location,
    required this.promotion,
    required this.divisions,
    required this.registration,
    required this.timer,
    required this.ringConfiguration,
    required this.statistics,
    required this.createdAt,
    required this.updatedAt,
    required this.publishedVersion,
    required this.changeHistory,
    this.publishedAt,
    this.cancelledAt,
    this.completedAt,
    this.draftStep = 0,
    this.draftComplete = true,
    this.draftExpiresAt,
  });

  final String eventId;
  final String organizerUserId;
  final EventOrganizerSnapshot organizer;

  final String eventName;
  final String description;
  final String eventType;
  final String status;

  final EventSchedule schedule;
  final EventLocation location;
  final EventPromotion promotion;
  final EventDivisions divisions;
  final EventRegistrationSettings registration;
  final EventTimerSettings timer;
  final EventRingConfiguration ringConfiguration;
  final EventStatistics statistics;

  final String? publishedAt;
  final String? cancelledAt;
  final String? completedAt;

  final String createdAt;
  final String updatedAt;
  final int publishedVersion;
  final List<EventChangeRecord> changeHistory;

  /// PR-UAT-V4-001: unfinished drafts resume at [draftStep]; finished ones
  /// can be published. Drafts are deleted 60 days after creation.
  final int draftStep;
  final bool draftComplete;
  final String? draftExpiresAt;

  bool get isUnfinishedDraft => isDraft && !draftComplete;

  /// When the draft cleanup removes this draft (local time).
  DateTime? get draftDeletesOn {
    final explicit = DateTime.tryParse(draftExpiresAt ?? '');
    if (explicit != null) return explicit.toLocal();
    final created = DateTime.tryParse(createdAt);
    return created?.add(const Duration(days: 60)).toLocal();
  }

  bool get isDraft {
    return status.toUpperCase() == 'DRAFT';
  }

  bool get isPublished {
    return status.toUpperCase() == 'PUBLISHED';
  }

  bool get isInProgress {
    return status.toUpperCase() == 'IN_PROGRESS';
  }

  bool get isCompleted {
    return status.toUpperCase() == 'COMPLETED';
  }

  bool get isCancelled {
    return status.toUpperCase() == 'CANCELLED';
  }

  bool get canRegister {
    return isPublished && registration.isOpen;
  }

  String get displayLocation {
    if (location.locationName.isNotEmpty) {
      return location.locationName;
    }

    return location.formattedLocation;
  }

  String get eventTypeLabel {
    return _labelFromCode(eventType);
  }

  String get statusLabel {
    return _labelFromCode(status);
  }

  factory BrioEvent.fromJson(Map<String, dynamic> json) {
    return BrioEvent(
      eventId: _stringValue(json['eventId']),
      organizerUserId: _stringValue(json['organizerUserId']),
      organizer: EventOrganizerSnapshot.fromJson(_mapValue(json['organizer'])),
      eventName: _stringValue(
        json['eventName'] ?? json['name'] ?? json['title'],
      ),
      description: _stringValue(json['description']),
      eventType: _stringValue(
        json['eventType'],
        fallback: 'SPARRING',
      ).toUpperCase(),
      status: _stringValue(json['status'], fallback: 'DRAFT').toUpperCase(),
      schedule: EventSchedule.fromJson(_mapValue(json['schedule'])),
      location: EventLocation.fromJson(_mapValue(json['location'])),
      promotion: EventPromotion.fromJson(_mapValue(json['promotion'])),
      divisions: EventDivisions.fromJson(_mapValue(json['divisions'])),
      registration: EventRegistrationSettings.fromJson(
        _mapValue(json['registration']),
      ),
      timer: EventTimerSettings.fromJson(_mapValue(json['timer'])),
      ringConfiguration: EventRingConfiguration.fromJson(
        _mapValue(json['ringConfiguration']),
      ),
      statistics: EventStatistics.fromJson(_mapValue(json['statistics'])),
      publishedAt: _nullableStringValue(json['publishedAt']),
      cancelledAt: _nullableStringValue(json['cancelledAt']),
      completedAt: _nullableStringValue(json['completedAt']),
      draftStep: _intValue(json['draftStep'], fallback: 0),
      draftComplete: json['draftComplete'] != false,
      draftExpiresAt: _nullableStringValue(json['draftExpiresAt']),
      createdAt: _stringValue(json['createdAt']),
      updatedAt: _stringValue(json['updatedAt']),
      publishedVersion: _intValue(json['publishedVersion'], fallback: 1),
      changeHistory:
          (json['changeHistory'] is List
                  ? json['changeHistory'] as List
                  : const <dynamic>[])
              .whereType<Map>()
              .map(
                (item) =>
                    EventChangeRecord.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'eventId': eventId,
      'organizerUserId': organizerUserId,
      'organizer': organizer.toJson(),
      'eventName': eventName,
      'description': description,
      'eventType': eventType,
      'status': status,
      'schedule': schedule.toJson(),
      'location': location.toJson(),
      'promotion': promotion.toJson(),
      'divisions': divisions.toJson(),
      'registration': registration.toJson(),
      'timer': timer.toJson(),
      'ringConfiguration': ringConfiguration.toJson(),
      'statistics': statistics.toJson(),
      'publishedAt': publishedAt,
      'cancelledAt': cancelledAt,
      'completedAt': completedAt,
      'draftStep': draftStep,
      'draftComplete': draftComplete,
      'draftExpiresAt': draftExpiresAt,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'publishedVersion': publishedVersion,
      'changeHistory': changeHistory.map((item) => item.toJson()).toList(),
    };
  }
}

class EventChangeRecord {
  const EventChangeRecord({
    required this.changeId,
    required this.version,
    required this.changedAt,
    required this.changedBy,
    required this.fields,
  });

  final String changeId;
  final int version;
  final String changedAt;
  final String changedBy;
  final List<String> fields;

  factory EventChangeRecord.fromJson(Map<String, dynamic> json) {
    final rawFields = json['fields'];
    return EventChangeRecord(
      changeId: _stringValue(json['changeId']),
      version: _intValue(json['version'], fallback: 1),
      changedAt: _stringValue(json['changedAt']),
      changedBy: _stringValue(json['changedBy']),
      fields: rawFields is List
          ? rawFields
                .whereType<Map>()
                .map((item) => _stringValue(item['field']))
                .where((field) => field.isNotEmpty)
                .toList()
          : const <String>[],
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'changeId': changeId,
    'version': version,
    'changedAt': changedAt,
    'changedBy': changedBy,
    'fields': fields,
  };
}

class EventOrganizerSnapshot {
  const EventOrganizerSnapshot({
    required this.userId,
    required this.displayName,
    required this.profilePhotoUrl,
    required this.verificationStatus,
    this.role = '',
  });

  final String userId;
  final String displayName;
  final String profilePhotoUrl;
  final String verificationStatus;

  /// BR-UAT-V9-003: ORGANIZER, TRAINER or BOXER (which profile to open).
  final String role;

  bool get isVerified {
    return verificationStatus.toUpperCase() == 'VERIFIED';
  }

  factory EventOrganizerSnapshot.fromJson(Map<String, dynamic> json) {
    return EventOrganizerSnapshot(
      userId: _stringValue(json['userId']),
      displayName: _stringValue(json['displayName'], fallback: 'Organizer'),
      profilePhotoUrl: _stringValue(json['profilePhotoUrl']),
      verificationStatus: _stringValue(
        json['verificationStatus'],
        fallback: 'UNVERIFIED',
      ).toUpperCase(),
      role: _stringValue(json['role']).toUpperCase(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'userId': userId,
      'displayName': displayName,
      'profilePhotoUrl': profilePhotoUrl,
      'verificationStatus': verificationStatus,
      if (role.isNotEmpty) 'role': role,
    };
  }
}

class EventSchedule {
  const EventSchedule({
    required this.eventDate,
    required this.startTime,
    required this.endTime,
    required this.timezone,
  });

  final String eventDate;
  final String startTime;
  final String endTime;
  final String timezone;

  bool get isComplete {
    return eventDate.isNotEmpty && startTime.isNotEmpty;
  }

  factory EventSchedule.fromJson(Map<String, dynamic> json) {
    return EventSchedule(
      eventDate: _stringValue(json['eventDate']),
      startTime: _stringValue(json['startTime']),
      endTime: _stringValue(json['endTime']),
      timezone: _stringValue(json['timezone'], fallback: 'UTC'),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'eventDate': eventDate.isEmpty ? null : eventDate,
      'startTime': startTime.isEmpty ? null : startTime,
      'endTime': endTime.isEmpty ? null : endTime,
      'timezone': timezone,
    };
  }
}

class EventLocation {
  const EventLocation({
    required this.locationName,
    required this.fullAddress,
    required this.city,
    required this.state,
    required this.country,
    this.latitude,
    this.longitude,
  });

  final String locationName;
  final String fullAddress;
  final String city;
  final String state;
  final String country;

  final double? latitude;
  final double? longitude;

  String get formattedLocation {
    return <String>[
      city,
      state,
      country,
    ].where((value) => value.trim().isNotEmpty).join(', ');
  }

  factory EventLocation.fromJson(Map<String, dynamic> json) {
    return EventLocation(
      locationName: _stringValue(json['locationName']),
      fullAddress: _stringValue(json['fullAddress']),
      city: _stringValue(json['city']),
      state: _stringValue(json['state']),
      country: _stringValue(json['country']),
      latitude: _doubleValue(json['latitude']),
      longitude: _doubleValue(json['longitude']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'locationName': locationName,
      'fullAddress': fullAddress,
      'city': city,
      'state': state,
      'country': country,
      'latitude': latitude,
      'longitude': longitude,
    };
  }
}

class EventPromotion {
  const EventPromotion({
    required this.visibility,
    required this.radiusKilometers,
    required this.nearbyCities,
    required this.customRegions,
  });

  final String visibility;
  final int radiusKilometers;
  final List<String> nearbyCities;
  final List<String> customRegions;

  String get visibilityLabel {
    return _labelFromCode(visibility);
  }

  factory EventPromotion.fromJson(Map<String, dynamic> json) {
    return EventPromotion(
      visibility: _stringValue(
        json['visibility'],
        fallback: 'CITY',
      ).toUpperCase(),
      radiusKilometers: _intValue(json['radiusKilometers'], fallback: 50),
      nearbyCities: _stringList(json['nearbyCities']),
      customRegions: _stringList(json['customRegions']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'visibility': visibility,
      'radiusKilometers': radiusKilometers,
      'nearbyCities': nearbyCities,
      'customRegions': customRegions,
    };
  }
}

class EventDivisions {
  const EventDivisions({
    required this.boxingLevel,
    required this.ageGroups,
    required this.minimumAge,
    required this.maximumAge,
    required this.weightClasses,
    required this.gender,
    required this.maxParticipantsPerDivision,
    required this.weightUnit,
  });

  final String boxingLevel;
  final List<String> ageGroups;
  final int minimumAge;
  final int maximumAge;
  final List<String> weightClasses;
  final String gender;
  final int maxParticipantsPerDivision;
  final String weightUnit;

  String get boxingLevelLabel {
    return _labelFromCode(boxingLevel);
  }

  String get genderLabel {
    return _labelFromCode(gender);
  }

  factory EventDivisions.fromJson(Map<String, dynamic> json) {
    return EventDivisions(
      boxingLevel: _stringValue(
        json['boxingLevel'],
        fallback: 'AMATEUR',
      ).toUpperCase(),
      ageGroups: _stringList(json['ageGroups'], uppercase: true),
      minimumAge: _intValue(json['minimumAge'], fallback: 8),
      maximumAge: _intValue(json['maximumAge'], fallback: 60),
      weightClasses: _stringList(json['weightClasses']),
      gender: _stringValue(json['gender'], fallback: 'BOTH').toUpperCase(),
      maxParticipantsPerDivision: _intValue(
        json['maxParticipantsPerDivision'],
        fallback: 16,
      ),
      weightUnit: _stringValue(
        json['weightUnit'],
        fallback: 'KG',
      ).toUpperCase(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'boxingLevel': boxingLevel,
      'ageGroups': ageGroups,
      'minimumAge': minimumAge,
      'maximumAge': maximumAge,
      'weightClasses': weightClasses,
      'gender': gender,
      'maxParticipantsPerDivision': maxParticipantsPerDivision,
      'weightUnit': weightUnit,
    };
  }
}

class EventRegistrationSettings {
  const EventRegistrationSettings({
    required this.deadlineDate,
    required this.deadlineTime,
    required this.requireApproval,
    required this.requireRecordUpload,
    required this.registrationFee,
    required this.paymentType,
    required this.currency,
    required this.isOpen,
  });

  final String deadlineDate;
  final String deadlineTime;
  final bool requireApproval;
  final bool requireRecordUpload;
  final double registrationFee;
  final String paymentType;
  final String currency;
  final bool isOpen;

  bool get isFree {
    return paymentType == 'FREE' || registrationFee <= 0;
  }

  bool get isPaid => !isFree;

  String get formattedFee {
    if (isFree) {
      return tr('Free', 'Gratis');
    }

    return '$currency '
        '${registrationFee.toStringAsFixed(2)}';
  }

  factory EventRegistrationSettings.fromJson(Map<String, dynamic> json) {
    return EventRegistrationSettings(
      deadlineDate: _stringValue(json['deadlineDate']),
      deadlineTime: _stringValue(json['deadlineTime']),
      requireApproval: _boolValue(json['requireApproval'], fallback: true),
      requireRecordUpload: _boolValue(
        json['requireRecordUpload'],
        fallback: false,
      ),
      registrationFee: _doubleValue(json['registrationFee']) ?? 0,
      paymentType: _stringValue(
        json['paymentType'],
        fallback: (_doubleValue(json['registrationFee']) ?? 0) > 0
            ? 'PAID'
            : 'FREE',
      ).toUpperCase(),
      currency: _stringValue(json['currency'], fallback: 'MXN').toUpperCase(),
      isOpen: _boolValue(json['isOpen'], fallback: false),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'deadlineDate': deadlineDate.isEmpty ? null : deadlineDate,
      'deadlineTime': deadlineTime.isEmpty ? null : deadlineTime,
      'requireApproval': requireApproval,
      'requireRecordUpload': requireRecordUpload,
      'registrationFee': registrationFee,
      'paymentType': paymentType,
      'currency': currency,
      'isOpen': isOpen,
    };
  }
}

class EventTimerSettings {
  const EventTimerSettings({
    required this.numberOfRounds,
    required this.roundDurationSeconds,
    required this.restDurationSeconds,
    required this.finalWarningEnabled,
    required this.finalWarningSeconds,
    required this.bellSound,
    required this.scope,
  });

  final int numberOfRounds;
  final int roundDurationSeconds;
  final int restDurationSeconds;
  final bool finalWarningEnabled;
  final int finalWarningSeconds;
  final String bellSound;
  final String scope;

  String get roundDurationLabel {
    return _durationLabel(roundDurationSeconds);
  }

  String get restDurationLabel {
    return _durationLabel(restDurationSeconds);
  }

  factory EventTimerSettings.fromJson(Map<String, dynamic> json) {
    return EventTimerSettings(
      numberOfRounds: _intValue(json['numberOfRounds'], fallback: 3),
      roundDurationSeconds: _intValue(
        json['roundDurationSeconds'],
        fallback: 180,
      ),
      restDurationSeconds: _intValue(json['restDurationSeconds'], fallback: 60),
      finalWarningEnabled: _boolValue(
        json['finalWarningEnabled'],
        fallback: true,
      ),
      finalWarningSeconds: _intValue(json['finalWarningSeconds'], fallback: 10),
      bellSound: _stringValue(
        json['bellSound'],
        fallback: 'CLASSIC_BOXING_BELL',
      ).toUpperCase(),
      scope: _stringValue(
        json['scope'],
        fallback: 'ENTIRE_EVENT',
      ).toUpperCase(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'numberOfRounds': numberOfRounds,
      'roundDurationSeconds': roundDurationSeconds,
      'restDurationSeconds': restDurationSeconds,
      'finalWarningEnabled': finalWarningEnabled,
      'finalWarningSeconds': finalWarningSeconds,
      'bellSound': bellSound,
      'scope': scope,
    };
  }
}

class EventRingConfiguration {
  const EventRingConfiguration({
    required this.numberOfRings,
    required this.ringNames,
  });

  final int numberOfRings;
  final List<String> ringNames;

  factory EventRingConfiguration.fromJson(Map<String, dynamic> json) {
    return EventRingConfiguration(
      numberOfRings: _intValue(json['numberOfRings'], fallback: 1),
      ringNames: _stringList(json['ringNames']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'numberOfRings': numberOfRings,
      'ringNames': ringNames,
    };
  }
}

class EventStatistics {
  const EventStatistics({
    required this.registrationCount,
    required this.approvedFighterCount,
    required this.suggestedMatchCount,
    required this.confirmedMatchCount,
    required this.completedMatchCount,
  });

  final int registrationCount;
  final int approvedFighterCount;
  final int suggestedMatchCount;
  final int confirmedMatchCount;
  final int completedMatchCount;

  factory EventStatistics.fromJson(Map<String, dynamic> json) {
    return EventStatistics(
      registrationCount: _intValue(json['registrationCount']),
      approvedFighterCount: _intValue(json['approvedFighterCount']),
      suggestedMatchCount: _intValue(json['suggestedMatchCount']),
      confirmedMatchCount: _intValue(json['confirmedMatchCount']),
      completedMatchCount: _intValue(json['completedMatchCount']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'registrationCount': registrationCount,
      'approvedFighterCount': approvedFighterCount,
      'suggestedMatchCount': suggestedMatchCount,
      'confirmedMatchCount': confirmedMatchCount,
      'completedMatchCount': completedMatchCount,
    };
  }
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

List<String> _stringList(dynamic value, {bool uppercase = false}) {
  if (value is! List) {
    return const <String>[];
  }

  return value
      .map((item) => item.toString().trim())
      .where((item) => item.isNotEmpty)
      .map((item) => uppercase ? item.toUpperCase() : item)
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
