import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../boxer/screens/boxer_home_screen.dart';
import '../../boxer/screens/boxer_profile_setup_screen.dart';
import '../../boxer/services/boxer_service.dart';
import '../services/auth_service.dart';

class VerifyOtpScreen extends StatefulWidget {
  const VerifyOtpScreen({
    required this.email,
    required this.isCreatingAccount,
    super.key,
    this.role,
    this.session,
  });

  final String email;
  final String? role;
  final String? session;
  final bool isCreatingAccount;

  @override
  State<VerifyOtpScreen> createState() {
    return _VerifyOtpScreenState();
  }
}

class _VerifyOtpScreenState
    extends State<VerifyOtpScreen> {
  final GlobalKey<FormState> _formKey =
      GlobalKey<FormState>();

  final TextEditingController _otpController =
      TextEditingController();

  late final AuthService _authService;
  late final BoxerService _boxerService;

  bool _isVerifying = false;
  bool _isResending = false;

  int _resendSeconds = 30;

  @override
  void initState() {
    super.initState();

    _authService = AuthService();
    _boxerService = BoxerService();

    _startResendCountdown();
  }

  @override
  void dispose() {
    _otpController.dispose();

    _authService.dispose();
    _boxerService.dispose();

    super.dispose();
  }

  Future<void> _startResendCountdown() async {
    while (mounted && _resendSeconds > 0) {
      await Future<void>.delayed(
        const Duration(seconds: 1),
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _resendSeconds -= 1;
      });
    }
  }

  String? _validateOtp(String? value) {
    final otp = value?.trim() ?? '';

    if (otp.isEmpty) {
      return 'Enter the verification code';
    }

    if (otp.length != 4) {
      return 'Enter the 4-digit code';
    }

    if (int.tryParse(otp) == null) {
      return 'The code must contain only numbers';
    }

    return null;
  }

  Future<void> _verifyOtp() async {
    FocusScope.of(context).unfocus();

    final isValid =
        _formKey.currentState?.validate() ?? false;

    if (!isValid || _isVerifying) {
      return;
    }

    final currentSession = widget.session;

    if (!widget.isCreatingAccount &&
        (currentSession == null ||
            currentSession.trim().isEmpty)) {
      _showMessage(
        'The sign-in session is missing. Please request a new code.',
      );

      return;
    }

    setState(() {
      _isVerifying = true;
    });

    try {
      final response = widget.isCreatingAccount
          ? await _authService.verifySignup(
              email: widget.email,
              otp: _otpController.text,
              role: widget.role ?? 'boxer',
              session: currentSession,
            )
          : await _authService.verifySignin(
              email: widget.email,
              otp: _otpController.text,
              session: currentSession!,
            );

      if (!response.hasValidSession) {
        throw const ApiException(
          message:
              'Brio did not return a valid session. Please try again.',
        );
      }

      final resolvedRole = _resolveRole(
        response.role,
      );

      await SessionService.saveSession(
        accessToken: response.accessToken,
        idToken: response.idToken,
        refreshToken: response.refreshToken,
        email: response.email,
        role: resolvedRole,
      );

      if (!mounted) {
        return;
      }

      await _openCorrectDestination(
        role: resolvedRole,
      );
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      _showMessage(error.message);
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showMessage(
        'The code could not be verified. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isVerifying = false;
        });
      }
    }
  }

  String _resolveRole(String? responseRole) {
    final normalizedResponseRole =
        responseRole?.trim().toLowerCase() ?? '';

    if (normalizedResponseRole.isNotEmpty) {
      return normalizedResponseRole;
    }

    final selectedRole =
        widget.role?.trim().toLowerCase() ?? '';

    if (selectedRole.isNotEmpty) {
      return selectedRole;
    }

    return 'boxer';
  }

  Future<void> _openCorrectDestination({
    required String role,
  }) async {
    if (role == 'boxer') {
      await _openBoxerDestination();
      return;
    }

    if (!mounted) {
      return;
    }

    _showMessage(
      'The $role experience will be connected next.',
    );
  }

  Future<void> _openBoxerDestination() async {
    try {
      final boxerProfile =
          await _boxerService.getMyProfile();

      if (!mounted) {
        return;
      }

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => BoxerHomeScreen(
            initialProfile: boxerProfile,
          ),
        ),
        (route) => false,
      );
    } on BoxerProfileNotFoundException {
      if (!mounted) {
        return;
      }

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) =>
              const BoxerProfileSetupScreen(),
        ),
        (route) => false,
      );
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        await SessionService.clearSession();
      }

      if (!mounted) {
        return;
      }

      _showMessage(error.message);
    }
  }

  Future<void> _resendCode() async {
    if (_isResending || _resendSeconds > 0) {
      return;
    }

    setState(() {
      _isResending = true;
    });

    try {
      if (widget.isCreatingAccount) {
        await _authService.startSignup(
          email: widget.email,
          role: widget.role ?? 'boxer',
        );
      } else {
        await _authService.startSignin(
          email: widget.email,
        );
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _resendSeconds = 30;
      });

      _startResendCountdown();

      _showMessage(
        'A new verification code has been sent.',
      );
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      _showMessage(error.message);
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showMessage(
        'The code could not be resent. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isResending = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
        ),
      );
  }

  String get _maskedEmail {
    final parts = widget.email.split('@');

    if (parts.length != 2) {
      return widget.email;
    }

    final name = parts.first;
    final domain = parts.last;

    if (name.isEmpty) {
      return '***@$domain';
    }

    if (name.length == 1) {
      return '${name.substring(0, 1)}***@$domain';
    }

    return '${name.substring(0, 2)}***@$domain';
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);

    final screenWidth = mediaQuery.size.width;
    final screenHeight = mediaQuery.size.height;

    final compactScreen = screenHeight < 700;

    final horizontalPadding =
        screenWidth < 370 ? 20.0 : 26.0;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior
                        .onDrag,
                physics:
                    const BouncingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  18,
                  horizontalPadding,
                  32,
                ),
                child: Form(
                  key: _formKey,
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
                            compactScreen ? 46 : 66,
                      ),

                      const _VerificationMark(),

                      SizedBox(
                        height:
                            compactScreen ? 34 : 48,
                      ),

                      Text(
                        'Enter your\nverification code.',
                        style: Theme.of(context)
                            .textTheme
                            .displayMedium
                            ?.copyWith(
                              color:
                                  AppColors.textPrimary,
                              fontSize:
                                  screenWidth < 370
                                      ? 38
                                      : 44,
                              fontWeight:
                                  FontWeight.w700,
                              height: 0.98,
                              letterSpacing: -1.5,
                            ),
                      ),

                      const SizedBox(height: 18),

                      ConstrainedBox(
                        constraints:
                            const BoxConstraints(
                          maxWidth: 420,
                        ),
                        child: Text(
                          'We sent a 4-digit code to $_maskedEmail.',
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
                            compactScreen ? 38 : 52,
                      ),

                      const Text(
                        'Verification code',
                        style: TextStyle(
                          color:
                              AppColors.textPrimary,
                          fontSize: 13,
                          fontWeight:
                              FontWeight.w700,
                        ),
                      ),

                      const SizedBox(height: 10),

                      TextFormField(
                        controller:
                            _otpController,
                        validator: _validateOtp,
                        keyboardType:
                            TextInputType.number,
                        textInputAction:
                            TextInputAction.done,
                        textAlign: TextAlign.center,
                        maxLength: 4,
                        autofocus: true,
                        inputFormatters: [
                          FilteringTextInputFormatter
                              .digitsOnly,
                          LengthLimitingTextInputFormatter(
                            4,
                          ),
                        ],
                        style: const TextStyle(
                          color:
                              AppColors.textPrimary,
                          fontSize: 28,
                          fontWeight:
                              FontWeight.w800,
                          letterSpacing: 14,
                        ),
                        onChanged: (value) {
                          if (value.length == 4 &&
                              !_isVerifying) {
                            _verifyOtp();
                          }
                        },
                        onFieldSubmitted: (_) {
                          _verifyOtp();
                        },
                        decoration: InputDecoration(
                          hintText: '0000',
                          counterText: '',
                          hintStyle:
                              const TextStyle(
                            color:
                                AppColors.textMuted,
                            fontSize: 28,
                            fontWeight:
                                FontWeight.w700,
                            letterSpacing: 14,
                          ),
                          filled: false,
                          contentPadding:
                              const EdgeInsets
                                  .symmetric(
                            horizontal: 18,
                            vertical: 20,
                          ),
                          enabledBorder:
                              OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(
                              10,
                            ),
                            borderSide:
                                const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                          focusedBorder:
                              OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(
                              10,
                            ),
                            borderSide:
                                const BorderSide(
                              color: AppColors.gold,
                              width: 1.5,
                            ),
                          ),
                          errorBorder:
                              OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(
                              10,
                            ),
                            borderSide:
                                const BorderSide(
                              color: AppColors.error,
                            ),
                          ),
                          focusedErrorBorder:
                              OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(
                              10,
                            ),
                            borderSide:
                                const BorderSide(
                              color: AppColors.error,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 18),

                      _ResendAction(
                        resendSeconds:
                            _resendSeconds,
                        isResending:
                            _isResending,
                        onResend: _resendCode,
                      ),

                      SizedBox(
                        height:
                            compactScreen ? 34 : 46,
                      ),

                      SizedBox(
                        width: double.infinity,
                        height: 55,
                        child: ElevatedButton(
                          onPressed: _isVerifying
                              ? null
                              : _verifyOtp,
                          style:
                              ElevatedButton.styleFrom(
                            elevation: 0,
                            backgroundColor:
                                AppColors.primary,
                            foregroundColor:
                                AppColors.white,
                            disabledBackgroundColor:
                                AppColors.primary
                                    .withValues(
                              alpha: 0.55,
                            ),
                            shape:
                                RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius
                                      .circular(8),
                            ),
                          ),
                          child: _isVerifying
                              ? const SizedBox(
                                  width: 21,
                                  height: 21,
                                  child:
                                      CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color:
                                        AppColors.gold,
                                  ),
                                )
                              : const Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment
                                          .center,
                                  children: [
                                    Text(
                                      'Verify and continue',
                                      style:
                                          TextStyle(
                                        fontSize: 14,
                                        fontWeight:
                                            FontWeight
                                                .w700,
                                      ),
                                    ),
                                    SizedBox(
                                      width: 10,
                                    ),
                                    Icon(
                                      Icons
                                          .arrow_forward_rounded,
                                      color:
                                          AppColors.gold,
                                      size: 20,
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const _SecurityFooter(),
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
            minWidth: 40,
            minHeight: 40,
          ),
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: AppColors.textPrimary,
            size: 24,
          ),
        ),

        const SizedBox(width: 8),

        const Text(
          'BRIO',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 18,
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
      ],
    );
  }
}

