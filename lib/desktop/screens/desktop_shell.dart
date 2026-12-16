import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/desktop/aicos_logo_on_dark.dart';
import '../../widgets/desktop/desktop_state_views.dart';
import '../../widgets/desktop/cashier_main_board.dart';
import '../../widgets/desktop/cashier_nav.dart';
import '../../widgets/desktop/barista_board.dart';
import '../../widgets/desktop/barista_nav.dart';
import '../../widgets/desktop/pos_board.dart';
import '../desktop_auth.dart';
import '../desktop_layout.dart';
import '../desktop_session.dart';
import '../desktop_settings_info.dart';
import '../desktop_style.dart';
import '../desktop_workbench.dart';

/// Frame of the signed-in app: workspace navigation, branch, user and sign-out. Wide windows get a sidebar, medium ones a compact rail,
/// narrow ones a drawer. Only workspaces the role allows are listed, and the body is chosen from the session, never from a local flag.
class DesktopShell extends StatelessWidget {
  const DesktopShell({
    required this.session,
    required this.workbench,
    super.key,
  });

  final DesktopSession session;
  final DesktopWorkbench workbench;

  Future<void> _signOut(BuildContext context) async {
    final cart = workbench.pos?.menu.cart.isNotEmpty == true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Đăng xuất?'),
        content: Text(
          cart
              ? 'Giỏ hàng chưa gửi sẽ bị bỏ. Đơn đã gửi đến Bar không bị ảnh hưởng.'
              : 'Bạn sẽ quay về màn hình đăng nhập.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Ở lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
    if (ok == true) await session.signOut();
  }

  void _select(DesktopWorkspace workspace) {
    if (session.select(workspace) && workspace == DesktopWorkspace.barista) {
      // New orders from the Cashier workspace arrive as tickets: read again when the Bar is opened.
      workbench.kds?.load();
    }
  }

  Widget _body(
    BuildContext context,
    DesktopWorkspace workspace,
    DesktopSize size,
  ) {
    final pos = workbench.pos;
    final kds = workbench.kds;
    return switch (workspace) {
      DesktopWorkspace.cashier when pos != null => PosBoard(controller: pos),
      DesktopWorkspace.cashier when workbench.cashier != null =>
        CashierMainBoard(
          controller: workbench.cashier!,
          realtime: workbench.cashierRealtime,
          user: session.user,
          sectionsInSidebar: size != DesktopSize.compact,
          info: DesktopSettingsInfo.fromBuild(),
          onSignOut: () => _signOut(context),
        ),
      DesktopWorkspace.barista when kds != null => BaristaBoard(
        kds: kds,
        schedule: workbench.baristaSchedule,
        section: workbench.baristaSection,
        onSelect: workbench.showBaristaSection,
        sectionsInSidebar: size != DesktopSize.compact,
        realtime: workbench.kdsRealtime,
      ),
      _ => DesktopMessageView(
        icon: Icons.link_off,
        title: '${workspace.label} chưa nối API thật trên Windows',
        message:
            'Đăng nhập bằng máy chủ đã hoạt động, nhưng luồng này chưa được tích hợp. Ứng dụng không tự chuyển sang dữ liệu Demo. Để xem bản Demo, chạy với AICOS_MAIN_API=false.',
      ),
    };
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      final user = session.user;
      final workspace = session.workspace;
      if (user == null || workspace == null || !user.can(workspace)) {
        return const SizedBox.shrink();
      }
      final size = DesktopSize.of(context);
      final nav = _Navigation(
        session: session,
        user: user,
        workspace: workspace,
        onSelect: (w) {
          _select(w);
          if (size == DesktopSize.compact) Navigator.maybePop(context);
        },
        onSignOut: () => _signOut(context),
        demo: session.gateway.isDemo,
        // Wide and medium windows list the Cashier and Barista sections in the sidebar; a narrow one keeps them as chips above the content.
        sections:
            workspace == DesktopWorkspace.cashier &&
                workbench.cashier != null &&
                size != DesktopSize.compact
            ? CashierSectionNav(controller: workbench.cashier!)
            : workspace == DesktopWorkspace.barista &&
                  workbench.baristaSchedule != null &&
                  size != DesktopSize.compact
            ? BaristaSectionNav(workbench: workbench)
            : null,
      );
      final body = KeyedSubtree(
        key: ValueKey(workspace),
        child: _body(context, workspace, size),
      );
      return switch (size) {
        DesktopSize.wide => Scaffold(
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: 260, child: nav),
              const VerticalDivider(width: 1),
              Expanded(child: body),
            ],
          ),
        ),
        DesktopSize.medium => Scaffold(
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: 200, child: nav),
              const VerticalDivider(width: 1),
              Expanded(child: body),
            ],
          ),
        ),
        DesktopSize.compact => Scaffold(
          appBar: AppBar(
            title: Text(workspace.label),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(24),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6, left: 16, right: 16),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    user.branchName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ),
          ),
          drawer: Drawer(child: SafeArea(child: nav)),
          body: body,
        ),
      };
    },
  );
}

