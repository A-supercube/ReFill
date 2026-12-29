import '../models/resume_data.dart';

enum IssueSeverity {
  error('Error'),
  warning('Warning'),
  style('Style');

  const IssueSeverity(this.label);
  final String label;
}

enum IssueCategory {
  spelling('Spelling'),
  syntax('Syntax'),
  conflict('Conflict'),
  humanStyle('Human Style');

  const IssueCategory(this.label);
  final String label;
}

class ResumeIssue {
  const ResumeIssue({
    required this.id,
    required this.severity,
    required this.category,
    required this.fieldLabel,
    required this.title,
    required this.description,
    this.suggestion,
    this.fixLabel,
    this.applyFix,
  });

  final String id;
  final IssueSeverity severity;
  final IssueCategory category;
  final String fieldLabel;
  final String title;
  final String description;
  final String? suggestion;
  final String? fixLabel;
  final ResumeData Function(ResumeData data)? applyFix;
}

/// Common resume misspellings mapped to clean corrections.
const Map<String, String> _commonTypos = {
  'abillity': 'ability',
  'accomodate': 'accommodate',
  'acheive': 'achieve',
  'acheived': 'achieved',
  'acheivement': 'achievement',
  'adress': 'address',
  'agressive': 'aggressive',
  'anaylsis': 'analysis',
  'aplication': 'application',
  'appilcation': 'application',
  'architechture': 'architecture',
  'assitant': 'assistant',
  'automaticaly': 'automatically',
  'bacheler': 'bachelor',
  'begining': 'beginning',
  'beleive': 'believe',
  'buisness': 'business',
  'busines': 'business',
  'calender': 'calendar',
  'capabilites': 'capabilities',
  'catagory': 'category',
  'certficate': 'certificate',
  'certifed': 'certified',
  'colaborate': 'collaborate',
  'colaborated': 'collaborated',
  'colleage': 'colleague',
  'commited': 'committed',
  'commitee': 'committee',
  'communicaton': 'communication',
  'compnay': 'company',
  'consistant': 'consistent',
  'coordiante': 'coordinate',
  'coordianted': 'coordinated',
  'custumer': 'customer',
  'databse': 'database',
  'decison': 'decision',
  'definately': 'definitely',
  'deliverd': 'delivered',
  'departmant': 'department',
  'deploment': 'deployment',
  'desing': 'design',
  'developement': 'development',
  'devoloper': 'developer',
  'dicipline': 'discipline',
  'documentaion': 'documentation',
  'efective': 'effective',
  'effecient': 'efficient',
  'enginer': 'engineer',
  'enginering': 'engineering',
  'enviroment': 'environment',
  'excelent': 'excellent',
  'experiance': 'experience',
  'experianced': 'experienced',
  'familar': 'familiar',
  'finacial': 'financial',
  'fluter': 'flutter',
  'funtional': 'functional',
  'goverment': 'government',
  'graduatedd': 'graduated',
  'guarentee': 'guarantee',
  'impliment': 'implement',
  'implimented': 'implemented',
  'improvment': 'improvement',
  'independant': 'independent',
  'infastructure': 'infrastructure',
  'infromation': 'information',
  'intutive': 'intuitive',
  'javasript': 'JavaScript',
  'knowlege': 'knowledge',
  'kubernets': 'Kubernetes',
  'langauge': 'language',
  'leadershp': 'leadership',
  'liason': 'liaison',
  'maintainance': 'maintenance',
  'managment': 'management',
  'manger': 'manager',
  'microsft': 'Microsoft',
  'millon': 'million',
  'necesary': 'necessary',
  'negotation': 'negotiation',
  'occured': 'occurred',
  'oppurtunity': 'opportunity',
  'optimze': 'optimize',
  'organzation': 'organization',
  'perfomance': 'performance',
  'persistant': 'persistent',
  'potgresql': 'PostgreSQL',
  'proffesional': 'professional',
  'profecient': 'proficient',
  'programing': 'programming',
  'projct': 'project',
  'publically': 'publicly',
  'pyhton': 'Python',
  'qualifcation': 'qualification',
  'qualifcations': 'qualifications',
  'reccomend': 'recommend',
  'recieve': 'receive',
  'recieved': 'received',
  'refered': 'referred',
  'relavent': 'relevant',
  'reponsible': 'responsible',
  'responsibilites': 'responsibilities',
  'responsibilties': 'responsibilities',
  'schedul': 'schedule',
  'seperate': 'separate',
  'simultanously': 'simultaneously',
  'softwar': 'software',
  'soluton': 'solution',
  'specalist': 'specialist',
  'stratagy': 'strategy',
  'structur': 'structure',
  'sucessful': 'successful',
  'sucessfully': 'successfully',
  'sumary': 'summary',
  'supervison': 'supervision',
  'techincal': 'technical',
  'teh': 'the',
  'thier': 'their',
  'tommorow': 'tomorrow',
  'univeristy': 'university',
  'untill': 'until',
  'verison': 'version',
  'writting': 'writing',
};

