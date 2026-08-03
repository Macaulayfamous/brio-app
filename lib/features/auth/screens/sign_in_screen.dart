import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../services/auth_service.dart';
import 'verify_otp_screen.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({
    super.key,
    this.initialRole,
    this.isCreatingAccount = false,
  });

  final String? initialRole;
  final bool isCreatingAccount;

  @override
  State<SignInScreen> createState() {
    return _SignInScreenState();
  }
}

class _SignInScreenState extends State<SignInScreen> {
  final GlobalKey<FormState> _formKey =
      GlobalKey<FormState>();

  final TextEditingController _emailController =
      TextEditingController();

  late final AuthService _authService;

  bool _isSubmitting = false;

  bool get _isCreatingAccount {
    return widget.isCreatingAccount;
  }

  String get _normalizedRole {
    return widget.initialRole
            ?.trim()
            .toLowerCase() ??
        '';
  }

  String get _roleLabel {
    if (_normalizedRole == 'trainer') {
      return 'Trainer';
    }

    if (_normalizedRole == 'boxer') {
      return 'Boxer';
    }

    return '';
  }

  IconData get _roleIcon {
    if (_normalizedRole == 'trainer') {
      return Icons.fitness_center_rounded;
    }

    return Icons.sports_mma_rounded;
  }

  @override
  void initState() {
    super.initState();

    _authService = AuthService();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _authService.dispose();

    super.dispose();
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) {
      return 'Enter your email address';
    }

    final emailPattern = RegExp(
      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
    );

    if (!emailPattern.hasMatch(email)) {
      return 'Enter a valid email address';
    }

    return null;
  }

  Future<void> _continue() async {
    FocusScope.of(context).unfocus();

    final isValid =
        _formKey.currentState?.validate() ??
            false;

    if (!isValid || _isSubmitting) {
      return;
    }

    if (_isCreatingAccount &&
        _normalizedRole.isEmpty) {
      _showMessage(
        'Choose whether you are a boxer or trainer.',
      );

      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final email = _emailController.text
          .trim()
          .toLowerCase();

      final response = _isCreatingAccount
          ? await _authService.startSignup(
              email: email,
              role: _normalizedRole,
            )
          : await _authService.startSignin(
              email: email,
            );

      if (!mounted) {
        return;
      }

      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) {
            return VerifyOtpScreen(
              email: response.email,
              role: widget.initialRole,
              session: response.session,
              isCreatingAccount:
                  _isCreatingAccount,
            );
          },
        ),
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
        'Something went wrong. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _switchMode() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) {
          return SignInScreen(
            initialRole: widget.initialRole,
            isCreatingAccount:
                !_isCreatingAccount,
          );
        },
      ),
    );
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

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);

    final screenWidth = mediaQuery.size.width;
    final screenHeight = mediaQuery.size.height;

    final compactScreen = screenHeight < 700;

    final horizontalPadding =
        screenWidth < 370 ? 20.0 : 26.0;

    final title = _isCreatingAccount
        ? 'Create your\nBrio account.'
        : 'Welcome\nback.';

    final subtitle = _isCreatingAccount
        ? _roleLabel.isEmpty
            ? 'Enter your email to begin creating your boxing profile.'
            : 'Enter your email to begin creating your ${_roleLabel.toLowerCase()} profile.'
        : 'Enter your email and we will send you a secure sign-in code.';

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
                            compactScreen ? 44 : 68,
                      ),

                      if (_roleLabel.isNotEmpty) ...[
                        _RoleLabel(
                          icon: _roleIcon,
                          role: _roleLabel,
                        ),
                        const SizedBox(height: 22),
                      ],

                      Text(
                        title,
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
                          subtitle,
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
                            compactScreen ? 40 : 54,
                      ),

                      const Text(
                        'Email address',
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
                            _emailController,
                        validator: _validateEmail,
                        keyboardType:
                            TextInputType.emailAddress,
                        textInputAction:
                            TextInputAction.done,
                        autocorrect: false,
                        enableSuggestions: false,
                        autofillHints: const [
                          AutofillHints.email,
                        ],
                        onFieldSubmitted: (_) {
                          _continue();
                        },
                        style: const TextStyle(
                          color:
                              AppColors.textPrimary,
                          fontSize: 15,
                          fontWeight:
                              FontWeight.w500,
                        ),
                        decoration: InputDecoration(
                          hintText:
                              'you@example.com',
                          hintStyle:
                              const TextStyle(
                            color:
                                AppColors.textMuted,
                            fontSize: 14,
                          ),
                          prefixIcon: const Icon(
                            Icons.mail_outline_rounded,
                            size: 21,
                            color: AppColors
                                .textSecondary,
                          ),
                          filled: false,
                          contentPadding:
                              const EdgeInsets
                                  .symmetric(
                            horizontal: 16,
                            vertical: 18,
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

                      const _SecureCodeNotice(),

                      SizedBox(
                        height:
                            compactScreen ? 34 : 46,
                      ),

                      SizedBox(
                        width: double.infinity,
                        height: 55,
                        child: ElevatedButton(
                          onPressed: _isSubmitting
                              ? null
                              : _continue,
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
                          child: _isSubmitting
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
                              : Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment
                                          .center,
                                  children: [
                                    Text(
                                      _isCreatingAccount
                                          ? 'Continue'
                                          : 'Send sign-in code',
                                      style:
                                          const TextStyle(
                                        fontSize: 14,
                                        fontWeight:
                                            FontWeight
                                                .w700,
                                      ),
                                    ),
                                    const SizedBox(
                                      width: 10,
                                    ),
                                    const Icon(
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

                      const SizedBox(height: 22),

                      _SwitchModeAction(
                        isCreatingAccount:
                            _isCreatingAccount,
                        onPressed: _switchMode,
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

class _RoleLabel extends StatelessWidget {
  const _RoleLabel({
    required this.icon,
    required this.role,
  });

  final IconData icon;
  final String role;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          color: AppColors.goldDark,
          size: 18,
        ),
        const SizedBox(width: 8),
        Text(
          '${role.toUpperCase()} PROFILE',
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.35,
          ),
        ),
      ],
    );
  }
}

class _SecureCodeNotice extends StatelessWidget {
  const _SecureCodeNotice();

  @override
  Widget build(BuildContext context) {
    return const Row(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(
            Icons.lock_outline_rounded,
            color: AppColors.goldDark,
            size: 17,
          ),
        ),
        SizedBox(width: 9),
        Expanded(
          child: Text(
            'No password required. We will email you a one-time code.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              height: 1.45,
            ),
          ),
        ),
      ],
    );
  }
}

class _SwitchModeAction extends StatelessWidget {
  const _SwitchModeAction({
    required this.isCreatingAccount,
    required this.onPressed,
  });

  final bool isCreatingAccount;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment:
          MainAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            isCreatingAccount
                ? 'Already have an account?'
                : 'New to Brio?',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ),
        TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor:
                AppColors.textPrimary,
            padding: const EdgeInsets.symmetric(
              horizontal: 7,
            ),
          ),
          child: Text(
            isCreatingAccount
                ? 'Sign in'
                : 'Create account',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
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