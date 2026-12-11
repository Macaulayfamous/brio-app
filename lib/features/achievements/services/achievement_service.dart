import 'dart:convert';

import 'dart:io';

import '../../../core/constants/api_endpoints.dart';

import '../../../core/network/api_client.dart';

import '../../../core/services/session_service.dart';

import '../models/achievement.dart';

class AchievementService {
  AchievementService({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<List<Achievement>> getMyAchievements() async {
    final response = await _apiClient.get(
      ApiEndpoints.myAchievements,

      accessToken: await _token(),
    );

    return _list(response);
  }

  Future<List<Achievement>> getEventAchievements(String eventId) async {
    final response = await _apiClient.get(
      ApiEndpoints.eventAchievements(eventId),

      accessToken: await _token(),
    );

    return _list(response);
  }

  /// The event organizer withdraws an award; it leaves the boxer's Trophies
  /// tab but stays on record for audit.
  Future<void> revokeAchievement({
    required String eventId,
    required String achievementId,
    String reason = '',
  }) async {
    final url = ApiEndpoints.revokeAchievement(eventId, achievementId);
    final request = await HttpClient().deleteUrl(Uri.parse(url));
    request.headers
      ..set(HttpHeaders.authorizationHeader, 'Bearer ${await _token()}')
      ..set(HttpHeaders.contentTypeHeader, 'application/json');
    request.write(jsonEncode(<String, dynamic>{'reason': reason.trim()}));
    final response = await request.close();
    final body = await utf8.decodeStream(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      var message = 'The award could not be revoked.';
      try {
        final decoded = jsonDecode(body);
        if (decoded is Map && decoded['message'] is String) message = decoded['message'];
      } catch (_) {}
      throw ApiException(message: message, statusCode: response.statusCode);
    }
  }

  Future<Achievement> getAchievement(String achievementId) async {
    final response = await _apiClient.get(
      ApiEndpoints.achievement(achievementId),

      accessToken: await _token(),
    );

    return Achievement.fromJson(_object(response, 'achievement'));
  }

  Future<Achievement> issueAchievement({
    required String eventId,

    required String fighterUserId,

    required String type,

    required String officialTitle,

    required String issuingOrganization,

    required String dateWon,

    String eventMatchId = '',

    String certifyingOrganization = '',

    double? competitionWeight,

    String competitionWeightUnit = 'KG',

    String division = '',

    String notes = '',
  }) async {
    print('==============================================');

    print('CALLING POST /events/{eventId}/achievements');

    print('==============================================');

    final response = await _apiClient.post(
      ApiEndpoints.eventAchievements(eventId),

      accessToken: await _token(),

      body: <String, dynamic>{
        'fighterUserId': fighterUserId.trim(),

        'eventMatchId': eventMatchId.trim(),

        'type': type.trim().toUpperCase(),

        'officialTitle': officialTitle.trim(),

        'issuingOrganization': issuingOrganization.trim(),

        'certifyingOrganization': certifyingOrganization.trim(),

        'dateWon': dateWon,

        if (competitionWeight != null) 'competitionWeight': competitionWeight,

        'competitionWeightUnit': competitionWeightUnit.trim().toUpperCase(),

        'division': division.trim(),

        'notes': notes.trim(),
      },
    );

    final achievement = Achievement.fromJson(_object(response, 'achievement'));

    print('==============================================');

    print('ACHIEVEMENT CREATED SUCCESSFULLY');

    print('ACHIEVEMENT ID: ${achievement.achievementId}');

    print('==============================================');

    return achievement;
  }

  /// Requests a short-lived S3 presigned PUT URL.

  Future<AchievementUpload> getAchievementUploadUrl({
    required String achievementId,

    required String contentType,

    required int fileSize,
  }) async {
    print('==============================================');

    print('REQUESTING AWARD PHOTO UPLOAD URL');

    print('ACHIEVEMENT ID: $achievementId');

    print('CONTENT TYPE: $contentType');

    print('FILE SIZE: $fileSize');

    print('==============================================');

    final response = await _apiClient.post(
      ApiEndpoints.achievementUploadUrl(achievementId),

      accessToken: await _token(),

      body: <String, dynamic>{
        'contentType': contentType.trim().toLowerCase(),

        'fileSize': fileSize,
      },
    );

    final upload = _object(response, 'upload');

    final uploadUrl = _text(upload['uploadUrl']);

    final objectKey = _text(upload['objectKey']);

    if (uploadUrl.isEmpty || objectKey.isEmpty) {
      throw const ApiException(
        message: 'The server returned an invalid award photo upload response.',
      );
    }

    final requiredHeaders = <String, String>{};

    final rawHeaders = upload['requiredHeaders'];

    if (rawHeaders is Map) {
      for (final entry in rawHeaders.entries) {
        final key = entry.key.toString().trim();

        final value = entry.value.toString();

        if (key.isNotEmpty) {
          requiredHeaders[key] = value;
        }
      }
    }

    print('==============================================');

    print('AWARD PHOTO UPLOAD URL RECEIVED');

    print('OBJECT KEY: $objectKey');

    print('CONTENT TYPE: ${upload['contentType']}');

    print('EXPIRES IN: ${upload['expiresIn']}');

    print('REQUIRED HEADERS: $requiredHeaders');

    print('==============================================');

    return AchievementUpload(
      uploadUrl: uploadUrl,

      objectKey: objectKey,

      contentType: _text(upload['contentType'], fallback: contentType),

      fileSize: _int(upload['fileSize'], fallback: fileSize),

      expiresIn: _int(upload['expiresIn'], fallback: 300),

      requiredHeaders: requiredHeaders,
    );
  }

  /// Uploads the selected image directly to S3.

  Future<void> uploadAchievementPhoto({
    required String uploadUrl,

    required String filePath,

    required String contentType,

    Map<String, String> requiredHeaders = const <String, String>{},
  }) async {
    final file = File(filePath);

    if (!await file.exists()) {
      throw const ApiException(
        message: 'The selected award photo could not be found.',
      );
    }

    final bytes = await file.readAsBytes();

    print('==============================================');

    print('S3 AWARD PHOTO UPLOAD');

    print('==============================================');

    print('FILE PATH: $filePath');

    print('CONTENT TYPE: $contentType');

    print('FILE SIZE: ${bytes.length}');

    print('REQUIRED HEADERS: $requiredHeaders');

    print('==============================================');

    final client = HttpClient();

    try {
      final request = await client.putUrl(Uri.parse(uploadUrl));

      /*

       \* These metadata headers are returned by the backend

       \* as part of the presigned S3 upload.

       */

      for (final entry in requiredHeaders.entries) {
        print('S3 HEADER: ${entry.key} = ${entry.value}');

        request.headers.set(entry.key, entry.value);
      }

      /*

       \* Content-Type must match the type used when

       \* generating the presigned URL.

       */

      request.headers.set(
        HttpHeaders.contentTypeHeader,

        contentType.trim().toLowerCase(),
      );

      request.headers.contentLength = bytes.length;

      request.add(bytes);

      final response = await request.close();

      final responseBytes = await response.fold<List<int>>(
        <int>[],

        (buffer, chunk) => buffer..addAll(chunk),
      );

      final responseBody = utf8.decode(responseBytes, allowMalformed: true);

      print('==============================================');

      print('S3 RESPONSE');

      print('STATUS CODE: ${response.statusCode}');

      print('REASON: ${response.reasonPhrase}');

      print('BODY: $responseBody');

      print('==============================================');

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          message:
              'Could not upload the award photo. '
              'S3 returned HTTP ${response.statusCode}: '
              '$responseBody',

          statusCode: response.statusCode,
        );
      }

      print('==============================================');

      print('S3 AWARD PHOTO UPLOAD SUCCESSFUL');

      print('==============================================');
    } finally {
      client.close(force: true);
    }
  }

