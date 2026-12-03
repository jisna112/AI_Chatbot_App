import 'package:ai_chatbot_app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_provider_test.dart';

void main() {
  testWidgets('renders empty state and handles sending a message',
      (WidgetTester tester) async {
    final storage = InMemoryChatStorage();
    final apiClient = FakeAiApiClient()
      ..nextReply = 'Here is your intelligent reply.';

    await tester.pumpWidget(
      AiChatbotApp(
        storage: storage,
        apiClient: apiClient,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('How can I help you today?'), findsOneWidget);

    final textField = find.byType(TextField).last;
    await tester.enterText(textField, 'Hello Nova!');
    await tester.pump();

    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Hello Nova!'), findsWidgets);
    expect(find.text('Here is your intelligent reply.'), findsOneWidget);
  });
}
