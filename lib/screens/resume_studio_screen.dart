import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../models/resume_data.dart';
import '../models/resume_submission.dart';
import '../models/resume_template.dart';
import '../services/ai_assistant.dart';
import '../services/resume_exporter.dart';
import '../services/resume_linter.dart';
import '../widgets/ai_assistant_pane.dart';
import '../widgets/refill_logo.dart';
import '../widgets/resume_preview.dart';
import '../widgets/template_gallery.dart';

typedef ResumeExportCallback = Future<Uri?> Function(
  ResumeData data,
  ResumeTemplate template,
  ExportFormat format,
);

typedef PickedProfilePhoto = ({
  Uint8List bytes,
  String name,
  String mimeType,
});

typedef ResumePhotoPickerCallback = Future<PickedProfilePhoto?> Function();

class ResumeStudioScreen extends StatefulWidget {
  const ResumeStudioScreen({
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
  State<ResumeStudioScreen> createState() => _ResumeStudioScreenState();
}

class _ResumeStudioScreenState extends State<ResumeStudioScreen> {
  late ResumeData _data;
  late ResumeTemplate _selectedTemplate;
  final Set<TemplateCategory> _activeCategories = {};
  IssueCategory? _issueFilter;
  int _activeTab = 0; // 0: Templates, 1: Details, 2: AI, 3: Review, 4: Preview (narrow)
  int _idCounter = 100;
  bool _isExporting = false;
  int _formVersion = 0;
  AiConnectionConfig? _aiConnection;

  @override
  void initState() {
    super.initState();
    _data = widget.initialData ?? ResumeData.sample();
    _selectedTemplate = widget.initialTemplate ?? kResumeTemplates.first;
  }

  String _nextId(String prefix) => '$prefix-${++_idCounter}';

  void _replaceData(ResumeData next, {bool bumpFormVersion = false}) {
    setState(() {
      _data = next;
      if (bumpFormVersion) {
        _formVersion++;
      }
    });
  }

  void _toggleCategory(TemplateCategory category) {
    setState(() {
      if (_activeCategories.contains(category)) {
        _activeCategories.remove(category);
      } else {
        _activeCategories.add(category);
      }
    });
  }

  Future<void> _importPlainTextResume() async {
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: 'Import a plain-text resume (.txt or .md)',
        type: FileType.custom,
        allowedExtensions: const ['txt', 'md'],
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final decoded = utf8.decode(bytes, allowMalformed: true).trim();
      if (decoded.isEmpty) {
        _showMessage('The selected file appears to be empty.');
        return;
      }

      final tokens = await extractTokens(decoded);
      final lines = decoded
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();

      final emailMatch =
          RegExp(r'[^\s@]+@[^\s@]+\.[^\s@]{2,}').firstMatch(decoded);
      final phoneMatch =
          RegExp(r'(\+?\d[\d\s\-().]{6,}\d)').firstMatch(decoded);

      final firstLine = lines.isNotEmpty ? lines.first : _data.fullName;
      final remainingLines = lines.length > 1 ? lines.sublist(1) : <String>[];

      _replaceData(
        _data.copyWith(
          fullName: _data.fullName.trim().isEmpty ? firstLine : _data.fullName,
          email: _data.email.trim().isEmpty
              ? (emailMatch?.group(0) ?? '')
              : _data.email,
          phone: _data.phone.trim().isEmpty
              ? (phoneMatch?.group(0) ?? '')
              : _data.phone,
          summary: remainingLines.isNotEmpty
              ? remainingLines.take(5).join(' ')
              : decoded,
        ),
        bumpFormVersion: true,
      );

      _showMessage(
        'Imported "${picked.name}" (${tokens.length} words). Review and organize details in the Details tab.',
      );
      setState(() {
        _activeTab = 1;
      });
    } catch (error) {
      _showMessage('Could not import file: $error');
    }
  }

  String _photoMimeFromExtension(String? ext) {
    switch (ext?.toLowerCase()) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'webp':
        return 'image/webp';
      default:
        return 'image/png';
    }
  }