  /// Attaches the uploaded S3 object to the achievement.

  Future<Achievement> attachAchievementPhoto({
    required String achievementId,

    required String objectKey,

    String label = 'Real award',
  }) async {
    print('==============================================');

    print('ATTACHING REAL AWARD PHOTO');

    print('ACHIEVEMENT ID: $achievementId');

    print('OBJECT KEY: $objectKey');

    print('==============================================');

    final response = await _apiClient.put(
      ApiEndpoints.attachAchievementPhoto(achievementId),

      accessToken: await _token(),

      body: <String, dynamic>{
        'objectKey': objectKey,

        'label': label.trim().isEmpty ? 'Real award' : label.trim(),
      },
    );

    final achievement = Achievement.fromJson(_object(response, 'achievement'));

    print('==============================================');

    print('REAL AWARD PHOTO ATTACHED SUCCESSFULLY');

    print('ACHIEVEMENT ID: ${achievement.achievementId}');

    print('==============================================');

    return achievement;
  }

  /// Complete real-award-photo flow:

  ///

  /// 1. Request presigned S3 URL.

  /// 2. Upload image directly to S3.

  /// 3. Attach S3 object to achievement.

  Future<Achievement> uploadAndAttachAchievementPhoto({
    required String achievementId,

    required String filePath,

    required String contentType,

    String label = 'Real award',
  }) async {
    final file = File(filePath);

    if (!await file.exists()) {
      throw const ApiException(
        message: 'The selected award photo could not be found.',
      );
    }

    final fileSize = await file.length();

    print('==============================================');

    print('STARTING REAL AWARD PHOTO FLOW');

    print('ACHIEVEMENT ID: $achievementId');

    print('FILE PATH: $filePath');

    print('CONTENT TYPE: $contentType');

    print('FILE SIZE: $fileSize');

    print('==============================================');

    /*

     \* STEP 1:

     \* Ask backend for the presigned S3 URL.

     */

    final upload = await getAchievementUploadUrl(
      achievementId: achievementId,

      contentType: contentType,

      fileSize: fileSize,
    );

    /*

     \* STEP 2:

     \* Upload image directly to S3.

     */

    await uploadAchievementPhoto(
      uploadUrl: upload.uploadUrl,

      filePath: filePath,

      contentType: upload.contentType,

      requiredHeaders: upload.requiredHeaders,
    );

    /*

     \* STEP 3:

     \* Tell backend to attach the uploaded S3 object

     \* to the achievement.

     */

    return attachAchievementPhoto(
      achievementId: achievementId,

      objectKey: upload.objectKey,

      label: label,
    );
  }

