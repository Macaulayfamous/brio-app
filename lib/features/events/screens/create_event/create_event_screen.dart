import 'dart:math';

import '../../../../core/ui/brio_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/localization/app_locale.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../models/brio_event.dart';
import '../../models/event_form_data.dart';
import '../../services/event_service.dart';
import 'steps/event_basic_info_step.dart';
import 'steps/event_divisions_step.dart';
import 'steps/event_location_promotion_step.dart';
import 'steps/event_review_step.dart';
import 'steps/event_schedule_step.dart';
import 'steps/event_timer_step.dart';

/// Six-step event wizard. Also used for full editing of an existing event
/// (every creation field, PR-UAT-008) and for continuing an unfinished
/// server draft (PR-UAT-V4-001).
class CreateEventScreen extends StatefulWidget {
  const CreateEventScreen({super.key, this.existing});

  /// Edit mode: prefilled from this event; final step saves changes.
  /// An unfinished draft opens at the step where it was left.
  final BrioEvent? existing;

  @override
  State<CreateEventScreen> createState() {
    return _CreateEventScreenState();
  }
}

class _CreateEventScreenState extends State<CreateEventScreen> {
  late final EventService _eventService;

  late final PageController _pageController;

  late final EventFormData _formData = widget.existing != null
      ? EventFormData.fromEventJson(widget.existing!.toJson())
      : EventFormData();

  /// True while continuing a draft that was saved before all six steps
  /// were finished.
  late final bool _resumingDraft = widget.existing?.isUnfinishedDraft ?? false;

  late int _currentStep = _resumingDraft
      ? widget.existing!.draftStep.clamp(0, 5)
      : 0;

  /// Full edit of a finished event (not an unfinished draft).
  bool get _isEditing => widget.existing != null && !_resumingDraft;
  bool get _canSaveDraft => widget.existing == null || _resumingDraft;

  /// Server id of the draft once it exists; a stable client id makes a
  /// retried first save land on the same draft instead of a second one.
  late String? _draftEventId = _resumingDraft ? widget.existing!.eventId : null;
  final String _clientEventId = newEventClientId();

  /// Snapshot to know if anything was typed (for the Cancel confirmation).
  late final String _initialJson = _formData.toApiJson().toString();
  bool get _dirty => _formData.toApiJson().toString() != _initialJson;
  bool _isSubmitting = false;

  static const List<String> _stepTitles = <String>[
    'Event details',
    'Schedule',
    'Divisions & registration',
    'Rounds & timer',
    'Location & promotion',
    'Review',
  ];

  @override
  void initState() {
    super.initState();

    _eventService = EventService();

    _pageController = PageController(initialPage: _currentStep);
  }

