import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/core/services/notification_service.dart';
import 'package:petconnect_ai/core/utils/extensions/context_extensions.dart';
import 'package:petconnect_ai/features/ai_services/domain/entities/ai_action_model.dart';
import 'package:petconnect_ai/features/ai_services/domain/services/ai_report_pdf_exporter.dart';
import 'package:petconnect_ai/features/ai_services/presentation/providers/ai_providers.dart';
import 'package:petconnect_ai/features/auth/presentation/providers/auth_providers.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/pet.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/pet_weight_log.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/vaccination.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/health_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/medication_adherence_provider.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/pet_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/lost_pet_poster_dialog.dart';
import 'package:petconnect_ai/features/smart_collar/presentation/providers/smart_collar_providers.dart';
import 'package:petconnect_ai/router/route_paths.dart';

/// Safe bookable vet entry returned by `get_bookable_veterinarians()`.
class BookableVetOption {
  const BookableVetOption({
    required this.clinicId,
    required this.clinicName,
    required this.clinicCity,
    required this.vetId,
    required this.vetName,
    required this.specialization,
  });

  final String clinicId;
  final String clinicName;
  final String clinicCity;
  final String vetId;
  final String vetName;
  final String specialization;

  factory BookableVetOption.fromMap(Map<String, dynamic> map) {
    return BookableVetOption(
      clinicId: (map['clinic_id'] ?? '').toString(),
      clinicName: (map['clinic_name'] ?? 'Partner Clinic').toString(),
      clinicCity: (map['clinic_city'] ?? 'Local Clinic').toString(),
      vetId: (map['vet_id'] ?? '').toString(),
      vetName: (map['vet_name'] ?? 'Veterinarian').toString(),
      specialization:
          (map['specialization'] ?? 'General Veterinary Care').toString(),
    );
  }
}

/// Dispatches validated [AppAction] requests from the AI Assistant.
///
/// SECURITY & CLINICAL SAFETY:
/// - Never lets LLM output target a pet outside the caller's owned pets list.
/// - Requires explicit user confirmation before any write or lost-mode toggle.
/// - Never fakes success when backend actions fail or aren't implemented.
class AiActionDispatcher {
  const AiActionDispatcher._();

  static Future<bool> execute({
    required BuildContext context,
    required WidgetRef ref,
    required AppAction action,
    String? activePetId,
  }) async {
    unawaited(HapticFeedback.mediumImpact());
    if (!context.mounted) return false;
    action.status = ActionExecutionStatus.executing;

    final ownedPets = ref.read(petsProvider).valueOrNull ?? const <Pet>[];
    final selectedPet = ref.read(selectedPetProvider);
    final requestedPetId = (action.parameters['pet_id'] as String?)?.trim();
    Pet? targetPet;
    if (requestedPetId != null && requestedPetId.isNotEmpty) {
      targetPet = ownedPets.where((p) => p.id == requestedPetId).firstOrNull;
      if (targetPet == null) {
        action.status = ActionExecutionStatus.failed;
        action.statusMessage =
            'Refused: AI action referenced a pet outside your account.';
        if (context.mounted) context.showErrorSnack(action.statusMessage!);
        return false;
      }
    } else if (activePetId != null && activePetId.trim().isNotEmpty) {
      targetPet =
          ownedPets.where((p) => p.id == activePetId.trim()).firstOrNull ??
          selectedPet;
    } else {
      targetPet =
          selectedPet ?? (ownedPets.isNotEmpty ? ownedPets.first : null);
    }

    try {
      switch (action.type) {
        case AppActionType.bookConsultation:
          return await _handleBookConsultation(
            context,
            ref,
            action,
            targetPet,
            ownedPets,
          );

        case AppActionType.collarLostMode:
          return await _handleCollarLostMode(context, ref, action, targetPet);

        case AppActionType.emergencySos:
          return await _handleEmergencySos(context, action, targetPet);

        case AppActionType.calculateToxicity:
          return await _handleToxicity(context, action);

        case AppActionType.calculateNutrition:
          return await _handleNutrition(context, action, targetPet);

        case AppActionType.logWeight:
          return await _handleLogWeight(context, ref, action, targetPet);

        case AppActionType.recordVaccination:
          return await _handleRecordVaccination(
            context,
            ref,
            action,
            targetPet,
          );

        case AppActionType.collarBuzzer:
          return await _handleCollarBuzzer(context, action);

        case AppActionType.geofenceAlert:
          return await _handleGeofence(context, action);

        case AppActionType.medicationReminder:
          return await _handleMedicationReminder(
            context,
            ref,
            action,
            targetPet,
          );

        case AppActionType.navigateScreen:
          return await _handleNavigation(context, action);

        case AppActionType.generatePoster:
          return await _handleGeneratePoster(context, action, targetPet);

        case AppActionType.unknown:
          action.status = ActionExecutionStatus.failed;
          action.statusMessage = 'Unrecognized command';
          return false;
      }
    } catch (_) {
      action.status = ActionExecutionStatus.failed;
      action.statusMessage = 'Action failed. Please try again.';
      if (context.mounted) {
        context.showErrorSnack(action.statusMessage!);
      }
      return false;
    }
  }

