import 'package:ai_chatbot_app/core/errors/ai_service_exception.dart';
import 'package:ai_chatbot_app/models/ai_config.dart';
import 'package:ai_chatbot_app/models/chat_message.dart';
import 'package:ai_chatbot_app/models/conversation.dart';
import 'package:ai_chatbot_app/providers/chat_provider.dart';
import 'package:ai_chatbot_app/services/ai_api_service.dart';
import 'package:ai_chatbot_app/services/database_helper.dart';
import 'package:flutter_test/flutter_test.dart';

class InMemoryChatStorage implements ChatStorage {
  final Map<String, Conversation> _conversations = {};
  final Map<String, ChatMessage> _messages = {};
  final Map<String, String> _settings = {};

  @override
  Future<void> clearAllConversations() async {
    _conversations.clear();
    _messages.clear();
  }

  @override
  Future<void> deleteConversation(String conversationId) async {
    _conversations.remove(conversationId);
    _messages.removeWhere((_, m) => m.conversationId == conversationId);
  }

  @override
  Future<void> deleteMessage(String messageId) async {
    _messages.remove(messageId);
  }

  @override
  Future<List<Conversation>> getConversations({String? searchQuery}) async {
    final query = (searchQuery ?? '').trim().toLowerCase();
    final list = _conversations.values.map((c) {
      final convMessages = _messages.values
          .where((m) => m.conversationId == c.id)
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final preview = convMessages.isNotEmpty ? convMessages.first.content : '';
      return c.copyWith(lastMessagePreview: preview);
    }).where((c) {
      if (query.isEmpty) return true;
      final titleMatch = c.title.toLowerCase().contains(query);
      final messageMatch = _messages.values.any(
        (m) =>
            m.conversationId == c.id && m.content.toLowerCase().contains(query),
      );
      return titleMatch || messageMatch;
    }).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  @override
  Future<List<ChatMessage>> getMessages(String conversationId) async {
    final list = _messages.values
        .where((m) => m.conversationId == conversationId)
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  @override
  Future<void> insertMessage(ChatMessage message) async {
    _messages[message.id] = message;
    final conv = _conversations[message.conversationId];
    if (conv != null) {
      _conversations[conv.id] = conv.copyWith(updatedAt: message.createdAt);
    }
  }

  @override
  Future<Map<String, String>> loadSettings() async => Map.of(_settings);

  @override
  Future<void> saveSettings(Map<String, String> settings) async {
    _settings.addAll(settings);
  }

  @override
  Future<void> updateConversationTitle(
    String conversationId,
    String title,
    DateTime updatedAt,
  ) async {
    final existing = _conversations[conversationId];
    if (existing != null) {
      _conversations[conversationId] = existing.copyWith(
        title: title,
        updatedAt: updatedAt,
      );
    }
  }

  @override
  Future<void> updateMessage(ChatMessage message) async {
    _messages[message.id] = message;
  }

  @override
  Future<void> upsertConversation(Conversation conversation) async {
    _conversations[conversation.id] = conversation;
  }
}

class FakeAiApiClient implements AiApiClient {
  bool shouldFail = false;
  String nextReply = 'AI response';

  @override
  Future<String> sendMessage({
    required AiConfig config,
    required List<ChatMessage> history,
    required String userPrompt,
  }) async {
    if (shouldFail) {
      throw const AiServiceException(
        type: AiErrorType.network,
        userMessage: 'Simulated network failure',
      );
    }
    return nextReply;
  }

  @override
  Future<void> testConnection(AiConfig config) async {
    if (shouldFail) {
      throw const AiServiceException(
        type: AiErrorType.unauthorized,
        userMessage: 'Invalid key',
      );
    }
  }
}

void main() {
  group('ChatProvider', () {
    late InMemoryChatStorage storage;
    late FakeAiApiClient apiClient;
    late ChatProvider provider;
    const config = AiConfig(apiKey: 'demo-key');

    setUp(() {
      storage = InMemoryChatStorage();
      apiClient = FakeAiApiClient();
      provider = ChatProvider(storage: storage, apiClient: apiClient);
    });

    test('creates conversation and persists user + assistant messages',
        () async {
      await provider.initialize();
      expect(provider.conversations, isEmpty);

      apiClient.nextReply = 'Flutter is a cross-platform UI toolkit.';
      await provider.sendMessage('What is Flutter?', config);

      expect(provider.conversations.length, 1);
      expect(provider.activeConversation?.title, 'What is Flutter?');
      expect(provider.messages.length, 2);
      expect(provider.messages[0].isUser, isTrue);
      expect(provider.messages[1].isAssistant, isTrue);
      expect(
        provider.messages[1].content,
        'Flutter is a cross-platform UI toolkit.',
      );
      expect(provider.errorMessage, isNull);
    });

    test('marks user message as error on failure and succeeds on retry',
        () async {
      await provider.initialize();

      apiClient.shouldFail = true;
      await provider.sendMessage('Hello AI', config);

      expect(provider.messages.length, 1);
      expect(provider.messages.first.hasError, isTrue);
      expect(provider.errorMessage, 'Simulated network failure');

      apiClient.shouldFail = false;
      apiClient.nextReply = 'Recovered!';
      await provider.retryMessage(provider.messages.first.id, config);

      expect(provider.messages.length, 2);
      expect(provider.messages.first.hasError, isFalse);
      expect(provider.messages.last.content, 'Recovered!');
      expect(provider.errorMessage, isNull);
    });

    test('renames, searches, and deletes conversations', () async {
      await provider.initialize();
      await provider.sendMessage('Dart isolates guide', config);
      final id = provider.activeConversationId!;

      await provider.renameConversation(id, 'Concurrency Notes');
      expect(provider.activeConversation?.title, 'Concurrency Notes');

      await provider.searchConversations('Concurrency');
      expect(provider.conversations.length, 1);

      await provider.searchConversations('nonexistent');
      expect(provider.conversations, isEmpty);

      await provider.searchConversations('');
      await provider.deleteConversation(id);
      expect(provider.conversations, isEmpty);
      expect(provider.activeConversationId, isNull);
    });
  });
}
