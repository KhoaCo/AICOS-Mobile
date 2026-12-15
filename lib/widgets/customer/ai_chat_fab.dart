import 'package:flutter/material.dart';

import '../../config/main_backend_config.dart';
import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/ai_models.dart';
import '../../repositories/customer/main_customer_repository.dart';
import '../../services/customer/ai_chat_service.dart';
import '../../services/main_backend_client.dart';
import '../../theme/app_theme.dart';
import '../../utils/ai_chat_grounding.dart';
import '../../utils/ai_menu_mapper.dart';
import '../../utils/display_formatters.dart';
import 'customer_scope.dart';
import '../../utils/telex_input_formatter.dart';

/// Floating «Hỏi AI» entry (web `AiChat` FAB) for the Guest/Customer shell.
class AiChatFab extends StatelessWidget {
  const AiChatFab({super.key});

  @override
  Widget build(BuildContext context) {
    final hub = CustomerScope.of(context).hub;
    return ListenableBuilder(
      listenable: Listenable.merge([hub.catalog, hub.context]),
      builder: (context, _) {
        // A round button that only says "AI"; screen readers still hear "Hỏi AI".
        return FloatingActionButton(
          key: const ValueKey('ai-chat-fab'),
          heroTag: 'customer-ai-chat',
          shape: const CircleBorder(),
          backgroundColor: AppColors.primaryContainer,
          foregroundColor: AppColors.onPrimary,
          tooltip: 'Hỏi AI',
          onPressed: () => openAiChatSheet(context, hub),
          child: const Text(
            'AI',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
          ),
        );
      },
    );
  }
}

/// Share of the screen width the chat panel takes; it is docked to the right.
const double aiChatPanelWidthFactor = 0.9;

Future<void> openAiChatSheet(BuildContext context, CustomerHub hub) {
  // A panel docked to the bottom right, about 90% of the screen wide (the left edge shows the page behind it).
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    constraints: const BoxConstraints(maxWidth: double.infinity),
    builder: (sheetContext) => GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => Navigator.of(sheetContext).pop(),
      child: Align(
        alignment: Alignment.bottomRight,
        child: GestureDetector(
          onTap: () {},
          child: Container(
            key: const ValueKey('ai-chat-panel'),
            width:
                MediaQuery.sizeOf(sheetContext).width * aiChatPanelWidthFactor,
            clipBehavior: Clip.antiAlias,
            decoration: const BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
                bottomLeft: Radius.circular(20),
              ),
              boxShadow: [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 16,
                  offset: Offset(-2, 0),
                ),
              ],
            ),
            child: AiChatSheet(hub: hub),
          ),
        ),
      ),
    ),
  );
}

class AiChatSheet extends StatefulWidget {
  const AiChatSheet({required this.hub, super.key});

  final CustomerHub hub;

  @override
  State<AiChatSheet> createState() => _AiChatSheetState();
}

