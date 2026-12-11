import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../models/social_post.dart';
import 'social_service.dart';

enum PostUploadStatus { posting, posted, failed }

/// One post on its way to the server.
class PostUploadJob {
  PostUploadJob({
    required this.clientPostId,
    required this.text,
    this.bytes,
    this.contentType,
  });

  /// Sent with every attempt so the server never stores the post twice.
  final String clientPostId;
  final String text;
  final Uint8List? bytes;
  final String? contentType;

  /// Set once the media is stored, so a retry does not upload it again.
  String? mediaId;

  PostUploadStatus status = PostUploadStatus.posting;
  double progress = 0;
  String? error;

  bool get isVideo => contentType?.startsWith('video/') ?? false;
  bool get hasImage => bytes != null && !isVideo;
}

/// UAT V3-003 + background posting: tapping Share closes the composer at
/// once. The post uploads here while the person keeps using the app; a small
/// bar at the top shows progress, then "Posted". If it really fails, the
/// post (text and media) is kept so it can be retried or discarded. Every
/// attempt carries the same client post ID, so retries and slow networks
/// can never create duplicates.
class PostUploadController extends ChangeNotifier {
  PostUploadController._();

  static final PostUploadController instance = PostUploadController._();

  final SocialService _service = SocialService();
  final List<PostUploadJob> _jobs = <PostUploadJob>[];
  final StreamController<SocialPost> _created =
      StreamController<SocialPost>.broadcast();

  List<PostUploadJob> get jobs => List.unmodifiable(_jobs);

  /// The most recent job, which the status bar shows.
  PostUploadJob? get current => _jobs.isEmpty ? null : _jobs.last;

  /// Posts the server confirmed; feeds insert them at the top.
  Stream<SocialPost> get created => _created.stream;

  /// Queues a new post and starts uploading it straight away.
  PostUploadJob submit({
    required String text,
    Uint8List? bytes,
    String? contentType,
  }) {
    final job = PostUploadJob(
      clientPostId: _uuid(),
      text: text.trim(),
      bytes: bytes,
      contentType: contentType,
    );
    _jobs.add(job);
    notifyListeners();
    unawaited(_run(job));
    return job;
  }

  void retry(PostUploadJob job) {
    if (job.status != PostUploadStatus.failed) return;
    job
      ..status = PostUploadStatus.posting
      ..error = null
      ..progress = job.mediaId != null ? 1 : 0;
    notifyListeners();
    unawaited(_run(job));
  }

  void discard(PostUploadJob job) {
    _jobs.remove(job);
    notifyListeners();
  }

  Future<void> _run(PostUploadJob job) async {
    try {
      final post = await _service.createPost(
        text: job.text,
        bytes: job.bytes,
        contentType: job.contentType,
        clientPostId: job.clientPostId,
        existingMediaId: job.mediaId,
        onMediaReady: (id) => job.mediaId = id,
        onProgress: (value) {
          job.progress = value.clamp(0, 1).toDouble();
          notifyListeners();
        },
      );
      job
        ..status = PostUploadStatus.posted
        ..progress = 1;
      notifyListeners();
      if (post != null) _created.add(post);
      // "Posted" stays briefly, then the bar goes away.
      await Future<void>.delayed(const Duration(milliseconds: 2400));
      _jobs.remove(job);
      notifyListeners();
    } catch (error) {
      job
        ..status = PostUploadStatus.failed
        ..error = error is ApiException ? error.message : '$error';
      notifyListeners();
    }
  }

  static String _uuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int from, int to) => bytes
        .sublist(from, to)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
  }
}
