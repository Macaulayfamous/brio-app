class GuardianCompliance {
  const GuardianCompliance({
    required this.status,
    required this.version,
    this.reviewReason,
    this.viewUrl,
  });

  final String status;
  final int version;
  final String? reviewReason;
  final String? viewUrl;

  bool get isApproved => status == 'APPROVED';
  bool get isPending => status == 'PENDING_REVIEW';

  factory GuardianCompliance.fromJson(Map<String, dynamic> json) {
    final submission = json['submission'];
    final source = submission is Map
        ? Map<String, dynamic>.from(submission)
        : <String, dynamic>{};
    return GuardianCompliance(
      status: (source['status'] ?? 'NOT_SUBMITTED').toString().toUpperCase(),
      version: source['version'] is num
          ? (source['version'] as num).round()
          : 0,
      reviewReason: source['reviewReason']?.toString(),
      viewUrl: source['viewUrl']?.toString(),
    );
  }
}