  @override
  void dispose() {
    _eventService.dispose();
    _pageController.dispose();

    super.dispose();
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  DateTime? _combinedDateTime(String date, String time) {
    final cleanDate = date.trim();
    final cleanTime = time.trim();

    if (cleanDate.isEmpty || cleanTime.isEmpty) {
      return null;
    }

    return DateTime.tryParse('${cleanDate}T$cleanTime');
  }

  String? _scheduleValidationMessage() {
    if (!_formData.hasSchedule) {
      return tr(
        'Select the event date and start time.',
        'Selecciona la fecha y la hora de inicio del evento.',
      );
    }

    final eventStart = _combinedDateTime(
      _formData.eventDate,
      _formData.startTime,
    );

    if (eventStart == null) {
      return tr(
        'Select a valid event date and start time.',
        'Selecciona una fecha y hora de inicio válidas.',
      );
    }

    if (!eventStart.isAfter(DateTime.now())) {
      return tr(
        'Event start must be in the future.',
        'El inicio del evento debe ser en el futuro.',
      );
    }

    final eventEnd = _combinedDateTime(_formData.eventDate, _formData.endTime);

    if (eventEnd == null) {
      return tr(
        'Select the event end time.',
        'Selecciona la hora de finalización del evento.',
      );
    }

    if (!eventEnd.isAfter(eventStart)) {
      return tr(
        'End time must be after the start time.',
        'La hora de finalización debe ser posterior a la hora de inicio.',
      );
    }

    if (_formData.registrationDeadlineDate.trim().isEmpty ||
        _formData.registrationDeadlineTime.trim().isEmpty) {
      return tr(
        'Select both the registration deadline date and time.',
        'Selecciona la fecha y la hora límite de inscripción.',
      );
    }

    final deadline = _combinedDateTime(
      _formData.registrationDeadlineDate,
      _formData.registrationDeadlineTime,
    );

    if (deadline == null) {
      return tr(
        'Select a valid registration deadline.',
        'Selecciona una fecha límite de inscripción válida.',
      );
    }

    if (!deadline.isBefore(eventStart)) {
      return tr(
        'Registration deadline must be before the event start.',
        'La fecha límite de inscripción debe ser anterior al inicio del evento.',
      );
    }

    return null;
  }

  Future<bool> _validateStep([int? step]) async {
    switch (step ?? _currentStep) {
      case 0:
        if (!_formData.hasBasicInformation) {
          _showMessage('Enter an event name and select an event type.');

          return false;
        }

        if (_formData.eventName.trim().length > 120) {
          _showMessage('Event name cannot exceed 120 characters.');

          return false;
        }

        if (_formData.description.trim().length > 2000) {
          _showMessage('Description cannot exceed 2000 characters.');

          return false;
        }

        return true;

      case 1:
        final scheduleError = _scheduleValidationMessage();

        if (scheduleError != null) {
          _showMessage(scheduleError);
          return false;
        }

        return true;

      case 2:
        if (_formData.paymentType == 'PAID' && _formData.registrationFee <= 0) {
          _showMessage('Enter a registration fee greater than zero.');

          return false;
        }

        if (_formData.minimumAge < 1 || _formData.maximumAge < 1) {
          _showMessage(
            tr(
              'Enter a minimum and maximum age.',
              'Ingresa la edad mínima y máxima.',
            ),
          );

          return false;
        }

        if (_formData.minimumAge > _formData.maximumAge) {
          _showMessage(
            tr(
              'Minimum age cannot be greater than maximum age.',
              'La edad mínima no puede ser mayor que la edad máxima.',
            ),
          );

          return false;
        }

        _formData.syncAgeGroupsFromRange();

        if (_formData.weightClasses.isEmpty) {
          _showMessage(
            tr(
              'Add at least one weight category.',
              'Agrega al menos una categoría de peso.',
            ),
          );

          return false;
        }

        if (_formData.invalidWeightCategories.isNotEmpty) {
          _showMessage(
            tr(
              'Remove invalid weight categories: ${_formData.invalidWeightCategories.join(', ')}',
              'Elimina las categorías de peso no válidas: ${_formData.invalidWeightCategories.join(', ')}',
            ),
          );

          return false;
        }

        return true;

      case 3:
        if (_formData.numberOfRounds < 1 || _formData.numberOfRounds > 20) {
          _showMessage('Number of rounds must be between 1 and 20.');

          return false;
        }

        if (_formData.roundDurationSeconds < 1 ||
            _formData.roundDurationSeconds > 3600) {
          _showMessage('Round duration must be between 1 and 3600 seconds.');

          return false;
        }

        if (_formData.restDurationSeconds < 0 ||
            _formData.restDurationSeconds > 3600) {
          _showMessage('Rest duration must be between 0 and 3600 seconds.');

          return false;
        }

        return true;

      case 4:
        if (!_formData.hasLocation) {
          _showMessage('Enter the venue, city, state and country.');

          return false;
        }

        if (_formData.numberOfRings < 1) {
          _showMessage('The event must have at least one ring.');

          return false;
        }

        return true;

      default:
        return true;
    }
  }

  Future<void> _next() async {
    if (!await _validateStep()) {
      return;
    }

    if (_currentStep == _stepTitles.length - 1) {
      final scheduleError = _scheduleValidationMessage();

      if (scheduleError != null) {
        _showMessage(scheduleError);
        await _goToStep(1);
        return;
      }

      // A draft may have been left at a later step, so every earlier step
      // is checked again before the event is completed.
      for (var step = 0; step < _stepTitles.length - 1; step++) {
        if (!await _validateStep(step)) {
          await _goToStep(step);
          return;
        }
      }

      if (_isEditing) {
        await _saveChanges();
      } else {
        await _createEvent();
      }
      return;
    }

    await _goToStep(_currentStep + 1);
  }

  Future<void> _back() async {
    if (_currentStep == 0) {
      await _cancel();
      return;
    }

    await _goToStep(_currentStep - 1);
  }

  Future<void> _goToStep(int step) async {
    if (step < 0 || step >= _stepTitles.length) {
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

  Future<void> _createEvent() async {
    if (_isSubmitting) {
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final draftId = _draftEventId;
      final event = draftId == null
          ? await _eventService.createEvent(
              event: {..._formData.toApiJson(), 'clientEventId': _clientEventId},
            )
          // Completing a saved draft: same event, now with every step done.
          : await _eventService.updateEvent(
              eventId: draftId,
              updates: _formData.toApiJson(),
            );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: BrioText('Event draft created successfully.'),
          ),
        );

      Navigator.of(context).pop<BrioEvent>(event);
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }

      _showMessage(_apiMessage(error));
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showMessage('Could not create the event. Please try again.');
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  /// Save Draft: store everything typed so far on the server (up to three
  /// drafts per account) and go straight back to My events.
  Future<void> _saveDraft() async {
    if (_isSubmitting) return;
    if (_formData.eventName.trim().length > 120) {
      _showMessage('Event name cannot exceed 120 characters.');
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      final saved = await _eventService.saveDraft(
        eventId: _draftEventId,
        clientEventId: _clientEventId,
        event: _formData.toApiJson(),
        step: _currentStep,
      );
      _draftEventId = saved.eventId;
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: BrioText(
              tr(
                'Draft saved. Find it in My events → Drafts.',
                'Borrador guardado. Encuéntralo en Mis eventos → Borradores.',
              ),
            ),
          ),
        );
      Navigator.of(context).pop<BrioEvent>(saved);
    } on ApiException catch (error) {
      if (mounted) _showMessage(_apiMessage(error));
    } catch (_) {
      if (mounted) {
        _showMessage(
          tr(
            'Could not save the draft. Please try again.',
            'No se pudo guardar el borrador. Inténtalo de nuevo.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  /// Server errors, with the draft-limit text shown in the app language.
  String _apiMessage(ApiException error) {
    final body = error.responseBody;
    if (body != null && body['code'] == 'DRAFT_LIMIT_REACHED') {
      return draftLimitMessage();
    }
    return error.message;
  }

  /// Cancel: confirm if anything was entered, then leave without publishing.
  Future<void> _cancel() async {
    if (_dirty) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: BrioText(
            _isEditing
                ? tr('Discard your changes?', '¿Descartar tus cambios?')
                : tr('Discard this event?', '¿Descartar este evento?'),
          ),
          content: BrioText(
            _isEditing
                ? tr('Nothing will be saved.', 'No se guardará nada.')
                : _resumingDraft
                ? tr(
                    'Changes since the last save will be lost. The saved draft stays in Drafts.',
                    'Se perderán los cambios desde el último guardado. El borrador guardado sigue en Borradores.',
                  )
                : tr(
                    'Nothing will be published. Use Save draft to keep it for later.',
                    'No se publicará nada. Usa Guardar borrador para conservarlo.',
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: BrioText(tr('Keep editing', 'Seguir editando')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () => Navigator.pop(context, true),
              child: BrioText(tr('Discard', 'Descartar')),
            ),
          ],
        ),
      );
      if (leave != true || !mounted) return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  /// Edit mode: save every field; published events need a confirmation and
  /// registered fighters get an in-app notice.
  Future<void> _saveChanges() async {
    final event = widget.existing!;
    if (_isSubmitting) return;
    var confirmed = !event.isPublished;
    if (!confirmed) {
      confirmed =
          await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              icon: const Icon(
                Icons.campaign_rounded,
                color: AppColors.goldDark,
                size: 36,
              ),
              title: BrioText(
                tr(
                  'Update a published event?',
                  '¿Actualizar un evento publicado?',
                ),
              ),
              content: BrioText(
                tr(
                  'Registered fighters will be notified in the app. Prices can’t change and categories can’t be removed once fighters have registered.',
                  'Los peleadores inscritos recibirán un aviso en la app. El precio no puede cambiar y no se pueden quitar categorías cuando ya hay inscritos.',
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: BrioText(tr('Cancel', 'Cancelar')),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: BrioText(tr('Save changes', 'Guardar cambios')),
                ),
              ],
            ),
          ) ??
          false;
    }
    if (!confirmed || !mounted) return;
    setState(() => _isSubmitting = true);
    try {
      final updated = await _eventService.updateEvent(
        eventId: event.eventId,
        updates: {
          ..._formData.toApiJson(),
          if (event.isPublished) 'publishedChangeConfirmed': true,
        },
      );
      if (mounted) Navigator.of(context).pop<BrioEvent>(updated);
    } on ApiException catch (error) {
      if (mounted) _showMessage(_apiMessage(error));
    } catch (_) {
      if (mounted) {
        _showMessage(
          tr('Could not save the event.', 'No se pudo guardar el evento.'),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: BrioText(message)));
  }

  Widget _buildStep(int index) {
    switch (index) {
      case 0:
        return EventBasicInfoStep(data: _formData, onChanged: _refresh);

      case 1:
        return EventScheduleStep(
          data: _formData,
          onChanged: _refresh,
          suggestTimezone: widget.existing == null,
        );

      case 2:
        return EventDivisionsStep(data: _formData, onChanged: _refresh);

      case 3:
        return EventTimerStep(data: _formData, onChanged: _refresh);

      case 4:
        return EventLocationPromotionStep(data: _formData, onChanged: _refresh);

      case 5:
        return EventReviewStep(data: _formData, onChanged: _refresh);

      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_currentStep + 1) / _stepTitles.length;

    // System back steps backwards; on the first step it asks to discard.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isSubmitting) _back();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          surfaceTintColor: AppColors.background,
          elevation: 0,
          leading: IconButton(
            tooltip: tr('Cancel', 'Cancelar'),
            onPressed: _isSubmitting ? null : _cancel,
            icon: const Icon(Icons.close_rounded),
          ),
          title: BrioText(
            _stepTitles[_currentStep],
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          actions: [
            if (_canSaveDraft)
              TextButton.icon(
                onPressed: _isSubmitting ? null : _saveDraft,
                icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                label: BrioOneLine(tr('Save draft', 'Guardar borrador')),
              ),
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Center(
                child: BrioText(
                  '${_currentStep + 1}/${_stepTitles.length}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(3),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 3,
              backgroundColor: AppColors.border,
              color: AppColors.primary,
            ),
          ),
        ),
        body: SafeArea(
          child: PageView.builder(
            controller: _pageController,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _stepTitles.length,
            itemBuilder: (context, index) {
              return _buildStep(index);
            },
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                if (_currentStep > 0)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSubmitting ? null : _back,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                      ),
                      child: const BrioText('Back'),
                    ),
                  ),
                if (_currentStep > 0) const SizedBox(width: 12),
                Expanded(
                  flex: _currentStep > 0 ? 2 : 1,
                  child: FilledButton(
                    onPressed: _isSubmitting ? null : _next,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.white,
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
                        : BrioText(
                            _currentStep == _stepTitles.length - 1
                                ? (_isEditing
                                      ? tr('Save changes', 'Guardar cambios')
                                      : 'Create event draft')
                                : 'Next',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// PR-UAT-V4-001: shown when a fourth draft is attempted.
String draftLimitMessage() => tr(
  'You have reached the maximum of three saved drafts. Please delete an existing draft before creating a new one.',
  'Has alcanzado el límite máximo de tres borradores guardados. Elimina un borrador existente antes de crear uno nuevo.',
);

/// Random v4 UUID used as the id of a new event / draft.
String newEventClientId() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
