import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/features/pet_owner/data/datasources/health_remote_datasource.dart';
import 'package:petconnect_ai/features/pet_owner/data/repositories/health_repository_impl.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/health_record.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/health_timeline_event.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/pet.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/pet_appointment.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/pet_weight_log.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/treatment_plan.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/vaccination.dart';
import 'package:petconnect_ai/features/pet_owner/domain/repositories/health_repository.dart';
import 'package:petconnect_ai/features/pet_owner/domain/services/pet_health_summary_service.dart';

final healthRemoteDataSourceProvider = Provider<HealthRemoteDataSource>((ref) {
  return HealthRemoteDataSourceImpl(ref.watch(supabaseClientProvider));
});

final healthRepositoryProvider = Provider<HealthRepository>((ref) {
  return HealthRepositoryImpl(ref.watch(healthRemoteDataSourceProvider));
});

final healthRecordsProvider = FutureProvider.family<List<HealthRecord>, String>(
  (ref, petId) async {
    ref.keepAlive();
    final repo = ref.watch(healthRepositoryProvider);
    final result = await repo.getHealthRecords(petId);
    return result.fold(
      (failure) => throw Exception(failure.message),
      (records) => records,
    );
  },
);

final vaccinationsProvider = FutureProvider.family<List<Vaccination>, String>((
  ref,
  petId,
) async {
  ref.keepAlive();
  final repo = ref.watch(healthRepositoryProvider);
  final result = await repo.getVaccinations(petId);
  return result.fold(
    (failure) => throw Exception(failure.message),
    (vaccinations) => vaccinations,
  );
});

final healthTimelineEventsProvider =
    FutureProvider.family<List<HealthTimelineEvent>, String>((
      ref,
      petId,
    ) async {
      ref.keepAlive();
      final repo = ref.watch(healthRepositoryProvider);
      final result = await repo.getTimelineEvents(petId);
      return result.fold(
        (failure) => throw Exception(failure.message),
        (events) => events,
      );
    });

final petWeightLogsProvider = FutureProvider.family<List<PetWeightLog>, String>(
  (ref, petId) async {
    ref.keepAlive();
    final repo = ref.watch(healthRepositoryProvider);
    final result = await repo.getWeightLogs(petId);
    return result.fold(
      (failure) => throw Exception(failure.message),
      (logs) => logs,
    );
  },
);

final treatmentPlansProvider =
    FutureProvider.family<List<TreatmentPlan>, String>((ref, petId) async {
      ref.keepAlive();
      final repo = ref.watch(healthRepositoryProvider);
      final result = await repo.getTreatmentPlans(petId);
      return result.fold(
        (failure) => throw Exception(failure.message),
        (plans) => plans,
      );
    });

final petAppointmentsProvider =
    FutureProvider.family<List<PetAppointment>, String>((ref, petId) async {
      ref.keepAlive();
      final repo = ref.watch(healthRepositoryProvider);
      final result = await repo.getPetAppointments(petId);
      return result.fold(
        (failure) => throw Exception(failure.message),
        (appointments) => appointments,
      );
    });

/// Nearest upcoming non-cancelled, non-completed veterinary appointment.
final upcomingAppointmentProvider =
    Provider.family<PetAppointment?, String>((ref, petId) {
      if (petId.isEmpty) return null;
      final list = ref.watch(petAppointmentsProvider(petId)).valueOrNull;
      if (list == null || list.isEmpty) return null;
      final now = DateTime.now();
      final upcoming = list.where((a) => a.isUpcoming(now)).toList()
        ..sort((a, b) => a.appointmentDate.compareTo(b.appointmentDate));
      return upcoming.isNotEmpty ? upcoming.first : null;
    });

/// Real computed health summary combining vaccines, medical records,
/// active treatments, weight logs, and clinical overrides for [pet].
final petHealthSummaryProvider =
    Provider.family<AsyncValue<PetHealthSummary>, Pet>((ref, pet) {
      final vaxAsync = ref.watch(vaccinationsProvider(pet.id));
      final recAsync = ref.watch(healthRecordsProvider(pet.id));
      final trtAsync = ref.watch(treatmentPlansProvider(pet.id));
      final wgtAsync = ref.watch(petWeightLogsProvider(pet.id));

      final allLoading = vaxAsync.isLoading &&
          recAsync.isLoading &&
          trtAsync.isLoading &&
          wgtAsync.isLoading;

      if (allLoading) {
        return const AsyncValue.loading();
      }

      final allErrored = vaxAsync.hasError &&
          recAsync.hasError &&
          trtAsync.hasError &&
          wgtAsync.hasError;

      if (allErrored) {
        return AsyncValue.error(
          vaxAsync.error ?? Exception('Unable to load health records'),
          vaxAsync.stackTrace ?? StackTrace.current,
        );
      }

      final summary = PetHealthSummaryService.evaluate(
        pet: pet,
        vaccinations: vaxAsync.valueOrNull ?? const [],
        healthRecords: recAsync.valueOrNull ?? const [],
        treatmentPlans: trtAsync.valueOrNull ?? const [],
        weightLogs: wgtAsync.valueOrNull ?? const [],
      );
      return AsyncValue.data(summary);
    });
