import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/constants/app_constants.dart';
import '../core/errors/ai_service_exception.dart';
import '../models/ai_config.dart';
import '../models/chat_message.dart';

abstract class AiApiClient {
  Future<String> sendMessage({
    required AiConfig config,
    required List<ChatMessage> history,
    required String userPrompt,
  });

  Future<void> testConnection(AiConfig config);
}

class AiApiService implements AiApiClient {
  AiApiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  @override
  Future<String> sendMessage({
    required AiConfig config,
    required List<ChatMessage> history,
    required String userPrompt,
  }) async {
    if (!config.isReadyToSend) {
      throw const AiServiceException(
        type: AiErrorType.missingApiKey,
        userMessage:
            'No API key configured. Open Settings to enter your AI API key.',
      );
    }

    final recentHistory = _trimHistory(history);

    return switch (config.providerType) {
      AiProviderType.gemini => _sendGeminiRequest(
          config: config,
          history: recentHistory,
          userPrompt: userPrompt,
        ),
      AiProviderType.openAiCompatible => _sendOpenAiRequest(
          config: config,
          history: recentHistory,
          userPrompt: userPrompt,
        ),
    };
  }

  @override
  Future<void> testConnection(AiConfig config) async {
    await sendMessage(
      config: config,
      history: const [],
      userPrompt: 'Reply with OK.',
    );
  }

  List<ChatMessage> _trimHistory(List<ChatMessage> history) {
    final validMessages = history
        .where((m) => m.status == MessageStatus.sent && m.content.trim().isNotEmpty)
        .toList();
    if (validMessages.length <= AppConstants.maxContextMessages) {
      return validMessages;
    }
    return validMessages.sublist(
      validMessages.length - AppConstants.maxContextMessages,
    );
  }

  Future<String> _sendGeminiRequest({
    required AiConfig config,
    required List<ChatMessage> history,
    required String userPrompt,
  }) async {
    final model = Uri.encodeComponent(config.effectiveModel);
    final uri = Uri.parse('${config.effectiveBaseUrl}/models/$model:generateContent');

    final contents = <Map<String, Object>>[
      for (final msg in history)
        {
          'role': msg.isUser ? 'user' : 'model',
          'parts': [
            {'text': msg.content},
          ],
        },
      {
        'role': 'user',
        'parts': [
          {'text': userPrompt},
        ],
      },
    ];

    final payload = <String, Object>{
      'contents': contents,
      'generationConfig': {
        'temperature': config.temperature,
      },
    };

    if (config.systemPrompt.trim().isNotEmpty) {
      payload['systemInstruction'] = {
        'parts': [
          {'text': config.systemPrompt.trim()},
        ],
      };
    }

    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (config.apiKey.trim().isNotEmpty) 'x-goog-api-key': config.apiKey.trim(),
    };

    final jsonMap = await _postJson(uri: uri, headers: headers, body: payload);

    final promptFeedback = jsonMap['promptFeedback'];
    if (promptFeedback is Map<String, dynamic> &&
        promptFeedback['blockReason'] != null) {
      throw AiServiceException(
        type: AiErrorType.badRequest,
        userMessage:
            'The request was blocked by safety filters (${promptFeedback['blockReason']}).',
      );
    }

    final candidates = jsonMap['candidates'];
    if (candidates is! List || candidates.isEmpty) {
      throw const AiServiceException(
        type: AiErrorType.emptyResponse,
        userMessage: 'The AI returned an empty response. Please try again.',
      );
    }

    final firstCandidate = candidates.first;
    if (firstCandidate is! Map<String, dynamic>) {
      throw const AiServiceException(
        type: AiErrorType.emptyResponse,
        userMessage: 'Unexpected AI response format.',
      );
    }

    final content = firstCandidate['content'];
    if (content is Map<String, dynamic> && content['parts'] is List) {
      final parts = content['parts'] as List;
      final buffer = StringBuffer();
      for (final part in parts) {
        if (part is Map<String, dynamic> && part['text'] is String) {
          buffer.write(part['text'] as String);
        }
      }
      final text = buffer.toString().trim();
      if (text.isNotEmpty) {
        return text;
      }
    }

    final finishReason = firstCandidate['finishReason'];
    if (finishReason == 'SAFETY') {
      throw const AiServiceException(
        type: AiErrorType.badRequest,
        userMessage: 'The response was blocked by safety filters.',
      );
    }

