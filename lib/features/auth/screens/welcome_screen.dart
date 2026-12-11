import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/ui/brio_art.dart';
import '../../../core/widgets/language_selector.dart';
import '../widgets/auth_ui.dart';
import 'role_selection_screen.dart';
import 'sign_in_screen.dart';

/// First screen: blue hero with the large BRIO B and gold streaks, then a white
/// panel with one headline, one line and two actions.
///
/// Phones (portrait): hero on top, white panel at the bottom.
/// Landscape / wide screens: hero on the left, panel on the right.
/// Very short screens: the panel scrolls instead of overflowing.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    // White status-bar icons on the navy hero (the Android navigation bar is
    // left untouched).
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final h = constraints.maxHeight;
            final wide = w > h && w >= 600;
            if (wide) {
              return Row(
                children: [
                  const Expanded(child: _Hero()),
                  Expanded(
                    child: SafeArea(
                      left: false,
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(32),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 440),
                            child: _Panel(onOpen: _open),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }
            // Short portrait screens (small phones, split screen): scroll
            // instead of squeezing the hero to nothing.
            if (h < 600) {
              return SingleChildScrollView(
                child: Column(
                  children: [
                    const SizedBox(height: 230, child: _Hero()),
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
                        child: _Panel(onOpen: _open),
                      ),
                    ),
                  ],
                ),
              );
            }
            return Column(
              children: [
                const Expanded(child: _Hero()),
                Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(color: AppColors.white),
                  child: SafeArea(
                    top: false,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(26, 28, 26, 18),
                          child: _Panel(onOpen: _open),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    // UAT V3-001: the approved BRIO B, large, over blue with gold light
    // streaks. No ring, no gloves.
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: brioHeroGradient),
      child: Stack(
        children: [
          const Positioned.fill(child: BrioLineArt(motif: BrioArtMotif.ring)),
          Positioned.fill(
            child: SafeArea(
              bottom: false,
              child: LayoutBuilder(
                builder: (context, c) {
                  final size = (c.biggest.shortestSide * .74).clamp(
                    150.0,
                    300.0,
                  );
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: SizedBox(
                        width: size,
                        height: size,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // Soft light behind the B so the blue half
                            // stays clear on the blue panel.
                            DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    Colors.white.withValues(alpha: .20),
                                    Colors.white.withValues(alpha: 0),
                                  ],
                                ),
                              ),
                              child: SizedBox(width: size, height: size),
                            ),
                            BrioMark(size: size * .86),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.white.withValues(alpha: .35),
                    ),
                  ),
                  child: const LanguageSelectorTile(
                    compact: true,
                    onDark: true,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.onOpen});

  final void Function(BuildContext, Widget) onOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BrioText(
          // UAT V3-004: approved copy, exact text.
          tr(
            'Your journey to greatness starts here.',
            'Tu camino a la grandeza comienza aquí.',
          ),
          style: authTitleStyle,
        ),
        const SizedBox(height: 10),
        BrioText(
          tr(
            'Connect with athletes, coaches, and opportunities that take you further.',
            'Conecta con atletas, entrenadores y oportunidades que te llevan más lejos.',
          ),
          style: authSubStyle,
        ),
        const SizedBox(height: 28),
        BrioButton(
          label: tr('Create account', 'Crear cuenta'),
          onPressed: () => onOpen(context, const RoleSelectionScreen()),
        ),
        const SizedBox(height: 12),
        BrioButton(
          outlined: true,
          label: tr('I already have an account', 'Ya tengo una cuenta'),
          onPressed: () => onOpen(context, const SignInScreen()),
        ),
      ],
    );
  }
}
