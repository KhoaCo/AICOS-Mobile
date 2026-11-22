import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class LoginInputField extends StatelessWidget {
  const LoginInputField({
    required this.label,
    required this.controller,
    required this.hint,
    required this.icon,
    required this.action,
    this.trailingLabel,
    this.trailingColor = AppColors.outline,
    this.iconColor = AppColors.outline,
    this.obscureText = false,
    this.suffix,
    this.onSubmitted,
    super.key,
  });

  final String label;
  final String? trailingLabel;
  final Color trailingColor;
  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final Color iconColor;
  final bool obscureText;
  final Widget? suffix;
  final TextInputAction action;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(
          label: label,
          trailingLabel: trailingLabel,
          trailingColor: trailingColor,
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          textInputAction: action,
          onFieldSubmitted: onSubmitted,
          validator: _requiredValidator,
          style: const TextStyle(
            color: AppColors.onSurface,
            fontSize: 14,
            height: 20 / 14,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              color: AppColors.outline.withValues(alpha: .6),
              fontSize: 14,
            ),
            prefixIcon: Icon(icon, size: 20, color: iconColor),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 40,
              minHeight: 48,
            ),
            suffixIcon: suffix,
            suffixIconConstraints: const BoxConstraints(
              minWidth: 44,
              minHeight: 44,
            ),
            filled: true,
            fillColor: AppColors.surfaceContainerLow,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 14,
            ),
            border: _border(),
            enabledBorder: _border(),
            focusedBorder: _border(),
            errorBorder: _border(AppColors.error),
            focusedErrorBorder: _border(AppColors.error, 1.5),
            errorStyle: const TextStyle(
              color: AppColors.error,
              fontSize: 11,
              height: 14 / 11,
            ),
          ),
        ),
      ],
    );
  }

  static String? _requiredValidator(String? value) {
    return value == null || value.trim().isEmpty ? 'Không được để trống' : null;
  }

  static OutlineInputBorder _border([Color? color, double width = 1]) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: color == null
          ? BorderSide.none
          : BorderSide(color: color, width: width),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({
    required this.label,
    required this.trailingLabel,
    required this.trailingColor,
  });

  final String label;
  final String? trailingLabel;
  final Color trailingColor;

  @override
  Widget build(BuildContext context) {
    final isShiftLabel = trailingLabel == 'Ca Sáng';
    return OverflowBar(
      alignment: MainAxisAlignment.spaceBetween,
      overflowAlignment: OverflowBarAlignment.end,
      spacing: 8,
      overflowSpacing: 4,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.primary,
            fontSize: 12,
            height: 16 / 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (trailingLabel != null) ...[
          Text(
            trailingLabel!,
            style: TextStyle(
              color: trailingColor,
              fontFamily: isShiftLabel ? 'SpaceGrotesk' : 'BeVietnamPro',
              fontSize: 11,
              fontWeight: isShiftLabel ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ],
    );
  }
}
