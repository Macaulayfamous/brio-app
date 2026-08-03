import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../services/boxer_service.dart';
import 'boxer_home_screen.dart';

class BoxerProfileSetupScreen extends StatefulWidget {
  const BoxerProfileSetupScreen({
    super.key,
  });

  @override
  State<BoxerProfileSetupScreen> createState() {
    return _BoxerProfileSetupScreenState();
  }
}

class _BoxerProfileSetupScreenState
    extends State<BoxerProfileSetupScreen> {
  final GlobalKey<FormState> _formKey =
      GlobalKey<FormState>();

  final TextEditingController _fullNameController =
      TextEditingController();

  final TextEditingController _locationController =
      TextEditingController();

  final TextEditingController _bioController =
      TextEditingController();

  final TextEditingController _winsController =
      TextEditingController(text: '0');

  final TextEditingController _lossesController =
      TextEditingController(text: '0');

  final TextEditingController _drawsController =
      TextEditingController(text: '0');

  final TextEditingController _knockoutsController =
      TextEditingController(text: '0');

  late final BoxerService _boxerService;

  String _weightClass = 'Lightweight';
  String _stance = 'Orthodox';
  String _experienceLevel = 'Beginner';
  String _boxerType = 'Amateur';

  bool _isAvailable = true;
  bool _isSubmitting = false;

  static const List<String> _weightClasses = [
    'Flyweight',
    'Bantamweight',
    'Featherweight',
    'Lightweight',
    'Welterweight',
    'Middleweight',
    'Light Heavyweight',
    'Heavyweight',
  ];

  static const List<String> _stances = [
    'Orthodox',
    'Southpaw',
    'Switch',
  ];

  static const List<String> _experienceLevels = [
    'Beginner',
    'Intermediate',
    'Experienced',
    'Elite',
  ];

  static const List<String> _boxerTypes = [
    'Amateur',
    'Professional',
    'Recreational',
  ];

  @override
  void initState() {
    super.initState();

    _boxerService = BoxerService();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _locationController.dispose();
    _bioController.dispose();
    _winsController.dispose();
    _lossesController.dispose();
    _drawsController.dispose();
    _knockoutsController.dispose();

    _boxerService.dispose();

    super.dispose();
  }

  String? _requiredValidator(
    String? value,
    String fieldName,
  ) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter your $fieldName';
    }

    return null;
  }

  int _parseNumber(
    TextEditingController controller,
  ) {
    return int.tryParse(
          controller.text.trim(),
        ) ??
        0;
  }

  Future<void> _createProfile() async {
    FocusScope.of(context).unfocus();

    final isValid =
        _formKey.currentState?.validate() ?? false;

    if (!isValid || _isSubmitting) {
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final profile =
          await _boxerService.createProfile(
        profile: <String, dynamic>{
          'fullName':
              _fullNameController.text.trim(),
          'location':
              _locationController.text.trim(),
          'bio': _bioController.text.trim(),
          'weightClass': _weightClass,
          'stance': _stance,
          'experienceLevel':
              _experienceLevel,
          'boxerType': _boxerType,
          'wins': _parseNumber(
            _winsController,
          ),
          'losses': _parseNumber(
            _lossesController,
          ),
          'draws': _parseNumber(
            _drawsController,
          ),
          'knockouts': _parseNumber(
            _knockoutsController,
          ),
          'isAvailable': _isAvailable,
        },
      );

      if (!mounted) {
        return;
      }

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => BoxerHomeScreen(
            initialProfile: profile,
          ),
        ),
        (route) => false,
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
        'Your boxer profile could not be created.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                20,
                18,
                20,
                14,
              ),
              child: Row(
                children: [
                  Container(
                    width: 41,
                    height: 41,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius:
                          BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.sports_mma_rounded,
                      color: AppColors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Create boxer profile',
                      style: TextStyle(
                        color:
                            AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight:
                            FontWeight.w700,
                      ),
                    ),
                  ),
                  const Text(
                    'STEP 1 OF 1',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    20,
                    24,
                    20,
                    30,
                  ),
                  children: [
                    Text(
                      'Tell the boxing community\nwho you are.',
                      style: Theme.of(context)
                          .textTheme
                          .headlineLarge,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Your profile helps Brio recommend '
                      'compatible opponents and opportunities.',
                      style: Theme.of(context)
                          .textTheme
                          .bodyLarge
                          ?.copyWith(
                            color:
                                AppColors.textSecondary,
                          ),
                    ),
                    const SizedBox(height: 28),
                    const _FormSectionTitle(
                      title: 'Basic information',
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller:
                          _fullNameController,
                      validator: (value) {
                        return _requiredValidator(
                          value,
                          'full name',
                        );
                      },
                      textInputAction:
                          TextInputAction.next,
                      decoration:
                          const InputDecoration(
                        labelText: 'Full name',
                        hintText: 'Your full name',
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller:
                          _locationController,
                      validator: (value) {
                        return _requiredValidator(
                          value,
                          'location',
                        );
                      },
                      textInputAction:
                          TextInputAction.next,
                      decoration:
                          const InputDecoration(
                        labelText: 'Location',
                        hintText:
                            'City, state or country',
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _bioController,
                      maxLines: 4,
                      maxLength: 300,
                      textCapitalization:
                          TextCapitalization.sentences,
                      decoration:
                          const InputDecoration(
                        labelText: 'Boxing bio',
                        hintText:
                            'Tell people about your boxing journey',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 24),
                    const _FormSectionTitle(
                      title: 'Boxing details',
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: _weightClass,
                      decoration:
                          const InputDecoration(
                        labelText: 'Weight class',
                      ),
                      items: _weightClasses
                          .map(
                            (weightClass) =>
                                DropdownMenuItem<
                                    String>(
                              value: weightClass,
                              child: Text(
                                weightClass,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) {
                          return;
                        }

                        setState(() {
                          _weightClass = value;
                        });
                      },
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: _stance,
                      decoration:
                          const InputDecoration(
                        labelText: 'Stance',
                      ),
                      items: _stances
                          .map(
                            (stance) =>
                                DropdownMenuItem<
                                    String>(
                              value: stance,
                              child: Text(stance),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) {
                          return;
                        }

                        setState(() {
                          _stance = value;
                        });
                      },
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue:
                          _experienceLevel,
                      decoration:
                          const InputDecoration(
                        labelText:
                            'Experience level',
                      ),
                      items: _experienceLevels
                          .map(
                            (experience) =>
                                DropdownMenuItem<
                                    String>(
                              value: experience,
                              child: Text(
                                experience,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) {
                          return;
                        }

                        setState(() {
                          _experienceLevel = value;
                        });
                      },
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: _boxerType,
                      decoration:
                          const InputDecoration(
                        labelText: 'Boxer type',
                      ),
                      items: _boxerTypes
                          .map(
                            (type) =>
                                DropdownMenuItem<
                                    String>(
                              value: type,
                              child: Text(type),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) {
                          return;
                        }

                        setState(() {
                          _boxerType = value;
                        });
                      },
                    ),
                    const SizedBox(height: 24),
                    const _FormSectionTitle(
                      title: 'Fight record',
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _NumberField(
                            label: 'Wins',
                            controller:
                                _winsController,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _NumberField(
                            label: 'Losses',
                            controller:
                                _lossesController,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _NumberField(
                            label: 'Draws',
                            controller:
                                _drawsController,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _NumberField(
                            label: 'Knockouts',
                            controller:
                                _knockoutsController,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding:
                          const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius:
                            BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.border,
                        ),
                      ),
                      child: SwitchListTile.adaptive(
                        contentPadding:
                            EdgeInsets.zero,
                        value: _isAvailable,
                        activeTrackColor:
                            AppColors.primary,
                        title: const Text(
                          'Available for matches',
                          style: TextStyle(
                            color:
                                AppColors.textPrimary,
                            fontSize: 14,
                            fontWeight:
                                FontWeight.w600,
                          ),
                        ),
                        subtitle: const Text(
                          'Allow compatible fighters to '
                          'send you match requests.',
                          style: TextStyle(
                            color:
                                AppColors.textSecondary,
                            fontSize: 11.5,
                            height: 1.4,
                          ),
                        ),
                        onChanged: (value) {
                          setState(() {
                            _isAvailable = value;
                          });
                        },
                      ),
                    ),
                    const SizedBox(height: 28),
                    ElevatedButton(
                      onPressed: _isSubmitting
                          ? null
                          : _createProfile,
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child:
                                  CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color:
                                    AppColors.white,
                              ),
                            )
                          : const Row(
                              mainAxisAlignment:
                                  MainAxisAlignment
                                      .center,
                              children: [
                                Text(
                                  'Create profile',
                                ),
                                SizedBox(width: 10),
                                Icon(
                                  Icons
                                      .arrow_forward_rounded,
                                  size: 20,
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormSectionTitle extends StatelessWidget {
  const _FormSectionTitle({
    required this.title,
  });

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context)
          .textTheme
          .titleLarge
          ?.copyWith(
            fontSize: 18,
          ),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.label,
    required this.controller,
  });

  final String label;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(3),
      ],
      decoration: InputDecoration(
        labelText: label,
      ),
    );
  }
}