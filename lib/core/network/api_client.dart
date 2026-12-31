import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../localization/app_locale.dart';

class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.responseBody,
  });

  final String message;
  final int? statusCode;
  final Map<String, dynamic>? responseBody;

  @override
  String toString() {
    return message;
  }
}

class ApiClient {
  ApiClient({
    http.Client? client,
    this.requestTimeout = const Duration(seconds: 25),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration requestTimeout;

  Future<Map<String, dynamic>> get(
    String url, {
    String? accessToken,
    Map<String, String>? headers,
  }) async {
    try {
      final response = await _client
          .get(
            Uri.parse(url),
            headers: _buildHeaders(
              accessToken: accessToken,
              additionalHeaders: headers,
            ),
          )
          .timeout(requestTimeout);

      return _handleResponse(response);
    } on SocketException {
      throw const ApiException(
        message: 'No internet connection. Check your network and try again.',
      );
    } on HttpException {
      throw const ApiException(
        message: 'BRIMX could not reach the server. Please try again.',
      );
    } on FormatException {
      throw const ApiException(
        message: 'The server returned an invalid response.',
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        message: 'Something went wrong. Please try again.',
      );
    }
  }

  Future<Map<String, dynamic>> post(
    String url, {
    Map<String, dynamic>? body,
    String? accessToken,
    Map<String, String>? headers,
  }) async {
    try {
      final response = await _client
          .post(
            Uri.parse(url),
            headers: _buildHeaders(
              accessToken: accessToken,
              additionalHeaders: headers,
            ),
            body: jsonEncode(body ?? <String, dynamic>{}),
          )
          .timeout(requestTimeout);

      return _handleResponse(response);
    } on SocketException {
      throw const ApiException(
        message: 'No internet connection. Check your network and try again.',
      );
    } on HttpException {
      throw const ApiException(
        message: 'BRIMX could not reach the server. Please try again.',
      );
    } on FormatException {
      throw const ApiException(
        message: 'The server returned an invalid response.',
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        message: 'Something went wrong. Please try again.',
      );
    }
  }

  Future<Map<String, dynamic>> put(
    String url, {
    Map<String, dynamic>? body,
    String? accessToken,
    Map<String, String>? headers,
  }) async {
    try {
      final response = await _client
          .put(
            Uri.parse(url),
            headers: _buildHeaders(
              accessToken: accessToken,
              additionalHeaders: headers,
            ),
            body: jsonEncode(body ?? <String, dynamic>{}),
          )
          .timeout(requestTimeout);

      return _handleResponse(response);
    } on SocketException {
      throw const ApiException(
        message: 'No internet connection. Check your network and try again.',
      );
    } on HttpException {
      throw const ApiException(
        message: 'BRIMX could not reach the server. Please try again.',
      );
    } on FormatException {
      throw const ApiException(
        message: 'The server returned an invalid response.',
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        message: 'Something went wrong. Please try again.',
      );
    }
  }

  Future<Map<String, dynamic>> delete(
    String url, {
    String? accessToken,
    Map<String, String>? headers,
  }) async {
    try {
      final response = await _client
          .delete(
            Uri.parse(url),
            headers: _buildHeaders(
              accessToken: accessToken,
              additionalHeaders: headers,
            ),
          )
          .timeout(requestTimeout);
      return _handleResponse(response);
    } on SocketException {
      throw ApiException(
        message: translateUi(
          'No internet connection. Check your network and try again.',
        ),
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException(
        message: translateUi('Something went wrong. Please try again.'),
      );
    }
  }

  Map<String, String> _buildHeaders({
    String? accessToken,
    Map<String, String>? additionalHeaders,
  }) {
    return <String, String>{
      HttpHeaders.contentTypeHeader: 'application/json',
      HttpHeaders.acceptHeader: 'application/json',
      if (accessToken != null && accessToken.isNotEmpty)
        HttpHeaders.authorizationHeader: 'Bearer $accessToken',
      ...?additionalHeaders,
    };
  }

  Map<String, dynamic> _handleResponse(http.Response response) {
    Map<String, dynamic> decodedBody = <String, dynamic>{};

    if (response.body.trim().isNotEmpty) {
      final decoded = jsonDecode(response.body);

      if (decoded is Map<String, dynamic>) {
        decodedBody = decoded;
      } else if (decoded is Map) {
        decodedBody = Map<String, dynamic>.from(decoded);
      } else {
        throw const ApiException(
          message: 'The server returned an invalid response.',
        );
      }
    }

    final isSuccessful =
        response.statusCode >= 200 && response.statusCode < 300;

    if (isSuccessful) {
      return decodedBody;
    }

    final message = _extractErrorMessage(decodedBody, response.statusCode);

    throw ApiException(
      message: message,
      statusCode: response.statusCode,
      responseBody: decodedBody,
    );
  }

  String _extractErrorMessage(Map<String, dynamic> body, int statusCode) {
    final possibleMessage = body['message'] ?? body['error'] ?? body['detail'];

    if (possibleMessage is String && possibleMessage.trim().isNotEmpty) {
      return translateUi(possibleMessage.trim());
    }

    if (statusCode == 400) {
      return translateUi('Check the information you entered and try again.');
    }

    if (statusCode == 401 || statusCode == 403) {
      return translateUi('Your session is invalid or has expired.');
    }

    if (statusCode == 404) {
      return translateUi('The requested BRIMX service was not found.');
    }

    if (statusCode >= 500) {
      return translateUi('BRIMX is temporarily unavailable. Please try again.');
    }

    return translateUi('The request could not be completed.');
  }

  void close() {
    _client.close();
  }
}
