class OrganizerProfile {
  const OrganizerProfile({
    required this.userId,
    required this.email,
    required this.role,
    required this.profileType,
    required this.organizationName,
    required this.representativeName,
    required this.organizationType,
    required this.phoneNumber,
    required this.website,
    required this.bio,
    required this.city,
    required this.state,
    required this.country,
    required this.yearsExperience,
    required this.profilePhotoUrl,
    required this.verificationStatus,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  final String userId;
  final String email;
  final String role;
  final String profileType;

  final String organizationName;
  final String representativeName;
  final String organizationType;
  final String phoneNumber;
  final String website;
  final String bio;

  final String city;
  final String state;
  final String country;

  final int yearsExperience;
  final String profilePhotoUrl;
  final String verificationStatus;
  final bool isActive;

  final String createdAt;
  final String updatedAt;

  String get displayName {
    if (organizationName.isNotEmpty) {
      return organizationName;
    }

    if (representativeName.isNotEmpty) {
      return representativeName;
    }

    return 'Organizer';
  }

  String get location {
    return <String>[
      city,
      state,
      country,
    ].where((value) => value.trim().isNotEmpty).join(', ');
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

  String get organizationTypeLabel {
    return organizationType
        .toLowerCase()
        .split('_')
        .where((part) => part.isNotEmpty)
        .map((part) {
          return '${part.substring(0, 1).toUpperCase()}'
              '${part.substring(1)}';
        })
        .join(' ');
  }

  bool get isVerified {
    return verificationStatus.toUpperCase() == 'VERIFIED';
  }

  factory OrganizerProfile.fromJson(Map<String, dynamic> json) {
    return OrganizerProfile(
      userId: _stringValue(json['userId']),
      email: _stringValue(json['email']),
      role: _stringValue(json['role'], fallback: 'ORGANIZER').toUpperCase(),
      profileType: _stringValue(
        json['profileType'],
        fallback: 'ORGANIZER',
      ).toUpperCase(),
      organizationName: _stringValue(json['organizationName']),
      representativeName: _stringValue(json['representativeName']),
      organizationType: _stringValue(
        json['organizationType'],
        fallback: 'OTHER',
      ).toUpperCase(),
      phoneNumber: _stringValue(json['phoneNumber']),
      website: _stringValue(json['website']),
      bio: _stringValue(json['bio']),
      city: _stringValue(json['city']),
      state: _stringValue(json['state']),
      country: _stringValue(json['country']),
      yearsExperience: _intValue(json['yearsExperience']),
      profilePhotoUrl: _stringValue(json['profilePhotoUrl']),
      verificationStatus: _stringValue(
        json['verificationStatus'],
        fallback: 'UNVERIFIED',
      ).toUpperCase(),
      isActive: _boolValue(json['isActive'], fallback: true),
      createdAt: _stringValue(json['createdAt']),
      updatedAt: _stringValue(json['updatedAt']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'userId': userId,
      'email': email,
      'role': role,
      'profileType': profileType,
      'organizationName': organizationName,
      'representativeName': representativeName,
      'organizationType': organizationType,
      'phoneNumber': phoneNumber,
      'website': website,
      'bio': bio,
      'city': city,
      'state': state,
      'country': country,
      'yearsExperience': yearsExperience,
      'profilePhotoUrl': profilePhotoUrl,
      'verificationStatus': verificationStatus,
      'isActive': isActive,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }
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
    return value.round();
  }

  return int.tryParse(value?.toString().trim() ?? '') ?? 0;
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
