class Achievement {
  const Achievement({
    required this.achievementId,
    required this.eventId,
    required this.fighterUserId,
    required this.fighterName,
    required this.type,
    required this.officialTitle,
    required this.issuingOrganization,
    required this.certifyingOrganization,
    required this.dateWon,
    required this.verificationStatus,
    required this.issuingRole,
    required this.issuedAt,
    this.status = 'ACTIVE',
    this.eventMatchId,
    this.competitionWeight,
    this.competitionWeightUnit = 'KG',
    this.division,
    this.opponentName,
    this.notes,
    this.mediaAssets = const <AchievementMediaAsset>[],
  });

  final String achievementId;
  final String eventId;
  final String? eventMatchId;
  final String fighterUserId;
  final String fighterName;
  final String type;
  final String officialTitle;
  final String issuingOrganization;
  final String certifyingOrganization;
  final String dateWon;
  final double? competitionWeight;
  final String competitionWeightUnit;
  final String? division;
  final String? opponentName;
  final String? notes;
  final String verificationStatus;
  final String issuingRole;
  final String issuedAt;

  /// ACTIVE, or REVOKED by the event organizer (kept for audit).
  final String status;
  bool get isRevoked => status == 'REVOKED';
  final List<AchievementMediaAsset> mediaAssets;

  bool get isVerified => verificationStatus == 'BRIO_VERIFIED';

  String get typeLabel => _titleCase(type.replaceAll('_', ' '));

  AchievementMediaAsset? get realAwardPhoto {
    for (final asset in mediaAssets) {
      if (asset.isRealAwardPhoto && asset.url.isNotEmpty) {
        return asset;
      }
    }
    return null;
  }

  String get formattedDate {
    final parsed = DateTime.tryParse(dateWon)?.toLocal();
    if (parsed == null) return dateWon;

    return '${parsed.day.toString().padLeft(2, '0')}/'
        '${parsed.month.toString().padLeft(2, '0')}/${parsed.year}';
  }

  factory Achievement.fromJson(Map<String, dynamic> json) {
    final opponent = _map(json['opponent']);

    return Achievement(
      status: _text(json['status']).isEmpty ? 'ACTIVE' : _text(json['status']).toUpperCase(),
      achievementId: _text(json['achievementId']),
      eventId: _text(json['eventId']),
      eventMatchId: _nullableText(json['eventMatchId'] ?? json['boutId']),
      fighterUserId: _text(json['fighterUserId'] ?? json['fighterId']),
      fighterName: _text(json['fighterName'], fallback: 'Fighter'),
      type: _text(json['type'], fallback: 'OTHER').toUpperCase(),
      officialTitle: _text(json['officialTitle'] ?? json['title']),
      issuingOrganization: _text(json['issuingOrganization']),
      certifyingOrganization: _text(
        json['certifyingOrganization'],
        fallback: _text(json['issuingOrganization']),
      ),
      dateWon: _text(json['dateWon']),
      competitionWeight: _number(json['competitionWeight']),
      competitionWeightUnit: _text(
        json['competitionWeightUnit'],
        fallback: 'KG',
      ).toUpperCase(),
      division: _nullableText(json['division']),
      opponentName: _nullableText(opponent['name']),
      notes: _nullableText(json['notes']),
      verificationStatus: _text(
        json['verificationStatus'],
        fallback: 'BRIO_VERIFIED',
      ).toUpperCase(),
      issuingRole: _text(json['issuingRole']),
      issuedAt: _text(json['issuedAt'] ?? json['createdAt']),
      mediaAssets: _mediaAssets(json['mediaAssets']),
    );
  }
}

class AchievementMediaAsset {
  const AchievementMediaAsset({
    required this.url,
    this.assetId,
    this.type = 'IMAGE',
    this.assetType,
    this.objectKey,
    this.contentType,
    this.sizeBytes,
    this.label,
    this.uploadedBy,
    this.uploadedAt,
    this.mediaUrl,
    this.mediaUrlExpiresIn,
  });

  final String url;
  final String? assetId;
  final String type;
  final String? assetType;
  final String? objectKey;
  final String? contentType;
  final int? sizeBytes;
  final String? label;
  final String? uploadedBy;
  final String? uploadedAt;
  final String? mediaUrl;
  final int? mediaUrlExpiresIn;

  bool get isRealAwardPhoto => assetType == 'REAL_AWARD_PHOTO';

  factory AchievementMediaAsset.fromJson(Map<String, dynamic> json) {
    return AchievementMediaAsset(
      url: _text(json['url'] ?? json['mediaUrl']),
      assetId: _nullableText(json['assetId']),
      type: _text(json['type'], fallback: 'IMAGE').toUpperCase(),
      assetType: _nullableText(json['assetType'])?.toUpperCase(),
      objectKey: _nullableText(json['objectKey']),
      contentType: _nullableText(json['contentType']),
      sizeBytes: _int(json['sizeBytes']),
      label: _nullableText(json['label']),
      uploadedBy: _nullableText(json['uploadedBy']),
      uploadedAt: _nullableText(json['uploadedAt']),
      mediaUrl: _nullableText(json['mediaUrl']),
      mediaUrlExpiresIn: _int(json['mediaUrlExpiresIn']),
    );
  }
}

List<AchievementMediaAsset> _mediaAssets(Object? value) {
  if (value is! List) {
    return const <AchievementMediaAsset>[];
  }

  return value
      .whereType<Map>()
      .map(
        (item) =>
            AchievementMediaAsset.fromJson(Map<String, dynamic>.from(item)),
      )
      .where((asset) => asset.url.isNotEmpty)
      .toList(growable: false);
}

String _text(Object? value, {String fallback = ''}) {
  final text = (value ?? '').toString().trim();
  return text.isEmpty ? fallback : text;
}

String? _nullableText(Object? value) {
  final text = _text(value);
  return text.isEmpty ? null : text;
}

double? _number(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse(_text(value));
}

int? _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(_text(value));
}

Map<String, dynamic> _map(Object? value) {
  return value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
}

String _titleCase(String value) {
  return value
      .split(' ')
      .where((part) => part.isNotEmpty)
      .map(
        (part) =>
            '${part[0].toUpperCase()}'
            '${part.substring(1).toLowerCase()}',
      )
      .join(' ');
}
