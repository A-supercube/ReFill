import 'package:flutter/material.dart';

enum TemplateCategory {
  sleek('Sleek'),
  modern('Modern'),
  minimal('Minimal'),
  classic('Classic'),
  executive('Executive'),
  creative('Creative'),
  technical('Technical'),
  academic('Academic'),
  atsFriendly('ATS-Friendly');

  const TemplateCategory(this.label);
  final String label;
}

enum TemplateLayout {
  singleColumn,
  centeredHeader,
  splitSidebar,
  leftAccentBar,
  bandedHeader,
  compactGrid,
  editorialSerif,
  timeline,
}

enum TemplateFontFamily {
  sans,
  serif,
  mono,
}

class ResumeTemplate {
  const ResumeTemplate({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.categories,
    required this.layout,
    required this.fontFamily,
    required this.primaryColor,
    required this.accentColor,
    this.headerBgColor,
    this.sidebarBgColor,
    this.showDividers = true,
    this.uppercaseSectionTitles = true,
    this.compactSpacing = false,
  });

  final String id;
  final String name;
  final String subtitle;
  final Set<TemplateCategory> categories;
  final TemplateLayout layout;
  final TemplateFontFamily fontFamily;
  final Color primaryColor;
  final Color accentColor;
  final Color? headerBgColor;
  final Color? sidebarBgColor;
  final bool showDividers;
  final bool uppercaseSectionTitles;
  final bool compactSpacing;

  bool matchesAll(Set<TemplateCategory> selectedFilters) {
    if (selectedFilters.isEmpty) return true;
    return selectedFilters.every(categories.contains);
  }

