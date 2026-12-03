import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_constants.dart';
import '../models/ai_config.dart';
import '../providers/settings_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();

  late AiProviderType _providerType;
  late TextEditingController _apiKeyController;
  late TextEditingController _modelController;
  late TextEditingController _baseUrlController;
  late TextEditingController _systemPromptController;
  late double _temperature;
  late AppThemePreference _themePreference;
  bool _obscureApiKey = true;

  @override
  void initState() {
    super.initState();
    final settingsProvider = context.read<SettingsProvider>();
    final config = settingsProvider.config;

    _providerType = config.providerType;
    _apiKeyController = TextEditingController(text: config.apiKey);
    _modelController = TextEditingController(text: config.model);
    _baseUrlController = TextEditingController(text: config.baseUrl);
    _systemPromptController = TextEditingController(text: config.systemPrompt);
    _temperature = config.temperature;
    _themePreference = config.themePreference;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        settingsProvider.clearTestStatus();
      }
    });
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    _modelController.dispose();
    _baseUrlController.dispose();
    _systemPromptController.dispose();
    super.dispose();
  }

  AiConfig _buildCandidateConfig() {
    return AiConfig(
      providerType: _providerType,
      apiKey: _apiKeyController.text.trim(),
      model: _modelController.text.trim(),
      baseUrl: _baseUrlController.text.trim(),
      systemPrompt: _systemPromptController.text.trim(),
      temperature: _temperature,
      themePreference: _themePreference,
    );
  }

  void _onProviderChanged(AiProviderType nextType) {
    setState(() {
      _providerType = nextType;
      _modelController.text = nextType == AiProviderType.gemini
          ? AppConstants.defaultGeminiModel
          : AppConstants.defaultOpenAiModel;
      _baseUrlController.clear();
    });
    context.read<SettingsProvider>().clearTestStatus();
  }

  Future<void> _handleTestConnection() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await context
        .read<SettingsProvider>()
        .testConnection(_buildCandidateConfig());
  }

  Future<void> _handleSave() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final settingsProvider = context.read<SettingsProvider>();
    await settingsProvider.updateConfig(_buildCandidateConfig());

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Settings saved locally')),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final settingsProvider = context.watch<SettingsProvider>();

    final modelPresets = _providerType == AiProviderType.gemini
        ? AppConstants.geminiModelPresets
        : AppConstants.openAiModelPresets;

    return Scaffold(
      appBar: AppBar(
        title: const Text('API & App Settings'),
        actions: [
          TextButton.icon(
            onPressed: _handleSave,
            icon: const Icon(Icons.check_rounded),
            label: const Text('Save'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const _SectionHeader(
                  title: 'AI Provider',
                  subtitle: 'Choose the REST API format your AI service uses.',
                ),
                const SizedBox(height: 10),
                SegmentedButton<AiProviderType>(
                  segments: const [
                    ButtonSegment(
                      value: AiProviderType.gemini,
                      icon: Icon(Icons.auto_awesome_rounded),
                      label: Text('Google Gemini'),
                    ),
                    ButtonSegment(
                      value: AiProviderType.openAiCompatible,
                      icon: Icon(Icons.hub_outlined),
                      label: Text('OpenAI / Compatible'),
                    ),
                  ],
                  selected: {_providerType},
                  onSelectionChanged: (selected) {
                    _onProviderChanged(selected.first);
                  },
                ),
                const SizedBox(height: 20),
                const _SectionHeader(
                  title: 'Authentication & Model',
                  subtitle: _providerType == AiProviderType.gemini
                      ? 'Use a Gemini API key from Google AI Studio.'
                      : 'Works with OpenAI, Groq, OpenRouter, or local Ollama.',
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _apiKeyController,
                  obscureText: _obscureApiKey,
                  autocorrect: false,
                  enableSuggestions: false,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'API Key',
                    hintText: _providerType == AiProviderType.gemini
                        ? 'AIza...'
                        : 'sk-...',
                    prefixIcon: const Icon(Icons.vpn_key_outlined),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_apiKeyController.text.isNotEmpty)
                          IconButton(
                            tooltip: 'Clear key',
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () {
                              setState(() => _apiKeyController.clear());
                            },
                          ),
                        IconButton(
                          tooltip:
                              _obscureApiKey ? 'Show API key' : 'Hide API key',
                          icon: Icon(
                            _obscureApiKey
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () {
                            setState(() => _obscureApiKey = !_obscureApiKey);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _modelController,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Model Name',
                    hintText: 'e.g. gemini-2.5-flash or gpt-4o-mini',
                    prefixIcon: Icon(Icons.memory_rounded),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter a model name.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final preset in modelPresets)
                      ActionChip(
                        label: Text(preset),
                        onPressed: () {
                          setState(() => _modelController.text = preset);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _baseUrlController,
                  autocorrect: false,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText: 'Custom Base URL (Optional)',
                    hintText: _providerType == AiProviderType.gemini
                        ? AppConstants.defaultGeminiBaseUrl
                        : 'e.g. https://api.groq.com/openai/v1 or http://10.0.2.2:11434/v1',
                    prefixIcon: const Icon(Icons.link_rounded),
                  ),
                  validator: (value) {
                    final trimmed = value?.trim() ?? '';
                    if (trimmed.isEmpty) return null;
                    final uri = Uri.tryParse(trimmed);
                    if (uri == null ||
                        !uri.hasScheme ||
                        (uri.scheme != 'http' && uri.scheme != 'https') ||
                        uri.host.isEmpty) {
                      return 'Enter a valid http:// or https:// URL.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: settingsProvider.isTesting
                            ? null
                            : _handleTestConnection,
                        icon: settingsProvider.isTesting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.network_check_rounded),
                        label: Text(
                          settingsProvider.isTesting
                              ? 'Testing...'
                              : 'Test Connection',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _handleSave,
                        icon: const Icon(Icons.save_outlined),
                        label: const Text('Save Settings'),
                      ),
                    ),
                  ],
                ),
                if (settingsProvider.testMessage != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: settingsProvider.testSucceeded == true
                          ? colorScheme.primaryContainer.withValues(alpha: 0.65)
                          : colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          settingsProvider.testSucceeded == true
                              ? Icons.check_circle_outline_rounded
                              : Icons.error_outline_rounded,
                          color: settingsProvider.testSucceeded == true
                              ? colorScheme.onPrimaryContainer
                              : colorScheme.onErrorContainer,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            settingsProvider.testMessage!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: settingsProvider.testSucceeded == true
                                  ? colorScheme.onPrimaryContainer
                                  : colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 16),
                const _SectionHeader(
                  title: 'Behavior & Creativity',
                  subtitle: 'Customize the assistant instructions and randomness.',
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Temperature',
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      _temperature.toStringAsFixed(2),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _temperature,
                  min: 0.0,
                  max: 2.0,
                  divisions: 20,
                  label: _temperature.toStringAsFixed(1),
                  onChanged: (value) {
                    setState(() => _temperature = value);
                  },
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _systemPromptController,
                  minLines: 3,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: 'System Prompt',
                    alignLabelWithHint: true,
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      setState(() {
                        _systemPromptController.text =
                            AppConstants.defaultSystemPrompt;
                      });
                    },
                    child: const Text('Reset to default prompt'),
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(),
                const SizedBox(height: 16),
                const _SectionHeader(
                  title: 'Appearance',
                  subtitle: 'Select light, dark, or match your device theme.',
                ),
                const SizedBox(height: 10),
                SegmentedButton<AppThemePreference>(
                  segments: const [
                    ButtonSegment(
                      value: AppThemePreference.system,
                      icon: Icon(Icons.brightness_auto_rounded),
                      label: Text('System'),
                    ),
                    ButtonSegment(
                      value: AppThemePreference.light,
                      icon: Icon(Icons.light_mode_outlined),
                      label: Text('Light'),
                    ),
                    ButtonSegment(
                      value: AppThemePreference.dark,
                      icon: Icon(Icons.dark_mode_outlined),
                      label: Text('Dark'),
                    ),
                  ],
                  selected: {_themePreference},
                  onSelectionChanged: (selected) {
                    final next = selected.first;
                    setState(() => _themePreference = next);
                    context.read<SettingsProvider>().setThemePreference(next);
                  },
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
