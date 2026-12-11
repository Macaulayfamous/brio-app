enum SafetyTargetType { post, comment, profile, message }

enum SafetyReason {
  harassment,
  spam,
  hate,
  violence,
  impersonation,
  sexualContent,
  minorSafety,
  scam,
  other,
}

extension SafetyWireName on Enum {
  String get wireName => name
      .replaceAllMapped(RegExp(r'([A-Z])'), (match) => '_${match.group(1)}')
      .toUpperCase();
}

class SafetyReport {
  const SafetyReport({
    required this.reportId,
    required this.targetType,
    required this.targetId,
    required this.reasonCode,
    required this.status,
    required this.createdAt,
    this.details,
    this.targetOwnerUserId,
  });

  final String reportId;
  final String targetType;
  final String targetId;
  final String reasonCode;
  final String status;
  final String createdAt;
  final String? details;
  final String? targetOwnerUserId;

  factory SafetyReport.fromJson(Map<String, dynamic> json) => SafetyReport(
    reportId: '${json['reportId'] ?? ''}',
    targetType: '${json['targetType'] ?? ''}',
    targetId: '${json['targetId'] ?? ''}',
    reasonCode: '${json['reasonCode'] ?? ''}',
    status: '${json['status'] ?? ''}',
    createdAt: '${json['createdAt'] ?? ''}',
    details: json['details']?.toString(),
    targetOwnerUserId: json['targetOwnerUserId']?.toString(),
  );
}
