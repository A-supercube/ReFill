import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/resume_data.dart';

enum AiProvider {
  gemini(
    label: 'Google Gemini',
    defaultModel: 'gemini-2.5-flash',
    defaultBaseUrl: 'https://generativelanguage.googleapis.com/v1beta',
    keyHint: 'Free-tier API key available at aistudio.google.com/apikey',
    keyPlaceholder: 'AIza...',
  ),
  claude(
    label: 'Anthropic Claude',
    defaultModel: 'claude-sonnet-4-20250514',
    defaultBaseUrl: 'https://api.anthropic.com/v1',
    keyHint: 'API key from console.anthropic.com (direct browser access enabled)',
    keyPlaceholder: 'sk-ant-...',
  ),
  openai(
    label: 'OpenAI',
    defaultModel: 'gpt-4o-mini',
    defaultBaseUrl: 'https://api.openai.com/v1',
    keyHint: 'API key from platform.openai.com/api-keys',
    keyPlaceholder: 'sk-...',
  ),
  custom(
    label: 'Custom / Local',
    defaultModel: 'llama-3.3-70b-versatile',
    defaultBaseUrl: 'https://api.groq.com/openai/v1',
    keyHint: 'OpenAI-compatible endpoint (Groq, OpenRouter, Ollama, etc.)',
    keyPlaceholder: 'Optional for local servers',
  );

  const AiProvider({
    required this.label,
    required this.defaultModel,
    required this.defaultBaseUrl,
    required this.keyHint,
    required this.keyPlaceholder,
  });

  final String label;
  final String defaultModel;
  final String defaultBaseUrl;
  final String keyHint;
  final String keyPlaceholder;
}

class AiConnectionConfig {
  const AiConnectionConfig({
    required this.provider,
    required this.apiKey,
    required this.model,
    required this.baseUrl,
  });

  final AiProvider provider;
  final String apiKey;
  final String model;
  final String baseUrl;

  bool get isReady =>
      provider == AiProvider.custom
          ? baseUrl.trim().isNotEmpty && model.trim().isNotEmpty
          : apiKey.trim().isNotEmpty && model.trim().isNotEmpty;
}

/// Structured AI response proposing updates without overwriting the user's CV.
class ResumeAiProposal {
  const ResumeAiProposal({
    required this.proposedData,
    required this.changeSummary,
    required this.followUpNotes,
    required this.rawResponse,
  });

  final ResumeData proposedData;
  final String changeSummary;
  final List<String> followUpNotes;
  final String rawResponse;
}

const String kAiResumeSystemPrompt = '''
You are a calm, practical human resume editor helping someone build an authentic, ATS-friendly CV inside ReFill.

Rules you must follow:
1. Write like a real person — clear, concise, grounded, specific. Avoid robotic or cliché words (delve, leverage, utilize, synergy, spearheaded, cutting-edge, seamlessly, tapestry, dynamic results-driven, rockstar, testament to).
2. NEVER invent employers, degrees, dates, metrics, certifications, or skills the user did not provide.
3. If the user omits a date range (e.g. start or end date), leave it as an empty string "" — never write "Unknown" or "TBD".
4. Preserve the user's existing details (especially photo, contact info, and untouched sections) unless they ask to update or remove them.
5. Spot obvious typos, syntax slips, or conflicting dates and mention them in "notes".
6. Reply with ONLY valid JSON matching this exact schema (no markdown commentary outside JSON):

{
  "changeSummary": "Short 1-sentence summary of what you updated.",
  "notes": ["Optional question or conflict notice for the user."],
  "resume": {
    "fullName": "",
    "headline": "",
    "phone": "",
    "email": "",
    "address": "",
    "website": "",
    "summary": "",
    "experiences": [
      {
        "role": "",
        "company": "",
        "location": "",
        "startDate": "",
        "endDate": "",
        "isCurrent": false,
        "highlights": "Line 1\\nLine 2"
      }
    ],
    "educations": [
      {
        "degree": "",
        "institution": "",
        "location": "",
        "startDate": "",
        "endDate": "",
        "grade": "",
        "notes": ""
      }
    ],
    "projects": [
      {
        "name": "",
        "roleOrStack": "",
        "dateRange": "",
        "summary": ""
      }
    ],
    "skillsText": "Skill 1, Skill 2",
    "certificationsText": "",
    "languagesText": ""
  }
}
''';