/// The dark sidebar: brand, the workspaces the role allows, the sections of the Cashier workspace (wide and medium windows), the signed-in
/// person and sign-out. It scrolls when the window is short, so sign-out is always reachable.
class _Navigation extends StatelessWidget {
  const _Navigation({
    required this.session,
    required this.user,
    required this.workspace,
    required this.onSelect,
    required this.onSignOut,
    required this.demo,
    this.sections,
  });

  final DesktopSession session;
  final DesktopUser user;
  final DesktopWorkspace workspace;
  final ValueChanged<DesktopWorkspace> onSelect;
  final VoidCallback onSignOut;
  final bool demo;

  /// The Cashier sections as items, when the window has room for them (otherwise they are chips above the content).
  final Widget? sections;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: DesktopColors.sidebar,
    child: SafeArea(
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: box.maxHeight - 28 > 0 ? box.maxHeight - 28 : 0,
            ),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The brand artwork redrawn for the dark sidebar: no white tile, the brown parts in the sidebar's cream.
                  const Center(child: AicosLogoOnDark(width: 108)),
                  const SizedBox(height: 6),
                  const Center(
                    child: Text(
                      'Smart Coffee Chain',
                      style: TextStyle(
                        fontSize: 11,
                        color: DesktopColors.sidebarMuted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      DesktopChip(
                        demo ? 'DEMO' : 'MÁY CHỦ',
                        color: demo
                            ? AppColors.secondaryContainer
                            : AppColors.tertiaryFixed,
                        onColor: demo
                            ? AppColors.onSecondaryContainer
                            : AppColors.tertiary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.storefront_outlined,
                        size: 16,
                        color: DesktopColors.sidebarMuted,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          user.branchName,
                          key: const Key('desktop-branch'),
                          style: const TextStyle(
                            fontSize: 13,
                            color: DesktopColors.sidebarText,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  for (final w in user.orderedWorkspaces)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Material(
                        color: w == workspace && sections == null
                            ? DesktopColors.sidebarSelected
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          key: Key('desktop-nav-${w.name}'),
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => onSelect(w),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  w.icon,
                                  size: 20,
                                  color: DesktopColors.sidebarText,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    w.label,
                                    style: TextStyle(
                                      fontWeight: w == workspace
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: DesktopColors.sidebarText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (sections != null) ...[
                    const Divider(
                      height: 24,
                      color: DesktopColors.sidebarDivider,
                    ),
                    sections!,
                  ],
                  const Spacer(),
                  const Divider(
                    height: 24,
                    color: DesktopColors.sidebarDivider,
                  ),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: DesktopColors.sidebarSelected,
                        child: Text(
                          user.name.trim().isEmpty
                              ? '?'
                              : user.name.trim()[0].toUpperCase(),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: DesktopColors.sidebarText,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.name,
                              key: const Key('desktop-user'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: DesktopColors.sidebarText,
                              ),
                            ),
                            Text(
                              user.roleLabel,
                              style: const TextStyle(
                                fontSize: 12,
                                color: DesktopColors.sidebarMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    key: const Key('desktop-logout'),
                    onPressed: onSignOut,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: DesktopColors.sidebarText,
                      side: const BorderSide(color: DesktopColors.sidebarMuted),
                    ),
                    icon: const Icon(Icons.logout, size: 18),
                    label: const Text('Đăng xuất'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