/// Overused AI/machine-sounding phrases paired with natural human alternatives.
const Map<String, String> _roboticPhrases = {
  'delve into': 'explore',
  'delve': 'look into',
  'tapestry': 'mix',
  'leveraging': 'using',
  'leveraged': 'used',
  'leverage': 'use',
  'utilizing': 'using',
  'utilized': 'used',
  'utilize': 'use',
  'synergy': 'teamwork',
  'spearheaded': 'led',
  'cutting-edge': 'modern',
  'seamlessly': 'smoothly',
  'testament to': 'proof of',
  'in today\'s fast-paced': 'in a fast-moving',
  'results-driven': 'focused',
  'dynamic professional': 'professional',
  'rockstar': 'specialist',
  'thought leader': 'advisor',
  'paradigm shift': 'major change',
  'game-changer': 'significant improvement',
  'holistic approach': 'practical approach',
  'orchestrated': 'coordinated',
  'robust solution': 'dependable system',
  'bespoke': 'custom',
};

String _matchCase(String source, String target) {
  if (source.isEmpty) return target;
  // Preserve explicit brand/acronym casing (e.g. JavaScript, Python).
  if (target != target.toLowerCase()) return target;
  if (source == source.toUpperCase() && source.length > 1) {
    return target.toUpperCase();
  }
  if (source[0] == source[0].toUpperCase()) {
    return target[0].toUpperCase() + target.substring(1);
  }
  return target;
}

class _TextFieldTarget {
  const _TextFieldTarget({
    required this.key,
    required this.label,
    required this.value,
    required this.update,
    this.isProse = false,
  });

  final String key;
  final String label;
  final String value;
  final bool isProse;
  final ResumeData Function(ResumeData data, String nextValue) update;
}

