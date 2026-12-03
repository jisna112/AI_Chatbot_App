import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../core/errors/ai_service_exception.dart';
import '../models/ai_config.dart';
import '../models/chat_message.dart';
import '../models/conversation.dart';
import '../services/ai_api_service.dart';
import '../services/database_helper.dart';

class ChatProvider extends ChangeNotifier {
  ChatProvider({
    required ChatStorage storage,
    required AiApiClient apiClient,
  })  : _storage = storage,
        _apiClient = apiClient;

  final ChatStorage _storage;
  final AiApiClient _apiClient;
  final Uuid _uuid = const Uuid();

  List<Conversation> _conversations = [];
  List<ChatMessage> _messages = [];
  String? _activeConversationId;
  bool _isInitializing = true;
  bool _isLoadingMessages = false;
  bool _isSending = false;
  String? _errorMessage;
  bool _isApiKeyError = false;
  String _searchQuery = '';

  List<Conversation> get conversations => List.unmodifiable(_conversations);
  List<ChatMessage> get messages => List.unmodifiable(_messages);
  String? get activeConversationId => _activeConversationId;
  bool get isInitializing => _isInitializing;
  bool get isLoadingMessages => _isLoadingMessages;
  bool get isSending => _isSending;
  String? get errorMessage => _errorMessage;
  bool get isApiKeyError => _isApiKeyError;
  String get searchQuery => _searchQuery;

  Conversation? get activeConversation {
    if (_activeConversationId == null) return null;
    for (final conversation in _conversations) {
      if (conversation.id == _activeConversationId) {
        return conversation;
      }
    }
    return null;
  }

