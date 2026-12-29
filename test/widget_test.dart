import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_sample_project/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('Templates & filtering', () {
    test('provides 16 templates and filters by multiple categories (AND)', () {
      expect(kResumeTemplates.length, 16);

      final sleek = filterTemplates({TemplateCategory.sleek});
      expect(sleek, isNotEmpty);
      expect(
        sleek.every((t) => t.categories.contains(TemplateCategory.sleek)),
        isTrue,
      );

      final sleekModern = filterTemplates({
        TemplateCategory.sleek,
        TemplateCategory.modern,
      });
      expect(sleekModern, isNotEmpty);
      expect(
        sleekModern.every(
          (t) =>
              t.categories.contains(TemplateCategory.sleek) &&
              t.categories.contains(TemplateCategory.modern),
        ),
        isTrue,
      );
      expect(sleekModern.length, lessThan(sleek.length));

      final academicTech = filterTemplates({
        TemplateCategory.academic,
        TemplateCategory.technical,
      });
      expect(academicTech, isEmpty);
    });
  });

  group('Resume data & omission helpers', () {
    test('parseResumeDate handles common formats', () {
      final feb = parseResumeDate('Feb 2025');
      expect(feb?.year, 2025);
      expect(feb?.month, 2);
      expect(feb?.hasMonth, isTrue);

      final iso = parseResumeDate('2024-09');
      expect(iso?.year, 2024);
      expect(iso?.month, 9);

      final yearOnly = parseResumeDate('2021');
      expect(yearOnly?.year, 2021);
      expect(yearOnly?.hasMonth, isFalse);

      expect(parseResumeDate('Present')?.isCurrent, isTrue);
      expect(parseResumeDate(''), isNull);
      expect(parseResumeDate('sometime last year'), isNull);
    });

    test('omits blank dates and sections cleanly without dangling separators', () {
      final data = ResumeData(
        fullName: 'Rohan Menon',
        email: 'rohan@example.com',
        experiences: const [
          ExperienceEntry(
            id: 'e1',
            role: 'Support Lead',
            company: 'Harbor Apps',
            highlights: 'Managed ticket triage queue for 12 agents.',
          ),
        ],
      );

      expect(data.visibleExperiences.single.dateRangeText, isEmpty);
      final text = buildResumePlainText(data);
      expect(text, contains('Support Lead'));
      expect(text, isNot(contains('Support Lead |')));
      expect(text, isNot(contains('EDUCATION')));
      expect(text, isNot(contains('PROJECTS')));
      expect(text, isNot(contains('SKILLS')));
      expect(data.omittedOptionalNotes, isNotEmpty);
    });
  });

  group('Proofreading, conflicts & human-style linter', () {
    test('sample resume passes with zero errors, warnings, or style flags', () {
      final issues = analyzeResume(ResumeData.sample());
      expect(issues, isEmpty);
    });

    test('detects typos, syntax slips, conflicts, and AI clichés with working fixes', () {
      final messy = ResumeData(
        fullName: 'Dev Patel',
        email: 'not-an-email',
        phone: '123',
        summary:
            'Dynamic results-driven engineer with 12 years of experience leveraging synergy to build apps with teh best quality.',
        experiences: const [
          ExperienceEntry(
            id: 'e1',
            role: 'Developer',
            company: 'Acme',
            startDate: 'Mar 2026',
            endDate: 'Feb 2025',
            highlights: 'Worked on the the core backend (unclosed\nSpearheaded product delivery.',
          ),
          ExperienceEntry(
            id: 'e2',
            role: 'Engineer',
            company: 'Beta',
            startDate: 'Jan 2024',
            endDate: 'Dec 2025',
          ),
          ExperienceEntry(
            id: 'e3',
            role: 'Analyst',
            company: 'Gamma',
            startDate: 'Jun 2024',
            endDate: 'Jun 2025',
          ),
        ],
        skillsText: 'Dart, Flutter, dart',
      );

      final issues = analyzeResume(messy);
      final ids = issues.map((i) => i.id).toSet();

      expect(issues.any((i) => i.category == IssueCategory.spelling), isTrue);
      expect(ids.contains('syntax-email'), isTrue);
      expect(ids.contains('syntax-phone'), isTrue);
      expect(ids.contains('date-reversed-exp-0'), isTrue);
      expect(ids.contains('overlap-exp-1-2'), isTrue);
      expect(ids.contains('dup-skills'), isTrue);
      expect(ids.contains('conflict-years-experience'), isTrue);
      expect(issues.any((i) => i.category == IssueCategory.humanStyle), isTrue);

      // Apply typo fix for "teh" -> "the" and verify it disappears.
      final typoIssue = issues.firstWhere((i) => i.id.contains('typo-summary-teh'));
      final fixed = typoIssue.applyFix!(messy);
      expect(fixed.summary, contains('with the best quality'));
      expect(fixed.summary, isNot(contains('teh')));

      // Apply duplicate skills fix.
      final dupIssue = issues.firstWhere((i) => i.id == 'dup-skills');
      final deduped = dupIssue.applyFix!(fixed);
      expect(deduped.skills, ['Dart', 'Flutter']);
    });
  });

  group('Multi-format exporters', () {
    test('builds valid PDF bytes without errors', () async {
      final bytes = await buildResumePdf(
        ResumeData.sample(),
        kResumeTemplates.first,
      );
      expect(bytes.length, greaterThan(1000));
      expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
    });

    test('builds valid OOXML DOCX zip archive with escaped XML', () {
      final data = ResumeData.sample().copyWith(
        headline: 'R&D Engineer <Mobile>',
      );
      final bytes = buildResumeDocx(data, kResumeTemplates.first);
      final archive = ZipDecoder().decodeBytes(bytes);
      final names = archive.files.map((f) => f.name).toSet();

      expect(names, contains('[Content_Types].xml'));
      expect(names, contains('_rels/.rels'));
      expect(names, contains('word/styles.xml'));
      expect(names, contains('word/document.xml'));

      final docXml = utf8.decode(
        archive.files.firstWhere((f) => f.name == 'word/document.xml').content,
      );
      expect(docXml, contains('Ananya Nair'));
      expect(docXml, contains('R&amp;D Engineer &lt;Mobile&gt;'));
    });

    test('builds clean HTML and Markdown outputs', () {
      final html = buildResumeHtml(ResumeData.sample(), kResumeTemplates[5]);
      expect(html, contains('<!DOCTYPE html>'));
      expect(html, contains('Ananya Nair'));
      expect(html, contains('@media print'));

      final md = buildResumeMarkdown(ResumeData.sample());
      expect(md, contains('# Ananya Nair'));
      expect(md, contains('## Experience'));
    });
  });

  group('ReFillApp studio widget tests', () {
    testWidgets('filters Sleek + Modern templates and preserves entered data',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const ReFillApp());
      await tester.pumpAndSettle();

      expect(find.text('Showing all 16 templates'), findsOneWidget);

      await tester.tap(find.byKey(const Key('filter-sleek')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('filter-modern')));
      await tester.pumpAndSettle();

      expect(find.textContaining('matching Sleek + Modern'), findsOneWidget);
      expect(find.byKey(const Key('template-obsidian-line')), findsOneWidget);
      expect(find.byKey(const Key('template-bramwell-serif')), findsNothing);

      // Select Nocturne Split and verify live preview updates while keeping name.
      final nocturneCard = find.byKey(const Key('template-nocturne-split'));
      await tester.ensureVisible(nocturneCard);
      await tester.tap(nocturneCard);
      await tester.pumpAndSettle();
      expect(find.textContaining('Nocturne Split • Live Preview'), findsOneWidget);
      expect(find.text('Ananya Nair'), findsOneWidget);
    });

    testWidgets('review tab flags typos and applies one-click fix',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final dataWithTypo = ResumeData.sample().copyWith(
        summary: 'Product engineer with 5 years of experiance building apps.',
      );
      await tester.pumpWidget(ReFillApp(initialData: dataWithTypo));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('tab-review')));
      await tester.pumpAndSettle();

      expect(find.text('Possible typo: "experiance"'), findsOneWidget);
      await tester.tap(find.byKey(const Key('fix-typo-summary-experiance')));
      await tester.pumpAndSettle();

      expect(find.text('Possible typo: "experiance"'), findsNothing);
      expect(find.textContaining('Looks clean and natural'), findsOneWidget);
    });

    testWidgets('export dialog invokes export callback with chosen format',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      ExportFormat? exportedFormat;
      await tester.pumpWidget(
        ReFillApp(
          onExport: (data, template, format) async {
            exportedFormat = format;
            return Uri.parse('file:///tmp/ananya_nair_resume.docx');
          },
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open-export-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('export-docx')));
      await tester.pumpAndSettle();

      expect(exportedFormat, ExportFormat.docx);
      expect(
        find.text('Exported ananya_nair_resume.docx successfully.'),
        findsOneWidget,
      );
    });

    testWidgets('renders ReFillLogo and supports adding and removing a photo',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final samplePng = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
      );

      await tester.pumpWidget(
        ReFillApp(
          onPickPhoto: () async => (
            bytes: Uint8List.fromList(samplePng),
            name: 'avatar.png',
            mimeType: 'image/png',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ReFillLogo), findsOneWidget);
      expect(find.byKey(const Key('preview-photo')), findsNothing);

      await tester.tap(find.byKey(const Key('tab-details')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('pick-photo-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('editor-photo-thumb')), findsOneWidget);
      expect(find.byKey(const Key('preview-photo')), findsOneWidget);
      expect(find.text('avatar.png'), findsOneWidget);

      await tester.tap(find.byKey(const Key('remove-photo-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('editor-photo-thumb')), findsNothing);
      expect(find.byKey(const Key('preview-photo')), findsNothing);
    });
  });

  group('Profile photo exports', () {
    final samplePng = Uint8List.fromList(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
      ),
    );

    test('embeds photo cleanly in PDF, DOCX, and HTML outputs', () async {
      final data = ResumeData.sample().copyWith(
        photoBytes: samplePng,
        photoName: 'portrait.png',
        photoMimeType: 'image/png',
      );

      final pdfBytes = await buildResumePdf(data, kResumeTemplates.first);
      expect(ascii.decode(pdfBytes.take(5).toList()), '%PDF-');
      final pdfNoPhoto = await buildResumePdf(
        ResumeData.sample(),
        kResumeTemplates.first,
      );
      expect(pdfBytes.length, greaterThan(pdfNoPhoto.length));

      final docxBytes = buildResumeDocx(data, kResumeTemplates.first);
      final archive = ZipDecoder().decodeBytes(docxBytes);
      final names = archive.files.map((f) => f.name).toSet();
      expect(names, contains('word/media/profile_photo.png'));
      final docXml = utf8.decode(
        archive.files.firstWhere((f) => f.name == 'word/document.xml').content,
      );
      expect(docXml, contains('<w:drawing>'));
      final relsXml = utf8.decode(
        archive.files
            .firstWhere((f) => f.name == 'word/_rels/document.xml.rels')
            .content,
      );
      expect(relsXml, contains('media/profile_photo.png'));

      final html = buildResumeHtml(data, kResumeTemplates.first);
      expect(html, contains('data:image/png;base64,'));
    });
  });

  group('AI assistant & free chat handoff', () {
    test('buildWebHandoffPrompt includes human-style rules and user notes', () {
      final prompt = buildWebHandoffPrompt(
        currentData: ResumeData.sample(),
        userRequest: 'Worked at Pine Labs as a backend engineer.',
      );
      expect(prompt, contains('Avoid robotic or cliché words'));
      expect(prompt, contains('Ananya Nair'));
      expect(prompt, contains('Pine Labs'));
    });

    test('parseAiResumeProposal handles fenced JSON and preserves photo', () {
      final samplePng = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]);
      final current = ResumeData.sample().copyWith(
        photoBytes: samplePng,
        photoName: 'me.png',
        photoMimeType: 'image/png',
      );
      const rawReply = '''
Here is your updated resume:
```json
{
  "changeSummary": "Tightened the summary and kept wording natural.",
  "notes": ["Consider adding dates for your latest role."],
  "resume": {
    "fullName": "Ananya Nair",
    "headline": "Senior Product Engineer",
    "summary": "Engineer building reliable mobile and web products.",
    "skillsText": "Flutter, Dart, SQLite"
  }
}
```
''';

      final proposal = parseAiResumeProposal(
        rawResponse: rawReply,
        currentData: current,
      );

      expect(proposal.changeSummary, contains('Tightened the summary'));
      expect(proposal.followUpNotes, hasLength(1));
      expect(proposal.proposedData.headline, 'Senior Product Engineer');
      expect(proposal.proposedData.photoBytes, samplePng);
      expect(proposal.proposedData.photoName, 'me.png');
    });

    test('AiResumeClient calls Gemini, Claude, and OpenAI-compatible endpoints',
        () async {
      final capturedRequests = <http.Request>[];
      final mockClient = MockClient((req) async {
        capturedRequests.add(req);
        if (req.url.host.contains('googleapis.com')) {
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text': jsonEncode({
                          'changeSummary': 'Gemini edit',
                          'notes': [],
                          'resume': {'summary': 'Updated by Gemini.'},
                        }),
                      },
                    ],
                  },
                },
              ],
            }),
            200,
          );
        }
        if (req.url.host.contains('anthropic.com')) {
          return http.Response(
            jsonEncode({
              'content': [
                {
                  'text': jsonEncode({
                    'changeSummary': 'Claude edit',
                    'notes': [],
                    'resume': {'summary': 'Updated by Claude.'},
                  }),
                },
              ],
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'changeSummary': 'OpenAI edit',
                    'notes': [],
                    'resume': {'summary': 'Updated by OpenAI.'},
                  }),
                },
              },
            ],
          }),
          200,
        );
      });

      final client = AiResumeClient(httpClient: mockClient);

      final gemini = await client.generateProposal(
        config: const AiConnectionConfig(
          provider: AiProvider.gemini,
          apiKey: 'test-gemini-key',
          model: 'gemini-2.5-flash',
          baseUrl: 'https://generativelanguage.googleapis.com/v1beta',
        ),
        currentData: ResumeData.sample(),
        userRequest: 'Polish summary',
      );
      expect(gemini.proposedData.summary, 'Updated by Gemini.');

      final claude = await client.generateProposal(
        config: const AiConnectionConfig(
          provider: AiProvider.claude,
          apiKey: 'test-claude-key',
          model: 'claude-sonnet-4-20250514',
          baseUrl: 'https://api.anthropic.com/v1',
        ),
        currentData: ResumeData.sample(),
        userRequest: 'Polish summary',
      );
      expect(claude.proposedData.summary, 'Updated by Claude.');
      expect(
        capturedRequests[1].headers['anthropic-dangerous-direct-browser-access'],
        'true',
      );

      final openai = await client.generateProposal(
        config: const AiConnectionConfig(
          provider: AiProvider.openai,
          apiKey: 'test-openai-key',
          model: 'gpt-4o-mini',
          baseUrl: 'https://api.openai.com/v1',
        ),
        currentData: ResumeData.sample(),
        userRequest: 'Polish summary',
      );
      expect(openai.proposedData.summary, 'Updated by OpenAI.');
    });

    testWidgets('AI tab connects provider, reviews proposal, and applies changes',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ReFillApp(
          onGenerateAiProposal: (config, data, prompt) async =>
              ResumeAiProposal(
            proposedData: data.copyWith(
              summary: 'Practical engineer who builds fast mobile apps.',
            ),
            changeSummary: 'Rewrote summary in plainer words.',
            followUpNotes: const ['Everything dates cleanly.'],
            rawResponse: '{}',
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('tab-ai')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('ai-api-key-input')),
        'fake-session-key',
      );
      await tester.tap(find.byKey(const Key('ai-connect-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ai-connected-badge')), findsOneWidget);

      final promptField = find.byKey(const Key('ai-prompt-input'));
      await tester.ensureVisible(promptField);
      await tester.enterText(
        promptField,
        'Make my summary simpler and more natural.',
      );
      final generateBtn = find.byKey(const Key('ai-generate-button'));
      await tester.ensureVisible(generateBtn);
      await tester.tap(generateBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('ai-proposal-card')), findsOneWidget);
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold)))
          .clearSnackBars();
      await tester.pumpAndSettle();
      final applyBtn = find.byKey(const Key('ai-apply-button'));
      await tester.ensureVisible(applyBtn);
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();

      expect(
        find.text('Practical engineer who builds fast mobile apps.'),
        findsOneWidget,
      );
    });
  });
}
