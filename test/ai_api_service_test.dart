import 'dart:convert';

import 'package:ai_chatbot_app/core/errors/ai_service_exception.dart';
import 'package:ai_chatbot_app/models/ai_config.dart';
import 'package:ai_chatbot_app/models/chat_message.dart';
import 'package:ai_chatbot_app/services/ai_api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('AiApiService', () {
    test('throws missingApiKey when key is empty on cloud endpoint', () async {
      final service = AiApiService(
        client: MockClient((_) async => http.Response('{}', 200)),
      );

      await expectLater(
        () => service.sendMessage(
          config: const AiConfig(apiKey: ''),
          history: const [],
          userPrompt: 'Hello',
        ),
        throwsA(
          isA<AiServiceException>().having(
            (e) => e.type,
            'type',
            AiErrorType.missingApiKey,
          ),
        ),
      );
    });

    test('parses Gemini REST API response and sends history', () async {
      late Map<String, dynamic> capturedBody;
      late Map<String, String> capturedHeaders;

      final service = AiApiService(
        client: MockClient((request) async {
          capturedHeaders = request.headers;
          capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': 'Hello from Gemini!'},
                    ],
                  },
                },
              ],
            }),
            200,
          );
        }),
      );

      final reply = await service.sendMessage(
        config: const AiConfig(
          providerType: AiProviderType.gemini,
          apiKey: 'test-gemini-key',
          model: 'gemini-2.5-flash',
        ),
        history: [
          ChatMessage(
            id: '1',
            conversationId: 'c1',
            role: MessageRole.user,
            content: 'Hi',
            createdAt: DateTime(2026),
          ),
          ChatMessage(
            id: '2',
            conversationId: 'c1',
            role: MessageRole.assistant,
            content: 'Hello!',
            createdAt: DateTime(2026),
          ),
        ],
        userPrompt: 'How are you?',
      );

      expect(reply, 'Hello from Gemini!');
      expect(capturedHeaders['x-goog-api-key'], 'test-gemini-key');
      final contents = capturedBody['contents'] as List<dynamic>;
      expect(contents.length, 3);
      expect(contents[1]['role'], 'model');
      expect(contents[2]['role'], 'user');
    });

    test('parses OpenAI-compatible REST API response', () async {
      late Uri capturedUri;
      late Map<String, String> capturedHeaders;

      final service = AiApiService(
        client: MockClient((request) async {
          capturedUri = request.url;
          capturedHeaders = request.headers;
          return http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {
                    'role': 'assistant',
                    'content': 'Hello from OpenAI!',
                  },
                },
              ],
            }),
            200,
          );
        }),
      );

      final reply = await service.sendMessage(
        config: const AiConfig(
          providerType: AiProviderType.openAiCompatible,
          apiKey: 'sk-test',
          model: 'gpt-4o-mini',
        ),
        history: const [],
        userPrompt: 'Ping',
      );

      expect(reply, 'Hello from OpenAI!');
      expect(capturedUri.toString(), 'https://api.openai.com/v1/chat/completions');
      expect(capturedHeaders['Authorization'], 'Bearer sk-test');
    });

    test('maps HTTP 401 to unauthorized exception', () async {
      final service = AiApiService(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'error': {'message': 'Invalid API key'},
            }),
            401,
          ),
        ),
      );

      await expectLater(
        () => service.sendMessage(
          config: const AiConfig(apiKey: 'bad-key'),
          history: const [],
          userPrompt: 'Hi',
        ),
        throwsA(
          isA<AiServiceException>()
              .having((e) => e.type, 'type', AiErrorType.unauthorized)
              .having((e) => e.statusCode, 'statusCode', 401),
        ),
      );
    });

    test('maps HTTP 429 to rateLimited exception', () async {
      final service = AiApiService(
        client: MockClient(
          (_) async => http.Response('{"error":{"message":"Quota exceeded"}}', 429),
        ),
      );

      await expectLater(
        () => service.sendMessage(
          config: const AiConfig(apiKey: 'valid-key'),
          history: const [],
          userPrompt: 'Hi',
        ),
        throwsA(
          isA<AiServiceException>().having(
            (e) => e.type,
            'type',
            AiErrorType.rateLimited,
          ),
        ),
      );
    });
  });
}
