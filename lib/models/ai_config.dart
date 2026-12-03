import 'package:flutter/material.dart';

import '../core/constants/app_constants.dart';

enum AiProviderType {
  gemini('gemini', 'Google Gemini'),
  openAiCompatible('openai_compatible', 'OpenAI / Compatible');

  const AiProviderType(this.storageKey, this.displayName);

  final String storageKey;
  final String displayName;

  static AiProviderType fromStorageKey(String? value) {
    return AiProviderType.values.firstWhere(
      (e) => e.storageKey == value,
      orElse: () => AiProviderType.gemini,
    );
  }
}

enum AppThemePreference {
  system('system', 'System', ThemeMode.system),
  light('light', 'Light', ThemeMode.light),
  dark('dark', 'Dark', ThemeMode.dark);

  const AppThemePreference(this.storageKey, this.label, this.themeMode);

  final String storageKey;
  final String label;
  final ThemeMode themeMode;

  static AppThemePreference fromStorageKey(String? value) {
    return AppThemePreference.values.firstWhere(
      (e) => e.storageKey == value,
      orElse: () => AppThemePreference.system,
    );
  }
}

class AiConfig {
  const AiConfig({
    this.providerType = AiProviderType.gemini,
    this.apiKey = AppConstants.envApiKey,
    this.model = AppConstants.defaultGeminiModel,
    this.baseUrl = '',
    this.systemPrompt = AppConstants.defaultSystemPrompt,
    this.temperature = AppConstants.defaultTemperature,
    this.themePreference = AppThemePreference.system,
  });

  final AiProviderType providerType;
  final String apiKey;
  final String model;
  final String baseUrl;
  final String systemPrompt;
  final double temperature;
  final AppThemePreference themePreference;

  static const _kProviderType = 'provider_type';
  static const _kApiKey = 'api_key';
  static const _kModel = 'model';
  static const _kBaseUrl = 'base_url';
  static const _kSystemPrompt = 'system_prompt';
  static const _kTemperature = 'temperature';
  static const _kThemePreference = 'theme_preference';

  String get effectiveBaseUrl {
    final trimmed = baseUrl.trim();
    if (trimmed.isNotEmpty) {
      return trimmed.endsWith('/') ? trimmed.substring(0, trimmed.length - 1) : trimmed;
    }
    return switch (providerType) {
      AiProviderType.gemini => AppConstants.defaultGeminiBaseUrl,
      AiProviderType.openAiCompatible => AppConstants.defaultOpenAiBaseUrl,
    };
  }

  String get effectiveModel {
    final trimmed = model.trim();
    if (trimmed.isNotEmpty) return trimmed;
    return switch (providerType) {
      AiProviderType.gemini => AppConstants.defaultGeminiModel,
      AiProviderType.openAiCompatible => AppConstants.defaultOpenAiModel,
    };
  }

  bool get isLocalEndpoint {
    final uri = Uri.tryParse(effectiveBaseUrl);
    if (uri == null) return false;
    return uri.host == 'localhost' ||
        uri.host == '127.0.0.1' ||
        uri.host == '10.0.2.2';
  }

  bool get isReadyToSend => apiKey.trim().isNotEmpty || isLocalEndpoint;

  AiConfig copyWith({
    AiProviderType? providerType,
    String? apiKey,
    String? model,
    String? baseUrl,
    String? systemPrompt,
    double? temperature,
    AppThemePreference? themePreference,
  }) {
    return AiConfig(
      providerType: providerType ?? this.providerType,
      apiKey: apiKey ?? this.apiKey,
      model: model ?? this.model,
      baseUrl: baseUrl ?? this.baseUrl,
      systemPrompt: systemPrompt ?? this.systemPrompt,
      temperature: temperature ?? this.temperature,
      themePreference: themePreference ?? this.themePreference,
    );
  }

  Map<String, String> toSettingsMap() {
    return {
      _kProviderType: providerType.storageKey,
      _kApiKey: apiKey,
      _kModel: model,
      _kBaseUrl: baseUrl,
      _kSystemPrompt: systemPrompt,
      _kTemperature: temperature.toStringAsFixed(2),
      _kThemePreference: themePreference.storageKey,
    };
  }

  factory AiConfig.fromSettingsMap(Map<String, String> map) {
    final providerType = AiProviderType.fromStorageKey(map[_kProviderType]);
    final storedKey = map[_kApiKey];
    final storedModel = map[_kModel];
    final parsedTemp = double.tryParse(map[_kTemperature] ?? '');

    return AiConfig(
      providerType: providerType,
      apiKey: (storedKey != null && storedKey.isNotEmpty)
          ? storedKey
          : AppConstants.envApiKey,
      model: (storedModel != null && storedModel.isNotEmpty)
          ? storedModel
          : (providerType == AiProviderType.gemini
              ? AppConstants.defaultGeminiModel
              : AppConstants.defaultOpenAiModel),
      baseUrl: map[_kBaseUrl] ?? '',
      systemPrompt: map[_kSystemPrompt] ?? AppConstants.defaultSystemPrompt,
      temperature: (parsedTemp != null && parsedTemp >= 0.0 && parsedTemp <= 2.0)
          ? parsedTemp
          : AppConstants.defaultTemperature,
      themePreference: AppThemePreference.fromStorageKey(map[_kThemePreference]),
    );
  }
}