  /// Hex RGB string without leading `#` (e.g. `0F766E`) for DOCX/PDF/HTML.
  static String colorToHex(Color color) {
    final argb = color.toARGB32();
    return (argb & 0x00FFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();
  }

  String get primaryHex => colorToHex(primaryColor);
  String get accentHex => colorToHex(accentColor);
  String get headerBgHex =>
      headerBgColor != null ? colorToHex(headerBgColor!) : 'FFFFFF';
  String get sidebarBgHex =>
      sidebarBgColor != null ? colorToHex(sidebarBgColor!) : 'F4F6F6';
}

/// Curated library of 16 human-designed, ATS-conscious resume templates across
/// distinct visual categories and layout structures.
const List<ResumeTemplate> kResumeTemplates = [
  ResumeTemplate(
    id: 'obsidian-line',
    name: 'Obsidian Line',
    subtitle: 'Crisp single-column with fine charcoal rules',
    categories: {
      TemplateCategory.sleek,
      TemplateCategory.modern,
      TemplateCategory.minimal,
    },
    layout: TemplateLayout.singleColumn,
    fontFamily: TemplateFontFamily.sans,
    primaryColor: Color(0xFF18181B),
    accentColor: Color(0xFF3F3F46),
  ),
  ResumeTemplate(
    id: 'slate-horizon',
    name: 'Slate Horizon',
    subtitle: 'Clean banded top bar with refined slate ink',
    categories: {
      TemplateCategory.sleek,
      TemplateCategory.modern,
      TemplateCategory.atsFriendly,
    },
    layout: TemplateLayout.bandedHeader,
    fontFamily: TemplateFontFamily.sans,
    primaryColor: Color(0xFF1E293B),
    accentColor: Color(0xFF334155),
    headerBgColor: Color(0xFFF1F5F9),
  ),
  ResumeTemplate(
    id: 'nocturne-split',
    name: 'Nocturne Split',
    subtitle: 'Balanced two-column sidebar for skills and contact',
    categories: {
      TemplateCategory.sleek,
      TemplateCategory.modern,
      TemplateCategory.creative,
    },
    layout: TemplateLayout.splitSidebar,
    fontFamily: TemplateFontFamily.sans,
    primaryColor: Color(0xFF1E1B4B),
    accentColor: Color(0xFF4338CA),
    sidebarBgColor: Color(0xFFEEF2FF),
  ),
  ResumeTemplate(
    id: 'kestrel-sans',
    name: 'Kestrel Sans',
    subtitle: 'Airy left-aligned hierarchy with restrained teal accent',
    categories: {
      TemplateCategory.modern,
      TemplateCategory.minimal,
      TemplateCategory.atsFriendly,
    },
    layout: TemplateLayout.singleColumn,
    fontFamily: TemplateFontFamily.sans,
    primaryColor: Color(0xFF0F172A),
    accentColor: Color(0xFF0F766E),
  ),
  ResumeTemplate(
    id: 'graphite-studio',
    name: 'Graphite Studio',
    subtitle: 'Editorial left accent bar with warm amber highlight',
    categories: {
      TemplateCategory.sleek,
      TemplateCategory.creative,
      TemplateCategory.modern,
    },
    layout: TemplateLayout.leftAccentBar,
    fontFamily: TemplateFontFamily.sans,
    primaryColor: Color(0xFF1F2937),
    accentColor: Color(0xFFB45309),
  ),
  ResumeTemplate(
    id: 'veranda-editorial',
    name: 'Veranda Editorial',
    subtitle: 'Understated serif typography with deep forest tone',
    categories: {
      TemplateCategory.classic,
      TemplateCategory.executive,
      TemplateCategory.minimal,
    },
    layout: TemplateLayout.editorialSerif,
    fontFamily: TemplateFontFamily.serif,
    primaryColor: Color(0xFF142921),
    accentColor: Color(0xFF1F5C47),
    uppercaseSectionTitles: false,
  ),
  ResumeTemplate(
    id: 'bramwell-serif',
    name: 'Bramwell Serif',
    subtitle: 'Traditional centered header built for careful readers',
    categories: {
      TemplateCategory.classic,
      TemplateCategory.academic,
      TemplateCategory.atsFriendly,
    },
    layout: TemplateLayout.centeredHeader,
    fontFamily: TemplateFontFamily.serif,
    primaryColor: Color(0xFF111827),
    accentColor: Color(0xFF374151),
  ),
  ResumeTemplate(
    id: 'beacon-executive',
    name: 'Beacon Executive',
    subtitle: 'Banded navy header paired with subtle bronze rules',
    categories: {
      TemplateCategory.executive,
      TemplateCategory.classic,
      TemplateCategory.sleek,
    },
    layout: TemplateLayout.bandedHeader,
    fontFamily: TemplateFontFamily.serif,
    primaryColor: Color(0xFF102A43),
    accentColor: Color(0xFF8C6D1F),
    headerBgColor: Color(0xFFF4F7FA),
  ),
  ResumeTemplate(
    id: 'mercer-compact',
    name: 'Mercer Compact',
    subtitle: 'Tight one-page rhythm for extensive experience',
    categories: {
      TemplateCategory.executive,
      TemplateCategory.atsFriendly,
      TemplateCategory.minimal,
    },
    layout: TemplateLayout.compactGrid,
    fontFamily: TemplateFontFamily.sans,
    primaryColor: Color(0xFF111827),
    accentColor: Color(0xFF334155),
    compactSpacing: true,
  ),
  ResumeTemplate(
    id: 'pulse-timeline',
    name: 'Pulse Timeline',
    subtitle: 'Slim timeline markers that highlight career progression',
    categories: {
      TemplateCategory.modern,
      TemplateCategory.sleek,
      TemplateCategory.creative,
    },
    layout: TemplateLayout.timeline,
    fontFamily: TemplateFontFamily.sans,
    primaryColor: Color(0xFF0F172A),
    accentColor: Color(0xFF0369A1),
  ),
  ResumeTemplate(
    id: 'terminal-spec',
    name: 'Terminal Spec',
    subtitle: 'Structured engineering spec sheet with clean mono cues',
    categories: {
      TemplateCategory.technical,
      TemplateCategory.minimal,
      TemplateCategory.modern,
    },
    layout: TemplateLayout.leftAccentBar,
    fontFamily: TemplateFontFamily.mono,
    primaryColor: Color(0xFF18181B),
    accentColor: Color(0xFF047857),
    uppercaseSectionTitles: true,
  ),
  ResumeTemplate(
    id: 'circuit-grid',
    name: 'Circuit Grid',
    subtitle: 'Compact technical profile built for quick scanning',
    categories: {
      TemplateCategory.technical,
      TemplateCategory.modern,
      TemplateCategory.sleek,
    },
    layout: TemplateLayout.compactGrid,
    fontFamily: TemplateFontFamily.sans,
    primaryColor: Color(0xFF0C4A6E),
    accentColor: Color(0xFF0284C7),
    compactSpacing: true,
  ),
  ResumeTemplate(
    id: 'studio-terracotta',
    name: 'Studio Terracotta',
    subtitle: 'Warm human accent bar suited to product and design roles',
    categories: {
      TemplateCategory.creative,
      TemplateCategory.modern,
    },
    layout: TemplateLayout.leftAccentBar,
    fontFamily: TemplateFontFamily.sans,
    primaryColor: Color(0xFF292524),
    accentColor: Color(0xFFB44C32),
    uppercaseSectionTitles: false,
  ),
  ResumeTemplate(
    id: 'monolith-print',
    name: 'Monolith Print',
    subtitle: 'Pure monochrome layout tuned for every ATS parser',
    categories: {
      TemplateCategory.minimal,
      TemplateCategory.atsFriendly,
      TemplateCategory.classic,
    },
    layout: TemplateLayout.singleColumn,
    fontFamily: TemplateFontFamily.sans,
    primaryColor: Color(0xFF000000),
    accentColor: Color(0xFF262626),
  ),
  ResumeTemplate(
    id: 'clarendon-cv',
    name: 'Clarendon CV',
    subtitle: 'Quiet academic CV cadence with balanced serif spacing',
    categories: {
      TemplateCategory.academic,
      TemplateCategory.classic,
    },
    layout: TemplateLayout.centeredHeader,
    fontFamily: TemplateFontFamily.serif,
    primaryColor: Color(0xFF1C1917),
    accentColor: Color(0xFF57534E),
    uppercaseSectionTitles: false,
  ),
  ResumeTemplate(
    id: 'harbor-digest',
    name: 'Harbor Digest',
    subtitle: 'Calm two-column layout with soft sea-green sidebar',
    categories: {
      TemplateCategory.executive,
      TemplateCategory.modern,
      TemplateCategory.minimal,
    },
    layout: TemplateLayout.splitSidebar,
    fontFamily: TemplateFontFamily.sans,
    primaryColor: Color(0xFF134E4A),
    accentColor: Color(0xFF0F766E),
    sidebarBgColor: Color(0xFFF0FDFA),
  ),
];

/// Returns all templates matching every active category filter.
List<ResumeTemplate> filterTemplates(Set<TemplateCategory> activeFilters) {
  if (activeFilters.isEmpty) return kResumeTemplates;
  return kResumeTemplates
      .where((template) => template.matchesAll(activeFilters))
      .toList();
}
