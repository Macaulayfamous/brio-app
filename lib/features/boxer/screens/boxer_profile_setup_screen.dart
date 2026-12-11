import '../../../core/ui/brio_ui.dart';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../profile/weight_input.dart';
import 'package:brio/core/localization/app_locale.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../services/boxer_service.dart';
import 'boxer_home_screen.dart';

class BoxerProfileSetupScreen extends StatefulWidget {
  const BoxerProfileSetupScreen({super.key});

  @override
  State<BoxerProfileSetupScreen> createState() {
    return _BoxerProfileSetupScreenState();
  }
}

class _BoxerProfileSetupScreenState extends State<BoxerProfileSetupScreen> {
  final PageController _pageController = PageController();

  final GlobalKey<FormState> _profileFormKey = GlobalKey<FormState>();

  final GlobalKey<FormState> _detailsFormKey = GlobalKey<FormState>();

  final GlobalKey<FormState> _boxingFormKey = GlobalKey<FormState>();

  final GlobalKey<FormState> _sparringFormKey = GlobalKey<FormState>();

  late final BoxerService _boxerService;

  int _currentStep = 0;

  bool _isSubmitting = false;
  bool _isUploadingPhoto = false;
  bool _isUploadingProof = false;

  /*
   * STEP 1
   */

  final TextEditingController _fullNameController = TextEditingController();

  final TextEditingController _ringNameController = TextEditingController();

  String? _profilePhotoPath;

  String _profilePhotoUrl = '';

  /*
   * STEP 2
   */

  final TextEditingController _dateOfBirthController = TextEditingController();

  final TextEditingController _ageController = TextEditingController();

  final TextEditingController _cityController = TextEditingController();

  final TextEditingController _stateController = TextEditingController();

  final TextEditingController _countryController = TextEditingController(
    text: 'Mexico',
  );

  final TextEditingController _gymController = TextEditingController();

  final TextEditingController _trainerController = TextEditingController();

  String _ageDivision = 'Senior (18+)';

  /*
   * STEP 3
   */

  final TextEditingController _heightController = TextEditingController();

  final TextEditingController _weightController = TextEditingController();

  WeightEntry _weight = const WeightEntry();

  String _sparringCurrency = 'MXN';

  String _boxingLevel = 'Amateur';

  String _weightClass = 'Lightweight';

  String _stance = 'Orthodox';

  /*
   * STEP 4
   */

  final TextEditingController _amateurFightsController = TextEditingController(
    text: '0',
  );

  final TextEditingController _amateurWinsController = TextEditingController(
    text: '0',
  );

  final TextEditingController _amateurLossesController = TextEditingController(
    text: '0',
  );

  final TextEditingController _amateurDrawsController = TextEditingController(
    text: '0',
  );

  final TextEditingController _amateurKosController = TextEditingController(
    text: '0',
  );

  /*
   * STEP 5
   */

  final TextEditingController _professionalFightsController =
      TextEditingController(text: '0');

  final TextEditingController _professionalWinsController =
      TextEditingController(text: '0');

  final TextEditingController _professionalLossesController =
      TextEditingController(text: '0');

  final TextEditingController _professionalDrawsController =
      TextEditingController(text: '0');

  final TextEditingController _professionalKosController =
      TextEditingController(text: '0');

  String? _recordProofName;

  String _recordProofUrl = '';

  /*
   * STEP 6
   */

  final TextEditingController _sparringPriceController =
      TextEditingController();

  final TextEditingController _sparringRoundsController =
      TextEditingController();

  final TextEditingController _sparringDetailsController =
      TextEditingController();

  bool _paidSparringEnabled = false;

  static const List<String> _stepNames = [
    'Profile',
    'Details',
    'Boxing',
    'Amateur',
    'Pro',
    'Sparring',
  ];

  static const List<String> _ageDivisions = ['Junior', 'Youth', 'Senior (18+)'];

  static const List<String> _boxingLevels = [
    'Amateur',
    'Professional',
    'Recreational',
  ];

  static const List<String> _weightClasses = [
    'Flyweight',
    'Bantamweight',
    'Featherweight',
    'Lightweight',
    'Super Lightweight',
    'Welterweight',
    'Middleweight',
    'Super Middleweight',
    'Light Heavyweight',
    'Cruiserweight',
    'Heavyweight',
  ];

  static const List<String> _stances = ['Orthodox', 'Southpaw', 'Switch'];

  @override
  void initState() {
    super.initState();

    _boxerService = BoxerService();
  }

