import 'dart:math' as math;
import 'dart:typed_data';

/// A parsed resume date used for conflict and timeline checks.
class ParsedResumeDate {
  const ParsedResumeDate({
    required this.year,
    required this.month,
    required this.hasMonth,
    required this.isCurrent,
  });

  final int year;
  final int month;
  final bool hasMonth;
  final bool isCurrent;

  /// Linear sortable index (months since year 0).
  int get sortValue => year * 12 + month;

  /// Convenience constructor for "Present" / "Current".
  static ParsedResumeDate now() {
    final today = DateTime.now();
    return ParsedResumeDate(
      year: today.year,
      month: today.month,
      hasMonth: true,
      isCurrent: true,
    );
  }
}

const Map<String, int> _monthMap = {
  'jan': 1,
  'january': 1,
  'feb': 2,
  'february': 2,
  'mar': 3,
  'march': 3,
  'apr': 4,
  'april': 4,
  'may': 5,
  'jun': 6,
  'june': 6,
  'jul': 7,
  'july': 7,
  'aug': 8,
  'august': 8,
  'sep': 9,
  'sept': 9,
  'september': 9,
  'oct': 10,
  'october': 10,
  'nov': 11,
  'november': 11,
  'dec': 12,
  'december': 12,
};

/// Parses free-form resume dates like `Feb 2025`, `2025-02`, `02/2025`,
/// `2025`, or `Present`. Returns `null` if blank or unrecognized.
ParsedResumeDate? parseResumeDate(String raw) {
  final text = raw.trim().toLowerCase();
  if (text.isEmpty) return null;

  if (text == 'present' || text == 'current' || text == 'now' || text == 'ongoing') {
    return ParsedResumeDate.now();
  }

  // Year only: 2024
  final yearOnly = RegExp(r'^(\d{4})$').firstMatch(text);
  if (yearOnly != null) {
    final year = int.parse(yearOnly.group(1)!);
    return ParsedResumeDate(year: year, month: 6, hasMonth: false, isCurrent: false);
  }

  // YYYY-MM or YYYY/MM
  final isoMonth = RegExp(r'^(\d{4})[-/](\d{1,2})$').firstMatch(text);
  if (isoMonth != null) {
    final year = int.parse(isoMonth.group(1)!);
    final month = int.parse(isoMonth.group(2)!);
    if (month < 1 || month > 12) return null;
    return ParsedResumeDate(year: year, month: month, hasMonth: true, isCurrent: false);
  }

  // MM/YYYY or MM-YYYY
  final slashMonth = RegExp(r'^(\d{1,2})[-/](\d{4})$').firstMatch(text);
  if (slashMonth != null) {
    final month = int.parse(slashMonth.group(1)!);
    final year = int.parse(slashMonth.group(2)!);
    if (month < 1 || month > 12) return null;
    return ParsedResumeDate(year: year, month: month, hasMonth: true, isCurrent: false);
  }

  // Month YYYY or Month, YYYY (e.g. Feb 2025, September 2021)
  final monthYear = RegExp(r'^([a-z]+)\.?,?\s+(\d{4})$').firstMatch(text);
  if (monthYear != null) {
    final month = _monthMap[monthYear.group(1)!];
    if (month == null) return null;
    final year = int.parse(monthYear.group(2)!);
    return ParsedResumeDate(year: year, month: month, hasMonth: true, isCurrent: false);
  }

  // YYYY Month (e.g. 2025 Feb)
  final yearMonth = RegExp(r'^(\d{4})\s+([a-z]+)\.?$').firstMatch(text);
  if (yearMonth != null) {
    final year = int.parse(yearMonth.group(1)!);
    final month = _monthMap[yearMonth.group(2)!];
    if (month == null) return null;
    return ParsedResumeDate(year: year, month: month, hasMonth: true, isCurrent: false);
  }

  return null;
}

/// Joins non-empty trimmed values with [separator] so missing fields never
/// leave dangling dividers or empty gaps.
String joinNonEmpty(Iterable<String> parts, {String separator = ' • '}) {
  return parts.map((p) => p.trim()).where((p) => p.isNotEmpty).join(separator);
}