class _VerificationMark extends StatelessWidget {
  const _VerificationMark();

  @override
  Widget build(BuildContext context) {
    final width =
        MediaQuery.sizeOf(context).width;

    final size = width < 370 ? 70.0 : 80.0;

    return Row(
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AppColors.primary,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: AppColors.primary
                    .withValues(
                  alpha: 0.10,
                ),
                blurRadius: 26,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: const Icon(
            Icons.mark_email_read_rounded,
            color: AppColors.white,
            size: 34,
          ),
        ),

        const SizedBox(width: 18),

        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              const Text(
                'SECURE ACCESS',
                style: TextStyle(
                  color: AppColors.goldDark,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                'Check your inbox',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(
                      fontSize: 17,
                      fontWeight:
                          FontWeight.w700,
                    ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ResendAction extends StatelessWidget {
  const _ResendAction({
    required this.resendSeconds,
    required this.isResending,
    required this.onResend,
  });

  final int resendSeconds;
  final bool isResending;
  final VoidCallback onResend;

  @override
  Widget build(BuildContext context) {
    if (resendSeconds > 0) {
      return Row(
        children: [
          const Icon(
            Icons.schedule_rounded,
            color: AppColors.goldDark,
            size: 17,
          ),
          const SizedBox(width: 8),
          Text(
            'Resend available in ${resendSeconds}s',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        const Text(
          'Didn’t receive the code?',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12.5,
          ),
        ),
        const SizedBox(width: 4),
        TextButton(
          onPressed:
              isResending ? null : onResend,
          style: TextButton.styleFrom(
            foregroundColor:
                AppColors.textPrimary,
            padding: const EdgeInsets.symmetric(
              horizontal: 4,
            ),
            minimumSize: const Size(0, 36),
          ),
          child: isResending
              ? const SizedBox(
                  width: 17,
                  height: 17,
                  child:
                      CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.gold,
                  ),
                )
              : const Text(
                  'Resend',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight:
                        FontWeight.w800,
                    decoration:
                        TextDecoration.underline,
                    decorationColor:
                        AppColors.gold,
                    decorationThickness: 2,
                  ),
                ),
        ),
      ],
    );
  }
}

class _SecurityFooter extends StatelessWidget {
  const _SecurityFooter();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        24,
        13,
        24,
        15,
      ),
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(
          top: BorderSide(
            color: AppColors.divider,
          ),
        ),
      ),
      child: const Text(
        'SECURE PASSWORDLESS ACCESS',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: AppColors.textMuted,
          fontSize: 8.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.25,
        ),
      ),
    );
  }
}