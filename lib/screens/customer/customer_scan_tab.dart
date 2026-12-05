import 'package:flutter/material.dart';

import '../../controllers/customer/customer_context_controller.dart';
import '../../controllers/customer/customer_hub.dart';
import '../../repositories/customer/customer_demo_fixtures.dart';
import '../../theme/app_theme.dart';
import '../../widgets/customer/customer_product_flow.dart';
import '../../widgets/customer/customer_scope.dart';
import '../../widgets/customer/customer_state_views.dart';
import '../../widgets/customer/customer_tab_header.dart';
import '../../widgets/customer/customer_table_banner.dart';
import 'indoor_map_screen.dart';
import 'qr_scanner_page.dart';

/// QR tab. With the real Backend the guest scans the QR code stuck on the table with the camera, or types/pastes it when there is no camera
/// or no permission; the server decides whether the table exists and can take orders. Demo accepts labelled QR fixtures or typed codes,
/// validated by the same repository rules (branch, expiry, OPEN, no checkout lock); it has no camera.
class CustomerScanTab extends StatefulWidget {
  const CustomerScanTab({super.key});

  @override
  State<CustomerScanTab> createState() => _CustomerScanTabState();
}

class _CustomerScanTabState extends State<CustomerScanTab> {
  final _code = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _scan(CustomerHub hub, String code) async {
    if (code.trim().isEmpty) {
      setState(() => _error = 'Hãy nhập hoặc chọn một mã QR.');
      return;
    }
    setState(() => _error = null);
    final outcome = await hub.context.scan(code);
    if (!mounted) return;
    switch (outcome) {
      case ScanAccepted():
        await _accepted(hub, outcome);
      case ScanFailed():
        setState(() => _error = outcome.message);
      case ScanBlocked():
        await _dialog(
          'Chưa thể đổi bàn',
          outcome.message,
          icon: Icons.lock_outline,
        );
      case ScanNeedsConfirm():
        final ok = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(
              outcome.brand != null
                  ? 'Chuyển sang ${outcome.brand!.name}?'
                  : outcome.otherBranch
                  ? 'Chuyển sang ${outcome.branch.name}?'
                  : 'Chuyển sang bàn ${outcome.session.tableCode}?',
            ),
            content: Text(
              '${hub.context.session == null ? 'Bạn đang xem ${[?hub.context.brand?.name, ?hub.context.branch?.name].join(' · ')}. ' : 'Bạn đang ở bàn ${hub.context.session!.tableCode}. '}'
              'Bàn mới: ${[outcome.session.tableCode, if (outcome.session.floorLabel.isNotEmpty) outcome.session.floorLabel, ?outcome.brand?.name, outcome.branch.name].join(' · ')}.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(
                  hub.context.session == null ? 'Huỷ' : 'Giữ bàn hiện tại',
                ),
              ),
              FilledButton(
                key: const ValueKey('scan-confirm-switch'),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(
                  hub.context.session == null ? 'Vào bàn này' : 'Chuyển bàn',
                ),
              ),
            ],
          ),
        );
        if (ok == true && mounted) {
          final result = hub.context.confirmScan(outcome);
          if (result is ScanAccepted) {
            await _accepted(hub, result);
          } else if (result is ScanBlocked) {
            await _dialog('Chưa thể đổi bàn', result.message);
          }
        }
    }
  }

  Future<void> _openCamera(CustomerHub hub) async {
    final launcher = hub.scanLauncher ?? openQrScannerPage;
    final raw = await launcher(context);
    if (raw == null || !mounted) return;
    await _scan(hub, raw);
  }

  Future<void> _accepted(CustomerHub hub, ScanAccepted outcome) async {
    final pending = hub.orders.pendingSelection;
    final scope = CustomerScope.of(context);
    _code.clear();
    if (pending == null) {
      // Straight to the menu to order, and say exactly where the guest is: which table, in which area, of which branch.
      final branch = hub.context.branch?.name;
      final place = [
        outcome.session.placeLabel,
        ?branch,
      ].where((part) => part.isNotEmpty).join(' · ');
      scope.goToTab(CustomerTab.menu);
      showCustomerMessage(
        context,
        'Đã nhận bàn ${outcome.session.tableCode}${place.isEmpty ? '' : ' · $place'}. Chọn món để đặt.',
      );
      return;
    }
    // The restored product page is the feedback; a snackbar would cover its "Thêm vào giỏ" button.
    // Back to the drink the guest was looking at, with the same choices; nothing is added until they confirm.
    scope.goToTab(CustomerTab.menu);
    if (!mounted) return;
    await openProductSheet(
      context,
      hub,
      pending.product,
      initial: pending,
      restoringDraft: true,
    );
  }

  Future<void> _dialog(String title, String message, {IconData? icon}) =>
      showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: icon == null ? null : Icon(icon, color: AppColors.primary),
          title: Text(title),
          content: Text(message),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Đã hiểu'),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final scope = CustomerScope.of(context);
    final hub = scope.hub;
    // The server is asked what it can do after the first frame: listen, so the tab turns on by itself when the answer comes.
    return ListenableBuilder(
      listenable: hub.context,
      builder: (context, _) => _content(context, scope, hub),
    );
  }

  Widget _content(BuildContext context, CustomerScope scope, CustomerHub hub) {
    if (!hub.repository.capabilities.scan) {
      return Column(
        children: [
          CustomerTabHeader(title: 'Quét QR bàn'),
          Expanded(
            child: CustomerEmptyView(
              icon: Icons.qr_code_scanner,
              title: 'Quét QR chưa khả dụng',
              message:
                  'Đặt món bằng QR chưa khả dụng ở bản này. Bạn vẫn xem được thực đơn; khi muốn gọi món, vui lòng báo nhân viên tại quán.',
            ),
          ),
        ],
      );
    }
    return ListenableBuilder(
      listenable: Listenable.merge([hub.context, hub.orders]),
      builder: (context, _) {
        final ctx = hub.context;
        final pending = hub.orders.pendingSelection;
        return CustomerContentBox(
          maxWidth: 760,
          child: ListView(
            key: const PageStorageKey('customer-scan'),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.zero,
            children: [
              CustomerTabHeader(
                title: 'Quét QR bàn',
                showDemo: hub.isDemo,
                subtitle: 'Mã QR trên bàn mở phiên gọi món của bạn',
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CustomerTableBanner(
                      controller: ctx,
                      onMap: ctx.session == null
                          ? null
                          : () => openIndoorMap(context, hub),
                    ),
                    if (ctx.session != null) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          key: const ValueKey('leave-table'),
                          onPressed: () {
                            if (!ctx.leaveTable()) {
                              _dialog(
                                'Chưa thể rời bàn',
                                'Bạn đang có giỏ hàng hoặc đơn ở bàn ${ctx.session!.tableCode}.',
                                icon: Icons.lock_outline,
                              );
                            }
                          },
                          icon: const Icon(Icons.logout, size: 18),
                          label: const Text('Rời bàn'),
                        ),
                      ),
                    ],
                    if (pending != null) ...[
                      const SizedBox(height: 10),
                      _PendingCard(
                        name: pending.product.name,
                        onClear: () => hub.orders.rememberSelection(null),
                      ),
                    ],
                    const SizedBox(height: 14),
                    if (hub.isDemo)
                      const _CameraGate()
                    else
                      FilledButton(
                        key: const ValueKey('scan-camera'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                        ),
                        onPressed: ctx.scanning ? null : () => _openCamera(hub),
                        // The label may wrap: at large text on a narrow phone it must never overflow.
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.photo_camera_outlined),
                            SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Quét mã QR bằng camera',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 14),
                    TextField(
                      key: const ValueKey('scan-code'),
                      controller: _code,
                      textInputAction: TextInputAction.go,
                      onSubmitted: (value) => _scan(hub, value),
                      decoration: InputDecoration(
                        labelText: 'Nhập mã QR',
                        hintText: hub.isDemo
                            ? 'AICOS-DEMO-Q3-T05'
                            : 'Dán đường dẫn hoặc mã trên bàn',
                        prefixIcon: const Icon(Icons.keyboard_outlined),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      key: const ValueKey('scan-submit'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: ctx.scanning
                          ? null
                          : () => _scan(hub, _code.text),
                      icon: const Icon(Icons.qr_code_scanner),
                      label: Text(
                        ctx.scanning ? 'Đang kiểm tra…' : 'Kiểm tra mã',
                      ),
                    ),
                    if (ctx.scanning)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: LinearProgressIndicator(),
                      ),
                    if (_error != null)
                      Container(
                        key: const ValueKey('scan-error'),
                        margin: const EdgeInsets.only(top: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.errorContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.error_outline,
                              color: AppColors.onErrorContainer,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '$_error\nBàn hiện tại của bạn không bị thay đổi.',
                                style: const TextStyle(
                                  color: AppColors.onErrorContainer,
                                  fontSize: 13,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (hub.isDemo) ...[
                      const SizedBox(height: 18),
                      const Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Mã QR mẫu',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          DemoBadge(label: 'DEMO'),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Chọn một mã mẫu để thử luồng; đây không phải QR thật.',
                        style: TextStyle(
                          color: AppColors.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final fixture in CustomerDemoFixtures.qrFixtures)
                        Card(
                          elevation: 0,
                          color: Colors.white,
                          child: ListTile(
                            key: ValueKey('qr-${fixture.code}'),
                            enabled: !ctx.scanning,
                            onTap: () => _scan(hub, fixture.code),
                            minVerticalPadding: 8,
                            leading: const Icon(
                              Icons.qr_code_2,
                              color: AppColors.primary,
                            ),
                            title: Text(
                              fixture.label,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text('${fixture.hint}\n${fixture.code}'),
                            isThreeLine: true,
                          ),
                        ),
                    ],
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CameraGate extends StatelessWidget {
  const _CameraGate();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(14),
    ),
    child: const Row(
      children: [
        Icon(Icons.no_photography_outlined, color: AppColors.outline),
        SizedBox(width: 10),
        Expanded(
          child: Text(
            'Quét bằng camera chưa được bật (cần duyệt plugin và quyền camera). '
            'Bạn vẫn có thể nhập mã hoặc dùng mã mẫu bên dưới.',
            style: TextStyle(
              color: AppColors.onSurfaceVariant,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ),
      ],
    ),
  );
}

class _PendingCard extends StatelessWidget {
  const _PendingCard({required this.name, required this.onClear});
  final String name;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
    decoration: BoxDecoration(
      color: AppColors.secondaryFixed,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        const Icon(Icons.bookmark_outline, color: AppColors.secondary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Món bạn đang chọn: $name. Sau khi quét, món và tùy chọn sẽ hiện lại để bạn xác nhận.',
            style: const TextStyle(fontSize: 12, height: 1.35),
          ),
        ),
        IconButton(
          tooltip: 'Bỏ lựa chọn',
          onPressed: onClear,
          icon: const Icon(Icons.close),
        ),
      ],
    ),
  );
}
