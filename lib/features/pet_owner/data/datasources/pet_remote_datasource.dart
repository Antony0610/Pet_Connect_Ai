import 'package:petconnect_ai/core/error/exceptions.dart' as core_exceptions;
import 'package:petconnect_ai/features/pet_owner/data/models/community_event_model.dart';
import 'package:petconnect_ai/features/pet_owner/data/models/pet_model.dart';
import 'package:petconnect_ai/features/pet_owner/data/models/pet_settings_model.dart';
import 'package:petconnect_ai/features/pet_owner/data/models/pet_share_model.dart';
import 'package:petconnect_ai/shared/data/datasource.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Remote data source contract for Pet management operations via Supabase.
abstract interface class PetRemoteDataSource implements RemoteDataSource {
  /// Fetches pets owned by the currently authenticated user.
  Future<List<PetModel>> getPets();

  /// Fetches a specific pet by [id] owned by the currently authenticated user.
  Future<PetModel?> getPetById(String id);

  /// Creates a new pet record.
  Future<PetModel> createPet(PetModel pet);

  /// Updates an existing pet record.
  Future<PetModel> updatePet(PetModel pet);

  /// Deletes a pet record by [id].
  Future<void> deletePet(String id);

  /// Reads pet settings for [petId].
  Future<PetSettingsModel?> getPetSettings(String petId);

  /// Saves pet settings for [petId].
  Future<void> updatePetSettings(PetSettingsModel settings);

  /// Activates Lost Mode in Supabase `lost_pet_alerts`.
  Future<Map<String, dynamic>> activateLostMode({
    required String petId,
    required double latitude,
    required double longitude,
    required double radiusKm,
    required String description,
  });

  /// Resolves Lost Mode for an active alert or pet.
  Future<void> resolveLostMode(String petId);

  /// Fetches active lost alert for a pet.
  Future<Map<String, dynamic>?> getActiveLostAlert(String petId);

  /// Fetches community sightings for a pet or general sightings.
  Future<List<Map<String, dynamic>>> getCommunitySightings({String? petId});

  /// Submits a new community sighting report.
  Future<Map<String, dynamic>> submitSighting({
    required String petId,
    required double latitude,
    required double longitude,
    required String locationName,
    required String note,
    String? photoUrl,
  });

  /// Fetches shared caregivers/co-owners for [petId].
  Future<List<PetShareModel>> getPetShares(String petId);

  /// Invites a new caregiver for [petId].
  Future<PetShareModel> inviteCaregiver({
    required String petId,
    required String email,
    required String role,
    required String permissionLevel,
  });

  /// Revokes caregiver access by [shareId].
  Future<void> revokeCaregiver(String shareId);

  /// Fetches community events.
  Future<List<CommunityEventModel>> getCommunityEvents({String? category});

  /// Toggles event RSVP registration.
  Future<bool> toggleEventRegistration(String eventId);
}

class PetRemoteDataSourceImpl implements PetRemoteDataSource {
  const PetRemoteDataSourceImpl(this._client);

  final SupabaseClient _client;

  @override
  Future<List<PetModel>> getPets() async {
    try {
      final user = _client.auth.currentUser;
      if (user == null) {
        throw const core_exceptions.AuthException(
          'User must be authenticated to fetch pets',
        );
      }

      final data = await _client
          .from('pets')
          .select()
          .eq('owner_id', user.id)
          .isFilter('deleted_at', null)
          .order('created_at', ascending: false);

      final list = (data as List<dynamic>)
          .map((item) => PetModel.fromJson(item as Map<String, dynamic>))
          .toList();
      return list;
    } on AuthException catch (e) {
      throw core_exceptions.AuthException(e.message, cause: e);
    } on PostgrestException catch (e) {
      throw core_exceptions.ServerException(e.message, cause: e);
    } catch (e) {
      throw core_exceptions.ServerException('Failed to fetch pets', cause: e);
    }
  }

