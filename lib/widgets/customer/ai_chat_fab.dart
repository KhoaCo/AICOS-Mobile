import 'dart:async';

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

/// Floating «Hỏi AI» entry (web `AiChat` FAB) for the Guest/Customer shell. It sits bottom right at first; the person can drag it
/// anywhere, and on release it settles on the nearest side edge. Put it inside a [Stack] that covers the page.
class AiChatFab extends StatefulWidget {
  const AiChatFab({super.key});

  @override
  State<AiChatFab> createState() => _AiChatFabState();
}

class _AiChatFabState extends State<AiChatFab> {
  static const _size = 60.0;
  static const _margin = 12.0;

  var _dragging = false;

  /// The label beside the button: on for a few seconds the first time the button shows, then it folds away.
  var _hint = false;
  Timer? _hintTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final hub = CustomerScope.of(context).hub;
    if (!hub.aiFabHintShown) {
      hub.aiFabHintShown = true;
      _hint = true;
      _hintTimer = Timer(const Duration(seconds: 6), () {
        if (mounted) setState(() => _hint = false);
      });
    }
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hub = CustomerScope.of(context).hub;
    return LayoutBuilder(
      builder: (context, box) {
        final maxX = (box.maxWidth - _size - _margin).clamp(_margin, 1e9);
        final maxY = (box.maxHeight - _size - _margin).clamp(_margin, 1e9);
        double left(double share) => _margin + share * (maxX - _margin);
        double top(double share) => _margin + share * (maxY - _margin);
        final x = left(hub.aiFabX.clamp(0.0, 1.0));
        final y = top(hub.aiFabY.clamp(0.0, 1.0));

        void move(Offset delta) {
          final nx = (x + delta.dx).clamp(_margin, maxX);
          final ny = (y + delta.dy).clamp(_margin, maxY);
          setState(() {
            _dragging = true;
            hub.aiFabX = maxX == _margin
                ? 1
                : (nx - _margin) / (maxX - _margin);
            hub.aiFabY = maxY == _margin
                ? 1
                : (ny - _margin) / (maxY - _margin);
          });
        }

        void settle() {
          setState(() {
            _dragging = false;
            hub.aiFabX = hub.aiFabX < 0.5 ? 0 : 1;
          });
        }

        final onRight = x > (maxX + _margin) / 2;
        return Stack(
          children: [
            // The label sits on the inner side of the button, so it never runs off the screen.
            Positioned(
              top: y + (_size - 34) / 2,
              left: onRight ? null : x + _size + 4,
              right: onRight ? box.maxWidth - x + 4 : null,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _hint && !_dragging ? 1 : 0,
                  duration: const Duration(milliseconds: 250),
                  child: const _FabHint(),
                ),
              ),
            ),
            AnimatedPositioned(
              duration: _dragging
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              left: x,
              top: y,
              child: GestureDetector(
                onPanUpdate: (d) => move(d.delta),
                onPanEnd: (_) => settle(),
                onPanCancel: settle,
                child: _FabButton(onTap: () => openAiChatSheet(context, hub)),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The «Chat» tag that stays on the button.
class _ChatTag extends StatelessWidget {
  const _ChatTag();

  @override
  Widget build(BuildContext context) => Container(
    height: 20,
    alignment: Alignment.center,
    padding: const EdgeInsets.symmetric(horizontal: 9),
    decoration: BoxDecoration(
      color: AppColors.secondaryContainer,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: AppColors.surface, width: 1.5),
    ),
    child: const Text(
      'Chat',
      style: TextStyle(
        color: AppColors.onSecondaryContainer,
        fontSize: 11,
        height: 1,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

/// A small speech label that tells a new person what the round button is.
class _FabHint extends StatelessWidget {
  const _FabHint();

  @override
  Widget build(BuildContext context) => Container(
    height: 34,
    alignment: Alignment.center,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    decoration: BoxDecoration(
      color: AppColors.primary,
      borderRadius: BorderRadius.circular(17),
      boxShadow: const [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 8,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: const Text(
      'Hỏi AI',
      style: TextStyle(
        color: AppColors.onPrimary,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

/// The assistant's round icon (a smiling coffee cup that is also a speech bubble); screen readers still hear "Hỏi AI".
const aiChatIconAsset = 'assets/images/ai_chat_icon.webp';

/// The picture's near-black brown is lifted to the app's own brown and the cream and gold stay as they are, so the button sits in the
/// same palette as the cards instead of being the darkest thing on the page. The file itself is untouched.
const _lighterBrown = ColorFilter.matrix(<double>[
  0.69, 0, 0, 0, 78, //
  0, 0.78, 0, 0, 55, //
  0, 0, 0.83, 0, 40, //
  0, 0, 0, 1, 0, //
]);

/// The assistant's round icon at [size]; every place that shows the assistant uses this one widget.
class AiChatIcon extends StatelessWidget {
  const AiChatIcon({required this.size, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => ColorFiltered(
    colorFilter: _lighterBrown,
    child: Image.asset(
      aiChatIconAsset,
      width: size,
      height: size,
      cacheWidth: (size * 3).round(),
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    ),
  );
}

class _FabButton extends StatelessWidget {
  const _FabButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Hỏi AI',
      child: Tooltip(
        message: 'Hỏi AI',
        child: DecoratedBox(
          key: const ValueKey('ai-chat-fab'),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Color(0x40000000),
                blurRadius: 12,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: const Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  AiChatIcon(size: 64),
                  // A small tag under the cup, so the button reads as a chat even after the «Hỏi AI» label has folded away.
                  Positioned(bottom: -6, child: _ChatTag()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Share of the screen width the chat panel takes (it is a full-width sheet).
const double aiChatPanelWidthFactor = 1.0;

Future<void> openAiChatSheet(BuildContext context, CustomerHub hub) {
  // A rounded sheet rising from the bottom; tapping the dimmed page above closes it.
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
        alignment: Alignment.bottomCenter,
        child: GestureDetector(
          onTap: () {},
          child: Container(
            key: const ValueKey('ai-chat-panel'),
            width:
                MediaQuery.sizeOf(sheetContext).width * aiChatPanelWidthFactor,
            clipBehavior: Clip.antiAlias,
            decoration: const BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              boxShadow: [
                BoxShadow(
                  color: Color(0x40000000),
                  blurRadius: 24,
                  offset: Offset(0, -4),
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
    // About 72% of the screen, and never taller than what the keyboard leaves free.
    final height = (screen * 0.72).clamp(0.0, screen - bottom - 48).toDouble();
    final canSend =
        _menuReady &&
        !_pending &&
        _cooldown == 0 &&
        _input.text.trim().isNotEmpty;
    final busy = !_menuReady || _pending || _cooldown > 0;

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SizedBox(
        height: height,
        child: Column(
          children: [
            _ChatHeader(
              subtitle: branch == null || branch.isEmpty
                  ? 'Gợi ý món theo menu đang bán'
                  : branch,
              onClose: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                itemCount: _messages.length + (_pending ? 1 : 0),
                itemBuilder: (context, i) {
                  if (_pending && i == _messages.length) {
                    return const _TypingBubble();
                  }
                  return _Bubble(message: _messages[i]);
                },
              ),
            ),
            Container(
              decoration: const BoxDecoration(
                color: AppColors.surfaceContainerLowest,
                border: Border(
                  top: BorderSide(color: AppColors.outlineVariant),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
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
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: AiChatService.quickPrompts.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, i) {
                        final q = AiChatService.quickPrompts[i];
                        return ActionChip(
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          backgroundColor: AppColors.primaryFixed,
                          disabledColor: AppColors.surfaceContainer,
                          side: BorderSide.none,
                          shape: const StadiumBorder(),
                          label: Text(
                            q,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                          onPressed: busy ? null : () => _send(q),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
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
                          style: const TextStyle(fontSize: 14.5),
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: 'Hỏi về món...',
                            hintStyle: const TextStyle(
                              color: AppColors.outline,
                            ),
                            filled: true,
                            fillColor: AppColors.surfaceContainerLow,
                            isDense: true,
                            border: _pill(AppColors.outlineVariant),
                            enabledBorder: _pill(AppColors.outlineVariant),
                            focusedBorder: _pill(AppColors.primaryContainer),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 46,
                        height: 46,
                        child: FilledButton(
                          key: const ValueKey('ai-chat-send'),
                          onPressed: canSend ? () => _send(_input.text) : null,
                          style: FilledButton.styleFrom(
                            shape: const CircleBorder(),
                            padding: EdgeInsets.zero,
                            backgroundColor: AppColors.primaryContainer,
                            foregroundColor: AppColors.onPrimary,
                            disabledBackgroundColor:
                                AppColors.surfaceContainerHigh,
                            disabledForegroundColor: AppColors.outline,
                          ),
                          child: _cooldown > 0
                              ? Text(
                                  '${_cooldown}s',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                )
                              : const Icon(
                                  Icons.arrow_upward_rounded,
                                  semanticLabel: 'Gửi',
                                ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Chỉ gợi ý món của chi nhánh đang xem. Giá cuối do hệ thống tính.',
                    textAlign: TextAlign.center,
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

  OutlineInputBorder _pill(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(26),
    borderSide: BorderSide(color: color),
  );
}

/// Brown header with the assistant avatar, its name and the branch it answers for.
class _ChatHeader extends StatelessWidget {
  const _ChatHeader({required this.subtitle, required this.onClose});

  final String subtitle;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.primaryContainer],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              const _AiAvatar(size: 40),
              Positioned(
                right: -1,
                bottom: -1,
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: const Color(0xFF3DDC84),
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.primary, width: 2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Trợ lý AICOS',
                  style: TextStyle(
                    color: AppColors.onPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.primaryFixed,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            key: const ValueKey('ai-chat-close'),
            tooltip: 'Đóng',
            color: AppColors.onPrimary,
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }
}

class _AiAvatar extends StatelessWidget {
  const _AiAvatar({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return AiChatIcon(size: size);
  }
}

/// Three bouncing dots while the assistant is writing its answer.
class _TypingBubble extends StatefulWidget {
  const _TypingBubble();

  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang soạn câu trả lời',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const _AiAvatar(size: 28),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: _aiBubbleDecoration,
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Container(
                        width: 7,
                        height: 7,
                        margin: EdgeInsets.only(right: i == 2 ? 0 : 5),
                        decoration: BoxDecoration(
                          color: AppColors.primaryContainer.withValues(
                            alpha: 0.35 + 0.65 * _wave(i),
                          ),
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 0..1 pulse of dot [i], each one a third of a cycle behind the previous.
  double _wave(int i) {
    final t = (_c.value - i / 3) % 1.0;
    return t < 0.5 ? t * 2 : (1 - t) * 2;
  }
}

const _aiBubbleDecoration = BoxDecoration(
  color: AppColors.surfaceContainerLowest,
  border: Border.fromBorderSide(BorderSide(color: AppColors.outlineVariant)),
  borderRadius: BorderRadius.only(
    topLeft: Radius.circular(18),
    topRight: Radius.circular(18),
    bottomRight: Radius.circular(18),
    bottomLeft: Radius.circular(4),
  ),
);

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});
  final AiChatMessage message;

  @override
  Widget build(BuildContext context) {
    final mine = message.role == 'user';
    final failed = message.failed;
    final maxWidth = MediaQuery.sizeOf(context).width * 0.78;

    final decoration = mine
        ? const BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.primaryContainer, AppColors.primary],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(4),
            ),
          )
        : failed
        ? const BoxDecoration(
            color: AppColors.errorContainer,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomRight: Radius.circular(18),
              bottomLeft: Radius.circular(4),
            ),
          )
        : _aiBubbleDecoration;

    final bubble = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: decoration,
      child: Text(
        message.text,
        style: TextStyle(
          color: mine
              ? AppColors.onPrimary
              : failed
              ? AppColors.onErrorContainer
              : AppColors.onSurface,
          fontSize: 14.5,
          height: 1.4,
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: mine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!mine) ...[const _AiAvatar(size: 28), const SizedBox(width: 8)],
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Column(
                crossAxisAlignment: mine
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: [
                  bubble,
                  for (final s in message.suggestions) _SuggestionCard(s: s),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A dish the assistant recommends: icon, name, price and why it fits.
class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({required this.s});

  final AiSuggestion s;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        border: Border.all(color: AppColors.primaryFixed, width: 1.5),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.primaryFixed,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.coffee_rounded,
              size: 20,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${s.name} · ${formatVnd(s.price)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: AppColors.onSurface,
                  ),
                ),
                if (s.reason.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    s.reason,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.35,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
