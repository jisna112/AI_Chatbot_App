class StarterPrompt {
  const StarterPrompt({
    required this.title,
    required this.subtitle,
    required this.prompt,
  });

  final String title;
  final String subtitle;
  final String prompt;
}

class AppConstants {
  AppConstants._();

  static const String appName = 'Nova AI Chat';
  static const String databaseName = 'ai_chatbot.db';
  static const int databaseVersion = 1;

  /// Optional compile-time API key via `--dart-define=AI_API_KEY=...`.
  static const String envApiKey = String.fromEnvironment('AI_API_KEY');

  static const String defaultGeminiBaseUrl =
      'https://generativelanguage.googleapis.com/v1beta';
  static const String defaultGeminiModel = 'gemini-2.5-flash';

  static const String defaultOpenAiBaseUrl = 'https://api.openai.com/v1';
  static const String defaultOpenAiModel = 'gpt-4o-mini';

  static const List<String> geminiModelPresets = [
    'gemini-2.5-flash',
    'gemini-2.5-pro',
    'gemini-2.0-flash',
  ];

  static const List<String> openAiModelPresets = [
    'gpt-4o-mini',
    'gpt-4o',
    'llama-3.3-70b-versatile',
  ];

  static const String defaultSystemPrompt =
      'You are Nova, a helpful, concise, and accurate AI assistant. '
      'Use clean markdown formatting when helpful.';

  static const double defaultTemperature = 0.7;
  static const Duration apiTimeout = Duration(seconds: 45);
  static const int maxContextMessages = 20;

  static const List<StarterPrompt> starterPrompts = [
    StarterPrompt(
      title: 'Explain a concept',
      subtitle: 'Break down complex topics simply',
      prompt: 'Explain how REST APIs and JSON work using a simple real-world analogy.',
    ),
    StarterPrompt(
      title: 'Write & debug code',
      subtitle: 'Generate clean Flutter or Dart snippets',
      prompt: 'Show me a clean Dart example of async/await with proper error handling.',
    ),
    StarterPrompt(
      title: 'Brainstorm ideas',
      subtitle: 'Explore creative app or study plans',
      prompt: 'Give me 5 creative productivity features I could add to a mobile study app.',
    ),
    StarterPrompt(
      title: 'Draft & polish text',
      subtitle: 'Emails, summaries, and study notes',
      prompt: 'Help me write a polite, concise email requesting feedback on a project.',
    ),
  ];
}
