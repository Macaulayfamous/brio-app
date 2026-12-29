import '../../../core/localization/app_locale.dart';

/// BR-UAT-V6-004: an event registration that asks the boxer's confirmed
/// trainer for approval. The promoter decides separately; the overall
/// status comes from both decisions (computed on the server).
class TrainerRegistrationApproval {
  const TrainerRegistrationApproval({
    required this.registrationId,
    required this.eventId,
    required this.boxerUserId,
    required this.status,
    required this.promoterDecision,
    required this.promoterRejectionReason,
    required this.trainerDecision,
    required this.trainerRejectionReason,
    required this.canDecide,
    required this.submittedAt,
    required this.message,
    required this.isMinor,
    required this.ageGroup,
    required this.boxerName,
    required this.boxerPhotoUrl,
    required this.boxerGym,
    required this.boxingLevel,
    required this.weightClass,
    required this.weightKg,
    required this.eventName,
    required this.eventType,
    required this.eventDate,
    required this.startTime,
    required this.location,
    required this.organizerName,
    this.organizerUserId = '',
    this.documentsStatus = 'NOT_REQUIRED',
    this.documentsReviewStatus,
    this.paymentStatus,
  });

  // BR-UAT-V7-002: links to the organizer profile.
  final String organizerUserId;
  // BR-UAT-V7-005: documentation and payment, next to the decisions.
  final String documentsStatus;
  final String? documentsReviewStatus;
  final String? paymentStatus;

  final String registrationId;
  final String eventId;
  final String boxerUserId;
  final String status;
  final String promoterDecision;
  final String promoterRejectionReason;
  final String trainerDecision;
  final String trainerRejectionReason;
  final bool canDecide;
  final String submittedAt;
  final String message;
  final bool isMinor;
  final String ageGroup;
  final String boxerName;
  final String boxerPhotoUrl;
  final String boxerGym;
  final String boxingLevel;
  final String weightClass;
  final double? weightKg;
  final String eventName;
  final String eventType;
  final String eventDate;
  final String startTime;
  final String location;
  final String organizerName;