  Future<void> _pickProfilePhoto() async {
    try {
      PickedProfilePhoto? photo;
      if (widget.onPickPhoto != null) {
        photo = await widget.onPickPhoto!();
      } else {
        final picked = await FilePicker.pickFile(
          dialogTitle: 'Choose a profile photo',
          type: FileType.custom,
          allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
        );
        if (picked == null) return;
        final bytes = await picked.readAsBytes();
        photo = (
          bytes: bytes,
          name: picked.name,
          mimeType: _photoMimeFromExtension(picked.extension),
        );
      }

      if (photo == null) return;
      if (photo.bytes.length > 5 * 1024 * 1024) {
        _showMessage(
          'Photo is larger than 5 MB — consider a smaller image so exports stay fast.',
        );
        return;
      }

      _replaceData(
        _data.copyWith(
          photoBytes: photo.bytes,
          photoName: photo.name,
          photoMimeType: photo.mimeType,
        ),
      );
      _showMessage('Added photo "${photo.name}".');
    } catch (error) {
      _showMessage('Could not load photo: $error');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _openExportDialog() async {
    final issues = analyzeResume(_data);
    final errorCount =
        issues.where((i) => i.severity == IssueSeverity.error).length;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Export Resume'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Template: ${_selectedTemplate.name}\n'
                    'Clean selectable text with neutral metadata and zero AI watermarks.',
                    style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(
                          color: Theme.of(dialogContext)
                              .colorScheme
                              .onSurfaceVariant,
                        ),
                  ),
                  if (errorCount > 0) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(dialogContext)
                            .colorScheme
                            .errorContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 18,
                            color: Theme.of(dialogContext)
                                .colorScheme
                                .onErrorContainer,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '$errorCount ${errorCount == 1 ? 'error' : 'errors'} found in Review. You can still export now.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Theme.of(dialogContext)
                                    .colorScheme
                                    .onErrorContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  for (final format in ExportFormat.values)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: OutlinedButton(
                        key: Key('export-${format.name}'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          alignment: Alignment.centerLeft,
                        ),
                        onPressed: _isExporting
                            ? null
                            : () async {
                                Navigator.of(dialogContext).pop();
                                await _runExport(format);
                              },
                        child: Row(
                          children: [
                            Icon(
                              _formatIcon(format),
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    format.label,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    format.description,
                                    style: Theme.of(dialogContext)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: Theme.of(dialogContext)
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.download_outlined, size: 18),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  IconData _formatIcon(ExportFormat format) {
    switch (format) {
      case ExportFormat.pdf:
        return Icons.picture_as_pdf_outlined;
      case ExportFormat.docx:
        return Icons.article_outlined;
      case ExportFormat.html:
        return Icons.code_outlined;
      case ExportFormat.markdown:
        return Icons.text_snippet_outlined;
      case ExportFormat.text:
        return Icons.notes_outlined;
    }
  }

  Future<void> _runExport(ExportFormat format) async {
    setState(() {
      _isExporting = true;
    });
    try {
      final exporter = widget.onExport ?? saveExportedResume;
      final savedUri = await exporter(_data, _selectedTemplate, format);
      final fileName = '${_data.fileStem}.${format.extension}';
      if (savedUri != null) {
        _showMessage('Exported $fileName successfully.');
      } else {
        _showMessage('Export canceled or handled by browser ($fileName).');
      }
    } catch (error) {
      _showMessage('Could not export ${format.label}: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isExporting = false;
        });
      }
    }
  }

  Widget _buildTabButton({
    required int index,
    required IconData icon,
    required String label,
    int? badgeCount,
  }) {
    final theme = Theme.of(context);
    final selected = _activeTab == index;

    return Expanded(
      child: InkWell(
        key: Key('tab-${label.toLowerCase()}'),
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _activeTab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: selected
                ? theme.colorScheme.primaryContainer.withValues(alpha: 0.7)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected
                    ? theme.colorScheme.onPrimaryContainer
                    : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 13,
                    color: selected
                        ? theme.colorScheme.onPrimaryContainer
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (badgeCount != null && badgeCount > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.error,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActiveEditorPane(List<ResumeIssue> issues, {required bool showPreviewTab}) {
    final safeTab = (!showPreviewTab && _activeTab == 4) ? 0 : _activeTab;

    return switch (safeTab) {
      0 => SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Choose a Template',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                'Filter by one or more categories (for example, Sleek + Modern). Your details stay intact when switching.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 14),
              TemplateGallery(
                selectedTemplate: _selectedTemplate,
                activeCategories: _activeCategories,
                onToggleCategory: _toggleCategory,
                onClearCategories: () => setState(_activeCategories.clear),
                onSelectTemplate: (template) {
                  setState(() {
                    _selectedTemplate = template;
                  });
                },
              ),
            ],
          ),
        ),
      1 => SingleChildScrollView(
          key: ValueKey('details-form-$_formVersion'),
          padding: const EdgeInsets.all(20),
          child: _DetailsForm(
            data: _data,
            onChanged: _replaceData,
            onAddExperience: () {
              _replaceData(
                _data.copyWith(
                  experiences: [
                    ..._data.experiences,
                    ExperienceEntry(id: _nextId('exp')),
                  ],
                ),
              );
            },
            onAddEducation: () {
              _replaceData(
                _data.copyWith(
                  educations: [
                    ..._data.educations,
                    EducationEntry(id: _nextId('edu')),
                  ],
                ),
              );
            },
            onAddProject: () {
              _replaceData(
                _data.copyWith(
                  projects: [
                    ..._data.projects,
                    ProjectEntry(id: _nextId('proj')),
                  ],
                ),
              );
            },
            onImportText: _importPlainTextResume,
            onPickPhoto: _pickProfilePhoto,
            onRemovePhoto: () {
              _replaceData(_data.copyWith(clearPhoto: true));
              _showMessage('Removed profile photo.');
            },
            onLoadSample: () {
              _replaceData(ResumeData.sample(), bumpFormVersion: true);
              _showMessage('Loaded sample resume details.');
            },
            onClearAll: () {
              _replaceData(ResumeData.empty(), bumpFormVersion: true);
              _showMessage('Cleared resume details.');
            },
          ),
        ),
      2 => SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: AiAssistantPane(
            data: _data,
            connection: _aiConnection,
            onConnectionChanged: (cfg) => setState(() => _aiConnection = cfg),
            onApplyData: (next) => _replaceData(next, bumpFormVersion: true),
            onMessage: _showMessage,
            onGenerateProposal: widget.onGenerateAiProposal,
          ),
        ),
      3 => SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: _ReviewPane(
            data: _data,
            issues: issues,
            selectedCategory: _issueFilter,
            onSelectCategory: (cat) => setState(() => _issueFilter = cat),
            onApplyFix: (issue) {
              if (issue.applyFix == null) return;
              _replaceData(issue.applyFix!(_data), bumpFormVersion: true);
              _showMessage('Applied fix: ${issue.fixLabel ?? issue.title}');
            },
          ),
        ),
      _ => SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ResumePreview(data: _data, template: _selectedTemplate),
        ),
    };
  }