List<_TextFieldTarget> _collectTextTargets(ResumeData data) {
  final targets = <_TextFieldTarget>[
    _TextFieldTarget(
      key: 'fullName',
      label: 'Full Name',
      value: data.fullName,
      update: (d, v) => d.copyWith(fullName: v),
    ),
    _TextFieldTarget(
      key: 'headline',
      label: 'Headline',
      value: data.headline,
      update: (d, v) => d.copyWith(headline: v),
    ),
    _TextFieldTarget(
      key: 'summary',
      label: 'Summary',
      value: data.summary,
      isProse: true,
      update: (d, v) => d.copyWith(summary: v),
    ),
    _TextFieldTarget(
      key: 'skills',
      label: 'Skills',
      value: data.skillsText,
      update: (d, v) => d.copyWith(skillsText: v),
    ),
    _TextFieldTarget(
      key: 'certifications',
      label: 'Certifications',
      value: data.certificationsText,
      update: (d, v) => d.copyWith(certificationsText: v),
    ),
  ];

  for (var i = 0; i < data.experiences.length; i++) {
    final exp = data.experiences[i];
    final prefix = exp.role.trim().isNotEmpty
        ? exp.role.trim()
        : 'Experience ${i + 1}';
    targets.add(
      _TextFieldTarget(
        key: 'exp-$i-role',
        label: '$prefix (Role)',
        value: exp.role,
        update: (d, v) => _updateExperience(d, i, (e) => e.copyWith(role: v)),
      ),
    );
    targets.add(
      _TextFieldTarget(
        key: 'exp-$i-company',
        label: '$prefix (Company)',
        value: exp.company,
        update: (d, v) =>
            _updateExperience(d, i, (e) => e.copyWith(company: v)),
      ),
    );
    targets.add(
      _TextFieldTarget(
        key: 'exp-$i-highlights',
        label: '$prefix (Highlights)',
        value: exp.highlights,
        isProse: true,
        update: (d, v) =>
            _updateExperience(d, i, (e) => e.copyWith(highlights: v)),
      ),
    );
  }

  for (var i = 0; i < data.educations.length; i++) {
    final edu = data.educations[i];
    final prefix = edu.degree.trim().isNotEmpty
        ? edu.degree.trim()
        : 'Education ${i + 1}';
    targets.add(
      _TextFieldTarget(
        key: 'edu-$i-degree',
        label: '$prefix (Degree)',
        value: edu.degree,
        update: (d, v) => _updateEducation(d, i, (e) => e.copyWith(degree: v)),
      ),
    );
    targets.add(
      _TextFieldTarget(
        key: 'edu-$i-institution',
        label: '$prefix (Institution)',
        value: edu.institution,
        update: (d, v) =>
            _updateEducation(d, i, (e) => e.copyWith(institution: v)),
      ),
    );
    targets.add(
      _TextFieldTarget(
        key: 'edu-$i-notes',
        label: '$prefix (Notes)',
        value: edu.notes,
        isProse: true,
        update: (d, v) => _updateEducation(d, i, (e) => e.copyWith(notes: v)),
      ),
    );
  }

  for (var i = 0; i < data.projects.length; i++) {
    final proj = data.projects[i];
    final prefix = proj.name.trim().isNotEmpty
        ? proj.name.trim()
        : 'Project ${i + 1}';
    targets.add(
      _TextFieldTarget(
        key: 'proj-$i-name',
        label: '$prefix (Name)',
        value: proj.name,
        update: (d, v) => _updateProject(d, i, (p) => p.copyWith(name: v)),
      ),
    );
    targets.add(
      _TextFieldTarget(
        key: 'proj-$i-summary',
        label: '$prefix (Summary)',
        value: proj.summary,
        isProse: true,
        update: (d, v) => _updateProject(d, i, (p) => p.copyWith(summary: v)),
      ),
    );
  }

  return targets;
}

ResumeData _updateExperience(
  ResumeData data,
  int index,
  ExperienceEntry Function(ExperienceEntry) transform,
) {
  final next = [...data.experiences];
  if (index >= 0 && index < next.length) {
    next[index] = transform(next[index]);
  }
  return data.copyWith(experiences: next);
}

ResumeData _updateEducation(
  ResumeData data,
  int index,
  EducationEntry Function(EducationEntry) transform,
) {
  final next = [...data.educations];
  if (index >= 0 && index < next.length) {
    next[index] = transform(next[index]);
  }
  return data.copyWith(educations: next);
}

ResumeData _updateProject(
  ResumeData data,
  int index,
  ProjectEntry Function(ProjectEntry) transform,
) {
  final next = [...data.projects];
  if (index >= 0 && index < next.length) {
    next[index] = transform(next[index]);
  }
  return data.copyWith(projects: next);
}

/// Runs deterministic spelling, syntax, data-conflict, and human-style checks.
List<ResumeIssue> analyzeResume(ResumeData data) {
  final issues = <ResumeIssue>[];
  final targets = _collectTextTargets(data);

  _checkContactSyntax(data, issues);
  _checkTextQuality(targets, issues);
  _checkDateAndTimelineConflicts(data, issues);
  _checkDuplicates(data, issues);
  _checkSummaryExperienceClaim(data, issues);
  _checkRepetitiveBulletOpenings(data, issues);

  issues.sort((a, b) => a.severity.index.compareTo(b.severity.index));
  return issues;
}

