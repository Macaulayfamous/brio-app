class SocialAuthor {
  const SocialAuthor({
    required this.userId,
    required this.displayName,
    required this.role,
    this.profileId,
    this.avatarUrl,
  });

  final String userId;
  final String displayName;
  final String role;
  final String? profileId;
  final String? avatarUrl;

  String get initials {
    final words = displayName.trim().split(RegExp(r'\s+'));
    if (words.isEmpty || words.first.isEmpty) return 'B';
    if (words.length == 1) return words.first[0].toUpperCase();
    return '${words.first[0]}${words.last[0]}'.toUpperCase();
  }

  factory SocialAuthor.fromJson(Map<String, dynamic> json) {
    return SocialAuthor(
      userId: _text(json['userId']),
      profileId: _nullableText(json['profileId']),
      displayName: _text(json['displayName'], fallback: 'BRIMX member'),
      role: _text(json['role'], fallback: 'Member'),
      avatarUrl: _nullableText(json['avatarUrl']),
    );
  }
}

class SocialProfile {
  const SocialProfile({
    required this.author,
    required this.followerCount,
    required this.followingCount,
    required this.postCount,
    required this.isSelf,
    required this.isFollowing,
    this.bio,
    this.location,
    this.weightClass,
    this.verified = false,
    this.coverUrl,
    this.affiliation,
  });

  final SocialAuthor author;
  final int followerCount;
  final int followingCount;
  final int postCount;
  final bool isSelf;
  final bool isFollowing;
  final String? bio;
  final String? location;
  final String? weightClass;
  final bool verified;

  /// UAT V3-005: the owner's header image; null shows the BRIO default.
  final String? coverUrl;

  /// GT-UAT-008: the boxer's accepted trainer and gym (null otherwise).
  final TeamAffiliation? affiliation;

  factory SocialProfile.fromJson(Map<String, dynamic> json) => SocialProfile(
    author: SocialAuthor.fromJson(json),
    followerCount: _integer(json['followerCount']),
    followingCount: _integer(json['followingCount']),
    postCount: _integer(json['postCount']),
    isSelf: json['isSelf'] == true,
    isFollowing: json['isFollowing'] == true,
    bio: _nullableText(json['bio']),
    location: _nullableText(json['location']),
    weightClass: _nullableText(json['weightClass']),
    verified: json['verified'] == true,
    coverUrl: _nullableText(json['coverUrl']),
    affiliation: TeamAffiliation.maybe(json['affiliation']),
  );
}

/// GT-UAT-008: an ACCEPTED trainer/gym relationship (never a pending one).
class TeamAffiliation {
  const TeamAffiliation({
    required this.trainerUserId,
    required this.trainerName,
    this.gymName,
    this.location,
  });

  final String trainerUserId;
  final String trainerName;
  final String? gymName;
  final String? location;

  static TeamAffiliation? maybe(Object? value) {
    if (value is! Map) return null;
    final id = _text(value['trainerUserId']);
    if (id.isEmpty) return null;
    return TeamAffiliation(
      trainerUserId: id,
      trainerName: _text(value['trainerName']),
      gymName: _nullableText(value['gymName']),
      location: _nullableText(value['location']),
    );
  }
}

class SocialAttachment {
  const SocialAttachment({
    required this.type,
    required this.id,
    required this.available,
    this.mediaType,
    this.contentType,
    this.mediaUrl,
  });

  final String type;
  final String id;
  final bool available;
  final String? mediaType;
  final String? contentType;
  final String? mediaUrl;

  bool get isVideo =>
      (contentType ?? '').startsWith('video/') ||
      (mediaType ?? '').toUpperCase() == 'VIDEO';

  factory SocialAttachment.fromJson(Map<String, dynamic> json) {
    return SocialAttachment(
      type: _text(json['type']),
      id: _text(json['id']),
      available: json['available'] != false,
      mediaType: _nullableText(json['mediaType']),
      contentType: _nullableText(json['contentType']),
      mediaUrl: _nullableText(json['mediaUrl']),
    );
  }
}

class SocialPost {
  const SocialPost({
    required this.postId,
    required this.author,
    required this.text,
    required this.attachments,
    required this.commentCount,
    required this.reactionCount,
    required this.reactedByViewer,
    required this.viewerReaction,
    required this.reactionSummary,
    required this.reshareCount,
    required this.createdAt,
    required this.canDelete,
    required this.canShareExternally,
    this.postType = 'POST',
    this.originalPost,
    this.eventId,
    this.event,
  });

  final String postId;
  final SocialAuthor author;
  final String text;
  final List<SocialAttachment> attachments;
  final int commentCount;
  final int reactionCount;
  final bool reactedByViewer;
  final String? viewerReaction;
  final Map<String, int> reactionSummary;
  final int reshareCount;
  final DateTime? createdAt;
  final bool canDelete;
  final bool canShareExternally;
  final String postType;
  final SocialPostPreview? originalPost;

  /// PR-UAT-V3-001: set on the automatic card for a published event.
  final String? eventId;
  final SocialEventCard? event;

