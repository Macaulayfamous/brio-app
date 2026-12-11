import '../social/models/social_post.dart' show TeamAffiliation;

/// Public boxing details shown on the unified profile (no private data).
class BoxingRecord {
  const BoxingRecord({
    this.wins = 0,
    this.losses = 0,
    this.draws = 0,
    this.kos = 0,
  });

  final int wins, losses, draws, kos;

  int get fights => wins + losses + draws;
  bool get isEmpty => fights == 0;
  String get wld => '$wins–$losses–$draws';

  factory BoxingRecord.fromJson(Object? raw) {
    final j = raw is Map ? raw : const {};
    int n(Object? v) => (v is num) ? v.toInt() : int.tryParse('$v') ?? 0;
    return BoxingRecord(
      wins: n(j['wins']),
      losses: n(j['losses']),
      draws: n(j['draws']),
      kos: n(j['kos']),
    );
  }
}

class BoxingDetails {
  const BoxingDetails({
    required this.userId,
    this.weightClass,
    this.weightValue,
    this.weightUnit,
    this.weightText,
    this.height,
    this.stance,
    this.boxingLevel,
    this.ageDivision,
    this.gym,
    this.trainer,
    this.ringName,
    this.city,
    this.state,
    this.country,
    this.record = const BoxingRecord(),
    this.amateurRecord,
    this.professionalRecord,
    this.sparringEnabled = false,
    this.sparringPrice,
    this.sparringCurrency,
    this.sparringRounds,
    this.belts = const [],
    this.affiliation,
  });

  /// GT-UAT-008: accepted trainer/gym (links to the trainer's profile).
  final TeamAffiliation? affiliation;

  final String userId;
  final String? weightClass,
      weightUnit,
      weightText,
      height,
      stance,
      boxingLevel;
  final String? ageDivision, gym, trainer, ringName, city, state, country;
  final double? weightValue;
  final BoxingRecord record;
  final BoxingRecord? amateurRecord, professionalRecord;
  final bool sparringEnabled;
  final double? sparringPrice;
  final String? sparringCurrency;
  final int? sparringRounds;

  /// Belts the boxer uploaded (Trophies tab), never mixed into Gallery.
  final List<BoxerBelt> belts;

  /// "85 KG" / "187.4 LB", or the legacy saved text.
  String? get weightLabel {
    final v = weightValue;
    if (v != null && weightUnit != null) {
      final s = v == v.roundToDouble()
          ? v.toStringAsFixed(0)
          : v.toStringAsFixed(1);
      return '$s $weightUnit';
    }
    return (weightText ?? '').trim().isEmpty ? null : weightText;
  }

  String? get location {
    final parts = [
      city,
      state,
      country,
    ].whereType<String>().map((e) => e.trim()).where((e) => e.isNotEmpty);
    return parts.isEmpty ? null : parts.join(', ');
  }

  String? get priceLabel {
    final p = sparringPrice;
    if (!sparringEnabled || p == null) return null;
    final s = p == p.roundToDouble()
        ? p.toStringAsFixed(0)
        : p.toStringAsFixed(2);
    return '\$$s ${sparringCurrency ?? 'MXN'}';
  }

  /// Fields that help matchmaking but are still empty.
  List<String> get missingForMatching => [
    if (weightLabel == null) 'weight',
    if ((height ?? '').isEmpty) 'height',
    if ((stance ?? '').isEmpty) 'stance',
    if ((weightClass ?? '').isEmpty) 'weightClass',
  ];

  static String? _s(Object? v) {
    final t = v?.toString().trim() ?? '';
    return t.isEmpty || t == 'null' ? null : t;
  }

  factory BoxingDetails.fromJson(Map<String, dynamic> j) {
    final sp = j['paidSparring'] is Map
        ? Map<String, dynamic>.from(j['paidSparring'] as Map)
        : const <String, dynamic>{};
    return BoxingDetails(
      userId: '${j['userId'] ?? ''}',
      weightClass: _s(j['weightClass']),
      weightValue: (j['weightValue'] as num?)?.toDouble(),
      weightUnit: _s(j['weightUnit']),
      weightText: _s(j['weightText']),
      height: _s(j['height']),
      stance: _s(j['stance']),
      boxingLevel: _s(j['boxingLevel']),
      ageDivision: _s(j['ageDivision']),
      gym: _s(j['gym']),
      trainer: _s(j['trainer']),
      affiliation: TeamAffiliation.maybe(j['affiliation']),
      ringName: _s(j['ringName']),
      city: _s(j['city']),
      state: _s(j['state']),
      country: _s(j['country']),
      record: BoxingRecord.fromJson(j['record']),
      amateurRecord: j['amateurRecord'] is Map
          ? BoxingRecord.fromJson(j['amateurRecord'])
          : null,
      professionalRecord: j['professionalRecord'] is Map
          ? BoxingRecord.fromJson(j['professionalRecord'])
          : null,
      sparringEnabled: sp['enabled'] == true,
      sparringPrice: (sp['price'] as num?)?.toDouble(),
      sparringCurrency: _s(sp['currency']),
      sparringRounds: (sp['roundsIncluded'] as num?)?.toInt(),
      belts: j['belts'] is List
          ? (j['belts'] as List)
                .whereType<Map>()
                .map((e) => BoxerBelt.fromJson(Map<String, dynamic>.from(e)))
                .where((b) => b.imageKey.isNotEmpty)
                .toList()
          : const [],
    );
  }
}