  String get boxerInitials {
    final parts = boxerName
        .split(' ')
        .where((p) => p.trim().isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    return parts.isEmpty ? 'B' : parts;
  }

  String get category {
    return <String>[
      _pretty(boxingLevel),
      weightClass.replaceAll('_', ' '),
      if (weightKg != null && weightKg! > 0)
        '${weightKg!.toStringAsFixed(weightKg! % 1 == 0 ? 0 : 1)} kg',
      _pretty(ageGroup),
    ].where((v) => v.trim().isNotEmpty).join(' · ');
  }

  String get dateTime {
    return <String>[eventDate, startTime]
        .where((v) => v.trim().isNotEmpty)
        .join(' · ');
  }

  String get submittedDate {
    final parsed = DateTime.tryParse(submittedAt)?.toLocal();
    if (parsed == null) return '';
    String two(int v) => v.toString().padLeft(2, '0');
    return '${parsed.year}-${two(parsed.month)}-${two(parsed.day)} '
        '${two(parsed.hour)}:${two(parsed.minute)}';
  }

  String get eventTypeLabel => _pretty(eventType);

  /// The reason shown to everyone when either side rejected.
  String get rejectionReason {
    if (trainerRejectionReason.isNotEmpty) return trainerRejectionReason;
    return promoterRejectionReason;
  }

  factory TrainerRegistrationApproval.fromJson(Map<String, dynamic> json) {
    final boxer = _map(json['boxer']);
    final event = _map(json['event']);
    final division = _map(json['division']);
    final name = _text(boxer['fullName']).isNotEmpty
        ? _text(boxer['fullName'])
        : _text(boxer['ringName']);
    final location = <String>[
      _text(event['locationName']),
      _text(event['city']),
      _text(event['state']),
    ].where((v) => v.isNotEmpty).join(', ');
    return TrainerRegistrationApproval(
      registrationId: _text(json['registrationId']),
      eventId: _text(json['eventId']),
      boxerUserId: _text(json['boxerUserId']),
      status: _text(json['status']).toUpperCase(),
      promoterDecision: _text(json['promoterDecision']).toUpperCase(),
      promoterRejectionReason: _text(json['promoterRejectionReason']),
      trainerDecision: _text(json['trainerDecision']).toUpperCase(),
      trainerRejectionReason: _text(json['trainerRejectionReason']),
      canDecide: json['canDecide'] == true,
      submittedAt: _text(json['submittedAt']),
      message: _text(json['message']),
      isMinor: json['isMinor'] == true,
      ageGroup: _text(division['ageGroup']),
      boxerName: name.isEmpty ? tr('Boxer', 'Boxeador') : name,
      boxerPhotoUrl: _text(boxer['profilePhotoUrl']),
      boxerGym: _text(boxer['gym']),
      boxingLevel: _text(boxer['boxingLevel']),
      weightClass: _text(boxer['weightClass']),
      weightKg: double.tryParse(_text(boxer['weightKg'])),
      eventName: _text(event['eventName']),
      eventType: _text(event['eventType']),
      eventDate: _text(event['eventDate']),
      startTime: _text(event['startTime']),
      location: location,
      organizerName: _text(event['organizerName']),
      organizerUserId: _text(event['organizerUserId']),
      documentsStatus: _text(json['documentsStatus']).isEmpty
          ? 'NOT_REQUIRED'
          : _text(json['documentsStatus']).toUpperCase(),
      documentsReviewStatus: _text(json['documentsReviewStatus']).isEmpty
          ? null
          : _text(json['documentsReviewStatus']).toUpperCase(),
      paymentStatus: _text(json['paymentStatus']).isEmpty
          ? null
          : _text(json['paymentStatus']).toUpperCase(),
    );
  }
}

/// EN / ES label for an overall registration status (V6-004 matrix).
String registrationStatusLabel(String status) {
  switch (status.toUpperCase()) {
    case 'PENDING_TRAINER_APPROVAL':
      return tr(
        'Pending trainer approval',
        'Pendiente de aprobación del entrenador',
      );
    case 'PENDING_PROMOTER_APPROVAL':
      return tr(
        'Pending promoter approval',
        'Pendiente de aprobación del promotor',
      );
    case 'APPROVED':
      return tr('Approved', 'Aprobado');
    case 'REJECTED':
      return tr('Rejected', 'Rechazado');
    case 'WITHDRAWN':
      return tr('Withdrawn', 'Retirado');
    case 'PENDING_GUARDIAN_DOCUMENT':
    case 'PENDING_GUARDIAN_REVIEW':
      return tr('Pending guardian verification', 'Pendiente de verificación del tutor');
    case 'PENDING_PAYMENT':
      return tr('Pending payment', 'Pago pendiente');
    default:
      return tr('Pending review', 'Por revisar');
  }
}

/// EN / ES label for one party's decision.
String decisionLabel(String decision) {
  switch (decision.toUpperCase()) {
    case 'APPROVED':
      return tr('Approved', 'Aprobado');
    case 'REJECTED':
    case 'DECLINED':
      return tr('Rejected', 'Rechazado');
    case 'NOT_REQUIRED':
      return tr('Not required', 'No requerido');
    case 'ACCEPTED':
      return tr('Accepted', 'Aceptado');
    case 'CHANGES_REQUESTED':
      return tr('Changes requested', 'Cambios solicitados');
    default:
      return tr('Pending', 'Pendiente');
  }
}

String _pretty(String value) {
  return value
      .replaceAll('_', ' ')
      .toLowerCase()
      .split(' ')
      .where((w) => w.isNotEmpty)
      .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');
}

String _text(Object? value) => (value ?? '').toString().trim();

Map<String, dynamic> _map(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return const <String, dynamic>{};
}
