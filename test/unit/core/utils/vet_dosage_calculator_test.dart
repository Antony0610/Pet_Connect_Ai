import 'package:flutter_test/flutter_test.dart';
import 'package:petconnect_ai/core/utils/vet_dosage_calculator.dart';

void main() {
  final carprofen = VetDosageCalculator.formulary.firstWhere(
    (d) => d.name.contains('Carprofen'),
  );
  final meloxicam = VetDosageCalculator.formulary.firstWhere(
    (d) => d.name.contains('Meloxicam'),
  );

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
