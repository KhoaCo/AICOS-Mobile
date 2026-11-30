import 'package:flutter/material.dart';

/// What a manager decided for a cup whose custody ran out.
class CupResolution {
  const CupResolution(this.action, this.evidence, this.reason);

  /// `resolve` (the cup reached the guest) or `reprepare` (make it again).
  final String action;

  /// One value from the fixed evidence list the Backend accepts for this action.
  final String evidence;
  final String reason;
}

/// Manager-only. Each choice carries evidence the manager actually established; "chưa rõ" can never mean "đã giao".
class MainCupResolutionSheet extends StatefulWidget {
  const MainCupResolutionSheet({required this.cupLabel, super.key});
  final String cupLabel;

  @override
  State<MainCupResolutionSheet> createState() => _MainCupResolutionSheetState();
}

class _MainCupResolutionSheetState extends State<MainCupResolutionSheet> {
  static const _choices = <String, List<(String, String)>>{
    'resolve': [
      ('SeenServed', 'Tôi thấy khách đã nhận ly'),
      ('CustomerConfirmed', 'Khách xác nhận đã nhận ly'),
    ],
    'reprepare': [
      ('LostOrSpilled', 'Ly bị đổ, hỏng hoặc mất'),
      ('Unknown', 'Chưa rõ ly ở đâu'),
    ],
  };
  static const _reasonPresets = [
    'Khách đã nhận ly',
    'Ly bị đổ, pha lại',
    'Không thấy ly, pha lại',
  ];
  final _reason = TextEditingController();
  String _action = 'resolve';
  String? _evidence;

  @override
  void initState() {
    super.initState();
    _reason.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  bool get _valid {
    final reason = _reason.text.trim();
    return _evidence != null && reason.length >= 5 && reason.length <= 250;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          16 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Xử lý ${widget.cupLabel} quá hạn',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Chỉ chọn điều bạn đã xác minh. Chưa rõ ly ở đâu thì pha lại, không ghi là đã giao.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              key: const ValueKey('cup-resolution-action'),
              segments: const [
                ButtonSegment(value: 'resolve', label: Text('Đã giao khách')),
                ButtonSegment(value: 'reprepare', label: Text('Pha lại')),
              ],
              selected: {_action},
              onSelectionChanged: (value) => setState(() {
                _action = value.single;
                _evidence = null;
              }),
            ),
            const SizedBox(height: 8),
            const Text(
              'Bằng chứng',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            RadioGroup<String>(
              groupValue: _evidence,
              onChanged: (v) => setState(() => _evidence = v),
              child: Column(
                children: [
                  for (final (value, label) in _choices[_action]!)
                    RadioListTile<String>(
                      key: ValueKey('cup-evidence-$value'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(label),
                      value: value,
                    ),
                ],
              ),
            ),
            Wrap(
              spacing: 6,
              children: [
                for (final preset in _reasonPresets)
                  ActionChip(
                    label: Text(preset),
                    onPressed: () => setState(() => _reason.text = preset),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('cup-resolution-reason'),
              controller: _reason,
              maxLength: 250,
              minLines: 2,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Lý do (5–250 ký tự)',
                border: OutlineInputBorder(),
              ),
            ),
            FilledButton(
              key: const ValueKey('cup-resolution-submit'),
              onPressed: _valid
                  ? () => Navigator.pop(
                      context,
                      CupResolution(_action, _evidence!, _reason.text.trim()),
                    )
                  : null,
              child: Text(
                _action == 'resolve' ? 'Ghi nhận đã giao' : 'Bắt đầu pha lại',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
