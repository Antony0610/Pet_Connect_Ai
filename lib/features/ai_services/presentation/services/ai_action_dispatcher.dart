import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petconnect_ai/core/utils/extensions/context_extensions.dart';
import 'package:petconnect_ai/features/ai_services/domain/entities/ai_action_model.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/pet.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/pet_weight_log.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/vaccination.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/health_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/medication_adherence_provider.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/pet_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/lost_pet_poster_dialog.dart';
import 'package:petconnect_ai/features/smart_collar/presentation/providers/smart_collar_providers.dart';
import 'package:petconnect_ai/router/route_paths.dart';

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
  }) async {
    unawaited(HapticFeedback.mediumImpact());
    if (!context.mounted) return false;
    action.status = ActionExecutionStatus.executing;

    final ownedPets = ref.read(petsProvider).valueOrNull ?? const [];
    final selectedPet = ref.read(selectedPetProvider);
    final requestedPetId = (action.parameters['pet_id'] as String?)?.trim();
    final Pet? targetPet = (requestedPetId != null && requestedPetId.isNotEmpty)
        ? ownedPets.where((p) => p.id == requestedPetId).firstOrNull
        : selectedPet;

    if (requestedPetId != null &&
        requestedPetId.isNotEmpty &&
        targetPet == null) {
      action.status = ActionExecutionStatus.failed;
      action.statusMessage =
          'Refused: AI action referenced a pet outside your account.';
      if (context.mounted) context.showErrorSnack(action.statusMessage!);
      return false;
    }

    try {
      switch (action.type) {
        case AppActionType.bookConsultation:
          return await _handleBookConsultation(context, action, targetPet);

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
          return await _handleRecordVaccination(context, ref, action, targetPet);

        case AppActionType.collarBuzzer:
          return await _handleCollarBuzzer(context, action);

        case AppActionType.geofenceAlert:
          return await _handleGeofence(context, action);

        case AppActionType.medicationReminder:
          return await _handleMedicationReminder(context, ref, action, targetPet);

        case AppActionType.navigateScreen:
          return await _handleNavigation(context, action);

        case AppActionType.generatePoster:
          return await _handleGeneratePoster(context, action, targetPet);

        case AppActionType.unknown:
          action.status = ActionExecutionStatus.failed;
          action.statusMessage = 'Unrecognized command';
          return false;
      }
    } catch (e) {
      action.status = ActionExecutionStatus.failed;
      action.statusMessage = 'Action failed. Please try again.';
      if (context.mounted) {
        context.showErrorSnack(action.statusMessage!);
      }
      return false;
    }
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

  /// Opens the real Health Passport screen so the user books via the live
  /// clinic/vet booking sheet instead of faking a booking in a dialog.
  static Future<bool> _handleBookConsultation(
    BuildContext context,
    AppAction action,
    Pet? pet,
  ) async {
    final confirmed = await _confirm(
      context,
      title: 'Schedule Vet Visit',
      details: [
        'Pet: ${pet?.name ?? "Selected Companion"}',
        if (action.parameters['reason'] != null)
          'Reason: ${action.parameters['reason']}',
        'You will select a verified vet and time slot in Health Passport.',
      ],
      confirmLabel: 'Open Booking',
    );
    if (!confirmed) {
      action.status = ActionExecutionStatus.pending;
      action.statusMessage = 'Cancelled by user.';
      return false;
    }
    action.status = ActionExecutionStatus.completed;
    action.statusMessage = 'Opened Health Passport to schedule visit.';
    if (context.mounted) {
      unawaited(context.push(RoutePaths.ownerHealth));
    }
    return true;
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

  static Future<bool> _handleToxicity(BuildContext context, AppAction action) async {
    final substance = action.parameters['substance'] ?? 'General Hazard';
    action.status = ActionExecutionStatus.completed;
    action.statusMessage = 'Opening Toxicity Safety Scanner for $substance...';
    if (context.mounted) {
      unawaited(context.push(RoutePaths.ownerAiToxicity));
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

    if (rawWeight == null || !rawWeight.isFinite || rawWeight <= 0 || rawWeight > 120) {
      action.status = ActionExecutionStatus.failed;
      action.statusMessage =
          'Please provide a valid pet weight (kg) before calculating calories.';
      if (context.mounted) context.showErrorSnack(action.statusMessage!);
      return false;
    }

    // Standard veterinary RER formula: 70 * (weight_kg ^ 0.75)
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
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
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
        double.tryParse('${action.parameters['weight_kg'] ?? action.parameters['weight']}') ??
        0.0;

    if (!wt.isFinite || wt <= 0 || wt > 150) {
      action.status = ActionExecutionStatus.failed;
      action.statusMessage = 'Invalid weight value (must be between 0 and 150 kg).';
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
        'Collar audio chime requires an active hardware BLE link (R&D).';
    if (context.mounted) context.showSnackbar(action.statusMessage!);
    return false;
  }

  static Future<bool> _handleGeofence(
    BuildContext context,
    AppAction action,
  ) async {
    action.status = ActionExecutionStatus.completed;
    action.statusMessage = 'Opening geofence settings to configure safe zone.';
    if (context.mounted) {
      unawaited(context.push(RoutePaths.ownerCollarGeofence));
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

    action.status = ActionExecutionStatus.completed;
    action.statusMessage = 'Reminder set for $title at $time ($dosage).';
    if (context.mounted) {
      context.showSnackbar('Reminder added to ${pet.name}\'s care checklist.');
    }
    return true;
  }

  static Future<bool> _handleNavigation(BuildContext context, AppAction action) async {
    final routeRaw = (action.parameters['route'] ?? action.parameters['screen'] ?? '').toString().toLowerCase();
    String destination = RoutePaths.ownerHome;

    if (routeRaw.contains('health') || routeRaw.contains('passport')) {
      destination = RoutePaths.ownerHealth;
    } else if (routeRaw.contains('vax') || routeRaw.contains('vaccin')) {
      destination = RoutePaths.ownerHealthVaccinations;
    } else if (routeRaw.contains('collar') || routeRaw.contains('gps') || routeRaw.contains('track')) {
      destination = RoutePaths.ownerCollar;
    } else if (routeRaw.contains('lost') || routeRaw.contains('sos')) {
      destination = RoutePaths.ownerLostMode;
    } else if (routeRaw.contains('communit') || routeRaw.contains('feed')) {
      destination = RoutePaths.ownerCommunity;
    } else if (routeRaw.contains('toxic')) {
      destination = RoutePaths.ownerAiToxicity;
    } else if (routeRaw.contains('report')) {
      destination = RoutePaths.ownerAiReports;
    } else if (routeRaw.contains('notif')) {
      destination = RoutePaths.ownerNotifications;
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
