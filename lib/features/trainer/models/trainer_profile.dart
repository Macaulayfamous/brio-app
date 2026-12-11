class TrainerProfile {
  const TrainerProfile({
    required this.userId,
    required this.email,
    required this.role,
    required this.profileType,
    required this.fullName,
    required this.gym,
    required this.city,
    required this.state,
    required this.country,
    required this.yearsExperience,
    required this.bio,
    required this.phoneNumber,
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

  final String fullName;
  final String gym;

  final String city;
  final String state;
  final String country;

  final int yearsExperience;

  final String bio;
  final String phoneNumber;
  final String profilePhotoUrl;

  final String verificationStatus;

  final bool isActive;

  final String createdAt;
  final String updatedAt;

  String get displayName {
    if (fullName.trim().isNotEmpty) {
      return fullName.trim();
    }

    return 'Trainer';
  }

  String get initials {
    final words = displayName
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();

    if (words.isEmpty) {
      return 'TR';
    }

    if (words.length == 1) {
      final word = words.first;

      if (word.length == 1) {
        return word.toUpperCase();
      }

      return word.substring(0, 2).toUpperCase();
    }

    return (words.first.substring(0, 1) + words.last.substring(0, 1))
        .toUpperCase();
  }

  String get location {
    return <String>[
      city,
      state,
      country,
    ].where((value) => value.trim().isNotEmpty).join(', ');
  }

  bool get isVerified {
    return verificationStatus.trim().toUpperCase() == 'VERIFIED';
  }

  factory TrainerProfile.fromJson(Map<String, dynamic> json) {
    return TrainerProfile(
      userId: _readString(json['userId']),

      email: _readString(json['email']),

      role: _readString(json['role'], fallback: 'TRAINER'),

      profileType: _readString(json['profileType'], fallback: 'TRAINER'),

      fullName: _readString(json['fullName']),

      gym: _readString(json['gym']),

      city: _readString(json['city']),

      state: _readString(json['state']),

      country: _readString(json['country'], fallback: 'Mexico'),

      yearsExperience: _readInt(json['yearsExperience']),

      bio: _readString(json['bio']),

      phoneNumber: _readString(json['phoneNumber']),

      profilePhotoUrl: _readString(json['profilePhotoUrl']),

      verificationStatus: _readString(
        json['verificationStatus'],
        fallback: 'UNVERIFIED',
      ),

      isActive: _readBool(json['isActive'], fallback: true),

      createdAt: _readString(json['createdAt']),

      updatedAt: _readString(json['updatedAt']),
    );
  }

  TrainerProfile copyWith({
    String? userId,
    String? email,
    String? role,
    String? profileType,
    String? fullName,
    String? gym,
    String? city,
    String? state,
    String? country,
    int? yearsExperience,
    String? bio,
    String? phoneNumber,
    String? profilePhotoUrl,
    String? verificationStatus,
    bool? isActive,
    String? createdAt,
    String? updatedAt,
  }) {
    return TrainerProfile(
      userId: userId ?? this.userId,

      email: email ?? this.email,

      role: role ?? this.role,

      profileType: profileType ?? this.profileType,

      fullName: fullName ?? this.fullName,

      gym: gym ?? this.gym,

      city: city ?? this.city,

      state: state ?? this.state,

      country: country ?? this.country,

      yearsExperience: yearsExperience ?? this.yearsExperience,

      bio: bio ?? this.bio,

      phoneNumber: phoneNumber ?? this.phoneNumber,

      profilePhotoUrl: profilePhotoUrl ?? this.profilePhotoUrl,

      verificationStatus: verificationStatus ?? this.verificationStatus,

      isActive: isActive ?? this.isActive,

      createdAt: createdAt ?? this.createdAt,

      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toCreateJson() {
    return <String, dynamic>{
      'fullName': fullName.trim(),
      'gym': gym.trim(),
      'city': city.trim(),
      'state': state.trim(),
      'country': country.trim(),
      'yearsExperience': yearsExperience,
      'bio': bio.trim(),
      'phoneNumber': phoneNumber.trim(),
      'profilePhotoUrl': profilePhotoUrl.trim(),
    };
  }

  static String _readString(dynamic value, {String fallback = ''}) {
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }

    if (value != null) {
      final converted = value.toString().trim();

      if (converted.isNotEmpty) {
        return converted;
      }
    }

    return fallback;
  }

  static int _readInt(dynamic value) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static bool _readBool(dynamic value, {required bool fallback}) {
    if (value is bool) {
      return value;
    }

    if (value is String) {
      final normalized = value.trim().toLowerCase();

      if (normalized == 'true') {
        return true;
      }

      if (normalized == 'false') {
        return false;
      }
    }

    return fallback;
  }
}
