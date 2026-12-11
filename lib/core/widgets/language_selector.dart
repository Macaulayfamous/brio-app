import 'package:flutter/material.dart';

import '../localization/app_locale.dart';
import '../theme/app_colors.dart';

class LanguageSelectorTile extends StatelessWidget {
  const LanguageSelectorTile({
    super.key,
    this.compact = false,
    this.onDark = false,
  });

  final bool compact;

  /// White text for use on the navy hero.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final controller = AppLocaleController.instance;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        if (compact) {
          final fg = onDark ? AppColors.white : AppColors.textPrimary;
          final dim = fg.withValues(alpha: .55);
          return InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => showLanguageSelector(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: onDark
                  ? null
                  : BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.divider),
                    ),
              child: Text.rich(
                TextSpan(
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                  children: [
                    TextSpan(
                      text: 'EN',
                      style: TextStyle(color: controller.isSpanish ? dim : fg),
                    ),
                    TextSpan(
                      text: ' · ',
                      style: TextStyle(color: dim),
                    ),
                    TextSpan(
                      text: 'ES',
                      style: TextStyle(color: controller.isSpanish ? fg : dim),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return Material(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: () => showLanguageSelector(context),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.divider),
              ),
              child: Row(
                children: [
                  const Icon(Icons.translate_rounded, color: AppColors.primary),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        BrioText(
                          tr('Language', 'Idioma'),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 3),
                        BrioText(
                          controller.isSpanish ? 'Español (México)' : 'English',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

Future<void> showLanguageSelector(BuildContext context) async {
  final controller = AppLocaleController.instance;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BrioText(
              tr('Choose your language', 'Elige tu idioma'),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 5),
            BrioText(
              tr(
                'You can change this at any time.',
                'Puedes cambiarlo en cualquier momento.',
              ),
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 18),
            _LanguageChoice(
              label: 'Español (México)',
              selected: controller.isSpanish,
              onTap: () async {
                await controller.setLanguage('es');
                if (sheetContext.mounted) Navigator.pop(sheetContext);
              },
            ),
            const SizedBox(height: 10),
            _LanguageChoice(
              label: 'English',
              selected: !controller.isSpanish,
              onTap: () async {
                await controller.setLanguage('en');
                if (sheetContext.mounted) Navigator.pop(sheetContext);
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class _LanguageChoice extends StatelessWidget {
  const _LanguageChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? AppColors.goldDark : AppColors.border,
        ),
      ),
      tileColor: selected ? AppColors.goldSoft : AppColors.surface,
      leading: Icon(
        Icons.language_rounded,
        color: selected ? AppColors.goldDark : AppColors.textSecondary,
      ),
      title: BrioText(
        label,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      trailing: selected
          ? const Icon(Icons.check_circle_rounded, color: AppColors.goldDark)
          : const Icon(Icons.circle_outlined, color: AppColors.textMuted),
    );
  }
}
