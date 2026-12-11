import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/localization/app_locale.dart';
import '../../../../core/widgets/language_selector.dart';
import '../../models/boxer_profile.dart';
import 'sparring_settings_screen.dart';

class BoxerSettingsScreen extends StatelessWidget {
  const BoxerSettingsScreen({required this.profile, super.key});

  final BoxerProfile profile;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: AppColors.background,
        elevation: 0,
        title: BrioText(
          tr('Settings', 'Configuración'),
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 30),
        children: [
          _SettingsSectionTitle(title: tr('Profile', 'Perfil')),

          const SizedBox(height: 10),

          _SettingsSectionTitle(title: tr('Services', 'Servicios')),

          const SizedBox(height: 10),

          _SettingsTile(
            icon: Icons.sports_mma_rounded,
            title: tr('Sparring settings', 'Configuración de sparring'),
            subtitle: tr(
              'Manage price, rounds and sparring availability',
              'Administra precio, rounds y disponibilidad',
            ),
            iconBackground: AppColors.goldSoft,
            iconColor: AppColors.goldDark,
            onTap: () async {
              final updated = await Navigator.of(context).push<BoxerProfile>(
                MaterialPageRoute(
                  builder: (_) {
                    return SparringSettingsScreen(profile: profile);
                  },
                ),
              );

              if (updated != null && context.mounted) {
                Navigator.of(context).pop(updated);
              }
            },
          ),

          const SizedBox(height: 24),

          _SettingsSectionTitle(title: tr('Language', 'Idioma')),

          const SizedBox(height: 10),

          const LanguageSelectorTile(),
        ],
      ),
    );
  }
}

class _SettingsSectionTitle extends StatelessWidget {
  const _SettingsSectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return BrioText(
      title,
      style: const TextStyle(
        color: AppColors.textSecondary,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.iconBackground,
    required this.iconColor,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  final Color iconBackground;
  final Color iconColor;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,

      borderRadius: BorderRadius.circular(12),

      child: InkWell(
        onTap: onTap,

        borderRadius: BorderRadius.circular(12),

        child: Container(
          padding: const EdgeInsets.all(14),

          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),

            border: Border.all(color: AppColors.border),
          ),

          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,

                decoration: BoxDecoration(
                  color: iconBackground,

                  borderRadius: BorderRadius.circular(10),
                ),

                alignment: Alignment.center,

                child: Icon(icon, color: iconColor, size: 21),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    BrioText(
                      title,

                      style: const TextStyle(
                        color: AppColors.textPrimary,

                        fontSize: 13.5,

                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 4),

                    BrioText(
                      subtitle,

                      style: const TextStyle(
                        color: AppColors.textSecondary,

                        fontSize: 11,

                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              const Icon(
                Icons.arrow_forward_ios_rounded,

                size: 14,

                color: AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
