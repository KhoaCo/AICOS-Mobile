import 'package:flutter/material.dart';

import '../../controllers/customer/customer_context_controller.dart';
import '../../models/customer/customer_models.dart';
import '../../theme/app_theme.dart';
import 'customer_state_views.dart';
import '../../utils/telex_input_formatter.dart';

/// Edit name, phone and birthday of the signed-in customer (kept in the app session in Demo).
Future<void> showProfileEditSheet(
  BuildContext context,
  CustomerContextController controller,
) => showCustomerSheet<void>(
  context,
  builder: (_) => _EditSheet(controller: controller),
);

class _EditSheet extends StatefulWidget {
  const _EditSheet({required this.controller});
  final CustomerContextController controller;

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  final _form = GlobalKey<FormState>();
  late final CustomerIdentity _identity = widget.controller.identity!;
  late final _name = TextEditingController(text: _identity.displayName);
  late final _phone = TextEditingController(text: _identity.phone);
  late DateTime? _birthday = _identity.birthday;
  var _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pickBirthday() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthday ?? DateTime(2000),
      firstDate: DateTime(1940),
      lastDate: DateTime.now(),
      // No `locale:` here: the app ships no Vietnamese Material strings, and asking for them makes the picker throw
      // "No MaterialLocalizations found" (a red error screen). The buttons are worded in Vietnamese instead.
      helpText: 'Chọn ngày sinh',
      cancelText: 'Hủy',
      confirmText: 'Chọn',
    );
    if (picked != null) setState(() => _birthday = picked);
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.controller.updateProfile(
        name: _name.text.trim(),
        phone: _phone.text.trim(),
        birthday: _birthday,
      );
      if (mounted) Navigator.pop(context);
    } on CustomerApiException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        20,
        18,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Sửa hồ sơ',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('profile-name'),
              inputFormatters: const [TelexInputFormatter()],
              controller: _name,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Họ và tên',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Nhập họ và tên.' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              key: const ValueKey('profile-phone'),
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Số điện thoại',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                return digits.length < 9 || digits.length > 11
                    ? 'Số điện thoại chưa hợp lệ.'
                    : null;
              },
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const ValueKey('profile-birthday'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: _pickBirthday,
              icon: const Icon(Icons.cake_outlined),
              label: Text(
                _birthday == null
                    ? 'Chọn ngày sinh'
                    : 'Ngày sinh: ${_birthday!.day.toString().padLeft(2, '0')}/${_birthday!.month.toString().padLeft(2, '0')}/${_birthday!.year}',
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              key: const ValueKey('profile-save'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Đang lưu…' : 'Lưu'),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _error!,
                  key: const ValueKey('profile-error'),
                  style: const TextStyle(color: AppColors.error, fontSize: 13),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
