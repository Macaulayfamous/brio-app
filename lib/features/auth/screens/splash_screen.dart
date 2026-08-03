import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../boxer/screens/boxer_home_screen.dart';
import '../../boxer/screens/boxer_profile_setup_screen.dart';
import '../../boxer/services/boxer_service.dart';
import 'welcome_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
  });

  @override
  State<SplashScreen> createState() {
    return _SplashScreenState();
  }
}

class _SplashScreenState
    extends State<SplashScreen> {
  late final BoxerService _boxerService;

  @override
  void initState() {
    super.initState();

    _boxerService = BoxerService();

    _prepareApp();
  }

  @override
  void dispose() {
    _boxerService.dispose();
    super.dispose();
  }

  Future<void> _prepareApp() async {
    await Future<void>.delayed(
      const Duration(milliseconds: 1300),
    );

    final hasSession =
        await SessionService.hasSession();

    if (!mounted) {
      return;
    }

    if (!hasSession) {
      _openWelcome();
      return;
    }

    final role =
        (await SessionService.getRole())
            ?.trim()
            .toLowerCase();

    if (!mounted) {
      return;
    }

    if (role == 'boxer' ||
        role == null ||
        role.isEmpty) {
      await _openBoxerDestination();
      return;
    }

    _openWelcome();
  }

  Future<void> _openBoxerDestination() async {
    try {
      final profile =
          await _boxerService.getMyProfile();

      if (!mounted) {
        return;
      }

      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => BoxerHomeScreen(
            initialProfile: profile,
          ),
        ),
      );
    } on BoxerProfileNotFoundException {
      if (!mounted) {
        return;
      }

      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) =>
              const BoxerProfileSetupScreen(),
        ),
      );
    } on ApiException catch (error) {
      if (error.statusCode == 401 ||
          error.statusCode == 403) {
        await SessionService.clearSession();
      }

      if (!mounted) {
        return;
      }

      _openWelcome();
    } catch (_) {
      if (!mounted) {
        return;
      }

      _openWelcome();
    }
  }

  void _openWelcome() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => const WelcomeScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 24,
            ),
            child: Column(
              mainAxisAlignment:
                  MainAxisAlignment.center,
              children: [
                Container(
                  width: 82,
                  height: 82,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius:
                        BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.sports_mma_rounded,
                    color: AppColors.white,
                    size: 43,
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  'Brio',
                  style: Theme.of(context)
                      .textTheme
                      .displayMedium
                      ?.copyWith(
                        fontSize: 36,
                      ),
                ),
                const SizedBox(height: 9),
                const Text(
                  'BOXING COMMUNITY',
                  style: TextStyle(
                    color:
                        AppColors.textSecondary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2.3,
                  ),
                ),
                const SizedBox(height: 38),
                const SizedBox(
                  width: 22,
                  height: 22,
                  child:
                      CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}