void _checkContactSyntax(ResumeData data, List<ResumeIssue> issues) {
  final email = data.email.trim();
  if (email.isNotEmpty) {
    final emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');
    if (!emailRegex.hasMatch(email)) {
      issues.add(
        ResumeIssue(
          id: 'syntax-email',
          severity: IssueSeverity.error,
          category: IssueCategory.syntax,
          fieldLabel: 'Email',
          title: 'Email address looks malformed',
          description: '"$email" does not look like a valid email address.',
          suggestion: 'Use a format like name@domain.com.',
        ),
      );
    }
  }

  final phone = data.phone.trim();
  if (phone.isNotEmpty) {
    final invalidChars = RegExp(r'[^0-9+\-\s().]');
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (invalidChars.hasMatch(phone) || digits.length < 7 || digits.length > 15) {
      issues.add(
        ResumeIssue(
          id: 'syntax-phone',
          severity: IssueSeverity.warning,
          category: IssueCategory.syntax,
          fieldLabel: 'Phone',
          title: 'Check phone number formatting',
          description:
              '"$phone" has ${digits.length} digits or unexpected characters.',
          suggestion: 'Include 7 to 15 digits with optional country code (+91, +1, etc.).',
        ),
      );
    }
  }

  final website = data.website.trim();
  if (website.isNotEmpty) {
    if (website.contains(' ') || !website.contains('.')) {
      issues.add(
        ResumeIssue(
          id: 'syntax-website',
          severity: IssueSeverity.warning,
          category: IssueCategory.syntax,
          fieldLabel: 'Website / LinkedIn',
          title: 'Link format looks incomplete',
          description: '"$website" should not contain spaces and should include a domain.',
          suggestion: 'Example: linkedin.com/in/yourname',
        ),
      );
    }
  }
}