/// One belt in the boxer's Trophies (UAT V2-005): a photo plus optional
/// title, organization and year.
class BoxerBelt {
  const BoxerBelt({
    required this.id,
    required this.imageKey,
    this.imageUrl,
    this.title,
    this.organization,
    this.year,
  });

  final String id, imageKey;
  final String? imageUrl, title, organization, year;

  BoxerBelt copyWith({String? title, String? organization, String? year}) =>
      BoxerBelt(
        id: id,
        imageKey: imageKey,
        imageUrl: imageUrl,
        title: title,
        organization: organization,
        year: year,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'imageKey': imageKey,
    'title': title ?? '',
    'organization': organization ?? '',
    'year': year ?? '',
  };

  factory BoxerBelt.fromJson(Map<String, dynamic> j) {
    String? s(Object? v) {
      final t = v?.toString().trim() ?? '';
      return t.isEmpty || t == 'null' ? null : t;
    }

    return BoxerBelt(
      id: s(j['id']) ?? '',
      imageKey: s(j['imageKey']) ?? '',
      imageUrl: s(j['imageUrl']),
      title: s(j['title']),
      organization: s(j['organization']),
      year: s(j['year']),
    );
  }
}

/// One completed fight from the event-match history.
class FightResult {
  const FightResult({
    required this.result,
    this.method,
    this.round,
    this.opponentName,
    this.opponentUserId,
    this.eventName,
    this.date,
    this.rounds,
  });

  final String result; // WIN / LOSS / DRAW / NO_CONTEST
  final String? method, opponentName, opponentUserId, eventName;
  final int? round, rounds;
  final DateTime? date;

  factory FightResult.fromJson(Map<String, dynamic> j) {
    final opp = j['opponent'] is Map
        ? Map<String, dynamic>.from(j['opponent'] as Map)
        : const <String, dynamic>{};
    final ev = j['event'] is Map
        ? Map<String, dynamic>.from(j['event'] as Map)
        : const <String, dynamic>{};
    String? s(Object? v) {
      final t = v?.toString().trim() ?? '';
      return t.isEmpty ? null : t;
    }

    return FightResult(
      result: (s(j['result']) ?? '').toUpperCase(),
      method: s(j['method']),
      round: (j['resultRound'] as num?)?.toInt(),
      rounds: (j['numberOfRounds'] as num?)?.toInt(),
      opponentName: s(opp['fullName'] ?? opp['displayName'] ?? opp['name']),
      opponentUserId: s(opp['boxerUserId'] ?? opp['userId']),
      eventName: s(ev['eventName']),
      date: DateTime.tryParse('${j['completedAt'] ?? ''}'),
    );
  }
}

/// A comment in someone's Activity tab.
class ActivityItem {
  const ActivityItem({
    required this.text,
    required this.postId,
    required this.postText,
    required this.postAuthorName,
    required this.postAuthorId,
    this.createdAt,
  });

  final String text, postId, postText, postAuthorName, postAuthorId;
  final DateTime? createdAt;

  factory ActivityItem.fromJson(Map<String, dynamic> j) {
    final post = j['post'] is Map
        ? Map<String, dynamic>.from(j['post'] as Map)
        : const <String, dynamic>{};
    final author = post['author'] is Map
        ? Map<String, dynamic>.from(post['author'] as Map)
        : const <String, dynamic>{};
    return ActivityItem(
      text: '${j['text'] ?? ''}',
      postId: '${post['postId'] ?? ''}',
      postText: '${post['text'] ?? ''}',
      postAuthorName: '${author['displayName'] ?? ''}',
      postAuthorId: '${author['userId'] ?? ''}',
      createdAt: DateTime.tryParse('${j['createdAt'] ?? ''}'),
    );
  }
}

class EngagementStats {
  const EngagementStats({
    this.likesReceived = 0,
    this.postCount = 0,
    this.profileViews = 0,
  });
  final int likesReceived, postCount, profileViews;

  factory EngagementStats.fromJson(Object? raw) {
    final j = raw is Map ? raw : const {};
    int n(Object? v) => (v is num) ? v.toInt() : 0;
    return EngagementStats(
      likesReceived: n(j['likesReceived']),
      postCount: n(j['postCount']),
      profileViews: n(j['profileViews']),
    );
  }
}
