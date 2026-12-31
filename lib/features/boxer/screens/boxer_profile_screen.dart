import '../../../core/ui/brio_ui.dart';
import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';

import '../../../core/theme/app_colors.dart';
import '../../achievements/screens/boxer/trophy_gallery_screen.dart';
import '../models/boxer_profile.dart';
import 'settings/boxer_settings_screen.dart';

class BoxerProfileScreen extends StatelessWidget {
  const BoxerProfileScreen({
    required this.profile,
    required this.onProfileUpdated,
    required this.onSignOut,
    super.key,
  });

  final BoxerProfile profile;
  final ValueChanged<BoxerProfile> onProfileUpdated;
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
      children: <Widget>[
        Row(
          children: <Widget>[
            CircleAvatar(
              radius: 36,
              backgroundColor: AppColors.primary,
              child: BrioText(
                profile.initials,
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  BrioText(
                    profile.displayName,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (profile.email.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: BrioText(
                        profile.email,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              onPressed: () async {
                final updated = await Navigator.of(context).push<BoxerProfile>(
                  MaterialPageRoute<BoxerProfile>(
                    builder: (_) => BoxerSettingsScreen(profile: profile),
                  ),
                );
                if (updated != null) onProfileUpdated(updated);
              },
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        ),
        const SizedBox(height: 28),
        _ProfileItem(label: 'Weight class', value: profile.weightClass),
        _ProfileItem(label: 'Stance', value: profile.stance),
        _ProfileItem(label: 'Experience', value: profile.experienceLevel),
        _ProfileItem(label: 'Record', value: profile.formattedRecord),
        _ProfileItem(label: 'Location', value: profile.location),
        const SizedBox(height: 22),
        Card(
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFFFFF3D6),
              foregroundColor: Color(0xFFB77900),
              child: Icon(Icons.workspace_premium_outlined),
            ),
            title: const BrioText(
              'Digital trophy gallery',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: const BrioText('Explore your BRIMX Verified achievements'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => const TrophyGalleryScreen(),
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        OutlinedButton.icon(
          onPressed: onSignOut,
          icon: const Icon(Icons.logout_rounded),
          label: const BrioOneLine('Sign out'),
        ),
      ],
    );
  }
}

class _ProfileItem extends StatelessWidget {
  const _ProfileItem({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 15),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: AppColors.divider)),
    ),
    child: Row(
      children: <Widget>[
        Flexible(
          child: BrioText(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ),
        const Spacer(),
        Flexible(
          child: BrioText(
            value.isEmpty ? 'Not set' : value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}