  Widget _buildPreviewPane() {
    final theme = Theme.of(context);

    return Container(
      color: const Color(0xFFEDF1F0),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            decoration: const BoxDecoration(
              color: Color(0xFFF6F9F8),
              border: Border(bottom: BorderSide(color: Color(0xFFD5DFDD))),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.visibility_outlined,
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${_selectedTemplate.name} • Live Preview (empty fields hidden)',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Wrap(
                  spacing: 4,
                  children: [
                    for (final cat in _selectedTemplate.categories.take(2))
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer
                              .withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          cat.label,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: ResumePreview(
                    data: _data,
                    template: _selectedTemplate,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final issues = analyzeResume(_data);
    final issueCount = issues.length;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            ReFillLogo(size: 30),
            SizedBox(width: 10),
            Text(
              'ReFill',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            SizedBox(width: 8),
            Text(
              'Resume Studio',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w400),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              key: const Key('open-export-button'),
              onPressed: _isExporting ? null : _openExportDialog,
              icon: _isExporting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.download_outlined, size: 18),
              label: const Text('Export'),
            ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 1020;

          final navBar = Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Color(0xFFD5DFDD))),
            ),
            child: Row(
              children: [
                _buildTabButton(
                  index: 0,
                  icon: Icons.dashboard_customize_outlined,
                  label: 'Templates',
                ),
                const SizedBox(width: 4),
                _buildTabButton(
                  index: 1,
                  icon: Icons.edit_note_outlined,
                  label: 'Details',
                ),
                const SizedBox(width: 4),
                _buildTabButton(
                  index: 2,
                  icon: Icons.auto_awesome_outlined,
                  label: 'AI',
                ),
                const SizedBox(width: 4),
                _buildTabButton(
                  index: 3,
                  icon: Icons.fact_check_outlined,
                  label: 'Review',
                  badgeCount: issueCount,
                ),
                if (!isWide) ...[
                  const SizedBox(width: 4),
                  _buildTabButton(
                    index: 4,
                    icon: Icons.visibility_outlined,
                    label: 'Preview',
                  ),
                ],
              ],
            ),
          );

          if (!isWide) {
            return Column(
              children: [
                navBar,
                Expanded(
                  child: _buildActiveEditorPane(issues, showPreviewTab: true),
                ),
              ],
            );
          }

          return Row(
            children: [
              SizedBox(
                width: 520,
                child: Column(
                  children: [
                    navBar,
                    Expanded(
                      child: _buildActiveEditorPane(
                        issues,
                        showPreviewTab: false,
                      ),
                    ),
                  ],
                ),
              ),
              const VerticalDivider(width: 1, color: Color(0xFFD5DFDD)),
              Expanded(child: _buildPreviewPane()),
            ],
          );
        },
      ),
    );
  }
}

