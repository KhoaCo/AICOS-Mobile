import 'package:flutter/material.dart';

import '../controllers/create_order_controller.dart';
import '../config/app_config.dart';
import '../models/order_creation_models.dart';
import '../models/table_model.dart';
import '../repositories/order_repository.dart';
import '../repositories/demo_takeaway_order_repository.dart';
import '../repositories/order_draft_repository.dart';
import '../repositories/demo_session_repository.dart';
import '../services/app_dependencies.dart';
import '../services/authenticated_api_client.dart';
import '../services/request_id_generator.dart';
import '../theme/app_theme.dart';
import '../widgets/create_order/cart_bottom_sheet.dart';
import '../widgets/create_order/create_order_header.dart';
import '../widgets/create_order/floating_cart_bar.dart';
import '../widgets/create_order/order_confirmation_sheet.dart';
import '../widgets/create_order/order_submission_dialog.dart';
import '../widgets/create_order/product_catalog.dart';
import '../widgets/create_order/product_customization_sheet.dart';
import '../widgets/create_order/takeaway_customer_sheet.dart';
import '../widgets/create_order/takeaway_submission_dialog.dart';
import 'table_detail_screen.dart';

enum _DraftExitAction { stay, saveAndLeave, discard }

class CreateOrderScreen extends StatefulWidget {
  const CreateOrderScreen({
    required this.tableCode,
    this.initialTable,
    this.orderRepository,
    super.key,
  });

  const CreateOrderScreen.takeaway({super.key})
    : tableCode = null,
      initialTable = null,
      orderRepository = null;

  final String? tableCode;
  final TableModel? initialTable;
  final OrderRepository? orderRepository;

  @override
  State<CreateOrderScreen> createState() => _CreateOrderScreenState();
}

class _CreateOrderScreenState extends State<CreateOrderScreen> {
  late final CreateOrderController _controller;
  late final OrderRepository _orders;
  final _takeawayOrders = DemoTakeawayOrderRepository.instance;
  final _drafts = OrderDraftRepository.instance;
  final _searchController = TextEditingController();
  late int _guestCount;
  var _isSubmitting = false;
  var _requestSequence = 0;
  var _allowPop = false;
  var _customerName = '';

  bool get _isTakeaway => widget.tableCode == null;
  String get _draftKey => widget.tableCode ?? 'TAKEAWAY';

  TableModel? get _table => widget.tableCode == null
      ? null
      : widget.initialTable ??
            AppDependencies.tables.findByCode(widget.tableCode!);

