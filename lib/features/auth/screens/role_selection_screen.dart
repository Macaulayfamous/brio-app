import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../widgets/auth_ui.dart';
import 'sign_in_screen.dart';

/// Pick one of the three roles the backend supports, then continue to email.
class RoleSelectionScreen extends StatefulWidget {
  const RoleSelectionScreen({super.key});

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  String? _selectedRole;

  void _continue() {
    final role = _selectedRole;
    if (role == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            SignInScreen(initialRole: role, isCreatingAccount: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final roles = [
      (
        'boxer',
        Icons.sports_mma_rounded,
        tr('Boxer', 'Boxeador'),
        tr(
          'Build your profile, record your fights and find sparring.',
          'Crea tu perfil, registra tus peleas y encuentra sparring.',
        ),
      ),
      (
        'trainer',
        Icons.sports_rounded,
        tr('Trainer / Gym', 'Entrenador / Gimnasio'),
        tr(
          'Manage your fighters and approve their matches.',
          'Administra a tus boxeadores y aprueba sus combates.',
        ),
      ),
      (
        'promoter',
        Icons.event_rounded,
        tr('Promoter', 'Promotor'),
        tr(
          'Create events, build fight cards and review documents.',
          'Crea eventos, arma carteleras y revisa documentos.',
        ),
      ),
    ];

    return AuthLayout(
      title: tr('Who are you?', '¿Quién eres?'),
      subtitle: tr(
        'Choose one. This sets up the right tools for you.',
        'Elige uno. Así preparamos las herramientas correctas para ti.',
      ),
      children: [
        const SizedBox(height: 26),
        for (final r in roles)
          _RoleCard(
            icon: r.$2,
            title: r.$3,
            description: r.$4,
            selected: _selectedRole == r.$1,
            onTap: () => setState(() => _selectedRole = r.$1),
          ),
      ],
      footer: BrioButton(
        label: tr('Continue', 'Continuar'),
        onPressed: _selectedRole == null ? null : _continue,
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: selected ? AppColors.primarySoft : AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.divider,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: selected ? AppColors.primary : AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  size: 22,
                  color: selected ? AppColors.white : AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BrioText(
                      title,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    BrioText(
                      description,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? AppColors.primary : AppColors.border,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
