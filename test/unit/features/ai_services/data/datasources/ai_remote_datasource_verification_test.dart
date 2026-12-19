import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:petconnect_ai/core/error/exceptions.dart';
import 'package:petconnect_ai/features/ai_services/data/datasources/ai_remote_datasource.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockFunctionsClient extends Mock implements FunctionsClient {}

void main() {
  group('AiRemoteDataSourceImpl Security & Edge Contract Tests', () {
    late _MockSupabaseClient client;
    late _MockFunctionsClient functions;
    late AiRemoteDataSourceImpl dataSource;

    setUp(() {
      client = _MockSupabaseClient();
      functions = _MockFunctionsClient();
      when(() => client.functions).thenReturn(functions);
      dataSource = AiRemoteDataSourceImpl(client);
    });

    test('invokeAiAssistant never sends a client-side gemini_api_key', () async {
      Map<String, dynamic>? capturedBody;
      when(
        () => functions.invoke(
          'ai-assistant',
          body: any(named: 'body'),
        ),
      ).thenAnswer((invocation) async {
        capturedBody =
            invocation.namedArguments[#body] as Map<String, dynamic>?;
        return const FunctionResponse(
          status: 503,
          data: {'degraded': true, 'error': 'AI temporarily unavailable'},
        );
      });

      await expectLater(
        () => dataSource.invokeAiAssistant(
          conversationId: 'conv-1',
          prompt: 'Hello',
        ),
        throwsA(isA<ServerException>()),
      );

      expect(capturedBody, isNotNull);
      expect(capturedBody!.containsKey('gemini_api_key'), isFalse);
    });

    test(
      'invokeSymptomScan fails honestly instead of returning fake clinical stability',
      () async {
        when(
          () => functions.invoke(
            'ai-symptom-scan',
            body: any(named: 'body'),
          ),
        ).thenAnswer(
          (_) async => const FunctionResponse(
            status: 503,
            data: {'degraded': true, 'error': 'Service unavailable'},
          ),
        );

        await expectLater(
          () => dataSource.invokeSymptomScan(
            userId: 'user-1',
            symptomDescription: 'Vomiting twice',
          ),
          throwsA(isA<ServerException>()),
        );
      },
    );

    test(
      'invokeReportGenerator never fabricates a hardcoded health score on failure',
      () async {
        when(
          () => functions.invoke(
            'ai-report-generator',
            body: any(named: 'body'),
          ),
        ).thenAnswer(
          (_) async => const FunctionResponse(
            status: 200,
            data: <String, dynamic>{},
          ),
        );

        await expectLater(
          () => dataSource.invokeReportGenerator(petId: 'pet-1'),
          throwsA(isA<ServerException>()),
        );
      },
    );
  });
}