  @override
  void initState() {
    super.initState();
    _orders = widget.orderRepository ?? AppDependencies.orders;
    final table = _table;
    final draft = _drafts.findByTable(_draftKey);
    _guestCount =
        draft?.guestCount ??
        (table?.status == TableStatus.vacant ? 1 : table?.guestCount ?? 1);
    _controller = CreateOrderController(
      products: AppDependencies.productCatalog,
    );
    if (draft != null) _controller.restoreCart(draft.items);
    _controller.addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCatalog());
    if (draft != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showMessage('Đã khôi phục ${draft.items.length} món từ đơn nháp.');
      });
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_refresh);
    _controller.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _refresh() {
    _persistDraft();
    setState(() {});
  }

  Future<void> _loadCatalog() async {
    try {
      await _controller.loadCatalog();
    } on SessionExpiredException {
      _expireSession();
    }
  }

  void _expireSession() {
    DemoSessionRepository.instance.clear();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
  }

  void _persistDraft() {
    _drafts.save(
      tableCode: _draftKey,
      guestCount: _guestCount,
      items: _controller.cart,
    );
  }

  Future<void> _handleBackAttempt() async {
    if (_allowPop || _isSubmitting || _controller.cart.isEmpty) {
      if (mounted) Navigator.pop(context);
      return;
    }
    final action = await showDialog<_DraftExitAction>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bạn đang có đơn nháp'),
        content: Text(
          'Giỏ hiện có ${_controller.totalQuantity} món. Bạn muốn lưu lại để tiếp tục sau hay xóa đơn nháp?',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, _DraftExitAction.stay),
            child: const Text('Ở lại'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, _DraftExitAction.discard),
            child: const Text('Xóa nháp'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, _DraftExitAction.saveAndLeave),
            child: const Text('Lưu nháp & thoát'),
          ),
        ],
      ),
    );
    if (!mounted || action == null || action == _DraftExitAction.stay) return;
    if (action == _DraftExitAction.discard) {
      _drafts.delete(_draftKey);
      _controller.clearCart();
    } else {
      _persistDraft();
    }
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  Future<void> _openCustomization(Product product, [CartItem? initial]) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => ProductCustomizationSheet(
        product: product,
        allowedToppings: _controller.allowedToppings(product),
        initialItem: initial,
        onSave: (item) {
          if (initial == null) {
            _controller.addItem(item);
          } else {
            _controller.updateItem(initial.id, item);
          }
          Navigator.pop(sheetContext);
          _showMessage(
            initial == null
                ? 'Đã thêm ${item.quantity}x ${item.product.name} vào giỏ'
                : 'Đã cập nhật món trong giỏ.',
          );
        },
      ),
    );
  }

  Future<void> _openCart() async {
    final table = _table;
    if ((!_isTakeaway && table == null) || _controller.cart.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => CartBottomSheet(
        table: table,
        controller: _controller,
        onEdit: (item) {
          Navigator.pop(sheetContext);
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _openCustomization(item.product, item),
          );
        },
        onConfirm: () {
          Navigator.pop(sheetContext);
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _openConfirmation(),
          );
        },
        isTakeaway: _isTakeaway,
      ),
    );
  }

  Future<void> _openConfirmation() async {
    final table = _table;
    if ((!_isTakeaway && table == null) || _controller.cart.isEmpty) return;
    if (_isTakeaway) {
      final customerName = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        builder: (_) => TakeawayCustomerSheet(initialName: _customerName),
      );
      if (customerName == null || !mounted) return;
      _customerName = customerName;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      isDismissible: !_isSubmitting,
      enableDrag: !_isSubmitting,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => OrderConfirmationSheet(
        table: table,
        guestCount: _guestCount,
        items: _controller.cart,
        isSubmitting: _isSubmitting,
        onBack: () {
          Navigator.pop(sheetContext);
          WidgetsBinding.instance.addPostFrameCallback((_) => _openCart());
        },
        onSubmit: () => _submitOrder(sheetContext),
        isTakeaway: _isTakeaway,
        customerName: _customerName,
      ),
    );
  }

  Future<void> _submitOrder(BuildContext sheetContext) async {
    if (_isSubmitting) return;
    final table = _table;
    if ((!_isTakeaway && table == null) ||
        _controller.cart.isEmpty ||
        (!_isTakeaway && table!.status == TableStatus.cleaning)) {
      return;
    }
    _isSubmitting = true;
    final requestId = AppConfig.apiMode
        ? RequestIdGenerator.next()
        : '${widget.tableCode}-${_requestSequence++}';
    final items = List<CartItem>.of(_controller.cart);
    final guestCount = _guestCount;
    Navigator.pop(sheetContext);
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;
    if (_isTakeaway) {
      await _submitTakeaway(items);
      return;
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => OrderSubmissionDialog(
        submit: () async {
          late final OrderSubmissionResult result;
          try {
            result = await _orders.submit(
              tableCode: widget.tableCode!,
              guestCount: guestCount,
              items: items,
              requestId: requestId,
            );
          } on SessionExpiredException {
            _expireSession();
            throw const OrderSubmissionException(
              'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
            );
          }
          if (mounted) _controller.clearCart();
          _drafts.delete(_draftKey);
          return result;
        },
        onViewDetails: (result) {
          _isSubmitting = false;
          Navigator.pop(dialogContext);
          if (AppConfig.apiMode) {
            Navigator.popUntil(
              context,
              (route) => route.settings.name == '/tables' || route.isFirst,
            );
          } else {
            Navigator.pushReplacement<void, void>(
              context,
              MaterialPageRoute(
                builder: (_) => TableDetailScreen(tableCode: result.tableCode),
              ),
            );
          }
        },
        onBackToTables: (_) {
          _isSubmitting = false;
          Navigator.pop(dialogContext);
          Navigator.popUntil(
            context,
            (route) => route.settings.name == '/tables' || route.isFirst,
          );
        },
        onCloseFailure: () {
          _isSubmitting = false;
          Navigator.pop(dialogContext);
          WidgetsBinding.instance.addPostFrameCallback((_) => _openCart());
        },
      ),
    );
    _isSubmitting = false;
  }

  Future<void> _submitTakeaway(List<CartItem> items) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => TakeawaySubmissionDialog(
        submit: () async {
          final order = await _takeawayOrders.submit(
            customerName: _customerName,
            items: items,
          );
          if (mounted) _controller.clearCart();
          _drafts.delete(_draftKey);
          return order;
        },
        onCompleted: (_) {
          _isSubmitting = false;
          Navigator.pop(dialogContext);
          Navigator.pop(context);
        },
        onCloseFailure: () {
          _isSubmitting = false;
          Navigator.pop(dialogContext);
          WidgetsBinding.instance.addPostFrameCallback((_) => _openCart());
        },
      ),
    );
    _isSubmitting = false;
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check, color: AppColors.tertiaryFixed, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(message)),
            ],
          ),
          behavior: SnackBarBehavior.fixed,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final table = _table;
    if (!_isTakeaway && table == null) {
      return const Scaffold(body: Center(child: Text('Không tìm thấy bàn.')));
    }
    if (!_isTakeaway && table!.status == TableStatus.cleaning) {
      return Scaffold(
        appBar: AppBar(title: Text('Bàn ${table.code}')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Bàn đang chờ dọn. Hãy xác nhận dọn xong trước khi tạo đơn mới.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    return PopScope(
      canPop: _allowPop || _isSubmitting || _controller.cart.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBackAttempt();
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        body: Column(
          children: [
            CreateOrderHeader(
              table: table,
              guestCount: _guestCount,
              onBack: _handleBackAttempt,
              onGuestChanged: (value) {
                setState(() => _guestCount = value);
                _persistDraft();
              },
              isTakeaway: _isTakeaway,
            ),
            Expanded(
              child: ProductCatalog(
                controller: _controller,
                searchController: _searchController,
                onProductSelected: _openCustomization,
                onRetry: _loadCatalog,
              ),
            ),
          ],
        ),
        bottomNavigationBar: _controller.cart.isEmpty
            ? null
            : FloatingCartBar(
                quantity: _controller.totalQuantity,
                total: _controller.totalPrice,
                onTap: _openCart,
              ),
      ),
    );
  }
}
