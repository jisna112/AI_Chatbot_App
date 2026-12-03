import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'providers/chat_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/chat_screen.dart';
import 'services/ai_api_service.dart';
import 'services/database_helper.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final storage = DatabaseHelper.instance;
  final apiService = AiApiService();

  runApp(
    AiChatbotApp(
      storage: storage,
      apiClient: apiService,
    ),
  );
}

class AiChatbotApp extends StatelessWidget {
  const AiChatbotApp({
    super.key,
    required this.storage,
    required this.apiClient,
  });

  final ChatStorage storage;
  final AiApiClient apiClient;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsProvider>(
          create: (_) => SettingsProvider(
            storage: storage,
            apiClient: apiClient,
          )..loadSettings(),
        ),
        ChangeNotifierProvider<ChatProvider>(
          create: (_) => ChatProvider(
            storage: storage,
            apiClient: apiClient,
          )..initialize(),
        ),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, settingsProvider, _) {
          return MaterialApp(
            title: AppConstants.appName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: settingsProvider.config.themePreference.themeMode,
            home: const ChatScreen(),
          );
        },
      ),
    );
  }
}