/// Serializes [ResumeData] (excluding raw photo bytes) into a clean JSON map.
Map<String, Object?> resumeDataToJsonMap(ResumeData data) {
  return {
    'fullName': data.fullName,
    'headline': data.headline,
    'phone': data.phone,
    'email': data.email,
    'address': data.address,
    'website': data.website,
    'summary': data.summary,
    'experiences': [
      for (final e in data.visibleExperiences)
        {
          'role': e.role,
          'company': e.company,
          'location': e.location,
          'startDate': e.startDate,
          'endDate': e.endDate,
          'isCurrent': e.isCurrent,
          'highlights': e.highlights,
        },
    ],
    'educations': [
      for (final e in data.visibleEducations)
        {
          'degree': e.degree,
          'institution': e.institution,
          'location': e.location,
          'startDate': e.startDate,
          'endDate': e.endDate,
          'grade': e.grade,
          'notes': e.notes,
        },
    ],
    'projects': [
      for (final p in data.visibleProjects)
        {
          'name': p.name,
          'roleOrStack': p.roleOrStack,
          'dateRange': p.dateRange,
          'summary': p.summary,
        },
    ],
    'skillsText': data.skillsText,
    'certificationsText': data.certificationsText,
    'languagesText': data.languagesText,
  };
}

/// Builds a copy-ready prompt for free consumer Gemini/Claude/ChatGPT chats.
String buildWebHandoffPrompt({
  required ResumeData currentData,
  required String userRequest,
}) {
  final currentJson = const JsonEncoder.withIndent('  ')
      .convert(resumeDataToJsonMap(currentData));
  final trimmedRequest = userRequest.trim().isEmpty
      ? 'Proofread and polish this resume so it reads naturally and human-made without inventing any facts.'
      : userRequest.trim();

  return '$kAiResumeSystemPrompt\n'
      'CURRENT RESUME JSON:\n$currentJson\n\n'
      'USER REQUEST / DICTATED NOTES:\n$trimmedRequest';
}

