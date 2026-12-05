import 'package:flutter/material.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/customer_models.dart';
import '../../repositories/customer/main_engage_repository.dart';
import '../../theme/app_theme.dart';
import '../../widgets/customer/customer_state_views.dart';
import '../../utils/telex_input_formatter.dart';

/// "Khẩu vị tại quán này", the same form as the website's profile: sugar level, ice level and a note. The shop uses it as the default when
/// the member orders. Toppings saved on the website are kept untouched.
class CustomerPreferencesScreen extends StatefulWidget {
  const CustomerPreferencesScreen({required this.hub, super.key});
  final CustomerHub hub;

  @override
  State<CustomerPreferencesScreen> createState() =>
      _CustomerPreferencesScreenState();
}

class _CustomerPreferencesScreenState extends State<CustomerPreferencesScreen> {
  static const _sugarSteps = [0, 30, 50, 70, 100];
  static const _ice = [
    ('', 'Chưa chọn'),
    ('NoIce', 'Không đá'),
    ('Less', 'Ít đá'),
    ('Normal', 'Bình thường'),
  ];

  final _notes = TextEditingController();
  TastePreferences? _loaded;
  String? _error;
  int? _sugar;
  String _iceValue = '';
  var _saving = false;

  MainEngageRepository get _repo => widget.hub.engage!;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final p = await _repo.preferences();
      if (!mounted) return;
      setState(() {
        _loaded = p;
        _sugar = p.sugarPercent;
        _iceValue = p.ice ?? '';
        _notes.text = p.notes ?? '';
      });
    } on CustomerApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _repo.savePreferences(
        TastePreferences(
          sugarPercent: _sugar,
          ice: _iceValue.isEmpty ? null : _iceValue,
          favoriteToppings: _loaded?.favoriteToppings ?? const [],
          notes: _notes.text,
        ),
      );
      if (mounted) showCustomerMessage(context, 'Đã lưu khẩu vị.');
    } on CustomerApiException catch (e) {
      if (mounted) showCustomerMessage(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _chips<T>({
    required String label,
    required List<(T, String)> options,
    required T value,
    required ValueChanged<T> onChanged,
    required String keyPrefix,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (v, text) in options)
            ChoiceChip(
              key: ValueKey('$keyPrefix-$v'),
              label: Text(text),
              selected: v == value,
              onSelected: _saving ? null : (_) => onChanged(v),
            ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final loaded = _loaded;
    // A level saved earlier that is not one of the usual steps (say 40%) stays on the list so it is not lost, as on the website.
    final steps = [
      ..._sugarSteps,
      if (loaded?.sugarPercent != null &&
          !_sugarSteps.contains(loaded!.sugarPercent))
        loaded.sugarPercent!,
    ]..sort();
    return Scaffold(
      appBar: AppBar(title: const Text('Khẩu vị')),
      body: SafeArea(
        child: _error != null && loaded == null
            ? CustomerErrorView(message: _error!, onRetry: _load)
            : loaded == null
            ? const CustomerLoadingView()
            : CustomerContentBox(
                maxWidth: 640,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      'Khẩu vị tại ${widget.hub.context.brand?.name ?? 'quán này'}. Quán dùng khẩu vị này làm mặc định khi bạn chọn món.',
                      style: const TextStyle(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _chips<int?>(
                      label: 'Mức đường',
                      keyPrefix: 'sugar',
                      options: [
                        (null, 'Chưa chọn'),
                        for (final n in steps) (n, '$n%'),
                      ],
                      value: _sugar,
                      onChanged: (v) => setState(() => _sugar = v),
                    ),
                    const SizedBox(height: 16),
                    _chips<String>(
                      label: 'Mức đá',
                      keyPrefix: 'ice',
                      options: _ice,
                      value: _iceValue,
                      onChanged: (v) => setState(() => _iceValue = v),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      key: const ValueKey('pref-notes'),
                      inputFormatters: const [TelexInputFormatter()],
                      controller: _notes,
                      enabled: !_saving,
                      maxLength: 500,
                      decoration: const InputDecoration(
                        labelText: 'Ghi chú',
                        hintText: 'Ví dụ: ít ngọt, không ống hút',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      key: const ValueKey('pref-save'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: _saving ? null : _save,
                      child: Text(_saving ? 'Đang lưu…' : 'Lưu khẩu vị'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
