import 'package:flutter/material.dart';

import '../../controllers/customer_session_controller.dart';
import '../../models/customer_models.dart';
import '../../navigation/app_router.dart';
import '../../repositories/customer_repository.dart';
import '../../theme/app_theme.dart';
import '../../widgets/customer/brand_picker_view.dart';
import '../../widgets/customer/customer_common.dart';
import '../../widgets/customer/table_scan_sheet.dart';
import 'customer_account_screen.dart';
import 'customer_loyalty_screen.dart';
import 'customer_menu_screen.dart';
import 'customer_notifications_screen.dart';
import 'customer_orders_screen.dart';

/// The member app: pick a brand first, then tabs Đặt món (takeaway), Đơn của tôi, Tích điểm, Thông báo, Tài khoản.
/// "Quét QR" in the header orders at a table with points and vouchers.
class CustomerShellScreen extends StatefulWidget {
  const CustomerShellScreen({required this.session, super.key});

  final CustomerSessionController session;

  @override
  State<CustomerShellScreen> createState() => _CustomerShellScreenState();
}

class _CustomerShellScreenState extends State<CustomerShellScreen> {
  var _tab = 0;
  List<CustomerBranch> _branches = const [];
  CustomerBranch? _branch;

  CustomerSessionController get _session => widget.session;
  CustomerRepository get _repo => _session.repository;

  @override
  void initState() {
    super.initState();
    if (_session.brand != null) _loadBranches();
  }

  Future<void> _pickBrand(CustomerBrand brand) async {
    await _session.chooseBrand(brand);
    await _loadBranches();
  }

  Future<void> _loadBranches() async {
    final branches = await _repo.branches(_session.brand!.code);
    if (!mounted) return;
    setState(() {
      _branches = branches;
      _branch = branches.where((b) => b.isOpen).firstOrNull;
      _tab = 0;
    });
  }

  Future<void> _changeBranch() async {
    final branch = await showModalBottomSheet<CustomerBranch>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          const Text(
            'Chi nhánh nhận hàng',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          for (final b in _branches)
            ListTile(
              contentPadding: EdgeInsets.zero,
              enabled: b.isOpen,
              selected: b.id == _branch?.id,
              leading: const Icon(Icons.storefront_outlined),
              title: Text(b.isOpen ? b.name : '${b.name} (tạm đóng)'),
              subtitle: Text(
                '${b.address} · ${b.openingTime}-${b.closingTime}',
              ),
              onTap: () => Navigator.pop(sheet, b),
            ),
        ],
      ),
    );
    if (branch != null) setState(() => _branch = branch);
  }

  Future<void> _scanTable() async {
    final code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => TableScanSheet(demoTables: _repo.demoTableCodes),
    );
    if (code == null || !mounted) return;
    try {
      final table = await _session.scanTable(code);
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => CustomerMenuScreen(
            session: _session,
            mode: CustomerMenuMode.table,
            branch: table.branch,
          ),
        ),
      );
      _session.leaveTable();
    } on CustomerException catch (e) {
      if (mounted) showCustomerMessage(context, e.message, error: true);
    }
  }

  void _signOut() {
    _session.signOut();
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.login,
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final brand = _session.brand;
    if (brand == null) {
      return Scaffold(
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          surfaceTintColor: Colors.transparent,
          title: Text(
            'Xin chào, ${_session.account?.fullName ?? ''}',
            style: const TextStyle(fontSize: 16),
          ),
          actions: [
            TextButton(onPressed: _signOut, child: const Text('Đăng xuất')),
          ],
        ),
        body: SafeArea(
          child: BrandPickerView(repository: _repo, onPicked: _pickBrand),
        ),
      );
    }
    final branch = _branch;
    final pages = [
      branch == null
          ? const CustomerEmptyState(
              icon: Icons.store_mall_directory_outlined,
              title: 'Quán chưa có chi nhánh đang mở',
            )
          : CustomerMenuScreen(
              session: _session,
              mode: CustomerMenuMode.takeaway,
              branch: branch,
              embedded: true,
              onBranchTap: _changeBranch,
            ),
      CustomerOrdersScreen(session: _session, active: _tab == 1),
      CustomerLoyaltyScreen(repository: _repo, active: _tab == 2),
      CustomerNotificationsScreen(repository: _repo, active: _tab == 3),
      CustomerAccountScreen(
        session: _session,
        onChangeBrand: () async {
          _session.signOutOfBrand();
          setState(() => _branch = null);
        },
        onSignOut: _signOut,
      ),
    ];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              brand.name,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
            ),
            Text(
              const [
                'Đặt mang đi',
                'Đơn của tôi',
                'Tích điểm',
                'Thông báo',
                'Tài khoản',
              ][_tab],
              style: const TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            key: const Key('member-scan'),
            onPressed: _scanTable,
            icon: const Icon(Icons.qr_code_scanner, size: 20),
            label: const Text('Quét QR bàn'),
          ),
        ],
      ),
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        height: 68,
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primaryFixed,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.local_cafe_outlined),
            selectedIcon: Icon(Icons.local_cafe),
            label: 'Đặt món',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Đơn hàng',
          ),
          NavigationDestination(
            icon: Icon(Icons.stars_outlined),
            selectedIcon: Icon(Icons.stars),
            label: 'Tích điểm',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_outlined),
            selectedIcon: Icon(Icons.notifications),
            label: 'Thông báo',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Tài khoản',
          ),
        ],
      ),
    );
  }
}