class _DetailsForm extends StatelessWidget {
  const _DetailsForm({
    required this.data,
    required this.onChanged,
    required this.onAddExperience,
    required this.onAddEducation,
    required this.onAddProject,
    required this.onImportText,
    required this.onPickPhoto,
    required this.onRemovePhoto,
    required this.onLoadSample,
    required this.onClearAll,
  });

  final ResumeData data;
  final ValueChanged<ResumeData> onChanged;
  final VoidCallback onAddExperience;
  final VoidCallback onAddEducation;
  final VoidCallback onAddProject;
  final VoidCallback onImportText;
  final VoidCallback onPickPhoto;
  final VoidCallback onRemovePhoto;
  final VoidCallback onLoadSample;
  final VoidCallback onClearAll;

  Widget _field({
    required String keyName,
    required String label,
    required String initialValue,
    required ValueChanged<String> onChangedValue,
    String? hint,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return TextFormField(
      key: Key(keyName),
      initialValue: initialValue,
      maxLines: maxLines,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        isDense: true,
        border: const OutlineInputBorder(),
      ),
      onChanged: onChangedValue,
    );
  }

  Widget _sectionHeader(String title, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Your Details (Enter Once)',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Leave any optional field or date blank — templates automatically tighten and hide empty items with no awkward whitespace.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: onImportText,
              icon: const Icon(Icons.upload_file, size: 17),
              label: const Text('Import .txt / .md'),
            ),
            OutlinedButton.icon(
              onPressed: onLoadSample,
              icon: const Icon(Icons.auto_stories_outlined, size: 17),
              label: const Text('Load Sample'),
            ),
            TextButton.icon(
              onPressed: onClearAll,
              icon: const Icon(Icons.delete_outline, size: 17),
              label: const Text('Clear'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sectionHeader('Personal Information'),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFD5DFDD)),
                  ),
                  child: Row(
                    children: [
                      if (data.hasPhoto)
                        Container(
                          key: const Key('editor-photo-thumb'),
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: theme.colorScheme.primary
                                  .withValues(alpha: 0.5),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Image.memory(
                            data.photoBytes!,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                const Icon(Icons.broken_image_outlined),
                          ),
                        )
                      else
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: theme.colorScheme.primaryContainer
                              .withValues(alpha: 0.6),
                          child: Icon(
                            Icons.person_outline,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              data.hasPhoto
                                  ? (data.photoName ?? 'Profile Photo')
                                  : 'Profile Photo (optional)',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'JPG, PNG, or WebP · omitted cleanly if empty (many ATS roles prefer no photo).',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 11.5,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                OutlinedButton.icon(
                                  key: const Key('pick-photo-button'),
                                  style: OutlinedButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                  ),
                                  onPressed: onPickPhoto,
                                  icon: const Icon(
                                    Icons.add_a_photo_outlined,
                                    size: 15,
                                  ),
                                  label: Text(
                                    data.hasPhoto
                                        ? 'Replace Photo'
                                        : 'Add Photo',
                                  ),
                                ),
                                if (data.hasPhoto)
                                  TextButton.icon(
                                    key: const Key('remove-photo-button'),
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    onPressed: onRemovePhoto,
                                    icon: const Icon(Icons.close, size: 15),
                                    label: const Text('Remove'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _field(
                  keyName: 'input-fullName',
                  label: 'Full Name',
                  initialValue: data.fullName,
                  onChangedValue: (v) => onChanged(data.copyWith(fullName: v)),
                ),
                const SizedBox(height: 10),
                _field(
                  keyName: 'input-headline',
                  label: 'Target Role / Headline (optional)',
                  hint: 'e.g. Product Engineer · Mobile & Web',
                  initialValue: data.headline,
                  onChangedValue: (v) => onChanged(data.copyWith(headline: v)),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _field(
                        keyName: 'input-phone',
                        label: 'Phone Number',
                        hint: '+91 98450 12345',
                        keyboardType: TextInputType.phone,
                        initialValue: data.phone,
                        onChangedValue: (v) =>
                            onChanged(data.copyWith(phone: v)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _field(
                        keyName: 'input-email',
                        label: 'Email ID',
                        hint: 'name@example.com',
                        keyboardType: TextInputType.emailAddress,
                        initialValue: data.email,
                        onChangedValue: (v) =>
                            onChanged(data.copyWith(email: v)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _field(
                        keyName: 'input-address',
                        label: 'Address / City',
                        hint: 'Bengaluru, India',
                        initialValue: data.address,
                        onChangedValue: (v) =>
                            onChanged(data.copyWith(address: v)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _field(
                        keyName: 'input-website',
                        label: 'LinkedIn / Portfolio (optional)',
                        hint: 'linkedin.com/in/you',
                        initialValue: data.website,
                        onChangedValue: (v) =>
                            onChanged(data.copyWith(website: v)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _field(
                  keyName: 'input-summary',
                  label: 'Summary / Profile (optional)',
                  hint: 'Write in plain, natural language about what you do best.',
                  maxLines: 3,
                  initialValue: data.summary,
                  onChangedValue: (v) => onChanged(data.copyWith(summary: v)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sectionHeader(
                  'Experience',
                  trailing: TextButton.icon(
                    key: const Key('add-experience-button'),
                    onPressed: onAddExperience,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add Role'),
                  ),
                ),
                for (var i = 0; i < data.experiences.length; i++) ...[
                  _buildExperienceEditor(i, data.experiences[i]),
                  if (i < data.experiences.length - 1)
                    const Divider(height: 24),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sectionHeader(
                  'Qualifications / Education',
                  trailing: TextButton.icon(
                    key: const Key('add-education-button'),
                    onPressed: onAddEducation,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add'),
                  ),
                ),
                for (var i = 0; i < data.educations.length; i++) ...[
                  _buildEducationEditor(i, data.educations[i]),
                  if (i < data.educations.length - 1) const Divider(height: 24),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sectionHeader(
                  'Projects (optional)',
                  trailing: TextButton.icon(
                    onPressed: onAddProject,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add Project'),
                  ),
                ),
                if (data.projects.isEmpty)
                  Text(
                    'No projects added — section stays hidden automatically.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  )
                else
                  for (var i = 0; i < data.projects.length; i++) ...[
                    _buildProjectEditor(i, data.projects[i]),
                    if (i < data.projects.length - 1) const Divider(height: 24),
                  ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sectionHeader('Skills & Extras'),
                _field(
                  keyName: 'input-skills',
                  label: 'Skills (comma-separated)',
                  hint: 'Flutter, Dart, SQL, Project Management',
                  maxLines: 2,
                  initialValue: data.skillsText,
                  onChangedValue: (v) =>
                      onChanged(data.copyWith(skillsText: v)),
                ),
                const SizedBox(height: 10),
                _field(
                  keyName: 'input-certifications',
                  label: 'Certifications (one per line, optional)',
                  maxLines: 2,
                  initialValue: data.certificationsText,
                  onChangedValue: (v) =>
                      onChanged(data.copyWith(certificationsText: v)),
                ),
                const SizedBox(height: 10),
                _field(
                  keyName: 'input-languages',
                  label: 'Languages (comma-separated, optional)',
                  hint: 'English, Hindi, Malayalam',
                  initialValue: data.languagesText,
                  onChangedValue: (v) =>
                      onChanged(data.copyWith(languagesText: v)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildExperienceEditor(int index, ExperienceEntry exp) {
    void update(ExperienceEntry next) {
      final list = [...data.experiences];
      list[index] = next;
      onChanged(data.copyWith(experiences: list));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Role ${index + 1}',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (data.experiences.length > 1)
              IconButton(
                tooltip: 'Remove role',
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  final list = [...data.experiences]..removeAt(index);
                  onChanged(data.copyWith(experiences: list));
                },
                icon: const Icon(Icons.close, size: 18),
              ),
          ],
        ),
        _field(
          keyName: 'exp-$index-role',
          label: 'Job Title / Role',
          initialValue: exp.role,
          onChangedValue: (v) => update(exp.copyWith(role: v)),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _field(
                keyName: 'exp-$index-company',
                label: 'Company',
                initialValue: exp.company,
                onChangedValue: (v) => update(exp.copyWith(company: v)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _field(
                keyName: 'exp-$index-location',
                label: 'Location (optional)',
                initialValue: exp.location,
                onChangedValue: (v) => update(exp.copyWith(location: v)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _field(
                keyName: 'exp-$index-start',
                label: 'Start Date (optional)',
                hint: 'Feb 2025',
                initialValue: exp.startDate,
                onChangedValue: (v) => update(exp.copyWith(startDate: v)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _field(
                keyName: 'exp-$index-end',
                label: 'End Date (optional)',
                hint: exp.isCurrent ? 'Present' : 'Mar 2026',
                initialValue: exp.isCurrent ? '' : exp.endDate,
                onChangedValue: (v) =>
                    update(exp.copyWith(endDate: v, isCurrent: false)),
              ),
            ),
          ],
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('I currently work here'),
          value: exp.isCurrent,
          onChanged: (val) => update(
            exp.copyWith(isCurrent: val ?? false, endDate: (val ?? false) ? '' : exp.endDate),
          ),
        ),
        _field(
          keyName: 'exp-$index-highlights',
          label: 'Highlights / Achievements (one per line)',
          hint: 'Describe concrete results in your own words.',
          maxLines: 3,
          initialValue: exp.highlights,
          onChangedValue: (v) => update(exp.copyWith(highlights: v)),
        ),
      ],
    );
  }

  Widget _buildEducationEditor(int index, EducationEntry edu) {
    void update(EducationEntry next) {
      final list = [...data.educations];
      list[index] = next;
      onChanged(data.copyWith(educations: list));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Qualification ${index + 1}',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (data.educations.length > 1)
              IconButton(
                tooltip: 'Remove qualification',
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  final list = [...data.educations]..removeAt(index);
                  onChanged(data.copyWith(educations: list));
                },
                icon: const Icon(Icons.close, size: 18),
              ),
          ],
        ),
        _field(
          keyName: 'edu-$index-degree',
          label: 'Degree / Qualification',
          initialValue: edu.degree,
          onChangedValue: (v) => update(edu.copyWith(degree: v)),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _field(
                keyName: 'edu-$index-institution',
                label: 'School / University',
                initialValue: edu.institution,
                onChangedValue: (v) => update(edu.copyWith(institution: v)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _field(
                keyName: 'edu-$index-location',
                label: 'City (optional)',
                initialValue: edu.location,
                onChangedValue: (v) => update(edu.copyWith(location: v)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _field(
                keyName: 'edu-$index-start',
                label: 'Start (optional)',
                hint: '2017',
                initialValue: edu.startDate,
                onChangedValue: (v) => update(edu.copyWith(startDate: v)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _field(
                keyName: 'edu-$index-end',
                label: 'End (optional)',
                hint: '2021',
                initialValue: edu.endDate,
                onChangedValue: (v) => update(edu.copyWith(endDate: v)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _field(
                keyName: 'edu-$index-grade',
                label: 'Grade (optional)',
                hint: '8.6 CGPA',
                initialValue: edu.grade,
                onChangedValue: (v) => update(edu.copyWith(grade: v)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildProjectEditor(int index, ProjectEntry proj) {
    void update(ProjectEntry next) {
      final list = [...data.projects];
      list[index] = next;
      onChanged(data.copyWith(projects: list));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Project ${index + 1}',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Remove project',
              visualDensity: VisualDensity.compact,
              onPressed: () {
                final list = [...data.projects]..removeAt(index);
                onChanged(data.copyWith(projects: list));
              },
              icon: const Icon(Icons.close, size: 18),
            ),
          ],
        ),
        _field(
          keyName: 'proj-$index-name',
          label: 'Project Name',
          initialValue: proj.name,
          onChangedValue: (v) => update(proj.copyWith(name: v)),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _field(
                keyName: 'proj-$index-stack',
                label: 'Role / Tools (optional)',
                initialValue: proj.roleOrStack,
                onChangedValue: (v) => update(proj.copyWith(roleOrStack: v)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _field(
                keyName: 'proj-$index-dates',
                label: 'Date (optional)',
                hint: '2024',
                initialValue: proj.dateRange,
                onChangedValue: (v) => update(proj.copyWith(dateRange: v)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _field(
          keyName: 'proj-$index-summary',
          label: 'Summary',
          maxLines: 2,
          initialValue: proj.summary,
          onChangedValue: (v) => update(proj.copyWith(summary: v)),
        ),
      ],
    );
  }
}

class _ReviewPane extends StatelessWidget {
  const _ReviewPane({
    required this.data,
    required this.issues,
    required this.selectedCategory,
    required this.onSelectCategory,
    required this.onApplyFix,
  });

  final ResumeData data;
  final List<ResumeIssue> issues;
  final IssueCategory? selectedCategory;
  final ValueChanged<IssueCategory?> onSelectCategory;
  final ValueChanged<ResumeIssue> onApplyFix;

  Color _severityColor(IssueSeverity severity, ThemeData theme) {
    switch (severity) {
      case IssueSeverity.error:
        return theme.colorScheme.error;
      case IssueSeverity.warning:
        return const Color(0xFFB45309);
      case IssueSeverity.style:
        return const Color(0xFF0369A1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filtered = selectedCategory == null
        ? issues
        : issues.where((i) => i.category == selectedCategory).toList();
    final omittedNotes = data.omittedOptionalNotes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Proofread & Consistency Check',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Catches spelling typos, syntax slips, conflicting dates or numbers, and robotic/AI-sounding phrases locally in your browser.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: Text('All (${issues.length})'),
              selected: selectedCategory == null,
              onSelected: (_) => onSelectCategory(null),
            ),
            for (final cat in IssueCategory.values)
              ChoiceChip(
                label: Text(
                  '${cat.label} (${issues.where((i) => i.category == cat).length})',
                ),
                selected: selectedCategory == cat,
                onSelected: (_) => onSelectCategory(cat),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Icon(
                    Icons.verified_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      issues.isEmpty
                          ? 'Looks clean and natural — no spelling typos, date conflicts, or robotic phrases detected.'
                          : 'No issues in this category.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          for (final issue in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _severityColor(issue.severity, theme)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${issue.category.label} · ${issue.severity.label}',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: _severityColor(issue.severity, theme),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              issue.fieldLabel,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        issue.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        issue.description,
                        style: theme.textTheme.bodySmall,
                      ),
                      if (issue.applyFix != null) ...[
                        const SizedBox(height: 10),
                        FilledButton.tonalIcon(
                          key: Key('fix-${issue.id}'),
                          onPressed: () => onApplyFix(issue),
                          icon: const Icon(Icons.auto_fix_high, size: 16),
                          label: Text(issue.fixLabel ?? 'Apply fix'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        if (omittedNotes.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Clean Layout Omissions',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  for (final note in omittedNotes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        '• $note',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
