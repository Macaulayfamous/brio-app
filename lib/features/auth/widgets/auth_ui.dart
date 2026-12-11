import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/ui/brio_art.dart';
import '../../../core/ui/responsive.dart';

export '../../../core/ui/brio_art.dart' show BrioMark;

/// Building blocks for the sign-in flow, matching the approved design:
/// a back button and the Brio mark on top, a bold title with one line of
/// help text, the form, and the main action pinned at the bottom. Nothing
/// on these screens scrolls unless the keyboard needs the space.

/// The official B mark lives in core/ui/brio_art.dart (BrioMark).

class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    required this.footer,
    this.showBack = true,
    this.art = false,
  });

  final String title;

  /// Either a String or a widget (for rich text such as the email + Change).
  final Object subtitle;
  final List<Widget> children;
  final Widget footer;
  final bool showBack;

  /// Kept for existing call sites. UAT V3-001: the streak art is gone from
  /// sign-in; every auth screen now leads with the large official B.
  final bool art;

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: AppColors.white,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Row(
                children: [
                  if (showBack)
                    AuthBackButton(
                      onTap: () => Navigator.of(context).maybePop(),
                    )
                  else
                    const SizedBox(width: 42, height: 42),
                  const Spacer(),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(24, 6, 24, 24),
                    child: BrioMaxWidth(
                      maxWidth: 480,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // UAT V3-001: the approved B, large and centred,
                          // on every login / registration screen. It steps
                          // down while the keyboard is open so the fields
                          // stay in view.
                          Center(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              width: keyboardOpen ? 64 : 124,
                              height: keyboardOpen ? 64 : 124,
                              child: const BrioMark(),
                            ),
                          ),
                          SizedBox(height: keyboardOpen ? 14 : 26),
                          BrioText(title, style: authTitleStyle),
                          const SizedBox(height: 10),
                          if (subtitle is String)
                            BrioText(subtitle as String, style: authSubStyle)
                          else
                            subtitle as Widget,
                          ...children,
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: BrioMaxWidth(maxWidth: 480, child: footer),
            ),
          ],
        ),
      ),
    );
  }
}

const TextStyle authTitleStyle = TextStyle(
  color: AppColors.textPrimary,
  fontSize: 30,
  fontWeight: FontWeight.w800,
  letterSpacing: -.8,
  height: 1.12,
);

const TextStyle authSubStyle = TextStyle(
  color: AppColors.textSecondary,
  fontSize: 14,
  height: 1.55,
);

class AuthBackButton extends StatelessWidget {
  const AuthBackButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: AppColors.divider),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: const SizedBox(
        width: 42,
        height: 42,
        child: Icon(
          Icons.chevron_left_rounded,
          color: AppColors.textPrimary,
          size: 24,
        ),
      ),
    ),
  );
}

/// Full-width 54px primary button with a loading state.
class BrioButton extends StatelessWidget {
  const BrioButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.outlined = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final child = loading
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: outlined ? AppColors.primary : AppColors.white,
            ),
          )
        : BrioText(
            label,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          );
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: outlined
          ? OutlinedButton(
              onPressed: enabled ? onPressed : null,
              style: OutlinedButton.styleFrom(
                backgroundColor: AppColors.white,
                foregroundColor: AppColors.textPrimary,
                side: const BorderSide(color: AppColors.divider),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: child,
            )
          : ElevatedButton(
              onPressed: enabled ? onPressed : null,
              style: ElevatedButton.styleFrom(
                disabledBackgroundColor: loading
                    ? AppColors.primary
                    : AppColors.primary.withValues(alpha: .4),
              ),
              child: child,
            ),
    );
  }
}

/// Small label above a field ("Email").
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: BrioText(
      text,
      style: const TextStyle(
        color: AppColors.textSecondary,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
