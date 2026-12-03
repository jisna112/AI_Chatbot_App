import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_constants.dart';
import '../providers/chat_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/chat_drawer.dart';
import '../widgets/empty_chat_view.dart';
import '../widgets/error_banner.dart';
import '../widgets/message_bubble.dart';
import '../widgets/message_input_bar.dart';
import '../widgets/typing_indicator.dart';
import 'settings_screen.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ScrollController _scrollController = ScrollController();
  int _lastObservedItemCount = 0;
  bool _showScrollToBottom = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    final distanceFromBottom = position.maxScrollExtent - position.pixels;
    final shouldShow = distanceFromBottom > 180;
    if (shouldShow != _showScrollToBottom) {
      setState(() => _showScrollToBottom = shouldShow);
    }
  }

  void _scrollToBottom({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final target = _scrollController.position.maxScrollExtent;
      if (animate) {
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      } else {
        _scrollController.jumpTo(target);
      }
    });
  }

  void _openSettings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const SettingsScreen(),
      ),
    );
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chatProvider = context.watch<ChatProvider>();
    final settingsProvider = context.watch<SettingsProvider>();
    final config = settingsProvider.config;

    final currentItemCount =
        chatProvider.messages.length + (chatProvider.isSending ? 1 : 0);
    if (currentItemCount > _lastObservedItemCount) {
      _scrollToBottom();
    }
    _lastObservedItemCount = currentItemCount;

    final activeTitle =
        chatProvider.activeConversation?.title ?? AppConstants.appName;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWideScreen = constraints.maxWidth >= 840;

        return Scaffold(
          drawer: isWideScreen
              ? null
              : Drawer(
                  child: ChatDrawer(
                    onOpenSettings: () => _openSettings(context),
                  ),
                ),
          body: Row(
            children: [
              if (isWideScreen) ...[
                SizedBox(
                  width: 300,
                  child: Material(
                    color: Theme.of(context).colorScheme.surface,
                    child: ChatDrawer(
                      closeOnSelect: false,
                      onOpenSettings: () => _openSettings(context),
                    ),
                  ),
                ),
                const VerticalDivider(width: 1),
              ],
              Expanded(
                child: Column(
                  children: [
                    AppBar(
                      title: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            activeTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '${config.providerType.displayName} · ${config.effectiveModel}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                      actions: [
                        IconButton(
                          tooltip: 'New chat',
                          icon: const Icon(Icons.edit_square),
                          onPressed: chatProvider.isSending
                              ? null
                              : chatProvider.startNewChat,
                        ),
                        IconButton(
                          tooltip: 'Settings',
                          icon: const Icon(Icons.tune_rounded),
                          onPressed: () => _openSettings(context),
                        ),
                        const SizedBox(width: 4),
                      ],
                    ),
                    if (chatProvider.errorMessage != null)
                      ErrorBanner(
                        message: chatProvider.errorMessage!,
                        showSettingsAction: chatProvider.isApiKeyError,
                        onOpenSettings: () => _openSettings(context),
                        onDismiss: chatProvider.dismissError,
                      ),
                    Expanded(
                      child: Stack(
                        children: [
                          GestureDetector(
                            onTap: () => FocusScope.of(context).unfocus(),
                            child: _buildChatBody(
                              context,
                              chatProvider,
                              config.isReadyToSend,
                            ),
                          ),
                          if (_showScrollToBottom &&
                              chatProvider.messages.isNotEmpty)
                            Positioned(
                              right: 16,
                              bottom: 16,
                              child: FloatingActionButton.small(
                                tooltip: 'Scroll to bottom',
                                onPressed: () => _scrollToBottom(),
                                child: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    MessageInputBar(
                      isSending: chatProvider.isSending,
                      onSend: (text) => chatProvider.sendMessage(text, config),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildChatBody(
    BuildContext context,
    ChatProvider chatProvider,
    bool isConfigured,
  ) {
    if (chatProvider.isInitializing || chatProvider.isLoadingMessages) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (chatProvider.messages.isEmpty) {
      return EmptyChatView(
        isConfigured: isConfigured,
        onOpenSettings: () => _openSettings(context),
        onSelectPrompt: (prompt) {
          final config = context.read<SettingsProvider>().config;
          chatProvider.sendMessage(prompt, config);
        },
      );
    }

    final itemCount =
        chatProvider.messages.length + (chatProvider.isSending ? 1 : 0);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.symmetric(vertical: 12),
          itemCount: itemCount,
          itemBuilder: (context, index) {
            if (index >= chatProvider.messages.length) {
              return const TypingIndicator();
            }

            final message = chatProvider.messages[index];
            return MessageBubble(
              key: ValueKey(message.id),
              message: message,
              onRetry: message.hasError
                  ? () {
                      final config = context.read<SettingsProvider>().config;
                      chatProvider.retryMessage(message.id, config);
                    }
                  : null,
              onDelete: chatProvider.isSending
                  ? null
                  : () => chatProvider.deleteMessage(message.id),
            );
          },
        ),
      ),
    );
  }
}
