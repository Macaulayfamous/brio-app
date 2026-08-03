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

  bool get isPending => status.toUpperCase() == 'PENDING';

  bool get isAccepted => status.toUpperCase() == 'ACCEPTED';

  bool get isDeclined => status.toUpperCase() == 'DECLINED';

  factory TrainerRelationship.fromJson(
    Map<String, dynamic> json,
  ) {
    return TrainerRelationship(
      relationshipId: _stringValue(
        json['relationshipId'],
      ),
      boxerUserId: _stringValue(
        json['boxerUserId'],
      ),
      trainerUserId: _stringValue(
        json['trainerUserId'],
      ),
      requestedBy: _stringValue(
        json['requestedBy'],
        fallback: 'BOXER',
      ),
      status: _stringValue(
        json['status'],
        fallback: 'PENDING',
      ).toUpperCase(),
      boxer: BoxerRelationshipSnapshot.fromJson(
        _mapValue(json['boxer']),
      ),
      trainer: TrainerRelationshipSnapshot.fromJson(
        _mapValue(json['trainer']),
      ),
      createdAt: _stringValue(
        json['createdAt'],
      ),
      updatedAt: _stringValue(
        json['updatedAt'],
      ),
      respondedAt: _nullableStringValue(
        json['respondedAt'],
      ),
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

  factory TrainerRelationshipSnapshot.fromJson(
    Map<String, dynamic> json,
  ) {
    return TrainerRelationshipSnapshot(
      userId: _stringValue(json['userId']),
      fullName: _stringValue(json['fullName']),
      gym: _stringValue(json['gym']),
      city: _stringValue(json['city']),
      state: _stringValue(json['state']),
      country: _stringValue(json['country']),
      yearsExperience: _intValue(
        json['yearsExperience'],
      ),
      profilePhotoUrl: _stringValue(
        json['profilePhotoUrl'],
      ),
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

  factory BoxerRelationshipSnapshot.fromJson(
    Map<String, dynamic> json,
  ) {
    return BoxerRelationshipSnapshot(
      userId: _stringValue(json['userId']),
      fullName: _stringValue(json['fullName']),
      ringName: _stringValue(json['ringName']),
      boxingLevel: _stringValue(
        json['boxingLevel'],
      ),
      weightClass: _stringValue(
        json['weightClass'],
      ),
      gym: _stringValue(json['gym']),
      city: _stringValue(json['city']),
      state: _stringValue(json['state']),
      country: _stringValue(json['country']),
      profilePhotoUrl: _stringValue(
        json['profilePhotoUrl'],
      ),
    );
  }
}

class TrainerRelationshipsResponse {
  const TrainerRelationshipsResponse({
    required this.incomingRequests,
    required this.outgoingRequests,
    required this.acceptedRelationships,
    required this.declinedRelationships,
    required this.relationships,
  });

  final List<TrainerRelationship> incomingRequests;
  final List<TrainerRelationship> outgoingRequests;
  final List<TrainerRelationship> acceptedRelationships;
  final List<TrainerRelationship> declinedRelationships;
  final List<TrainerRelationship> relationships;

  factory TrainerRelationshipsResponse.fromJson(
    Map<String, dynamic> json,
  ) {
    return TrainerRelationshipsResponse(
      incomingRequests: _relationshipList(
        json['incomingRequests'],
      ),
      outgoingRequests: _relationshipList(
        json['outgoingRequests'],
      ),
      acceptedRelationships: _relationshipList(
        json['acceptedRelationships'],
      ),
      declinedRelationships: _relationshipList(
        json['declinedRelationships'],
      ),
      relationships: _relationshipList(
        json['relationships'],
      ),
    );
  }
}

List<TrainerRelationship> _relationshipList(
  dynamic value,
) {
  if (value is! List) {
    return const <TrainerRelationship>[];
  }

  return value
      .whereType<Map>()
      .map(
        (item) => TrainerRelationship.fromJson(
          Map<String, dynamic>.from(item),
        ),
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

String _stringValue(
  dynamic value, {
  String fallback = '',
}) {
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

  return int.tryParse(
        value?.toString().trim() ?? '',
      ) ??
      0;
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