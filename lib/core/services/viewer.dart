import 'package:flutter/foundation.dart';

/// Who is signed in, set once by the role home screen. Lets any screen open
/// "my profile" or know whether a profile belongs to the viewer.
class Viewer {
  Viewer._();

  static String userId = '';
  static String role = '';
  static String displayName = '';
  static String? avatarUrl;

  static void set({
    required String userId,
    required String role,
    required String displayName,
    String? avatarUrl,
  }) {
    Viewer.userId = userId;
    Viewer.role = role.trim().toUpperCase();
    Viewer.displayName = displayName;
    Viewer.avatarUrl = avatarUrl;
  }

  /// Bumped when the signed-in person changes their profile picture, so
  /// every screen showing it can refresh (PR-UAT-V4-005).
  static final ValueNotifier<int> avatarRevision = ValueNotifier<int>(0);

  static void updateAvatar(String? url) {
    avatarUrl = url;
    avatarRevision.value++;
  }

  static bool isMe(String otherUserId) =>
      userId.isNotEmpty && otherUserId == userId;
}
