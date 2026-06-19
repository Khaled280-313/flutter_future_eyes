import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/services/haptic_service.dart';

/// زر عملاق — مصمم للمكفوفين بمساحة لمس واسعة
/// Giant accessible button with large touch area for blind users
class GiantButton extends StatelessWidget {
  final String text;
  final String semanticLabel;
  final String? semanticHint;
  final VoidCallback onPressed;
  final IconData? icon;
  final Color? backgroundColor;
  final Color? textColor;
  final bool isLoading;

  const GiantButton({
    super.key,
    required this.text,
    required this.semanticLabel,
    required this.onPressed,
    this.semanticHint,
    this.icon,
    this.backgroundColor,
    this.textColor,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = backgroundColor ?? AppTheme.primaryWhite;
    final fgColor = textColor ?? AppTheme.primaryBlack;

    return Semantics(
      label: semanticLabel,
      hint: semanticHint ?? 'انقر مرتين للتفعيل',
      button: true,
      enabled: !isLoading,
      child: GestureDetector(
        onTap: () {
          if (!isLoading) {
            HapticService().mediumTap();
            onPressed();
          }
        },
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(
            minHeight: AppTheme.buttonMinHeight,
          ),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(AppTheme.buttonBorderRadius),
            border: Border.all(
              color: fgColor,
              width: AppTheme.buttonBorderWidth,
            ),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spacingLarge,
            vertical: AppTheme.spacingMedium,
          ),
          child: Center(
            child: isLoading
                ? SizedBox(
                    width: 48,
                    height: 48,
                    child: CircularProgressIndicator(
                      strokeWidth: 4,
                      color: fgColor,
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, size: 48, color: fgColor),
                        const SizedBox(width: AppTheme.spacingSmall),
                      ],
                      Flexible(
                        child: Text(
                          text,
                          style: TextStyle(
                            fontSize: AppTheme.fontSizeLarge,
                            fontWeight: FontWeight.bold,
                            color: fgColor,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
