import 'package:equatable/equatable.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/health_record.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/pet.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/pet_weight_log.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/treatment_plan.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/vaccination.dart';

/// Semantic health state derived strictly from real stored pet records.
enum PetHealthTier {
  setupNeeded,
  healthy,
  boosterDueSoon,
  underCare,
  attentionNeeded,
}

/// Real, computed health snapshot shared across Home Dashboard, My Pets,
/// and Health Passport so every surface agrees on the pet's true status.
class PetHealthSummary extends Equatable {
  const PetHealthSummary({
    required this.tier,
    required this.label,
    required this.subtitle,
    required this.score,
    required this.vaccineCount,
    required this.recordCount,
    required this.weightLogCount,
    required this.activeTreatmentCount,
    required this.overdueVaccineCount,
    this.nextVaccineDueDate,
  });

  final PetHealthTier tier;
  final String label;
  final String subtitle;
  final int score;
  final int vaccineCount;
  final int recordCount;
  final int weightLogCount;
  final int activeTreatmentCount;
  final int overdueVaccineCount;
  final DateTime? nextVaccineDueDate;

  bool get hasAnyRecords =>
      vaccineCount > 0 ||
      recordCount > 0 ||
      weightLogCount > 0 ||
      activeTreatmentCount > 0;

  @override
  List<Object?> get props => [
        tier,
        label,
        subtitle,
        score,
        vaccineCount,
        recordCount,
        weightLogCount,
        activeTreatmentCount,
        overdueVaccineCount,
        nextVaccineDueDate,
      ];
}

/// Pure, deterministic health evaluation service with zero hardcoded fake states.
abstract final class PetHealthSummaryService {
  const PetHealthSummaryService._();

  static PetHealthSummary evaluate({
    required Pet pet,
    required List<Vaccination> vaccinations,
    required List<HealthRecord> healthRecords,
    required List<TreatmentPlan> treatmentPlans,
    required List<PetWeightLog> weightLogs,
    DateTime? now,
  }) {
    final reference = now ?? DateTime.now();
    final today = DateTime(reference.year, reference.month, reference.day);
    final soonCutoff = today.add(const Duration(days: 30));

    final rawStatus = pet.healthStatus.trim().toLowerCase();
    final isExplicitCritical =
        rawStatus == 'critical' ||
        rawStatus == 'urgent' ||
        rawStatus == 'emergency';
    final isExplicitCare =
        rawStatus == 'chronic' ||
        rawStatus == 'under_care' ||
        rawStatus == 'monitoring' ||
        rawStatus == 'recovering';

    final activeTreatments = treatmentPlans
        .where((t) => t.status.trim().toLowerCase() == 'active')
        .toList();

    var overdueCount = 0;
    var dueSoonCount = 0;
    DateTime? nextDue;

    for (final v in vaccinations) {
      final due = v.nextDueDate;
      if (due == null) continue;
      final dueDay = DateTime(due.year, due.month, due.day);
      if (dueDay.isBefore(today)) {
        overdueCount++;
      } else if (!dueDay.isAfter(soonCutoff)) {
        dueSoonCount++;
      }
      if (!dueDay.isBefore(today)) {
        if (nextDue == null || dueDay.isBefore(nextDue)) {
          nextDue = dueDay;
        }
      }
    }

    // Score calculation grounded in real records
    final hasAnyRecords = vaccinations.isNotEmpty ||
        healthRecords.isNotEmpty ||
        weightLogs.isNotEmpty ||
        activeTreatments.isNotEmpty;

    int score = hasAnyRecords ? 50 : 35;
    if (vaccinations.length >= 3) {
      score += 25;
    } else if (vaccinations.isNotEmpty) {
      score += (vaccinations.length * 8).clamp(8, 20);
    }
    if (healthRecords.isNotEmpty) {
      score += 15;
    }
    if (weightLogs.isNotEmpty) {
      score += 10;
    } else if (pet.weightKg != null && pet.weightKg! > 0) {
      score += 5;
    }

    if (overdueCount > 0) {
      score -= (overdueCount * 15).clamp(15, 30);
    }
    if (isExplicitCritical) {
      score -= 20;
    } else if (isExplicitCare || pet.chronicConditions.isNotEmpty) {
      score -= 10;
    }
    score = score.clamp(15, 100);

    // Derive honest tier + concise label + explanation
    final PetHealthTier tier;
    final String label;
    final String subtitle;

    if (isExplicitCritical) {
      tier = PetHealthTier.attentionNeeded;
      label = 'Attention Needed';
      subtitle = 'Marked ${pet.healthStatus} — consult your veterinarian';
    } else if (overdueCount > 0) {
      tier = PetHealthTier.attentionNeeded;
      label = 'Booster Overdue';
      subtitle = overdueCount == 1
          ? '1 vaccination is overdue'
          : '$overdueCount vaccinations are overdue';
    } else if (dueSoonCount > 0) {
      tier = PetHealthTier.boosterDueSoon;
      label = 'Booster Due';
      subtitle = dueSoonCount == 1
          ? '1 vaccination due within 30 days'
          : '$dueSoonCount vaccinations due within 30 days';
    } else if (isExplicitCare ||
        pet.chronicConditions.isNotEmpty ||
        activeTreatments.isNotEmpty) {
      tier = PetHealthTier.underCare;
      label = 'Under Care';
      if (activeTreatments.isNotEmpty) {
        subtitle = activeTreatments.length == 1
            ? '1 active treatment plan'
            : '${activeTreatments.length} active treatment plans';
      } else {
        subtitle = 'Ongoing condition recorded';
      }
    } else if (!hasAnyRecords) {
      tier = PetHealthTier.setupNeeded;
      label = 'Setup Needed';
      subtitle = 'Add vaccines & records to track real health';
    } else {
      tier = PetHealthTier.healthy;
      label = 'Healthy';
      final parts = <String>[];
      if (vaccinations.isNotEmpty) {
        parts.add(
          '${vaccinations.length} ${vaccinations.length == 1 ? 'Vaccine' : 'Vaccines'}',
        );
      }
      if (healthRecords.isNotEmpty) {
        parts.add(
          '${healthRecords.length} ${healthRecords.length == 1 ? 'Record' : 'Records'}',
        );
      }
      if (weightLogs.isNotEmpty) {
        parts.add(
          '${weightLogs.length} ${weightLogs.length == 1 ? 'Weight' : 'Weights'}',
        );
      }
      subtitle = parts.join(' • ');
    }

    return PetHealthSummary(
      tier: tier,
      label: label,
      subtitle: subtitle,
      score: score,
      vaccineCount: vaccinations.length,
      recordCount: healthRecords.length,
      weightLogCount: weightLogs.length,
      activeTreatmentCount: activeTreatments.length,
      overdueVaccineCount: overdueCount,
      nextVaccineDueDate: nextDue,
    );
  }
}