    throw const AiServiceException(
      type: AiErrorType.emptyResponse,
      userMessage: 'The AI returned no text content.',
    );
  }

  Future<String> _sendOpenAiRequest({
    required AiConfig config,
    required List<ChatMessage> history,
    required String userPrompt,
  }) async {
    final uri = Uri.parse('${config.effectiveBaseUrl}/chat/completions');

    final messages = <Map<String, String>>[
      if (config.systemPrompt.trim().isNotEmpty)
        {
          'role': 'system',
          'content': config.systemPrompt.trim(),
        },
      for (final msg in history)
        {
          'role': msg.isUser ? 'user' : 'assistant',
          'content': msg.content,
        },
      {
        'role': 'user',
        'content': userPrompt,
      },
    ];

    final payload = <String, Object>{
      'model': config.effectiveModel,
      'temperature': config.temperature,
      'messages': messages,
    };

    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (config.apiKey.trim().isNotEmpty)
        'Authorization': 'Bearer ${config.apiKey.trim()}',
    };

    final jsonMap = await _postJson(uri: uri, headers: headers, body: payload);

    final choices = jsonMap['choices'];
    if (choices is! List || choices.isEmpty) {
      throw const AiServiceException(
        type: AiErrorType.emptyResponse,
        userMessage: 'The AI returned an empty response. Please try again.',
      );
    }

    final firstChoice = choices.first;
    if (firstChoice is Map<String, dynamic>) {
      final message = firstChoice['message'];
      if (message is Map<String, dynamic>) {
        final content = message['content'];
        if (content is String && content.trim().isNotEmpty) {
          return content.trim();
        }
      }
    }

    throw const AiServiceException(
      type: AiErrorType.emptyResponse,
      userMessage: 'The AI returned no text content.',
    );
  }

  Future<Map<String, dynamic>> _postJson({
    required Uri uri,
    required Map<String, String> headers,
    required Map<String, Object> body,
  }) async {
    final http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(AppConstants.apiTimeout);
    } on TimeoutException {
      throw const AiServiceException(
        type: AiErrorType.timeout,
        userMessage:
            'The request timed out. Check your internet connection and try again.',
      );
    } on SocketException catch (e) {
      throw AiServiceException(
        type: AiErrorType.network,
        userMessage:
            'Network error: unable to reach the AI server. Check your connection.',
        technicalDetails: e.message,
      );
    } on http.ClientException catch (e) {
      throw AiServiceException(
        type: AiErrorType.network,
        userMessage: 'Connection failed while contacting the AI server.',
        technicalDetails: e.message,
      );
    }

    Map<String, dynamic>? decoded;
    try {
      final raw = jsonDecode(response.body);
      if (raw is Map<String, dynamic>) {
        decoded = raw;
      }
    } on FormatException {
      decoded = null;
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (decoded == null) {
        throw AiServiceException(
          type: AiErrorType.server,
          statusCode: response.statusCode,
          userMessage: 'Received an invalid JSON response from the AI server.',
        );
      }
      return decoded;
    }

    final upstreamMessage = _extractErrorMessage(decoded);
    throw _mapHttpError(response.statusCode, upstreamMessage);
  }

  String? _extractErrorMessage(Map<String, dynamic>? body) {
    if (body == null) return null;
    final error = body['error'];
    if (error is Map<String, dynamic> && error['message'] is String) {
      return error['message'] as String;
    }
    if (body['message'] is String) {
      return body['message'] as String;
    }
    return null;
  }

  AiServiceException _mapHttpError(int statusCode, String? upstreamMessage) {
    final suffix = (upstreamMessage != null && upstreamMessage.trim().isNotEmpty)
        ? ' ($upstreamMessage)'
        : '';

    if (statusCode == 401 || statusCode == 403) {
      return AiServiceException(
        type: AiErrorType.unauthorized,
        statusCode: statusCode,
        userMessage:
            'Authentication failed. Please verify your API key in Settings.$suffix',
        technicalDetails: upstreamMessage,
      );
    }
    if (statusCode == 429) {
      return AiServiceException(
        type: AiErrorType.rateLimited,
        statusCode: statusCode,
        userMessage:
            'Rate limit or quota exceeded. Wait a moment and try again.$suffix',
        technicalDetails: upstreamMessage,
      );
    }
    if (statusCode >= 400 && statusCode < 500) {
      return AiServiceException(
        type: AiErrorType.badRequest,
        statusCode: statusCode,
        userMessage:
            'Request rejected by AI server (HTTP $statusCode).$suffix',
        technicalDetails: upstreamMessage,
      );
    }
    return AiServiceException(
      type: AiErrorType.server,
      statusCode: statusCode,
      userMessage:
          'AI server error (HTTP $statusCode). Please try again shortly.$suffix',
      technicalDetails: upstreamMessage,
    );
  }
}
