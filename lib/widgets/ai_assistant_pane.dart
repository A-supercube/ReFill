import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/resume_data.dart';
import '../services/ai_assistant.dart';
import '../services/voice_dictation.dart';

typedef AiProposalGenerator = Future<ResumeAiProposal> Function(
  AiConnectionConfig config,
  ResumeData currentData,
  String userRequest,
);

/// Optional AI & Voice Dictation workspace with strict user control:
/// supports BYOK (Gemini, Claude, OpenAI, Custom/Local) and zero-key
/// copy/paste handoff for free consumer Gemini/Claude chats.
class AiAssistantPane extends StatefulWidget {
  const AiAssistantPane({
    super.key,
    required this.data,
    required this.connection,
    required this.onConnectionChanged,
    required this.onApplyData,
    required this.onMessage,
    this.onGenerateProposal,
  });

  final ResumeData data;
  final AiConnectionConfig? connection;
  final ValueChanged<AiConnectionConfig?> onConnectionChanged;
  final ValueChanged<ResumeData> onApplyData;
  final ValueChanged<String> onMessage;
  final AiProposalGenerator? onGenerateProposal;

  @override
  State<AiAssistantPane> createState() => _AiAssistantPaneState();
}

class _AiAssistantPaneState extends State<AiAssistantPane> {
  final _dictation = VoiceDictationController();
  final _client = AiResumeClient();

  late AiProvider _selectedProvider;
  late TextEditingController _apiKeyController;
  late TextEditingController _modelController;
  late TextEditingController _baseUrlController;
  late TextEditingController _promptController;
  late TextEditingController _pasteReplyController;

  bool _obscureKey = true;
  bool _isListening = false;
  bool _isGenerating = false;
  bool _showHandoffPaste = false;
  String _dictationBaseText = '';
  String? _statusError;
  ResumeAiProposal? _proposal;

  bool _applyPersonal = true;
  bool _applySummary = true;
  bool _applyExperience = true;
  bool _applyEducation = true;
  bool _applyProjects = true;
  bool _applyExtras = true;

  @override
  void initState() {
    super.initState();
    final existing = widget.connection;
    _selectedProvider = existing?.provider ?? AiProvider.gemini;
    _apiKeyController = TextEditingController(text: existing?.apiKey ?? '');
    _modelController = TextEditingController(
      text: existing?.model ?? _selectedProvider.defaultModel,
    );
    _baseUrlController = TextEditingController(
      text: existing?.baseUrl ?? _selectedProvider.defaultBaseUrl,
    );
    _promptController = TextEditingController();
    _pasteReplyController = TextEditingController();
  }

  @override
  void dispose() {
    _dictation.dispose();
    _apiKeyController.dispose();
    _modelController.dispose();
    _baseUrlController.dispose();
    _promptController.dispose();
    _pasteReplyController.dispose();
    super.dispose();
  }

  void _selectProvider(AiProvider provider) {
    setState(() {
      _selectedProvider = provider;
      _modelController.text = provider.defaultModel;
      _baseUrlController.text = provider.defaultBaseUrl;
      _statusError = null;
    });
  }

  void _connectProvider() {
    final config = AiConnectionConfig(
      provider: _selectedProvider,
      apiKey: _apiKeyController.text.trim(),
      model: _modelController.text.trim(),
      baseUrl: _baseUrlController.text.trim(),
    );

    if (!config.isReady) {
      setState(() {
        _statusError = config.provider == AiProvider.custom
            ? 'Enter a base URL and model name to connect.'
            : 'Enter your ${config.provider.label} API key and model name.';
      });
      return;
    }

    setState(() => _statusError = null);
    widget.onConnectionChanged(config);
    widget.onMessage(
      'Connected to ${config.provider.label} (${config.model}) for this session.',
    );
  }

  void _disconnectProvider() {
    widget.onConnectionChanged(null);
    _apiKeyController.clear();
    setState(() => _statusError = null);
    widget.onMessage('Disconnected AI provider and cleared key from memory.');
  }

  void _toggleDictation() {
    if (_isListening) {
      _dictation.stop();
      setState(() => _isListening = false);
      return;
    }

    _dictationBaseText = _promptController.text.trim();
    setState(() {
      _statusError = null;
      _isListening = true;
    });

    _dictation.start(
      onResult: (transcript, isFinal) {
        if (!mounted) return;
        final combined = _dictationBaseText.isEmpty
            ? transcript
            : '$_dictationBaseText $transcript';
        setState(() {
          _promptController.text = combined;
          _promptController.selection = TextSelection.fromPosition(
            TextPosition(offset: combined.length),
          );
        });
      },
      onError: (message) {
        if (!mounted) return;
        setState(() {
          _isListening = false;
          _statusError = message;
        });
      },
      onDone: () {
        if (!mounted) return;
        setState(() => _isListening = false);
      },
    );
  }

  void _resetSelectionFlags() {
    _applyPersonal = true;
    _applySummary = true;
    _applyExperience = true;
    _applyEducation = true;
    _applyProjects = true;
    _applyExtras = true;
  }

