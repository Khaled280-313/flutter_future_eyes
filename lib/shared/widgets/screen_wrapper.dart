import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/services/tts_service.dart';

/// غلاف الشاشة — يوفر بنية موحدة وقراءة صوتية تلقائية
/// Screen wrapper providing consistent layout and auto-TTS on screen open
class ScreenWrapper extends StatefulWidget {
  final String screenTitle;
  final String ttsAnnouncement;
  final Widget child;
  final bool showAppBar;

  const ScreenWrapper({
    super.key,
    required this.screenTitle,
    required this.ttsAnnouncement,
    required this.child,
    this.showAppBar = true,
  });

  @override
  State<ScreenWrapper> createState() => _ScreenWrapperState();
}

class _ScreenWrapperState extends State<ScreenWrapper> {
  @override
  void initState() {
    super.initState();
    // Auto-speak screen description when opened
    WidgetsBinding.instance.addPostFrameCallback((_) {
      TtsService().speak(widget.ttsAnnouncement);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primaryBlack,
      appBar: widget.showAppBar
          ? AppBar(
              title: Semantics(
                header: true,
                label: widget.screenTitle,
                child: Text(widget.screenTitle),
              ),
              backgroundColor: AppTheme.primaryBlack,
              foregroundColor: AppTheme.primaryWhite,
              elevation: 0,
              centerTitle: true,
            )
          : null,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.spacingMedium),
          child: widget.child,
        ),
      ),
    );
  }
}
