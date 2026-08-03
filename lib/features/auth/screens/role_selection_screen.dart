import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import 'sign_in_screen.dart';

class RoleSelectionScreen extends StatefulWidget {
  const RoleSelectionScreen({
    super.key,
  });

  @override
  State<RoleSelectionScreen> createState() {
    return _RoleSelectionScreenState();
  }
}

class _RoleSelectionScreenState
    extends State<RoleSelectionScreen> {
  String? _selectedRole;

  void _selectRole(String value) {
    setState(() {
      _selectedRole = value;
    });
  }

  void _continue() {
    final selectedRole = _selectedRole;

    if (selectedRole == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Choose one role to continue.',
            ),
          ),
        );

      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) {
          return SignInScreen(
            initialRole: selectedRole,
            isCreatingAccount: true,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);

    final screenWidth = mediaQuery.size.width;
    final screenHeight = mediaQuery.size.height;

    final compactScreen = screenHeight < 720;

    final horizontalPadding =
        screenWidth < 370 ? 18.0 : 22.0;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  14,
                  horizontalPadding,
                  10,
                ),
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    _TopBar(
                      onBack: () {
                        Navigator.of(context).pop();
                      },
                    ),

                    SizedBox(
                      height:
                          compactScreen ? 18 : 26,
                    ),

                    Text(
                      'What best\ndescribes you?',
                      style: Theme.of(context)
                          .textTheme
                          .displayMedium
                          ?.copyWith(
                            color:
                                AppColors.textPrimary,
                            fontSize:
                                screenWidth < 370
                                    ? 32
                                    : 37,
                            fontWeight:
                                FontWeight.w700,
                            height: 0.98,
                            letterSpacing: -1.2,
                          ),
                    ),

                    const SizedBox(height: 10),

                    Text(
                      'Choose one role so we can tailor your experience.',
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(
                            color:
                                AppColors.textSecondary,
                            fontSize: 12.5,
                            height: 1.35,
                          ),
                    ),

                    SizedBox(
                      height:
                          compactScreen ? 12 : 16,
                    ),

                    Expanded(
                      child: Column(
                        children: [
                          Expanded(
                            child: _RoleOption(
                              value: 'boxer',
                              selectedValue:
                                  _selectedRole,
                              number: '01',
                              title: 'Boxer',
                              description:
                                  'Build your boxing profile, upload your record, and request matches.',
                              icon: Icons
                                  .sports_mma_rounded,
                              onSelected:
                                  _selectRole,
                            ),
                          ),

                          Expanded(
                            child: _RoleOption(
                              value: 'trainer',
                              selectedValue:
                                  _selectedRole,
                              number: '02',
                              title:
                                  'Trainer / Manager',
                              description:
                                  'Manage fighters, approve matches, and organize sparring.',
                              icon: Icons
                                  .manage_accounts_rounded,
                              onSelected:
                                  _selectRole,
                            ),
                          ),

                          Expanded(
                            child: _RoleOption(
                              value: 'gym',
                              selectedValue:
                                  _selectedRole,
                              number: '03',
                              title: 'Gym',
                              description:
                                  'Post sparring days, events, training sessions, and gym updates.',
                              icon: Icons
                                  .fitness_center_rounded,
                              onSelected:
                                  _selectRole,
                            ),
                          ),

                          Expanded(
                            child: _RoleOption(
                              value: 'promoter',
                              selectedValue:
                                  _selectedRole,
                              number: '04',
                              title: 'Promoter',
                              description:
                                  'Create tournaments, sell tickets, and manage fight cards.',
                              icon: Icons
                                  .confirmation_number_outlined,
                              onSelected:
                                  _selectRole,
                            ),
                          ),

                          Expanded(
                            child: _RoleOption(
                              value: 'fan',
                              selectedValue:
                                  _selectedRole,
                              number: '05',
                              title:
                                  'Fan / Visitor',
                              description:
                                  'Follow events, buy tickets, and shop merchandise.',
                              icon: Icons
                                  .favorite_outline_rounded,
                              onSelected:
                                  _selectRole,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            _BottomAction(
              horizontalPadding:
                  horizontalPadding,
              enabled: _selectedRole != null,
              onContinue: _continue,
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.onBack,
  });

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: onBack,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(
            minWidth: 38,
            minHeight: 38,
          ),
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: AppColors.textPrimary,
            size: 23,
          ),
        ),

        const SizedBox(width: 6),

        const Text(
          'BRIO',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            letterSpacing: 2,
          ),
        ),

        const SizedBox(width: 7),

        Container(
          width: 6,
          height: 6,
          decoration: const BoxDecoration(
            color: AppColors.gold,
            shape: BoxShape.circle,
          ),
        ),

        const Spacer(),

        const Text(
          'CHOOSE ROLE',
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 8.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }
}

