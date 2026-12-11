import '../../../../core/ui/brio_ui.dart';
import 'package:flutter/material.dart';
import 'package:brio/core/localization/app_locale.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/session_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_snackbar.dart';

import '../../models/boxer_profile.dart';
import '../../services/boxer_service.dart';

class SparringSettingsScreen extends StatefulWidget {
  const SparringSettingsScreen({required this.profile, super.key});

  final BoxerProfile profile;

  @override
  State<SparringSettingsScreen> createState() {
    return _SparringSettingsScreenState();
  }
}

class _SparringSettingsScreenState extends State<SparringSettingsScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _priceController = TextEditingController();

  final TextEditingController _roundsController = TextEditingController();

  final TextEditingController _detailsController = TextEditingController();

  late final ApiClient _apiClient;

  late final BoxerService _boxerService;

  /*
   * We keep the latest profile here.
   *
   * Saving does NOT navigate away.
   * When the user eventually presses Back,
   * this refreshed profile is returned to
   * BoxerSettingsScreen.
   */
  late BoxerProfile _latestProfile;

  bool _enabled = false;

  bool _isLoading = true;

  bool _isSaving = false;

  String? _errorMessage;

  /// MXN or USD; changing it never converts the amount (UAT-014).
  String _currency = 'MXN';

  @override
  void initState() {
    super.initState();

    _latestProfile = widget.profile;

    _apiClient = ApiClient();

    _boxerService = BoxerService();

    _priceController.addListener(_refreshUi);

    _roundsController.addListener(_refreshUi);

    _detailsController.addListener(_refreshUi);

    _loadSettings();
  }

  @override
  void dispose() {
    _priceController.removeListener(_refreshUi);

    _roundsController.removeListener(_refreshUi);

    _detailsController.removeListener(_refreshUi);

    _priceController.dispose();

    _roundsController.dispose();

    _detailsController.dispose();

    _apiClient.close();

    _boxerService.dispose();

    super.dispose();
  }

  void _refreshUi() {
    if (!mounted) {
      return;
    }

    setState(() {});
  }

  /*
   * Return the newest boxer profile only
   * when the user intentionally leaves
   * the screen.
   */
  void _closeScreen() {
    if (_isSaving) {
      return;
    }

    Navigator.of(context).pop(_latestProfile);
  }

  Future<String> _requireIdToken() async {
    final token = await SessionService.getIdToken();

    if (token == null || token.trim().isEmpty) {
      throw const ApiException(
        message: 'Your session has expired. Please sign in again.',
        statusCode: 401,
      );
    }

    return token.trim();
  }

  Future<void> _loadSettings() async {
    if (mounted) {
      setState(() {
        _isLoading = true;

        _errorMessage = null;
      });
    }

    try {
      final token = await _requireIdToken();

      final response = await _apiClient.get(
        ApiEndpoints.getBoxerProfile,
        accessToken: token,
      );

      final profile = _extractProfile(response);

      final paidSparring = _extractMap(profile['paidSparring']);

      final enabled = paidSparring['enabled'] == true;

      final price = _numberValue(paidSparring['price']);

      final rounds = _integerValue(paidSparring['roundsIncluded']);

      final details = _textValue(paidSparring['details']);

      final currency = _textValue(paidSparring['currency']).toUpperCase();

      /*
       * Also refresh our BoxerProfile model.
       * This means pressing Back later sends
       * fresh profile data to the previous
       * screen.
       */
      try {
        final refreshedProfile = await _boxerService.getMyProfile();

        _latestProfile = refreshedProfile;
      } catch (_) {
        /*
         * Do not fail the settings screen
         * simply because the extra model
         * refresh failed.
         */
      }

      if (!mounted) {
        return;
      }

      _priceController.text = price > 0 ? _formatPrice(price) : '';

      _roundsController.text = rounds > 0 ? rounds.toString() : '';

      _detailsController.text = details;

      setState(() {
        _currency = currency == 'USD' ? 'USD' : 'MXN';
        _enabled = enabled;

        _isLoading = false;

        _errorMessage = null;
      });
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;

        _errorMessage = error.message;
      });
    } catch (error) {
      debugPrint('LOAD_SPARRING_SETTINGS_FAILED: $error');

      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;

        _errorMessage = 'Sparring settings could not be loaded.';
      });
    }
  }

  Map<String, dynamic> _extractProfile(Map<String, dynamic> response) {
    final direct = response['profile'];

    if (direct is Map<String, dynamic>) {
      return direct;
    }

    if (direct is Map) {
      return Map<String, dynamic>.from(direct);
    }

    final data = response['data'];

    if (data is Map<String, dynamic>) {
      final nested = data['profile'];

      if (nested is Map<String, dynamic>) {
        return nested;
      }

      if (nested is Map) {
        return Map<String, dynamic>.from(nested);
      }

      return data;
    }

    if (data is Map) {
      final converted = Map<String, dynamic>.from(data);

      final nested = converted['profile'];

      if (nested is Map) {
        return Map<String, dynamic>.from(nested);
      }

      return converted;
    }

    return <String, dynamic>{};
  }

  Map<String, dynamic> _extractMap(dynamic value) {
    if (value is Map<String, dynamic>) {
      return value;
    }

    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }

    return <String, dynamic>{};
  }

  String _textValue(dynamic value) {
    return (value ?? '').toString().trim();
  }

  double _numberValue(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse((value ?? '').toString()) ?? 0;
  }

  int _integerValue(dynamic value) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse((value ?? '').toString()) ?? 0;
  }

  double _price() {
    return double.tryParse(_priceController.text.trim()) ?? 0;
  }

  int _rounds() {
    return int.tryParse(_roundsController.text.trim()) ?? 0;
  }

  String _formatPrice(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }

    return value.toStringAsFixed(2);
  }

  String _displayPrice(double value) {
    final amount = value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(2);
    return '\$$amount $_currency';
  }

  Future<void> _saveSettings() async {
    FocusScope.of(context).unfocus();

    if (_isSaving) {
      return;
    }

    if (_enabled) {
      final valid = _formKey.currentState?.validate() ?? false;

      if (!valid) {
        AppSnackbar.warning(
          context,
          title: 'Check your details',
          message: 'Enter a valid price and number of rounds.',
        );

        return;
      }
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final token = await _requireIdToken();

      await _apiClient.put(
        ApiEndpoints.boxerSparringSettings,

        accessToken: token,

        body: <String, dynamic>{
          'enabled': _enabled,

          'currency': _currency,

          'price': _enabled ? _price() : 0,

          'roundsIncluded': _enabled ? _rounds() : 0,

          'details': _enabled ? _detailsController.text.trim() : '',
        },
      );

      /*
       * Refresh the profile after save,
       * but remain on this screen.
       */
      try {
        final updatedProfile = await _boxerService.getMyProfile();

        _latestProfile = updatedProfile;
      } catch (error) {
        debugPrint('REFRESH_PROFILE_AFTER_SPARRING_SAVE_FAILED: $error');
      }

      if (!mounted) {
        return;
      }

      /*
       * IMPORTANT:
       *
       * No Navigator.pop() here.
       * User stays on Sparring Settings.
       */
      if (_enabled) {
        AppSnackbar.success(
          context,
          title: 'Settings saved',
          message: 'Your paid sparring offer has been updated.',
        );
      } else {
        AppSnackbar.success(
          context,
          title: 'Paid sparring disabled',
          message: 'You will no longer receive new paid sparring requests.',
        );
      }
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      AppSnackbar.error(
        context,
        title: 'Could not save',
        message: error.message,
      );
    } catch (error) {
      debugPrint('SAVE_SPARRING_SETTINGS_FAILED: $error');

      if (!mounted) {
        return;
      }

      AppSnackbar.error(
        context,
        title: 'Could not save',
        message:
            'Your sparring settings could not be updated. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    /*
     * WillPopScope lets the Android system
     * Back button return _latestProfile too.
     *
     * It prevents the default pop first,
     * then performs our controlled pop.
     */
    return WillPopScope(
      onWillPop: () async {
        if (_isSaving) {
          return false;
        }

        _closeScreen();

        return false;
      },

      child: Scaffold(
        backgroundColor: AppColors.background,

        appBar: AppBar(
          backgroundColor: AppColors.background,

          surfaceTintColor: Colors.transparent,

          elevation: 0,

          centerTitle: true,

          leading: IconButton(
            onPressed: _isSaving ? null : _closeScreen,

            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,

              size: 17,

              color: AppColors.textPrimary,
            ),
          ),

          title: const BrioText(
            'Sparring settings',

            style: TextStyle(
              color: AppColors.textPrimary,

              fontSize: 16,

              fontWeight: FontWeight.w700,
            ),
          ),
        ),

        body: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          strokeWidth: 2.2,

          color: AppColors.primary,
        ),
      );
    }

    if (_errorMessage != null) {
      return _ErrorState(message: _errorMessage!, onRetry: _loadSettings);
    }

    return Form(
      key: _formKey,

      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,

              padding: const EdgeInsets.fromLTRB(18, 14, 18, 30),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  _buildIntro(),

                  const SizedBox(height: 24),

                  _buildAvailability(),

                  if (_enabled) ...[
                    const SizedBox(height: 30),

                    _buildPricingSection(),

                    const SizedBox(height: 28),

                    _buildSessionDetails(),

                    const SizedBox(height: 28),

                    _buildCurrentOffer(),
                  ] else ...[
                    const SizedBox(height: 20),

                    _buildDisabledNotice(),
                  ],
                ],
              ),
            ),
          ),

          _buildBottomBar(),
        ],
      ),
    );
  }

  Widget _buildIntro() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        BrioText(
          'Paid sparring',

          style: TextStyle(
            color: AppColors.textPrimary,

            fontSize: 22,

            fontWeight: FontWeight.w700,

            letterSpacing: -0.3,
          ),
        ),

        SizedBox(height: 7),

        BrioText(
          'Control your availability, price and session terms shown to other boxers.',

          style: TextStyle(
            color: AppColors.textSecondary,

            fontSize: 11.5,

            height: 1.45,
          ),
        ),
      ],
    );
  }

  Widget _buildAvailability() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(15),

      decoration: BoxDecoration(
        color: AppColors.white,

        borderRadius: BorderRadius.circular(14),

        border: Border.all(color: AppColors.border),
      ),

      child: Row(
        children: [
          Container(
            width: 44,

            height: 44,

            decoration: BoxDecoration(
              color: _enabled ? AppColors.goldSoft : AppColors.surfaceMuted,

              borderRadius: BorderRadius.circular(11),
            ),

            alignment: Alignment.center,

            child: Icon(
              Icons.sports_mma_rounded,

              color: _enabled ? AppColors.goldDark : AppColors.textMuted,

              size: 20,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                const BrioText(
                  'Sparring availability',

                  style: TextStyle(
                    color: AppColors.textPrimary,

                    fontSize: 13,

                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 4),

                BrioText(
                  _enabled
                      ? 'Available for paid requests'
                      : 'Not accepting paid requests',

                  style: TextStyle(
                    color: _enabled
                        ? AppColors.success
                        : AppColors.textSecondary,

                    fontSize: 10.5,

                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          Switch.adaptive(
            value: _enabled,

            activeTrackColor: AppColors.primary,

            activeThumbColor: AppColors.primary,

            onChanged: _isSaving
                ? null
                : (value) {
                    setState(() {
                      _enabled = value;
                    });
                  },
          ),
        ],
      ),
    );
  }

  Widget _buildPricingSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        const _SectionHeading(title: 'Pricing'),

        const SizedBox(height: 6),

        const BrioText(
          'Set your fee and the number of rounds included.',

          style: TextStyle(
            color: AppColors.textSecondary,

            fontSize: 10.8,

            height: 1.4,
          ),
        ),

        const SizedBox(height: 14),

        Container(
          width: double.infinity,

          padding: const EdgeInsets.all(15),

          decoration: BoxDecoration(
            color: AppColors.surface,

            borderRadius: BorderRadius.circular(15),
          ),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              _buildPriceField(),

              const SizedBox(height: 12),

              LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth < 320) {
                    return Column(
                      children: [
                        _CurrencyPicker(
                          value: _currency,
                          onChanged: (value) =>
                              setState(() => _currency = value),
                        ),

                        const SizedBox(height: 10),

                        _buildRoundsField(),
                      ],
                    );
                  }

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Expanded(
                        child: _CurrencyPicker(
                          value: _currency,
                          onChanged: (value) =>
                              setState(() => _currency = value),
                        ),
                      ),

                      const SizedBox(width: 10),

                      Expanded(child: _buildRoundsField()),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPriceField() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),

      decoration: BoxDecoration(
        color: AppColors.white,

        borderRadius: BorderRadius.circular(12),

        border: Border.all(color: AppColors.border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              Flexible(
                child: const BrioText(
                  'Session price',

                  style: TextStyle(
                    color: AppColors.textSecondary,

                    fontSize: 10.5,

                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),

              const Spacer(),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),

                decoration: BoxDecoration(
                  color: AppColors.blueSoft,

                  borderRadius: BorderRadius.circular(100),
                ),

                child: const Row(
                  mainAxisSize: MainAxisSize.min,

                  children: [
                    Icon(
                      Icons.edit_outlined,

                      size: 12,

                      color: AppColors.blueDark,
                    ),

                    SizedBox(width: 4),

                    Flexible(
                      child: BrioText(
                        'Edit amount',

                        style: TextStyle(
                          color: AppColors.blueDark,

                          fontSize: 9.5,

                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 5),

          TextFormField(
            controller: _priceController,

            keyboardType: const TextInputType.numberWithOptions(decimal: true),

            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
            ],

            validator: (value) {
              if (!_enabled) {
                return null;
              }

              final amount = double.tryParse(value?.trim() ?? '');

              if (amount == null || amount <= 0) {
                return translateUi('Enter a valid price');
              }

              return null;
            },

            style: const TextStyle(
              color: AppColors.textPrimary,

              fontSize: 27,

              fontWeight: FontWeight.w700,

              letterSpacing: -0.6,
            ),

            decoration: InputDecoration(
              prefixText: 'MX\$ ',

              prefixStyle: TextStyle(
                color: AppColors.textPrimary,

                fontSize: 18,

                fontWeight: FontWeight.w700,
              ),

              hintText: translateUi('0'),

              hintStyle: TextStyle(
                color: AppColors.textMuted,

                fontSize: 27,

                fontWeight: FontWeight.w700,
              ),

              contentPadding: EdgeInsets.only(top: 3, bottom: 7),

              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: AppColors.border),
              ),

              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: AppColors.blueDark, width: 1.5),
              ),

              errorBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: AppColors.error),
              ),

              focusedErrorBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: AppColors.error, width: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoundsField() {
    return Container(
      constraints: const BoxConstraints(minHeight: 78),

      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),

      decoration: BoxDecoration(
        color: AppColors.white,

        borderRadius: BorderRadius.circular(12),
      ),

      child: Row(
        children: [
          const Icon(Icons.repeat_rounded, size: 19, color: AppColors.blueDark),

          const SizedBox(width: 10),

          Expanded(
            child: TextFormField(
              controller: _roundsController,

              keyboardType: TextInputType.number,

              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,

                LengthLimitingTextInputFormatter(2),
              ],

              validator: (value) {
                if (!_enabled) {
                  return null;
                }

                final rounds = int.tryParse(value?.trim() ?? '');

                if (rounds == null || rounds <= 0) {
                  return translateUi('Enter rounds');
                }

                return null;
              },

              style: const TextStyle(
                color: AppColors.textPrimary,

                fontSize: 15,

                fontWeight: FontWeight.w700,
              ),

              decoration: InputDecoration(
                labelText: translateUi('Rounds included'),

                labelStyle: TextStyle(
                  color: AppColors.textSecondary,

                  fontSize: 10.5,
                ),

                hintText: translateUi('4'),

                hintStyle: TextStyle(color: AppColors.textMuted),

                isDense: true,

                border: InputBorder.none,

                enabledBorder: InputBorder.none,

                focusedBorder: InputBorder.none,

                contentPadding: EdgeInsets.symmetric(vertical: 8),

                errorStyle: TextStyle(fontSize: 9),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionDetails() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        const _SectionHeading(title: 'Session details'),

        const SizedBox(height: 11),

        TextFormField(
          controller: _detailsController,

          minLines: 4,

          maxLines: 6,

          maxLength: 300,

          textCapitalization: TextCapitalization.sentences,

          style: const TextStyle(
            color: AppColors.textPrimary,

            fontSize: 13,

            height: 1.45,
          ),

          decoration: InputDecoration(
            hintText: translateUi(
              'Example: Technical sparring. Bring your own gloves.',
            ),

            hintStyle: const TextStyle(
              color: AppColors.textMuted,

              fontSize: 11.5,

              height: 1.45,
            ),

            filled: true,

            fillColor: AppColors.surface,

            counterStyle: const TextStyle(
              color: AppColors.textMuted,

              fontSize: 9,
            ),

            contentPadding: const EdgeInsets.all(14),

            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),

              borderSide: BorderSide.none,
            ),

            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),

              borderSide: BorderSide.none,
            ),

            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),

              borderSide: const BorderSide(
                color: AppColors.blueDark,

                width: 1.1,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCurrentOffer() {
    final price = _price();

    final rounds = _rounds();

    final details = _detailsController.text.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        const _SectionHeading(title: 'Current offer'),

        const SizedBox(height: 11),

        Container(
          width: double.infinity,

          padding: const EdgeInsets.all(15),

          decoration: BoxDecoration(
            color: AppColors.white,

            borderRadius: BorderRadius.circular(14),

            border: Border.all(color: AppColors.border),
          ),

          child: Column(
            children: [
              _SummaryRow(
                label: 'Status',

                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,

                    vertical: 4,
                  ),

                  decoration: BoxDecoration(
                    color: AppColors.successSoft,

                    borderRadius: BorderRadius.circular(100),
                  ),

                  child: const BrioText(
                    'Active',

                    style: TextStyle(
                      color: AppColors.success,

                      fontSize: 9.5,

                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),

              const _SummaryDivider(),

              _SummaryRow(
                label: 'Price',

                value: price > 0 ? _displayPrice(price) : 'Not set',
              ),

              const _SummaryDivider(),

              _SummaryRow(
                label: 'Rounds',

                value: rounds > 0
                    ? tr('$rounds rounds', '$rounds rounds')
                    : tr('Not set', 'Sin definir'),
              ),

              const _SummaryDivider(),

              _SummaryRow(label: 'Currency', value: _currency),

              if (details.isNotEmpty) ...[
                const _SummaryDivider(),

                Align(
                  alignment: Alignment.centerLeft,

                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      const BrioText(
                        'Details',

                        style: TextStyle(
                          color: AppColors.textSecondary,

                          fontSize: 10.5,
                        ),
                      ),

                      const SizedBox(height: 6),

                      BrioText(
                        details,

                        style: const TextStyle(
                          color: AppColors.textPrimary,

                          fontSize: 11.5,

                          height: 1.45,

                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 12),

        Container(
          width: double.infinity,

          padding: const EdgeInsets.all(12),

          decoration: BoxDecoration(
            color: AppColors.blueSoft,

            borderRadius: BorderRadius.circular(10),
          ),

          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Icon(
                Icons.info_outline_rounded,

                color: AppColors.blueDark,

                size: 17,
              ),

              SizedBox(width: 8),

              Expanded(
                child: BrioText(
                  'Changes apply to new sparring requests. Existing accepted agreements keep their original terms.',

                  style: TextStyle(
                    color: AppColors.blueDark,

                    fontSize: 10.5,

                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDisabledNotice() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: AppColors.surface,

        borderRadius: BorderRadius.circular(12),
      ),

      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(
            Icons.visibility_off_outlined,

            color: AppColors.textSecondary,

            size: 18,
          ),

          SizedBox(width: 9),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                BrioText(
                  'Paid sparring is disabled',

                  style: TextStyle(
                    color: AppColors.textPrimary,

                    fontSize: 12.5,

                    fontWeight: FontWeight.w700,
                  ),
                ),

                SizedBox(height: 5),

                BrioText(
                  'Your profile will not display a paid sparring offer until you enable it again.',

                  style: TextStyle(
                    color: AppColors.textSecondary,

                    fontSize: 10.5,

                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 11, 18, 14),

      decoration: const BoxDecoration(
        color: AppColors.white,

        border: Border(top: BorderSide(color: AppColors.divider)),
      ),

      child: SafeArea(
        top: false,

        child: SizedBox(
          width: double.infinity,

          height: 50,

          child: ElevatedButton(
            onPressed: _isSaving ? null : _saveSettings,

            style: ElevatedButton.styleFrom(
              elevation: 0,

              backgroundColor: AppColors.primary,

              foregroundColor: AppColors.white,

              disabledBackgroundColor: AppColors.primarySoft,

              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),

            child: _isSaving
                ? const SizedBox(
                    width: 19,

                    height: 19,

                    child: CircularProgressIndicator(
                      strokeWidth: 2,

                      color: AppColors.white,
                    ),
                  )
                : const BrioText(
                    'Save changes',

                    style: TextStyle(
                      fontSize: 13.5,

                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 3,

          height: 16,

          decoration: BoxDecoration(
            color: AppColors.primary,

            borderRadius: BorderRadius.circular(20),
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

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, this.value, this.child});

  final String label;

  final String? value;

  final Widget? child;

  @override
  Widget build(BuildContext context) =>
      BrioInfoRow(label: label, value: value, dense: true, child: child);
}

class _SummaryDivider extends StatelessWidget {
  const _SummaryDivider();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 12),

      child: Divider(height: 1, color: AppColors.divider),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            Container(
              width: 50,

              height: 50,

              decoration: BoxDecoration(
                color: AppColors.errorSoft,

                borderRadius: BorderRadius.circular(13),
              ),

              child: const Icon(
                Icons.error_outline_rounded,

                color: AppColors.error,

                size: 23,
              ),
            ),

            const SizedBox(height: 14),

            BrioText(
              message,

              textAlign: TextAlign.center,

              style: const TextStyle(
                color: AppColors.textSecondary,

                fontSize: 12,

                height: 1.4,
              ),
            ),

            const SizedBox(height: 16),

            OutlinedButton(
              onPressed: () {
                onRetry();
              },

              child: const BrioText('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CurrencyPicker extends StatelessWidget {
  const _CurrencyPicker({required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    initialValue: value,
    decoration: InputDecoration(labelText: tr('Currency', 'Moneda')),
    items: [
      DropdownMenuItem(
        value: 'MXN',
        child: BrioText(tr('MXN – Mexican Peso', 'MXN – Peso mexicano')),
      ),
      DropdownMenuItem(
        value: 'USD',
        child: BrioText(tr('USD – U.S. Dollar', 'USD – Dólar estadounidense')),
      ),
    ],
    onChanged: (v) => onChanged(v ?? 'MXN'),
  );
}
