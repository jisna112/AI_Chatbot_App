# Nova AI Chat — Flutter Mobile Application

A complete, modern AI Chatbot mobile application built with **Flutter**, **Dart**, **Provider**, **REST API** (Google Gemini & OpenAI-compatible endpoints), and **SQLite** (`sqflite`).

## Features

- **Modern Material 3 Interface**: Light & Dark themes, rounded chat bubbles, markdown rendering with code blocks, copy-to-clipboard, animated typing indicator, and starter prompts.
- **Responsive Layout**: Navigation drawer on phones and persistent split-pane sidebar on tablets/wide screens (`>= 840px`).
- **Multi-Provider AI REST API**: Supports **Google Gemini** (`generateContent`) and **OpenAI-compatible** (`/chat/completions` — OpenAI, Groq, OpenRouter, or local Ollama) with multi-turn conversation context.
- **Local SQLite Persistence**: Stores conversations, messages, failure states, and app settings locally in `ai_chatbot.db` with search, rename, delete, and clear-all support.
- **Provider State Management**: Clean separation using `ChatProvider` and `SettingsProvider`.
- **Error Handling & Retry**: Clear error banners for missing/invalid API keys, rate limits, timeouts, and offline errors, plus per-message **Retry** support.

## Project Structure

```text
lib/
├── main.dart
├── core/
│   ├── constants/app_constants.dart
│   ├── errors/ai_service_exception.dart
│   └── theme/app_theme.dart
├── models/
│   ├── ai_config.dart
│   ├── chat_message.dart
│   └── conversation.dart
├── providers/
│   ├── chat_provider.dart
│   └── settings_provider.dart
├── screens/
│   ├── chat_screen.dart
│   └── settings_screen.dart
├── services/
│   ├── ai_api_service.dart
│   └── database_helper.dart
└── widgets/
    ├── chat_drawer.dart
    ├── empty_chat_view.dart
    ├── error_banner.dart
    ├── message_bubble.dart
    ├── message_input_bar.dart
    └── typing_indicator.dart
```

## Setup & Running

1. Ensure **Flutter SDK** (which includes **Dart**) and **Android Studio / Android SDK** are installed and on your `PATH`.
2. Generate Android Gradle wrapper binaries (first-time setup):
   ```powershell
   flutter create . --platforms=android
   ```
3. Install dependencies:
   ```powershell
   flutter pub get
   ```
4. Run unit & widget tests:
   ```powershell
   flutter test
   ```
5. Run on an Android emulator or connected Android device:
   ```powershell
   flutter run
   ```
   Optionally supply a default API key at launch:
   ```powershell
   flutter run --dart-define=AI_API_KEY=YOUR_API_KEY
   ```
   Or configure your API key directly inside the app via **Settings** (gear icon).