void _checkTextQuality(
  List<_TextFieldTarget> targets,
  List<ResumeIssue> issues,
) {
  final wordRegex = RegExp(r"\b[A-Za-z']+\b");
  final repeatedWordRegex = RegExp(r'\b([A-Za-z]+)\s+\1\b', caseSensitive: false);
  final doubleSpaceRegex = RegExp(r'[^\n ] {2,}[^\n ]');

  for (final target in targets) {
    final text = target.value;
    if (text.trim().isEmpty) continue;

    // 1. Spelling checks
    final seenTypos = <String>{};
    for (final match in wordRegex.allMatches(text)) {
      final word = match.group(0)!;
      final lower = word.toLowerCase();
      final replacement = _commonTypos[lower];
      if (replacement != null && seenTypos.add(lower)) {
        final fixed = _matchCase(word, replacement);
        issues.add(
          ResumeIssue(
            id: 'typo-${target.key}-$lower',
            severity: IssueSeverity.error,
            category: IssueCategory.spelling,
            fieldLabel: target.label,
            title: 'Possible typo: "$word"',
            description: 'Did you mean "$fixed"?',
            suggestion: fixed,
            fixLabel: 'Fix to "$fixed"',
            applyFix: (data) => target.update(
              data,
              target.value.replaceAll(
                RegExp('\\b${RegExp.escape(word)}\\b'),
                fixed,
              ),
            ),
          ),
        );
      }
    }

    // 2. Repeated consecutive words ("the the")
    final repeatMatch = repeatedWordRegex.firstMatch(text);
    if (repeatMatch != null) {
      final phrase = repeatMatch.group(0)!;
      final single = repeatMatch.group(1)!;
      issues.add(
        ResumeIssue(
          id: 'repeat-${target.key}-${single.toLowerCase()}',
          severity: IssueSeverity.error,
          category: IssueCategory.syntax,
          fieldLabel: target.label,
          title: 'Repeated word: "$phrase"',
          description: 'Remove the duplicate word for cleaner reading.',
          suggestion: single,
          fixLabel: 'Replace with "$single"',
          applyFix: (data) => target.update(
            data,
            target.value.replaceAll(repeatedWordRegex, single),
          ),
        ),
      );
    }

    // 3. Double spaces
    if (doubleSpaceRegex.hasMatch(text)) {
      issues.add(
        ResumeIssue(
          id: 'spaces-${target.key}',
          severity: IssueSeverity.warning,
          category: IssueCategory.syntax,
          fieldLabel: target.label,
          title: 'Extra spaces detected',
          description: 'Multiple consecutive spaces can break visual alignment.',
          fixLabel: 'Clean spacing',
          applyFix: (data) => target.update(
            data,
            target.value
                .split('\n')
                .map((line) => line.replaceAll(RegExp(r' {2,}'), ' ').trimRight())
                .join('\n'),
          ),
        ),
      );
    }

    // 4. Unbalanced parentheses
    final openParens = '('.allMatches(text).length;
    final closeParens = ')'.allMatches(text).length;
    if (openParens != closeParens) {
      issues.add(
        ResumeIssue(
          id: 'parens-${target.key}',
          severity: IssueSeverity.warning,
          category: IssueCategory.syntax,
          fieldLabel: target.label,
          title: 'Unmatched parentheses',
          description:
              'Found $openParens "(" and $closeParens ")" in this section.',
          suggestion: 'Close or remove the stray parenthesis.',
        ),
      );
    }

    // 5. Lowercase start of prose lines/bullets
    if (target.isProse) {
      final lines = cleanBullets(text);
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (RegExp(r'^[a-z]').hasMatch(line)) {
          final preview =
              line.length > 44 ? '${line.substring(0, 44)}...' : line;
          issues.add(
            ResumeIssue(
              id: 'cap-${target.key}-$i',
              severity: IssueSeverity.style,
              category: IssueCategory.syntax,
              fieldLabel: target.label,
              title: 'Line starts with lowercase',
              description: '"$preview" should usually start with a capital letter.',
              fixLabel: 'Capitalize',
              applyFix: (data) {
                final rawLines = target.value.split('\n');
                var nonEmptyIdx = 0;
                for (var r = 0; r < rawLines.length; r++) {
                  final trimmed = rawLines[r].trimLeft();
                  if (trimmed.isEmpty) continue;
                  if (nonEmptyIdx == i) {
                    rawLines[r] = rawLines[r].replaceFirstMapped(
                      RegExp(r'^(\s*[-*•·]?\s*)([a-z])'),
                      (m) => '${m.group(1)}${m.group(2)!.toUpperCase()}',
                    );
                    break;
                  }
                  nonEmptyIdx++;
                }
                return target.update(data, rawLines.join('\n'));
              },
            ),
          );
          break;
        }
      }
    }

    // 6. Robotic / AI-cliché phrase detection (human-made filter check)
    if (target.isProse) {
      final lowerText = text.toLowerCase();
      final flagged = <String>{};
      for (final entry in _roboticPhrases.entries) {
        final phrase = entry.key;
        final alternative = entry.value;
        final pattern = RegExp('\\b${RegExp.escape(phrase)}\\b', caseSensitive: false);
        final match = pattern.firstMatch(lowerText);
        if (match != null && flagged.add(alternative)) {
          final original = text.substring(match.start, match.end);
          final replacement = _matchCase(original, alternative);
          issues.add(
            ResumeIssue(
              id: 'style-${target.key}-$phrase',
              severity: IssueSeverity.style,
              category: IssueCategory.humanStyle,
              fieldLabel: target.label,
              title: 'Sounds generic or AI-written: "$original"',
              description:
                  'Recruiters and filters see this phrase often. Prefer plain, direct language like "$replacement".',
              suggestion: replacement,
              fixLabel: 'Use "$replacement"',
              applyFix: (data) => target.update(
                data,
                target.value.replaceAllMapped(
                  pattern,
                  (m) => _matchCase(m.group(0)!, alternative),
                ),
              ),
            ),
          );
        }
      }
    }
  }
}