/// Parses an AI response (raw JSON or fenced ```json block) into a proposal,
/// preserving the user's existing profile photo.
ResumeAiProposal parseAiResumeProposal({
  required String rawResponse,
  required ResumeData currentData,
}) {
  final cleaned = _extractJsonBlock(rawResponse);
  final decoded = jsonDecode(cleaned);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('Expected a JSON object from the AI reply.');
  }

  final resumeMap = decoded['resume'] is Map<String, dynamic>
      ? decoded['resume'] as Map<String, dynamic>
      : decoded;

  String str(Map<String, dynamic> map, String key, String fallback) {
    final val = map[key];
    return val is String ? val : fallback;
  }

  List<ExperienceEntry> parseExps(Object? raw) {
    if (raw is! List) return currentData.experiences;
    final list = <ExperienceEntry>[];
    for (var i = 0; i < raw.length; i++) {
      final item = raw[i];
      if (item is! Map<String, dynamic>) continue;
      list.add(
        ExperienceEntry(
          id: 'ai-exp-${i + 1}',
          role: str(item, 'role', ''),
          company: str(item, 'company', ''),
          location: str(item, 'location', ''),
          startDate: str(item, 'startDate', ''),
          endDate: str(item, 'endDate', ''),
          isCurrent: item['isCurrent'] == true,
          highlights: str(item, 'highlights', ''),
        ),
      );
    }
    return list.isEmpty ? [const ExperienceEntry(id: 'exp-1')] : list;
  }

  List<EducationEntry> parseEdus(Object? raw) {
    if (raw is! List) return currentData.educations;
    final list = <EducationEntry>[];
    for (var i = 0; i < raw.length; i++) {
      final item = raw[i];
      if (item is! Map<String, dynamic>) continue;
      list.add(
        EducationEntry(
          id: 'ai-edu-${i + 1}',
          degree: str(item, 'degree', ''),
          institution: str(item, 'institution', ''),
          location: str(item, 'location', ''),
          startDate: str(item, 'startDate', ''),
          endDate: str(item, 'endDate', ''),
          grade: str(item, 'grade', ''),
          notes: str(item, 'notes', ''),
        ),
      );
    }
    return list.isEmpty ? [const EducationEntry(id: 'edu-1')] : list;
  }

  List<ProjectEntry> parseProjects(Object? raw) {
    if (raw is! List) return currentData.projects;
    final list = <ProjectEntry>[];
    for (var i = 0; i < raw.length; i++) {
      final item = raw[i];
      if (item is! Map<String, dynamic>) continue;
      list.add(
        ProjectEntry(
          id: 'ai-proj-${i + 1}',
          name: str(item, 'name', ''),
          roleOrStack: str(item, 'roleOrStack', ''),
          dateRange: str(item, 'dateRange', ''),
          summary: str(item, 'summary', ''),
        ),
      );
    }
    return list;
  }

  final nextData = ResumeData(
    fullName: str(resumeMap, 'fullName', currentData.fullName),
    headline: str(resumeMap, 'headline', currentData.headline),
    phone: str(resumeMap, 'phone', currentData.phone),
    email: str(resumeMap, 'email', currentData.email),
    address: str(resumeMap, 'address', currentData.address),
    website: str(resumeMap, 'website', currentData.website),
    summary: str(resumeMap, 'summary', currentData.summary),
    photoBytes: currentData.photoBytes,
    photoName: currentData.photoName,
    photoMimeType: currentData.photoMimeType,
    experiences: parseExps(resumeMap['experiences']),
    educations: parseEdus(resumeMap['educations']),
    projects: parseProjects(resumeMap['projects']),
    skillsText: str(resumeMap, 'skillsText', currentData.skillsText),
    certificationsText:
        str(resumeMap, 'certificationsText', currentData.certificationsText),
    languagesText: str(resumeMap, 'languagesText', currentData.languagesText),
  );

  final notes = decoded['notes'] is List
      ? (decoded['notes'] as List)
          .whereType<String>()
          .map((n) => n.trim())
          .where((n) => n.isNotEmpty)
          .toList()
      : <String>[];

  final summaryText = decoded['changeSummary'] is String &&
          (decoded['changeSummary'] as String).trim().isNotEmpty
      ? (decoded['changeSummary'] as String).trim()
      : 'Proposed resume updates ready to review.';

  return ResumeAiProposal(
    proposedData: nextData,
    changeSummary: summaryText,
    followUpNotes: notes,
    rawResponse: rawResponse,
  );
}

String _extractJsonBlock(String raw) {
  final trimmed = raw.trim();
  final fenceMatch =
      RegExp(r'```(?:json)?\s*([\s\S]*?)```', caseSensitive: false)
          .firstMatch(trimmed);
  if (fenceMatch != null) {
    return fenceMatch.group(1)!.trim();
  }
  final start = trimmed.indexOf('{');
  final end = trimmed.lastIndexOf('}');
  if (start != -1 && end != -1 && end > start) {
    return trimmed.substring(start, end + 1);
  }
  return trimmed;
}

