class BoxerProfile {
  const BoxerProfile({
    required this.userId,
    required this.fullName,
    required this.email,
    required this.role,
    required this.weightClass,
    required this.experienceLevel,
    required this.stance,
    required this.location,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.knockouts,
    required this.isAvailable,
    required this.createdAt,
    required this.updatedAt,
    this.profileImageUrl,
    this.bio,
    this.gender,
    this.dateOfBirth,
    this.heightCm,
    this.weightKg,
    this.boxerType,
  });

  final String userId;
  final String fullName;
  final String email;
  final String role;

  final String weightClass;
  final String experienceLevel;
  final String stance;
  final String location;

  final int wins;
  final int losses;
  final int draws;
  final int knockouts;

  final bool isAvailable;

  final String? profileImageUrl;
  final String? bio;
  final String? gender;
  final String? dateOfBirth;
  final double? heightCm;
  final double? weightKg;
  final String? boxerType;

  final String createdAt;
  final String updatedAt;

  int get totalFights {
    return wins + losses + draws;
  }

  String get displayName {
    if (fullName.trim().isNotEmpty) {
      return fullName.trim();
    }

    if (email.trim().isNotEmpty) {
      return email.split('@').first;
    }

    return 'Boxer';
  }

  String get formattedRecord {
    return '$wins-$losses-$draws';
  }

  String get initials {
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) {
      return 'B';
    }

    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }

    return '${parts.first.substring(0, 1)}'
            '${parts.last.substring(0, 1)}'
        .toUpperCase();
  }

  factory BoxerProfile.fromJson(
    Map<String, dynamic> json,
  ) {
    final amateurRecord = _readMap(
      json['amateurRecord'],
    );

    final professionalRecord = _readMap(
      json['professionalRecord'],
    );

    final boxingLevel = _readString(
      json['boxingLevel'] ??
          json['experienceLevel'] ??
          json['experience'],
      fallback: 'Not set',
    );

    final normalizedLevel =
        boxingLevel.trim().toLowerCase();

    final selectedRecord =
        normalizedLevel.contains('professional')
            ? professionalRecord
            : amateurRecord;

    final city = _readString(json['city']);
    final state = _readString(json['state']);
    final country = _readString(json['country']);

    final fullLocation = <String>[
      city,
      state,
      country,
    ].where((value) => value.isNotEmpty).join(', ');

    return BoxerProfile(
      userId: _readString(
        json['userId'] ??
            json['id'] ??
            json['sub'],
      ),
      fullName: _readString(
        json['fullName'] ??
            json['name'] ??
            json['displayName'],
      ),
      email: _readString(
        json['email'],
      ),
      role: _readString(
        json['role'],
        fallback: 'boxer',
      ),
      profileImageUrl: _readNullableString(
        json['profilePhotoUrl'] ??
            json['profileImageUrl'] ??
            json['photoUrl'] ??
            json['imageUrl'] ??
            json['avatarUrl'],
      ),
      bio: _readNullableString(
        json['bio'] ?? json['about'],
      ),
      gender: _readNullableString(
        json['gender'],
      ),
      dateOfBirth: _readNullableString(
        json['dateOfBirth'] ??
            json['dob'] ??
            json['birthDate'],
      ),
      weightClass: _readString(
        json['weightClass'],
        fallback: 'Not set',
      ),
      weightKg: _readNullableDouble(
        json['weightKg'] ??
            json['weight'] ??
            json['currentWeight'],
      ),
      heightCm: _readNullableDouble(
        json['heightCm'],
      ),
      stance: _readString(
        json['stance'],
        fallback: 'Not set',
      ),
      experienceLevel: boxingLevel,
      boxerType: _readNullableString(
        json['boxerType'] ??
            json['competitionLevel'] ??
            json['category'] ??
            json['ageDivision'],
      ),
      location: fullLocation.isNotEmpty
          ? fullLocation
          : _readString(
              json['location'],
              fallback: 'Location not set',
            ),
      wins: _readInt(
        selectedRecord['wins'] ??
            json['wins'],
      ),
      losses: _readInt(
        selectedRecord['losses'] ??
            json['losses'],
      ),
      draws: _readInt(
        selectedRecord['draws'] ??
            json['draws'],
      ),
      knockouts: _readInt(
        selectedRecord['kos'] ??
            selectedRecord['knockouts'] ??
            json['knockouts'] ??
            json['kos'] ??
            json['ko'],
      ),
      isAvailable: _readBool(
        json['isAvailable'] ??
            json['availableForMatches'] ??
            json['availability'] ??
            json['isActive'],
        fallback: true,
      ),
      createdAt: _readString(
        json['createdAt'],
      ),
      updatedAt: _readString(
        json['updatedAt'],
      ),
    );
  }

  static Map<String, dynamic> _readMap(
    dynamic value,
  ) {
    if (value is Map<String, dynamic>) {
      return value;
    }

    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }

    return <String, dynamic>{};
  }

  static String _readString(
    dynamic value, {
    String fallback = '',
  }) {
    if (value is String &&
        value.trim().isNotEmpty) {
      return value.trim();
    }

    if (value != null) {
      final converted =
          value.toString().trim();

      if (converted.isNotEmpty) {
        return converted;
      }
    }

    return fallback;
  }

  static String? _readNullableString(
    dynamic value,
  ) {
    final parsed = _readString(value);

    if (parsed.isEmpty) {
      return null;
    }

    return parsed;
  }

  static int _readInt(
    dynamic value, {
    int fallback = 0,
  }) {
    if (value is int) {
      return value;
    }

    if (value is double) {
      return value.round();
    }

    if (value is num) {
      return value.round();
    }

    if (value is String) {
      return int.tryParse(
            value.trim(),
          ) ??
          fallback;
    }

    return fallback;
  }

  static double? _readNullableDouble(
    dynamic value,
  ) {
    if (value is double) {
      return value;
    }

    if (value is int) {
      return value.toDouble();
    }

    if (value is num) {
      return value.toDouble();
    }

    if (value is String) {
      return double.tryParse(
        value.trim(),
      );
    }

    return null;
  }

  static bool _readBool(
    dynamic value, {
    required bool fallback,
  }) {
    if (value is bool) {
      return value;
    }

    if (value is num) {
      return value != 0;
    }

    if (value is String) {
      final normalized =
          value.trim().toLowerCase();

      if (normalized == 'true' ||
          normalized == 'yes' ||
          normalized == 'available' ||
          normalized == 'active') {
        return true;
      }

      if (normalized == 'false' ||
          normalized == 'no' ||
          normalized == 'unavailable' ||
          normalized == 'inactive') {
        return false;
      }
    }

    return fallback;
  }
}