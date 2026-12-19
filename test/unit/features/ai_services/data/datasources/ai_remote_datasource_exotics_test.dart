import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:petconnect_ai/core/error/exceptions.dart';
import 'package:petconnect_ai/features/ai_services/data/datasources/ai_remote_datasource.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockFunctionsClient extends Mock implements FunctionsClient {}

void main() {
  group('AI Remote Data Source - Exotic & Specialized Edge Contract Tests', () {
    late _MockSupabaseClient client;
    late _MockFunctionsClient functions;
    late AiRemoteDataSourceImpl dataSource;

    setUp(() {
      client = _MockSupabaseClient();
      functions = _MockFunctionsClient();
      when(() => client.functions).thenReturn(functions);
      dataSource = AiRemoteDataSourceImpl(client);
    });

    final cases = <String, String>{
      '1. Avian Teflon / PTFE toxic fume query forwards to server Edge Function':
          'Can I use a Teflon non-stick pan around my parrot?',
      '2. Rabbit GI stasis query forwards to server Edge Function':
          'My bunny has stopped eating and has had no poop for 14 hours, is it GI stasis?',
      '3. Small pet general care forwards to server Edge Function':
          'What should I feed my pet bunny rabbit and guinea pig?',
      '4. Reptile UVB lighting query forwards to server Edge Function':
          'What UVB lighting and calcium do I need for a bearded dragon lizard?',
      '5. Equine colic emergency query forwards to server Edge Function':
          'My horse is pawing at the ground and rolling repeatedly with colic signs',
      '6. Unit conversion query forwards to server Edge Function':
          'Convert 15 kg to lbs',
    };

    for (final entry in cases.entries) {
      test(entry.key, () async {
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
            status: 200,
            data: {
              'reply': 'Server veterinary guidance response.',
              'source': 'supabase-edge-ai-assistant',
            },
          );
        });

        final msg = await dataSource.invokeAiAssistant(
          conversationId: 'test-conv',
          prompt: entry.value,
        );

        expect(msg.messageText, equals('Server veterinary guidance response.'));
        expect(capturedBody?['prompt'], equals(entry.value));
        expect(capturedBody?.containsKey('gemini_api_key'), isFalse);
      });
    }

    test('Fails honestly with ServerException when Edge Function is unreachable', () async {
      when(
        () => functions.invoke(
          'ai-assistant',
          body: any(named: 'body'),
        ),
      ).thenThrow(Exception('Network offline'));

      await expectLater(
        () => dataSource.invokeAiAssistant(
          conversationId: 'test-conv-err',
          prompt: 'Emergency triage question',
        ),
        throwsA(isA<ServerException>()),
      );
    });
  });
}
