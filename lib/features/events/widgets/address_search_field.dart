import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/localization/app_locale.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_colors.dart';

/// A chosen address, split into the fields the event form uses.
class PlaceResult {
  const PlaceResult({
    required this.name,
    required this.fullAddress,
    required this.city,
    required this.state,
    required this.country,
    this.postalCode = '',
    this.latitude,
    this.longitude,
  });

  final String name, fullAddress, city, state, country, postalCode;
  final double? latitude, longitude;
}

/// Type an address, pick a suggestion, and the venue fields fill in
/// (PR-UAT-009). Every field stays editable, and if suggestions are not
/// available (offline, no key) the promoter just types manually.
class AddressSearchField extends StatefulWidget {
  const AddressSearchField({super.key, required this.onSelected});
  final ValueChanged<PlaceResult> onSelected;

  @override
  State<AddressSearchField> createState() => _AddressSearchFieldState();
}

class _AddressSearchFieldState extends State<AddressSearchField> {
  final _api = ApiClient();
  final _query = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _suggestions = const [];
  bool _loading = false;
  String? _note;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    _api.close();
    super.dispose();
  }

  String get _lang => AppLocaleController.instance.isSpanish ? 'es' : 'en';

  Future<String> _token() async =>
      (await SessionService.getIdToken())?.trim() ?? '';

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(value));
  }

  Future<void> _search(String value) async {
    if (value.trim().length < 3) {
      setState(() => _suggestions = const []);
      return;
    }
    setState(() => _loading = true);
    try {
      final uri = Uri.parse(
        '${ApiEndpoints.baseUrl}/places/autocomplete',
      ).replace(queryParameters: {'q': value.trim(), 'lang': _lang});
      final r = await _api.get(uri.toString(), accessToken: await _token());
      final list = r['suggestions'];
      if (!mounted) return;
      setState(() {
        _note = null;
        _suggestions = list is List
            ? list
                  .whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList()
            : const [];
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _suggestions = const [];
          _note = tr(
            'Suggestions are unavailable. Fill in the address below.',
            'Las sugerencias no están disponibles. Escribe la dirección abajo.',
          );
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pick(Map<String, dynamic> s) async {
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    try {
      final uri = Uri.parse(
        '${ApiEndpoints.baseUrl}/places/details',
      ).replace(queryParameters: {'placeId': '${s['placeId']}', 'lang': _lang});
      final r = await _api.get(uri.toString(), accessToken: await _token());
      final p = Map<String, dynamic>.from(r['place'] as Map);
      String t(String k) => '${p[k] ?? ''}'.trim();
      widget.onSelected(
        PlaceResult(
          name: t('name'),
          fullAddress: t('fullAddress'),
          city: t('city'),
          state: t('state'),
          country: t('country'),
          postalCode: t('postalCode'),
          latitude: (p['latitude'] as num?)?.toDouble(),
          longitude: (p['longitude'] as num?)?.toDouble(),
        ),
      );
      setState(() {
        _suggestions = const [];
        _query.text = '${s['primary'] ?? ''}';
        _note = tr(
          'Address filled in. Check and edit any field.',
          'Dirección completada. Revisa y edita cualquier campo.',
        );
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _note = tr(
            'Could not load that address. Type it below.',
            'No se pudo cargar la dirección. Escríbela abajo.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _query,
        onChanged: _onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: tr(
            'Search the venue address',
            'Busca la dirección del lugar',
          ),
          prefixIcon: const Icon(Icons.travel_explore_rounded),
          suffixIcon: _loading
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : null,
        ),
      ),
      if (_suggestions.isNotEmpty)
        Container(
          margin: const EdgeInsets.only(top: 6),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            children: [
              for (final s in _suggestions)
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.place_outlined,
                    color: AppColors.primary,
                  ),
                  title: BrioText(
                    '${s['primary'] ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: BrioText('${s['secondary'] ?? ''}'),
                  onTap: () => _pick(s),
                ),
            ],
          ),
        ),
      if (_note != null)
        Padding(
          padding: const EdgeInsets.only(top: 6, left: 4),
          child: BrioText(
            _note!,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ),
    ],
  );
}
