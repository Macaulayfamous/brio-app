import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/biometric_service.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../boxer/screens/boxer_home_screen.dart';
import '../../boxer/screens/boxer_profile_setup_screen.dart';
import '../../boxer/services/boxer_service.dart';
import '../../organizer/screens/organizer_profile_setup_screen.dart';
import '../../organizer/screens/organizer_home_screen.dart';
import '../../organizer/services/organizer_service.dart';
import '../../trainer/screens/trainer_home_screen.dart';
import '../../trainer/screens/trainer_profile_setup_screen.dart';
import '../../trainer/services/trainer_service.dart';
import '../services/auth_service.dart';
import '../widgets/auth_ui.dart';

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

class _VerifyOtpScreenState extends State<VerifyOtpScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _otpController = TextEditingController();

  late final AuthService _authService;
  late final BoxerService _boxerService;
  late final TrainerService _trainerService;
  late final OrganizerService _organizerService;

  bool _isVerifying = false;
  bool _isResending = false;

  int _resendSeconds = 30;

  /// Codes are valid for 15 minutes (server rule); shown so nobody types an
  /// expired code without knowing.
  static const int _codeLifetimeSeconds = 15 * 60;
  int _codeSecondsLeft = _codeLifetimeSeconds;

  /// Cognito sessions are single-use: a resend or a wrong code gives a new one.
  late String? _session = widget.session;

  @override
  void initState() {
    super.initState();

    _authService = AuthService();
    _boxerService = BoxerService();
    _trainerService = TrainerService();
    _organizerService = OrganizerService();

    _startResendCountdown();
  }

  @override
  void dispose() {
    _otpController.dispose();

    _authService.dispose();
    _boxerService.dispose();
    _trainerService.dispose();
    _organizerService.dispose();

    super.dispose();
  }

  bool _ticking = false;

  /// One timer for both the resend delay and the code's remaining life.
  Future<void> _startResendCountdown() async {
    if (_ticking) return;
    _ticking = true;
    while (mounted && (_resendSeconds > 0 || _codeSecondsLeft > 0)) {
      await Future<void>.delayed(const Duration(seconds: 1));

      if (!mounted) {
        return;
      }

      setState(() {
        if (_resendSeconds > 0) _resendSeconds -= 1;
        if (_codeSecondsLeft > 0) _codeSecondsLeft -= 1;
      });
    }
    _ticking = false;
  }

  /// UAT V3-005: paste the whole code in one tap (from the email app).
  Future<void> _pasteCode() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final match = RegExp(r'(?<!\d)\d{4}(?!\d)').firstMatch(data?.text ?? '');
    if (!mounted) return;
    if (match == null) {
      _showMessage(
        tr(
          'Copy the 4-digit code from the email first.',
          'Primero copia el código de 4 dígitos del correo.',
        ),
      );
      return;
    }
    final code = match.group(0)!;
    _otpController.value = TextEditingValue(
      text: code,
      selection: TextSelection.collapsed(offset: code.length),
    );
    setState(() {});
    if (!_isVerifying) _verifyOtp();
  }

  /// After the first successful sign-in, offer fingerprint / face sign-in
  /// once (opt-in). The email code always stays available.
  Future<void> _maybeOfferBiometric() async {
    if (await SessionService.wasBiometricOffered()) return;
    if (await SessionService.isBiometricEnabled()) return;
    if (!await BiometricService.isAvailable()) return;
    await SessionService.markBiometricOffered();
    if (!mounted) return;
    final enable = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.white,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.fingerprint_rounded,
                size: 44,
                color: AppColors.primary,
              ),
              const SizedBox(height: 12),
              BrioText(
                tr(
                  'Sign in faster next time?',
                  '¿Entrar más rápido la próxima vez?',
                ),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              BrioText(
                tr(
                  'Use your fingerprint or face instead of an email code. You can turn this off any time from your profile menu.',
                  'Usa tu huella o tu rostro en lugar de un código por correo. Puedes desactivarlo cuando quieras desde el menú de tu perfil.',
                ),
                style: authSubStyle,
              ),
              const SizedBox(height: 22),
              BrioButton(
                label: tr('Turn on', 'Activar'),
                onPressed: () => Navigator.pop(sheetContext, true),
              ),
              const SizedBox(height: 10),
              BrioButton(
                outlined: true,
                label: tr('Not now', 'Ahora no'),
                onPressed: () => Navigator.pop(sheetContext, false),
              ),
            ],
          ),
        ),
      ),
    );
    if (enable != true || !mounted) return;
    if (await BiometricService.authenticate()) {
      await SessionService.enableBiometric();
    }
  }


  String? _validateOtp(String? value) {
    final otp = value?.trim() ?? '';

    if (otp.isEmpty) {
      return tr(
        'Enter the verification code',
        'Ingresa el código de verificación',
      );
    }

    if (otp.length != 4) {
      return tr('Enter the 4-digit code', 'Ingresa el código de 4 dígitos');
    }

    if (int.tryParse(otp) == null) {
      return tr(
        'The code must contain only numbers',
        'El código solo debe contener números',
      );
    }

    return null;
  }

  Future<void> _verifyOtp() async {
    FocusScope.of(context).unfocus();

    final isValid = _formKey.currentState?.validate() ?? false;

    if (!isValid || _isVerifying) {
      return;
    }

    final currentSession = _session;

    if (!widget.isCreatingAccount &&
        (currentSession == null || currentSession.trim().isEmpty)) {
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
          message: 'Brio did not return a valid session. Please try again.',
        );
      }

      final resolvedRole = _resolveRole(response.role);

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

      await _maybeOfferBiometric();

      if (!mounted) {
        return;
      }

      await _openCorrectDestination(role: resolvedRole);
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      // A wrong code comes back with a fresh session for the next attempt.
      final nextSession = error.responseBody?['session']?.toString().trim();
      if (nextSession != null && nextSession.isNotEmpty) {
        _session = nextSession;
      }
      _otpController.clear();

      _showMessage(error.message);
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showMessage('The code could not be verified. Please try again.');
    } finally {
      if (mounted) {
        setState(() {
          _isVerifying = false;
        });
      }
    }
  }

  String _resolveRole(String? responseRole) {
    final normalizedResponseRole = responseRole?.trim().toLowerCase() ?? '';

    if (normalizedResponseRole.isNotEmpty) {
      return _normalizeRole(normalizedResponseRole);
    }

    final selectedRole = widget.role?.trim().toLowerCase() ?? '';

    if (selectedRole.isNotEmpty) {
      return _normalizeRole(selectedRole);
    }

    return 'boxer';
  }

  String _normalizeRole(String role) {
    final normalized = role.trim().toLowerCase();

    if (normalized == 'promoter' || normalized == 'organization') {
      return 'organizer';
    }

    return normalized;
  }

  Future<void> _openCorrectDestination({required String role}) async {
    if (role == 'boxer') {
      await _openBoxerDestination();
      return;
    }

    if (role == 'trainer') {
      await _openTrainerDestination();
      return;
    }

    if (role == 'organizer') {
      await _openOrganizerDestination();
      return;
    }

    if (!mounted) {
      return;
    }

    _showMessage('This account role is not supported.');
  }

  Future<void> _openBoxerDestination() async {
    try {
      final boxerProfile = await _boxerService.getMyProfile();

      if (!mounted) {
        return;
      }

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => BoxerHomeScreen(initialProfile: boxerProfile),
        ),
        (route) => false,
      );
    } on BoxerProfileNotFoundException {
      if (!mounted) {
        return;
      }

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => const BoxerProfileSetupScreen(),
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

  Future<void> _openTrainerDestination() async {
    try {
      final trainerProfile = await _trainerService.getMyProfile();

      if (!mounted) {
        return;
      }

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => TrainerHomeScreen(initialProfile: trainerProfile),
        ),
        (route) => false,
      );
    } on TrainerProfileNotFoundException {
      if (!mounted) {
        return;
      }

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => const TrainerProfileSetupScreen(),
        ),
        (route) => false,
      );
    } on ApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        await SessionService.clearSession();
      }

      if (!mounted) {
        return;
      }

      _showMessage(error.message);
    }
  }

  Future<void> _openOrganizerDestination() async {
    try {
      final profile = await _organizerService.getMyProfile();

      if (!mounted) {
        return;
      }

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => OrganizerHomeScreen(profile: profile),
        ),
        (route) => false,
      );
    } on OrganizerProfileNotFoundException {
      if (!mounted) {
        return;
      }

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => const OrganizerProfileSetupScreen(),
        ),
        (route) => false,
      );
    } on ApiException catch (error) {
      if (error.statusCode == 404) {
        if (!mounted) {
          return;
        }

        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<void>(
            builder: (_) => const OrganizerProfileSetupScreen(),
          ),
          (route) => false,
        );

        return;
      }

      if (error.statusCode == 401 || error.statusCode == 403) {
        await SessionService.clearSession();
      }

      if (!mounted) {
        return;
      }

      _showMessage(error.message);
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showMessage('The organizer profile could not be loaded.');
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
      final started = widget.isCreatingAccount
          ? await _authService.startSignup(
              email: widget.email,
              role: widget.role ?? 'boxer',
            )
          : await _authService.startSignin(email: widget.email);

      // The new code belongs to the new session; the old one no longer works.
      final fresh = started.session?.trim();
      if (fresh != null && fresh.isNotEmpty) {
        _session = fresh;
      }
      _otpController.clear();

      if (!mounted) {
        return;
      }

      setState(() {
        _resendSeconds = 30;
        _codeSecondsLeft = _codeLifetimeSeconds;
      });

      _startResendCountdown();

      _showMessage('A new verification code has been sent.');
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      _showMessage(error.message);
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showMessage('The code could not be resent. Please try again.');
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
      ..showSnackBar(SnackBar(content: BrioText(message)));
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
    final code = _otpController.text;
    return AuthLayout(
      title: tr('Enter your code', 'Ingresa tu código'),
      subtitle: Text.rich(
        TextSpan(
          style: authSubStyle,
          children: [
            TextSpan(
              text: tr(
                'We sent a 4-digit code to\n',
                'Enviamos un código de 4 dígitos a\n',
              ),
            ),
            TextSpan(
              text: _maskedEmail,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const TextSpan(text: '   '),
            WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: GestureDetector(
                onTap: () => Navigator.of(context).maybePop(),
                child: BrioText(
                  tr('Change', 'Cambiar'),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      children: [
        const SizedBox(height: 30),
        Form(
          key: _formKey,
          child: _CodeBoxes(
            controller: _otpController,
            validator: _validateOtp,
            onChanged: (value) {
              setState(() {});
              if (value.length == 4 && !_isVerifying) {
                _verifyOtp();
              }
            },
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: _CodeLifeLine(secondsLeft: _codeSecondsLeft)),
            TextButton.icon(
              onPressed: _isVerifying ? null : _pasteCode,
              icon: const Icon(Icons.content_paste_rounded, size: 18),
              label: BrioText(tr('Paste code', 'Pegar código')),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                textStyle: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _ResendLine(
          seconds: _resendSeconds,
          isResending: _isResending,
          onResend: _resendCode,
        ),
      ],
      footer: BrioButton(
        label: tr('Verify', 'Verificar'),
        loading: _isVerifying,
        onPressed: code.length == 4 ? _verifyOtp : null,
      ),
    );
  }
}

/// Four separate boxes over one hidden field, so paste and SMS/email
/// autofill still work and the keyboard never jumps between fields.
class _CodeBoxes extends StatefulWidget {
  const _CodeBoxes({
    required this.controller,
    required this.validator,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FormFieldValidator<String> validator;
  final ValueChanged<String> onChanged;

  @override
  State<_CodeBoxes> createState() => _CodeBoxesState();
}

class _CodeBoxesState extends State<_CodeBoxes> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.controller.text;
    return FormField<String>(
      validator: (_) => widget.validator(widget.controller.text),
      builder: (field) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _focus.requestFocus(),
            child: Stack(
              children: [
                Row(
                  children: List.generate(4, (i) {
                    final filled = i < value.length;
                    final active =
                        _focus.hasFocus &&
                        (i == value.length || (i == 3 && value.length == 4));
                    return Expanded(
                      child: Container(
                        height: 62,
                        margin: EdgeInsets.only(right: i == 3 ? 0 : 12),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: filled || active
                              ? AppColors.white
                              : AppColors.background,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: field.hasError
                                ? AppColors.error
                                : (filled || active
                                      ? AppColors.primary
                                      : AppColors.divider),
                            width: filled || active ? 1.5 : 1,
                          ),
                        ),
                        child: filled
                            ? BrioText(
                                value[i],
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                ),
                              )
                            : (active
                                  ? Container(
                                      width: 2,
                                      height: 24,
                                      color: AppColors.primary,
                                    )
                                  : null),
                      ),
                    );
                  }),
                ),
                Positioned.fill(
                  child: Opacity(
                    opacity: 0,
                    child: TextField(
                      controller: widget.controller,
                      focusNode: _focus,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      showCursor: false,
                      enableInteractiveSelection: false,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                      onChanged: (v) {
                        field.didChange(v);
                        widget.onChanged(v);
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (field.hasError)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: BrioText(
                field.errorText!,
                style: const TextStyle(color: AppColors.error, fontSize: 12.5),
              ),
            ),
        ],
      ),
    );
  }
}

class _ResendLine extends StatelessWidget {
  const _ResendLine({
    required this.seconds,
    required this.isResending,
    required this.onResend,
  });

  final int seconds;
  final bool isResending;
  final VoidCallback onResend;

  @override
  Widget build(BuildContext context) {
    const base = TextStyle(color: AppColors.textSecondary, fontSize: 13.5);
    if (seconds > 0) {
      final m = seconds ~/ 60;
      final sec = (seconds % 60).toString().padLeft(2, '0');
      return Text.rich(
        TextSpan(
          style: base,
          children: [
            TextSpan(
              text: tr('Didn\'t get it? Resend in ', '¿No llegó? Reenviar en '),
            ),
            TextSpan(
              text: '$m:$sec',
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }
    return Row(
      children: [
        Flexible(
          child: BrioText(tr('Didn\'t get it? ', '¿No llegó? '), style: base),
        ),
        if (isResending)
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.primary,
            ),
          )
        else
          GestureDetector(
            onTap: onResend,
            child: BrioText(
              tr('Resend code', 'Reenviar código'),
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }
}

/// "Code valid for 14:32", or a clear "expired" line once it runs out.
class _CodeLifeLine extends StatelessWidget {
  const _CodeLifeLine({required this.secondsLeft});

  final int secondsLeft;

  @override
  Widget build(BuildContext context) {
    if (secondsLeft <= 0) {
      return BrioText(
        tr(
          'This code expired. Resend a new one.',
          'Este código expiró. Reenvía uno nuevo.',
        ),
        style: const TextStyle(color: AppColors.error, fontSize: 13),
      );
    }
    final m = secondsLeft ~/ 60;
    final sec = (secondsLeft % 60).toString().padLeft(2, '0');
    return Text.rich(
      TextSpan(
        style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        children: [
          TextSpan(text: tr('Code valid for ', 'Código válido por ')),
          TextSpan(
            text: '$m:$sec',
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
