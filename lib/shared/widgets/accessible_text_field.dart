import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

/// حقل إدخال كبير — مصمم للمكفوفين
/// Large accessible text field with full Semantics for blind users
class AccessibleTextField extends StatelessWidget {
  final String label;
  final String semanticLabel;
  final String? hint;
  final TextEditingController controller;
  final TextInputType keyboardType;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final bool autofocus;

  const AccessibleTextField({
    super.key,
    required this.label,
    required this.semanticLabel,
    required this.controller,
    this.hint,
    this.keyboardType = TextInputType.text,
    this.errorText,
    this.onChanged,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      hint: hint ?? 'انقر مرتين للكتابة',
      textField: true,
      value: controller.text.isNotEmpty ? controller.text : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Label above field
          Text(
            label,
            style: const TextStyle(
              fontSize: AppTheme.fontSizeMedium,
              fontWeight: FontWeight.bold,
              color: AppTheme.primaryWhite,
            ),
          ),
          const SizedBox(height: AppTheme.spacingSmall),
          // Text field
          TextField(
            controller: controller,
            keyboardType: keyboardType,
            autofocus: autofocus,
            onChanged: onChanged,
            style: const TextStyle(
              fontSize: AppTheme.fontSizeMedium,
              color: AppTheme.primaryWhite,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              hintText: hint,
              errorText: errorText,
              // Override to ensure extra large size
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppTheme.spacingMedium,
                vertical: AppTheme.spacingMedium,
              ),
            ),
            textDirection: TextDirection.rtl,
          ),
        ],
      ),
    );
  }
}
