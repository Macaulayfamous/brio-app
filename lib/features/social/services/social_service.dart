import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../models/social_post.dart';

class SocialFeedPage {
  const SocialFeedPage({required this.posts, this.nextCursor});
  final List<SocialPost> posts;
  final String? nextCursor;
  bool get hasMore => nextCursor != null && nextCursor!.isNotEmpty;
}

class SocialReactionsPage {
  const SocialReactionsPage({
    required this.reactions,
    required this.summary,
    required this.total,
    this.nextCursor,
  });
  final List<SocialReactionPerson> reactions;
  final Map<String, int> summary;
  final int total;
  final String? nextCursor;
  bool get hasMore => nextCursor != null && nextCursor!.isNotEmpty;
}

class SocialService {
  SocialService({ApiClient? apiClient, http.Client? httpClient})
    : _apiClient = apiClient ?? ApiClient(),
      _http = httpClient ?? http.Client();

  final ApiClient _apiClient;
  final http.Client _http;
  static const _base = ApiEndpoints.baseUrl;

  Future<SocialFeedPage> getFeed({String? cursor}) async {
    final uri = Uri.parse('$_base/social/feed').replace(
      queryParameters: {
        'limit': '20',
        if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
      },
    );
    final response = await _apiClient.get(
      uri.toString(),
      accessToken: await _token(),
    );
    final raw = response['posts'];
    final posts = raw is List
        ? raw
              .whereType<Map>()
              .map((e) => SocialPost.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : <SocialPost>[];
    final pagination = response['pagination'];
    final next = pagination is Map
        ? pagination['nextCursor']?.toString()
        : null;
    return SocialFeedPage(posts: posts, nextCursor: next);
  }

  Future<SocialProfile> getProfile(String userId) async {
    final response = await _apiClient.get(
      '$_base/social/profiles/${Uri.encodeComponent(userId)}',
      accessToken: await _token(),
    );
    return SocialProfile.fromJson(
      Map<String, dynamic>.from(response['profile'] as Map),
    );
  }

  Future<List<SocialAuthor>> getProfileConnections(
    String userId,
    String kind,
  ) async {
    final response = await _apiClient.get(
      '$_base/social/profiles/${Uri.encodeComponent(userId)}/$kind',
      accessToken: await _token(),
    );
    final accounts = response['accounts'];
    return accounts is List
        ? accounts
              .whereType<Map>()
              .map(
                (item) =>
                    SocialAuthor.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList()
        : <SocialAuthor>[];
  }

  Future<SocialFeedPage> getProfilePosts(
    String userId, {
    String? cursor,
  }) async {
    final uri =
        Uri.parse(
          '$_base/social/profiles/${Uri.encodeComponent(userId)}/posts',
        ).replace(
          queryParameters: {
            'limit': '20',
            if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
          },
        );
    final response = await _apiClient.get(
      uri.toString(),
      accessToken: await _token(),
    );
    final raw = response['posts'];
    final posts = raw is List
        ? raw
              .whereType<Map>()
              .map(
                (item) => SocialPost.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList()
        : <SocialPost>[];
    final pagination = response['pagination'];
    return SocialFeedPage(
      posts: posts,
      nextCursor: pagination is Map
          ? pagination['nextCursor']?.toString()
          : null,
    );
  }

  /// One post (used when a notification or activity item opens a post).
  Future<SocialPost> getPost(String postId) async {
    final response = await _apiClient.get(
      '$_base/social/posts/${Uri.encodeComponent(postId)}',
      accessToken: await _token(),
    );
    final raw = response['post'] ?? response;
    return SocialPost.fromJson(Map<String, dynamic>.from(raw as Map));
  }

  Future<List<SocialComment>> getComments(String postId) async {
    final response = await _apiClient.get(
      '$_base/social/posts/${Uri.encodeComponent(postId)}/comments',
      accessToken: await _token(),
    );
    final raw = response['comments'];
    return raw is List
        ? raw
              .whereType<Map>()
              .map((e) => SocialComment.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : <SocialComment>[];
  }

  Future<SocialReactionsPage> getReactions(
    String postId, {
    String? cursor,
  }) async {
    final uri =
        Uri.parse(
          '$_base/social/posts/${Uri.encodeComponent(postId)}/reactions',
        ).replace(
          queryParameters: {
            'limit': '30',
            if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
          },
        );
    final response = await _apiClient.get(
      uri.toString(),
      accessToken: await _token(),
    );
    final raw = response['reactions'];
    final summaryRaw = response['summary'];
    final pagination = response['pagination'];
    return SocialReactionsPage(
      reactions: raw is List
          ? raw
                .whereType<Map>()
                .map(
                  (item) => SocialReactionPerson.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList()
          : const <SocialReactionPerson>[],
      summary: summaryRaw is Map
          ? summaryRaw.map(
              (key, value) => MapEntry(
                '$key'.toUpperCase(),
                value is num ? value.toInt() : int.tryParse('$value') ?? 0,
              ),
            )
          : const <String, int>{},
      total: response['total'] is num
          ? (response['total'] as num).toInt()
          : int.tryParse('${response['total']}') ?? 0,
      nextCursor: pagination is Map
          ? pagination['nextCursor']?.toString()
          : null,
    );
  }

  Future<void> addComment(
    String postId,
    String text, {
    String? parentCommentId,
  }) async {
    await _apiClient.post(
      '$_base/social/posts/${Uri.encodeComponent(postId)}/comments',
      accessToken: await _token(),
      body: {
        'text': text.trim(),
        if (parentCommentId != null && parentCommentId.trim().isNotEmpty)
          'parentCommentId': parentCommentId.trim(),
      },
    );
  }

  Future<void> deleteComment(String postId, String commentId) => _delete(
    '$_base/social/posts/${Uri.encodeComponent(postId)}/comments/${Uri.encodeComponent(commentId)}',
  );

  Future<
    ({
      bool reacted,
      int reactionCount,
      String? viewerReaction,
      Map<String, int> reactionSummary,
    })
  >
  toggleCommentReaction(
    String postId,
    String commentId, {
    String reactionType = 'LIKE',
  }) async {
    final response = await _apiClient.put(
      '$_base/social/posts/${Uri.encodeComponent(postId)}/comments/${Uri.encodeComponent(commentId)}/reaction',
      accessToken: await _token(),
      body: {'reactionType': reactionType.toUpperCase()},
    );
    final rawSummary = response['reactionSummary'];
    return (
      reacted: response['reacted'] == true,
      reactionCount: response['reactionCount'] is num
          ? (response['reactionCount'] as num).toInt()
          : int.tryParse('${response['reactionCount']}') ?? 0,
      viewerReaction: response['viewerReaction']?.toString(),
      reactionSummary: rawSummary is Map
          ? rawSummary.map(
              (key, value) => MapEntry(
                '$key'.toUpperCase(),
                value is num ? value.toInt() : int.tryParse('$value') ?? 0,
              ),
            )
          : const <String, int>{},
    );
  }

  Future<bool> followStatus(String userId) async {
    final response = await _apiClient.get(
      '$_base/social/follows/${Uri.encodeComponent(userId)}/status',
      accessToken: await _token(),
    );
    return response['following'] == true;
  }

  Future<Set<String>> getFollowingIds() async {
    final response = await _apiClient.get(
      '$_base/social/following',
      accessToken: await _token(),
    );
    final accounts = response['accounts'];
    if (accounts is! List) return <String>{};
    return accounts
        .whereType<Map>()
        .map((item) => item['userId']?.toString().trim() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet();
  }

  Future<void> setFollowing(String userId, bool following) async {
    final url = '$_base/social/follows/${Uri.encodeComponent(userId)}';
    if (following) {
      await _apiClient.put(url, accessToken: await _token());
    } else {
      await _delete(url);
    }
  }

  Future<void> repost(String postId, {String text = ''}) async {
    await _apiClient.post(
      '$_base/social/posts/${Uri.encodeComponent(postId)}/repost-v2',
      accessToken: await _token(),
      body: {'text': text.trim()},
    );
  }

  Future<
    ({
      bool reacted,
      int reactionCount,
      String? viewerReaction,
      Map<String, int> reactionSummary,
    })
  >
  toggleReaction(String postId, {String reactionType = 'LIKE'}) async {
    final response = await _apiClient.put(
      '$_base/social/posts/${Uri.encodeComponent(postId)}/reaction',
      accessToken: await _token(),
      body: {'reactionType': reactionType.toUpperCase()},
    );
    final rawSummary = response['reactionSummary'];
    return (
      reacted: response['reacted'] == true,
      reactionCount: response['reactionCount'] is num
          ? (response['reactionCount'] as num).toInt()
          : int.tryParse('${response['reactionCount']}') ?? 0,
      viewerReaction: response['viewerReaction']?.toString(),
      reactionSummary: rawSummary is Map
          ? rawSummary.map(
              (key, value) => MapEntry(
                '$key'.toUpperCase(),
                value is num ? value.toInt() : int.tryParse('$value') ?? 0,
              ),
            )
          : const <String, int>{},
    );
  }

  Future<void> deletePost(String postId) =>
      _delete('$_base/social/posts/${Uri.encodeComponent(postId)}');

  Future<String> shareText(SocialPost post) async {
    final response = await _apiClient.get(
      '$_base/social/posts/${Uri.encodeComponent(post.postId)}/share-intent?target=GENERIC',
      accessToken: await _token(),
    );
    final intent = response['shareIntent'];
    if (intent is Map) {
      return [
        intent['text'],
        intent['internalPath'],
      ].where((e) => e != null && e.toString().trim().isNotEmpty).join('\n\n');
    }
    return post.text;
  }

  /// Publishes a post. UAT V3-003:
  /// - [clientPostId] makes the request safe to retry: the server returns the
  ///   same post instead of creating a second one.
  /// - [existingMediaId] skips the upload on a retry when the photo or video
  ///   is already stored; [onMediaReady] hands back that ID.
  /// - [onProgress] reports 0..1 while the media uploads.
  Future<SocialPost?> createPost({
    required String text,
    Uint8List? bytes,
    String? contentType,
    String? clientPostId,
    String? existingMediaId,
    void Function(double progress)? onProgress,
    void Function(String mediaId)? onMediaReady,
  }) async {
    String? mediaId = existingMediaId;
    if (mediaId == null && bytes != null && contentType != null) {
      final upload = await _apiClient.post(
        '$_base/social/media/upload-url',
        accessToken: await _token(),
        body: {
          'mediaType': contentType.startsWith('video/') ? 'VIDEO' : 'PHOTO',
          'contentType': contentType,
          'fileSize': bytes.length,
        },
      );
      final data = Map<String, dynamic>.from(upload['upload'] as Map);
      await _putBytes(
        url: data['uploadUrl'].toString(),
        headers: Map<String, String>.from(
          (data['requiredHeaders'] as Map).map(
            (key, value) => MapEntry(key.toString(), value.toString()),
          ),
        ),
        bytes: bytes,
        contentType: contentType,
        onProgress: onProgress,
      );
      final uploadedId = data['mediaId'].toString();
      await _apiClient.post(
        '$_base/social/media',
        accessToken: await _token(),
        body: {'mediaId': uploadedId, 'objectKey': data['objectKey']},
      );
      mediaId = uploadedId;
      onMediaReady?.call(uploadedId);
    }
    onProgress?.call(1);
    final response = await _apiClient.post(
      '$_base/social/posts',
      accessToken: await _token(),
      body: {
        'text': text.trim(),
        'visibility': 'PUBLIC',
        if (clientPostId != null) 'clientPostId': clientPostId,
        'attachments': mediaId == null
            ? <dynamic>[]
            : <dynamic>[
                <String, dynamic>{'type': 'SOCIAL_MEDIA', 'id': mediaId},
              ],
      },
    );
    final post = response['post'];
    return post is Map
        ? SocialPost.fromJson(Map<String, dynamic>.from(post))
        : null;
  }

  /// Streams [bytes] to a signed S3 URL, reporting progress as it goes.
  Future<void> _putBytes({
    required String url,
    required Map<String, String> headers,
    required Uint8List bytes,
    required String contentType,
    void Function(double progress)? onProgress,
  }) async {
    final uploadClient = HttpClient();
    try {
      final request = await uploadClient.putUrl(Uri.parse(url));
      for (final entry in headers.entries) {
        // AWS's S3 presigner hoists x-amz-meta-* values into the signed URL
        // query. Sending them again as headers makes S3 reject the upload.
        if (!entry.key.toLowerCase().startsWith('x-amz-meta-')) {
          request.headers.set(entry.key, entry.value);
        }
      }
      request.headers.set(HttpHeaders.contentTypeHeader, contentType);
      request.headers.contentLength = bytes.length;
      const chunk = 64 * 1024;
      var sent = 0;
      await request.addStream(() async* {
        for (var start = 0; start < bytes.length; start += chunk) {
          final end = start + chunk > bytes.length ? bytes.length : start + chunk;
          yield bytes.sublist(start, end);
          sent = end;
          onProgress?.call(sent / bytes.length * .95);
        }
      }());
      final result = await request.close();
      final responseBytes = await result.fold<List<int>>(
        <int>[],
        (buffer, part) => buffer..addAll(part),
      );
      if (result.statusCode < 200 || result.statusCode >= 300) {
        throw ApiException(
          message:
              'Media upload failed (HTTP ${result.statusCode}). '
              '${utf8.decode(responseBytes, allowMalformed: true).trim()}',
          statusCode: result.statusCode,
        );
      }
    } finally {
      uploadClient.close(force: true);
    }
  }

  /// UAT V3-002: awards event organizers issued to this boxer.
  Future<List<SocialTrophy>> getTrophies(String userId) async {
    final response = await _apiClient.get(
      ApiEndpoints.profileTrophies(userId),
      accessToken: await _token(),
    );
    final list = response['trophies'];
    return list is List
        ? list
              .whereType<Map>()
              .map((item) => SocialTrophy.fromJson(Map<String, dynamic>.from(item)))
              .toList()
        : const <SocialTrophy>[];
  }

  /// UAT V3-005: upload and save the signed-in person's profile header.
  Future<String?> uploadCover({
    required Uint8List bytes,
    required String contentType,
  }) async {
    final prepared = await _apiClient.post(
      ApiEndpoints.profileCoverUploadUrl,
      accessToken: await _token(),
      body: {'contentType': contentType, 'sizeBytes': bytes.length},
    );
    final upload = Map<String, dynamic>.from(prepared['upload'] as Map);
    await _putBytes(
      url: upload['uploadUrl'].toString(),
      headers: Map<String, String>.from(
        (upload['requiredHeaders'] as Map? ?? const {}).map(
          (key, value) => MapEntry(key.toString(), value.toString()),
        ),
      ),
      bytes: bytes,
      contentType: contentType,
    );
    final saved = await _apiClient.put(
      ApiEndpoints.profileCover,
      accessToken: await _token(),
      body: {'objectKey': upload['objectKey']},
    );
    return saved['coverUrl']?.toString();
  }

  /// PR-UAT-V4-005: upload and save the signed-in person's own profile
  /// picture. Returns the new picture URL.
  Future<String?> uploadAvatar({
    required Uint8List bytes,
    required String contentType,
  }) async {
    final prepared = await _apiClient.post(
      ApiEndpoints.profilePhotoUploadUrl,
      accessToken: await _token(),
      body: {'contentType': contentType, 'sizeBytes': bytes.length},
    );
    final upload = Map<String, dynamic>.from(prepared['upload'] as Map);
    await _putBytes(
      url: upload['uploadUrl'].toString(),
      headers: Map<String, String>.from(
        (upload['requiredHeaders'] as Map? ?? const {}).map(
          (key, value) => MapEntry(key.toString(), value.toString()),
        ),
      ),
      bytes: bytes,
      contentType: contentType,
    );
    final saved = await _apiClient.put(
      ApiEndpoints.profilePhoto,
      accessToken: await _token(),
      body: {'objectKey': upload['objectKey']},
    );
    return saved['avatarUrl']?.toString();
  }

  /// Back to the BRIO default header.
  Future<void> removeCover() => _delete(ApiEndpoints.profileCover);

  Future<void> _delete(String url) async {
    final response = await _http.delete(
      Uri.parse(url),
      headers: {
        HttpHeaders.acceptHeader: 'application/json',
        HttpHeaders.authorizationHeader: 'Bearer ${await _token()}',
      },
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      var message = 'The item could not be deleted.';
      try {
        final body = jsonDecode(response.body);
        if (body is Map && body['message'] is String) message = body['message'];
      } catch (_) {}
      throw ApiException(message: message, statusCode: response.statusCode);
    }
  }

  Future<String> _token() async {
    final token = await SessionService.getIdToken();
    if (token == null || token.trim().isEmpty)
      throw const ApiException(
        message: 'Your session has expired.',
        statusCode: 401,
      );
    return token.trim();
  }

  void dispose() {
    _apiClient.close();
    _http.close();
  }
}
