import 'package:flutter/material.dart';

import '../../controllers/customer_session_controller.dart';
import '../../navigation/app_router.dart';
import '../../repositories/customer_repository.dart';
import '../../theme/app_theme.dart';
import '../../widgets/customer/customer_common.dart';

/// "Tài khoản": profile (name, phone, taste for suggestions), change brand, password reset, sign out, delete personal data.
class CustomerAccountScreen extends StatefulWidget {
  const CustomerAccountScreen({
    required this.session,
    required this.onChangeBrand,
    required this.onSignOut,
    super.key,
  });

  final CustomerSessionController session;
  final VoidCallback onChangeBrand;
  final VoidCallback onSignOut;

  @override
  State<CustomerAccountScreen> createState() => _CustomerAccountScreenState();
}

class _CustomerAccountScreenState extends State<CustomerAccountScreen> {
  late final _name = TextEditingController(
    text: widget.session.account?.fullName,
  );
  late final _phone = TextEditingController(
    text: widget.session.account?.phone,
  );
  late final _taste = TextEditingController(
    text: widget.session.account?.taste,
  );
  var _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _taste]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final account = widget.session.account;
    if (account == null) return;
    setState(() => _saving = true);
    final saved = await widget.session.repository.updateProfile(
      account.copyWith(
        fullName: _name.text.trim(),
        phone: _phone.text.trim(),
        taste: _taste.text.trim(),
      ),
    );
    widget.session.updateAccount(saved);
    if (!mounted) return;
    setState(() => _saving = false);
    showCustomerMessage(context, 'Đã lưu hồ sơ.');
  }

  Future<void> _erase() async {
    final password = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Xóa dữ liệu cá nhân?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Tài khoản bị ẩn danh và đăng xuất. Không hoàn tác được. Nhập mật khẩu để xác nhận.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Mật khẩu'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Xóa dữ liệu'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await widget.session.repository.eraseMyData(password.text);
      widget.onSignOut();
    } on CustomerException catch (e) {
      if (mounted) showCustomerMessage(context, e.message, error: true);
    } finally {
      password.dispose();
    }
  }

  InputDecoration _field(String label) => InputDecoration(
    labelText: label,
    filled: true,
    fillColor: AppColors.surfaceContainerLowest,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
  );

  @override
  Widget build(BuildContext context) {
    final account = widget.session.account;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: AppColors.primaryFixed,
              child: Text(
                (account?.fullName ?? '?').characters.first,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    account?.fullName ?? '',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    account?.email ?? '',
                    style: const TextStyle(color: AppColors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
        const CustomerSectionTitle(
          'Hồ sơ',
          padding: EdgeInsets.only(top: 20, bottom: 8),
        ),
        TextField(controller: _name, decoration: _field('Họ và tên')),
        const SizedBox(height: 10),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: _field('Số điện thoại'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _taste,
          maxLines: 2,
          decoration: _field('Khẩu vị (dùng để gợi ý món)'),
        ),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: _saving ? null : _save,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primaryContainer,
            minimumSize: const Size.fromHeight(46),
          ),
          child: Text(_saving ? 'Đang lưu...' : 'Lưu hồ sơ'),
        ),
        const SizedBox(height: 16),
        _tile(
          Icons.storefront_outlined,
          'Đổi quán',
          widget.session.brand?.name,
          widget.onChangeBrand,
        ),
        _tile(
          Icons.lock_reset,
          'Đổi / quên mật khẩu',
          null,
          () => Navigator.pushNamed(context, AppRoutes.customerForgotPassword),
        ),
        _tile(Icons.logout, 'Đăng xuất', null, widget.onSignOut),
        _tile(
          Icons.delete_forever_outlined,
          'Xóa dữ liệu cá nhân',
          null,
          _erase,
          danger: true,
        ),
      ],
    );
  }

  Widget _tile(
    IconData icon,
    String title,
    String? subtitle,
    VoidCallback onTap, {
    bool danger = false,
  }) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: danger ? AppColors.error : AppColors.primary),
    title: Text(
      title,
      style: TextStyle(
        color: danger ? AppColors.error : AppColors.onSurface,
        fontWeight: FontWeight.w600,
      ),
    ),
    subtitle: subtitle == null ? null : Text(subtitle),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}