  bool get isEvent => postType.toUpperCase() == 'EVENT' && event != null;

  factory SocialPost.fromJson(Map<String, dynamic> json) {
    final rawAuthor = json['author'];
    return SocialPost(
      postId: _text(json['postId']),
      author: rawAuthor is Map
          ? SocialAuthor.fromJson(Map<String, dynamic>.from(rawAuthor))
          : SocialAuthor(
              userId: _text(json['authorUserId']),
              displayName: 'BRIMX member',
              role: 'Member',
            ),
      text: _text(json['text']),
      attachments:
          (json['attachments'] is List ? json['attachments'] as List : const [])
              .whereType<Map>()
              .map(
                (item) =>
                    SocialAttachment.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList(),
      commentCount: _integer(json['commentCount']),
      reactionCount: _integer(json['reactionCount']),
      reactedByViewer: json['reactedByViewer'] == true,
      viewerReaction: _normalizedReaction(json['viewerReaction']),
      reactionSummary: _reactionSummary(json['reactionSummary']),
      reshareCount: _integer(json['reshareCount']),
      createdAt: DateTime.tryParse(_text(json['createdAt'])),
      canDelete: json['canDelete'] == true,
      canShareExternally: json['canShareExternally'] == true,
      postType: _text(json['postType'], fallback: 'POST'),
      originalPost: json['originalPost'] is Map
          ? SocialPostPreview.fromJson(
              Map<String, dynamic>.from(json['originalPost'] as Map),
            )
          : null,
      eventId: _nullableText(json['eventId']),
      event: json['event'] is Map
          ? SocialEventCard.fromJson(
              Map<String, dynamic>.from(json['event'] as Map),
            )
          : null,
    );
  }
}

/// What the feed shows for a published event (a snapshot kept in step with
/// the event by the server).
class SocialEventCard {
  const SocialEventCard({
    required this.eventId,
    required this.eventName,
    required this.status,
    this.eventType,
    this.description,
    this.eventDate,
    this.startTime,
    this.endTime,
    this.timezone,
    this.locationName,
    this.city,
    this.state,
    this.country,
    this.organizerName,
    this.registrationOpen = false,
    this.registrationFee = 0,
    this.currency,
    this.boxingLevel,
  });

  final String eventId;
  final String eventName;
  final String status;
  final String? eventType;
  final String? description;
  final String? eventDate;
  final String? startTime;
  final String? endTime;
  final String? timezone;
  final String? locationName;
  final String? city;
  final String? state;
  final String? country;
  final String? organizerName;
  final bool registrationOpen;
  final double registrationFee;
  final String? currency;
  final String? boxingLevel;

  bool get isCancelled => status == 'CANCELLED';
  bool get isCompleted => status == 'COMPLETED';
  bool get isLive => status == 'IN_PROGRESS' || status == 'LIVE';
  bool get isFree => registrationFee <= 0;

  String get place => [locationName, city, state]
      .whereType<String>()
      .where((part) => part.trim().isNotEmpty)
      .join(', ');

  factory SocialEventCard.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic> part(String key) => json[key] is Map
        ? Map<String, dynamic>.from(json[key] as Map)
        : const <String, dynamic>{};
    final schedule = part('schedule');
    final location = part('location');
    final organizer = part('organizer');
    final registration = part('registration');
    final fee = registration['registrationFee'];
    return SocialEventCard(
      eventId: _text(json['eventId']),
      eventName: _text(json['eventName'], fallback: 'Event'),
      status: _text(json['status']).toUpperCase(),
      eventType: _nullableText(json['eventType']),
      description: _nullableText(json['description']),
      eventDate: _nullableText(schedule['eventDate']),
      startTime: _nullableText(schedule['startTime']),
      endTime: _nullableText(schedule['endTime']),
      timezone: _nullableText(schedule['timezone']),
      locationName: _nullableText(location['locationName']),
      city: _nullableText(location['city']),
      state: _nullableText(location['state']),
      country: _nullableText(location['country']),
      organizerName: _nullableText(organizer['displayName']),
      registrationOpen: registration['isOpen'] == true,
      registrationFee: fee is num ? fee.toDouble() : double.tryParse('$fee') ?? 0,
      currency: _nullableText(registration['currency']),
      boxingLevel: _nullableText(json['boxingLevel']),
    );
  }
}

/// UAT V3-002: an award an event organizer issued to a boxer.
class SocialTrophy {
  const SocialTrophy({
    required this.achievementId,
    required this.eventId,
    required this.type,
    required this.title,
    this.eventName,
    this.issuingOrganization,
    this.division,
    this.dateWon,
    this.opponentName,
    this.imageUrl,
  });

  final String achievementId;
  final String eventId;
  final String type;
  final String title;
  final String? eventName;
  final String? issuingOrganization;
  final String? division;
  final DateTime? dateWon;
  final String? opponentName;
  final String? imageUrl;

