import 'package:flutter/material.dart';

import '../../core/localization/app_locale.dart';
import '../../core/network/api_client.dart';
import '../../core/services/session_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/brio_ui.dart';
import '../../core/widgets/app_snackbar.dart';

/// One editable setting on [ProfileSettingsEditor].
class ProfileSettingField {
  const ProfileSettingField({
    required this.key,
    required this.label,
    required this.value,
    this.maxLength = 120,
    this.keyboard = TextInputType.text,
    this.lines = 1,
    this.required = false,
    this.hint,
  });

  /// API field name.
  final String key;
  final String label;
  final String value;
  final int maxLength;
  final TextInputType keyboard;
  final int lines;
  final bool required;
  final String? hint;
}

/// GT-UAT-002: Configuration that the owner can actually edit and save.
///
/// Shows the editable fields only (role, verification and email stay
/// system-managed), validates on the phone, saves only what changed and
/// reports the server's message next to the field when it refuses a value.
/// Pops with the saved profile map so the caller can show it at once.
class ProfileSettingsEditor extends StatefulWidget {
  const ProfileSettingsEditor({
    super.key,
    required this.title,
    required this.endpoint,
    required this.fields,
    this.readOnly = const <MapEntry<String, String>>[],
  });

  final String title;
  final String endpoint;
  final List<ProfileSettingField> fields;

  /// Shown under the form, not editable (e.g. Verification).
  final List<MapEntry<String, String>> readOnly;

  @override
  State<ProfileSettingsEditor> createState() => _ProfileSettingsEditorState();
}

class _ProfileSettingsEditorState extends State<ProfileSettingsEditor> {
  final _form = GlobalKey<FormState>();
  final _api = ApiClient();
  late final Map<String, TextEditingController> _controllers = {
    for (final f in widget.fields) f.key: TextEditingController(text: f.value),
  };
  final Map<String, String> _serverErrors = {};
  bool _saving = false;

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    _api.close();
    super.dispose();
  }

  Map<String, dynamic> _changes() {
    final out = <String, dynamic>{};
    for (final f in widget.fields) {
      final now = _controllers[f.key]!.text.trim();
      if (now == f.value.trim()) continue;
      out[f.key] = f.keyboard == TextInputType.number
          ? (int.tryParse(now) ?? now)
          : now;
    }
    return out;
  }

  Future<void> _save() async {
    setState(() => _serverErrors.clear());
    if (!(_form.currentState?.validate() ?? false)) return;
    final changes = _changes();
    if (changes.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _saving = true);
    try {
      final token = (await SessionService.getIdToken())?.trim() ?? '';
      final r = await _api.put(widget.endpoint, accessToken: token, body: changes);
      if (!mounted) return;
      AppSnackbar.success(
        context,
        message: tr('Changes saved.', 'Cambios guardados.'),
      );
      final profile = r['profile'];
      Navigator.of(context).pop(
        profile is Map ? Map<String, dynamic>.from(profile) : null,
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      final field = '${error.responseBody?['field'] ?? ''}';
      if (field.isNotEmpty && _controllers.containsKey(field)) {
        setState(() => _serverErrors[field] = translateUi(error.message));
        _form.currentState?.validate();
      } else {
        AppSnackbar.error(context, message: translateUi(error.message));
      }
    } catch (_) {
      if (mounted) {
        AppSnackbar.error(
          context,
          message: tr(
            'Could not save. Check your connection and try again.',
            'No se pudo guardar. Revisa tu conexión e inténtalo de nuevo.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _validate(ProfileSettingField f, String? raw) {
    final v = (raw ?? '').trim();
    final server = _serverErrors[f.key];
    if (server != null) return server;
    if (f.required && v.isEmpty) {
      return tr('This field is required.', 'Este campo es obligatorio.');
    }
    if (v.isEmpty) return null;
    if (f.keyboard == TextInputType.phone &&
        !RegExp(r'^[+0-9()\-\s]{6,25}$').hasMatch(v)) {
      return tr('Enter a valid phone number.', 'Ingresa un teléfono válido.');
    }
    if (f.keyboard == TextInputType.url &&
        !RegExp(r'^https?://\S+$', caseSensitive: false).hasMatch(v)) {
      return tr(
        'Start with http:// or https://',
        'Debe empezar con http:// o https://',
      );
    }
    if (f.keyboard == TextInputType.number) {
      final n = int.tryParse(v);
      if (n == null || n < 0 || n > 70) {
        return tr('Enter a number from 0 to 70.', 'Ingresa un número de 0 a 70.');
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: AppColors.background,
        title: BrioText(widget.title),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: BrioOneLine(
              _saving ? tr('Saving…', 'Guardando…') : tr('Save', 'Guardar'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
            children: [
              for (final f in widget.fields) ...[
                TextFormField(
                  controller: _controllers[f.key],
                  keyboardType: f.lines > 1 ? TextInputType.multiline : f.keyboard,
                  minLines: f.lines,
                  maxLines: f.lines,
                  maxLength: f.maxLength,
                  enabled: !_saving,
                  textInputAction: f.lines > 1
                      ? TextInputAction.newline
                      : TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: translateUi(f.label),
                    hintText: f.hint == null ? null : translateUi(f.hint!),
                    counterText: '',
                  ),
                  onChanged: (_) {
                    if (_serverErrors.remove(f.key) != null) setState(() {});
                  },
                  validator: (v) => _validate(f, v),
                ),
                const SizedBox(height: 12),
              ],
              if (widget.readOnly.isNotEmpty) ...[
                const SizedBox(height: 6),
                BrioCard(
                  child: Column(
                    children: [
                      for (final e in widget.readOnly)
                        BrioInfoRow(label: e.key, value: e.value),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: BrioOneLine(
                  _saving
                      ? tr('Saving…', 'Guardando…')
                      : tr('Save changes', 'Guardar cambios'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
