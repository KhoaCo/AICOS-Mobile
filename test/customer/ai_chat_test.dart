import 'dart:convert';

import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/models/customer/ai_models.dart';
import 'package:aicos_mobile/repositories/customer/customer_demo_fixtures.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/services/customer/ai_chat_service.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/utils/ai_chat_grounding.dart';
import 'package:aicos_mobile/utils/ai_menu_mapper.dart';
import 'package:aicos_mobile/widgets/customer/customer_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'customer_test_support.dart';

Product _product(
  String id,
  String name, {
  int price = 45000,
  bool available = true,
  String? categoryName,
  String description = '',
  ProductCategory category = ProductCategory.coffee,
}) => Product(
  id: id,
  name: name,
  category: category,
  price: price,
  description: description,
  icon: '☕',
  available: available,
  sizes: const [ProductSize(name: 'M', extraPrice: 0)],
  allowedToppingIds: const [],
  categoryName: categoryName,
);

void main() {
  group('toAiMenuItems', () {
    test('maps available products and skips unavailable', () {
      final items = toAiMenuItems([
        _product('1', 'Latte', categoryName: 'Cà phê'),
        _product('2', 'Espresso', available: false),
        _product(
          '3',
          'Croissant',
          category: ProductCategory.other,
          categoryName: 'Bánh',
        ),
      ]);
      expect(items.map((m) => m.id), ['1', '3']);
      expect(items.first.category, 'Cà phê');
      expect(items.first.sizes.single.label, 'M');
    });
  });

  group('groundAiReply', () {
    final menu = [
      const AiMenuItem(id: 'latte', name: 'Latte', price: 45000),
      const AiMenuItem(id: 'bac', name: 'Bạc xỉu', price: 39000),
      const AiMenuItem(id: 'den', name: 'Cà phê đen', price: 29000),
      const AiMenuItem(
        id: 'banh',
        name: 'Croissant bơ',
        price: 35000,
        category: 'Bánh',
      ),
    ];

    test('replaces soft-coffee denial with local menu picks', () {
      final grounded = groundAiReply(
        question: 'Cà phê không đắng?',
        reply: 'Chưa có thông tin, hỏi nhân viên tư vấn chi tiết.',
        suggestions: const [],
        menu: menu,
      );
      expect(grounded.suggestions, isNotEmpty);
      expect(grounded.suggestions.every((s) => s.name != 'Cà phê đen'), isTrue);
      expect(grounded.reply, contains('êm'));
    });

    test('replaces side-dish leak with food from menu', () {
      final grounded = groundAiReply(
        question: 'Có gì ăn kèm?',
        reply: 'Bạn thử Latte nhé.',
        suggestions: const [
          AiSuggestion(
            productId: 'latte',
            name: 'Latte',
            price: 45000,
            reason: 'sai loại',
          ),
        ],
        menu: menu,
      );
      expect(grounded.suggestions.single.productId, 'banh');
      expect(grounded.reply, contains('ăn kèm'));
    });
  });

  group('isOffTopicQuestion', () {
    test('flags questions that are not about the shop', () {
      expect(isOffTopicQuestion('tôi muốn đi du lịch Đà Lạt'), isTrue);
      expect(isOffTopicQuestion('thời tiết hôm nay thế nào'), isTrue);
      expect(isOffTopicQuestion('giải giúp mình bài tập toán'), isTrue);
      expect(offTopicReply, contains('ngoài phạm vi'));
    });

    test('keeps shop questions, even when they mention a trip', () {
      expect(isOffTopicQuestion('đi Đà Lạt về mệt, nên uống gì'), isFalse);
      expect(isOffTopicQuestion('Latte giá bao nhiêu'), isFalse);
      expect(isOffTopicQuestion('gợi ý món ít ngọt'), isFalse);
      expect(isOffTopicQuestion('xin chào'), isFalse);
    });
  });

  group('AiChatService', () {
    test('POSTs chat payload with tenant + menu and parses reply', () async {
      http.Request? seen;
      final client = MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode({
            'reply': 'Gợi ý Latte cho bạn.',
            'suggestions': [
              {
                'productId': 'latte',
                'name': 'Latte',
                'price': 45000,
                'reason': 'Êm dịu',
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = AiChatService(
        client: client,
        baseUrl: Uri.parse('https://gateway.test/'),
        tenantCode: () => 'CapheNha',
      );
      final reply = await service.chat(
        message: 'Món ít ngọt?',
        menuItems: [const AiMenuItem(id: 'latte', name: 'Latte', price: 45000)],
        branchId: 'b1',
        branchName: 'Q3',
        history: const ['Xin chào'],
      );

      expect(seen!.url.path, '/api/v1/ai/chat');
      expect(seen!.headers['X-Tenant'], 'caphenha');
      expect(seen!.headers.containsKey('Authorization'), isFalse);
      final body = jsonDecode(seen!.body) as Map<String, dynamic>;
      expect(body['message'], 'Món ít ngọt?');
      expect(body['tenantCode'], 'caphenha');
      expect(body['branchId'], 'b1');
      expect((body['menuItems'] as List).single['id'], 'latte');
      expect(reply.reply, 'Gợi ý Latte cho bạn.');
      expect(reply.suggestions.single.productId, 'latte');
    });

    test('sends Bearer when accessToken is provided', () async {
      http.Request? seen;
      final client = MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode({'reply': 'ok', 'suggestions': <dynamic>[]}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final service = AiChatService(
        client: client,
        baseUrl: Uri.parse('https://gateway.test/'),
        accessToken: () async => 'member-jwt',
        tenantCode: () => 'demo',
      );
      await service.chat(message: 'hi', menuItems: const []);
      expect(seen!.headers['Authorization'], 'Bearer member-jwt');
    });

    test('maps 429 to rate-limit message', () async {
      final client = MockClient((_) async => http.Response('too many', 429));
      final service = AiChatService(
        client: client,
        baseUrl: Uri.parse('https://gateway.test/'),
      );
      expect(
        () => service.chat(message: 'x', menuItems: const []),
        throwsA(
          isA<MainBackendException>().having(
            (e) => e.statusCode,
            'statusCode',
            429,
          ),
        ),
      );
    });
  });

  group('AiChatFab in CustomerShell', () {
    testWidgets('shows Hỏi AI on Home and hides on Scan tab', (tester) async {
      setViewport(tester, const Size(390, 844));
      final hub = newTestHub();
      await pumpShell(tester, hub);
      expect(find.byKey(const ValueKey('ai-chat-fab')), findsOneWidget);
      expect(find.byTooltip('Hỏi AI'), findsOneWidget);

      await tapTab(tester, CustomerTab.scan);
      expect(find.byKey(const ValueKey('ai-chat-fab')), findsNothing);

      await tapTab(tester, CustomerTab.menu);
      expect(find.byKey(const ValueKey('ai-chat-fab')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ai-chat-fab')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ai-chat-input')), findsOneWidget);
      expect(find.textContaining('Trợ lý AICOS'), findsOneWidget);
    });
  });

  group('AiChatFab dragging', () {
    final fab = find.byKey(const ValueKey('ai-chat-fab'));

    testWidgets('can be dragged and settles on the nearest side', (
      tester,
    ) async {
      setViewport(tester, const Size(390, 844));
      final hub = newTestHub();
      await pumpShell(tester, hub);
      final start = tester.getCenter(fab);
      expect(start.dx, greaterThan(195)); // starts on the right

      await tester.drag(fab, const Offset(-300, -200));
      await tester.pumpAndSettle();
      final moved = tester.getCenter(fab);
      expect(moved.dx, lessThan(195)); // settled on the left edge
      expect(moved.dy, lessThan(start.dy - 100)); // and higher up
      expect(moved.dx, greaterThanOrEqualTo(0));
    });

    testWidgets('stays where it was left when the tab changes', (tester) async {
      setViewport(tester, const Size(390, 844));
      final hub = newTestHub();
      await pumpShell(tester, hub);
      await tester.drag(fab, const Offset(-300, -200));
      await tester.pumpAndSettle();
      final left = tester.getCenter(fab);

      await tapTab(tester, CustomerTab.scan);
      expect(fab, findsNothing);
      await tapTab(tester, CustomerTab.menu);
      expect(tester.getCenter(fab), left);
    });

    testWidgets('a short label explains the button once, then folds away', (
      tester,
    ) async {
      setViewport(tester, const Size(390, 844));
      final hub = newTestHub();
      await pumpShell(tester, hub);
      Finder label() => find.text('Hỏi AI');
      double opacity() => tester
          .widget<AnimatedOpacity>(
            find.ancestor(of: label(), matching: find.byType(AnimatedOpacity)),
          )
          .opacity;
      expect(opacity(), 1);
      // The label stays inside the screen, on the inner side of the button.
      expect(tester.getTopLeft(label()).dx, greaterThanOrEqualTo(0));
      expect(
        tester.getTopRight(label()).dx,
        lessThan(tester.getTopLeft(fab).dx),
      );
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      expect(opacity(), 0);

      // Coming back to the page (a new shell on the same hub) does not show it again.
      await tapTab(tester, CustomerTab.scan);
      await tapTab(tester, CustomerTab.menu);
      expect(opacity(), 0);
    });

    testWidgets(
      'the «Chat» tag stays on the button and a tap on it opens the chat',
      (tester) async {
        setViewport(tester, const Size(390, 844));
        await pumpShell(tester, newTestHub());
        await tester.pump(
          const Duration(seconds: 7),
        ); // the «Hỏi AI» label has folded away
        expect(find.text('Chat'), findsOneWidget);
        await tester.tap(find.text('Chat'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('ai-chat-input')), findsOneWidget);
      },
    );

    testWidgets('a tap still opens the chat, also after a drag', (
      tester,
    ) async {
      setViewport(tester, const Size(390, 844));
      final hub = newTestHub();
      await pumpShell(tester, hub);
      await tester.drag(fab, const Offset(-300, 0));
      await tester.pumpAndSettle();
      await tester.tap(fab);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ai-chat-input')), findsOneWidget);
    });
  });

  group('AI chat history', () {
    test('keeps the last 30 messages for the person using the app', () {
      final hub = newTestHub();
      for (var i = 0; i < 35; i++) {
        hub.keepAiChat(AiChatMessage(role: 'user', text: 'q${i}'));
      }
      expect(hub.aiChat, hasLength(CustomerHub.aiChatLimit));
      expect(hub.aiChat.first.text, 'q5');
      expect(hub.aiChat.last.text, 'q34');
    });

    test('drops the chat when someone signs in or out', () async {
      final hub = newTestHub();
      hub.keepAiChat(const AiChatMessage(role: 'user', text: 'guest question'));
      await hub.context.login(
        CustomerDemoFixtures.customer.email,
        CustomerDemoFixtures.customerPassword,
      );
      expect(hub.aiChat, isEmpty);
      hub.keepAiChat(
        const AiChatMessage(role: 'user', text: 'member question'),
      );
      hub.context.logout();
      expect(hub.aiChat, isEmpty);
    });

    testWidgets('reopening the chat shows the earlier conversation', (
      tester,
    ) async {
      setViewport(tester, const Size(390, 844));
      final hub = newTestHub();
      hub.keepAiChat(
        const AiChatMessage(role: 'user', text: 'Có trà sữa không?'),
      );
      await pumpShell(tester, hub);
      await tester.tap(find.byKey(const ValueKey('ai-chat-fab')));
      await tester.pumpAndSettle();
      expect(find.text('Có trà sữa không?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('ai-chat-close')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ai-chat-fab')));
      await tester.pumpAndSettle();
      expect(find.text('Có trà sữa không?'), findsOneWidget);
    });
    testWidgets('shows the assistant header and a recommended dish card', (
      tester,
    ) async {
      setViewport(tester, const Size(390, 844));
      final hub = newTestHub();
      hub.keepAiChat(
        const AiChatMessage(
          role: 'ai',
          text: 'Bạn thử món này nhé',
          suggestions: [
            AiSuggestion(
              productId: 'p1',
              name: 'Cà phê muối',
              price: 39000,
              reason: 'Vị béo nhẹ, hợp buổi sáng',
            ),
          ],
        ),
      );
      await pumpShell(tester, hub);
      await tester.tap(find.byKey(const ValueKey('ai-chat-fab')));
      await tester.pumpAndSettle();
      expect(find.text('Trợ lý AICOS'), findsOneWidget);
      expect(find.text('Bạn thử món này nhé'), findsOneWidget);
      expect(find.textContaining('Cà phê muối'), findsOneWidget);
      expect(find.text('Vị béo nhẹ, hợp buổi sáng'), findsOneWidget);
      expect(find.byKey(const ValueKey('ai-chat-send')), findsOneWidget);
    });
  });
}
