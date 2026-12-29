import 'package:flutter/material.dart';

import '../models/resume_data.dart';
import '../models/resume_template.dart';

/// Live print-proportioned resume preview that adapts to all 8 template layouts
/// and omits blank fields cleanly without leaving awkward negative space.
class ResumePreview extends StatelessWidget {
  const ResumePreview({
    super.key,
    required this.data,
    required this.template,
  });

  final ResumeData data;
  final ResumeTemplate template;

  String? _fontFamilyName() {
    switch (template.fontFamily) {
      case TemplateFontFamily.serif:
        return 'Georgia';
      case TemplateFontFamily.mono:
        return 'monospace';
      case TemplateFontFamily.sans:
        return null;
    }
  }

  TextStyle _baseStyle({
    double fontSize = 11.5,
    FontWeight fontWeight = FontWeight.w400,
    FontStyle fontStyle = FontStyle.normal,
    Color? color,
    double height = 1.38,
    double letterSpacing = 0,
  }) {
    return TextStyle(
      fontFamily: _fontFamilyName(),
      fontSize: fontSize,
      fontWeight: fontWeight,
      fontStyle: fontStyle,
      color: color ?? const Color(0xFF1F2937),
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  String _sectionTitle(String title) =>
      template.uppercaseSectionTitles ? title.toUpperCase() : title;

  Widget _sectionHeading(String title) {
    final compact = template.compactSpacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _sectionTitle(title),
          style: _baseStyle(
            fontSize: compact ? 10.2 : 10.8,
            fontWeight: FontWeight.w700,
            color: template.accentColor,
            letterSpacing: template.uppercaseSectionTitles ? 0.9 : 0.1,
            height: 1.2,
          ),
        ),
        if (template.showDividers) ...[
          const SizedBox(height: 3),
          Container(
            height: 1,
            width: double.infinity,
            color: const Color(0xFFD5DAE0),
          ),
        ],
        SizedBox(height: compact ? 6 : 8),
      ],
    );
  }

  Widget? _buildPhotoAvatar({double size = 68, bool circular = true}) {
    final bytes = data.photoBytes;
    if (bytes == null || bytes.isEmpty) return null;

    final image = Image.memory(
      bytes,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
    );

    return Container(
      key: const Key('preview-photo'),
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: circular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circular ? null : BorderRadius.circular(10),
        border: Border.all(
          color: template.accentColor.withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: image,
    );
  }

  Widget _buildHeader() {
    final isCentered = template.layout == TemplateLayout.centeredHeader;
    final hasBand = template.layout == TemplateLayout.bandedHeader;
    final hasLeftBar = template.layout == TemplateLayout.leftAccentBar;
    final name = data.fullName.trim().isEmpty ? 'Your Name' : data.fullName.trim();
    final isNamePlaceholder = data.fullName.trim().isEmpty;
    final contactLine = joinNonEmpty(data.contactItems, separator: '  •  ');
    final avatar = _buildPhotoAvatar(
      size: template.compactSpacing ? 58 : 68,
      circular: template.layout != TemplateLayout.leftAccentBar &&
          template.layout != TemplateLayout.compactGrid,
    );

    final textBlock = Column(
      crossAxisAlignment: isCentered
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Text(
          name,
          textAlign: isCentered ? TextAlign.center : TextAlign.left,
          style: _baseStyle(
            fontSize: template.compactSpacing ? 22 : 25,
            fontWeight: FontWeight.w700,
            color: isNamePlaceholder
                ? template.primaryColor.withValues(alpha: 0.35)
                : template.primaryColor,
            height: 1.15,
            letterSpacing: template.fontFamily == TemplateFontFamily.serif
                ? -0.2
                : -0.4,
          ),
        ),
        if (data.headline.trim().isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            data.headline.trim(),
            textAlign: isCentered ? TextAlign.center : TextAlign.left,
            style: _baseStyle(
              fontSize: template.compactSpacing ? 11.8 : 12.6,
              fontWeight: FontWeight.w600,
              color: template.accentColor,
              height: 1.25,
            ),
          ),
        ],
        if (contactLine.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            contactLine,
            textAlign: isCentered ? TextAlign.center : TextAlign.left,
            style: _baseStyle(
              fontSize: 10.2,
              color: const Color(0xFF4B5563),
              height: 1.35,
            ),
          ),
        ],
      ],
    );

    final Widget inner;
    if (avatar == null) {
      inner = textBlock;
    } else if (isCentered) {
      inner = Column(
        children: [
          avatar,
          const SizedBox(height: 10),
          textBlock,
        ],
      );
    } else {
      inner = Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: textBlock),
          const SizedBox(width: 16),
          avatar,
        ],
      );
    }

    if (hasBand) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: template.headerBgColor ?? const Color(0xFFF1F5F9),
          border: Border(
            bottom: BorderSide(color: template.accentColor, width: 1.8),
          ),
        ),
        child: inner,
      );
    }

    if (hasLeftBar) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.only(left: 14, top: 2, bottom: 2),
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: template.accentColor, width: 4),
          ),
        ),
        child: inner,
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: template.layout == TemplateLayout.editorialSerif
                ? template.accentColor
                : template.primaryColor,
            width: 1.4,
          ),
        ),
      ),
      child: inner,
    );
  }

  Widget _buildExperienceSection() {
    final exps = data.visibleExperiences;
    if (exps.isEmpty) return const SizedBox.shrink();
    final compact = template.compactSpacing;
    final isTimeline = template.layout == TemplateLayout.timeline;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeading('Experience'),
        for (var i = 0; i < exps.length; i++) ...[
          _buildExperienceItem(
            exps[i],
            isTimeline: isTimeline,
            isLast: i == exps.length - 1,
          ),
          if (i < exps.length - 1) SizedBox(height: compact ? 8 : 12),
        ],
      ],
    );
  }

  Widget _buildExperienceItem(
    ExperienceEntry exp, {
    required bool isTimeline,
    required bool isLast,
  }) {
    final compact = template.compactSpacing;
    final bodySize = compact ? 10.6 : 11.2;
    final dateText = exp.dateRangeText;
    final title = exp.role.trim().isNotEmpty ? exp.role.trim() : exp.company.trim();
    final orgLine = exp.role.trim().isNotEmpty ? exp.organizationLine : '';
    final bullets = exp.bulletList;

    final itemContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                title,
                style: _baseStyle(
                  fontSize: bodySize + 0.8,
                  fontWeight: FontWeight.w700,
                  color: template.primaryColor,
                  height: 1.25,
                ),
              ),
            ),
            if (dateText.isNotEmpty) ...[
              const SizedBox(width: 12),
              Text(
                dateText,
                style: _baseStyle(
                  fontSize: bodySize - 0.8,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF4B5563),
                  height: 1.25,
                ),
              ),
            ],
          ],
        ),
        if (orgLine.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            orgLine,
            style: _baseStyle(
              fontSize: bodySize - 0.2,
              fontStyle: FontStyle.italic,
              color: const Color(0xFF4B5563),
              height: 1.25,
            ),
          ),
        ],
        if (bullets.isNotEmpty) ...[
          SizedBox(height: compact ? 3 : 5),
          for (final bullet in bullets)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '•  ',
                    style: _baseStyle(
                      fontSize: bodySize,
                      color: template.accentColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      bullet,
                      style: _baseStyle(fontSize: bodySize, height: 1.38),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );

    if (!isTimeline) return itemContent;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 16,
            child: Column(
              children: [
                const SizedBox(height: 4),
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: template.accentColor,
                    shape: BoxShape.circle,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1.4,
                      margin: const EdgeInsets.only(top: 3),
                      color: template.accentColor.withValues(alpha: 0.3),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Expanded(child: itemContent),
        ],
      ),
    );
  }

  Widget _buildEducationSection() {
    final edus = data.visibleEducations;
    if (edus.isEmpty) return const SizedBox.shrink();
    final compact = template.compactSpacing;
    final bodySize = compact ? 10.6 : 11.2;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeading('Education'),
        for (var i = 0; i < edus.length; i++) ...[
          Builder(
            builder: (_) {
              final edu = edus[i];
              final title = edu.degree.trim().isNotEmpty
                  ? edu.degree.trim()
                  : edu.institution.trim();
              final meta = joinNonEmpty(
                [
                  if (edu.degree.trim().isNotEmpty) edu.institutionLine,
                  edu.grade,
                ],
                separator: '  •  ',
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: _baseStyle(
                            fontSize: bodySize + 0.6,
                            fontWeight: FontWeight.w700,
                            color: template.primaryColor,
                            height: 1.25,
                          ),
                        ),
                      ),
                      if (edu.dateRangeText.isNotEmpty) ...[
                        const SizedBox(width: 12),
                        Text(
                          edu.dateRangeText,
                          style: _baseStyle(
                            fontSize: bodySize - 0.8,
                            color: const Color(0xFF4B5563),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (meta.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      meta,
                      style: _baseStyle(
                        fontSize: bodySize - 0.2,
                        color: const Color(0xFF4B5563),
                      ),
                    ),
                  ],
                  if (edu.notes.trim().isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      edu.notes.trim(),
                      style: _baseStyle(fontSize: bodySize),
                    ),
                  ],
                ],
              );
            },
          ),
          if (i < edus.length - 1) SizedBox(height: compact ? 7 : 10),
        ],
      ],
    );
  }

  Widget _buildProjectsSection() {
    final projects = data.visibleProjects;
    if (projects.isEmpty) return const SizedBox.shrink();
    final compact = template.compactSpacing;
    final bodySize = compact ? 10.6 : 11.2;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeading('Projects'),
        for (var i = 0; i < projects.length; i++) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  joinNonEmpty(
                    [projects[i].name, projects[i].roleOrStack],
                    separator: ' — ',
                  ),
                  style: _baseStyle(
                    fontSize: bodySize + 0.5,
                    fontWeight: FontWeight.w700,
                    color: template.primaryColor,
                  ),
                ),
              ),
              if (projects[i].dateRange.trim().isNotEmpty) ...[
                const SizedBox(width: 10),
                Text(
                  projects[i].dateRange.trim(),
                  style: _baseStyle(
                    fontSize: bodySize - 0.8,
                    color: const Color(0xFF4B5563),
                  ),
                ),
              ],
            ],
          ),
          if (projects[i].summary.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              projects[i].summary.trim(),
              style: _baseStyle(fontSize: bodySize),
            ),
          ],
          if (i < projects.length - 1) SizedBox(height: compact ? 6 : 9),
        ],
      ],
    );
  }

  Widget _buildCompactListSection(String title, List<String> items,
      {bool bullets = false}) {
    if (items.isEmpty) return const SizedBox.shrink();
    final bodySize = template.compactSpacing ? 10.4 : 11.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeading(title),
        if (bullets)
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '•  ',
                    style: _baseStyle(
                      fontSize: bodySize,
                      color: template.accentColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Expanded(
                    child: Text(item, style: _baseStyle(fontSize: bodySize)),
                  ),
                ],
              ),
            )
        else
          Text(
            items.join('  •  '),
            style: _baseStyle(fontSize: bodySize, height: 1.5),
          ),
      ],
    );
  }

  List<Widget> _spacedSections(List<Widget> sections, double gap) {
    final result = <Widget>[];
    for (final section in sections) {
      if (section is SizedBox && section.width == 0 && section.height == 0) {
        continue;
      }
      if (result.isNotEmpty) result.add(SizedBox(height: gap));
      result.add(section);
    }
    return result;
  }

  Widget _buildSplitSidebarLayout() {
    final sectionGap = template.compactSpacing ? 12.0 : 16.0;
    final sidebarSections = <Widget>[
      if (data.contactItems.isNotEmpty)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeading('Contact'),
            for (final item in data.contactItems)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  item,
                  style: _baseStyle(
                    fontSize: 10.2,
                    color: const Color(0xFF374151),
                    height: 1.32,
                  ),
                ),
              ),
          ],
        ),
      if (data.skills.isNotEmpty)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeading('Skills'),
            for (final skill in data.skills)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  skill,
                  style: _baseStyle(fontSize: 10.4, height: 1.3),
                ),
              ),
          ],
        ),
      if (data.certifications.isNotEmpty)
        _buildCompactListSection(
          'Certifications',
          data.certifications,
          bullets: true,
        ),
      if (data.languages.isNotEmpty)
        _buildCompactListSection('Languages', data.languages),
    ];

    final mainSections = <Widget>[
      if (data.summary.trim().isNotEmpty)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeading('Summary'),
            Text(
              data.summary.trim(),
              style: _baseStyle(fontSize: 11.0, height: 1.44),
            ),
          ],
        ),
      if (data.visibleExperiences.isNotEmpty) _buildExperienceSection(),
      if (data.visibleEducations.isNotEmpty) _buildEducationSection(),
      if (data.visibleProjects.isNotEmpty) _buildProjectsSection(),
    ];

    final name = data.fullName.trim().isEmpty ? 'Your Name' : data.fullName.trim();
    final sidebarAvatar = _buildPhotoAvatar(size: 82, circular: true);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: 196,
            padding: const EdgeInsets.fromLTRB(22, 28, 18, 28),
            color: template.sidebarBgColor ?? const Color(0xFFF3F4F6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (sidebarAvatar != null) ...[
                  sidebarAvatar,
                  const SizedBox(height: 14),
                ],
                Text(
                  name,
                  style: _baseStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: template.primaryColor,
                    height: 1.15,
                  ),
                ),
                if (data.headline.trim().isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    data.headline.trim(),
                    style: _baseStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: template.accentColor,
                      height: 1.25,
                    ),
                  ),
                ],
                if (sidebarSections.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  ..._spacedSections(sidebarSections, sectionGap),
                ],
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 28, 28),
              child: mainSections.isEmpty
                  ? Text(
                      'Fill in your summary, experience, or education to populate this layout.',
                      style: _baseStyle(
                        fontSize: 11.5,
                        color: const Color(0xFF9CA3AF),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: _spacedSections(mainSections, sectionGap),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final compact = template.compactSpacing;
    final sectionGap = compact ? 12.0 : 16.0;
    final isSplit = template.layout == TemplateLayout.splitSidebar;

    return Container(
      constraints: const BoxConstraints(minHeight: 720),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFD5DAE0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: isSplit
          ? _buildSplitSidebarLayout()
          : Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 28 : 36,
                vertical: compact ? 24 : 32,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(),
                  SizedBox(height: sectionGap),
                  ..._spacedSections(
                    [
                      if (data.summary.trim().isNotEmpty)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _sectionHeading('Summary'),
                            Text(
                              data.summary.trim(),
                              style: _baseStyle(
                                fontSize: compact ? 10.6 : 11.2,
                                height: 1.44,
                              ),
                            ),
                          ],
                        ),
                      if (data.visibleExperiences.isNotEmpty)
                        _buildExperienceSection(),
                      if (data.visibleEducations.isNotEmpty)
                        _buildEducationSection(),
                      if (data.visibleProjects.isNotEmpty)
                        _buildProjectsSection(),
                      if (data.skills.isNotEmpty)
                        _buildCompactListSection('Skills', data.skills),
                      if (data.certifications.isNotEmpty)
                        _buildCompactListSection(
                          'Certifications',
                          data.certifications,
                          bullets: true,
                        ),
                      if (data.languages.isNotEmpty)
                        _buildCompactListSection('Languages', data.languages),
                    ],
                    sectionGap,
                  ),
                ],
              ),
            ),
    );
  }
}
