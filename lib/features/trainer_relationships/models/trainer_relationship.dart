class TrainerRelationship {
  const TrainerRelationship({
    required this.relationshipId,
    required this.boxerUserId,
    required this.trainerUserId,
    required this.requestedBy,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    required this.boxer,
    required this.trainer,
    this.respondedAt,
    this.cancelledBy,
    this.cancelledAt,
    this.cancellationReason,
    this.disconnectedBy,
    this.disconnectedByRole,
    this.disconnectedAt,
    this.disconnectionReason,
  });

  final String relationshipId;

  final String boxerUserId;
  final String trainerUserId;

  final String requestedBy;
  final String status;

  final BoxerRelationshipSnapshot boxer;

  final TrainerRelationshipSnapshot trainer;

  final String createdAt;
  final String updatedAt;

  final String? respondedAt;

  final String? cancelledBy;
  final String? cancelledAt;
  final String? cancellationReason;

  final String? disconnectedBy;
  final String? disconnectedByRole;
  final String? disconnectedAt;
  final String? disconnectionReason;

  bool get isPending {
    return status.toUpperCase() == 'PENDING';
  }

  bool get isAccepted {
    return status.toUpperCase() == 'ACCEPTED';
  }

  bool get isDeclined {
    return status.toUpperCase() == 'DECLINED';
  }

  bool get isCancelled {
    return status.toUpperCase() == 'CANCELLED';
  }

  bool get isDisconnected {
    return status.toUpperCase() == 'DISCONNECTED';
  }

  bool get isPrevious {
    return isDeclined || isCancelled || isDisconnected;
  }

  factory TrainerRelationship.fromJson(Map<String, dynamic> json) {
    return TrainerRelationship(
      relationshipId: _stringValue(json['relationshipId']),

      boxerUserId: _stringValue(json['boxerUserId']),

      trainerUserId: _stringValue(json['trainerUserId']),

      requestedBy: _stringValue(json['requestedBy'], fallback: 'BOXER'),

      status: _stringValue(json['status'], fallback: 'PENDING').toUpperCase(),

      boxer: BoxerRelationshipSnapshot.fromJson(_mapValue(json['boxer'])),

      trainer: TrainerRelationshipSnapshot.fromJson(_mapValue(json['trainer'])),

      createdAt: _stringValue(json['createdAt']),

      updatedAt: _stringValue(json['updatedAt']),

      respondedAt: _nullableStringValue(json['respondedAt']),

      cancelledBy: _nullableStringValue(json['cancelledBy']),

      cancelledAt: _nullableStringValue(json['cancelledAt']),

      cancellationReason: _nullableStringValue(json['cancellationReason']),

      disconnectedBy: _nullableStringValue(json['disconnectedBy']),

      disconnectedByRole: _nullableStringValue(json['disconnectedByRole']),

      disconnectedAt: _nullableStringValue(json['disconnectedAt']),

      disconnectionReason: _nullableStringValue(json['disconnectionReason']),
    );
  }
}

class TrainerRelationshipSnapshot {
  const TrainerRelationshipSnapshot({
    required this.userId,
    required this.fullName,
    required this.gym,
    required this.city,
    required this.state,
    required this.country,
    required this.yearsExperience,
    required this.profilePhotoUrl,
    required this.verificationStatus,
  });

  final String userId;
  final String fullName;
  final String gym;

  final String city;
  final String state;
  final String country;

  final int yearsExperience;

  final String profilePhotoUrl;

  final String verificationStatus;

  String get displayName {
    return fullName.isEmpty ? 'Trainer' : fullName;
  }

  String get initials {
    return _initialsFromName(displayName);
  }

  String get location {
    return <String>[
      city,
      state,
      country,
    ].where((value) => value.isNotEmpty).join(', ');
  }

  bool get isVerified {
    return verificationStatus.toUpperCase() == 'VERIFIED';
  }

  factory TrainerRelationshipSnapshot.fromJson(Map<String, dynamic> json) {
    return TrainerRelationshipSnapshot(
      userId: _stringValue(json['userId']),

      fullName: _stringValue(json['fullName']),

      gym: _stringValue(json['gym']),

      city: _stringValue(json['city']),

      state: _stringValue(json['state']),

      country: _stringValue(json['country']),

      yearsExperience: _intValue(json['yearsExperience']),

      profilePhotoUrl: _stringValue(json['profilePhotoUrl']),

      verificationStatus: _stringValue(
        json['verificationStatus'],
        fallback: 'UNVERIFIED',
      ),
    );
  }
}