void _checkDateAndTimelineConflicts(
  ResumeData data,
  List<ResumeIssue> issues,
) {
  final currentYear = DateTime.now().year;
  final currentMonthSort = ParsedResumeDate.now().sortValue;
  final datedExperiences = <(int idx, String label, ParsedResumeDate start, ParsedResumeDate end)>[];
  var monthBasedCount = 0;
  var yearOnlyCount = 0;

  for (var i = 0; i < data.experiences.length; i++) {
    final exp = data.experiences[i];
    if (!exp.hasContent) continue;
    final label = exp.role.trim().isNotEmpty
        ? exp.role.trim()
        : 'Experience ${i + 1}';

    final rawStart = exp.startDate.trim();
    final rawEnd = exp.endDate.trim();
    final start = parseResumeDate(rawStart);
    final end = exp.isCurrent ? ParsedResumeDate.now() : parseResumeDate(rawEnd);

    if (rawStart.isNotEmpty && start == null) {
      issues.add(
        ResumeIssue(
          id: 'date-parse-exp-start-$i',
          severity: IssueSeverity.warning,
          category: IssueCategory.syntax,
          fieldLabel: label,
          title: 'Unrecognized start date',
          description:
              '"$rawStart" could not be checked for timeline conflicts.',
          suggestion: 'Use a format like "Feb 2025" or "2025".',
        ),
      );
    }

    if (!exp.isCurrent && rawEnd.isNotEmpty && end == null) {
      issues.add(
        ResumeIssue(
          id: 'date-parse-exp-end-$i',
          severity: IssueSeverity.warning,
          category: IssueCategory.syntax,
          fieldLabel: label,
          title: 'Unrecognized end date',
          description: '"$rawEnd" could not be checked for timeline conflicts.',
          suggestion: 'Use "Mar 2026", "2026", or toggle Current role.',
        ),
      );
    }

    if (start == null && !exp.isCurrent && rawEnd.isNotEmpty && end != null) {
      issues.add(
        ResumeIssue(
          id: 'date-missing-start-exp-$i',
          severity: IssueSeverity.warning,
          category: IssueCategory.conflict,
          fieldLabel: label,
          title: 'End date provided without start date',
          description:
              'You entered "$rawEnd" without a start date. If you prefer not to list dates, leave both blank so the template omits the line cleanly.',
        ),
      );
    }

    if (start != null) {
      if (start.hasMonth) {
        monthBasedCount++;
      } else {
        yearOnlyCount++;
      }
      if (start.year < 1950 || start.year > currentYear + 2) {
        issues.add(
          ResumeIssue(
            id: 'date-range-exp-start-$i',
            severity: IssueSeverity.error,
            category: IssueCategory.conflict,
            fieldLabel: label,
            title: 'Implausible start year (${start.year})',
            description: 'Double-check "$rawStart" for a typing error.',
          ),
        );
      } else if (start.sortValue > currentMonthSort + 1) {
        issues.add(
          ResumeIssue(
            id: 'date-future-exp-$i',
            severity: IssueSeverity.warning,
            category: IssueCategory.conflict,
            fieldLabel: label,
            title: 'Start date is in the future',
            description: '"$rawStart" is later than the current month.',
          ),
        );
      }
    }

    if (end != null && !end.isCurrent) {
      if (end.hasMonth) {
        monthBasedCount++;
      } else {
        yearOnlyCount++;
      }
      if (end.year < 1950 || end.year > currentYear + 2) {
        issues.add(
          ResumeIssue(
            id: 'date-range-exp-end-$i',
            severity: IssueSeverity.error,
            category: IssueCategory.conflict,
            fieldLabel: label,
            title: 'Implausible end year (${end.year})',
            description: 'Double-check "$rawEnd" for a typing error.',
          ),
        );
      }
    }

    if (start != null && end != null) {
      if (end.sortValue < start.sortValue) {
        issues.add(
          ResumeIssue(
            id: 'date-reversed-exp-$i',
            severity: IssueSeverity.error,
            category: IssueCategory.conflict,
            fieldLabel: label,
            title: 'End date is earlier than start date',
            description:
                '"${exp.dateRangeText}" runs backward. Check the years or swap the dates.',
          ),
        );
      } else {
        datedExperiences.add((i, label, start, end));
      }
    }
  }

  // Check overlapping roles (only flag meaningful overlaps > 1 month).
  for (var i = 0; i < datedExperiences.length; i++) {
    for (var j = i + 1; j < datedExperiences.length; j++) {
      final a = datedExperiences[i];
      final b = datedExperiences[j];
      final overlapStart = a.$3.sortValue > b.$3.sortValue
          ? a.$3.sortValue
          : b.$3.sortValue;
      final overlapEnd = a.$4.sortValue < b.$4.sortValue
          ? a.$4.sortValue
          : b.$4.sortValue;
      if (overlapEnd - overlapStart >= 2) {
        issues.add(
          ResumeIssue(
            id: 'overlap-exp-${a.$1}-${b.$1}',
            severity: IssueSeverity.warning,
            category: IssueCategory.conflict,
            fieldLabel: 'Experience Timeline',
            title: 'Overlapping dates between two roles',
            description:
                '"${a.$2}" and "${b.$2}" overlap by ${overlapEnd - overlapStart} months. Confirm if both were concurrent or adjust the end date.',
          ),
        );
      }
    }
  }

  // Education date checks
  for (var i = 0; i < data.educations.length; i++) {
    final edu = data.educations[i];
    if (!edu.hasContent) continue;
    final label = edu.degree.trim().isNotEmpty
        ? edu.degree.trim()
        : 'Education ${i + 1}';
    final start = parseResumeDate(edu.startDate);
    final end = parseResumeDate(edu.endDate);

    if (edu.startDate.trim().isNotEmpty && start == null) {
      issues.add(
        ResumeIssue(
          id: 'date-parse-edu-start-$i',
          severity: IssueSeverity.warning,
          category: IssueCategory.syntax,
          fieldLabel: label,
          title: 'Unrecognized education start date',
          description: '"${edu.startDate.trim()}" should look like "2019" or "Aug 2019".',
        ),
      );
    }
    if (edu.endDate.trim().isNotEmpty && end == null) {
      issues.add(
        ResumeIssue(
          id: 'date-parse-edu-end-$i',
          severity: IssueSeverity.warning,
          category: IssueCategory.syntax,
          fieldLabel: label,
          title: 'Unrecognized education end date',
          description: '"${edu.endDate.trim()}" should look like "2023" or "May 2023".',
        ),
      );
    }
    if (start != null && (start.year < 1950 || start.year > currentYear + 8)) {
      issues.add(
        ResumeIssue(
          id: 'date-range-edu-start-$i',
          severity: IssueSeverity.error,
          category: IssueCategory.conflict,
          fieldLabel: label,
          title: 'Implausible start year (${start.year})',
          description: 'Double-check "${edu.startDate.trim()}".',
        ),
      );
    }
    if (end != null && (end.year < 1950 || end.year > currentYear + 8)) {
      issues.add(
        ResumeIssue(
          id: 'date-range-edu-end-$i',
          severity: IssueSeverity.error,
          category: IssueCategory.conflict,
          fieldLabel: label,
          title: 'Implausible graduation year (${end.year})',
          description: 'Double-check "${edu.endDate.trim()}".',
        ),
      );
    }
    if (start != null && end != null && end.sortValue < start.sortValue) {
      issues.add(
        ResumeIssue(
          id: 'date-reversed-edu-$i',
          severity: IssueSeverity.error,
          category: IssueCategory.conflict,
          fieldLabel: label,
          title: 'Education dates are reversed',
          description: '"${edu.dateRangeText}" ends before it starts.',
        ),
      );
    }
  }

  if (monthBasedCount > 0 && yearOnlyCount > 0) {
    issues.add(
      ResumeIssue(
        id: 'date-inconsistent-format',
        severity: IssueSeverity.style,
        category: IssueCategory.conflict,
        fieldLabel: 'Experience Dates',
        title: 'Mixed date styles',
        description:
            'Some experience dates include months (e.g. "Feb 2025") while others only list a year. Keeping one style looks more deliberate.',
      ),
    );
  }
}

