import 'package:flutter_test/flutter_test.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/health_record.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/pet.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/pet_weight_log.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/treatment_plan.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/vaccination.dart';
import 'package:petconnect_ai/features/pet_owner/domain/services/pet_health_summary_service.dart';

void main() {
  final now = DateTime(2026, 12, 27);

  Pet makePet({
    String healthStatus = 'optimal',
    double? weightKg = 12.0,
    List<String> chronicConditions = const [],
  }) {
    return Pet(
      id: 'pet-1',
      ownerId: 'owner-1',
      name: 'Milo',
      species: 'dog',
      weightKg: weightKg,
      healthStatus: healthStatus,
      chronicConditions: chronicConditions,
    );
  }

  Vaccination makeVaccine({DateTime? nextDueDate}) {
    return Vaccination(
      id: 'vax-1',
      petId: 'pet-1',
      vaccineName: 'Rabies',
      administeredDate: DateTime(2026, 1, 10),
      nextDueDate: nextDueDate,
      createdAt: now,
      updatedAt: now,
    );
  }

  HealthRecord makeRecord() {
    return HealthRecord(
      id: 'rec-1',
      petId: 'pet-1',
      recordDate: DateTime(2026, 6, 15),
      category: 'checkup',
      title: 'Annual Exam',
      createdAt: now,
      updatedAt: now,
    );
  }

  PetWeightLog makeWeight() {
    return PetWeightLog(
      id: 'w-1',
      petId: 'pet-1',
      recordedAt: DateTime(2026, 11, 1),
      weightKg: 12.2,
      createdAt: now,
    );
  }

  TreatmentPlan makeTreatment({String status = 'active'}) {
    return TreatmentPlan(
      id: 't-1',
      petId: 'pet-1',
      title: 'Ear Drops',
      category: 'medication',
      progressPercent: 40,
      status: status,
      createdAt: now,
      updatedAt: now,
    );
  }

  group('PetHealthSummaryService', () {
    test('returns Setup Needed for a brand-new pet with zero records', () {
      final summary = PetHealthSummaryService.evaluate(
        pet: makePet(),
        vaccinations: const [],
        healthRecords: const [],
        treatmentPlans: const [],
        weightLogs: const [],
        now: now,
      );

      expect(summary.tier, PetHealthTier.setupNeeded);
      expect(summary.label, 'Setup Needed');
      expect(summary.hasAnyRecords, isFalse);
      expect(summary.score, 40);
    });

    test('returns Healthy when records are logged and vaccines are up to date',
        () {
      final summary = PetHealthSummaryService.evaluate(
        pet: makePet(),
        vaccinations: [makeVaccine(nextDueDate: DateTime(2027, 6, 1))],
        healthRecords: [makeRecord()],
        treatmentPlans: const [],
        weightLogs: [makeWeight()],
        now: now,
      );

      expect(summary.tier, PetHealthTier.healthy);
      expect(summary.label, 'Healthy');
      expect(summary.overdueVaccineCount, 0);
      expect(summary.nextVaccineDueDate, DateTime(2027, 6, 1));
      expect(summary.score, greaterThanOrEqualTo(80));
    });

    test('returns Booster Due when a vaccine is due within 30 days', () {
      final summary = PetHealthSummaryService.evaluate(
        pet: makePet(),
        vaccinations: [makeVaccine(nextDueDate: DateTime(2027, 1, 10))],
        healthRecords: const [],
        treatmentPlans: const [],
        weightLogs: const [],
        now: now,
      );

      expect(summary.tier, PetHealthTier.boosterDueSoon);
      expect(summary.label, 'Booster Due');
      expect(summary.nextVaccineDueDate, DateTime(2027, 1, 10));
    });

    test('returns Booster Overdue and lowers score for past due vaccine', () {
      final summary = PetHealthSummaryService.evaluate(
        pet: makePet(),
        vaccinations: [makeVaccine(nextDueDate: DateTime(2026, 12, 1))],
        healthRecords: [makeRecord()],
        treatmentPlans: const [],
        weightLogs: [makeWeight()],
        now: now,
      );

      expect(summary.tier, PetHealthTier.attentionNeeded);
      expect(summary.label, 'Booster Overdue');
      expect(summary.overdueVaccineCount, 1);
      expect(summary.score, lessThan(80));
    });

    test('returns Under Care when active treatment plan exists', () {
      final summary = PetHealthSummaryService.evaluate(
        pet: makePet(),
        vaccinations: const [],
        healthRecords: const [],
        treatmentPlans: [makeTreatment()],
        weightLogs: const [],
        now: now,
      );

      expect(summary.tier, PetHealthTier.underCare);
      expect(summary.label, 'Under Care');
      expect(summary.activeTreatmentCount, 1);
    });

    test('returns Attention Needed for explicit critical health status', () {
      final summary = PetHealthSummaryService.evaluate(
        pet: makePet(healthStatus: 'critical'),
        vaccinations: [makeVaccine(nextDueDate: DateTime(2027, 6, 1))],
        healthRecords: [makeRecord()],
        treatmentPlans: const [],
        weightLogs: const [],
        now: now,
      );

      expect(summary.tier, PetHealthTier.attentionNeeded);
      expect(summary.label, 'Attention Needed');
    });
  });
}
