import 'package:flutter/foundation.dart';

import '../core/errors/ai_service_exception.dart';
import '../models/ai_config.dart';
import '../services/ai_api_service.dart';
import '../services/database_helper.dart';

class SettingsProvider extends ChangeNotifier {
  SettingsProvider({
    required ChatStorage storage,
    required AiApiClient apiClient,
  })  : _storage = storage,
        _apiClient = apiClient;

  final ChatStorage _storage;
  final AiApiClient _apiClient;

  AiConfig _config = const AiConfig();
  bool _isLoaded = false;
  bool _isTesting = false;
  String? _testMessage;
  bool? _testSucceeded;

  AiConfig get config => _config;
  bool get isLoaded => _isLoaded;
  bool get isTesting => _isTesting;
  String? get testMessage => _testMessage;
  bool? get testSucceeded => _testSucceeded;

  Future<void> loadSettings() async {
    final map = await _storage.loadSettings();
    _config = AiConfig.fromSettingsMap(map);
    _isLoaded = true;
    notifyListeners();
  }

  Future<void> updateConfig(AiConfig newConfig) async {
    _config = newConfig;
    await _storage.saveSettings(newConfig.toSettingsMap());
    notifyListeners();
  }

  Future<void> setThemePreference(AppThemePreference preference) async {
    await updateConfig(_config.copyWith(themePreference: preference));
  }

  void clearTestStatus() {
    _testMessage = null;
    _testSucceeded = null;
    notifyListeners();
  }

  Future<bool> testConnection(AiConfig candidateConfig) async {
    _isTesting = true;
    _testMessage = null;
    _testSucceeded = null;
    notifyListeners();

    try {
      await _apiClient.testConnection(candidateConfig);
      _testSucceeded = true;
      _testMessage =
          'Connection successful! Connected to ${candidateConfig.effectiveModel}.';
      return true;
    } on AiServiceException catch (e) {
      _testSucceeded = false;
      _testMessage = e.userMessage;
      return false;
    } catch (e) {
      _testSucceeded = false;
      _testMessage = 'Connection test failed: $e';
      return false;
    } finally {
      _isTesting = false;
      notifyListeners();
    }
  }
}
