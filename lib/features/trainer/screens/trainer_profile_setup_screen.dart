import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../services/trainer_service.dart';
import 'trainer_home_screen.dart';

class TrainerProfileSetupScreen extends StatefulWidget {
  const TrainerProfileSetupScreen({super.key});

  @override
  State<TrainerProfileSetupScreen> createState() {
    return _TrainerProfileSetupScreenState();
  }
}

class _TrainerProfileSetupScreenState extends State<TrainerProfileSetupScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _fullNameController = TextEditingController();

  final TextEditingController _gymController = TextEditingController();

  final TextEditingController _cityController = TextEditingController();

  final TextEditingController _stateController = TextEditingController();

  final TextEditingController _countryController = TextEditingController(
    text: 'Mexico',
  );

  final TextEditingController _yearsExperienceController =
      TextEditingController();

  final TextEditingController _phoneNumberController = TextEditingController();

  final TextEditingController _bioController = TextEditingController();

  late final TrainerService _trainerService;

  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();

    _trainerService = TrainerService();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _gymController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _countryController.dispose();

    _yearsExperienceController.dispose();

    _phoneNumberController.dispose();
    _bioController.dispose();

    _trainerService.dispose();

    super.dispose();
  }

  Future<void> _createProfile() async {
    if (_isSubmitting) {
      return;
    }

    final isValid = _formKey.currentState?.validate() ?? false;

    if (!isValid) {
      return;
    }

    FocusScope.of(context).unfocus();

    final yearsExperience =
        int.tryParse(_yearsExperienceController.text.trim()) ?? 0;

    setState(() {
      _isSubmitting = true;
    });

    try {
      final profile = await _trainerService.createProfile(
        fullName: _fullNameController.text,

        gym: _gymController.text,

        city: _cityController.text,

        state: _stateController.text,

        country: _countryController.text,

        yearsExperience: yearsExperience,

        bio: _bioController.text,

        phoneNumber: _phoneNumberController.text,
      );

      if (!mounted) {
        return;
      }

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) {
            return TrainerHomeScreen(initialProfile: profile);
          },
        ),
        (route) => false,
      );
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      _showError(error.message);
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showError(
        'Your trainer profile could not be created. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: BrioText(message)));
  }

  String? _requiredValidator(String? value, String label) {
    if (value == null || value.trim().isEmpty) {
      return tr('$label is required.', '${translateUi(label)} es obligatorio.');
    }

    return null;
  }

  String? _experienceValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return translateUi('Years of experience is required.');
    }

    final parsed = int.tryParse(value.trim());

    if (parsed == null) {
      return translateUi('Enter a valid number.');
    }

    if (parsed < 0) {
      return translateUi('Experience cannot be negative.');
    }

    if (parsed > 80) {
      return translateUi('Enter a realistic number of years.');
    }

    return null;
  }

  String? _phoneValidator(String? value) {
    final phone = value?.trim() ?? '';

    if (phone.isEmpty) {
      return null;
    }

    final normalized = phone.replaceAll(RegExp(r'[\s\-()]'), '');

    if (!RegExp(r'^\+?[0-9]{7,15}$').hasMatch(normalized)) {
      return translateUi('Enter a valid phone number.');
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;

    final horizontalPadding = screenWidth >= 700
        ? (screenWidth - 620) / 2
        : 20.0;

    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(
        automaticallyImplyLeading: false,

        backgroundColor: AppColors.background,

        surfaceTintColor: AppColors.background,

        elevation: 0,

        title: const BrioText(
          'Trainer profile',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      body: SafeArea(
        top: false,

        child: Form(
          key: _formKey,

          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,

            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              14,
              horizontalPadding,
              32,
            ),

            children: [
              Container(
                width: 70,
                height: 70,

                decoration: BoxDecoration(
                  color: AppColors.primarySoft,

                  borderRadius: BorderRadius.circular(18),
                ),

                alignment: Alignment.center,

                child: const Icon(
                  Icons.sports_mma_rounded,
                  color: AppColors.primary,
                  size: 34,
                ),
              ),

              const SizedBox(height: 20),

              const BrioText(
                'Complete your trainer profile',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(height: 8),

              const BrioText(
                'Boxers will use this information to learn about your experience and request you as their trainer.',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),

              const SizedBox(height: 28),

              const _SectionTitle(title: 'Personal information'),

              const SizedBox(height: 12),

              _InputField(
                controller: _fullNameController,

                label: 'Full name',

                hint: 'Enter your full name',

                textCapitalization: TextCapitalization.words,

                textInputAction: TextInputAction.next,

                validator: (value) {
                  return _requiredValidator(value, 'Full name');
                },
              ),

              const SizedBox(height: 14),

              _InputField(
                controller: _phoneNumberController,

                label: 'Phone number',

                hint: 'e.g., +2348012345678',

                keyboardType: TextInputType.phone,

                textInputAction: TextInputAction.next,

                validator: _phoneValidator,
              ),

              const SizedBox(height: 26),

              const _SectionTitle(title: 'Training information'),

              const SizedBox(height: 12),

              _InputField(
                controller: _gymController,

                label: 'Gym name',

                hint: 'Enter your gym or boxing club',

                textCapitalization: TextCapitalization.words,

                textInputAction: TextInputAction.next,

                validator: (value) {
                  return _requiredValidator(value, 'Gym name');
                },
              ),

              const SizedBox(height: 14),

              _InputField(
                controller: _yearsExperienceController,

                label: 'Years of experience',

                hint: 'e.g., 8',

                keyboardType: TextInputType.number,

                inputFormatters: [FilteringTextInputFormatter.digitsOnly],

                textInputAction: TextInputAction.next,

                validator: _experienceValidator,
              ),

              const SizedBox(height: 14),

              _InputField(
                controller: _bioController,

                label: 'Trainer bio',

                hint:
                    'Tell boxers about your experience, coaching style and achievements',

                maxLines: 5,

                maxLength: 500,

                textCapitalization: TextCapitalization.sentences,

                textInputAction: TextInputAction.newline,
              ),

              const SizedBox(height: 26),

              const _SectionTitle(title: 'Location'),

              const SizedBox(height: 12),

              _InputField(
                controller: _cityController,

                label: 'City',

                hint: 'Example: Tijuana',

                textCapitalization: TextCapitalization.words,

                textInputAction: TextInputAction.next,

                validator: (value) {
                  return _requiredValidator(value, 'City');
                },
              ),

              const SizedBox(height: 14),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _InputField(
                      controller: _stateController,

                      label: 'State',

                      hint: 'Baja California',

                      textCapitalization: TextCapitalization.words,

                      textInputAction: TextInputAction.next,

                      validator: (value) {
                        return _requiredValidator(value, 'State');
                      },
                    ),
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: _InputField(
                      controller: _countryController,

                      label: 'Country',

                      hint: 'Mexico',

                      textCapitalization: TextCapitalization.words,

                      textInputAction: TextInputAction.done,

                      validator: (value) {
                        return _requiredValidator(value, 'Country');
                      },
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 30),

              SizedBox(
                height: 52,

                child: FilledButton(
                  onPressed: _isSubmitting ? null : _createProfile,

                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,

                    disabledBackgroundColor: AppColors.primarySoft,

                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),

                  child: _isSubmitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.white,
                          ),
                        )
                      : const BrioText(
                          'Create trainer profile',
                          style: TextStyle(
                            color: AppColors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return BrioText(
      title,
      style: const TextStyle(
        color: AppColors.textPrimary,
        fontSize: 15,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _InputField extends StatelessWidget {
  const _InputField({
    required this.controller,
    required this.label,
    required this.hint,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.validator,
    this.maxLines = 1,
    this.maxLength,
  });

  final TextEditingController controller;

  final String label;
  final String hint;

  final TextInputType? keyboardType;

  final TextInputAction? textInputAction;

  final TextCapitalization textCapitalization;

  final List<TextInputFormatter>? inputFormatters;

  final String? Function(String?)? validator;

  final int maxLines;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,

      keyboardType: keyboardType,

      textInputAction: textInputAction,

      textCapitalization: textCapitalization,

      inputFormatters: inputFormatters,

      validator: validator,

      maxLines: maxLines,

      maxLength: maxLength,

      style: const TextStyle(color: AppColors.textPrimary, fontSize: 13),

      decoration: InputDecoration(
        labelText: translateUi(label),

        hintText: translateUi(hint),

        alignLabelWithHint: maxLines > 1,

        filled: true,

        fillColor: AppColors.surface,

        labelStyle: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 12,
        ),

        hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 12),

        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 15,
        ),

        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: AppColors.border),
        ),

        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
        ),

        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: Colors.red),
        ),

        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: Colors.red, width: 1.4),
        ),
      ),
    );
  }
}