/// Formats an optional start/end date pair cleanly. Returns `''` when neither
/// date is provided so templates omit the line completely without blank space.
String formatDateRange(String startDate, String endDate, {bool isCurrent = false}) {
  final start = startDate.trim();
  final end = isCurrent ? 'Present' : endDate.trim();
  if (start.isEmpty && end.isEmpty) return '';
  if (start.isNotEmpty && end.isEmpty) return start;
  if (start.isEmpty && end.isNotEmpty) return end;
  return '$start – $end';
}

/// Splits multi-line highlights into clean non-empty bullet items without
/// leading bullet markers.
List<String> cleanBullets(String raw) {
  return raw
      .split('\n')
      .map((line) => line.trim().replaceFirst(RegExp(r'^[-*•·]\s*'), '').trim())
      .where((line) => line.isNotEmpty)
      .toList();
}

/// Parses comma/newline separated tags cleanly while preserving order.
List<String> parseTagList(String raw) {
  return raw
      .split(RegExp(r'[,;\n]'))
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList();
}

class ExperienceEntry {
  const ExperienceEntry({
    required this.id,
    this.role = '',
    this.company = '',
    this.location = '',
    this.startDate = '',
    this.endDate = '',
    this.isCurrent = false,
    this.highlights = '',
  });

  final String id;
  final String role;
  final String company;
  final String location;
  final String startDate;
  final String endDate;
  final bool isCurrent;
  final String highlights;

  bool get hasContent =>
      role.trim().isNotEmpty ||
      company.trim().isNotEmpty ||
      location.trim().isNotEmpty ||
      startDate.trim().isNotEmpty ||
      endDate.trim().isNotEmpty ||
      isCurrent ||
      highlights.trim().isNotEmpty;

  String get dateRangeText =>
      formatDateRange(startDate, endDate, isCurrent: isCurrent);

  String get organizationLine => joinNonEmpty([company, location], separator: ', ');

  List<String> get bulletList => cleanBullets(highlights);

  ExperienceEntry copyWith({
    String? role,
    String? company,
    String? location,
    String? startDate,
    String? endDate,
    bool? isCurrent,
    String? highlights,
  }) {
    return ExperienceEntry(
      id: id,
      role: role ?? this.role,
      company: company ?? this.company,
      location: location ?? this.location,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      isCurrent: isCurrent ?? this.isCurrent,
      highlights: highlights ?? this.highlights,
    );
  }
}

class EducationEntry {
  const EducationEntry({
    required this.id,
    this.degree = '',
    this.institution = '',
    this.location = '',
    this.startDate = '',
    this.endDate = '',
    this.grade = '',
    this.notes = '',
  });

  final String id;
  final String degree;
  final String institution;
  final String location;
  final String startDate;
  final String endDate;
  final String grade;
  final String notes;

  bool get hasContent =>
      degree.trim().isNotEmpty ||
      institution.trim().isNotEmpty ||
      location.trim().isNotEmpty ||
      startDate.trim().isNotEmpty ||
      endDate.trim().isNotEmpty ||
      grade.trim().isNotEmpty ||
      notes.trim().isNotEmpty;

  String get dateRangeText => formatDateRange(startDate, endDate);

  String get institutionLine => joinNonEmpty([institution, location], separator: ', ');

  EducationEntry copyWith({
    String? degree,
    String? institution,
    String? location,
    String? startDate,
    String? endDate,
    String? grade,
    String? notes,
  }) {
    return EducationEntry(
      id: id,
      degree: degree ?? this.degree,
      institution: institution ?? this.institution,
      location: location ?? this.location,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      grade: grade ?? this.grade,
      notes: notes ?? this.notes,
    );
  }
}

class ProjectEntry {
  const ProjectEntry({
    required this.id,
    this.name = '',
    this.roleOrStack = '',
    this.dateRange = '',
    this.summary = '',
  });

  final String id;
  final String name;
  final String roleOrStack;
  final String dateRange;
  final String summary;

  bool get hasContent =>
      name.trim().isNotEmpty ||
      roleOrStack.trim().isNotEmpty ||
      dateRange.trim().isNotEmpty ||
      summary.trim().isNotEmpty;

  ProjectEntry copyWith({
    String? name,
    String? roleOrStack,
    String? dateRange,
    String? summary,
  }) {
    return ProjectEntry(
      id: id,
      name: name ?? this.name,
      roleOrStack: roleOrStack ?? this.roleOrStack,
      dateRange: dateRange ?? this.dateRange,
      summary: summary ?? this.summary,
    );
  }
}

