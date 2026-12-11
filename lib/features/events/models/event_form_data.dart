class EventFormData {
  EventFormData({
    this.eventName = '',
    this.description = '',
    this.eventType = 'SPARRING',
    this.eventDate = '',
    this.startTime = '',
    this.endTime = '',
    this.timezone = 'America/Mexico_City',
    this.boxingLevel = 'AMATEUR',
    List<String> ageGroups = const <String>[],
    this.minimumAge = 8,
    this.maximumAge = 39,
    List<String> weightClasses = const <String>[],
    this.weightUnit = 'KG',
    this.gender = 'BOTH',
    this.maxParticipantsPerDivision = 16,
    this.registrationDeadlineDate = '',
    this.registrationDeadlineTime = '',
    this.requireApproval = true,
    this.requireRecordUpload = false,
    this.registrationFee = 0,
    this.paymentType = 'FREE',
    this.currency = 'MXN',
    this.weighInMode = 'EVENT_DAY_ONLY',
    this.weighInToleranceKg = 0,
    this.preEventWeighInDate = '',
    this.preEventWeighInStartTime = '',
    this.preEventWeighInEndTime = '',
    this.eventDayWeighInDate = '',
    this.eventDayWeighInStartTime = '',
    this.eventDayWeighInEndTime = '',
    this.numberOfRounds = 3,
    this.roundDurationSeconds = 180,
    this.restDurationSeconds = 60,
    this.finalWarningEnabled = true,
    this.finalWarningSeconds = 10,
    this.bellSound = 'CLASSIC_BOXING_BELL',
    this.timerScope = 'ENTIRE_EVENT',
    this.locationName = '',
    this.fullAddress = '',
    this.city = '',
    this.state = '',
    this.country = 'Mexico',
    this.latitude,
    this.longitude,
    this.visibility = 'CITY',
    this.radiusKilometers = 50,
    List<String> nearbyCities = const <String>[],
    List<String> customRegions = const <String>[],
    this.numberOfRings = 1,
    List<String> ringNames = const <String>['Ring 1'],
    this.cornerColorA = 'RED',
    this.cornerColorB = 'BLUE',
  }) : ageGroups = List<String>.from(ageGroups),
       weightClasses = List<String>.from(weightClasses),
       nearbyCities = List<String>.from(nearbyCities),
       customRegions = List<String>.from(customRegions),
       ringNames = List<String>.from(ringNames);

  String eventName;
  String description;
  String eventType;

  String eventDate;
  String startTime;
  String endTime;
  String timezone;

  String boxingLevel;
  List<String> ageGroups;
  int minimumAge;
  int maximumAge;
  List<String> weightClasses;
  String weightUnit;
  String gender;
  int maxParticipantsPerDivision;

  String registrationDeadlineDate;
  String registrationDeadlineTime;
  bool requireApproval;
  bool requireRecordUpload;
  double registrationFee;
  String paymentType;
  String currency;

  String weighInMode;
  double weighInToleranceKg;
  String preEventWeighInDate;
  String preEventWeighInStartTime;
  String preEventWeighInEndTime;
  String eventDayWeighInDate;
  String eventDayWeighInStartTime;
  String eventDayWeighInEndTime;

  int numberOfRounds;
  int roundDurationSeconds;
  int restDurationSeconds;
  bool finalWarningEnabled;
  int finalWarningSeconds;
  String bellSound;
  String timerScope;

  String locationName;
  String fullAddress;
  String city;
  String state;
  String country;
  double? latitude;
  double? longitude;

  String visibility;
  int radiusKilometers;
  List<String> nearbyCities;
  List<String> customRegions;

  int numberOfRings;
  List<String> ringNames;

  /// GT-UAT-013: default corner colours for amateur bouts.
  String cornerColorA;
  String cornerColorB;

  /// "60 KG", "63.5 KG", "92+ KG", "132 LB": number + unit, nothing else.
  static final RegExp weightCategoryPattern = RegExp(
    r'^\d{1,3}(\.\d)?\+? (KG|LB)$',
  );

  static bool isValidWeightCategory(String value) =>
      weightCategoryPattern.hasMatch(value.trim().toUpperCase());

  /// Categories that are not number + unit (e.g. old free-text entries).
  List<String> get invalidWeightCategories =>
      weightClasses.where((c) => !isValidWeightCategory(c)).toList();

  /// The age range is what promoters set; the legacy age-group codes the API
  /// still stores are derived from it so nothing else has to change.
  void syncAgeGroupsFromRange() {
    final groups = <String>[
      if (minimumAge <= 12 && maximumAge >= 8) 'KIDS_8_12',
      if (minimumAge <= 17 && maximumAge >= 13) 'YOUTH_13_17',
      if (minimumAge <= 39 && maximumAge >= 18) 'ADULTS_18_39',
      if (maximumAge >= 40) 'MASTERS_40_PLUS',
    ];
    ageGroups
      ..clear()
      ..addAll(groups.isEmpty ? const ['ADULTS_18_39'] : groups);
  }

  bool get hasBasicInformation {
    return eventName.trim().length >= 3 && eventType.trim().isNotEmpty;
  }

  bool get hasSchedule {
    return eventDate.trim().isNotEmpty && startTime.trim().isNotEmpty;
  }

  bool get hasLocation {
    return locationName.trim().isNotEmpty &&
        city.trim().isNotEmpty &&
        state.trim().isNotEmpty &&
        country.trim().isNotEmpty;
  }

  Map<String, dynamic> toApiJson() {
    return <String, dynamic>{
      'eventName': eventName.trim(),
      'description': description.trim(),
      'eventType': eventType.trim().toUpperCase(),
      'schedule': <String, dynamic>{
        'eventDate': _nullIfEmpty(eventDate),
        'startTime': _nullIfEmpty(startTime),
        'endTime': _nullIfEmpty(endTime),
        'timezone': timezone.trim(),
      },
      'location': <String, dynamic>{
        'locationName': locationName.trim(),
        'fullAddress': fullAddress.trim(),
        'city': city.trim(),
        'state': state.trim(),
        'country': country.trim(),
        'latitude': latitude,
        'longitude': longitude,
      },
      'promotion': <String, dynamic>{
        'visibility': visibility.trim().toUpperCase(),
        'radiusKilometers': radiusKilometers,
        'nearbyCities': nearbyCities
            .map((value) => value.trim())
            .where((value) => value.isNotEmpty)
            .toList(),
        'customRegions': customRegions
            .map((value) => value.trim())
            .where((value) => value.isNotEmpty)
            .toList(),
      },
      'divisions': <String, dynamic>{
        'boxingLevel': boxingLevel.trim().toUpperCase(),
        'ageGroups': ageGroups
            .map((value) => value.trim().toUpperCase())
            .where((value) => value.isNotEmpty)
            .toList(),
        'minimumAge': minimumAge,
        'maximumAge': maximumAge,
        'weightClasses': weightClasses
            .map((value) => value.trim())
            .where((value) => value.isNotEmpty)
            .toList(),
        'weightUnit': weightUnit.trim().toUpperCase(),
        'gender': gender.trim().toUpperCase(),
        'maxParticipantsPerDivision': maxParticipantsPerDivision,
      },
      'registration': <String, dynamic>{
        'deadlineDate': _nullIfEmpty(registrationDeadlineDate),
        'deadlineTime': _nullIfEmpty(registrationDeadlineTime),
        'requireApproval': requireApproval,
        'requireRecordUpload': requireRecordUpload,
        'registrationFee': registrationFee,
        'paymentType': paymentType.trim().toUpperCase(),
        'currency': currency.trim().toUpperCase(),
      },
      'weighInConfiguration': <String, dynamic>{
        'mode': weighInMode.trim().toUpperCase(),
        'toleranceKg': weighInToleranceKg,
        'weightUnit': weightUnit.trim().toUpperCase(),
        'preEvent': <String, dynamic>{
          'required': weighInMode == 'PRE_EVENT_AND_EVENT_DAY',
          'date': _nullIfEmpty(preEventWeighInDate),
          'startTime': _nullIfEmpty(preEventWeighInStartTime),
          'endTime': _nullIfEmpty(preEventWeighInEndTime),
        },
        'eventDay': <String, dynamic>{
          'required': true,
          'date': _nullIfEmpty(
            eventDayWeighInDate.isEmpty ? eventDate : eventDayWeighInDate,
          ),
          'startTime': _nullIfEmpty(eventDayWeighInStartTime),
          'endTime': _nullIfEmpty(
            eventDayWeighInEndTime.isEmpty ? startTime : eventDayWeighInEndTime,
          ),
        },
      },
      'timer': <String, dynamic>{
        'numberOfRounds': numberOfRounds,
        'roundDurationSeconds': roundDurationSeconds,
        'restDurationSeconds': restDurationSeconds,
        'finalWarningEnabled': finalWarningEnabled,
        'finalWarningSeconds': finalWarningSeconds,
        'bellSound': bellSound.trim().toUpperCase(),
        'scope': timerScope.trim().toUpperCase(),
      },
      'numberOfRings': numberOfRings,
      'ringNames': ringNames
          .map((value) => value.trim())
          .where((value) => value.isNotEmpty)
          .toList(),
      if (cornerColorA != cornerColorB)
        'cornerColors': {'A': cornerColorA, 'B': cornerColorB},
    };
  }

  static EventFormData fromEventJson(Map<String, dynamic> json) {
    final schedule = _mapValue(json['schedule']);

    final location = _mapValue(json['location']);

    final promotion = _mapValue(json['promotion']);

    final divisions = _mapValue(json['divisions']);

    final registration = _mapValue(json['registration']);

    final timer = _mapValue(json['timer']);

    final weighIn = _mapValue(json['weighInConfiguration']);

    final preEventWeighIn = _mapValue(weighIn['preEvent']);

    final eventDayWeighIn = _mapValue(weighIn['eventDay']);

    final rings = _mapValue(json['ringConfiguration']);

    return EventFormData(
      eventName: _stringValue(json['eventName']),
      description: _stringValue(json['description']),
      eventType: _stringValue(json['eventType'], fallback: 'SPARRING'),
      eventDate: _stringValue(schedule['eventDate']),
      startTime: _stringValue(schedule['startTime']),
      endTime: _stringValue(schedule['endTime']),
      timezone: _stringValue(
        schedule['timezone'],
        fallback: 'America/Mexico_City',
      ),
      boxingLevel: _stringValue(divisions['boxingLevel'], fallback: 'AMATEUR'),
      ageGroups: _stringList(divisions['ageGroups']),
      minimumAge: _intValue(divisions['minimumAge'], 8),
      maximumAge: _intValue(divisions['maximumAge'], 39),
      weightClasses: _stringList(divisions['weightClasses']),
      weightUnit: _stringValue(
        divisions['weightUnit'] ?? weighIn['displayUnit'],
        fallback: 'KG',
      ).toUpperCase(),
      gender: _stringValue(divisions['gender'], fallback: 'BOTH'),
      maxParticipantsPerDivision: _intValue(
        divisions['maxParticipantsPerDivision'],
        16,
      ),
      registrationDeadlineDate: _stringValue(registration['deadlineDate']),
      registrationDeadlineTime: _stringValue(registration['deadlineTime']),
      requireApproval: _boolValue(registration['requireApproval'], true),
      requireRecordUpload: _boolValue(
        registration['requireRecordUpload'],
        false,
      ),
      registrationFee: _doubleValue(registration['registrationFee']),
      paymentType: _stringValue(
        registration['paymentType'],
        fallback: _doubleValue(registration['registrationFee']) > 0
            ? 'PAID'
            : 'FREE',
      ),
      currency: _stringValue(registration['currency'], fallback: 'MXN'),
      weighInMode: _stringValue(weighIn['mode'], fallback: 'EVENT_DAY_ONLY'),
      weighInToleranceKg: _doubleValue(weighIn['toleranceKg']),
      preEventWeighInDate: _stringValue(preEventWeighIn['date']),
      preEventWeighInStartTime: _stringValue(preEventWeighIn['startTime']),
      preEventWeighInEndTime: _stringValue(preEventWeighIn['endTime']),
      eventDayWeighInDate: _stringValue(eventDayWeighIn['date']),
      eventDayWeighInStartTime: _stringValue(eventDayWeighIn['startTime']),
      eventDayWeighInEndTime: _stringValue(eventDayWeighIn['endTime']),
      numberOfRounds: _intValue(timer['numberOfRounds'], 3),
      roundDurationSeconds: _intValue(timer['roundDurationSeconds'], 180),
      restDurationSeconds: _intValue(timer['restDurationSeconds'], 60),
      finalWarningEnabled: _boolValue(timer['finalWarningEnabled'], true),
      finalWarningSeconds: _intValue(timer['finalWarningSeconds'], 10),
      bellSound: _stringValue(
        timer['bellSound'],
        fallback: 'CLASSIC_BOXING_BELL',
      ),
      timerScope: _stringValue(timer['scope'], fallback: 'ENTIRE_EVENT'),
      locationName: _stringValue(location['locationName']),
      fullAddress: _stringValue(location['fullAddress']),
      city: _stringValue(location['city']),
      state: _stringValue(location['state']),
      country: _stringValue(location['country'], fallback: 'Mexico'),
      latitude: _nullableDoubleValue(location['latitude']),
      longitude: _nullableDoubleValue(location['longitude']),
      visibility: _stringValue(promotion['visibility'], fallback: 'CITY'),
      radiusKilometers: _intValue(promotion['radiusKilometers'], 50),
      nearbyCities: _stringList(promotion['nearbyCities']),
      customRegions: _stringList(promotion['customRegions']),
      numberOfRings: _intValue(rings['numberOfRings'], 1),
      ringNames: _stringList(rings['ringNames']),
      cornerColorA: _stringValue(
        _mapValue(json['cornerColors'])['A'],
        fallback: 'RED',
      ).toUpperCase(),
      cornerColorB: _stringValue(
        _mapValue(json['cornerColors'])['B'],
        fallback: 'BLUE',
      ).toUpperCase(),
    );
  }
}