  factory SocialTrophy.fromJson(Map<String, dynamic> json) => SocialTrophy(
    achievementId: _text(json['achievementId']),
    eventId: _text(json['eventId']),
    type: _text(json['type']).toUpperCase(),
    title: _text(json['title'], fallback: 'Award'),
    eventName: _nullableText(json['eventName']),
    issuingOrganization: _nullableText(json['issuingOrganization']),
    division: _nullableText(json['division']),
    dateWon: DateTime.tryParse(_text(json['dateWon'])),
    opponentName: _nullableText(json['opponentName']),
    imageUrl: _nullableText(json['imageUrl']),
  );
}

Map<String, int> _reactionSummary(dynamic value) {
  if (value is! Map) return const <String, int>{};
  return value.map(
    (key, count) => MapEntry('$key'.toUpperCase(), _integer(count)),
  )..removeWhere((_, count) => count <= 0);
}

class SocialComment {
  const SocialComment({
    required this.commentId,
    required this.authorUserId,
    required this.author,
    required this.parentCommentId,
    required this.text,
    required this.canDelete,
    required this.createdAt,
    required this.reactionCount,
    required this.viewerReaction,
    required this.reactionSummary,
  });

  final String commentId;
  final String authorUserId;
  final SocialAuthor author;
  final String? parentCommentId;
  final String text;
  final bool canDelete;
  final DateTime? createdAt;
  final int reactionCount;
  final String? viewerReaction;
  final Map<String, int> reactionSummary;

  factory SocialComment.fromJson(Map<String, dynamic> json) {
    final authorUserId = _text(json['authorUserId']);
    return SocialComment(
      commentId: _text(json['commentId']),
      authorUserId: authorUserId,
      author: json['author'] is Map
          ? SocialAuthor.fromJson(
              Map<String, dynamic>.from(json['author'] as Map),
            )
          : SocialAuthor(
              userId: authorUserId,
              displayName: 'BRIMX member',
              role: 'Member',
            ),
      parentCommentId: _text(json['parentCommentId']).isEmpty
          ? null
          : _text(json['parentCommentId']),
      text: _text(json['text']),
      canDelete: json['canDelete'] == true,
      createdAt: DateTime.tryParse(_text(json['createdAt'])),
      reactionCount: _integer(json['reactionCount']),
      viewerReaction: _normalizedReaction(json['viewerReaction']),
      reactionSummary: _reactionSummary(json['reactionSummary']),
    );
  }

  SocialComment copyWith({
    int? reactionCount,
    String? viewerReaction,
    bool clearViewerReaction = false,
    Map<String, int>? reactionSummary,
  }) => SocialComment(
    commentId: commentId,
    authorUserId: authorUserId,
    author: author,
    parentCommentId: parentCommentId,
    text: text,
    canDelete: canDelete,
    createdAt: createdAt,
    reactionCount: reactionCount ?? this.reactionCount,
    viewerReaction: clearViewerReaction
        ? null
        : (viewerReaction ?? this.viewerReaction),
    reactionSummary: reactionSummary ?? this.reactionSummary,
  );
}

class SocialPostPreview {
  const SocialPostPreview({
    required this.postId,
    required this.author,
    required this.text,
    required this.attachments,
    this.createdAt,
  });
  final String postId;
  final SocialAuthor author;
  final String text;
  final List<SocialAttachment> attachments;
  final DateTime? createdAt;

  factory SocialPostPreview.fromJson(
    Map<String, dynamic> json,
  ) => SocialPostPreview(
    postId: _text(json['postId']),
    author: SocialAuthor.fromJson(
      Map<String, dynamic>.from(json['author'] as Map? ?? const {}),
    ),
    text: _text(json['text']),
    attachments:
        (json['attachments'] is List ? json['attachments'] as List : const [])
            .whereType<Map>()
            .map(
              (item) =>
                  SocialAttachment.fromJson(Map<String, dynamic>.from(item)),
            )
            .toList(),
    createdAt: DateTime.tryParse(_text(json['createdAt'])),
  );
}

class SocialReactionPerson {
  const SocialReactionPerson({
    required this.account,
    required this.reactionType,
    required this.createdAt,
  });
  final SocialAuthor account;
  final String reactionType;
  final DateTime? createdAt;

  factory SocialReactionPerson.fromJson(Map<String, dynamic> json) =>
      SocialReactionPerson(
        account: SocialAuthor.fromJson(
          Map<String, dynamic>.from(json['account'] as Map? ?? const {}),
        ),
        reactionType: _normalizedReaction(json['reactionType']) ?? 'LIKE',
        createdAt: DateTime.tryParse(_text(json['createdAt'])),
      );
}

String _text(dynamic value, {String fallback = ''}) {
  final result = value?.toString().trim() ?? '';
  return result.isEmpty ? fallback : result;
}

String? _nullableText(dynamic value) {
  final result = _text(value);
  return result.isEmpty ? null : result;
}

int _integer(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

String? _normalizedReaction(dynamic value) {
  final type = _text(value).toUpperCase();
  if (type.isEmpty) return null;
  if (type == 'BRIO') return 'LIKE';
  const allowed = {'LIKE', 'LOVE', 'CARE', 'HAHA', 'WOW', 'SAD', 'ANGRY'};
  return allowed.contains(type) ? type : null;
}