  @override
  void dispose() {
    _pageController.dispose();

    _fullNameController.dispose();
    _ringNameController.dispose();

    _dateOfBirthController.dispose();
    _ageController.dispose();

    _cityController.dispose();
    _stateController.dispose();
    _countryController.dispose();

    _gymController.dispose();
    _trainerController.dispose();

    _heightController.dispose();
    _weightController.dispose();

    _amateurFightsController.dispose();
    _amateurWinsController.dispose();
    _amateurLossesController.dispose();
    _amateurDrawsController.dispose();
    _amateurKosController.dispose();

    _professionalFightsController.dispose();
    _professionalWinsController.dispose();
    _professionalLossesController.dispose();
    _professionalDrawsController.dispose();
    _professionalKosController.dispose();

    _sparringPriceController.dispose();
    _sparringRoundsController.dispose();
    _sparringDetailsController.dispose();

    _boxerService.dispose();

    super.dispose();
  }

  String? _required(String? value, String field) {
    if (value == null || value.trim().isEmpty) {
      return tr('Enter your $field', 'Ingresa tu ${translateUi(field)}');
    }

    return null;
  }

  int _number(TextEditingController controller) {
    return int.tryParse(controller.text.trim()) ?? 0;
  }

  double _price() {
    return double.tryParse(_sparringPriceController.text.trim()) ?? 0;
  }

  Future<void> _pickProfilePhoto() async {
    if (_isUploadingPhoto) {
      return;
    }

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,

      allowedExtensions: ['jpg', 'jpeg', 'png'],

      allowMultiple: false,
    );

    if (result == null || result.files.isEmpty) {
      return;
    }

    final file = result.files.single;

    final path = file.path;

    if (path == null) {
      _showMessage('Could not access the selected photo.');

      return;
    }

    setState(() {
      _profilePhotoPath = path;

      _isUploadingPhoto = true;
    });