  Future<void> _generateWithAi() async {
    final connection = widget.connection;
    if (connection == null) {
      setState(() {
        _statusError =
            'Connect an AI provider above, or use "Copy Prompt for Free Chat" below.';
      });
      return;
    }
    final request = _promptController.text.trim();
    if (request.isEmpty) {
      setState(() {
        _statusError = 'Type or dictate what you want to draft or update first.';
      });
      return;
    }

    if (_isListening) {
      _dictation.stop();
      _isListening = false;
    }

    setState(() {
      _isGenerating = true;
      _statusError = null;
    });

    try {
      final generator = widget.onGenerateProposal ??
          (cfg, data, prompt) => _client.generateProposal(
                config: cfg,
                currentData: data,
                userRequest: prompt,
              );
      final proposal = await generator(connection, widget.data, request);
      if (!mounted) return;
      setState(() {
        _proposal = proposal;
        _resetSelectionFlags();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _statusError = '$error';
      });
    } finally {
      if (mounted) {
        setState(() => _isGenerating = false);
      }
    }
  }

  Future<void> _copyHandoffPrompt() async {
    final prompt = buildWebHandoffPrompt(
      currentData: widget.data,
      userRequest: _promptController.text,
    );
    await Clipboard.setData(ClipboardData(text: prompt));
    setState(() {
      _showHandoffPaste = true;
      _statusError = null;
    });
    widget.onMessage(
      'Copied prompt! Paste it into free Gemini, Claude, or ChatGPT, then paste the JSON reply below.',
    );
  }

  void _parsePastedReply() {
    final raw = _pasteReplyController.text.trim();
    if (raw.isEmpty) {
      setState(() {
        _statusError = 'Paste the JSON reply from Gemini or Claude first.';
      });
      return;
    }
    try {
      final proposal = parseAiResumeProposal(
        rawResponse: raw,
        currentData: widget.data,
      );
      setState(() {
        _proposal = proposal;
        _statusError = null;
        _resetSelectionFlags();
      });
    } catch (error) {
      setState(() {
        _statusError = 'Could not read that JSON reply: $error';
      });
    }
  }

