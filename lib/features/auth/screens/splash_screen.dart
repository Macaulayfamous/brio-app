import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_colors.dart';
import '../widgets/auth_ui.dart';
import '../../boxer/screens/boxer_home_screen.dart';
import '../../boxer/screens/boxer_profile_setup_screen.dart';
import '../../boxer/services/boxer_service.dart';

import '../../organizer/screens/organizer_profile_setup_screen.dart';
import '../../organizer/screens/organizer_home_screen.dart';
import '../../organizer/services/organizer_service.dart';

import '../../trainer/screens/trainer_home_screen.dart';
import '../../trainer/screens/trainer_profile_setup_screen.dart';
import '../../trainer/services/trainer_service.dart';

import 'welcome_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  late final BoxerService _boxerService;
  late final TrainerService _trainerService;
  late final OrganizerService _organizerService;

  @override
  void initState() {
    super.initState();

    _boxerService = BoxerService();
    _trainerService = TrainerService();
    _organizerService = OrganizerService();

    _prepareApp();
  }

  @override
  void dispose() {
    _boxerService.dispose();
    _trainerService.dispose();
    _organizerService.dispose();
    super.dispose();
  }

  Future<void> _prepareApp() async {
    final hasSession = await SessionService.hasSession();

    if (!mounted) {
      return;
    }

    if (!hasSession) {
      _openWelcome();
      return;
    }

    final role = (await SessionService.getRole())?.trim().toUpperCase();

    if (!mounted) {
      return;
    }

    switch (role) {
      case 'TRAINER':
        await _openTrainerDestination();
        return;

      case 'ORGANIZER':
        await _openOrganizerDestination();
        return;

      case 'BOXER':
      case null:
      case '':
        /*
         * Boxer remains the fallback for older
         * sessions that do not have a saved role.
         */
        await _openBoxerDestination();
        return;

      default:
        await SessionService.clearSession();

        if (mounted) {
          _openWelcome();
        }
    }
  }

  Future<void> _openBoxerDestination() async {
    try {
      final profile = await _boxerService.getMyProfile();

      if (!mounted) {
        return;
      }

      _replaceWith(BoxerHomeScreen(initialProfile: profile));
    } on BoxerProfileNotFoundException {
      if (mounted) {
        _replaceWith(const BoxerProfileSetupScreen());
      }
    } on ApiException catch (error) {
      await _handleSessionError(error);
    } catch (_) {
      if (mounted) {
        _openWelcome();
      }
    }
  }

  Future<void> _openTrainerDestination() async {
    try {
      final profile = await _trainerService.getMyProfile();

      if (!mounted) {
        return;
      }

      _replaceWith(TrainerHomeScreen(initialProfile: profile));
    } on TrainerProfileNotFoundException {
      if (mounted) {
        _replaceWith(const TrainerProfileSetupScreen());
      }
    } on ApiException catch (error) {
      await _handleSessionError(error);
    } catch (_) {
      if (mounted) {
        _openWelcome();
      }
    }
  }

  Future<void> _openOrganizerDestination() async {
    try {
      final profile = await _organizerService.getMyProfile();

      if (!mounted) {
        return;
      }

      _replaceWith(OrganizerHomeScreen(profile: profile));
    } on ApiException catch (error) {
      if (error.statusCode == 404) {
        if (mounted) {
          _replaceWith(const OrganizerProfileSetupScreen());
        }
        return;
      }

      await _handleSessionError(error);
    } catch (_) {
      if (mounted) {
        _openWelcome();
      }
    }
  }

  Future<void> _handleSessionError(ApiException error) async {
    if (error.statusCode == 401 || error.statusCode == 403) {
      await SessionService.clearSession();
    }

    if (mounted) {
      _openWelcome();
    }
  }

  void _replaceWith(Widget screen) {
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute<void>(builder: (_) => screen));
  }

  void _openWelcome() {
    _replaceWith(const WelcomeScreen());
  }

  @override
  Widget build(BuildContext context) {
    // Same white background as the native launch screen, so there is no
    // colour flash between the two.
    return const Scaffold(
      backgroundColor: AppColors.white,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BrioMark(size: 88),
            SizedBox(height: 28),
            SizedBox(
              width: 120,
              child: ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(20)),
                child: LinearProgressIndicator(
                  minHeight: 3,
                  backgroundColor: AppColors.primarySoft,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