void _checkDuplicates(ResumeData data, List<ResumeIssue> issues) {
  final seenSkills = <String>{};
  final duplicateSkills = <String>[];
  for (final skill in data.skills) {
    final key = skill.toLowerCase();
    if (!seenSkills.add(key)) {
      duplicateSkills.add(skill);
    }
  }
  if (duplicateSkills.isNotEmpty) {
    issues.add(
      ResumeIssue(
        id: 'dup-skills',
        severity: IssueSeverity.warning,
        category: IssueCategory.conflict,
        fieldLabel: 'Skills',
        title: 'Duplicate skills listed',
        description: 'Repeated: ${duplicateSkills.join(', ')}.',
        fixLabel: 'Remove duplicates',
        applyFix: (d) {
          final seen = <String>{};
          final unique = d.skills
              .where((s) => seen.add(s.toLowerCase()))
              .join(', ');
          return d.copyWith(skillsText: unique);
        },
      ),
    );
  }

  final seenExp = <String>{};
  for (final exp in data.visibleExperiences) {
    final key = '${exp.role.trim().toLowerCase()}|${exp.company.trim().toLowerCase()}';
    if (exp.role.trim().isNotEmpty && exp.company.trim().isNotEmpty && !seenExp.add(key)) {
      issues.add(
        ResumeIssue(
          id: 'dup-exp-$key',
          severity: IssueSeverity.warning,
          category: IssueCategory.conflict,
          fieldLabel: 'Experience',
          title: 'Duplicate role entry',
          description: '"${exp.role.trim()}" at "${exp.company.trim()}" appears more than once.',
        ),
      );
    }
  }

  final seenEdu = <String>{};
  for (final edu in data.visibleEducations) {
    final key =
        '${edu.degree.trim().toLowerCase()}|${edu.institution.trim().toLowerCase()}';
    if (edu.degree.trim().isNotEmpty &&
        edu.institution.trim().isNotEmpty &&
        !seenEdu.add(key)) {
      issues.add(
        ResumeIssue(
          id: 'dup-edu-$key',
          severity: IssueSeverity.warning,
          category: IssueCategory.conflict,
          fieldLabel: 'Education',
          title: 'Duplicate qualification entry',
          description:
              '"${edu.degree.trim()}" at "${edu.institution.trim()}" appears more than once.',
        ),
      );
    }
  }
}