  static BookableVetOption? matchBookableVet(
    List<BookableVetOption> vets, {
    String? vetId,
    String? vetName,
    String? clinicId,
    String? clinicName,
  }) {
    if (vets.isEmpty) return null;
    if (vetId != null && vetId.trim().isNotEmpty) {
      final exact = vets.where((v) => v.vetId == vetId.trim()).firstOrNull;
      if (exact != null) return exact;
    }
    if (clinicId != null && clinicId.trim().isNotEmpty) {
      final exact =
          vets.where((v) => v.clinicId == clinicId.trim()).firstOrNull;
      if (exact != null) return exact;
    }
    final cleanVet = (vetName ?? '')
        .toLowerCase()
        .replaceAll(RegExp(r'\bdr\.?\s*'), '')
        .trim();
    if (cleanVet.isNotEmpty) {
      final matched = vets.where((v) {
        final candidate = v.vetName
            .toLowerCase()
            .replaceAll(RegExp(r'\bdr\.?\s*'), '')
            .trim();
        return candidate.contains(cleanVet) || cleanVet.contains(candidate);
      }).firstOrNull;
      if (matched != null) return matched;
    }
    final cleanClinic = (clinicName ?? '').toLowerCase().trim();
    if (cleanClinic.isNotEmpty) {
      final matched = vets
          .where((v) => v.clinicName.toLowerCase().contains(cleanClinic))
          .firstOrNull;
      if (matched != null) return matched;
    }
    return vets.first;
  }

