import 'dart:typed_data';

import 'package:petconnect_ai/core/error/exceptions.dart';
import 'package:petconnect_ai/features/storage/data/models/pet_document_model.dart';
import 'package:petconnect_ai/features/storage/data/models/pet_gallery_media_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class StorageRemoteDataSource {
  Future<String> uploadFile({
    required String bucketId,
    required String path,
    required Uint8List bytes,
    required String mimeType,
  });

  Future<String> getPublicUrl({required String bucketId, required String path});

  Future<String> createSignedUrl({
    required String bucketId,
    required String path,
    int expiresInSeconds = 3600,
  });

  Future<void> deleteFile({required String bucketId, required String path});

  Future<PetGalleryMediaModel> insertGalleryRecord(PetGalleryMediaModel model);
  Future<List<PetGalleryMediaModel>> getPetGalleryRecords(String petId);
  Future<void> deleteGalleryRecord(String mediaId);

  Future<PetDocumentModel> insertDocumentRecord(PetDocumentModel model);
  Future<List<PetDocumentModel>> getPetDocumentRecords(String petId);
  Future<void> deleteDocumentRecord(String documentId);
}

class StorageRemoteDataSourceImpl implements StorageRemoteDataSource {
  const StorageRemoteDataSourceImpl(this._client);

  final SupabaseClient _client;

  static int _httpStatusFromPostgrest(String? code) {
    if (code != null) {
      final parsed = int.tryParse(code);
      if (parsed != null && parsed >= 100 && parsed <= 599) return parsed;
    }
    return switch (code) {
      'PGRST116' => 404,
      '42501' => 403,
      '23505' => 409,
      '22P02' || '23502' || '23503' || '23514' => 400,
      _ => 500,
    };
  }

  @override
  Future<String> uploadFile({
    required String bucketId,
    required String path,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    try {
      await _client.storage
          .from(bucketId)
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(contentType: mimeType, upsert: true),
          );
      return path;
    } on StorageException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.statusCode ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to upload file to $bucketId: $e');
    }
  }

  @override
  Future<String> getPublicUrl({
    required String bucketId,
    required String path,
  }) async {
    try {
      return _client.storage.from(bucketId).getPublicUrl(path);
    } catch (e) {
      throw ServerException('Failed to get public URL for $path: $e');
    }
  }

  @override
  Future<String> createSignedUrl({
    required String bucketId,
    required String path,
    int expiresInSeconds = 3600,
  }) async {
    try {
      final url = await _client.storage
          .from(bucketId)
          .createSignedUrl(path, expiresInSeconds);
      return url;
    } on StorageException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.statusCode ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to create signed URL for $path: $e');
    }
  }

  @override
  Future<void> deleteFile({
    required String bucketId,
    required String path,
  }) async {
    try {
      await _client.storage.from(bucketId).remove([path]);
    } on StorageException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.statusCode ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to delete file $path: $e');
    }
  }

  @override
  Future<PetGalleryMediaModel> insertGalleryRecord(
    PetGalleryMediaModel model,
  ) async {
    try {
      final response = await _client
          .from('pet_gallery_media')
          .insert(model.toJson())
          .select()
          .single();
      return PetGalleryMediaModel.fromJson(response);
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: _httpStatusFromPostgrest(e.code),
      );
    } catch (e) {
      throw ServerException('Failed to insert gallery record: $e');
    }
  }

  @override
  Future<List<PetGalleryMediaModel>> getPetGalleryRecords(String petId) async {
    try {
      final response = await _client
          .from('pet_gallery_media')
          .select()
          .eq('pet_id', petId)
          .order('created_at', ascending: false);

      return (response as List)
          .map(
            (json) =>
                PetGalleryMediaModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: _httpStatusFromPostgrest(e.code),
      );
    } catch (e) {
      throw ServerException('Failed to fetch gallery records: $e');
    }
  }

  @override
  Future<void> deleteGalleryRecord(String mediaId) async {
    try {
      final deleted = await _client
          .from('pet_gallery_media')
          .delete()
          .eq('id', mediaId)
          .select('id');
      if ((deleted as List).isEmpty) {
        throw const ServerException(
          'Media item could not be deleted (missing permission or already removed).',
          statusCode: 403,
        );
      }
    } on AppException {
      rethrow;
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: _httpStatusFromPostgrest(e.code),
      );
    } catch (e) {
      throw ServerException('Failed to delete gallery record: $e');
    }
  }

  @override
  Future<PetDocumentModel> insertDocumentRecord(PetDocumentModel model) async {
    try {
      final response = await _client
          .from('pet_documents')
          .insert(model.toJson())
          .select()
          .single();
      return PetDocumentModel.fromJson(response);
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: _httpStatusFromPostgrest(e.code),
      );
    } catch (e) {
      throw ServerException('Failed to insert document record: $e');
    }
  }

  @override
  Future<List<PetDocumentModel>> getPetDocumentRecords(String petId) async {
    try {
      final response = await _client
          .from('pet_documents')
          .select()
          .eq('pet_id', petId)
          .order('created_at', ascending: false);

      return (response as List)
          .map(
            (json) => PetDocumentModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: _httpStatusFromPostgrest(e.code),
      );
    } catch (e) {
      throw ServerException('Failed to fetch document records: $e');
    }
  }

  @override
  Future<void> deleteDocumentRecord(String documentId) async {
    try {
      final deleted = await _client
          .from('pet_documents')
          .delete()
          .eq('id', documentId)
          .select('id');
      if ((deleted as List).isEmpty) {
        throw const ServerException(
          'Document could not be deleted (missing permission or already removed).',
          statusCode: 403,
        );
      }
    } on AppException {
      rethrow;
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: _httpStatusFromPostgrest(e.code),
      );
    } catch (e) {
      throw ServerException('Failed to delete document record: $e');
    }
  }
}
