import 'package:flutter_test/flutter_test.dart';
import 'package:petconnect_ai/core/utils/vet_dosage_calculator.dart';

void main() {
  final clavamox = VetDosageCalculator.formulary.firstWhere(
    (d) => d.name.contains('Clavamox'),
  );
  final carprofen = VetDosageCalculator.formulary.firstWhere(
    (d) => d.name.contains('Carprofen'),
  );
  final gabapentin = VetDosageCalculator.formulary.firstWhere(
    (d) => d.name.contains('Gabapentin'),
  );
  final meloxicam = VetDosageCalculator.formulary.firstWhere(
    (d) => d.name.contains('Meloxicam'),
  );

  group('VetDosageCalculator dosage math', () {
    test('calculates accurate Amoxicillin dosage and liquid volume', () {
      // 10 kg dog at default dose 13.75 mg/kg => 137.5 mg
      final result = VetDosageCalculator.calculate(
        drug: clavamox,
        weightKg: 10.0,
        species: 'Canine',
      );

      expect(result.isSafeForSpecies, isTrue);
      expect(result.targetDoseMg, equals(137.5));
      expect(result.liquidVolumeMl, equals(2.2)); // 137.5 / 62.5 = 2.2 mL
      expect(result.warningMessage, contains('Fractional tablet'));
    });

    test('calculates safe Gabapentin dosage for feline patient', () {
      // 4.0 kg cat at default dose 10.0 mg/kg => 40.0 mg
      final result = VetDosageCalculator.calculate(
        drug: gabapentin,
        weightKg: 4.0,
        species: 'Feline',
      );

      expect(result.isSafeForSpecies, isTrue);
      expect(result.targetDoseMg, equals(40.0));
      expect(result.liquidVolumeMl, equals(0.8)); // 40.0 / 50.0 = 0.8 mL
    });
  });

  group('VetDosageCalculator safety guards', () {
    test('fails closed for unsupported exotic species', () {
      final result = VetDosageCalculator.calculate(
        drug: meloxicam,
        weightKg: 1.5,
        species: 'Rabbit',
      );
      expect(result.isSafeForSpecies, isFalse);
      expect(result.targetDoseMg, 0.0);
      expect(result.warningMessage, contains('UNSUPPORTED SPECIES'));
    });

    test('fails closed for invalid non-positive or NaN weight', () {
      final zeroResult = VetDosageCalculator.calculate(
        drug: meloxicam,
        weightKg: 0.0,
        species: 'Canine',
      );
      expect(zeroResult.isSafeForSpecies, isFalse);
      expect(zeroResult.warningMessage, contains('INVALID WEIGHT'));

      final nanResult = VetDosageCalculator.calculate(
        drug: meloxicam,
        weightKg: double.nan,
        species: 'Canine',
      );
      expect(nanResult.isSafeForSpecies, isFalse);
    });

    test('blocks Carprofen for felines', () {
      final result = VetDosageCalculator.calculate(
        drug: carprofen,
        weightKg: 4.0,
        species: 'Feline',
      );
      expect(result.isSafeForSpecies, isFalse);
      expect(result.warningMessage, contains('CONTRAINDICATION'));
      expect(result.warningMessage, contains('Rimadyl'));
    });

    test('surfaces warning for feline Meloxicam and out-of-range doses', () {
      final result = VetDosageCalculator.calculate(
        drug: meloxicam,
        weightKg: 4.0,
        species: 'Cat',
        customDoseMgPerKg: 0.35,
      );
      expect(result.isSafeForSpecies, isTrue);
      expect(result.warningMessage, contains('outside the reference range'));
      expect(result.warningMessage, contains('Feline NSAID warning'));
    });
  });
}
