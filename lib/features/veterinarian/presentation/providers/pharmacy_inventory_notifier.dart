import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Clinical pharmacy inventory entry with live stock levels and thresholds.
class PharmacyInventoryEntry {
  const PharmacyInventoryEntry({
    required this.id,
    required this.name,
    required this.category,
    required this.sku,
    required this.stockQuantity,
    required this.unit,
    required this.minThreshold,
    required this.isCritical,
    required this.batchNumber,
    required this.expirationDate,
  });

  final String id;
  final String name;
  final String category;
  final String sku;
  final int stockQuantity;
  final String unit;
  final int minThreshold;
  final bool isCritical;
  final String batchNumber;
  final DateTime? expirationDate;

  bool get isLowStock => stockQuantity <= minThreshold;

  String get statusText {
    if (stockQuantity <= 0) return 'Out of Stock';
    if (isLowStock) return 'Low Stock';
    final exp = expirationDate;
    if (exp != null) {
      final daysToExpiry = exp.difference(DateTime.now()).inDays;
      if (daysToExpiry <= 30) return 'Exp. Soon';
    }
    return 'Optimal';
  }

  PharmacyInventoryEntry copyWith({
    String? name,
    String? category,
    String? sku,
    int? stockQuantity,
    String? unit,
    int? minThreshold,
    bool? isCritical,
    String? batchNumber,
    DateTime? expirationDate,
  }) {
    return PharmacyInventoryEntry(
      id: id,
      name: name ?? this.name,
      category: category ?? this.category,
      sku: sku ?? this.sku,
      stockQuantity: stockQuantity ?? this.stockQuantity,
      unit: unit ?? this.unit,
      minThreshold: minThreshold ?? this.minThreshold,
      isCritical: isCritical ?? this.isCritical,
      batchNumber: batchNumber ?? this.batchNumber,
      expirationDate: expirationDate ?? this.expirationDate,
    );
  }
}

