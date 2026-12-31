import 'dart:io';

import 'package:brio/features/boxer/models/boxer_profile.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/localization/app_locale.dart';
import '../../../core/services/session_service.dart';

class BoxerProfileNotFoundException implements Exception {
  const BoxerProfileNotFoundException();

  @override
  String toString() {
    return translateUi('Boxer profile not found');
  }
}

class BoxerService {
  BoxerService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<BoxerProfile> getMyProfile() async {
    final idToken = await SessionService.getIdToken();

    if (idToken == null || idToken.trim().isEmpty) {
      throw const ApiException(
        message: 'Your session has expired. Please sign in again.',
        statusCode: 401,
      );
    }

    try {
      final response = await _apiClient.get(
        ApiEndpoints.getBoxerProfile,

        accessToken: idToken,
      );

      final profileJson = _extractProfile(response);

      return BoxerProfile.fromJson(profileJson);
    } on ApiException catch (error) {
      if (error.statusCode == 404) {
        throw const BoxerProfileNotFoundException();
      }

      rethrow;
    }
  }

  Future<BoxerProfile> createProfile({
    required Map<String, dynamic> profile,
  }) async {
    final idToken = await SessionService.getIdToken();

    if (idToken == null || idToken.trim().isEmpty) {
      throw const ApiException(
        message: 'Your session has expired. Please sign in again.',
        statusCode: 401,
      );
    }

    final response = await _apiClient.post(
      ApiEndpoints.createBoxerProfile,

      accessToken: idToken,

      body: profile,
    );

    final profileJson = _extractProfile(response);

    return BoxerProfile.fromJson(profileJson);
  }

  /*
   * Upload profile photo.
   */

  Future<String> uploadProfilePhoto({required String filePath}) async {
    return _uploadFile(filePath: filePath, uploadType: 'profilePhoto');
  }

  /*
   * Upload boxing record proof.
   */

  Future<String> uploadRecordProof({required String filePath}) async {
    return _uploadFile(filePath: filePath, uploadType: 'recordProof');
  }

  /// Photo of one of the boxer's belts (Trophies). Returns the storage key.
  Future<String> uploadBeltPhoto({required String filePath}) async {
    return _uploadFile(filePath: filePath, uploadType: 'belt', returnKey: true);
  }

  Future<String> _uploadFile({
    required String filePath,
    required String uploadType,
    bool returnKey = false,
  }) async {
    final idToken = await SessionService.getIdToken();

    if (idToken == null || idToken.trim().isEmpty) {
      throw const ApiException(
        message: 'Your session has expired. Please sign in again.',
        statusCode: 401,
      );
    }

    final file = File(filePath);

    if (!await file.exists()) {
      throw const ApiException(
        message: 'The selected file could not be found.',
      );
    }

    final contentType = _contentTypeForFile(filePath);

    if (contentType == null) {
      throw const ApiException(
        message: 'Only JPG, JPEG, PNG and PDF files are supported.',
      );
    }

    if (uploadType == 'profilePhoto' && contentType == 'application/pdf') {
      throw const ApiException(message: 'Profile photo must be an image.');
    }

    if (uploadType == 'belt' && contentType == 'application/pdf') {
      throw ApiException(
        message: tr(
          'Choose a photo of the belt (JPG or PNG).',
          'Elige una foto del cinturón (JPG o PNG).',
        ),
      );
    }

    /*
     * Ask BRIO backend for
     * a presigned S3 PUT URL.
     */
    final response = await _apiClient.post(
      ApiEndpoints.boxerUploadUrl,

      accessToken: idToken,

      body: <String, dynamic>{
        'uploadType': uploadType,

        'contentType': contentType,
      },
    );

    final uploadUrl = _readString(response, 'uploadUrl');

    final fileUrl = _readString(response, 'fileUrl');

    if (uploadUrl.isEmpty) {
      throw const ApiException(message: 'BRIMX could not prepare the upload.');
    }

    if (fileUrl.isEmpty) {
      throw const ApiException(message: 'BRIMX returned an invalid file URL.');
    }

    await _putFileToS3(
      file: file,

      uploadUrl: uploadUrl,

      contentType: contentType,
    );

    if (returnKey) {
      final key = _readString(response, 'key');
      if (key.isEmpty) {
        throw const ApiException(message: 'BRIMX returned an invalid file URL.');
      }
      return key;
    }

    return fileUrl;
  }

  Future<void> _putFileToS3({
    required File file,
    required String uploadUrl,
    required String contentType,
  }) async {
    final uri = Uri.parse(uploadUrl);

    final client = HttpClient();

    try {
      final request = await client.putUrl(uri);

      request.headers.set(HttpHeaders.contentTypeHeader, contentType);

      request.contentLength = await file.length();

      await request.addStream(file.openRead());

      final response = await request.close();

      if (response.statusCode < 200 || response.statusCode >= 300) {
        await response.drain();

        throw ApiException(
          message: 'The file could not be uploaded.',
          statusCode: response.statusCode,
        );
      }

      await response.drain();
    } finally {
      client.close(force: true);
    }
  }

  String? _contentTypeForFile(String filePath) {
    final path = filePath.toLowerCase();

    if (path.endsWith('.jpg') || path.endsWith('.jpeg')) {
      return 'image/jpeg';
    }

    if (path.endsWith('.png')) {
      return 'image/png';
    }

    if (path.endsWith('.pdf')) {
      return 'application/pdf';
    }

    return null;
  }

  String _readString(Map<String, dynamic> response, String key) {
    final direct = response[key];

    if (direct != null) {
      return direct.toString().trim();
    }

    final data = response['data'];

    if (data is Map) {
      return data[key]?.toString().trim() ?? '';
    }

    return '';
  }

  Map<String, dynamic> _extractProfile(Map<String, dynamic> response) {
    final profile = response['profile'];

    if (profile is Map<String, dynamic>) {
      return profile;
    }

    if (profile is Map) {
      return Map<String, dynamic>.from(profile);
    }

    final data = response['data'];

    if (data is Map<String, dynamic>) {
      final nestedProfile = data['profile'];

      if (nestedProfile is Map<String, dynamic>) {
        return nestedProfile;
      }

      if (nestedProfile is Map) {
        return Map<String, dynamic>.from(nestedProfile);
      }

      return data;
    }

    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    throw const ApiException(
      message: 'BRIMX returned an invalid boxer profile.',
    );
  }

  void dispose() {
    _apiClient.close();
  }
}