    try {
      final url = await _boxerService.uploadProfilePhoto(filePath: path);

      if (!mounted) {
        return;
      }

      setState(() {
        _profilePhotoUrl = url;
      });

      _showMessage('Profile photo uploaded.');
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      _showMessage(error.message);
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showMessage('Could not upload profile photo.');
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingPhoto = false;
        });
      }
    }
  }

  Future<void> _pickRecordProof() async {
    if (_isUploadingProof) {
      return;
    }

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,

      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],

      allowMultiple: false,
    );

    if (result == null || result.files.isEmpty) {
      return;
    }

    final file = result.files.single;

    final path = file.path;

    if (path == null) {
      _showMessage('Could not access the selected file.');

      return;
    }

    setState(() {
      _recordProofName = file.name;

      _isUploadingProof = true;
    });

    try {
      final url = await _boxerService.uploadRecordProof(filePath: path);

      if (!mounted) {
        return;
      }

      setState(() {
        _recordProofUrl = url;
      });

      _showMessage('Record proof uploaded.');
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      _showMessage(error.message);
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showMessage('Could not upload record proof.');
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingProof = false;
        });
      }
    }
  }

  Future<void> _selectDateOfBirth() async {
    final now = DateTime.now();

    final selected = await showDatePicker(
      context: context,

      initialDate: DateTime(now.year - 18),

      firstDate: DateTime(now.year - 100),

      lastDate: now,
    );

    if (selected == null) {
      return;
    }

    final age = _calculateAge(selected);

    setState(() {
      _dateOfBirthController.text =
          '${selected.year}-'
          '${selected.month.toString().padLeft(2, '0')}-'
          '${selected.day.toString().padLeft(2, '0')}';

      _ageController.text = age.toString();

      if (age < 18) {
        _ageDivision = 'Youth';
      } else {
        _ageDivision = 'Senior (18+)';
      }
    });
  }

  int _calculateAge(DateTime birthDate) {
    final today = DateTime.now();

    var age = today.year - birthDate.year;

    if (today.month < birthDate.month ||
        (today.month == birthDate.month && today.day < birthDate.day)) {
      age--;
    }

    return age;
  }

  Future<void> _goToStep(int step) async {
    if (step < 0 || step > 5) {
      return;
    }

    setState(() {
      _currentStep = step;
    });

    await _pageController.animateToPage(
      step,

      duration: const Duration(milliseconds: 250),

      curve: Curves.easeOut,
    );
  }

  Future<void> _nextStep() async {
    FocusScope.of(context).unfocus();

    if (_currentStep == 0) {
      final valid = _profileFormKey.currentState?.validate() ?? false;

      if (!valid) {
        return;
      }

      if (_profilePhotoUrl.isEmpty) {
        _showMessage('Please upload your profile photo.');

        return;
      }

      await _goToStep(1);

      return;
    }

    if (_currentStep == 1) {
      final valid = _detailsFormKey.currentState?.validate() ?? false;

      if (!valid) {
        return;
      }

      await _goToStep(2);

      return;
    }

    if (_currentStep == 2) {
      final valid = _boxingFormKey.currentState?.validate() ?? false;

      if (!valid) {
        return;
      }

      await _goToStep(3);

      return;
    }

    if (_currentStep == 3) {
      await _goToStep(4);

      return;
    }

    if (_currentStep == 4) {
      await _goToStep(5);

      return;
    }

    await _createProfile();
  }

  Future<void> _previousStep() async {
    if (_currentStep == 0) {
      Navigator.of(context).maybePop();

      return;
    }

    await _goToStep(_currentStep - 1);
  }

  Future<void> _createProfile() async {
    if (_isSubmitting) {
      return;
    }

    final valid = _sparringFormKey.currentState?.validate() ?? false;

    if (!valid) {
      return;
    }

    if (_paidSparringEnabled && _price() <= 0) {
      _showMessage('Enter a valid sparring price.');

      return;
    }

    if (_paidSparringEnabled && _number(_sparringRoundsController) <= 0) {
      _showMessage('Enter the number of rounds included.');

      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final profile = await _boxerService.createProfile(
        profile: <String, dynamic>{
          'fullName': _fullNameController.text.trim(),

          'ringName': _ringNameController.text.trim(),

          'dateOfBirth': _dateOfBirthController.text.trim(),

          'age': _number(_ageController),

          'ageDivision': _ageDivision,

          'city': _cityController.text.trim(),

          'state': _stateController.text.trim(),

          'country': _countryController.text.trim(),

          'gym': _gymController.text.trim(),

          'trainer': _trainerController.text.trim(),

          'boxingLevel': _boxingLevel,

          'height': _heightController.text.trim(),

          'weightValue': _weight.value,

          'weightUnit': _weight.unit,

          'weightClass': _weightClass,

          'stance': _stance,

          'amateurRecord': {
            'fights': _number(_amateurFightsController),

            'wins': _number(_amateurWinsController),

            'losses': _number(_amateurLossesController),

            'draws': _number(_amateurDrawsController),

            'kos': _number(_amateurKosController),
          },

          'professionalRecord': {
            'fights': _number(_professionalFightsController),

            'wins': _number(_professionalWinsController),

            'losses': _number(_professionalLossesController),

            'draws': _number(_professionalDrawsController),

            'kos': _number(_professionalKosController),
          },

          'profilePhotoUrl': _profilePhotoUrl,

          'recordProofUrl': _recordProofUrl,

          'paidSparring': {
            'enabled': _paidSparringEnabled,

            if (_paidSparringEnabled) 'price': _price(),

            if (_paidSparringEnabled) 'currency': _sparringCurrency,

            if (_paidSparringEnabled)
              'roundsIncluded': _number(_sparringRoundsController),

            if (_paidSparringEnabled)
              'details': _sparringDetailsController.text.trim(),
          },
        },
      );

      if (!mounted) {
        return;
      }

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => BoxerHomeScreen(initialProfile: profile),
        ),
        (_) => false,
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

      _showMessage('Your boxer profile could not be created.');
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
      ..showSnackBar(SnackBar(content: BrioText(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),

            _buildProgress(),

            const Divider(height: 1, color: AppColors.divider),

            Expanded(
              child: PageView(
                controller: _pageController,

                physics: const NeverScrollableScrollPhysics(),

                children: [
                  _buildProfileStep(),

                  _buildDetailsStep(),

                  _buildBoxingStep(),

                  _buildAmateurRecordStep(),

                  _buildProfessionalRecordStep(),

                  _buildSparringStep(),
                ],
              ),
            ),

            _buildBottomNavigation(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),

      child: Row(
        children: [
          SizedBox(
            width: 38,

            height: 38,

            child: IconButton(
              padding: EdgeInsets.zero,

              onPressed: _previousStep,

              icon: const Icon(
                Icons.arrow_back_ios_new_rounded,

                size: 17,

                color: AppColors.textPrimary,
              ),
            ),
          ),

          const Expanded(
            child: BrioText(
              'Create Boxer',

              textAlign: TextAlign.center,

              style: TextStyle(
                color: AppColors.textPrimary,

                fontSize: 17,

                fontWeight: FontWeight.w700,
              ),
            ),
          ),

          SizedBox(
            width: 38,

            child: BrioText(
              '${_currentStep + 1}/6',

              textAlign: TextAlign.center,

              style: const TextStyle(
                color: AppColors.goldDark,

                fontSize: 11,

                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgress() {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),

          child: Column(
            children: [
              Row(
                children: List.generate(6, (index) {
                  final completed = index < _currentStep;

                  final active = index == _currentStep;

                  return Expanded(
                    child: Row(
                      children: [
                        if (index > 0)
                          Expanded(
                            child: Container(
                              height: 2,

                              color: index <= _currentStep
                                  ? AppColors.primary
                                  : AppColors.border,
                            ),
                          ),

                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),

                          width: active ? 25 : 22,

                          height: active ? 25 : 22,

                          alignment: Alignment.center,

                          decoration: BoxDecoration(
                            shape: BoxShape.circle,

                            color: active
                                ? AppColors.primary
                                : completed
                                ? AppColors.primary
                                : AppColors.white,

                            border: Border.all(
                              color: active
                                  ? AppColors.primary
                                  : completed
                                  ? AppColors.primary
                                  : AppColors.border,
                            ),
                          ),

                          child: completed
                              ? const Icon(
                                  Icons.check_rounded,

                                  color: AppColors.white,

                                  size: 13,
                                )
                              : BrioText(
                                  '${index + 1}',

                                  style: TextStyle(
                                    color: active
                                        ? AppColors.primary
                                        : AppColors.textMuted,

                                    fontSize: 9.5,

                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),

                        if (index < 5)
                          Expanded(
                            child: Container(
                              height: 2,

                              color: index < _currentStep
                                  ? AppColors.primary
                                  : AppColors.border,
                            ),
                          ),
                      ],
                    ),
                  );
                }),
              ),

              const SizedBox(height: 7),

              BrioText(
                tr(
                  'Step ${_currentStep + 1} of 6 · ${_stepNames[_currentStep]}',
                  'Paso ${_currentStep + 1} de 6 · ${translateUi(_stepNames[_currentStep])}',
                ),

                style: const TextStyle(
                  color: AppColors.goldDark,

                  fontSize: 10.5,

                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildProfileStep() {
    return Form(
      key: _profileFormKey,

      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            const _StepHeading(
              title: 'Create your profile',

              subtitle: 'Start with your photo and boxing identity.',
            ),

            const SizedBox(height: 24),

            Center(
              child: Column(
                children: [
                  GestureDetector(
                    onTap: _isUploadingPhoto ? null : _pickProfilePhoto,

                    child: Container(
                      width: 126,

                      height: 126,

                      clipBehavior: Clip.antiAlias,

                      decoration: BoxDecoration(
                        shape: BoxShape.circle,

                        color: AppColors.surfaceMuted,

                        border: Border.all(
                          color: AppColors.goldBorder,

                          width: 2,
                        ),
                      ),

                      child: _profilePhotoPath != null
                          ? Image.file(
                              File(_profilePhotoPath!),

                              fit: BoxFit.cover,
                            )
                          : const Icon(
                              Icons.person_rounded,

                              size: 56,

                              color: AppColors.textMuted,
                            ),
                    ),
                  ),

                  const SizedBox(height: 13),

                  SizedBox(
                    height: 40,

                    child: ElevatedButton.icon(
                      onPressed: _isUploadingPhoto ? null : _pickProfilePhoto,

                      icon: _isUploadingPhoto
                          ? const SizedBox(
                              width: 16,

                              height: 16,

                              child: CircularProgressIndicator(
                                strokeWidth: 2,

                                color: AppColors.blueDark,
                              ),
                            )
                          : const Icon(Icons.upload_rounded, size: 17),

                      label: BrioOneLine(
                        _isUploadingPhoto ? 'Uploading...' : 'Upload Photo',
                      ),

                      style: ElevatedButton.styleFrom(
                        elevation: 0,

                        backgroundColor: AppColors.blueSoft,

                        foregroundColor: AppColors.blueDark,

                        padding: const EdgeInsets.symmetric(horizontal: 22),
                      ),
                    ),
                  ),

                  const SizedBox(height: 7),

                  const BrioText(
                    'Best: square, clear face, no filters',

                    style: TextStyle(
                      color: AppColors.textMuted,

                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            const _SectionTitle(title: 'Basic information'),

            const SizedBox(height: 13),

            _Field(
              label: 'Full name',

              hint: 'Miguel Santos',

              controller: _fullNameController,

              validator: (value) => _required(value, 'full name'),
            ),

            const SizedBox(height: 13),

            _Field(
              label: 'Ring name',

              hint: 'El Tormenta',

              controller: _ringNameController,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailsStep() {
    return Form(
      key: _detailsFormKey,

      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            const _StepHeading(
              title: 'Personal details',

              subtitle: 'Add your age, location and gym information.',
            ),

            const SizedBox(height: 22),

            Container(
              width: double.infinity,

              padding: const EdgeInsets.all(13),

              decoration: BoxDecoration(
                color: AppColors.goldSoft,

                borderRadius: BorderRadius.circular(8),

                border: Border.all(color: AppColors.goldBorder),
              ),

              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Icon(
                    Icons.verified_user_outlined,

                    size: 18,

                    color: AppColors.goldDark,
                  ),

                  SizedBox(width: 9),

                  Expanded(
                    child: BrioText(
                      'Age and age division are important for matching and eligibility checks.',

                      style: TextStyle(
                        color: AppColors.textSecondary,

                        fontSize: 11,

                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            const _SectionTitle(title: 'Age'),

            const SizedBox(height: 13),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Expanded(
                  flex: 2,

                  child: _Field(
                    label: 'Date of birth',

                    hint: 'YYYY-MM-DD',

                    controller: _dateOfBirthController,

                    readOnly: true,

                    onTap: _selectDateOfBirth,

                    suffixIcon: Icons.calendar_month_outlined,

                    validator: (value) => _required(value, 'date of birth'),
                  ),
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: _Field(
                    label: 'Age',

                    controller: _ageController,

                    readOnly: true,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 13),

            _Dropdown(
              label: 'Age division',

              value: _ageDivision,

              options: _ageDivisions,

              onChanged: (value) {
                setState(() {
                  _ageDivision = value;
                });
              },
            ),

            const SizedBox(height: 24),

            const _SectionTitle(title: 'Location & gym'),

            const SizedBox(height: 13),

            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 340) {
                  return Column(
                    children: [
                      _Field(
                        label: 'City',

                        hint: 'Mexico City',

                        controller: _cityController,

                        validator: (value) => _required(value, 'city'),
                      ),

                      const SizedBox(height: 13),

                      _Field(
                        label: 'State',

                        hint: 'CDMX',

                        controller: _stateController,

                        validator: (value) => _required(value, 'state'),
                      ),
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Expanded(
                      child: _Field(
                        label: 'City',

                        hint: 'Mexico City',

                        controller: _cityController,

                        validator: (value) => _required(value, 'city'),
                      ),
                    ),

                    const SizedBox(width: 10),

                    Expanded(
                      child: _Field(
                        label: 'State',

                        hint: 'CDMX',

                        controller: _stateController,

                        validator: (value) => _required(value, 'state'),
                      ),
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 13),

            _Field(
              label: 'Country',

              controller: _countryController,

              validator: (value) => _required(value, 'country'),
            ),

            const SizedBox(height: 13),

            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 340) {
                  return Column(
                    children: [
                      _Field(
                        label: 'Gym',

                        hint: 'Gym name',

                        controller: _gymController,
                      ),

                      const SizedBox(height: 13),

                      _Field(
                        label: 'Trainer',

                        hint: 'Trainer name',

                        controller: _trainerController,
                      ),
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Expanded(
                      child: _Field(
                        label: 'Gym',

                        hint: 'Gym name',

                        controller: _gymController,
                      ),
                    ),

                    const SizedBox(width: 10),

                    Expanded(
                      child: _Field(
                        label: 'Trainer',

                        hint: 'Trainer name',

                        controller: _trainerController,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBoxingStep() {
    return Form(
      key: _boxingFormKey,

      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            const _StepHeading(
              title: 'Boxing details',

              subtitle: 'Tell Brio about your fighting profile.',
            ),

            const SizedBox(height: 24),

            const _SectionTitle(title: 'Experience'),

            const SizedBox(height: 13),

            _Dropdown(
              label: 'Boxing level',

              value: _boxingLevel,

              options: _boxingLevels,

              onChanged: (value) {
                setState(() {
                  _boxingLevel = value;
                });
              },
            ),

            const SizedBox(height: 24),

            const _SectionTitle(title: 'Physical details'),

            const SizedBox(height: 13),

            // Height is optional (UAT-011); weight is a number + KG/LB (UAT-012).
            _Field(
              label: 'Height (optional)',

              hint: '5\'10" / 178 cm',

              controller: _heightController,
            ),

            const SizedBox(height: 13),

            WeightInput(
              initial: _weight,
              onChanged: (value) => _weight = value,
            ),

            const SizedBox(height: 13),

            _Dropdown(
              label: 'Weight class',

              value: _weightClass,

              options: _weightClasses,

              onChanged: (value) {
                setState(() {
                  _weightClass = value;
                });
              },
            ),

            const SizedBox(height: 13),

            _Dropdown(
              label: 'Stance',

              value: _stance,

              options: _stances,

              onChanged: (value) {
                setState(() {
                  _stance = value;
                });
              },
            ),

            const SizedBox(height: 22),

            Container(
              padding: const EdgeInsets.all(13),

              decoration: BoxDecoration(
                color: AppColors.blueSoft,

                borderRadius: BorderRadius.circular(8),
              ),

              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Icon(
                    Icons.info_outline_rounded,

                    color: AppColors.blueDark,

                    size: 18,
                  ),

                  SizedBox(width: 9),

                  Expanded(
                    child: BrioText(
                      'These details help Brio calculate stronger opponent recommendations.',

                      style: TextStyle(
                        color: AppColors.blueDark,

                        fontSize: 11,

                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAmateurRecordStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const _StepHeading(
            title: 'Amateur record',

            subtitle: 'Add your amateur boxing history.',
          ),

          const SizedBox(height: 24),

          Container(
            padding: const EdgeInsets.all(15),

            decoration: BoxDecoration(
              color: AppColors.surface,

              borderRadius: BorderRadius.circular(10),

              border: Border.all(color: AppColors.border),
            ),

            child: _ResponsiveRecordFields(
              fights: _amateurFightsController,

              wins: _amateurWinsController,

              losses: _amateurLossesController,

              draws: _amateurDrawsController,

              kos: _amateurKosController,
            ),
          ),

          const SizedBox(height: 18),

          Container(
            padding: const EdgeInsets.all(13),

            decoration: BoxDecoration(
              color: AppColors.goldSoft,

              borderRadius: BorderRadius.circular(8),

              border: Border.all(color: AppColors.goldBorder),
            ),

            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Icon(
                  Icons.workspace_premium_outlined,

                  size: 18,

                  color: AppColors.goldDark,
                ),

                SizedBox(width: 9),

                Expanded(
                  child: BrioText(
                    'Enter zero for any record field that does not apply.',

                    style: TextStyle(
                      color: AppColors.textSecondary,

                      fontSize: 11,

                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfessionalRecordStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const _StepHeading(
            title: 'Professional record',

            subtitle:
                'Add your professional history and optional record proof.',
          ),

          const SizedBox(height: 24),

          Container(
            padding: const EdgeInsets.all(15),

            decoration: BoxDecoration(
              color: AppColors.surface,

              borderRadius: BorderRadius.circular(10),

              border: Border.all(color: AppColors.border),
            ),

            child: _ResponsiveRecordFields(
              fights: _professionalFightsController,

              wins: _professionalWinsController,

              losses: _professionalLossesController,

              draws: _professionalDrawsController,

              kos: _professionalKosController,
            ),
          ),

          const SizedBox(height: 24),

          const _SectionTitle(title: 'Record proof'),

          const SizedBox(height: 6),

          const BrioText(
            'Optional. Upload supporting proof of your boxing record.',

            style: TextStyle(
              color: AppColors.textSecondary,

              fontSize: 11,

              height: 1.4,
            ),
          ),

          const SizedBox(height: 12),

          Container(
            width: double.infinity,

            padding: const EdgeInsets.all(14),

            decoration: BoxDecoration(
              color: AppColors.white,

              borderRadius: BorderRadius.circular(9),

              border: Border.all(color: AppColors.border),
            ),

            child: Column(
              children: [
                Container(
                  width: 46,

                  height: 46,

                  decoration: BoxDecoration(
                    color: AppColors.blueSoft,

                    borderRadius: BorderRadius.circular(9),
                  ),

                  child: const Icon(
                    Icons.description_outlined,

                    color: AppColors.blueDark,

                    size: 23,
                  ),
                ),

                const SizedBox(height: 10),

                BrioText(
                  _recordProofName ?? 'No record proof uploaded',

                  maxLines: 1,

                  overflow: TextOverflow.ellipsis,

                  textAlign: TextAlign.center,

                  style: const TextStyle(
                    color: AppColors.textPrimary,

                    fontSize: 12.5,

                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 4),

                const BrioText(
                  'PDF, JPG, JPEG or PNG',

                  style: TextStyle(color: AppColors.textMuted, fontSize: 10.5),
                ),

                const SizedBox(height: 12),

                SizedBox(
                  width: double.infinity,

                  height: 42,

                  child: OutlinedButton.icon(
                    onPressed: _isUploadingProof ? null : _pickRecordProof,

                    icon: _isUploadingProof
                        ? const SizedBox(
                            width: 16,

                            height: 16,

                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.upload_file_rounded, size: 18),

                    label: BrioOneLine(
                      _isUploadingProof
                          ? 'Uploading...'
                          : 'Upload record proof',
                    ),

                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.blueDark,

                      side: const BorderSide(color: AppColors.blueDark),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSparringStep() {
    return Form(
      key: _sparringFormKey,

      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            const _StepHeading(
              title: 'Sparring services',

              subtitle:
                  'Choose whether you want to charge for sparring sessions.',
            ),

            const SizedBox(height: 24),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),

              decoration: BoxDecoration(
                color: AppColors.surface,

                borderRadius: BorderRadius.circular(9),

                border: Border.all(color: AppColors.border),
              ),

              child: SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,

                value: _paidSparringEnabled,

                activeTrackColor: AppColors.primary,

                activeThumbColor: AppColors.primary,

                title: const BrioText(
                  'Offer paid sparring',

                  style: TextStyle(
                    color: AppColors.textPrimary,

                    fontSize: 13.5,

                    fontWeight: FontWeight.w700,
                  ),
                ),

                subtitle: const Padding(
                  padding: EdgeInsets.only(top: 4),

                  child: BrioText(
                    'Set your price and rounds for accepted sparring sessions.',

                    style: TextStyle(
                      color: AppColors.textSecondary,

                      fontSize: 11,

                      height: 1.4,
                    ),
                  ),
                ),

                onChanged: (value) {
                  setState(() {
                    _paidSparringEnabled = value;
                  });
                },
              ),
            ),

            if (_paidSparringEnabled) ...[
              const SizedBox(height: 24),

              const _SectionTitle(title: 'Pricing'),

              const SizedBox(height: 13),

              // Amount + MXN/USD; switching currency never converts (UAT-014).
              PriceInput(
                initialAmount: _price() > 0 ? _price() : null,
                initialCurrency: _sparringCurrency,
                onChanged: (amount, currency) {
                  _sparringPriceController.text = amount == null
                      ? ''
                      : amount.toString();
                  _sparringCurrency = currency;
                },
              ),

              const SizedBox(height: 13),

              _Field(
                label: 'Rounds included',

                hint: '6',

                controller: _sparringRoundsController,

                keyboardType: TextInputType.number,

                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,

                  LengthLimitingTextInputFormatter(2),
                ],

                validator: (value) {
                  final parsed = int.tryParse(value?.trim() ?? '');

                  if (parsed == null || parsed <= 0) {
                    return translateUi('Enter rounds');
                  }

                  return null;
                },
              ),

              const SizedBox(height: 13),

              _Field(
                label: 'Service details',

                hint: 'Example: technical sparring, gloves required',

                controller: _sparringDetailsController,

                maxLines: 3,
              ),

              const SizedBox(height: 18),

              Container(
                padding: const EdgeInsets.all(13),

                decoration: BoxDecoration(
                  color: AppColors.goldSoft,

                  borderRadius: BorderRadius.circular(8),

                  border: Border.all(color: AppColors.goldBorder),
                ),

                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    const Icon(
                      Icons.payments_outlined,

                      color: AppColors.goldDark,

                      size: 19,
                    ),

                    const SizedBox(width: 9),

                    Expanded(
                      child: BrioText(
                        _price() > 0 && _number(_sparringRoundsController) > 0
                            ? tr(
                                'Your offer: MX\$${_price().toStringAsFixed(0)} for ${_number(_sparringRoundsController)} rounds.',
                                'Tu oferta: MX\$${_price().toStringAsFixed(0)} por ${_number(_sparringRoundsController)} rounds.',
                              )
                            : 'Your price and rounds will be shown before another user submits a sparring request.',

                        style: const TextStyle(
                          color: AppColors.textSecondary,

                          fontSize: 11,

                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              const SizedBox(height: 18),

              Container(
                width: double.infinity,

                padding: const EdgeInsets.all(14),

                decoration: BoxDecoration(
                  color: AppColors.blueSoft,

                  borderRadius: BorderRadius.circular(8),
                ),

                child: const Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,

                      size: 18,

                      color: AppColors.blueDark,
                    ),

                    SizedBox(width: 9),

                    Expanded(
                      child: BrioText(
                        'You can enable paid sparring later from your profile settings.',

                        style: TextStyle(
                          color: AppColors.blueDark,

                          fontSize: 11,

                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNavigation() {
    final isLast = _currentStep == 5;

    final busy = _isSubmitting || _isUploadingPhoto || _isUploadingProof;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),

      decoration: const BoxDecoration(
        color: AppColors.white,

        border: Border(top: BorderSide(color: AppColors.divider)),
      ),

      child: Row(
        children: [
          if (_currentStep > 0)
            Expanded(
              child: SizedBox(
                height: 47,

                child: OutlinedButton(
                  onPressed: busy ? null : _previousStep,

                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,

                    side: const BorderSide(color: AppColors.border),
                  ),

                  child: const BrioText(
                    'Back',

                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),

          if (_currentStep > 0) const SizedBox(width: 10),

          Expanded(
            flex: _currentStep == 0 ? 1 : 2,

            child: SizedBox(
              height: 47,

              child: ElevatedButton(
                onPressed: busy ? null : _nextStep,

                style: ElevatedButton.styleFrom(
                  elevation: 0,

                  backgroundColor: AppColors.primary,

                  foregroundColor: AppColors.white,
                ),

                child: _isSubmitting
                    ? SizedBox(
                        width: 19,

                        height: 19,

                        child: CircularProgressIndicator(
                          strokeWidth: 2,

                          color: isLast ? AppColors.primary : AppColors.white,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,

                        mainAxisAlignment: MainAxisAlignment.center,

                        children: [
                          Flexible(
                            child: BrioText(
                              isLast ? 'Create profile' : 'Continue',

                              style: const TextStyle(
                                fontSize: 13.5,

                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),

                          if (!isLast) ...[
                            const SizedBox(width: 7),

                            const Icon(Icons.arrow_forward_rounded, size: 18),
                          ],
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

class _StepHeading extends StatelessWidget {
  const _StepHeading({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        BrioText(
          title,

          style: const TextStyle(
            color: AppColors.textPrimary,

            fontSize: 20,

            height: 1.15,

            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 7),

        BrioText(
          subtitle,

          style: const TextStyle(
            color: AppColors.textSecondary,

            fontSize: 12,

            height: 1.45,
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,

          height: 16,

          decoration: BoxDecoration(
            color: AppColors.primary,

            borderRadius: BorderRadius.circular(4),
          ),
        ),

        const SizedBox(width: 8),

        Flexible(
          child: BrioText(
            title,

            style: const TextStyle(
              color: AppColors.textPrimary,

              fontSize: 14,

              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.controller,
    this.hint,
    this.validator,
    this.keyboardType,
    this.inputFormatters,
    this.readOnly = false,
    this.onTap,
    this.maxLines = 1,
    this.suffixIcon,
  });

  final String label;

  final TextEditingController controller;

  final String? hint;

  final String? Function(String?)? validator;

  final TextInputType? keyboardType;

  final List<TextInputFormatter>? inputFormatters;

  final bool readOnly;

  final VoidCallback? onTap;

  final int maxLines;

  final IconData? suffixIcon;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        BrioText(
          label,

          style: const TextStyle(
            color: AppColors.textSecondary,

            fontSize: 11,

            fontWeight: FontWeight.w500,
          ),
        ),

        const SizedBox(height: 6),

        TextFormField(
          controller: controller,

          validator: validator,

          keyboardType: keyboardType,

          inputFormatters: inputFormatters,

          readOnly: readOnly,

          onTap: onTap,

          maxLines: maxLines,

          style: const TextStyle(color: AppColors.textPrimary, fontSize: 13),

          decoration: InputDecoration(
            hintText: hint == null ? null : translateUi(hint!),

            hintStyle: const TextStyle(
              color: AppColors.textMuted,

              fontSize: 12,
            ),

            suffixIcon: suffixIcon == null
                ? null
                : Icon(suffixIcon, size: 17, color: AppColors.blueDark),

            filled: true,

            fillColor: AppColors.white,

            isDense: true,

            contentPadding: const EdgeInsets.symmetric(
              horizontal: 11,

              vertical: 12,
            ),

            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),

              borderSide: const BorderSide(color: AppColors.border),
            ),

            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),

              borderSide: const BorderSide(
                color: AppColors.blueDark,

                width: 1.4,
              ),
            ),

            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),

              borderSide: const BorderSide(color: AppColors.error),
            ),

            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),

              borderSide: const BorderSide(color: AppColors.error, width: 1.3),
            ),
          ),
        ),
      ],
    );
  }
}

class _Dropdown extends StatelessWidget {
  const _Dropdown({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String value;

  final List<String> options;

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        BrioText(
          label,

          style: const TextStyle(
            color: AppColors.textSecondary,

            fontSize: 11,

            fontWeight: FontWeight.w500,
          ),
        ),

        const SizedBox(height: 6),

        DropdownButtonFormField<String>(
          initialValue: value,

          isExpanded: true,

          style: const TextStyle(color: AppColors.textPrimary, fontSize: 13),

          iconEnabledColor: AppColors.blueDark,

          decoration: InputDecoration(
            filled: true,

            fillColor: AppColors.white,

            isDense: true,

            contentPadding: const EdgeInsets.symmetric(
              horizontal: 11,

              vertical: 12,
            ),

            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),

              borderSide: const BorderSide(color: AppColors.border),
            ),

            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),

              borderSide: const BorderSide(
                color: AppColors.blueDark,

                width: 1.4,
              ),
            ),
          ),

          items: options
              .map(
                (item) => DropdownMenuItem<String>(
                  value: item,

                  child: BrioText(item),
                ),
              )
              .toList(),

          onChanged: (value) {
            if (value != null) {
              onChanged(value);
            }
          },
        ),
      ],
    );
  }
}

class _ResponsiveRecordFields extends StatelessWidget {
  const _ResponsiveRecordFields({
    required this.fights,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.kos,
  });

  final TextEditingController fights;
  final TextEditingController wins;
  final TextEditingController losses;
  final TextEditingController draws;
  final TextEditingController kos;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 10.0;

        final narrow = constraints.maxWidth < 330;

        final fieldWidth = narrow
            ? (constraints.maxWidth - spacing) / 2
            : (constraints.maxWidth - spacing * 2) / 3;

        return Wrap(
          spacing: spacing,

          runSpacing: 14,

          children: [
            SizedBox(
              width: fieldWidth,

              child: _NumberField(label: 'Fights', controller: fights),
            ),

            SizedBox(
              width: fieldWidth,

              child: _NumberField(label: 'Wins', controller: wins),
            ),

            SizedBox(
              width: fieldWidth,

              child: _NumberField(label: 'Losses', controller: losses),
            ),

            SizedBox(
              width: fieldWidth,

              child: _NumberField(label: 'Draws', controller: draws),
            ),

            SizedBox(
              width: fieldWidth,

              child: _NumberField(label: 'KO', controller: kos),
            ),
          ],
        );
      },
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({required this.label, required this.controller});

  final String label;

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return _Field(
      label: label,

      controller: controller,

      keyboardType: TextInputType.number,

      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,

        LengthLimitingTextInputFormatter(3),
      ],
    );
  }
}