  void _applyProposal() {
    final proposal = _proposal;
    if (proposal == null) return;
    final p = proposal.proposedData;
    final next = widget.data.copyWith(
      fullName: _applyPersonal ? p.fullName : widget.data.fullName,
      headline: _applyPersonal ? p.headline : widget.data.headline,
      phone: _applyPersonal ? p.phone : widget.data.phone,
      email: _applyPersonal ? p.email : widget.data.email,
      address: _applyPersonal ? p.address : widget.data.address,
      website: _applyPersonal ? p.website : widget.data.website,
      summary: _applySummary ? p.summary : widget.data.summary,
      experiences: _applyExperience ? p.experiences : widget.data.experiences,
      educations: _applyEducation ? p.educations : widget.data.educations,
      projects: _applyProjects ? p.projects : widget.data.projects,
      skillsText: _applyExtras ? p.skillsText : widget.data.skillsText,
      certificationsText: _applyExtras
          ? p.certificationsText
          : widget.data.certificationsText,
      languagesText:
          _applyExtras ? p.languagesText : widget.data.languagesText,
    );

    widget.onApplyData(next);
    setState(() {
      _proposal = null;
      _pasteReplyController.clear();
    });
    widget.onMessage(
      'Applied selected changes. Check the Review tab for any spelling or style slips.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final connected = widget.connection;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'AI Assistant (Optional)',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Talk or dictate with Gemini, Claude, OpenAI, or any compatible AI — or keep using ReFill completely without AI.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 14),

        // 1. Provider Connection Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Connect AI Platform',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (connected != null)
                      Container(
                        key: const Key('ai-connected-badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          'Connected · ${connected.provider.label}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final provider in AiProvider.values)
                      ChoiceChip(
                        key: Key('ai-provider-${provider.name}'),
                        label: Text(provider.label),
                        selected: _selectedProvider == provider,
                        onSelected: (_) => _selectProvider(provider),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_selectedProvider == AiProvider.custom) ...[
                  TextField(
                    key: const Key('ai-base-url-input'),
                    controller: _baseUrlController,
                    decoration: const InputDecoration(
                      labelText: 'Base URL',
                      hintText: 'https://api.groq.com/openai/v1',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        key: const Key('ai-api-key-input'),
                        controller: _apiKeyController,
                        obscureText: _obscureKey,
                        decoration: InputDecoration(
                          labelText: 'API Key',
                          hintText: _selectedProvider.keyPlaceholder,
                          isDense: true,
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            tooltip: _obscureKey ? 'Show key' : 'Hide key',
                            icon: Icon(
                              _obscureKey
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 18,
                            ),
                            onPressed: () =>
                                setState(() => _obscureKey = !_obscureKey),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        key: const Key('ai-model-input'),
                        controller: _modelController,
                        decoration: const InputDecoration(
                          labelText: 'Model',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${_selectedProvider.keyHint}. Keys stay only in this tab\'s memory.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Note: Free consumer Gemini/Claude web logins cannot be OAuth-linked from a static site. Use a free-tier API key above, or use the Free Chat Handoff below with no key.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      key: const Key('ai-connect-button'),
                      onPressed: _connectProvider,
                      icon: const Icon(Icons.link, size: 17),
                      label: Text(connected == null ? 'Connect' : 'Update'),
                    ),
                    if (connected != null)
                      TextButton.icon(
                        key: const Key('ai-disconnect-button'),
                        onPressed: _disconnectProvider,
                        icon: const Icon(Icons.link_off, size: 17),
                        label: const Text('Disconnect'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 2. Talk / Dictate & Prompt Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Dictate or Describe Changes',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      key: const Key('ai-dictate-button'),
                      onPressed: _toggleDictation,
                      icon: Icon(
                        _isListening ? Icons.stop_circle_outlined : Icons.mic_none,
                        size: 18,
                        color: _isListening ? theme.colorScheme.error : null,
                      ),
                      label: Text(_isListening ? 'Stop' : 'Dictate'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final chip in const [
                      'Write a natural, human-sounding summary',
                      'Polish bullets and remove robotic clichés',
                      'Tighten everything to fit one clean page',
                      'Organize my notes into experience & skills',
                    ])
                      ActionChip(
                        label: Text(chip, style: const TextStyle(fontSize: 11.5)),
                        onPressed: () {
                          final current = _promptController.text.trim();
                          _promptController.text =
                              current.isEmpty ? chip : '$current\n$chip';
                          setState(() {});
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('ai-prompt-input'),
                  controller: _promptController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    hintText:
                        'Example: I worked as a designer at Studio K from Jan 2024 to present, redesigned checkout, and lifted conversions by 14%. Keep my wording simple.',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                if (_statusError != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    key: const Key('ai-error-banner'),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _statusError!,
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      key: const Key('ai-generate-button'),
                      onPressed: _isGenerating ? null : _generateWithAi,
                      icon: _isGenerating
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.auto_fix_high, size: 17),
                      label: Text(
                        _isGenerating ? 'Drafting...' : 'Generate Proposal',
                      ),
                    ),
                    OutlinedButton.icon(
                      key: const Key('ai-copy-handoff-button'),
                      onPressed: _copyHandoffPrompt,
                      icon: const Icon(Icons.copy_all_outlined, size: 17),
                      label: const Text('Copy Prompt for Free Chat'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () =>
                      setState(() => _showHandoffPaste = !_showHandoffPaste),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Icon(
                          _showHandoffPaste
                              ? Icons.expand_less
                              : Icons.expand_more,
                          size: 18,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'Have a JSON reply from free Gemini / Claude? Paste it here',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_showHandoffPaste) ...[
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('ai-paste-reply-input'),
                    controller: _pasteReplyController,
                    maxLines: 5,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
                    decoration: const InputDecoration(
                      hintText: '{ "changeSummary": "...", "resume": { ... } }',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      key: const Key('ai-parse-reply-button'),
                      onPressed: _parsePastedReply,
                      icon: const Icon(Icons.preview_outlined, size: 17),
                      label: const Text('Preview Changes'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),

        // 3. Full-Control Proposal Review Card
        if (_proposal != null) ...[
          const SizedBox(height: 14),
          Card(
            key: const Key('ai-proposal-card'),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Review Proposed Changes',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _proposal!.changeSummary,
                    style: theme.textTheme.bodySmall,
                  ),
                  if (_proposal!.followUpNotes.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Notes from AI',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          for (final note in _proposal!.followUpNotes)
                            Text(
                              '• $note',
                              style: theme.textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  const Text(
                    'Choose which sections to update (your photo is always kept):',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _applyPersonal,
                    onChanged: (v) =>
                        setState(() => _applyPersonal = v ?? false),
                    title: const Text('Personal Information & Headline'),
                    subtitle: Text(
                      _proposal!.proposedData.fullName,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _applySummary,
                    onChanged: (v) =>
                        setState(() => _applySummary = v ?? false),
                    title: const Text('Summary'),
                    subtitle: Text(
                      _proposal!.proposedData.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _applyExperience,
                    onChanged: (v) =>
                        setState(() => _applyExperience = v ?? false),
                    title: Text(
                      'Experience (${_proposal!.proposedData.visibleExperiences.length} roles)',
                    ),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _applyEducation,
                    onChanged: (v) =>
                        setState(() => _applyEducation = v ?? false),
                    title: Text(
                      'Education (${_proposal!.proposedData.visibleEducations.length} entries)',
                    ),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _applyProjects,
                    onChanged: (v) =>
                        setState(() => _applyProjects = v ?? false),
                    title: Text(
                      'Projects (${_proposal!.proposedData.visibleProjects.length} entries)',
                    ),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _applyExtras,
                    onChanged: (v) =>
                        setState(() => _applyExtras = v ?? false),
                    title: const Text('Skills, Certifications & Languages'),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        key: const Key('ai-apply-button'),
                        onPressed: _applyProposal,
                        icon: const Icon(Icons.check, size: 17),
                        label: const Text('Apply Selected'),
                      ),
                      TextButton(
                        key: const Key('ai-discard-button'),
                        onPressed: () => setState(() => _proposal = null),
                        child: const Text('Discard'),
                      ),
                    ],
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
