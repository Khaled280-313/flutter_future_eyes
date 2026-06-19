import 'package:flutter/material.dart';

/// أدوات مساعدة لإمكانية الوصول
/// Reusable accessibility helper widgets

/// يغلف أي ودجت بـ Semantics كامل
/// Wraps any widget with full Semantics annotation
class A11ySemantics extends StatelessWidget {
  final Widget child;
  final String label;
  final String? hint;
  final String? value;
  final bool isButton;
  final bool isHeader;
  final bool isTextField;
  final bool excludeSemantics;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const A11ySemantics({
    super.key,
    required this.child,
    required this.label,
    this.hint,
    this.value,
    this.isButton = false,
    this.isHeader = false,
    this.isTextField = false,
    this.excludeSemantics = false,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      hint: hint,
      value: value,
      button: isButton,
      header: isHeader,
      textField: isTextField,
      excludeSemantics: excludeSemantics,
      onTap: onTap,
      onLongPress: onLongPress,
      child: child,
    );
  }
}

/// يدمج عدة عناصر في عنصر واحد لقارئ الشاشة
/// Merges multiple widgets into one semantic node for screen readers
class A11yMerge extends StatelessWidget {
  final Widget child;

  const A11yMerge({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: child,
    );
  }
}

/// يجعل العنصر غير مرئي لقارئ الشاشة
/// Excludes widget from screen reader
class A11yExclude extends StatelessWidget {
  final Widget child;

  const A11yExclude({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: child,
    );
  }
}

/// يصنع حاوية قابلة للنقر مع وصف semantic كامل
/// Creates a tappable container with full semantic description
class A11yTappable extends StatelessWidget {
  final Widget child;
  final String label;
  final String? hint;
  final VoidCallback onTap;
  final VoidCallback? onDoubleTap;
  final VoidCallback? onLongPress;

  const A11yTappable({
    super.key,
    required this.child,
    required this.label,
    required this.onTap,
    this.hint,
    this.onDoubleTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      hint: hint,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        onDoubleTap: onDoubleTap,
        onLongPress: onLongPress,
        child: child,
      ),
    );
  }
}