class _AiChatSheetState extends State<AiChatSheet> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  late final AiChatService _service;

  /// The conversation lives on the hub (last ${CustomerHub.aiChatLimit} messages), so it is still there when the chat is opened again.
  List<AiChatMessage> get _messages => hub.aiChat;
  var _pending = false;
  var _cooldown = 0;

  CustomerHub get hub => widget.hub;

  List<AiMenuItem> get _menu => toAiMenuItems(hub.catalog.products);
  bool get _menuReady => _menu.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (hub.aiChat.isEmpty) {
      hub.keepAiChat(
        const AiChatMessage(role: 'ai', text: AiChatService.greeting),
      );
    }
    _scrollToEnd(animate: false);
    final repo = hub.repository;
    _service = AiChatService(
      accessToken: repo is MainCustomerRepository
          ? () => repo.memberAccessToken()
          : null,
      // The brand the guest is looking at (picked in the app or from the table QR), else the configured one.
      tenantCode: () => hub.context.brand?.code ?? MainBackendConfig.tenantCode,
    );
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(String raw) async {
    final q = raw.trim();
    if (q.isEmpty || _pending || _cooldown > 0) return;
    if (!_menuReady) {
      setState(() {
        hub.keepAiChat(AiChatMessage(role: 'user', text: q));
        hub.keepAiChat(
          const AiChatMessage(
            role: 'ai',
            text:
                'Menu chi nhánh chưa sẵn sàng. Đợi món hiện ra rồi hỏi lại nhé — mình chỉ gợi ý đúng món đang bán tại đây.',
            failed: true,
          ),
        );
        _input.clear();
      });
      return;
    }
    // Questions about anything but the shop are answered here, even if the AI service is an older build.
    if (isOffTopicQuestion(q)) {
      setState(() {
        hub.keepAiChat(AiChatMessage(role: 'user', text: q));
        hub.keepAiChat(const AiChatMessage(role: 'ai', text: offTopicReply));
        _input.clear();
      });
      _scrollToEnd();
      return;
    }

    setState(() {
      hub.keepAiChat(AiChatMessage(role: 'user', text: q));
      _input.clear();
      _pending = true;
    });
    _scrollToEnd();

    try {
      final history = [
        for (final m in _messages)
          if (m.role == 'user') m.text,
      ];
      final reply = await _service.chat(
        message: q,
        menuItems: _menu,
        branchId: hub.context.branch?.id,
        branchName: hub.context.branch?.name,
        history: history.length > 1
            ? history.sublist(0, history.length - 1)
            : const [],
      );
      final allow = _menu.map((m) => m.id).toSet();
      final scoped = reply.suggestions
          .where((s) => allow.isEmpty || allow.contains(s.productId))
          .toList();
      final grounded = groundAiReply(
        question: q,
        reply: reply.reply,
        suggestions: scoped,
        menu: _menu,
      );
      var text = grounded.reply;
      final draft = reply.orderDraft;
      if (draft != null) {
        text +=
            '\n\nNháp đơn: ${draft.quantity} × ${draft.name} · ~${formatVnd(draft.estimatedLineTotal)} (${draft.note}).';
      }
      // Kept even if the chat was closed meanwhile: the answer is there when it is opened again.
      hub.keepAiChat(
        AiChatMessage(
          role: 'ai',
          text: text,
          suggestions: grounded.suggestions,
        ),
      );
      if (!mounted) return;
      setState(() => _pending = false);
    } on MainBackendException catch (e) {
      hub.keepAiChat(AiChatMessage(role: 'ai', text: e.message, failed: true));
      if (!mounted) return;
      setState(() {
        _pending = false;
        if (e.statusCode == 429) _cooldown = 30;
      });
      _tickCooldown();
    } catch (_) {
      hub.keepAiChat(
        const AiChatMessage(
          role: 'ai',
          text: 'Trợ lý AI tạm thời không khả dụng',
          failed: true,
        ),
      );
      if (!mounted) return;
      setState(() => _pending = false);
    }
    _scrollToEnd();
  }

  void _tickCooldown() {
    if (_cooldown <= 0) return;
    Future<void>.delayed(const Duration(seconds: 1), () {
      if (!mounted) return;
      setState(() => _cooldown -= 1);
      _tickCooldown();
    });
  }

  void _scrollToEnd({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      if (!animate) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
        return;
      }
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final branch = hub.context.branch?.name;
    // Above the keyboard when it is open, else above the system navigation bar.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final bottom = keyboard > 0
        ? keyboard
        : MediaQuery.viewPaddingOf(context).bottom;
    final screen = MediaQuery.sizeOf(context).height;
    // A compact sheet: about 60% of the screen, and never taller than what the keyboard leaves free.
    final height = (screen * 0.6).clamp(0.0, screen - bottom - 48).toDouble();
    final canSend =
        _menuReady &&
        !_pending &&
        _cooldown == 0 &&
        _input.text.trim().isNotEmpty;

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SizedBox(
        height: height,
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
              decoration: const BoxDecoration(
                color: AppColors.primaryContainer,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      branch == null || branch.isEmpty
                          ? 'Trợ lý AICOS'
                          : 'Trợ lý AICOS · $branch',
                      style: const TextStyle(
                        color: AppColors.onPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('ai-chat-close'),
                    tooltip: 'Đóng',
                    color: AppColors.onPrimary,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                itemCount: _messages.length + (_pending ? 1 : 0),
                itemBuilder: (context, i) {
                  if (_pending && i == _messages.length) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Đang soạn câu trả lời...',
                        style: TextStyle(
                          color: AppColors.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                    );
                  }
                  return _Bubble(message: _messages[i]);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!_menuReady)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Đang tải menu chi nhánh — trợ lý chỉ trả lời khi đã có món tại đây.',
                        style: TextStyle(color: AppColors.error, fontSize: 12),
                      ),
                    ),
                  // One scrolling row of quick questions, so they do not take half the sheet.
                  SizedBox(
                    height: 34,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: AiChatService.quickPrompts.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 6),
                      itemBuilder: (context, i) {
                        final q = AiChatService.quickPrompts[i];
                        return ActionChip(
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          label: Text(q, style: const TextStyle(fontSize: 12)),
                          onPressed: !_menuReady || _pending || _cooldown > 0
                              ? null
                              : () => _send(q),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const ValueKey('ai-chat-input'),
                          inputFormatters: const [TelexInputFormatter()],
                          controller: _input,
                          maxLength: 200,
                          textInputAction: TextInputAction.send,
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) {
                            if (canSend) _send(_input.text);
                          },
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: 'Hỏi về món...',
                            filled: true,
                            fillColor: AppColors.surfaceContainerLow,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.outlineVariant,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.outlineVariant,
                              ),
                            ),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        key: const ValueKey('ai-chat-send'),
                        onPressed: canSend ? () => _send(_input.text) : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primaryContainer,
                          foregroundColor: AppColors.onPrimary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                        ),
                        child: Text(_cooldown > 0 ? '${_cooldown}s' : 'Gửi'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Chỉ gợi ý món của chi nhánh đang xem. Giá cuối do hệ thống tính.',
                    style: TextStyle(
                      color: AppColors.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});
  final AiChatMessage message;

  @override
  Widget build(BuildContext context) {
    final mine = message.role == 'user';
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.86,
        ),
        child: Column(
          crossAxisAlignment: mine
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 3),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: mine
                    ? AppColors.primaryContainer
                    : message.failed
                    ? AppColors.errorContainer
                    : AppColors.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                message.text,
                style: TextStyle(
                  color: mine
                      ? AppColors.onPrimary
                      : message.failed
                      ? AppColors.onErrorContainer
                      : AppColors.onSurface,
                  fontSize: 13,
                  height: 1.3,
                ),
              ),
            ),
            for (final s in message.suggestions)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 6, bottom: 2),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.outlineVariant),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${s.name} · ${formatVnd(s.price)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.onSurface,
                      ),
                    ),
                    if (s.reason.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        s.reason,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
