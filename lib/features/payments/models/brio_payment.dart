import '../../../core/localization/app_locale.dart';

class BrioPayment {
  const BrioPayment({
    required this.paymentId,
    required this.eventId,
    required this.registrationId,
    required this.boxerUserId,
    required this.organizerUserId,
    required this.eventName,
    required this.amountMinor,
    required this.currency,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.checkoutUrl,
    this.checkoutExpiresAt,
    this.paidAt,
    this.failedAt,
    this.cancelledAt,
    this.refundedAt,
  });

  final String paymentId;
  final String eventId;
  final String registrationId;
  final String boxerUserId;
  final String organizerUserId;
  final String eventName;
  final int amountMinor;
  final String currency;
  final String status;
  final String createdAt;
  final String updatedAt;
  final String? checkoutUrl;
  final String? checkoutExpiresAt;
  final String? paidAt;
  final String? failedAt;
  final String? cancelledAt;
  final String? refundedAt;

  bool get isPending => status == 'PENDING';
  bool get isPaid => status == 'PAID';
  bool get isFailed => status == 'FAILED';
  bool get isCancelled => status == 'CANCELLED';
  bool get isRefunded => status == 'REFUNDED';

  String get statusLabel {
    switch (status) {
      case 'PAID':
        return tr('Paid', 'Pagado');
      case 'PENDING':
        return tr('Pending', 'Pendiente');
      case 'FAILED':
        return tr('Failed', 'Fallido');
      case 'CANCELLED':
        return tr('Cancelled', 'Cancelado');
      case 'REFUNDED':
        return tr('Refunded', 'Reembolsado');
      default:
        return _label(status);
    }
  }

  String get formattedAmount {
    final amount = amountMinor / 100;
    final value = amount == amount.roundToDouble()
        ? amount.toInt().toString()
        : amount.toStringAsFixed(2);
    return '$currency $value';
  }

  factory BrioPayment.fromJson(Map<String, dynamic> json) {
    return BrioPayment(
      paymentId: _string(json['paymentId']),
      eventId: _string(json['eventId']),
      registrationId: _string(json['registrationId']),
      boxerUserId: _string(json['boxerUserId']),
      organizerUserId: _string(json['organizerUserId']),
      eventName: _string(json['eventName'], fallback: 'Event registration'),
      amountMinor: _integer(json['amountMinor']),
      currency: _string(json['currency'], fallback: 'MXN').toUpperCase(),
      status: _string(json['paymentStatus'], fallback: 'PENDING').toUpperCase(),
      checkoutUrl: _nullable(json['checkoutUrl']),
      checkoutExpiresAt: _nullable(json['checkoutExpiresAt']),
      paidAt: _nullable(json['paidAt']),
      failedAt: _nullable(json['failedAt']),
      cancelledAt: _nullable(json['cancelledAt']),
      refundedAt: _nullable(json['refundedAt']),
      createdAt: _string(json['createdAt']),
      updatedAt: _string(json['updatedAt']),
    );
  }
}

class EventPaymentSummary {
  const EventPaymentSummary({
    required this.payments,
    required this.totalsByStatusMinor,
  });

  final List<BrioPayment> payments;
  final Map<String, int> totalsByStatusMinor;
}

String _string(dynamic value, {String fallback = ''}) {
  final result = value?.toString().trim() ?? '';
  return result.isEmpty ? fallback : result;
}

String? _nullable(dynamic value) {
  final result = _string(value);
  return result.isEmpty ? null : result;
}

int _integer(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse(_string(value)) ?? 0;
}

String _label(String value) {
  return value
      .toLowerCase()
      .split('_')
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}