/// State notifier managing live pharmacy inventory stock counts, reorders,
/// and live Supabase synchronization with zero hardcoded dummy data in production.
class PharmacyInventoryNotifier
    extends StateNotifier<List<PharmacyInventoryEntry>> {
  PharmacyInventoryNotifier([this._client]) : super(const []) {
    if (_client != null) {
      loadLiveInventory();
    }
  }

  final SupabaseClient? _client;

  /// Loads real pharmacy inventory from Supabase pharmacy_inventory table.
  Future<void> loadLiveInventory() async {
    final client = _client;
    if (client == null) return;
    try {
      final response = await client.from('pharmacy_inventory').select();

      final list = (response as List).cast<Map<String, dynamic>>().map((row) {
        final expStr =
            (row['expiration_date'] ?? row['expiry_date']) as String?;
        final expDate = expStr != null ? DateTime.tryParse(expStr) : null;
        final medName =
            (row['item_name'] ?? row['name'] ?? row['medication_name'])
                as String? ??
            'Medication';

        return PharmacyInventoryEntry(
          id: row['id'] as String? ?? 'inv',
          name: medName,
          category: row['category'] as String? ?? 'General Pharmacy',
          sku: (row['sku'] ?? row['item_code']) as String? ?? 'Not recorded',
          stockQuantity:
              ((row['stock_quantity'] ?? row['quantity']) as num?)?.toInt() ??
              0,
          unit: row['unit'] as String? ?? 'units',
          minThreshold:
              ((row['min_threshold'] ?? row['reorder_level']) as num?)
                  ?.toInt() ??
              5,
          isCritical: row['is_critical'] as bool? ?? false,
          batchNumber:
              (row['batch_number'] ?? row['lot_number']) as String? ??
              'Not recorded',
          expirationDate: expDate,
        );
      }).toList();

      state = list;
    } catch (_) {
      // Keep state clean on error or empty table
    }
  }

  /// Adjusts stock count for a given inventory item and persists to Supabase.
  /// Rolls back local state if the database write fails.
  Future<void> updateStock(String itemId, int newQuantity) async {
    final previous = state;
    final clamped = newQuantity.clamp(0, 99999);
    state = [
      for (final item in state)
        if (item.id == itemId) item.copyWith(stockQuantity: clamped) else item,
    ];

    final client = _client;
    if (client != null) {
      try {
        await client
            .from('pharmacy_inventory')
            .update({'stock_quantity': clamped})
            .eq('id', itemId);
      } catch (e) {
        state = previous;
        rethrow;
      }
    }
  }

  /// Adjusts stock count relative to current level (+/- delta).
  Future<void> adjustStock(String itemId, int delta) async {
    final item = state.where((i) => i.id == itemId).firstOrNull;
    if (item == null) return;
    await updateStock(itemId, item.stockQuantity + delta);
  }

  /// Reorders stock for a given SKU.
  Future<void> reorderStock(String itemId, int quantity) async {
    await receiveShipment(itemId, quantity);
  }

  /// Increments stock count by an amount (e.g. shipment received).
  Future<void> receiveShipment(String itemId, int addedQuantity) async {
    final item = state.where((i) => i.id == itemId).firstOrNull;
    if (item == null) return;
    final newQty = item.stockQuantity + addedQuantity;
    await updateStock(itemId, newQty);
  }

  /// Adds a new SKU item to pharmacy inventory and inserts into Supabase.
  Future<void> addItem({
    required String name,
    required String category,
    required String sku,
    int? stockQuantity,
    int? initialStock,
    required String unit,
    required int minThreshold,
    required bool isCritical,
    required String batchNumber,
    DateTime? expirationDate,
  }) async {
    final effectiveStock = stockQuantity ?? initialStock ?? 0;
    String? createdId;
    final client = _client;
    if (client != null) {
      final insertRes = await client
          .from('pharmacy_inventory')
          .insert({
            'item_name': name,
            'category': category,
            'sku': sku,
            'stock_quantity': effectiveStock,
            'unit': unit,
            'min_threshold': minThreshold,
            'is_critical': isCritical,
            'batch_number': batchNumber,
            if (expirationDate != null)
              'expiration_date': expirationDate
                  .toIso8601String()
                  .split('T')
                  .first,
          })
          .select()
          .single();

      createdId = insertRes['id'] as String?;
    }

    final id = createdId ?? 'inv_${DateTime.now().millisecondsSinceEpoch}';

    final newItem = PharmacyInventoryEntry(
      id: id,
      name: name,
      category: category,
      sku: sku,
      stockQuantity: effectiveStock,
      unit: unit,
      minThreshold: minThreshold,
      isCritical: isCritical,
      batchNumber: batchNumber,
      expirationDate: expirationDate,
    );

    state = [...state, newItem];
  }

  /// Removes a medication or supply item from inventory.
  /// Rolls back local state if the database delete fails.
  Future<void> removeItem(String itemId) async {
    final previous = state;
    state = state.where((item) => item.id != itemId).toList();
    final client = _client;
    if (client != null) {
      try {
        await client.from('pharmacy_inventory').delete().eq('id', itemId);
      } catch (e) {
        state = previous;
        rethrow;
      }
    }
  }
}

/// Provider for the live pharmacy inventory state connected to Supabase.
final pharmacyInventoryProvider =
    StateNotifierProvider<
      PharmacyInventoryNotifier,
      List<PharmacyInventoryEntry>
    >((ref) {
      // Recreate and reset inventory on account switch / sign-out.
      ref.watch(
        authStateChangesProvider.select((s) => s.valueOrNull?.session?.user.id),
      );
      return PharmacyInventoryNotifier(ref.watch(supabaseClientProvider));
    });

/// Alias for backward compatibility with inventory screens.
final pharmacyInventoryStateProvider = pharmacyInventoryProvider;