  Future<void> initialize() async {
    _isInitializing = true;
    notifyListeners();

    try {
      _conversations = await _storage.getConversations();
      if (_conversations.isNotEmpty) {
        _activeConversationId = _conversations.first.id;
        _messages = await _storage.getMessages(_activeConversationId!);
      } else {
        _activeConversationId = null;
        _messages = [];
      }
      _errorMessage = null;
      _isApiKeyError = false;
    } catch (e) {
      _errorMessage = 'Failed to load chat history from local storage.';
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  Future<void> searchConversations(String query) async {
    _searchQuery = query;
    try {
      _conversations = await _storage.getConversations(searchQuery: query);
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Could not search conversations.';
      notifyListeners();
    }
  }

  void startNewChat() {
    if (_isSending) return;
    _activeConversationId = null;
    _messages = [];
    _errorMessage = null;
    _isApiKeyError = false;
    notifyListeners();
  }

  Future<void> selectConversation(String conversationId) async {
    if (_isSending || conversationId == _activeConversationId) return;

    _activeConversationId = conversationId;
    _isLoadingMessages = true;
    _errorMessage = null;
    _isApiKeyError = false;
    notifyListeners();

    try {
      _messages = await _storage.getMessages(conversationId);
    } catch (e) {
      _errorMessage = 'Failed to load messages for this conversation.';
      _messages = [];
    } finally {
      _isLoadingMessages = false;
      notifyListeners();
    }
  }

  Future<void> renameConversation(String conversationId, String newTitle) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;

    final now = DateTime.now();
    await _storage.updateConversationTitle(conversationId, trimmed, now);
    await _refreshConversations();
  }

  Future<void> deleteConversation(String conversationId) async {
    await _storage.deleteConversation(conversationId);
    if (_activeConversationId == conversationId) {
      _activeConversationId = null;
      _messages = [];
    }
    await _refreshConversations();
    if (_activeConversationId == null && _conversations.isNotEmpty) {
      await selectConversation(_conversations.first.id);
    }
  }

  Future<void> clearAllHistory() async {
    if (_isSending) return;
    await _storage.clearAllConversations();
    _conversations = [];
    _messages = [];
    _activeConversationId = null;
    _errorMessage = null;
    _isApiKeyError = false;
    notifyListeners();
  }

  Future<void> sendMessage(String rawText, AiConfig config) async {
    final text = rawText.trim();
    if (text.isEmpty || _isSending) return;

    _errorMessage = null;
    _isApiKeyError = false;

    final now = DateTime.now();
    String conversationId = _activeConversationId ?? '';

    if (conversationId.isEmpty) {
      conversationId = _uuid.v4();
      final newConversation = Conversation(
        id: conversationId,
        title: _generateTitle(text),
        createdAt: now,
        updatedAt: now,
        lastMessagePreview: text,
      );
      await _storage.upsertConversation(newConversation);
      _activeConversationId = conversationId;
    }

    final priorHistory = List<ChatMessage>.from(_messages);

    final userMessage = ChatMessage(
      id: _uuid.v4(),
      conversationId: conversationId,
      role: MessageRole.user,
      content: text,
      createdAt: now,
      status: MessageStatus.sent,
    );

    _messages = [..._messages, userMessage];
    await _storage.insertMessage(userMessage);
    await _refreshConversations(notify: false);

    _isSending = true;
    notifyListeners();

    await _requestAssistantReply(
      conversationId: conversationId,
      userMessage: userMessage,
      historyBeforeMessage: priorHistory,
      config: config,
    );
  }

  Future<void> retryMessage(String failedMessageId, AiConfig config) async {
    if (_isSending) return;

    final index = _messages.indexWhere((m) => m.id == failedMessageId);
    if (index == -1) return;

    final target = _messages[index];
    if (!target.isUser) return;

    final clearedUserMessage = target.copyWith(
      status: MessageStatus.sent,
      clearError: true,
    );

    _messages = [
      ..._messages.sublist(0, index),
      clearedUserMessage,
      ..._messages.sublist(index + 1),
    ];
    await _storage.updateMessage(clearedUserMessage);

    final historyBeforeMessage = _messages.sublist(0, index);

    _errorMessage = null;
    _isApiKeyError = false;
    _isSending = true;
    notifyListeners();

    await _requestAssistantReply(
      conversationId: target.conversationId,
      userMessage: clearedUserMessage,
      historyBeforeMessage: historyBeforeMessage,
      config: config,
    );
  }

  Future<void> _requestAssistantReply({
    required String conversationId,
    required ChatMessage userMessage,
    required List<ChatMessage> historyBeforeMessage,
    required AiConfig config,
  }) async {
    try {
      final replyText = await _apiClient.sendMessage(
        config: config,
        history: historyBeforeMessage,
        userPrompt: userMessage.content,
      );

      final assistantMessage = ChatMessage(
        id: _uuid.v4(),
        conversationId: conversationId,
        role: MessageRole.assistant,
        content: replyText,
        createdAt: DateTime.now(),
        status: MessageStatus.sent,
      );

      _messages = [..._messages, assistantMessage];
      await _storage.insertMessage(assistantMessage);
      await _refreshConversations(notify: false);
    } on AiServiceException catch (e) {
      await _markUserMessageError(userMessage, e.userMessage);
      _errorMessage = e.userMessage;
      _isApiKeyError = e.type == AiErrorType.missingApiKey ||
          e.type == AiErrorType.unauthorized;
    } catch (e) {
      const fallback = 'Something went wrong while generating a response.';
      await _markUserMessageError(userMessage, fallback);
      _errorMessage = fallback;
      _isApiKeyError = false;
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }

  Future<void> _markUserMessageError(
    ChatMessage userMessage,
    String errorText,
  ) async {
    final errored = userMessage.copyWith(
      status: MessageStatus.error,
      errorMessage: errorText,
    );
    _messages = [
      for (final msg in _messages) msg.id == userMessage.id ? errored : msg,
    ];
    await _storage.updateMessage(errored);
  }

  Future<void> deleteMessage(String messageId) async {
    await _storage.deleteMessage(messageId);
    _messages = _messages.where((m) => m.id != messageId).toList();
    await _refreshConversations();
  }

  void dismissError() {
    _errorMessage = null;
    _isApiKeyError = false;
    notifyListeners();
  }

  Future<void> _refreshConversations({bool notify = true}) async {
    _conversations = await _storage.getConversations(searchQuery: _searchQuery);
    if (notify) {
      notifyListeners();
    }
  }

  String _generateTitle(String prompt) {
    final singleLine = prompt.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (singleLine.length <= 42) return singleLine;
    return '${singleLine.substring(0, 39)}...';
  }
}
