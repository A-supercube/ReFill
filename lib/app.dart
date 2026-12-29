import 'package:flutter/material.dart';

import 'models/resume_data.dart';
import 'models/resume_template.dart';
import 'screens/resume_studio_screen.dart';
import 'widgets/ai_assistant_pane.dart';

export 'models/resume_data.dart';
export 'models/resume_submission.dart';
export 'models/resume_template.dart';
export 'screens/resume_studio_screen.dart';
export 'services/ai_assistant.dart';
export 'services/resume_exporter.dart';
export 'services/resume_linter.dart';
export 'widgets/ai_assistant_pane.dart';
export 'widgets/refill_logo.dart';

class ReFillApp extends StatelessWidget {
  const ReFillApp({
    super.key,
    this.initialData,
    this.initialTemplate,
    this.onExport,
    this.onPickPhoto,
    this.onGenerateAiProposal,
  });

  final ResumeData? initialData;
  final ResumeTemplate? initialTemplate;
  final ResumeExportCallback? onExport;
  final ResumePhotoPickerCallback? onPickPhoto;
  final AiProposalGenerator? onGenerateAiProposal;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0F766E),
      brightness: Brightness.light,
    );

    return MaterialApp(
      title: 'ReFill — Resume Studio',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: const Color(0xFFF6F8F8),
        cardTheme: const CardThemeData(
          color: Colors.white,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
            side: BorderSide(color: Color(0xFFD5DFDD)),
          ),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF0F172A),
          elevation: 0,
          scrolledUnderElevation: 1,
          shape: Border(bottom: BorderSide(color: Color(0xFFD5DFDD))),
        ),
      ),
      home: ResumeStudioScreen(
        initialData: initialData,
        initialTemplate: initialTemplate,
        onExport: onExport,
        onPickPhoto: onPickPhoto,
        onGenerateAiProposal: onGenerateAiProposal,
      ),
    );
  }
}