  static Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required List<String> details,
    String confirmLabel = 'Confirm',
    bool destructive = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final line in details) ...[
              Text(line),
              const SizedBox(height: 6),
            ],
            const SizedBox(height: 6),
            const Text(
              'Please verify these AI-suggested details before saving.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: Theme.of(ctx).colorScheme.error,
                    foregroundColor: Theme.of(ctx).colorScheme.onError,
                  )
                : null,
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result == true;
  }

  /// Real end-to-end vet appointment booking backed by `get_bookable_veterinarians()`
  /// with optional One-Tap AI Visit Prep Packet PDF summary attached.
  static Future<bool> _handleBookConsultation(
    BuildContext context,
    WidgetRef ref,
    AppAction action,
    Pet? initialPet,
    List<Pet> ownedPets,
  ) async {
    if (ownedPets.isEmpty) {
      action.status = ActionExecutionStatus.failed;
      action.statusMessage =
          'Add a pet profile first before booking a veterinary appointment.';
      if (context.mounted) context.showErrorSnack(action.statusMessage!);
      return false;
    }

    final client = ref.read(supabaseClientProvider);
    List<BookableVetOption> vets = const [];
    try {
      final raw = await client.rpc<dynamic>('get_bookable_veterinarians');
      if (raw is List) {
        vets = raw
            .whereType<Map<dynamic, dynamic>>()
            .map((e) => BookableVetOption.fromMap(Map<String, dynamic>.from(e)))
            .where((v) => v.clinicId.isNotEmpty && v.vetId.isNotEmpty)
            .toList();
      }
    } catch (e) {
      action.status = ActionExecutionStatus.failed;
      action.statusMessage = 'Unable to load available clinics: $e';
      if (context.mounted) context.showErrorSnack(action.statusMessage!);
      return false;
    }

    if (vets.isEmpty) {
      action.status = ActionExecutionStatus.failed;
      action.statusMessage =
          'No partner veterinary clinics are currently available for online booking.';
      if (context.mounted) context.showErrorSnack(action.statusMessage!);
      return false;
    }

    if (!context.mounted) return false;

    final matchedVet =
        matchBookableVet(
          vets,
          vetId: action.parameters['vet_id']?.toString(),
          vetName: action.parameters['vet_name']?.toString(),
          clinicId: action.parameters['clinic_id']?.toString(),
          clinicName:
              (action.parameters['clinic_name'] ?? action.parameters['clinic'])
                  ?.toString(),
        ) ??
        vets.first;

    Pet selectedPet = initialPet ?? ownedPets.first;
    BookableVetOption selectedVet = matchedVet;

    final parsedDate = DateTime.tryParse(
      (action.parameters['date'] ?? action.parameters['preferred_date'] ?? '')
          .toString(),
    );
    DateTime appointmentDay =
        parsedDate != null && !parsedDate.isBefore(DateTime.now())
        ? DateTime(parsedDate.year, parsedDate.month, parsedDate.day)
        : DateTime.now().add(const Duration(days: 1));
    TimeOfDay appointmentTime = _parseTimeOfDay(
      action.parameters['time']?.toString(),
    );
    final reasonCtrl = TextEditingController(
      text: (action.parameters['reason']?.toString().trim().isNotEmpty == true)
          ? action.parameters['reason'].toString().trim()
          : 'General Consultation',
    );
    bool attachPrepPacket = true;
    bool isSaving = false;

    final booked = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final scheme = Theme.of(ctx).colorScheme;
          final dateLabel = DateFormat('EEE, MMM d, yyyy').format(appointmentDay);
          final timeLabel = appointmentTime.format(ctx);

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.calendar_month_rounded, color: scheme.primary),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Confirm Vet Appointment',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: isSaving
                            ? null
                            : () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: selectedPet.id,
                    decoration: const InputDecoration(
                      labelText: 'Pet',
                      prefixIcon: Icon(Icons.pets_rounded),
                      border: OutlineInputBorder(),
                    ),
                    items: ownedPets
                        .map(
                          (p) => DropdownMenuItem(
                            value: p.id,
                            child: Text('${p.name} (${p.species})'),
                          ),
                        )
                        .toList(),
                    onChanged: isSaving
                        ? null
                        : (val) {
                            final next = ownedPets
                                .where((p) => p.id == val)
                                .firstOrNull;
                            if (next != null) {
                              setSheetState(() => selectedPet = next);
                            }
                          },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue:
                        '${selectedVet.clinicId}|${selectedVet.vetId}',
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Veterinarian & Clinic',
                      prefixIcon: Icon(Icons.local_hospital_rounded),
                      border: OutlineInputBorder(),
                    ),
                    items: vets
                        .map(
                          (v) => DropdownMenuItem(
                            value: '${v.clinicId}|${v.vetId}',
                            child: Text(
                              '${v.vetName} — ${v.clinicName}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: isSaving
                        ? null
                        : (val) {
                            final next = vets
                                .where((v) => '${v.clinicId}|${v.vetId}' == val)
                                .firstOrNull;
                            if (next != null) {
                              setSheetState(() => selectedVet = next);
                            }
                          },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.event_rounded, size: 18),
                          label: Text(
                            dateLabel,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onPressed: isSaving
                              ? null
                              : () async {
                                  final picked = await showDatePicker(
                                    context: ctx,
                                    initialDate: appointmentDay,
                                    firstDate: DateTime.now(),
                                    lastDate: DateTime.now().add(
                                      const Duration(days: 180),
                                    ),
                                  );
                                  if (picked != null) {
                                    setSheetState(
                                      () => appointmentDay = picked,
                                    );
                                  }
                                },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.schedule_rounded, size: 18),
                          label: Text(timeLabel),
                          onPressed: isSaving
                              ? null
                              : () async {
                                  final picked = await showTimePicker(
                                    context: ctx,
                                    initialTime: appointmentTime,
                                  );
                                  if (picked != null) {
                                    setSheetState(
                                      () => appointmentTime = picked,
                                    );
                                  }
                                },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: reasonCtrl,
                    enabled: !isSaving,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Reason for Visit',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: attachPrepPacket,
                    onChanged: isSaving
                        ? null
                        : (v) =>
                              setSheetState(() => attachPrepPacket = v ?? true),
                    title: const Text(
                      'Include AI Visit Prep Summary',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: const Text(
                      'Shares allergies, recent vaccines, weight & latest scan notes with the vet queue.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    icon: isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_circle_outline_rounded),
                    label: Text(
                      isSaving ? 'Booking...' : 'Confirm & Book Appointment',
                    ),
                    onPressed: isSaving
                        ? null
                        : () async {
                            setSheetState(() => isSaving = true);
                            try {
                              final scheduled = DateTime(
                                appointmentDay.year,
                                appointmentDay.month,
                                appointmentDay.day,
                                appointmentTime.hour,
                                appointmentTime.minute,
                              );
                              final reason = reasonCtrl.text.trim().isNotEmpty
                                  ? reasonCtrl.text.trim()
                                  : 'General Consultation';
                              final prepNotes = attachPrepPacket
                                  ? _buildVisitPrepNotes(ref, selectedPet)
                                  : 'Booked via PetConnect AI Assistant.';

                              final inserted = await client
                                  .from('appointments')
                                  .insert({
                                    'pet_id': selectedPet.id,
                                    'clinic_id': selectedVet.clinicId,
                                    'veterinarian_id': selectedVet.vetId,
                                    'appointment_date': scheduled
                                        .toUtc()
                                        .toIso8601String(),
                                    'duration_minutes': 30,
                                    'reason': reason,
                                    'status': 'Scheduled',
                                    'priority': 'ROUTINE',
                                    'notes': prepNotes,
                                  })
                                  .select()
                                  .single();

                              // Notify the assigned vet cleanly (non-fatal if blocked)
                              try {
                                await client
                                    .from('user_notifications')
                                    .insert({
                                      'user_id': selectedVet.vetId,
                                      'title':
                                          'New Appointment: ${selectedPet.name}',
                                      'body':
                                          '$reason scheduled for ${DateFormat('MMM d, h:mm a').format(scheduled)}.',
                                      'notification_type': 'appointment',
                                      'is_read': false,
                                      'payload': {
                                        'appointment_id': inserted['id'],
                                        'pet_id': selectedPet.id,
                                        'clinic_id': selectedVet.clinicId,
                                      },
                                    });
                              } catch (_) {}

                              if (ctx.mounted) {
                                Navigator.of(ctx).pop({
                                  'appointment': inserted,
                                  'pet': selectedPet,
                                  'vet': selectedVet,
                                  'scheduled': scheduled,
                                  'reason': reason,
                                  'prepNotes': prepNotes,
                                  'attachPrepPacket': attachPrepPacket,
                                });
                              }
                            } catch (e) {
                              if (ctx.mounted) {
                                setSheetState(() => isSaving = false);
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(
                                    content: Text('Booking failed: $e'),
                                  ),
                                );
                              }
                            }
                          },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    reasonCtrl.dispose();

    if (booked == null) {
      action.status = ActionExecutionStatus.pending;
      action.statusMessage = 'Cancelled by user.';
      return false;
    }

    final bookedPet = booked['pet'] as Pet;
    final bookedVet = booked['vet'] as BookableVetOption;
    final scheduled = booked['scheduled'] as DateTime;
    final prepNotes = booked['prepNotes'] as String;
    final shouldOfferPdf = booked['attachPrepPacket'] == true;

    ref.invalidate(petAppointmentsProvider(bookedPet.id));
    ref.invalidate(upcomingAppointmentProvider(bookedPet.id));

    final summaryDate = DateFormat('MMM d, h:mm a').format(scheduled);
    action.status = ActionExecutionStatus.completed;
    action.statusMessage =
        'Booked ${bookedPet.name} with ${bookedVet.vetName} at ${bookedVet.clinicName} ($summaryDate).';

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(action.statusMessage!),
          duration: const Duration(seconds: 6),
          action: shouldOfferPdf
              ? SnackBarAction(
                  label: 'Prep PDF',
                  onPressed: () {
                    final owner = ref
                        .read(currentUserProfileProvider)
                        .valueOrNull;
                    final vax =
                        ref.read(vaccinationsProvider(bookedPet.id)).valueOrNull ??
                        const <Vaccination>[];
                    final weights =
                        ref
                            .read(petWeightLogsProvider(bookedPet.id))
                            .valueOrNull ??
                        const <PetWeightLog>[];
                    unawaited(
                      AiReportPdfExporter.exportAndShare(
                        context: context,
                        pet: bookedPet,
                        owner: owner,
                        reportTitle:
                            'Vet Visit Prep Packet — ${bookedVet.vetName}',
                        reportRange: summaryDate,
                        reportSummary: prepNotes,
                        vaccinations: vax,
                        weightLogs: weights,
                      ),
                    );
                  },
                )
              : null,
        ),
      );
    }
    return true;
  }

  static TimeOfDay _parseTimeOfDay(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return const TimeOfDay(hour: 10, minute: 0);
    }
    final match = RegExp(
      r'(\d{1,2})(?::(\d{2}))?\s*(am|pm)?',
      caseSensitive: false,
    ).firstMatch(raw.trim());
    if (match == null) return const TimeOfDay(hour: 10, minute: 0);
    var hour = int.tryParse(match.group(1) ?? '') ?? 10;
    final minute = (int.tryParse(match.group(2) ?? '0') ?? 0).clamp(0, 59);
    final mer = (match.group(3) ?? '').toLowerCase();
    if (mer == 'pm' && hour < 12) hour += 12;
    if (mer == 'am' && hour == 12) hour = 0;
    return TimeOfDay(hour: hour.clamp(0, 23), minute: minute);
  }

  static String _buildVisitPrepNotes(WidgetRef ref, Pet pet) {
    final buf = StringBuffer('AI Visit Prep Summary for ${pet.name}\n');
    buf.writeln('Species/Breed: ${pet.species} (${pet.breed ?? "Not specified"})');
    if (pet.weightKg != null) {
      buf.writeln('Recorded Weight: ${pet.weightKg!.toStringAsFixed(1)} kg');
    }
    if (pet.allergies.isNotEmpty) {
      buf.writeln('Allergies: ${pet.allergies.join(", ")}');
    }
    if (pet.chronicConditions.isNotEmpty) {
      buf.writeln('Chronic Conditions: ${pet.chronicConditions.join(", ")}');
    }
    final vax =
        ref.read(vaccinationsProvider(pet.id)).valueOrNull ??
        const <Vaccination>[];
    if (vax.isNotEmpty) {
      final overdue = vax
          .where((v) => v.nextDueDate != null && v.nextDueDate!.isBefore(DateTime.now()))
          .map((v) => v.vaccineName)
          .toList();
      buf.writeln('Vaccines Logged: ${vax.length}'
          '${overdue.isNotEmpty ? " (Overdue: ${overdue.join(", ")})" : ""}');
    } else {
      buf.writeln('Vaccines Logged: None recorded yet.');
    }
    final scans = ref.read(aiHealthScansProvider).valueOrNull ?? const [];
    final petScan = scans.where((s) => s.petId == pet.id).firstOrNull;
    if (petScan != null) {
      final snippet = petScan.analysisSummary.length > 220
          ? '${petScan.analysisSummary.substring(0, 220)}...'
          : petScan.analysisSummary;
      buf.writeln('Latest AI Scan (${petScan.urgencyLevel}): $snippet');
    }
    return buf.toString().trim();
  }

  static Future<bool> _handleCollarLostMode(
    BuildContext context,
    WidgetRef ref,
    AppAction action,
    Pet? pet,
  ) async {
    if (pet == null) {
      action.status = ActionExecutionStatus.failed;
      action.statusMessage = 'No pet selected.';
      return false;
    }

    final enable = action.parameters['enable'] != false &&
        action.parameters['enable'] != 'false';
    final collars = await ref.read(registeredCollarsProvider.future);
    final collar = collars.where((c) => c.petId == pet.id).firstOrNull;
    if (collar == null) {
      action.status = ActionExecutionStatus.failed;
      action.statusMessage = 'No smart collar is paired to ${pet.name}.';
      if (context.mounted) context.showErrorSnack(action.statusMessage!);
      return false;
    }

    if (!context.mounted) return false;
    final confirmed = await _confirm(
      context,
      title: enable ? 'Activate Collar Lost Mode?' : 'Disable Collar Lost Mode?',
      details: [
        'Pet: ${pet.name}',
        'Collar: ${collar.deviceId}',
      ],
      confirmLabel: enable ? 'Activate' : 'Turn Off',
      destructive: enable,
    );
    if (!confirmed) {
      action.status = ActionExecutionStatus.pending;
      action.statusMessage = 'Cancelled by user.';
      return false;
    }

    final setLostMode = ref.read(setLostModeUseCaseProvider);
    final res = await setLostMode(collarId: collar.id, isLostMode: enable);
    return res.fold(
      (fail) {
        action.status = ActionExecutionStatus.failed;
        action.statusMessage = 'Failed to update collar mode: ${fail.message}';
        if (context.mounted) context.showErrorSnack(action.statusMessage!);
        return false;
      },
      (_) {
        action.status = ActionExecutionStatus.completed;
        action.statusMessage = enable
            ? 'Smart Collar Lost Mode activated for ${pet.name}.'
            : 'Collar Lost Mode disabled for ${pet.name}.';
        if (context.mounted) context.showSnackbar(action.statusMessage!);
        return true;
      },
    );
  }

  static Future<bool> _handleEmergencySos(
    BuildContext context,
    AppAction action,
    Pet? pet,
  ) async {
    action.status = ActionExecutionStatus.completed;
    action.statusMessage =
        'Opening Lost Mode screen to review and confirm alert for ${pet?.name ?? "companion"}.';
    if (context.mounted) {
      unawaited(context.push(RoutePaths.ownerLostMode));
    }
    return true;
  }

  static Future<bool> _handleToxicity(
    BuildContext context,
    AppAction action,
  ) async {
    final substance = (action.parameters['substance'] ?? '').toString().trim();
    action.status = ActionExecutionStatus.completed;
    action.statusMessage = substance.isNotEmpty
        ? 'Opening Toxicity Safety Scanner for $substance...'
        : 'Opening Toxicity Safety Scanner...';
    if (context.mounted) {
      final target = substance.isNotEmpty
          ? Uri(
              path: RoutePaths.ownerAiToxicity,
              queryParameters: {'substance': substance},
            ).toString()
          : RoutePaths.ownerAiToxicity;
      unawaited(context.push(target));
    }
    return true;
  }

  static Future<bool> _handleNutrition(
    BuildContext context,
    AppAction action,
    Pet? pet,
  ) async {
    final rawWeight = (action.parameters['weight_kg'] as num?)?.toDouble() ??
        double.tryParse('${action.parameters['weight_kg'] ?? ''}') ??
        pet?.weightKg;

    if (rawWeight == null ||
        !rawWeight.isFinite ||
        rawWeight <= 0 ||
        rawWeight > 120) {
      action.status = ActionExecutionStatus.failed;
      action.statusMessage =
          'Please provide a valid pet weight (kg) before calculating calories.';
      if (context.mounted) context.showErrorSnack(action.statusMessage!);
      return false;
    }

    final rer = (70 * math.pow(rawWeight, 0.75)).round();
    final dailyKcal = (rer * 1.4).round();

    action.status = ActionExecutionStatus.completed;
    action.statusMessage =
        'Estimated Maintenance Intake: ~$dailyKcal kcal/day for ${pet?.name ?? "pet"} ($rawWeight kg).';

    if (context.mounted) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.restaurant_rounded, size: 34),
          title: const Text('Estimated Daily Calories'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Target Intake: ~$dailyKcal kcal / day',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 6),
              Text('Resting Energy (RER): $rer kcal'),
              Text('Pet Weight: $rawWeight kg'),
              const SizedBox(height: 10),
              const Text(
                'Estimate uses 1.4× RER (typical neutered adult). Confirm exact diet with your veterinarian.',
                style: TextStyle(fontSize: 12.5, color: Colors.grey),
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Got it'),
            ),
          ],
        ),
      );
    }
    return true;
  }

  static Future<bool> _handleLogWeight(
    BuildContext context,
    WidgetRef ref,
    AppAction action,
    Pet? pet,
  ) async {
    if (pet == null) {
      action.status = ActionExecutionStatus.failed;
      action.statusMessage = 'No pet selected to log weight.';
      return false;
    }

    final wt = (action.parameters['weight_kg'] as num?)?.toDouble() ??
        double.tryParse(
          '${action.parameters['weight_kg'] ?? action.parameters['weight']}',
        ) ??
        0.0;

    if (!wt.isFinite || wt <= 0 || wt > 150) {
      action.status = ActionExecutionStatus.failed;
      action.statusMessage =
          'Invalid weight value (must be between 0 and 150 kg).';
      if (context.mounted) context.showErrorSnack(action.statusMessage!);
      return false;
    }

    final confirmed = await _confirm(
      context,
      title: 'Log Weight Measurement?',
      details: [
        'Pet: ${pet.name}',
        'Weight: $wt kg',
        if (action.parameters['notes'] != null)
          'Notes: ${action.parameters['notes']}',
      ],
      confirmLabel: 'Save Weight',
    );
    if (!confirmed) {
      action.status = ActionExecutionStatus.pending;
      action.statusMessage = 'Cancelled by user.';
      return false;
    }

    final repo = ref.read(healthRepositoryProvider);
    final log = PetWeightLog(
      id: 'wt_${DateTime.now().millisecondsSinceEpoch}',
      petId: pet.id,
      recordedAt: DateTime.now(),
      weightKg: wt,
      notes: action.parameters['notes'] as String? ?? 'Logged via AI Assistant',
      createdAt: DateTime.now(),
    );

    final res = await repo.addWeightLog(log);
    return res.fold(
      (fail) {
        action.status = ActionExecutionStatus.failed;
        action.statusMessage = 'Failed to save weight log: ${fail.message}';
        if (context.mounted) context.showErrorSnack(action.statusMessage!);
        return false;
      },
      (_) {
        ref.invalidate(petWeightLogsProvider(pet.id));
        action.status = ActionExecutionStatus.completed;
        action.statusMessage = 'Weight logged: $wt kg.';
        if (context.mounted) {
          context.showSnackbar('Weight of $wt kg recorded for ${pet.name}.');
        }
        return true;
      },
    );
  }

  static Future<bool> _handleRecordVaccination(
    BuildContext context,
    WidgetRef ref,
    AppAction action,
    Pet? pet,
  ) async {
    if (pet == null) {
      action.status = ActionExecutionStatus.failed;
      action.statusMessage = 'No pet selected.';
      return false;
    }

    final vaxName =
        (action.parameters['vaccine_name'] as String?)?.trim() ?? '';
    if (vaxName.isEmpty || vaxName.length > 100) {
      action.status = ActionExecutionStatus.failed;
      action.statusMessage = 'Missing or invalid vaccine name.';
      return false;
    }
    final clinic = (action.parameters['clinic'] as String?)?.trim();

    final confirmed = await _confirm(
      context,
      title: 'Record Vaccination?',
      details: [
        'Pet: ${pet.name}',
        'Vaccine: $vaxName',
        if (clinic != null && clinic.isNotEmpty) 'Clinic: $clinic',
        'Verify date and booster interval inside Health Passport.',
      ],
      confirmLabel: 'Save Record',
    );
    if (!confirmed) {
      action.status = ActionExecutionStatus.pending;
      action.statusMessage = 'Cancelled by user.';
      return false;
    }

    final repo = ref.read(healthRepositoryProvider);
    final vax = Vaccination(
      id: 'vax_${DateTime.now().millisecondsSinceEpoch}',
      petId: pet.id,
      vaccineName: vaxName,
      administeredDate: DateTime.now(),
      administeredBy: (clinic != null && clinic.isNotEmpty) ? clinic : null,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final res = await repo.createVaccination(vax);
    return res.fold(
      (fail) {
        action.status = ActionExecutionStatus.failed;
        action.statusMessage = fail.message;
        if (context.mounted) context.showErrorSnack(fail.message);
        return false;
      },
      (_) {
        ref.invalidate(vaccinationsProvider(pet.id));
        action.status = ActionExecutionStatus.completed;
        action.statusMessage = 'Recorded vaccination "$vaxName".';
        if (context.mounted) {
          context.showSnackbar('Vaccination "$vaxName" saved for ${pet.name}.');
        }
        return true;
      },
    );
  }

  static Future<bool> _handleCollarBuzzer(
    BuildContext context,
    AppAction action,
  ) async {
    action.status = ActionExecutionStatus.failed;
    action.statusMessage =
        'Collar audio chime requires an active hardware BLE link.';
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(action.statusMessage!),
          action: SnackBarAction(
            label: 'Collar Tracking',
            onPressed: () => context.push(RoutePaths.ownerCollarTracking),
          ),
        ),
      );
    }
    return false;
  }

  static Future<bool> _handleGeofence(
    BuildContext context,
    AppAction action,
  ) async {
    final radiusRaw = action.parameters['radius_meters'];
    final radius = radiusRaw is num
        ? radiusRaw.round().clamp(50, 1000).toString()
        : (double.tryParse('${radiusRaw ?? ''}')?.round().clamp(50, 1000).toString() ?? '');
    action.status = ActionExecutionStatus.completed;
    action.statusMessage = radius.isNotEmpty
        ? 'Opening geofence settings (${radius}m safe zone)...'
        : 'Opening geofence settings to configure safe zone.';
    if (context.mounted) {
      final target = radius.isNotEmpty
          ? Uri(
              path: RoutePaths.ownerCollarGeofence,
              queryParameters: {'radius_meters': radius},
            ).toString()
          : RoutePaths.ownerCollarGeofence;
      unawaited(context.push(target));
    }
    return true;
  }

  static Future<bool> _handleMedicationReminder(
    BuildContext context,
    WidgetRef ref,
    AppAction action,
    Pet? pet,
  ) async {
    if (pet == null) {
      action.status = ActionExecutionStatus.failed;
      action.statusMessage = 'No pet selected.';
      return false;
    }

    final title = (action.parameters['title'] as String?)?.trim() ?? '';
    if (title.isEmpty || title.length > 100) {
      action.status = ActionExecutionStatus.failed;
      action.statusMessage = 'Missing or invalid reminder title.';
      return false;
    }
    final dosage =
        (action.parameters['dosage'] as String?)?.trim() ?? 'As directed';
    final time =
        (action.parameters['time'] as String?)?.trim() ?? '08:00 AM';

    final confirmed = await _confirm(
      context,
      title: 'Add Daily Care Reminder?',
      details: [
        'Pet: ${pet.name}',
        'Item: $title',
        'Dosage: $dosage',
        'Time: $time',
      ],
      confirmLabel: 'Add Reminder',
    );
    if (!confirmed) {
      action.status = ActionExecutionStatus.pending;
      action.statusMessage = 'Cancelled by user.';
      return false;
    }

    await ref.read(medicationAdherenceProvider(pet.id).notifier).addItem(
          title: title,
          dosage: dosage,
          scheduledTime: time,
          instructions: action.parameters['instructions'] as String?,
        );
    unawaited(
      NotificationService.instance.showCareReminder(
        petName: pet.name,
        reminderTitle: '$title ($dosage) scheduled for $time',
      ),
    );

    action.status = ActionExecutionStatus.completed;
    action.statusMessage = 'Reminder set for $title at $time ($dosage).';
    if (context.mounted) {
      context.showSnackbar('Reminder added to ${pet.name}\'s care checklist.');
    }
    return true;
  }

  static Future<bool> _handleNavigation(
    BuildContext context,
    AppAction action,
  ) async {
    final routeRaw = (action.parameters['route'] ??
            action.parameters['screen'] ??
            '')
        .toString()
        .toLowerCase();
    String destination = RoutePaths.ownerHome;

    if (routeRaw.contains('vax') || routeRaw.contains('vaccin')) {
      destination = RoutePaths.ownerHealthVaccinations;
    } else if (routeRaw.contains('vault') || routeRaw.contains('doc')) {
      destination = RoutePaths.ownerHealthVault;
    } else if (routeRaw.contains('growth') || routeRaw.contains('weight')) {
      destination = RoutePaths.ownerHealthGrowth;
    } else if (routeRaw.contains('health') || routeRaw.contains('passport')) {
      destination = RoutePaths.ownerHealth;
    } else if (routeRaw.contains('collar') ||
        routeRaw.contains('gps') ||
        routeRaw.contains('track')) {
      destination = RoutePaths.ownerCollar;
    } else if (routeRaw.contains('lost') || routeRaw.contains('sos')) {
      destination = RoutePaths.ownerLostMode;
    } else if (routeRaw.contains('communit') || routeRaw.contains('feed')) {
      destination = RoutePaths.ownerCommunity;
    } else if (routeRaw.contains('toxic')) {
      destination = RoutePaths.ownerAiToxicity;
    } else if (routeRaw.contains('diag')) {
      destination = RoutePaths.ownerAiDiagnostic;
    } else if (routeRaw.contains('scan') || routeRaw.contains('identif')) {
      destination = RoutePaths.ownerAiScan;
    } else if (routeRaw.contains('report')) {
      destination = RoutePaths.ownerAiReports;
    } else if (routeRaw.contains('notif')) {
      destination = RoutePaths.ownerNotifications;
    } else if (routeRaw.contains('setting')) {
      destination = RoutePaths.ownerSettings;
    } else if (routeRaw.contains('profile')) {
      destination = RoutePaths.ownerProfile;
    }

    action.status = ActionExecutionStatus.completed;
    action.statusMessage = 'Opening $destination...';

    if (context.mounted) {
      unawaited(context.push(destination));
    }
    return true;
  }

  static Future<bool> _handleGeneratePoster(
    BuildContext context,
    AppAction action,
    Pet? pet,
  ) async {
    if (pet == null) {
      action.status = ActionExecutionStatus.failed;
      action.statusMessage = 'No pet selected.';
      return false;
    }

    action.status = ActionExecutionStatus.completed;
    action.statusMessage = 'Opened poster generator for ${pet.name}.';

    if (context.mounted) {
      await LostPetPosterDialog.show(context, pet: pet);
    }
    return true;
  }
}
