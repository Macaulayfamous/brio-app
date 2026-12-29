import 'package:flutter/material.dart';

import '../localization/app_locale.dart';

enum AppSnackType { success, error, warning, info }

/// Brio's one snackbar: a dark navy card with a coloured status icon, a bold
/// title, an optional line of detail, an optional action and a thin line that
/// shows how long it stays. Every message in the app goes through here.
class AppSnackbar {
  AppSnackbar._();

  static void show(
    BuildContext context, {
    required String message,
    AppSnackType type = AppSnackType.info,
    String? title,
    String? actionLabel,
    VoidCallback? onAction,
    Duration? duration,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final text = cleanMessage(message);
    if (text.isEmpty && (title == null || title.trim().isEmpty)) return;
    final shown = duration ?? _durationFor(text, title, type);

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          elevation: 0,
          duration: shown,
          backgroundColor: Colors.transparent,
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 14),
          padding: EdgeInsets.zero,
          dismissDirection: DismissDirection.horizontal,
          content: _SnackbarCard(
            message: text,
            title: title,
            type: type,
            duration: shown,
            actionLabel: actionLabel,
            onAction: onAction,
          ),
        ),
      );
  }

  static void success(BuildContext context, {required String message, String? title, String? actionLabel, VoidCallback? onAction}) =>
      show(context, message: message, title: title, type: AppSnackType.success, actionLabel: actionLabel, onAction: onAction);

  static void error(BuildContext context, {required String message, String? title, String? actionLabel, VoidCallback? onAction}) =>
      show(context, message: message, title: title, type: AppSnackType.error, actionLabel: actionLabel, onAction: onAction);

  static void warning(BuildContext context, {required String message, String? title, String? actionLabel, VoidCallback? onAction}) =>
      show(context, message: message, title: title, type: AppSnackType.warning, actionLabel: actionLabel, onAction: onAction);

  static void info(BuildContext context, {required String message, String? title, String? actionLabel, VoidCallback? onAction}) =>
      show(context, message: message, title: title, type: AppSnackType.info, actionLabel: actionLabel, onAction: onAction);

  /// Picks the look from the message itself (used where one helper shows both
  /// good news and problems).
  static void auto(BuildContext context, {required String message}) =>
      show(context, message: message, type: guessType(message));

  /// "ApiException: Something" -> "Something".
  static String cleanMessage(String value) => value
      .replaceFirst(RegExp(r'^(ApiException|Exception|HttpException|FormatException)\s*:\s*'), '')
      .trim();

  static AppSnackType guessType(String message) {
    final m = message.toLowerCase();
    const errors = [
      'could not', "couldn't", 'cannot', "can't", 'failed', 'error', 'invalid', 'unable',
      'not available', 'no longer', 'not allowed', 'denied', 'expired', 'wrong', 'too large',
      'must be', 'is required', 'are required', 'please select', 'please enter', 'enter a',
      'select an', 'select a ', 'try again', 'exception',
      'no se pudo', 'error', 'inválid', 'no disponible', 'ya no', 'no permitido', 'obligatori',
      'debe ser', 'selecciona', 'ingresa', 'intenta de nuevo', 'falló',
    ];
    const warnings = ['waiting', 'pending', 'approval needed', 'first', 'pendiente', 'espera', 'primero'];
    const good = [
      'sent', 'saved', 'created', 'deleted', 'removed', 'accepted', 'approved', 'published',
      'submitted', 'updated', 'uploaded', 'confirmed', 'completed', 'reposted', 'copied',
      'issued', 'registered', 'withdrawn', 'blocked', 'unblocked', 'connected', 'you are now',
      'enviad', 'guardad', 'cread', 'eliminad', 'aceptad', 'aprobad', 'publicad', 'actualizad',
      'subid', 'confirmad', 'completad', 'republicad', 'copiad', 'emitid', 'registrad',
      'retirad', 'bloquead', 'conectad', 'ahora eres', 'listo',
    ];
    if (errors.any(m.contains)) return AppSnackType.error;
    if (good.any(m.contains)) return AppSnackType.success;
    if (warnings.any(m.contains)) return AppSnackType.warning;
    return AppSnackType.info;
  }

  static Duration _durationFor(String message, String? title, AppSnackType type) {
    final words = '${title ?? ''} $message'.trim().split(RegExp(r'\s+')).length;
    final ms = 2600 + words * 180 + (type == AppSnackType.error ? 900 : 0);
    return Duration(milliseconds: ms.clamp(3000, 7000));
  }
}

class _SnackbarCard extends StatelessWidget {
  const _SnackbarCard({
    required this.message,
    required this.type,
    required this.duration,
    this.title,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? title;
  final AppSnackType type;
  final Duration duration;
  final String? actionLabel;
  final VoidCallback? onAction;

  static const _navy = Color(0xFF0B1730);
  static const _detail = Color(0xFFA9B3C7);
  static const _close = Color(0xFF6E7A93);

  @override
  Widget build(BuildContext context) {
    final s = _styleFor(type);
    final hasTitle = title != null && title!.trim().isNotEmpty;
    final heading = hasTitle ? title!.trim() : message;
    final detail = hasTitle ? message : '';
    final hasAction = actionLabel != null && actionLabel!.trim().isNotEmpty && onAction != null;

    return Semantics(
      liveRegion: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            color: _navy,
            boxShadow: [BoxShadow(color: Color(0x380B1730), blurRadius: 30, offset: Offset(0, 14))],
          ),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(13, 13, 8, 15),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: s.color.withValues(alpha: .16), shape: BoxShape.circle),
                      child: Icon(s.icon, color: s.color, size: 19),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          BrioText(
                            heading,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              height: 1.3,
                            ),
                          ),
                          if (detail.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            BrioText(
                              detail,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: _detail, fontSize: 11.5, height: 1.4, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (hasAction) ...[
                      const SizedBox(width: 8),
                      Material(
                        color: Colors.white.withValues(alpha: .08),
                        borderRadius: BorderRadius.circular(9),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(9),
                          onTap: () {
                            ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
                            onAction!();
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            child: BrioText(
                              actionLabel!,
                              style: TextStyle(color: s.color, fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ),
                    ],
                    IconButton(
                      onPressed: () => ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar(),
                      icon: const Icon(Icons.close_rounded, size: 17, color: _close),
                      visualDensity: VisualDensity.compact,
                      tooltip: tr('Close', 'Cerrar'),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 1, end: 0),
                  duration: duration,
                  builder: (_, value, __) => Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: value,
                      child: Container(
                        height: 2.5,
                        decoration: BoxDecoration(color: s.color, borderRadius: BorderRadius.circular(2)),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  _SnackStyle _styleFor(AppSnackType type) {
    switch (type) {
      case AppSnackType.success:
        return const _SnackStyle(Icons.check_rounded, Color(0xFF3DD68C));
      case AppSnackType.error:
        return const _SnackStyle(Icons.priority_high_rounded, Color(0xFFFF7385));
      case AppSnackType.warning:
        return const _SnackStyle(Icons.schedule_rounded, Color(0xFFF2B32A));
      case AppSnackType.info:
        return const _SnackStyle(Icons.info_outline_rounded, Color(0xFF8EA8FF));
    }
  }
}

class _SnackStyle {
  const _SnackStyle(this.icon, this.color);
  final IconData icon;
  final Color color;
}
