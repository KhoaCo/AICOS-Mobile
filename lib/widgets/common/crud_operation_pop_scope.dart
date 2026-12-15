import 'package:flutter/material.dart';

/// Leaving a screen never cancels a command already sent to Backend.
class CrudOperationPopScope extends StatefulWidget {
  const CrudOperationPopScope({
    required this.busy,
    required this.dirty,
    required this.uncertain,
    required this.child,
    super.key,
  });

  final bool busy, dirty, uncertain;
  final Widget child;

  @override
  State<CrudOperationPopScope> createState() => _CrudOperationPopScopeState();
}

class _CrudOperationPopScopeState extends State<CrudOperationPopScope> {
  bool _allowPop = false, _asking = false;

  Future<void> _leave() async {
    if (widget.busy || _asking) return;
    _asking = true;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => CrudDiscardDialog(uncertain: widget.uncertain),
      );
      if (confirmed != true || !mounted) return;
      setState(() => _allowPop = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context);
      });
    } finally {
      _asking = false;
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !widget.busy && (_allowPop || !widget.dirty && !widget.uncertain),
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _leave();
    },
    child: widget.child,
  );
}

class CrudDiscardDialog extends StatelessWidget {
  const CrudDiscardDialog({
    this.uncertain = false,
    this.reloading = false,
    super.key,
  });
  final bool uncertain, reloading;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(uncertain ? 'Kết quả chưa xác minh' : 'Bỏ thay đổi chưa lưu?'),
    content: SingleChildScrollView(
      child: Text(
        uncertain
            ? 'Hệ thống có thể đã nhận yêu cầu. Đóng màn hình không hủy tác vụ. Khi quay lại, cần xác minh đúng yêu cầu cũ trước khi thao tác tiếp.'
            : reloading
            ? 'Tải lại sẽ thay nội dung đang nhập bằng dữ liệu hệ thống. Thao tác này không sửa đơn hàng hoặc hóa đơn.'
            : 'Nội dung đang nhập chưa được gửi. Thoát sẽ bỏ nội dung này, không thay đổi đơn hàng hoặc hóa đơn.',
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Ở lại'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, true),
        child: Text(
          uncertain
              ? 'Đóng và kiểm tra sau'
              : reloading
              ? 'Bỏ thay đổi và tải lại'
              : 'Bỏ thay đổi và thoát',
        ),
      ),
    ],
  );
}