class BoxerRelationshipSnapshot {
  const BoxerRelationshipSnapshot({
    required this.userId,
    required this.fullName,
    required this.ringName,
    required this.boxingLevel,
    required this.weightClass,
    required this.gym,
    required this.city,
    required this.state,
    required this.country,
    required this.profilePhotoUrl,
  });

  final String userId;
  final String fullName;
  final String ringName;

  final String boxingLevel;
  final String weightClass;

  final String gym;

  final String city;
  final String state;
  final String country;

  final String profilePhotoUrl;

  String get displayName {
    if (ringName.isNotEmpty) {
      return ringName;
    }

    return fullName.isEmpty ? 'Boxer' : fullName;
  }

  String get initials {
    return _initialsFromName(displayName);
  }

  String get location {
    return <String>[
      city,
      state,
      country,
    ].where((value) => value.isNotEmpty).join(', ');
  }

  factory BoxerRelationshipSnapshot.fromJson(Map<String, dynamic> json) {
    return BoxerRelationshipSnapshot(
      userId: _stringValue(json['userId']),

      fullName: _stringValue(json['fullName']),

      ringName: _stringValue(json['ringName']),

      boxingLevel: _stringValue(json['boxingLevel']),

      weightClass: _stringValue(json['weightClass']),

      gym: _stringValue(json['gym']),

      city: _stringValue(json['city']),

      state: _stringValue(json['state']),

      country: _stringValue(json['country']),

      profilePhotoUrl: _stringValue(json['profilePhotoUrl']),
    );
  }
}

class TrainerRelationshipsResponse {
  const TrainerRelationshipsResponse({
    required this.incomingRequests,
    required this.outgoingRequests,
    required this.acceptedRelationships,
    required this.declinedRelationships,
    required this.cancelledRelationships,
    required this.disconnectedRelationships,
    required this.relationships,
  });

  final List<TrainerRelationship> incomingRequests;

  final List<TrainerRelationship> outgoingRequests;

  final List<TrainerRelationship> acceptedRelationships;

  final List<TrainerRelationship> declinedRelationships;

  final List<TrainerRelationship> cancelledRelationships;

  final List<TrainerRelationship> disconnectedRelationships;

  final List<TrainerRelationship> relationships;

  List<TrainerRelationship> get previousRelationships {
    return <TrainerRelationship>[
      ...declinedRelationships,
      ...cancelledRelationships,
      ...disconnectedRelationships,
    ];
  }

  factory TrainerRelationshipsResponse.fromJson(Map<String, dynamic> json) {
    final allRelationships = _relationshipList(json['relationships']);

    final incomingRequests = _relationshipList(json['incomingRequests']);

    final outgoingRequests = _relationshipList(json['outgoingRequests']);

    final acceptedRelationships = _relationshipList(
      json['acceptedRelationships'],
    );

    final declinedRelationships = _relationshipList(
      json['declinedRelationships'],
    );

    final providedCancelled = _relationshipList(json['cancelledRelationships']);

    final providedDisconnected = _relationshipList(
      json['disconnectedRelationships'],
    );

    final cancelledRelationships = providedCancelled.isNotEmpty
        ? providedCancelled
        : allRelationships
              .where((relationship) => relationship.isCancelled)
              .toList();

    final disconnectedRelationships = providedDisconnected.isNotEmpty
        ? providedDisconnected
        : allRelationships
              .where((relationship) => relationship.isDisconnected)
              .toList();

    return TrainerRelationshipsResponse(
      incomingRequests: incomingRequests,

      outgoingRequests: outgoingRequests,

      acceptedRelationships: acceptedRelationships,

      declinedRelationships: declinedRelationships,

      cancelledRelationships: cancelledRelationships,

      disconnectedRelationships: disconnectedRelationships,

      relationships: allRelationships,
    );
  }
}

List<TrainerRelationship> _relationshipList(dynamic value) {
  if (value is! List) {
    return const <TrainerRelationship>[];
  }

  return value
      .whereType<Map>()
      .map(
        (item) => TrainerRelationship.fromJson(Map<String, dynamic>.from(item)),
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

int _intValue(dynamic value) {
  if (value is int) {
    return value;
  }

  if (value is num) {
    return value.round();
  }

  return int.tryParse(value?.toString().trim() ?? '') ?? 0;
}

String _initialsFromName(String name) {
  final parts = name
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
