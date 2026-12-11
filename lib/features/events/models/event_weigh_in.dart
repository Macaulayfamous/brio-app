class EventWeighIn {
  const EventWeighIn({
    required this.weighInId,
    required this.eventId,
    required this.eventMatchId,
    required this.boxerUserId,
    required this.fighterSide,
    required this.fighterName,
    required this.weighInType,
    required this.agreedWeightKg,
    required this.measuredWeight,
    required this.unit,
    required this.measuredWeightKg,
    required this.toleranceKg,
    required this.differenceKg,
    required this.complianceStatus,
    required this.notes,
    required this.recordedBy,
    required this.recordedAt,
    required this.updatedAt,
    required this.correctionCount,
    this.fightOrder,
  });

  final String weighInId;
  final String eventId;
  final String eventMatchId;
  final int? fightOrder;
  final String boxerUserId;
  final String fighterSide;
  final String fighterName;
  final String weighInType;
  final double agreedWeightKg;
  final double measuredWeight;
  final String unit;
  final double measuredWeightKg;
  final double toleranceKg;
  final double differenceKg;
  final String complianceStatus;
  final String notes;
  final String recordedBy;
  final String recordedAt;
  final String updatedAt;
  final int correctionCount;

  bool get passed => complianceStatus == 'PASSED';

  String get statusLabel => passed ? 'Passed' : 'Weight issue';

  String get measuredWeightLabel {
    return '${_numberLabel(measuredWeight)} ${unit.toLowerCase()}';
  }

  factory EventWeighIn.fromJson(Map<String, dynamic> json) {
    return EventWeighIn(
      weighInId: _string(json['weighInId']),
      eventId: _string(json['eventId']),
      eventMatchId: _string(json['eventMatchId']),
      fightOrder: _nullableInt(json['fightOrder']),
      boxerUserId: _string(json['boxerUserId']),
      fighterSide: _string(json['fighterSide']).toUpperCase(),
      fighterName: _string(json['fighterName']),
      weighInType: _string(json['weighInType']).toUpperCase(),
      agreedWeightKg: _double(json['agreedWeightKg']),
      measuredWeight: _double(json['measuredWeight']),
      unit: _string(json['unit'], fallback: 'KG').toUpperCase(),
      measuredWeightKg: _double(json['measuredWeightKg']),
      toleranceKg: _double(json['toleranceKg']),
      differenceKg: _double(json['differenceKg']),
      complianceStatus: _string(json['complianceStatus']).toUpperCase(),
      notes: _string(json['notes']),
      recordedBy: _string(json['recordedBy']),
      recordedAt: _string(json['recordedAt']),
      updatedAt: _string(json['updatedAt']),
      correctionCount: _int(json['correctionCount']),
    );
  }
}

String _string(dynamic value, {String fallback = ''}) {
  final result = value?.toString().trim() ?? '';
  return result.isEmpty ? fallback : result;
}

double _double(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

int _int(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

int? _nullableInt(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

String _numberLabel(double value) {
  if (value == value.roundToDouble()) return value.toInt().toString();
  return value.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
}