  @override
  Future<PetModel?> getPetById(String id) async {
    try {
      final data = await _client
          .from('pets')
          .select()
          .eq('id', id)
          .isFilter('deleted_at', null)
          .maybeSingle();

      if (data == null) return null;
      return PetModel.fromJson(data);
    } on AuthException catch (e) {
      throw core_exceptions.AuthException(e.message, cause: e);
    } on PostgrestException catch (e) {
      throw core_exceptions.ServerException(e.message, cause: e);
    } catch (e) {
      throw core_exceptions.ServerException(
        'Failed to fetch pet details',
        cause: e,
      );
    }
  }

  @override
  Future<PetModel> createPet(PetModel pet) async {
    try {
      final user = _client.auth.currentUser;
      if (user == null) {
        throw const core_exceptions.AuthException(
          'User must be authenticated to create a pet',
        );
      }

      final payload = pet.toJson();
      payload['owner_id'] = user.id;

      final response = await _client
          .from('pets')
          .insert(payload)
          .select()
          .single();
      return PetModel.fromJson(response);
    } on AuthException catch (e) {
      throw core_exceptions.AuthException(e.message, cause: e);
    } on PostgrestException catch (e) {
      throw core_exceptions.ServerException(e.message, cause: e);
    } catch (e) {
      throw core_exceptions.ServerException('Failed to create pet', cause: e);
    }
  }

  @override
  Future<PetModel> updatePet(PetModel pet) async {
    try {
      final user = _client.auth.currentUser;
      if (user == null) {
        throw const core_exceptions.AuthException(
          'User must be authenticated to update a pet',
        );
      }

      final payload = pet.toJson();
      payload['owner_id'] = user.id;
      payload['updated_at'] = DateTime.now().toIso8601String();

      final response = await _client
          .from('pets')
          .update(payload)
          .eq('id', pet.id)
          .eq('owner_id', user.id)
          .select()
          .single();
      return PetModel.fromJson(response);
    } on AuthException catch (e) {
      throw core_exceptions.AuthException(e.message, cause: e);
    } on PostgrestException catch (e) {
      throw core_exceptions.ServerException(e.message, cause: e);
    } catch (e) {
      throw core_exceptions.ServerException('Failed to update pet', cause: e);
    }
  }

  @override
  Future<void> deletePet(String id) async {
    try {
      final user = _client.auth.currentUser;
      if (user == null) {
        throw const core_exceptions.AuthException(
          'User must be authenticated to delete a pet',
        );
      }

      final deleted = await _client
          .from('pets')
          .update({'deleted_at': DateTime.now().toIso8601String()})
          .eq('id', id)
          .eq('owner_id', user.id)
          .select('id');
      if ((deleted as List).isEmpty) {
        throw const core_exceptions.ServerException(
          'Pet could not be deleted (missing permission or already removed).',
        );
      }
    } on core_exceptions.ServerException {
      rethrow;
    } on AuthException catch (e) {
      throw core_exceptions.AuthException(e.message, cause: e);
    } on PostgrestException catch (e) {
      throw core_exceptions.ServerException(
        'Failed to delete pet: ${e.message}',
        cause: e,
      );
    } catch (e) {
      throw core_exceptions.ServerException('Failed to delete pet', cause: e);
    }
  }

  @override
  Future<PetSettingsModel?> getPetSettings(String petId) async {
    try {
      final data = await _client
          .from('pet_settings')
          .select()
          .eq('pet_id', petId)
          .maybeSingle();

      if (data == null) return null;
      return PetSettingsModel.fromJson(data);
    } on AuthException catch (e) {
      throw core_exceptions.AuthException(e.message, cause: e);
    } on PostgrestException catch (e) {
      throw core_exceptions.ServerException(e.message, cause: e);
    } catch (e) {
      throw core_exceptions.ServerException(
        'Failed to fetch pet settings',
        cause: e,
      );
    }
  }

  @override
  Future<void> updatePetSettings(PetSettingsModel settings) async {
    try {
      await _client.from('pet_settings').upsert(settings.toJson());
    } on AuthException catch (e) {
      throw core_exceptions.AuthException(e.message, cause: e);
    } on PostgrestException catch (e) {
      throw core_exceptions.ServerException(e.message, cause: e);
    } catch (e) {
      throw core_exceptions.ServerException(
        'Failed to save pet settings',
        cause: e,
      );
    }
  }

