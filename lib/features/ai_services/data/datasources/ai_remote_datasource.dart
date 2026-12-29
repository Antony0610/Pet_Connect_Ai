import 'dart:async';

import 'package:petconnect_ai/core/error/exceptions.dart';
import 'package:petconnect_ai/core/utils/logger.dart';
import 'package:petconnect_ai/features/ai_services/data/models/ai_chat_message_model.dart';
import 'package:petconnect_ai/features/ai_services/data/models/ai_conversation_model.dart';
import 'package:petconnect_ai/features/ai_services/data/models/ai_health_scan_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class AiRemoteDataSource {
  Future<List<AiConversationModel>> getConversations(String userId);

  Future<AiConversationModel> createConversation({
    required String userId,
    String? petId,
    required String title,
  });

  Future<List<AiChatMessageModel>> getMessages(String conversationId);

  Future<AiChatMessageModel> invokeAiAssistant({
    required String conversationId,
    required String prompt,
    String? petId,
    String? ragContext,
    String? preferredModel,
    List<Map<String, dynamic>>? history,
  });

  Future<AiHealthScanModel> invokeSymptomScan({
    required String userId,
    String? petId,
    required String symptomDescription,
    String? imageUrl,
    String? imageBase64,
    String? preferredModel,
  });

  Future<Map<String, dynamic>> invokeReportGenerator({required String petId});

  Future<List<AiHealthScanModel>> getHealthScans(String userId);
}

/// Remote AI datasource.
///
/// SECURITY: All AI inference MUST flow through authenticated Supabase Edge
/// Functions (`ai-assistant`, `ai-symptom-scan`, `ai-report-generator`).
/// The Gemini API key lives exclusively in Edge Function secrets on the server
/// and is never bundled in or sent by the client.
class AiRemoteDataSourceImpl implements AiRemoteDataSource {
  AiRemoteDataSourceImpl(this._client, {AppLogger? logger})
    : _logger = logger ?? AppLogger(isDebuggable: false);

  final SupabaseClient _client;
  final AppLogger _logger;

  static const Set<String> _validUrgencies = {'ROUTINE', 'URGENT', 'EMERGENCY'};

  static int _httpStatusFromPostgrest(String? code) => switch (code) {
    'PGRST116' => 404,
    '42501' => 403,
    '23505' => 409,
    '22P02' || '23502' || '23503' || '23514' => 400,
    _ => 500,
  };

  @override
  Future<List<AiConversationModel>> getConversations(String userId) async {
    try {
      final response = await _client
          .from('ai_conversations')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      return (response as List)
          .map(
            (json) =>
                AiConversationModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: _httpStatusFromPostgrest(e.code),
      );
    } catch (e) {
      throw ServerException('Failed to fetch AI conversations: $e');
    }
  }