/// Complete structured resume entered once and reused across every template.
class ResumeData {
  const ResumeData({
    this.fullName = '',
    this.headline = '',
    this.phone = '',
    this.email = '',
    this.address = '',
    this.website = '',
    this.summary = '',
    this.photoBytes,
    this.photoName,
    this.photoMimeType,
    this.experiences = const [],
    this.educations = const [],
    this.projects = const [],
    this.skillsText = '',
    this.certificationsText = '',
    this.languagesText = '',
  });

  final String fullName;
  final String headline;
  final String phone;
  final String email;
  final String address;
  final String website;
  final String summary;
  final Uint8List? photoBytes;
  final String? photoName;
  final String? photoMimeType;
  final List<ExperienceEntry> experiences;
  final List<EducationEntry> educations;
  final List<ProjectEntry> projects;
  final String skillsText;
  final String certificationsText;
  final String languagesText;

  bool get hasPhoto => photoBytes != null && photoBytes!.isNotEmpty;

  List<String> get contactItems => [
        phone.trim(),
        email.trim(),
        address.trim(),
        website.trim(),
      ].where((item) => item.isNotEmpty).toList();

  List<ExperienceEntry> get visibleExperiences =>
      experiences.where((e) => e.hasContent).toList();

  List<EducationEntry> get visibleEducations =>
      educations.where((e) => e.hasContent).toList();

  List<ProjectEntry> get visibleProjects =>
      projects.where((p) => p.hasContent).toList();

  List<String> get skills => parseTagList(skillsText);

  List<String> get certifications => cleanBullets(certificationsText);

  List<String> get languages => parseTagList(languagesText);

  bool get hasAnyContent =>
      fullName.trim().isNotEmpty ||
      headline.trim().isNotEmpty ||
      contactItems.isNotEmpty ||
      summary.trim().isNotEmpty ||
      visibleExperiences.isNotEmpty ||
      visibleEducations.isNotEmpty ||
      visibleProjects.isNotEmpty ||
      skills.isNotEmpty ||
      certifications.isNotEmpty ||
      languages.isNotEmpty;

  /// Approximate total years covered by dated experience entries.
  double? get calculatedExperienceYears {
    final ranges = <(int, int)>[];
    for (final exp in visibleExperiences) {
      final start = parseResumeDate(exp.startDate);
      if (start == null) continue;
      final end = exp.isCurrent
          ? ParsedResumeDate.now()
          : parseResumeDate(exp.endDate);
      if (end == null || end.sortValue < start.sortValue) continue;
      ranges.add((start.sortValue, end.sortValue));
    }
    if (ranges.isEmpty) return null;

    ranges.sort((a, b) => a.$1.compareTo(b.$1));
    var mergedStart = ranges.first.$1;
    var mergedEnd = ranges.first.$2;
    var totalMonths = 0;

    for (final range in ranges.skip(1)) {
      if (range.$1 <= mergedEnd) {
        mergedEnd = math.max(mergedEnd, range.$2);
      } else {
        totalMonths += (mergedEnd - mergedStart).clamp(0, 600);
        mergedStart = range.$1;
        mergedEnd = range.$2;
      }
    }
    totalMonths += (mergedEnd - mergedStart).clamp(0, 600);
    return totalMonths / 12.0;
  }

  /// Counts omitted optional fields that templates hide cleanly without gaps.
  List<String> get omittedOptionalNotes {
    final notes = <String>[];
    final expWithoutDates = visibleExperiences
        .where((e) => e.dateRangeText.isEmpty)
        .length;
    if (expWithoutDates > 0) {
      notes.add(
        'Date range left blank on $expWithoutDates experience '
        '${expWithoutDates == 1 ? 'entry' : 'entries'} — omitted cleanly.',
      );
    }
    final eduWithoutDates = visibleEducations
        .where((e) => e.dateRangeText.isEmpty)
        .length;
    if (eduWithoutDates > 0) {
      notes.add(
        'Date range left blank on $eduWithoutDates education '
        '${eduWithoutDates == 1 ? 'entry' : 'entries'} — omitted cleanly.',
      );
    }
    if (summary.trim().isEmpty) {
      notes.add('Summary section is empty — hidden to avoid negative space.');
    }
    if (visibleProjects.isEmpty) {
      notes.add('Projects section is empty — hidden cleanly.');
    }
    if (certifications.isEmpty) {
      notes.add('Certifications section is empty — hidden cleanly.');
    }
    if (languages.isEmpty) {
      notes.add('Languages section is empty — hidden cleanly.');
    }
    return notes;
  }

