class EventDocument {
  const EventDocument({
    required this.documentId,
    required this.title,
    required this.instructions,
    required this.required,
    required this.category,
    this.downloadUrl,
  });
  final String documentId;
  final String title;
  final String instructions;
  final bool required;
  final String category;
  final String? downloadUrl;
  factory EventDocument.fromJson(Map<String, dynamic> json) => EventDocument(
    documentId: '${json['documentId'] ?? ''}',
    title: '${json['title'] ?? ''}',
    instructions: '${json['instructions'] ?? ''}',
    required: json['required'] == true,
    category: '${json['category'] ?? 'GENERAL'}',
    downloadUrl: json['downloadUrl']?.toString(),
  );
}

class RegistrationDocument {
  const RegistrationDocument({
    required this.submissionId,
    required this.eventDocumentId,
    required this.status,
    this.reviewReason,
    this.downloadUrl,
    this.fileName,
    this.contentType,
  });
  final String submissionId;
  final String? fileName;
  final String? contentType;
  final String eventDocumentId;
  final String status;
  final String? reviewReason;
  final String? downloadUrl;

  /// Only these can still be approved or rejected (PR-UAT-V4-002).
  bool get isAwaitingReview =>
      status == 'PENDING_REVIEW' || status == 'RESUBMISSION_REQUIRED';
  factory RegistrationDocument.fromJson(Map<String, dynamic> json) =>
      RegistrationDocument(
        submissionId: '${json['submissionId'] ?? ''}',
        eventDocumentId: '${json['eventDocumentId'] ?? ''}',
        status: '${json['status'] ?? 'PENDING_REVIEW'}',
        reviewReason: json['reviewReason']?.toString(),
        downloadUrl: json['downloadUrl']?.toString(),
        fileName: json['fileName']?.toString(),
        contentType: json['contentType']?.toString(),
      );
}