  Future<String> _token() async {
    final value = await SessionService.getIdToken();

    if (value == null || value.trim().isEmpty) {
      throw const ApiException(
        message: 'Your session has expired. Please sign in again.',

        statusCode: 401,
      );
    }

    return value.trim();
  }

  List<Achievement> _list(Map<String, dynamic> response) {
    final value = response['achievements'];

    if (value is! List) {
      return const <Achievement>[];
    }

    return value
        .whereType<Map>()
        .map((item) => Achievement.fromJson(Map<String, dynamic>.from(item)))
        .toList(growable: false);
  }

  Map<String, dynamic> _object(Map<String, dynamic> response, String key) {
    final value = response[key];

    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }

    throw const ApiException(
      message: 'The server returned an invalid achievement response.',
    );
  }

  String _text(Object? value, {String fallback = ''}) {
    final text = (value ?? '').toString().trim();

    return text.isEmpty ? fallback : text;
  }

  int _int(Object? value, {int fallback = 0}) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(_text(value)) ?? fallback;
  }

  void dispose() => _apiClient.close();
}

class AchievementUpload {
  const AchievementUpload({
    required this.uploadUrl,

    required this.objectKey,

    required this.contentType,

    required this.fileSize,

    required this.expiresIn,

    required this.requiredHeaders,
  });

  final String uploadUrl;

  final String objectKey;

  final String contentType;

  final int fileSize;

  final int expiresIn;

  final Map<String, String> requiredHeaders;
}
