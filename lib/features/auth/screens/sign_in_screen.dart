import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/biometric_service.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_colors.dart';
import '../services/auth_service.dart';
import '../widgets/auth_ui.dart';
import 'role_selection_screen.dart';
import 'splash_screen.dart';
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
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _emailController = TextEditingController();

  late final AuthService _authService;

  bool _isSubmitting = false;

  /// Set when fingerprint / face sign-in is turned on for this device.
  String? _biometricEmail;
  bool _biometricBusy = false;

  bool get _isCreatingAccount {
    return widget.isCreatingAccount;
  }

  String get _normalizedRole {
    return widget.initialRole?.trim().toLowerCase() ?? '';
  }

  String get _roleLabel {
    if (_normalizedRole == 'trainer') {
      return tr('Trainer', 'Entrenador');
    }

    if (_normalizedRole == 'boxer') {
      return tr('Boxer', 'Boxeador');
    }

    if (_normalizedRole == 'promoter' || _normalizedRole == 'organizer') {
      return tr('Promoter', 'Promotor');
    }

    return '';
  }

  @override
  void initState() {
    super.initState();

    _authService = AuthService();
    if (!widget.isCreatingAccount) _loadBiometric();
  }

  Future<void> _loadBiometric() async {
    final email = await SessionService.biometricEmail();
    if (email == null || !await BiometricService.isAvailable()) return;
    if (mounted) setState(() => _biometricEmail = email);
  }

  /// UAT V3-005 option B: fingerprint / face instead of the email code.
  Future<void> _biometricSignIn() async {
    if (_biometricBusy) return;
    setState(() => _biometricBusy = true);
    try {
      if (!await BiometricService.authenticate()) return;
      final role = await SessionService.restoreFromBiometric();
      if (!mounted) return;
      if (role == null) {
        setState(() => _biometricEmail = null);
        _showMessage(
          tr(
            'Your saved sign-in expired. Enter your email to get a code.',
            'Tu acceso guardado expiró. Ingresa tu correo para recibir un código.',
          ),
        );
        return;
      }
      // The splash screen opens the right home for the role.
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const SplashScreen()),
        (route) => false,
      );
    } finally {
      if (mounted) setState(() => _biometricBusy = false);
    }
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
      return tr('Enter your email address', 'Ingresa tu correo electrónico');
    }

    final emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

    if (!emailPattern.hasMatch(email)) {
      return tr(
        'Enter a valid email address',
        'Ingresa un correo electrónico válido',
      );
    }

    return null;
  }

  Future<void> _continue() async {
    FocusScope.of(context).unfocus();

    final isValid = _formKey.currentState?.validate() ?? false;

    if (!isValid || _isSubmitting) {
      return;
    }

    if (_isCreatingAccount && _normalizedRole.isEmpty) {
      _showMessage(tr('Choose your role first.', 'Primero elige tu rol.'));

      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final email = _emailController.text.trim().toLowerCase();

      final response = _isCreatingAccount
          ? await _authService.startSignup(email: email, role: _normalizedRole)
          : await _authService.startSignin(email: email);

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
              isCreatingAccount: _isCreatingAccount,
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

      _showMessage('Something went wrong. Please try again.');
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _switchMode() {
    // "Create account" needs a role first, so it goes to the role picker.
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => _isCreatingAccount
            ? const SignInScreen()
            : const RoleSelectionScreen(),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: BrioText(message)));
  }

  @override
  Widget build(BuildContext context) {
    final title = _isCreatingAccount
        ? tr('Create account', 'Crear cuenta')
        : tr('Sign in', 'Iniciar sesión');

    final subtitle = _isCreatingAccount
        ? (_roleLabel.isEmpty
              ? tr(
                  'Enter your email and we\'ll send you a 4-digit code.',
                  'Ingresa tu correo y te enviaremos un código de 4 dígitos.',
                )
              : tr(
                  'Signing up as ${_roleLabel.toLowerCase()}. Enter your email and we\'ll send you a 4-digit code.',
                  'Registro como ${_roleLabel.toLowerCase()}. Ingresa tu correo y te enviaremos un código de 4 dígitos.',
                ))
        : tr(
            'Enter your email and we\'ll send you a 4-digit code. No password needed.',
            'Ingresa tu correo y te enviaremos un código de 4 dígitos. Sin contraseña.',
          );

    return AuthLayout(
      art: true,
      title: title,
      subtitle: subtitle,
      children: [
        const SizedBox(height: 34),
        FieldLabel(tr('Email', 'Correo electrónico')),
        Form(
          key: _formKey,
          child: TextFormField(
            controller: _emailController,
            validator: _validateEmail,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autocorrect: false,
            enableSuggestions: false,
            autofillHints: const [AutofillHints.email],
            onFieldSubmitted: (_) => _continue(),
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              hintText: translateUi('you@example.com'),
              prefixIcon: const Icon(Icons.mail_outline_rounded, size: 21),
            ),
          ),
        ),
      ],
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_biometricEmail != null) ...[
            BrioButton(
              outlined: true,
              loading: _biometricBusy,
              label: tr(
                'Sign in with fingerprint',
                'Entrar con huella',
              ),
              onPressed: _biometricSignIn,
            ),
            const SizedBox(height: 6),
            BrioText(
              _biometricEmail!,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 12),
          ],
          BrioButton(
            label: tr('Send code', 'Enviar código'),
            loading: _isSubmitting,
            onPressed: _continue,
          ),
          const SizedBox(height: 14),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: _switchMode,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
              child: Text.rich(
                TextSpan(
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13.5,
                  ),
                  children: [
                    TextSpan(
                      text: _isCreatingAccount
                          ? tr('Already on Brio? ', '¿Ya tienes cuenta? ')
                          : tr('New to Brio? ', '¿Nuevo en Brio? '),
                    ),
                    TextSpan(
                      text: _isCreatingAccount
                          ? tr('Sign in', 'Inicia sesión')
                          : tr('Create account', 'Crear cuenta'),
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
