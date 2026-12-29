import 'package:flutter/material.dart';

import '../models/resume_template.dart';

/// Categorized, multi-filter template picker showing real mini-layout cards.
class TemplateGallery extends StatelessWidget {
  const TemplateGallery({
    super.key,
    required this.selectedTemplate,
    required this.activeCategories,
    required this.onToggleCategory,
    required this.onClearCategories,
    required this.onSelectTemplate,
  });

  final ResumeTemplate selectedTemplate;
  final Set<TemplateCategory> activeCategories;
  final ValueChanged<TemplateCategory> onToggleCategory;
  final VoidCallback onClearCategories;
  final ValueChanged<ResumeTemplate> onSelectTemplate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visible = filterTemplates(activeCategories);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilterChip(
              key: const Key('filter-all'),
              label: const Text('All'),
              selected: activeCategories.isEmpty,
              onSelected: (_) => onClearCategories(),
            ),
            for (final category in TemplateCategory.values)
              FilterChip(
                key: Key('filter-${category.name}'),
                label: Text(category.label),
                selected: activeCategories.contains(category),
                onSelected: (_) => onToggleCategory(category),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                activeCategories.isEmpty
                    ? 'Showing all ${visible.length} templates'
                    : 'Showing ${visible.length} of ${kResumeTemplates.length} matching '
                        '${activeCategories.map((c) => c.label).join(' + ')}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (activeCategories.isNotEmpty)
              TextButton.icon(
                onPressed: onClearCategories,
                icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
                label: const Text('Reset'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(
                    Icons.layers_clear_outlined,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 8),
                  const Text('No templates match every selected category.'),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: onClearCategories,
                    child: const Text('Show all templates'),
                  ),
                ],
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 520 ? 2 : 1;
              const spacing = 12.0;
              final itemWidth =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final template in visible)
                    SizedBox(
                      width: itemWidth,
                      child: _TemplateCard(
                        template: template,
                        isSelected: template.id == selectedTemplate.id,
                        onTap: () => onSelectTemplate(template),
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({
    required this.template,
    required this.isSelected,
    required this.onTap,
  });

  final ResumeTemplate template;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: isSelected
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.32)
          : theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: Key('template-${template.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? theme.colorScheme.primary
                  : const Color(0xFFD5DFDD),
              width: isSelected ? 1.8 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _MiniPaperThumbnail(template: template),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      template.name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (isSelected)
                    Icon(
                      Icons.check_circle,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                template.subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final cat in template.categories)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        cat.label,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Abstract miniature sheet representing each template's real layout & palette.
class _MiniPaperThumbnail extends StatelessWidget {
  const _MiniPaperThumbnail({required this.template});

  final ResumeTemplate template;

  Widget _bar({
    double widthFactor = 1,
    double height = 3.5,
    Color? color,
  }) {
    return FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: color ?? const Color(0xFFCBD5E1),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isSplit = template.layout == TemplateLayout.splitSidebar;
    final isCentered = template.layout == TemplateLayout.centeredHeader;
    final isBand = template.layout == TemplateLayout.bandedHeader;
    final isLeftBar = template.layout == TemplateLayout.leftAccentBar;
    final isTimeline = template.layout == TemplateLayout.timeline;

    return Container(
      height: 88,
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: isSplit
          ? Row(
              children: [
                Container(
                  width: 52,
                  color: template.sidebarBgColor ?? const Color(0xFFF1F5F9),
                  padding: const EdgeInsets.all(7),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _bar(widthFactor: 0.9, height: 5, color: template.primaryColor),
                      const SizedBox(height: 3),
                      _bar(widthFactor: 0.7, height: 2.5, color: template.accentColor),
                      const SizedBox(height: 9),
                      _bar(widthFactor: 0.8),
                      const SizedBox(height: 4),
                      _bar(widthFactor: 0.65),
                      const SizedBox(height: 9),
                      _bar(widthFactor: 0.75, color: template.accentColor.withValues(alpha: 0.5)),
                      const SizedBox(height: 4),
                      _bar(widthFactor: 0.85),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _bar(widthFactor: 0.35, height: 3, color: template.accentColor),
                        const SizedBox(height: 4),
                        _bar(widthFactor: 0.95),
                        const SizedBox(height: 3),
                        _bar(widthFactor: 0.82),
                        const SizedBox(height: 9),
                        _bar(widthFactor: 0.4, height: 3, color: template.accentColor),
                        const SizedBox(height: 4),
                        _bar(widthFactor: 0.9),
                        const SizedBox(height: 3),
                        _bar(widthFactor: 0.72),
                        const SizedBox(height: 3),
                        _bar(widthFactor: 0.6),
                      ],
                    ),
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: EdgeInsets.fromLTRB(
                    10,
                    isBand ? 8 : 7,
                    10,
                    isBand ? 7 : 5,
                  ),
                  decoration: BoxDecoration(
                    color: isBand
                        ? (template.headerBgColor ?? const Color(0xFFF1F5F9))
                        : Colors.white,
                    border: isLeftBar
                        ? Border(
                            left: BorderSide(
                              color: template.accentColor,
                              width: 4,
                            ),
                          )
                        : Border(
                            bottom: BorderSide(
                              color: isBand
                                  ? template.accentColor
                                  : const Color(0xFFE2E8F0),
                              width: isBand ? 1.5 : 0.8,
                            ),
                          ),
                  ),
                  child: Column(
                    crossAxisAlignment: isCentered
                        ? CrossAxisAlignment.center
                        : CrossAxisAlignment.start,
                    children: [
                      _bar(
                        widthFactor: isCentered ? 0.42 : 0.48,
                        height: 6,
                        color: template.primaryColor,
                      ),
                      const SizedBox(height: 3),
                      _bar(
                        widthFactor: isCentered ? 0.3 : 0.34,
                        height: 2.8,
                        color: template.accentColor,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 7, 10, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _bar(
                          widthFactor: 0.25,
                          height: 2.8,
                          color: template.accentColor,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (isTimeline) ...[
                              Container(
                                width: 5,
                                height: 5,
                                margin: const EdgeInsets.only(top: 1, right: 5),
                                decoration: BoxDecoration(
                                  color: template.accentColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _bar(widthFactor: 0.92),
                                  const SizedBox(height: 3),
                                  _bar(widthFactor: 0.78),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _bar(
                          widthFactor: 0.28,
                          height: 2.8,
                          color: template.accentColor,
                        ),
                        const SizedBox(height: 4),
                        _bar(widthFactor: 0.88),
                        const SizedBox(height: 3),
                        _bar(widthFactor: 0.64),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