  /// Suggested download filename stem based on full name.
  String get fileStem {
    final raw = fullName.trim().isEmpty ? 'resume' : fullName.trim();
    final cleaned = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return cleaned.isEmpty ? 'resume' : '${cleaned}_resume';
  }

  ResumeData copyWith({
    String? fullName,
    String? headline,
    String? phone,
    String? email,
    String? address,
    String? website,
    String? summary,
    Uint8List? photoBytes,
    String? photoName,
    String? photoMimeType,
    bool clearPhoto = false,
    List<ExperienceEntry>? experiences,
    List<EducationEntry>? educations,
    List<ProjectEntry>? projects,
    String? skillsText,
    String? certificationsText,
    String? languagesText,
  }) {
    return ResumeData(
      fullName: fullName ?? this.fullName,
      headline: headline ?? this.headline,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      website: website ?? this.website,
      summary: summary ?? this.summary,
      photoBytes: clearPhoto ? null : (photoBytes ?? this.photoBytes),
      photoName: clearPhoto ? null : (photoName ?? this.photoName),
      photoMimeType: clearPhoto ? null : (photoMimeType ?? this.photoMimeType),
      experiences: experiences ?? this.experiences,
      educations: educations ?? this.educations,
      projects: projects ?? this.projects,
      skillsText: skillsText ?? this.skillsText,
      certificationsText: certificationsText ?? this.certificationsText,
      languagesText: languagesText ?? this.languagesText,
    );
  }

  static ResumeData empty() {
    return const ResumeData(
      experiences: [ExperienceEntry(id: 'exp-1')],
      educations: [EducationEntry(id: 'edu-1')],
      projects: [],
    );
  }

  /// A grounded, natural-sounding sample resume ready to preview and export.
  static ResumeData sample() {
    return const ResumeData(
      fullName: 'Ananya Nair',
      headline: 'Product Engineer · Mobile & Web',
      phone: '+91 98450 12345',
      email: 'ananya.nair@example.com',
      address: 'Bengaluru, India',
      website: 'linkedin.com/in/ananyanair',
      summary:
          'Product engineer with 5 years of experience shipping mobile and web tools for small teams. Comfortable owning work from early sketches through release, with a focus on clear interfaces and dependable performance.',
      experiences: [
        ExperienceEntry(
          id: 'exp-1',
          role: 'Senior Flutter Engineer',
          company: 'Northwind Workspace',
          location: 'Bengaluru',
          startDate: 'Mar 2023',
          isCurrent: true,
          highlights:
              'Built an offline-first invoicing app used by 14,000 small businesses across Android and web.\nCut cold-start time by 38% by trimming unused assets and lazy-loading secondary screens.\nMentored three junior developers during code reviews and release planning.',
        ),
        ExperienceEntry(
          id: 'exp-2',
          role: 'Software Engineer',
          company: 'Kaveri Digital',
          location: 'Kochi',
          startDate: 'Jun 2021',
          endDate: 'Feb 2023',
          highlights:
              'Developed customer onboarding and document upload flows that raised completion rates from 62% to 81%.\nWorked closely with designers and support staff to fix high-impact mobile bugs before weekly releases.',
        ),
      ],
      educations: [
        EducationEntry(
          id: 'edu-1',
          degree: 'B.Tech in Computer Science and Engineering',
          institution: 'National Institute of Technology Calicut',
          location: 'Kozhikode',
          startDate: '2017',
          endDate: '2021',
          grade: 'CGPA 8.6 / 10',
        ),
      ],
      projects: [
        ProjectEntry(
          id: 'proj-1',
          name: 'SplitBill Lite',
          roleOrStack: 'Flutter, SQLite',
          dateRange: '2024',
          summary:
              'Open-source expense tracker for roommates with CSV export and zero cloud sign-in.',
        ),
      ],
      skillsText:
          'Flutter, Dart, REST APIs, SQLite, Git, Automated Testing, CI/CD, Accessibility, UI Layout',
      certificationsText: 'Google Associate Android Developer',
      languagesText: 'English, Malayalam, Hindi',
    );
  }
}