void _checkSummaryExperienceClaim(ResumeData data, List<ResumeIssue> issues) {
  final summary = data.summary;
  if (summary.trim().isEmpty) return;

  final calculatedYears = data.calculatedExperienceYears;
  if (calculatedYears == null) return;

  final match = RegExp(
    r'\b(\d+(?:\.\d+)?)\+?\s+years?\s+(?:of\s+)?experience\b',
    caseSensitive: false,
  ).firstMatch(summary);
  if (match == null) return;

  final claimed = double.tryParse(match.group(1)!);
  if (claimed == null) return;

  if ((claimed - calculatedYears).abs() >= 2.0) {
    final roundedActual = calculatedYears.toStringAsFixed(1);
    issues.add(
      ResumeIssue(
        id: 'conflict-years-experience',
        severity: IssueSeverity.warning,
        category: IssueCategory.conflict,
        fieldLabel: 'Summary vs Experience',
        title: 'Experience count may conflict with dates',
        description:
            'Your summary mentions "${match.group(0)}", while your dated roles cover roughly $roundedActual years. Make sure they match (or clarify earlier unlisted roles).',
      ),
    );
  }
}

void _checkRepetitiveBulletOpenings(ResumeData data, List<ResumeIssue> issues) {
  final counts = <String, int>{};
  for (final exp in data.visibleExperiences) {
    for (final bullet in exp.bulletList) {
      final firstWord = bullet.split(RegExp(r'\s+')).first.toLowerCase();
      if (firstWord.length > 3) {
        counts[firstWord] = (counts[firstWord] ?? 0) + 1;
      }
    }
  }

  for (final entry in counts.entries) {
    if (entry.value >= 3) {
      issues.add(
        ResumeIssue(
          id: 'style-repeat-opener-${entry.key}',
          severity: IssueSeverity.style,
          category: IssueCategory.humanStyle,
          fieldLabel: 'Experience Bullets',
          title: 'Repeated bullet opener: "${entry.key}"',
          description:
              '${entry.value} bullet points start with "${entry.key}". Varying your openings makes the resume read more naturally.',
        ),
      );
    }
  }
}