String? _nullIfEmpty(String value) {
  final result = value.trim();

  return result.isEmpty ? null : result;
}

Map<String, dynamic> _mapValue(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value;
  }

  if (value is Map) {
    return Map<String, dynamic>.from(value);
  }

  return <String, dynamic>{};
}

String _stringValue(dynamic value, {String fallback = ''}) {
  final result = value?.toString().trim() ?? '';

  return result.isEmpty ? fallback : result;
}

int _intValue(dynamic value, int fallback) {
  if (value is num) {
    return value.round();
  }

  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

double _doubleValue(dynamic value) {
  if (value is num) {
    return value.toDouble();
  }

  return double.tryParse(value?.toString() ?? '') ?? 0;
}

double? _nullableDoubleValue(dynamic value) {
  if (value == null) {
    return null;
  }

  if (value is num) {
    return value.toDouble();
  }

  return double.tryParse(value.toString());
}

bool _boolValue(dynamic value, bool fallback) {
  if (value is bool) {
    return value;
  }

  if (value is String) {
    if (value.toLowerCase() == 'true') {
      return true;
    }

    if (value.toLowerCase() == 'false') {
      return false;
    }
  }

  return fallback;
}

List<String> _stringList(dynamic value) {
  if (value is! List) {
    return <String>[];
  }

  return value
      .map((item) => item.toString().trim())
      .where((item) => item.isNotEmpty)
      .toList();
}
