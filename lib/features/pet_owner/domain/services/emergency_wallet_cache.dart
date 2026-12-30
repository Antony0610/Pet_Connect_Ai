import 'dart:convert';

import 'package:petconnect_ai/features/pet_owner/domain/entities/pet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cached snapshot of a pet's emergency card so vets/rescuers can inspect
/// allergies, chronic conditions, microchip ID, and QR URL even offline.
class OfflineEmergencyWalletEntry {
  const OfflineEmergencyWalletEntry({
    required this.petId,
    required this.petName,
    required this.species,
    this.breed,
    this.microchipId,
    required this.allergies,
    required this.chronicConditions,
    required this.emergencyUrl,
    required this.ownerName,
    this.ownerPhone,
    required this.showPhoneOnEmergencyQr,
    required this.cachedAtIso,
  });

  final String petId;
  final String petName;
  final String species;
  final String? breed;
  final String? microchipId;
  final List<String> allergies;
  final List<String> chronicConditions;
  final String emergencyUrl;
  final String ownerName;
  final String? ownerPhone;
  final bool showPhoneOnEmergencyQr;
  final String cachedAtIso;

  Map<String, dynamic> toJson() => {
    'pet_id': petId,
    'pet_name': petName,
    'species': species,
    'breed': breed,
    'microchip_id': microchipId,
    'allergies': allergies,
    'chronic_conditions': chronicConditions,
    'emergency_url': emergencyUrl,
    'owner_name': ownerName,
    'owner_phone': showPhoneOnEmergencyQr ? ownerPhone : null,
    'show_phone_on_emergency_qr': showPhoneOnEmergencyQr,
    'cached_at': cachedAtIso,
  };

  factory OfflineEmergencyWalletEntry.fromJson(Map<String, dynamic> json) {
    return OfflineEmergencyWalletEntry(
      petId: (json['pet_id'] ?? '').toString(),
      petName: (json['pet_name'] ?? 'Companion').toString(),
      species: (json['species'] ?? 'pet').toString(),
      breed: json['breed']?.toString(),
      microchipId: json['microchip_id']?.toString(),
      allergies: json['allergies'] is List
          ? (json['allergies'] as List).map((e) => e.toString()).toList()
          : const [],
      chronicConditions: json['chronic_conditions'] is List
          ? (json['chronic_conditions'] as List)
                .map((e) => e.toString())
                .toList()
          : const [],
      emergencyUrl: (json['emergency_url'] ?? '').toString(),
      ownerName: (json['owner_name'] ?? 'Pet Guardian').toString(),
      ownerPhone: json['owner_phone']?.toString(),
      showPhoneOnEmergencyQr: json['show_phone_on_emergency_qr'] == true,
      cachedAtIso: (json['cached_at'] ?? '').toString(),
    );
  }
}

class EmergencyWalletCache {
  const EmergencyWalletCache._();

  static String keyFor(String userId, String petId) =>
      'emergency_wallet_v1_${userId.trim()}_${petId.trim()}';

  static Future<void> save(
    SharedPreferences prefs, {
    required String userId,
    required Pet pet,
    required String emergencyUrl,
    required String ownerName,
    String? ownerPhone,
  }) async {
    if (userId.trim().isEmpty || pet.id.trim().isEmpty) return;
    final entry = OfflineEmergencyWalletEntry(
      petId: pet.id,
      petName: pet.name,
      species: pet.species,
      breed: pet.breed,
      microchipId: pet.microchipId,
      allergies: pet.allergies,
      chronicConditions: pet.chronicConditions,
      emergencyUrl: emergencyUrl,
      ownerName: ownerName,
      ownerPhone: ownerPhone,
      showPhoneOnEmergencyQr: pet.showPhoneOnEmergencyQr,
      cachedAtIso: DateTime.now().toUtc().toIso8601String(),
    );
    await prefs.setString(keyFor(userId, pet.id), jsonEncode(entry.toJson()));
  }

  static OfflineEmergencyWalletEntry? load(
    SharedPreferences prefs, {
    required String userId,
    required String petId,
  }) {
    if (userId.trim().isEmpty || petId.trim().isEmpty) return null;
    final raw = prefs.getString(keyFor(userId, petId));
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return OfflineEmergencyWalletEntry.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }
}
