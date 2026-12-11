class BrioNotification {
  const BrioNotification({
    required this.notificationKey,
    required this.type,
    required this.title,
    required this.body,
    required this.isRead,
    required this.createdAt,
    this.entityType,
    this.entityId,
    this.route,
    this.actorUserId,
    this.actorName,
    this.titleEs,
    this.bodyEs,
    this.data = const {},
  });

  final String notificationKey;
  final String type;
  final String title;
  final String body;
  final bool isRead;
  final DateTime? createdAt;
  final String? entityType;
  final String? entityId;
  final String? route;

  /// Who did it (follow, like, message, sparring request).
  final String? actorUserId;
  final String? actorName;

  /// GT-UAT-005: Spanish text sent by the server (null for older alerts).
  final String? titleEs;
  final String? bodyEs;

  /// Ids of the related records (eventId, registrationId, submissionId...).
  final Map<String, String> data;

  String dataId(String key) => (data[key] ?? '').trim();

  factory BrioNotification.fromJson(Map<String, dynamic> json) =>
      BrioNotification(
        notificationKey: '${json['notificationKey'] ?? ''}',
        type: '${json['type'] ?? ''}',
        title: '${json['title'] ?? ''}',
        body: '${json['body'] ?? ''}',
        isRead: json['isRead'] == true,
        createdAt: DateTime.tryParse('${json['createdAt'] ?? ''}'),
        entityType: json['entityType']?.toString(),
        entityId: json['entityId']?.toString(),
        route: json['route']?.toString(),
        actorUserId: json['actorUserId']?.toString(),
        actorName: json['actorName']?.toString(),
        titleEs: _nonEmpty(json['titleEs']),
        bodyEs: _nonEmpty(json['bodyEs']),
        data: json['data'] is Map
            ? {
                for (final e in (json['data'] as Map).entries)
                  '${e.key}': '${e.value ?? ''}',
              }
            : const {},
      );

  static String? _nonEmpty(Object? value) {
    final v = value?.toString().trim() ?? '';
    return v.isEmpty ? null : v;
  }
}
