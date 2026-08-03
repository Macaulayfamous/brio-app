import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import 'role_selection_screen.dart';
import 'sign_in_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({
    super.key,
  });

  void _openRoleSelection(
    BuildContext context,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) {
          return const RoleSelectionScreen();
        },
      ),
    );
  }

  void _openSignIn(
    BuildContext context,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) {
          return const SignInScreen();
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
        screenWidth < 370 ? 20.0 : 26.0;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                physics:
                    const BouncingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  compactScreen ? 18 : 24,
                  horizontalPadding,
                  32,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight:
                        screenHeight -
                        mediaQuery.padding.top -
                        mediaQuery.padding.bottom -
                        190,
                  ),
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      const _Header(),

                      SizedBox(
                        height:
                            compactScreen ? 54 : 78,
                      ),

                      const _BoxingMark(),

                      SizedBox(
                        height:
                            compactScreen ? 44 : 62,
                      ),

                      Text(
                        'Your boxing\ncareer starts here.',
                        style: Theme.of(context)
                            .textTheme
                            .displayMedium
                            ?.copyWith(
                              color:
                                  AppColors.textPrimary,
                              fontSize:
                                  screenWidth < 370
                                      ? 39
                                      : 46,
                              fontWeight:
                                  FontWeight.w700,
                              height: 0.98,
                              letterSpacing: -1.6,
                            ),
                      ),

                      const SizedBox(height: 20),

                      ConstrainedBox(
                        constraints:
                            const BoxConstraints(
                          maxWidth: 420,
                        ),
                        child: Text(
                          'Find opponents, connect with trainers and build your boxing profile.',
                          style: Theme.of(context)
                              .textTheme
                              .bodyLarge
                              ?.copyWith(
                                color: AppColors
                                    .textSecondary,
                                fontSize: 15,
                                height: 1.5,
                              ),
                        ),
                      ),

                      SizedBox(
                        height:
                            compactScreen ? 34 : 46,
                      ),

                      const _SimpleFeatureLine(),

                      SizedBox(
                        height:
                            compactScreen ? 24 : 38,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            _BottomActions(
              horizontalPadding:
                  horizontalPadding,
              onCreateProfile: () {
                _openRoleSelection(context);
              },
              onSignIn: () {
                _openSignIn(context);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Text(
          'BRIO',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: 2.2,
          ),
        ),

        const SizedBox(width: 8),

        Container(
          width: 7,
          height: 7,
          decoration: const BoxDecoration(
            color: AppColors.gold,
            shape: BoxShape.circle,
          ),
        ),

        const Spacer(),

        const Text(
          'BOXING COMMUNITY',
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 9,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.3,
          ),
        ),
      ],
    );
  }
}

class _BoxingMark extends StatelessWidget {
  const _BoxingMark();

  @override
  Widget build(BuildContext context) {
    final width =
        MediaQuery.sizeOf(context).width;

    final artworkHeight =
        width < 370 ? 145.0 : 175.0;

    return SizedBox(
      width: double.infinity,
      height: artworkHeight,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: const _RingLinePainter(),
            ),
          ),

          Container(
            width: width < 370 ? 94 : 108,
            height: width < 370 ? 94 : 108,
            decoration: BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary
                      .withValues(
                    alpha: 0.10,
                  ),
                  blurRadius: 30,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: const Icon(
              Icons.sports_mma_rounded,
              color: AppColors.white,
              size: 47,
            ),
          ),

          Positioned(
            right: width < 370 ? 58 : 82,
            top: 17,
            child: Container(
              width: 14,
              height: 14,
              decoration: const BoxDecoration(
                color: AppColors.gold,
                shape: BoxShape.circle,
              ),
            ),
          ),

          Positioned(
            left: width < 370 ? 53 : 75,
            bottom: 21,
            child: Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                color: AppColors.gold,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RingLinePainter extends CustomPainter {
  const _RingLinePainter();

  @override
  void paint(
    Canvas canvas,
    Size size,
  ) {
    final subtleLine = Paint()
      ..color = AppColors.divider
      ..strokeWidth = 1;

    final goldLine = Paint()
      ..color = AppColors.gold.withValues(
        alpha: 0.55,
      )
      ..strokeWidth = 1.4;

    final centerY = size.height / 2;

    canvas.drawLine(
      Offset(0, centerY - 34),
      Offset(size.width, centerY - 34),
      subtleLine,
    );

    canvas.drawLine(
      Offset(0, centerY),
      Offset(size.width, centerY),
      subtleLine,
    );

    canvas.drawLine(
      Offset(0, centerY + 34),
      Offset(size.width, centerY + 34),
      subtleLine,
    );

    canvas.drawLine(
      Offset(size.width * 0.08, size.height),
      Offset(size.width * 0.37, 0),
      goldLine,
    );

    canvas.drawLine(
      Offset(size.width * 0.92, size.height),
      Offset(size.width * 0.63, 0),
      goldLine,
    );
  }

  @override
  bool shouldRepaint(
    covariant CustomPainter oldDelegate,
  ) {
    return false;
  }
}

class _SimpleFeatureLine extends StatelessWidget {
  const _SimpleFeatureLine();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        Divider(
          height: 1,
          color: AppColors.divider,
        ),

        SizedBox(height: 18),

        Row(
          children: [
            Expanded(
              child: _FeatureLabel(
                icon:
                    Icons.sports_mma_outlined,
                label: 'Opponents',
              ),
            ),

            _VerticalDivider(),

            Expanded(
              child: _FeatureLabel(
                icon:
                    Icons.fitness_center_rounded,
                label: 'Trainers',
              ),
            ),

            _VerticalDivider(),

            Expanded(
              child: _FeatureLabel(
                icon:
                    Icons.workspace_premium_outlined,
                label: 'Career',
              ),
            ),
          ],
        ),

        SizedBox(height: 18),

        Divider(
          height: 1,
          color: AppColors.divider,
        ),
      ],
    );
  }
}

class _FeatureLabel extends StatelessWidget {
  const _FeatureLabel({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(
          icon,
          color: AppColors.goldDark,
          size: 21,
        ),

        const SizedBox(height: 8),

        Text(
          label,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _VerticalDivider extends StatelessWidget {
  const _VerticalDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 35,
      color: AppColors.divider,
    );
  }
}

class _BottomActions extends StatelessWidget {
  const _BottomActions({
    required this.horizontalPadding,
    required this.onCreateProfile,
    required this.onSignIn,
  });

  final double horizontalPadding;
  final VoidCallback onCreateProfile;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        14,
        horizontalPadding,
        18,
      ),
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(
          top: BorderSide(
            color: AppColors.divider,
          ),
        ),
      ),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            height: 55,
            child: ElevatedButton(
              onPressed: onCreateProfile,
              style: ElevatedButton.styleFrom(
                elevation: 0,
                backgroundColor:
                    AppColors.primary,
                foregroundColor:
                    AppColors.white,
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(8),
                ),
              ),
              child: const Row(
                mainAxisAlignment:
                    MainAxisAlignment.center,
                children: [
                  Text(
                    'Create your profile',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  SizedBox(width: 10),

                  Icon(
                    Icons.arrow_forward_rounded,
                    color: AppColors.gold,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 8),

          TextButton(
            onPressed: onSignIn,
            style: TextButton.styleFrom(
              foregroundColor:
                  AppColors.textPrimary,
            ),
            child: const Text(
              'I already have an account',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}