/// Calls a connected AI provider directly from the client using the user's own
/// credentials or local OpenAI-compatible server.
class AiResumeClient {
  AiResumeClient({http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final http.Client _http;

  Future<ResumeAiProposal> generateProposal({
    required AiConnectionConfig config,
    required ResumeData currentData,
    required String userRequest,
  }) async {
    final userMessage =
        'CURRENT RESUME JSON:\n${const JsonEncoder.withIndent('  ').convert(resumeDataToJsonMap(currentData))}\n\n'
        'USER REQUEST / DICTATED NOTES:\n${userRequest.trim()}';

    final rawText = switch (config.provider) {
      AiProvider.gemini => await _callGemini(config, userMessage),
      AiProvider.claude => await _callClaude(config, userMessage),
      AiProvider.openai || AiProvider.custom =>
        await _callOpenAiCompatible(config, userMessage),
    };

    return parseAiResumeProposal(
      rawResponse: rawText,
      currentData: currentData,
    );
  }

  Future<String> _callGemini(
    AiConnectionConfig config,
    String userMessage,
  ) async {
    final base = config.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final model = config.model.trim();
    final uri = Uri.parse(
      '$base/models/$model:generateContent?key=${Uri.encodeQueryComponent(config.apiKey.trim())}',
    );
    final response = await _http.post(
      uri,
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({
        'systemInstruction': {
          'parts': [
            {'text': kAiResumeSystemPrompt},
          ],
        },
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': userMessage},
            ],
          },
        ],
        'generationConfig': {
          'temperature': 0.3,
          'responseMimeType': 'application/json',
        },
      }),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Gemini error (${response.statusCode}): ${_extractError(response.body)}');
    }

    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final candidates = json['candidates'] as List?;
    if (candidates == null || candidates.isEmpty) {
      throw Exception('Gemini returned no candidates.');
    }
    final content = (candidates.first as Map<String, dynamic>)['content']
        as Map<String, dynamic>?;
    final parts = content?['parts'] as List?;
    if (parts == null || parts.isEmpty) {
      throw Exception('Gemini returned empty content.');
    }
    return (parts.first as Map<String, dynamic>)['text'] as String? ?? '';
  }

  Future<String> _callClaude(
    AiConnectionConfig config,
    String userMessage,
  ) async {
    final base = config.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$base/messages');
    final response = await _http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'x-api-key': config.apiKey.trim(),
        'anthropic-version': '2023-06-01',
        'anthropic-dangerous-direct-browser-access': 'true',
      },
      body: jsonEncode({
        'model': config.model.trim(),
        'max_tokens': 2500,
        'system': kAiResumeSystemPrompt,
        'messages': [
          {'role': 'user', 'content': userMessage},
        ],
      }),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Claude error (${response.statusCode}): ${_extractError(response.body)}');
    }

    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final content = json['content'] as List?;
    if (content == null || content.isEmpty) {
      throw Exception('Claude returned empty content.');
    }
    return (content.first as Map<String, dynamic>)['text'] as String? ?? '';
  }

  Future<String> _callOpenAiCompatible(
    AiConnectionConfig config,
    String userMessage,
  ) async {
    final base = config.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$base/chat/completions');
    final headers = <String, String>{
      'Content-Type': 'application/json',
    };
    if (config.apiKey.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer ${config.apiKey.trim()}';
    }

    final response = await _http.post(
      uri,
      headers: headers,
      body: jsonEncode({
        'model': config.model.trim(),
        'temperature': 0.3,
        'messages': [
          {'role': 'system', 'content': kAiResumeSystemPrompt},
          {'role': 'user', 'content': userMessage},
        ],
      }),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        '${config.provider.label} error (${response.statusCode}): ${_extractError(response.body)}',
      );
    }

    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = json['choices'] as List?;
    if (choices == null || choices.isEmpty) {
      throw Exception('${config.provider.label} returned no choices.');
    }
    final message = (choices.first as Map<String, dynamic>)['message']
        as Map<String, dynamic>?;
    return message?['content'] as String? ?? '';
  }

  String _extractError(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final err = decoded['error'];
        if (err is Map<String, dynamic> && err['message'] is String) {
          return err['message'] as String;
        }
        if (err is String) return err;
      }
    } catch (_) {}
    return body.length > 180 ? '${body.substring(0, 180)}...' : body;
  }
}
