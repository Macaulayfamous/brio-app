import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../models/organizer_profile.dart';
import '../services/organizer_service.dart';

class OrganizerProfileSetupScreen extends StatefulWidget {
  const OrganizerProfileSetupScreen({super.key});

  @override
  State<OrganizerProfileSetupScreen> createState() {
    return _OrganizerProfileSetupScreenState();
  }
}

class _OrganizerProfileSetupScreenState
    extends State<OrganizerProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();

  final _organizationNameController = TextEditingController();

  final _representativeNameController = TextEditingController();

  final _phoneNumberController = TextEditingController();

  final _websiteController = TextEditingController();

  final _bioController = TextEditingController();

  final _cityController = TextEditingController();

  final _stateController = TextEditingController();

  final _countryController = TextEditingController(text: 'Mexico');

  final _yearsExperienceController = TextEditingController(text: '0');

  late final OrganizerService _organizerService;

  String _organizationType = 'PROMOTER';

  bool _isSubmitting = false;

  static const Map<String, String> _organizationTypes = <String, String>{
    'PROMOTER': 'Promoter',
    'BOXING_CLUB': 'Boxing club',
    'GYM': 'Gym',
    'ASSOCIATION': 'Association',
    'FEDERATION': 'Federation',
    'EVENT_COMPANY': 'Event company',
    'OTHER': 'Other',
  };

  @override
  void initState() {
    super.initState();

    _organizerService = OrganizerService();
  }

  @override
  void dispose() {
    _organizationNameController.dispose();

    _representativeNameController.dispose();

    _phoneNumberController.dispose();

    _websiteController.dispose();

    _bioController.dispose();

    _cityController.dispose();

    _stateController.dispose();

    _countryController.dispose();

    _yearsExperienceController.dispose();

    _organizerService.dispose();

    super.dispose();
  }

  String? _requiredValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return translateUi('This field is required');
    }

    return null;
  }

  String? _phoneValidator(String? value) {
    final requiredError = _requiredValidator(value);

    if (requiredError != null) {
      return requiredError;
    }

    if (value!.trim().length < 7) {
      return translateUi('Enter a valid phone number');
    }

    return null;
  }

  String? _yearsValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }

    final years = int.tryParse(value.trim());

    if (years == null || years < 0) {
      return translateUi('Enter a valid number');
    }

    return null;
  }

  String? _bioValidator(String? value) {
    if (value != null && value.trim().length > 1000) {
      return translateUi('Bio cannot exceed 1000 characters');
    }

    return null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final profile = await _organizerService.createProfile(
        organizationName: _organizationNameController.text,
        representativeName: _representativeNameController.text,
        organizationType: _organizationType,
        phoneNumber: _phoneNumberController.text,
        website: _websiteController.text,
        bio: _bioController.text,
        city: _cityController.text,
        state: _stateController.text,
        country: _countryController.text,
        yearsExperience:
            int.tryParse(_yearsExperienceController.text.trim()) ?? 0,
      );

      if (!mounted) {
        return;
      }

      Navigator.of(context).pop<OrganizerProfile>(profile);
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      _showError(error.message);
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showError('Could not create your organizer profile. Please try again.');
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: AppColors.background,
        elevation: 0,
        title: const BrioText(
          'Organizer profile',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              const BrioText(
                'Set up your organization',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              const BrioText(
                'Create your organizer profile before publishing events and managing fighters.',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 26),
              _Section(
                title: 'Organization',
                children: [
                  _TextField(
                    controller: _organizationNameController,
                    label: 'Organization name',
                    hint: 'Example: Tecate Boxing Club',
                    validator: _requiredValidator,
                  ),
                  _TextField(
                    controller: _representativeNameController,
                    label: 'Representative name',
                    hint: 'Your full name',
                    validator: _requiredValidator,
                  ),
                  DropdownButtonFormField<String>(
                    value: _organizationType,
                    decoration: _inputDecoration(label: 'Organization type'),
                    items: _organizationTypes.entries.map((entry) {
                      return DropdownMenuItem<String>(
                        value: entry.key,
                        child: BrioText(entry.value),
                      );
                    }).toList(),
                    onChanged: _isSubmitting
                        ? null
                        : (value) {
                            if (value == null) {
                              return;
                            }

                            setState(() {
                              _organizationType = value;
                            });
                          },
                  ),
                  const SizedBox(height: 16),
                  _TextField(
                    controller: _yearsExperienceController,
                    label: 'Years of experience',
                    hint: '0',
                    keyboardType: TextInputType.number,
                    validator: _yearsValidator,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _Section(
                title: 'Contact',
                children: [
                  _TextField(
                    controller: _phoneNumberController,
                    label: 'Phone number',
                    hint: '+52',
                    keyboardType: TextInputType.phone,
                    validator: _phoneValidator,
                  ),
                  _TextField(
                    controller: _websiteController,
                    label: 'Website (optional)',
                    hint: 'https://',
                    keyboardType: TextInputType.url,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _Section(
                title: 'Location',
                children: [
                  _TextField(
                    controller: _cityController,
                    label: 'City',
                    hint: 'City',
                    validator: _requiredValidator,
                  ),
                  _TextField(
                    controller: _stateController,
                    label: 'State',
                    hint: 'State',
                    validator: _requiredValidator,
                  ),
                  _TextField(
                    controller: _countryController,
                    label: 'Country',
                    hint: 'Country',
                    validator: _requiredValidator,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _Section(
                title: 'About',
                children: [
                  _TextField(
                    controller: _bioController,
                    label: 'Bio (optional)',
                    hint: 'Tell fighters and trainers about your organization',
                    maxLines: 5,
                    validator: _bioValidator,
                  ),
                ],
              ),
              const SizedBox(height: 26),
              SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: _isSubmitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.white,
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
                          'Create organizer profile',
                          style: TextStyle(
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

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BrioText(
            title,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }
}

class _TextField extends StatelessWidget {
  const _TextField({
    required this.controller,
    required this.label,
    required this.hint,
    this.keyboardType,
    this.validator,
    this.maxLines = 1,
  });

  final TextEditingController controller;

  final String label;
  final String hint;
  final TextInputType? keyboardType;

  final String? Function(String?)? validator;

  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        validator: validator,
        maxLines: maxLines,
        textInputAction: maxLines > 1
            ? TextInputAction.newline
            : TextInputAction.next,
        decoration: _inputDecoration(label: label, hint: hint),
      ),
    );
  }
}

InputDecoration _inputDecoration({required String label, String? hint}) {
  return InputDecoration(
    labelText: translateUi(label),
    hintText: hint == null ? null : translateUi(hint),
    filled: true,
    fillColor: AppColors.background,
    labelStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
    hintStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
    ),
  );
}
