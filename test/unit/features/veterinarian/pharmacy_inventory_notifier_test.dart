import 'package:flutter_test/flutter_test.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/providers/pharmacy_inventory_notifier.dart';

void main() {
  group('PharmacyInventoryNotifier Unit Tests', () {
    late PharmacyInventoryNotifier notifier;

    setUp(() {
      notifier = PharmacyInventoryNotifier();
    });

    test('Initializes empty with zero hardcoded dummy inventory', () {
      expect(notifier.state, isEmpty);
    });

    test(
      'Adjusts stock level correctly and prevents negative inventory',
      () async {
        await notifier.addItem(
          name: 'Test Medication',
          category: 'Dermatology',
          sku: 'TEST-001',
          initialStock: 4,
          unit: 'tablets',
          minThreshold: 10,
          isCritical: true,
          batchNumber: 'LOT-TEST-01',
        );
        final initial = notifier.state.single;
        expect(initial.stockQuantity, equals(4));
        expect(initial.isLowStock, isTrue);
        expect(initial.statusText, equals('Low Stock'));
        expect(initial.expirationDate, isNull);

        // Dispense 2
        await notifier.adjustStock(initial.id, -2);
        var updated = notifier.state.single;
        expect(updated.stockQuantity, equals(2));

        // Dispense 10 (should clamp to 0, not negative)
        await notifier.adjustStock(initial.id, -10);
        updated = notifier.state.single;
        expect(updated.stockQuantity, equals(0));
        expect(updated.statusText, equals('Out of Stock'));
      },
    );

    test(
      'Reorders stock batch and updates threshold status to Optimal',
      () async {
        await notifier.addItem(
          name: 'Test Biologic',
          category: 'Biologics',
          sku: 'TEST-002',
          initialStock: 4,
          unit: 'doses',
          minThreshold: 10,
          isCritical: true,
          batchNumber: 'LOT-TEST-02',
        );
        final addedId = notifier.state.single.id;

        await notifier.reorderStock(addedId, 50);
        final updated = notifier.state.single;
        expect(updated.stockQuantity, equals(54));
        expect(updated.isLowStock, isFalse);
        expect(updated.statusText, equals('Optimal'));
      },
    );

    test(
      'Adds new SKU to inventory catalog with explicit expiration date',
      () async {
        await notifier.addItem(
          name: 'Convenia (Cefovecin) 80mg/mL',
          category: 'Pharmacy',
          sku: 'PH-9901',
          initialStock: 15,
          unit: 'vials',
          minThreshold: 5,
          isCritical: false,
          batchNumber: 'LOT-CNV-01',
          expirationDate: DateTime(2027, 6, 1),
        );

        final added = notifier.state.firstWhere((i) => i.sku == 'PH-9901');
        expect(added.name, contains('Convenia'));
        expect(added.stockQuantity, equals(15));
        expect(added.isLowStock, isFalse);
        expect(added.expirationDate, equals(DateTime(2027, 6, 1)));
      },
    );
  });
}
