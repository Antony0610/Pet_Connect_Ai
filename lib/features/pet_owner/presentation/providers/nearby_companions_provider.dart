import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/features/auth/presentation/providers/auth_providers.dart';

/// Viewer location basis used to query `get_nearby_pet_companions`.
enum NearbyLocationSource {
  gps,
  profileCoords,
  cityOnly,
  unset,
}

/// Privacy-safe summary returned by `public.get_nearby_pet_companions`.
/// Never contains raw latitude/longitude, email, or phone number.
class NearbyCompanion {
  const NearbyCompanion({
    required this.ownerId,
    required this.ownerName,
    this.ownerAvatarUrl,
    required this.role,
    this.city,
    this.petId,
    this.petName,
    this.petSpecies,
    this.petBreed,
    this.petImageUrl,
    this.distanceKm,
    required this.matchType,
  });

  final String ownerId;
  final String ownerName;
  final String? ownerAvatarUrl;
  final String role;
  final String? city;
  final String? petId;
  final String? petName;
  final String? petSpecies;
  final String? petBreed;
  final String? petImageUrl;
  final double? distanceKm;
  final String matchType; // 'gps_radius' | 'same_city' | 'none'

  String get displayTitle =>
      (petName != null && petName!.trim().isNotEmpty) ? petName! : ownerName;

  String get displayAvatarUrl =>
      (petImageUrl != null && petImageUrl!.trim().isNotEmpty)
          ? petImageUrl!
          : (ownerAvatarUrl ?? '');

  String get honestLocationLabel {
    if (matchType == 'gps_radius' && distanceKm != null) {
      final speciesPrefix =
          (petSpecies != null && petSpecies!.trim().isNotEmpty)
              ? '${petSpecies!} • '
              : '';
      if (distanceKm! < 1.0) return '$speciesPrefix< 1 km away';
      return '$speciesPrefix${distanceKm!.toStringAsFixed(1)} km away';
    }
    if (matchType == 'same_city') {
      final speciesPrefix =
          (petSpecies != null && petSpecies!.trim().isNotEmpty)
              ? '${petSpecies!} • '
              : '';
      final cityText = (city != null && city!.trim().isNotEmpty)
          ? city!.trim()
          : 'Same city';
      return '$speciesPrefix$cityText';
    }
    return (city != null && city!.trim().isNotEmpty)
        ? city!.trim()
        : 'Location hidden';
  }

  factory NearbyCompanion.fromJson(Map<String, dynamic> json) {
    final rawDist = json['distance_km'];
    return NearbyCompanion(
      ownerId: json['owner_id']?.toString() ?? '',
      ownerName: json['owner_name']?.toString() ?? 'Community Member',
      ownerAvatarUrl: json['owner_avatar_url']?.toString(),
      role: json['role']?.toString() ?? 'pet_owner',
      city: json['city']?.toString(),
      petId: json['pet_id']?.toString(),
      petName: json['pet_name']?.toString(),
      petSpecies: json['pet_species']?.toString(),
      petBreed: json['pet_breed']?.toString(),
      petImageUrl: json['pet_image_url']?.toString(),
      distanceKm: rawDist is num
          ? rawDist.toDouble()
          : double.tryParse(rawDist?.toString() ?? ''),
      matchType: json['match_type']?.toString() ?? 'none',
    );
  }
}

class NearbyCompanionsResult {
  const NearbyCompanionsResult({
    required this.companions,
    required this.source,
    required this.radiusKm,
    this.viewerCity,
  });

  final List<NearbyCompanion> companions;
  final NearbyLocationSource source;
  final double radiusKm;
  final String? viewerCity;
}

/// Optional live GPS trigger set when the user taps "Enable Location".
final requestLiveLocationProvider = StateProvider<bool>((ref) => false);

/// Fetches real nearby companions via `get_nearby_pet_companions` RPC,
/// strictly excluding the signed-in user and never faking `"Nearby"`.
final nearbyCompanionsProvider = FutureProvider<NearbyCompanionsResult>((
  ref,
) async {
  ref.watch(sessionEpochProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) {
    return const NearbyCompanionsResult(
      companions: [],
      source: NearbyLocationSource.unset,
      radiusKm: 15,
    );
  }

  final client = ref.watch(supabaseClientProvider);
  final prefs = ref.watch(sharedPreferencesProvider);
  final profile = ref.watch(currentUserProfileProvider).valueOrNull;
  final radiusKm = prefs.getDouble('comm_discovery_radius_km') ?? 15.0;
  final askPermission = ref.watch(requestLiveLocationProvider);

  double? lat;
  double? lng;
  NearbyLocationSource source = NearbyLocationSource.unset;

  // 1. Live GPS fix (only requests permission when user explicitly opts in).
  try {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (serviceEnabled) {
      var permission = await Geolocator.checkPermission();
      if (askPermission && permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.low,
            timeLimit: Duration(seconds: 6),
          ),
        );
        lat = pos.latitude;
        lng = pos.longitude;
        source = NearbyLocationSource.gps;
      }
    }
  } catch (_) {
    // Fall through cleanly to saved profile coordinates or city.
  }

  // 2. Saved profile coordinates (when genuinely set).
  if (lat == null || lng == null) {
    if (profile?.latitude != null && profile?.longitude != null) {
      lat = profile!.latitude;
      lng = profile.longitude;
      source = NearbyLocationSource.profileCoords;
    }
  }

  final viewerCity = profile?.city?.trim();
  if (source == NearbyLocationSource.unset &&
      viewerCity != null &&
      viewerCity.isNotEmpty) {
    source = NearbyLocationSource.cityOnly;
  }

  // 3. No real location available at all → show honest setup CTA, never fake data.
  if (source == NearbyLocationSource.unset) {
    return NearbyCompanionsResult(
      companions: const [],
      source: NearbyLocationSource.unset,
      radiusKm: radiusKm,
      viewerCity: viewerCity,
    );
  }

  final raw = await client.rpc<dynamic>(
    'get_nearby_pet_companions',
    params: {
      'p_viewer_lat': lat,
      'p_viewer_lng': lng,
      'p_radius_km': radiusKm,
      'p_limit': 20,
    },
  );

  final list = (raw as List<dynamic>? ?? const [])
      .whereType<Map<dynamic, dynamic>>()
      .map((m) => NearbyCompanion.fromJson(Map<String, dynamic>.from(m)))
      .where((c) => c.ownerId.isNotEmpty && c.ownerId != userId)
      .toList();

  return NearbyCompanionsResult(
    companions: list,
    source: source,
    radiusKm: radiusKm,
    viewerCity: viewerCity,
  );
});
