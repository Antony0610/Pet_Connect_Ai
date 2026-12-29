import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:petconnect_ai/features/ai_services/data/datasources/ai_remote_datasource.dart';
import 'package:petconnect_ai/features/ai_services/data/models/ai_chat_message_model.dart';
import 'package:petconnect_ai/features/ai_services/data/repositories/ai_repository_impl.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/ai_assistant_chat_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockAiRemoteDataSource extends Mock implements AiRemoteDataSource {}

class _MockSupabaseClient extends Mock implements SupabaseClient {}

void main() {
  group('buildAiConversationHistory', () {
    test('maps user/model roles, filters errors/empty/streaming, caps at 15', () {
      final turns = <({bool isUser, String text, bool isError, bool isStreaming})>[
        (isUser: true, text: '   ', isError: false, isStreaming: false),
        (isUser: false, text: 'Failed', isError: true, isStreaming: false),
        (isUser: false, text: 'Partial', isError: false, isStreaming: true),
        for (var i = 0; i < 18; i++)
          (
            isUser: i.isEven,
            text: i == 17 ? 'A' * 2500 : 'Turn $i',
            isError: false,
            isStreaming: false,
          ),
      ];

      final history = buildAiConversationHistory(turns, maxTurns: 15);
      final firstParts = history.first['parts'] as List<Map<String, String>>;
      final lastParts = history.last['parts'] as List<Map<String, String>>;
      expect(history.length, 15);
      expect(history.first['role'], 'model');
      expect(firstParts.first['text'], 'Turn 3');
      expect(history.last['role'], 'model');
      expect((lastParts.first['text'] ?? '').length, 2000);
    });
  });

  group('AiRepositoryImpl.sendChatMessage history forwarding', () {
    test('forwards multi-turn history to invokeAiAssistant', () async {
      final remote = _MockAiRemoteDataSource();
      final client = _MockSupabaseClient();
      final repo = AiRepositoryImpl(remote, client);

      const history = <Map<String, dynamic>>[
        {
          'role': 'user',
          'parts': [
            {'text': 'My dog weighs 12 kg.'},
          ],
        },
        {
          'role': 'model',
          'parts': [
            {'text': 'Got it, 12 kg noted!'},
          ],
        },
      ];

      final expected = AiChatMessageModel(
        id: 'msg-1',
        conversationId: 'conv-1',
        senderRole: 'assistant',
        messageText: 'RER is ~451 kcal/day.',
        createdAt: DateTime(2026, 12, 29),
      );

      when(
        () => remote.invokeAiAssistant(
          conversationId: 'conv-1',
          prompt: 'Calculate his RER.',
          petId: 'pet-1',
          ragContext: null,
          preferredModel: null,
          history: history,
        ),
      ).thenAnswer((_) async => expected);

      final result = await repo.sendChatMessage(
        conversationId: 'conv-1',
        prompt: 'Calculate his RER.',
        petId: 'pet-1',
        history: history,
      );

      expect(result.isRight(), isTrue);
      verify(
        () => remote.invokeAiAssistant(
          conversationId: 'conv-1',
          prompt: 'Calculate his RER.',
          petId: 'pet-1',
          ragContext: null,
          preferredModel: null,
          history: history,
        ),
      ).called(1);
    });
  });

  group('computeStreamEndOffsets newline preservation', () {
    test('preserves every newline, heading, bullet, table, and code fence', () {
      const markdown = '### Toxic Foods\n\n'
          '* **Grapes:** kidney failure\n'
          '* **Onions:** anemia\n\n'
          '| Food | Safe? |\n'
          '| --- | --- |\n'
          '| Carrots | Yes |\n\n'
          '```dart\nfinal x = 2 * 3 * 4;\n```';

      final offsets = computeStreamEndOffsets(markdown, wordsPerBatch: 3);
      expect(offsets, isNotEmpty);
      expect(offsets.last, markdown.length);
      expect(markdown.substring(0, offsets.last), markdown);

      // Every intermediate slice stays a strict verbatim prefix of markdown.
      for (var i = 0; i < offsets.length; i++) {
        if (i > 0) {
          expect(offsets[i], greaterThan(offsets[i - 1]));
        }
        final slice = markdown.substring(0, offsets[i]);
        expect(markdown.startsWith(slice), isTrue);
      }

      // Line count after final slice matches original verbatim.
      expect(
        markdown.substring(0, offsets.last).split('\n').length,
        markdown.split('\n').length,
      );
    });

    test('handles empty text and single word safely', () {
      expect(computeStreamEndOffsets(''), isEmpty);
      expect(computeStreamEndOffsets('Hello'), [5]);
    });
  });

  group('AiChatContextMode enum', () {
    test('exposes general, allPets, and singlePet modes', () {
      expect(
        AiChatContextMode.values,
        [
          AiChatContextMode.general,
          AiChatContextMode.allPets,
          AiChatContextMode.singlePet,
        ],
      );
    });
  });
}