  @override
  Future<Map<String, dynamic>> activateLostMode({
    required String petId,
    required double latitude,
    required double longitude,
    required double radiusKm,
    required String description,
  }) async {
    try {
      final user = _client.auth.currentUser;
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final payload = {
        'pet_id': petId,
        'owner_id': user?.id,
        'latitude': latitude,
        'longitude': longitude,
        'last_seen_location':
            'Area near ${latitude.toStringAsFixed(3)}, ${longitude.toStringAsFixed(3)}',
        'last_seen_time': nowIso,
        'alert_status': 'ACTIVE',
        'description': description,
        'created_at': nowIso,
        'updated_at': nowIso,
      };

      final res = await _client
          .from('lost_pet_alerts')
          .insert(payload)
          .select()
          .single();
      return res;
    } on PostgrestException catch (e) {
      throw core_exceptions.ServerException(e.message, cause: e);
    } catch (e) {
      throw core_exceptions.ServerException(
        'Failed to activate lost mode',
        cause: e,
      );
    }
  }

  @override
  Future<void> resolveLostMode(String petId) async {
    try {
      final updated = await _client
          .from('lost_pet_alerts')
          .update({
            'alert_status': 'RESOLVED',
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('pet_id', petId)
          .eq('alert_status', 'ACTIVE')
          .select('id');
      if ((updated as List).isEmpty) {
        throw const core_exceptions.ServerException(
          'No active lost-pet alert was resolved (already resolved or missing permission).',
        );
      }
    } on core_exceptions.ServerException {
      rethrow;
    } on PostgrestException catch (e) {
      throw core_exceptions.ServerException(e.message, cause: e);
    } catch (e) {
      throw core_exceptions.ServerException(
        'Failed to resolve lost mode',
        cause: e,
      );
    }
  }

  @override
  Future<Map<String, dynamic>?> getActiveLostAlert(String petId) async {
    try {
      try {
        final data = await _client
            .from('lost_pet_alerts')
            .select()
            .eq('pet_id', petId)
            .eq('alert_status', 'ACTIVE')
            .order('created_at', ascending: false)
            .limit(1)
            .maybeSingle();
        return data;
      } on PostgrestException catch (_) {
        return null;
      }
    } catch (e) {
      return null;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> getCommunitySightings({
    String? petId,
  }) async {
    try {
      var query = _client.from('lost_pet_sightings').select();
      if (petId != null && petId.isNotEmpty) {
        final alerts = await _client
            .from('lost_pet_alerts')
            .select('id')
            .eq('pet_id', petId);
        final alertIds = (alerts as List<dynamic>)
            .map((row) => (row as Map<String, dynamic>)['id']?.toString() ?? '')
            .where((id) => id.isNotEmpty)
            .toList();
        if (alertIds.isEmpty) {
          return [];
        }
        query = query.inFilter('alert_id', alertIds);
      }
      final data = await query
          .order('sighting_time', ascending: false)
          .limit(30);
      return (data as List<dynamic>)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } on PostgrestException catch (_) {
      return [];
    } catch (_) {
      return [];
    }
  }

  @override
  Future<Map<String, dynamic>> submitSighting({
    required String petId,
    required double latitude,
    required double longitude,
    required String locationName,
    required String note,
    String? photoUrl,
  }) async {
    try {
      final user = _client.auth.currentUser;
      // Resolve the active alert_id for this pet (or accept an alert UUID directly).
      String? alertId;
      final byAlert = await _client
          .from('lost_pet_alerts')
          .select('id')
          .eq('id', petId)
          .maybeSingle();
      if (byAlert != null && byAlert['id'] != null) {
        alertId = byAlert['id'].toString();
      } else {
        final activeAlert = await _client
            .from('lost_pet_alerts')
            .select('id')
            .eq('pet_id', petId)
            .ilike('alert_status', 'active')
            .order('created_at', ascending: false)
            .limit(1)
            .maybeSingle();
        alertId = activeAlert?['id']?.toString();
      }

      if (alertId == null || alertId.isEmpty) {
        throw const core_exceptions.ServerException(
          'No active lost-pet alert found for this pet.',
        );
      }

      final payload = <String, dynamic>{
        'alert_id': alertId,
        'reporter_id': user?.id,
        'latitude': latitude,
        'longitude': longitude,
        'sighting_location': locationName,
        'sighting_time': DateTime.now().toUtc().toIso8601String(),
        'notes': note,
        'status': 'UNVERIFIED',
        if (photoUrl != null) 'photo_url': photoUrl,
      };

      final res = await _client
          .from('lost_pet_sightings')
          .insert(payload)
          .select()
          .single();
      return res;
    } on core_exceptions.ServerException {
      rethrow;
    } on PostgrestException catch (e) {
      throw core_exceptions.ServerException(e.message, cause: e);
    } catch (e) {
      throw core_exceptions.ServerException(
        'Failed to submit sighting',
        cause: e,
      );
    }
  }

  @override
  Future<List<PetShareModel>> getPetShares(String petId) async {
    try {
      try {
        final data = await _client
            .from('pet_caregivers')
            .select()
            .eq('pet_id', petId)
            .order('created_at', ascending: false);

        return (data as List<dynamic>)
            .map((e) => PetShareModel.fromJson(e as Map<String, dynamic>))
            .toList();
      } on PostgrestException catch (_) {
        return [];
      }
    } catch (e) {
      return [];
    }
  }

  @override
  Future<PetShareModel> inviteCaregiver({
    required String petId,
    required String email,
    required String role,
    required String permissionLevel,
  }) async {
    try {
      final payload = {
        'pet_id': petId,
        'user_email': email,
        'user_name': email.split('@').first,
        'role': role,
        'permission_level': permissionLevel,
        'status': 'active',
        'created_at': DateTime.now().toIso8601String(),
      };

      final res = await _client
          .from('pet_caregivers')
          .insert(payload)
          .select()
          .single();
      return PetShareModel.fromJson(res);
    } on PostgrestException catch (e) {
      throw core_exceptions.ServerException(e.message, cause: e);
    } catch (e) {
      throw core_exceptions.ServerException(
        'Failed to invite caregiver',
        cause: e,
      );
    }
  }

  @override
  Future<void> revokeCaregiver(String shareId) async {
    try {
      await _client.from('pet_caregivers').delete().eq('id', shareId);
    } on PostgrestException catch (e) {
      throw core_exceptions.ServerException(e.message, cause: e);
    } catch (e) {
      throw core_exceptions.ServerException(
        'Failed to revoke caregiver',
        cause: e,
      );
    }
  }

  @override
  Future<List<CommunityEventModel>> getCommunityEvents({
    String? category,
  }) async {
    final currentUserId = _client.auth.currentUser?.id;
    try {
      try {
        var query = _client.from('community_events').select();
        if (category != null && category != 'All') {
          query = query.eq('category', category);
        }
        final data = await query.order('event_date', ascending: true).limit(40);
        final list = (data as List<dynamic>)
            .map(
              (e) => CommunityEventModel.fromJson(
                e as Map<String, dynamic>,
                currentUserId: currentUserId,
              ),
            )
            .toList();
        return list;
      } on PostgrestException catch (_) {}
    } catch (_) {}

    return const [];
  }

  @override
  Future<bool> toggleEventRegistration(String eventId) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const core_exceptions.AuthException(
        'User must be authenticated to RSVP for events',
      );
    }
    try {
      await _client.rpc<dynamic>(
        'toggle_event_rsvp',
        params: {'event_id': eventId, 'user_id': user.id},
      );
      return true;
    } on PostgrestException catch (e) {
      throw core_exceptions.ServerException(e.message, cause: e);
    } catch (e) {
      throw core_exceptions.ServerException(
        'Failed to update event RSVP',
        cause: e,
      );
    }
  }
}