  @override
  Future<AiConversationModel> createConversation({
    required String userId,
    String? petId,
    required String title,
  }) async {
    try {
      final response = await _client
          .from('ai_conversations')
          .insert({'user_id': userId, 'pet_id': petId, 'title': title})
          .select()
          .single();

      return AiConversationModel.fromJson(response);
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: _httpStatusFromPostgrest(e.code),
      );
    } catch (e) {
      throw ServerException('Failed to create AI conversation: $e');
    }
  }

  @override
  Future<List<AiChatMessageModel>> getMessages(String conversationId) async {
    try {
      final response = await _client
          .from('ai_chat_messages')
          .select()
          .eq('conversation_id', conversationId)
          .order('created_at', ascending: true);

      return (response as List)
          .map(
            (json) => AiChatMessageModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: _httpStatusFromPostgrest(e.code),
      );
    } catch (e) {
      throw ServerException('Failed to fetch AI messages: $e');
    }
  }

  @override
  Future<AiChatMessageModel> invokeAiAssistant({
    required String conversationId,
    required String prompt,
    String? petId,
    String? ragContext,
    String? preferredModel,
    List<Map<String, dynamic>>? history,
  }) async {
    try {
      // 1. Persist user message (log errors instead of silently discarding)
      try {
        await _client.from('ai_chat_messages').insert({
          'conversation_id': conversationId,
          'sender_role': 'user',
          'message_text': prompt,
        });
      } catch (e, stack) {
        _logger.warning('Failed to persist user AI message: $e');
        _logger.trace(stack.toString());
      }

      // 2. Invoke authenticated Edge Function (no client API key sent)
      final res = await _client.functions
          .invoke(
            'ai-assistant',
            body: {
              'conversation_id': conversationId,
              'prompt': prompt,
              if (petId != null && petId.isNotEmpty) 'pet_id': petId,
              if (ragContext != null && ragContext.trim().isNotEmpty)
                'rag_context': ragContext,
              if (preferredModel != null && preferredModel.isNotEmpty)
                'model': preferredModel,
              if (history != null && history.isNotEmpty) 'history': history,
            },
          )
          .timeout(const Duration(seconds: 25));

      final responseData = res.data is Map<String, dynamic>
          ? res.data as Map<String, dynamic>
          : <String, dynamic>{};

      if (res.status >= 400) {
        final serverError =
            responseData['error']?.toString() ?? 'AI service unavailable';
        throw ServerException(serverError, statusCode: res.status);
      }

      final edgeReply = (responseData['reply'] as String?)?.trim() ?? '';
      if (edgeReply.isEmpty) {
        throw const ServerException(
          'AI assistant returned an empty response. Please try again.',
          statusCode: 502,
        );
      }

      final responseMetadata = <String, dynamic>{
        'source': responseData['source'] ?? 'supabase-edge-ai-assistant',
        if (responseData['model'] != null) 'model': responseData['model'],
        if (responseData['latency_ms'] != null)
          'latency_ms': responseData['latency_ms'],
        if (responseData['degraded'] == true) 'degraded': true,
      };

      // 3. Persist assistant message and prefer the DB-assigned record/ID
      try {
        final saved = await _client
            .from('ai_chat_messages')
            .insert({
              'conversation_id': conversationId,
              'sender_role': 'assistant',
              'message_text': edgeReply,
              'metadata': responseMetadata,
            })
            .select()
            .single();

        return AiChatMessageModel.fromJson(saved);
      } catch (e) {
        _logger.warning('Failed to persist assistant AI message: $e');
        return AiChatMessageModel(
          id: 'unsaved-${DateTime.now().millisecondsSinceEpoch}',
          conversationId: conversationId,
          senderRole: 'assistant',
          messageText: edgeReply,
          metadata: {...responseMetadata, 'persisted': false},
          createdAt: DateTime.now(),
        );
      }
    } on AppException {
      rethrow;
    } on TimeoutException {
      throw const RequestTimeoutException(
        'AI assistant timed out. Please check your connection and try again.',
      );
    } on FunctionException catch (e) {
      throw ServerException(
        e.details?.toString() ?? e.reasonPhrase ?? 'AI assistant error',
        statusCode: e.status,
      );
    } catch (e) {
      throw ServerException('Failed to process AI assistant request: $e');
    }
  }

  @override
  Future<AiHealthScanModel> invokeSymptomScan({
    required String userId,
    String? petId,
    required String symptomDescription,
    String? imageUrl,
    String? imageBase64,
    String? preferredModel,
  }) async {
    try {
      final res = await _client.functions
          .invoke(
            'ai-symptom-scan',
            body: {
              'symptom_description': symptomDescription,
              if (imageUrl != null && imageUrl.isNotEmpty)
                'image_url': imageUrl,
              if (imageBase64 != null && imageBase64.isNotEmpty)
                'image_base64': imageBase64,
              if (petId != null && petId.isNotEmpty) 'pet_id': petId,
              if (preferredModel != null && preferredModel.isNotEmpty)
                'model': preferredModel,
            },
          )
          .timeout(const Duration(seconds: 30));

      final data = res.data is Map<String, dynamic>
          ? res.data as Map<String, dynamic>
          : <String, dynamic>{};

      if (res.status >= 400 || data['degraded'] == true) {
        final message =
            data['error']?.toString() ??
            'AI symptom scan is temporarily unavailable. For urgent or severe '
                'symptoms, contact a licensed veterinarian immediately.';
        throw ServerException(message, statusCode: res.status);
      }

      final summary = (data['analysis_summary'] as String?)?.trim() ?? '';
      if (summary.isEmpty) {
        throw const ServerException(
          'Symptom scan could not produce an assessment. Please retry or '
          'consult a veterinarian.',
          statusCode: 502,
        );
      }

      final rawUrgency =
          (data['urgency_level'] as String?)?.trim().toUpperCase() ?? '';
      // Default conservatively to URGENT if the server returns an unknown level.
      final urgency = _validUrgencies.contains(rawUrgency)
          ? rawUrgency
          : 'URGENT';

      final recs = (data['recommendations'] as List<dynamic>?) ?? const [];
      final recommendations = recs
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();

      try {
        final record = await _client
            .from('ai_health_scans')
            .insert({
              'user_id': userId,
              'pet_id': petId,
              'image_url': imageUrl,
              'symptom_description': symptomDescription,
              'analysis_summary': summary,
              'urgency_level': urgency,
              'recommendations': recommendations,
            })
            .select()
            .single();

        return AiHealthScanModel.fromJson(record);
      } catch (e) {
        _logger.warning('Failed to save AI health scan record: $e');
        return AiHealthScanModel(
          id: 'unsaved-${DateTime.now().millisecondsSinceEpoch}',
          userId: userId,
          petId: petId,
          imageUrl: imageUrl,
          symptomDescription: symptomDescription,
          analysisSummary: summary,
          urgencyLevel: urgency,
          recommendations: recommendations,
          createdAt: DateTime.now(),
        );
      }
    } on AppException {
      rethrow;
    } on TimeoutException {
      throw const RequestTimeoutException(
        'Symptom scan timed out. Please retry or seek veterinary care if '
        'your pet shows acute distress.',
      );
    } on FunctionException catch (e) {
      throw ServerException(
        e.details?.toString() ?? e.reasonPhrase ?? 'Symptom scan unavailable',
        statusCode: e.status,
      );
    } catch (e) {
      throw ServerException('Failed to analyze symptoms via AI: $e');
    }
  }

  @override
  Future<Map<String, dynamic>> invokeReportGenerator({
    required String petId,
  }) async {
    try {
      final res = await _client.functions
          .invoke('ai-report-generator', body: {'pet_id': petId})
          .timeout(const Duration(seconds: 25));

      final data = res.data is Map<String, dynamic>
          ? res.data as Map<String, dynamic>
          : <String, dynamic>{};

      if (res.status >= 400 || data['degraded'] == true) {
        throw ServerException(
          data['error']?.toString() ??
              'AI health report service is temporarily unavailable.',
          statusCode: res.status,
        );
      }

      if (data.isEmpty || data['key_insights'] == null) {
        throw const ServerException(
          'Health report generation returned incomplete data. Please try again.',
          statusCode: 502,
        );
      }

      return data;
    } on AppException {
      rethrow;
    } on TimeoutException {
      throw const RequestTimeoutException(
        'AI report generation timed out. Please try again.',
      );
    } on FunctionException catch (e) {
      throw ServerException(
        e.details?.toString() ??
            e.reasonPhrase ??
            'Report generation unavailable',
        statusCode: e.status,
      );
    } catch (e) {
      throw ServerException('Failed to generate AI health report: $e');
    }
  }

  @override
  Future<List<AiHealthScanModel>> getHealthScans(String userId) async {
    try {
      final response = await _client
          .from('ai_health_scans')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      return (response as List)
          .map(
            (json) => AiHealthScanModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: _httpStatusFromPostgrest(e.code),
      );
    } catch (e) {
      throw ServerException('Failed to fetch AI health scans: $e');
    }
  }
}