class _RoleOption extends StatelessWidget {
  const _RoleOption({
    required this.value,
    required this.selectedValue,
    required this.number,
    required this.title,
    required this.description,
    required this.icon,
    required this.onSelected,
  });

  final String value;
  final String? selectedValue;
  final String number;
  final String title;
  final String description;
  final IconData icon;
  final ValueChanged<String> onSelected;

  bool get isSelected {
    return value == selectedValue;
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          onSelected(value);
        },
        child: AnimatedContainer(
          duration:
              const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(
            vertical: 7,
          ),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.surfaceWarm
                : AppColors.background,
            border: Border(
              bottom: BorderSide(
                color: isSelected
                    ? AppColors.gold
                    : AppColors.divider,
                width: isSelected ? 1.4 : 1,
              ),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 27,
                child: Text(
                  number,
                  style: TextStyle(
                    color: isSelected
                        ? AppColors.goldDark
                        : AppColors.textMuted,
                    fontSize: 8.5,
                    fontWeight:
                        FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
              ),

              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.surface,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: isSelected
                      ? AppColors.gold
                      : AppColors.textPrimary,
                  size: 18,
                ),
              ),

              const SizedBox(width: 11),

              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow:
                          TextOverflow.ellipsis,
                      style: const TextStyle(
                        color:
                            AppColors.textPrimary,
                        fontSize: 14.5,
                        fontWeight:
                            FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 2),

                    Text(
                      description,
                      maxLines: 1,
                      overflow:
                          TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors
                            .textSecondary,
                        fontSize: 10.3,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              AnimatedContainer(
                duration:
                    const Duration(milliseconds: 180),
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.gold
                      : AppColors.background,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected
                        ? AppColors.gold
                        : AppColors.border,
                    width: 1.1,
                  ),
                ),
                child: isSelected
                    ? const Icon(
                        Icons.check_rounded,
                        color: AppColors.primary,
                        size: 12,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomAction extends StatelessWidget {
  const _BottomAction({
    required this.horizontalPadding,
    required this.enabled,
    required this.onContinue,
  });

  final double horizontalPadding;
  final bool enabled;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        10,
        horizontalPadding,
        13,
      ),
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(
          top: BorderSide(
            color: AppColors.divider,
          ),
        ),
      ),
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: ElevatedButton(
          onPressed:
              enabled ? onContinue : null,
          style: ElevatedButton.styleFrom(
            elevation: 0,
            backgroundColor:
                AppColors.primary,
            foregroundColor:
                AppColors.white,
            disabledBackgroundColor:
                AppColors.surfaceMuted,
            disabledForegroundColor:
                AppColors.textMuted,
            shape: RoundedRectangleBorder(
              borderRadius:
                  BorderRadius.circular(8),
            ),
          ),
          child: Row(
            mainAxisAlignment:
                MainAxisAlignment.center,
            children: [
              const Text(
                'Continue',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 10),
              Icon(
                Icons.arrow_forward_rounded,
                color: enabled
                    ? AppColors.gold
                    : AppColors.textMuted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}