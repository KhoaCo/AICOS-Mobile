import 'package:flutter/material.dart';

import '../../models/main_branch.dart';
import '../../theme/app_theme.dart';

class LoginBranchSelector extends StatelessWidget {
  const LoginBranchSelector({
    required this.branches,
    required this.selectedId,
    required this.loading,
    required this.enabled,
    required this.error,
    required this.onChanged,
    required this.onRetry,
    super.key,
  });

  final List<MainBranch> branches;
  final String? selectedId;
  final bool loading;
  final bool enabled;
  final String? error;
  final ValueChanged<String?> onChanged;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Chi nhánh làm việc',
        style: TextStyle(
          color: AppColors.primary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 6),
      DropdownButtonFormField<String>(
        key: ValueKey(selectedId),
        initialValue: selectedId,
        isExpanded: true,
        hint: Text(loading ? 'Đang tải chi nhánh...' : 'Chọn chi nhánh'),
        decoration: InputDecoration(
          filled: true,
          fillColor: AppColors.surfaceContainerLow,
          prefixIcon: const Icon(Icons.storefront_outlined, size: 20),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
        ),
        items: branches
            .map(
              (branch) => DropdownMenuItem(
                value: branch.id,
                child: Text(branch.name, overflow: TextOverflow.ellipsis),
              ),
            )
            .toList(),
        onChanged: enabled && !loading && error == null ? onChanged : null,
        validator: (value) =>
            value == null ? 'Vui lòng chọn chi nhánh làm việc.' : null,
      ),
      if (loading) ...[
        const SizedBox(height: 6),
        const LinearProgressIndicator(minHeight: 2),
      ],
      if (error != null) ...[
        const SizedBox(height: 4),
        Text(
          error!,
          style: const TextStyle(color: AppColors.error, fontSize: 12),
        ),
        TextButton.icon(
          onPressed: enabled && !loading ? onRetry : null,
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Tải lại chi nhánh'),
        ),
      ],
    ],
  );
}
