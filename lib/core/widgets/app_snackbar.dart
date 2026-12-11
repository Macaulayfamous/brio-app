import 'package:flutter/material.dart';

import '../localization/app_locale.dart';
import '../theme/app_colors.dart';

enum AppSnackType { success, error, warning, info }

class AppSnackbar {
  AppSnackbar._();

  static void show(
    BuildContext context, {
    required String message,
    AppSnackType type = AppSnackType.info,
    String? title,
    Duration duration = const Duration(seconds: 3),
  }) {
    final messenger = ScaffoldMessenger.of(context);

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,

          elevation: 0,

          duration: duration,

          backgroundColor: Colors.transparent,

          margin: const EdgeInsets.fromLTRB(16, 0, 16, 18),

          padding: EdgeInsets.zero,

          content: _SnackbarContent(message: message, title: title, type: type),
        ),
      );
  }

  static void success(
    BuildContext context, {
    required String message,
    String? title,
  }) {
    show(context, message: message, title: title, type: AppSnackType.success);
  }

  static void error(
    BuildContext context, {
    required String message,
    String? title,
  }) {
    show(context, message: message, title: title, type: AppSnackType.error);
  }

  static void warning(
    BuildContext context, {
    required String message,
    String? title,
  }) {
    show(context, message: message, title: title, type: AppSnackType.warning);
  }

  static void info(
    BuildContext context, {
    required String message,
    String? title,
  }) {
    show(context, message: message, title: title, type: AppSnackType.info);
  }
}

class _SnackbarContent extends StatelessWidget {
  const _SnackbarContent({
    required this.message,
    required this.type,
    this.title,
  });

  final String message;

  final String? title;

  final AppSnackType type;

  @override
  Widget build(BuildContext context) {
    final style = _styleForType(type);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),

      decoration: BoxDecoration(
        color: AppColors.white,

        borderRadius: BorderRadius.circular(14),

        border: Border.all(color: style.borderColor),

        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),

            blurRadius: 20,

            offset: Offset(0, 8),
          ),
        ],
      ),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Container(
            width: 38,

            height: 38,

            decoration: BoxDecoration(
              color: style.iconBackground,

              borderRadius: BorderRadius.circular(10),
            ),

            alignment: Alignment.center,

            child: Icon(style.icon, color: style.iconColor, size: 19),
          ),

          const SizedBox(width: 11),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                if (title != null && title!.trim().isNotEmpty) ...[
                  BrioText(
                    title!,

                    style: const TextStyle(
                      color: AppColors.textPrimary,

                      fontSize: 12.5,

                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  const SizedBox(height: 3),
                ],

                BrioText(
                  message,

                  style: const TextStyle(
                    color: AppColors.textSecondary,

                    fontSize: 11.5,

                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          GestureDetector(
            onTap: () {
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
            },

            child: const Padding(
              padding: EdgeInsets.all(2),

              child: Icon(
                Icons.close_rounded,

                color: AppColors.textMuted,

                size: 17,
              ),
            ),
          ),
        ],
      ),
    );
  }

  _SnackStyle _styleForType(AppSnackType type) {
    switch (type) {
      case AppSnackType.success:
        return const _SnackStyle(
          icon: Icons.check_circle_outline_rounded,

          iconColor: AppColors.success,

          iconBackground: AppColors.successSoft,

          borderColor: Color(0xFFD8EEE3),
        );

      case AppSnackType.error:
        return const _SnackStyle(
          icon: Icons.error_outline_rounded,

          iconColor: AppColors.error,

          iconBackground: AppColors.errorSoft,

          borderColor: Color(0xFFF3D7DC),
        );

      case AppSnackType.warning:
        return const _SnackStyle(
          icon: Icons.warning_amber_rounded,

          iconColor: AppColors.warning,

          iconBackground: AppColors.warningSoft,

          borderColor: Color(0xFFF0E2B2),
        );

      case AppSnackType.info:
        return const _SnackStyle(
          icon: Icons.info_outline_rounded,

          iconColor: AppColors.blueDark,

          iconBackground: AppColors.blueSoft,

          borderColor: Color(0xFFD9E2F3),
        );
    }
  }
}

class _SnackStyle {
  const _SnackStyle({
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.borderColor,
  });

  final IconData icon;

  final Color iconColor;

  final Color iconBackground;

  final Color borderColor;
}
