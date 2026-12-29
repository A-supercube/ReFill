import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/resume_data.dart';
import '../models/resume_template.dart';

enum ExportFormat {
  pdf(
    extension: 'pdf',
    label: 'PDF',
    description: 'Selectable vector PDF (ATS-friendly, print-ready)',
    mimeType: 'application/pdf',
  ),
  docx(
    extension: 'docx',
    label: 'DOCX (Word)',
    description: 'Editable Word / Google Docs / LibreOffice document',
    mimeType:
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  ),
  html(
    extension: 'html',
    label: 'HTML',
    description: 'Standalone styled web page with print styling',
    mimeType: 'text/html',
  ),
  markdown(
    extension: 'md',
    label: 'Markdown',
    description: 'Clean structured plain-text source',
    mimeType: 'text/markdown',
  ),
  text(
    extension: 'txt',
    label: 'Plain Text',
    description: 'Ultra-clean text for copy-pasting into ATS forms',
    mimeType: 'text/plain',
  );

  const ExportFormat({
    required this.extension,
    required this.label,
    required this.description,
    required this.mimeType,
  });

  final String extension;
  final String label;
  final String description;
  final String mimeType;
}

String _escapeXml(String input) {
  return input
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
}

String _escapeHtml(String input) {
  return input
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');
}

/// Generates clean bytes for the requested [ExportFormat].
Future<Uint8List> buildResumeExport(
  ResumeData data,
  ResumeTemplate template,
  ExportFormat format,
) async {
  switch (format) {
    case ExportFormat.pdf:
      return buildResumePdf(data, template);
    case ExportFormat.docx:
      return buildResumeDocx(data, template);
    case ExportFormat.html:
      return Uint8List.fromList(utf8.encode(buildResumeHtml(data, template)));
    case ExportFormat.markdown:
      return Uint8List.fromList(utf8.encode(buildResumeMarkdown(data)));
    case ExportFormat.text:
      return Uint8List.fromList(utf8.encode(buildResumePlainText(data)));
  }
}

/// Saves the exported resume file using the platform save dialog/download.
Future<Uri?> saveExportedResume(
  ResumeData data,
  ResumeTemplate template,
  ExportFormat format,
) async {
  final bytes = await buildResumeExport(data, template, format);
  final fileName = '${data.fileStem}.${format.extension}';
  return FilePicker.saveFile(
    fileName: fileName,
    bytes: bytes,
    mimeType: format.mimeType,
    dialogTitle: 'Export resume as ${format.label}',
  );
}

// ---------------------------------------------------------------------------
// PDF Exporter (real selectable text, zero watermarks, template-aware layout)
// ---------------------------------------------------------------------------

PdfColor _toPdfColor(int argb) => PdfColor.fromInt(argb);

pw.ThemeData _buildPdfTheme(ResumeTemplate template) {
  switch (template.fontFamily) {
    case TemplateFontFamily.serif:
      return pw.ThemeData.withFont(
        base: pw.Font.times(),
        bold: pw.Font.timesBold(),
        italic: pw.Font.timesItalic(),
        boldItalic: pw.Font.timesBoldItalic(),
      );
    case TemplateFontFamily.mono:
      return pw.ThemeData.withFont(
        base: pw.Font.courier(),
        bold: pw.Font.courierBold(),
        italic: pw.Font.courierOblique(),
        boldItalic: pw.Font.courierBoldOblique(),
      );
    case TemplateFontFamily.sans:
      return pw.ThemeData.withFont(
        base: pw.Font.helvetica(),
        bold: pw.Font.helveticaBold(),
        italic: pw.Font.helveticaOblique(),
        boldItalic: pw.Font.helveticaBoldOblique(),
      );
  }
}

String _pdfSafeText(String input) {
  return input
      .replaceAll('•', '|')
      .replaceAll('·', '|')
      .replaceAll('–', '-')
      .replaceAll('—', '-')
      .replaceAll('‘', "'")
      .replaceAll('’', "'")
      .replaceAll('“', '"')
      .replaceAll('”', '"')
      .replaceAll('…', '...');
}

Future<Uint8List> buildResumePdf(
  ResumeData data,
  ResumeTemplate template,
) async {
  final name = _pdfSafeText(
    data.fullName.trim().isEmpty ? 'Resume' : data.fullName.trim(),
  );
  final doc = pw.Document(
    title: '$name - Resume',
    author: name,
    theme: _buildPdfTheme(template),
  );

  final primary = _toPdfColor(template.primaryColor.toARGB32());
  final accent = _toPdfColor(template.accentColor.toARGB32());
  final muted = PdfColor.fromInt(0xFF4B5563);
  final subtleLine = PdfColor.fromInt(0xFFD1D5DB);
  final bodyText = PdfColor.fromInt(0xFF1F2937);

  final marginH = template.compactSpacing ? 34.0 : 42.0;
  final marginV = template.compactSpacing ? 30.0 : 38.0;
  final sectionGap = template.compactSpacing ? 10.0 : 14.0;
  final itemGap = template.compactSpacing ? 6.0 : 8.0;
  final bodySize = template.compactSpacing ? 9.2 : 9.8;

  String sectionLabel(String title) =>
      template.uppercaseSectionTitles ? title.toUpperCase() : title;

  pw.Widget sectionHeading(String title) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          sectionLabel(title),
          style: pw.TextStyle(
            fontSize: template.compactSpacing ? 9.2 : 10.0,
            fontWeight: pw.FontWeight.bold,
            color: accent,
            letterSpacing: template.uppercaseSectionTitles ? 0.8 : 0.0,
          ),
        ),
        if (template.showDividers) ...[
          pw.SizedBox(height: 2.5),
          pw.Container(height: 0.75, color: subtleLine),
        ],
        pw.SizedBox(height: template.compactSpacing ? 4.5 : 6.0),
      ],
    );
  }

  pw.Widget buildHeader() {
    final isCentered = template.layout == TemplateLayout.centeredHeader;
    final hasBand = template.layout == TemplateLayout.bandedHeader;
    final hasLeftBar = template.layout == TemplateLayout.leftAccentBar;
    final contactLine = joinNonEmpty(data.contactItems, separator: '  |  ');

    pw.MemoryImage? pdfPhoto;
    if (data.hasPhoto) {
      try {
        pdfPhoto = pw.MemoryImage(data.photoBytes!);
      } catch (_) {
        pdfPhoto = null;
      }
    }

    final photoSize = template.compactSpacing ? 48.0 : 56.0;
    final photoWidget = pdfPhoto == null
        ? null
        : pw.Container(
            width: photoSize,
            height: photoSize,
            decoration: pw.BoxDecoration(
              borderRadius: pw.BorderRadius.circular(
                isCentered ? photoSize / 2 : 6,
              ),
              border: pw.Border.all(color: accent, width: 0.8),
            ),
            child: pw.ClipRRect(
              horizontalRadius: isCentered ? photoSize / 2 : 6,
              verticalRadius: isCentered ? photoSize / 2 : 6,
              child: pw.Image(pdfPhoto, fit: pw.BoxFit.cover),
            ),
          );

    final textBlock = pw.Column(
      crossAxisAlignment: isCentered
          ? pw.CrossAxisAlignment.center
          : pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          name,
          style: pw.TextStyle(
            fontSize: template.compactSpacing ? 19 : 22,
            fontWeight: pw.FontWeight.bold,
            color: primary,
          ),
        ),
        if (data.headline.trim().isNotEmpty) ...[
          pw.SizedBox(height: 2.5),
          pw.Text(
            _pdfSafeText(data.headline.trim()),
            style: pw.TextStyle(
              fontSize: template.compactSpacing ? 10.2 : 11.2,
              color: accent,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ],
        if (contactLine.isNotEmpty) ...[
          pw.SizedBox(height: 4),
          pw.Text(
            _pdfSafeText(contactLine),
            textAlign: isCentered ? pw.TextAlign.center : pw.TextAlign.left,
            style: pw.TextStyle(fontSize: 8.6, color: muted),
          ),
        ],
      ],
    );

    final pw.Widget inner;
    if (photoWidget == null) {
      inner = textBlock;
    } else if (isCentered) {
      inner = pw.Column(
        children: [
          photoWidget,
          pw.SizedBox(height: 8),
          textBlock,
        ],
      );
    } else {
      inner = pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Expanded(child: textBlock),
          pw.SizedBox(width: 14),
          photoWidget,
        ],
      );
    }

    if (hasBand) {
      return pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: pw.BoxDecoration(
          color: _toPdfColor(
            (template.headerBgColor ?? template.primaryColor).toARGB32(),
          ),
          border: pw.Border(bottom: pw.BorderSide(color: accent, width: 1.5)),
        ),
        child: inner,
      );
    }

    if (hasLeftBar) {
      return pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.only(left: 12, top: 2, bottom: 2),
        decoration: pw.BoxDecoration(
          border: pw.Border(left: pw.BorderSide(color: accent, width: 3.5)),
        ),
        child: inner,
      );
    }

    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.only(bottom: 8),
      decoration: pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: primary, width: 1.2)),
      ),
      child: inner,
    );
  }

  pw.Widget pdfBulletRow(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2.5, left: 2),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            width: 3.2,
            height: 3.2,
            margin: const pw.EdgeInsets.only(top: 4.2, right: 6.5),
            decoration: pw.BoxDecoration(
              color: accent,
              shape: pw.BoxShape.circle,
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              _pdfSafeText(text),
              style: pw.TextStyle(
                fontSize: bodySize,
                color: bodyText,
                lineSpacing: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<pw.Widget> buildExperienceItems() {
    final items = <pw.Widget>[];
    final exps = data.visibleExperiences;
    for (var i = 0; i < exps.length; i++) {
      final exp = exps[i];
      final dateText = _pdfSafeText(exp.dateRangeText);
      final orgText = _pdfSafeText(exp.organizationLine);
      final bullets = exp.bulletList;

      items.add(
        pw.Padding(
          padding: pw.EdgeInsets.only(bottom: i == exps.length - 1 ? 0 : itemGap),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      _pdfSafeText(
                        exp.role.trim().isNotEmpty
                            ? exp.role.trim()
                            : exp.company.trim(),
                      ),
                      style: pw.TextStyle(
                        fontSize: bodySize + 0.5,
                        fontWeight: pw.FontWeight.bold,
                        color: primary,
                      ),
                    ),
                  ),
                  if (dateText.isNotEmpty)
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(left: 10),
                      child: pw.Text(
                        dateText,
                        style: pw.TextStyle(
                          fontSize: bodySize - 0.8,
                          color: muted,
                        ),
                      ),
                    ),
                ],
              ),
              if (orgText.isNotEmpty && exp.role.trim().isNotEmpty) ...[
                pw.SizedBox(height: 1.5),
                pw.Text(
                  orgText,
                  style: pw.TextStyle(
                    fontSize: bodySize - 0.3,
                    fontStyle: pw.FontStyle.italic,
                    color: muted,
                  ),
                ),
              ],
              if (bullets.isNotEmpty) ...[
                pw.SizedBox(height: 3),
                ...bullets.map(pdfBulletRow),
              ],
            ],
          ),
        ),
      );
    }
    return items;
  }

  List<pw.Widget> buildEducationItems() {
    final items = <pw.Widget>[];
    final edus = data.visibleEducations;
    for (var i = 0; i < edus.length; i++) {
      final edu = edus[i];
      final dateText = _pdfSafeText(edu.dateRangeText);
      final subLine = _pdfSafeText(
        joinNonEmpty([edu.institutionLine, edu.grade], separator: '  |  '),
      );

      items.add(
        pw.Padding(
          padding: pw.EdgeInsets.only(bottom: i == edus.length - 1 ? 0 : itemGap),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      _pdfSafeText(
                        edu.degree.trim().isNotEmpty
                            ? edu.degree.trim()
                            : edu.institution.trim(),
                      ),
                      style: pw.TextStyle(
                        fontSize: bodySize + 0.3,
                        fontWeight: pw.FontWeight.bold,
                        color: primary,
                      ),
                    ),
                  ),
                  if (dateText.isNotEmpty)
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(left: 10),
                      child: pw.Text(
                        dateText,
                        style: pw.TextStyle(
                          fontSize: bodySize - 0.8,
                          color: muted,
                        ),
                      ),
                    ),
                ],
              ),
              if (subLine.isNotEmpty) ...[
                pw.SizedBox(height: 1.5),
                pw.Text(
                  subLine,
                  style: pw.TextStyle(fontSize: bodySize - 0.3, color: muted),
                ),
              ],
              if (edu.notes.trim().isNotEmpty) ...[
                pw.SizedBox(height: 2),
                pw.Text(
                  _pdfSafeText(edu.notes.trim()),
                  style: pw.TextStyle(
                    fontSize: bodySize,
                    color: bodyText,
                    lineSpacing: 1.4,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return items;
  }

  List<pw.Widget> buildProjectItems() {
    final items = <pw.Widget>[];
    final projects = data.visibleProjects;
    for (var i = 0; i < projects.length; i++) {
      final proj = projects[i];
      final header = _pdfSafeText(
        joinNonEmpty([proj.name, proj.roleOrStack], separator: ' - '),
      );
      items.add(
        pw.Padding(
          padding:
              pw.EdgeInsets.only(bottom: i == projects.length - 1 ? 0 : itemGap),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      header,
                      style: pw.TextStyle(
                        fontSize: bodySize + 0.2,
                        fontWeight: pw.FontWeight.bold,
                        color: primary,
                      ),
                    ),
                  ),
                  if (proj.dateRange.trim().isNotEmpty)
                    pw.Text(
                      _pdfSafeText(proj.dateRange.trim()),
                      style: pw.TextStyle(
                        fontSize: bodySize - 0.8,
                        color: muted,
                      ),
                    ),
                ],
              ),
              if (proj.summary.trim().isNotEmpty) ...[
                pw.SizedBox(height: 2),
                pw.Text(
                  _pdfSafeText(proj.summary.trim()),
                  style: pw.TextStyle(
                    fontSize: bodySize,
                    color: bodyText,
                    lineSpacing: 1.4,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return items;
  }

  final content = <pw.Widget>[
    buildHeader(),
    pw.SizedBox(height: sectionGap),
    if (data.summary.trim().isNotEmpty) ...[
      sectionHeading('Summary'),
      pw.Text(
        _pdfSafeText(data.summary.trim()),
        style: pw.TextStyle(
          fontSize: bodySize,
          color: bodyText,
          lineSpacing: 1.6,
        ),
      ),
      pw.SizedBox(height: sectionGap),
    ],
    if (data.visibleExperiences.isNotEmpty) ...[
      sectionHeading('Experience'),
      ...buildExperienceItems(),
      pw.SizedBox(height: sectionGap),
    ],
    if (data.visibleEducations.isNotEmpty) ...[
      sectionHeading('Education'),
      ...buildEducationItems(),
      pw.SizedBox(height: sectionGap),
    ],
    if (data.visibleProjects.isNotEmpty) ...[
      sectionHeading('Projects'),
      ...buildProjectItems(),
      pw.SizedBox(height: sectionGap),
    ],
    if (data.skills.isNotEmpty) ...[
      sectionHeading('Skills'),
      pw.Text(
        _pdfSafeText(data.skills.join('  |  ')),
        style: pw.TextStyle(
          fontSize: bodySize,
          color: bodyText,
          lineSpacing: 1.6,
        ),
      ),
      pw.SizedBox(height: sectionGap),
    ],
    if (data.certifications.isNotEmpty) ...[
      sectionHeading('Certifications'),
      ...data.certifications.map(pdfBulletRow),
      pw.SizedBox(height: sectionGap),
    ],
    if (data.languages.isNotEmpty) ...[
      sectionHeading('Languages'),
      pw.Text(
        _pdfSafeText(data.languages.join('  |  ')),
        style: pw.TextStyle(fontSize: bodySize, color: bodyText),
      ),
    ],
  ];

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.symmetric(horizontal: marginH, vertical: marginV),
      build: (context) => content,
    ),
  );

  return doc.save();
}

// ---------------------------------------------------------------------------
// DOCX Exporter (genuine pure-Dart OOXML ZIP document)
// ---------------------------------------------------------------------------

String _docxFontName(TemplateFontFamily family) {
  switch (family) {
    case TemplateFontFamily.serif:
      return 'Georgia';
    case TemplateFontFamily.mono:
      return 'Consolas';
    case TemplateFontFamily.sans:
      return 'Calibri';
  }
}

({String ext, String mime})? _detectImageType(Uint8List bytes, String? hint) {
  if (bytes.length >= 4 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47) {
    return (ext: 'png', mime: 'image/png');
  }
  if (bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF) {
    return (ext: 'jpeg', mime: 'image/jpeg');
  }
  final lower = (hint ?? '').toLowerCase();
  if (lower.contains('png')) return (ext: 'png', mime: 'image/png');
  if (lower.contains('jpg') || lower.contains('jpeg')) {
    return (ext: 'jpeg', mime: 'image/jpeg');
  }
  return null;
}

Uint8List buildResumeDocx(ResumeData data, ResumeTemplate template) {
  final fontName = _docxFontName(template.fontFamily);
  final primaryHex = template.primaryHex;
  final accentHex = template.accentHex;
  final name = data.fullName.trim().isEmpty ? 'Resume' : data.fullName.trim();
  final bodyBuf = StringBuffer();

  final imageInfo = data.hasPhoto
      ? _detectImageType(data.photoBytes!, data.photoMimeType ?? data.photoName)
      : null;

  void addParagraph(
    String text, {
    int sizeHalfPts = 21,
    bool bold = false,
    bool italic = false,
    String colorHex = '1F2937',
    int spaceBefore = 0,
    int spaceAfter = 60,
    bool bottomBorder = false,
    String borderColor = 'D1D5DB',
    bool centered = false,
  }) {
    final alignXml = centered ? '<w:jc w:val="center"/>' : '';
    final borderXml = bottomBorder
        ? '<w:pBdr><w:bottom w:val="single" w:sz="6" w:space="3" w:color="$borderColor"/></w:pBdr>'
        : '';
    bodyBuf.write(
      '<w:p>'
      '<w:pPr>'
      '$alignXml'
      '$borderXml'
      '<w:spacing w:before="$spaceBefore" w:after="$spaceAfter" w:line="252" w:lineRule="auto"/>'
      '</w:pPr>'
      '<w:r>'
      '<w:rPr>'
      '<w:rFonts w:ascii="$fontName" w:hAnsi="$fontName" w:cs="$fontName"/>'
      '${bold ? '<w:b/>' : ''}'
      '${italic ? '<w:i/>' : ''}'
      '<w:color w:val="$colorHex"/>'
      '<w:sz w:val="$sizeHalfPts"/>'
      '<w:szCs w:val="$sizeHalfPts"/>'
      '</w:rPr>'
      '<w:t xml:space="preserve">${_escapeXml(text)}</w:t>'
      '</w:r>'
      '</w:p>',
    );
  }

  void addPhotoParagraph({bool centered = false}) {
    const emuSize = 762000; // ~0.83 in square portrait
    final alignXml = centered ? '<w:jc w:val="center"/>' : '';
    bodyBuf.write(
      '<w:p>'
      '<w:pPr>$alignXml<w:spacing w:before="0" w:after="80"/></w:pPr>'
      '<w:r><w:drawing>'
      '<wp:inline distT="0" distB="0" distL="0" distR="0">'
      '<wp:extent cx="$emuSize" cy="$emuSize"/>'
      '<wp:docPr id="1" name="Profile Photo"/>'
      '<a:graphic xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">'
      '<a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">'
      '<pic:pic xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">'
      '<pic:nvPicPr><pic:cNvPr id="0" name="profile_photo"/><pic:cNvPicPr/></pic:nvPicPr>'
      '<pic:blipFill><a:blip r:embed="rId2"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>'
      '<pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="$emuSize" cy="$emuSize"/></a:xfrm>'
      '<a:prstGeom prst="roundRect"><a:avLst/></a:prstGeom></pic:spPr>'
      '</pic:pic>'
      '</a:graphicData>'
      '</a:graphic>'
      '</wp:inline>'
      '</w:drawing></w:r>'
      '</w:p>',
    );
  }

  void addHeading(String title) {
    final label = template.uppercaseSectionTitles ? title.toUpperCase() : title;
    addParagraph(
      label,
      sizeHalfPts: 21,
      bold: true,
      colorHex: accentHex,
      spaceBefore: template.compactSpacing ? 140 : 200,
      spaceAfter: 60,
      bottomBorder: template.showDividers,
      borderColor: 'D1D5DB',
    );
  }

  final isCentered = template.layout == TemplateLayout.centeredHeader;
  if (imageInfo != null) {
    addPhotoParagraph(centered: isCentered);
  }
  addParagraph(
    name,
    sizeHalfPts: template.compactSpacing ? 36 : 42,
    bold: true,
    colorHex: primaryHex,
    spaceAfter: 40,
    centered: isCentered,
  );
  if (data.headline.trim().isNotEmpty) {
    addParagraph(
      data.headline.trim(),
      sizeHalfPts: 22,
      bold: true,
      colorHex: accentHex,
      spaceAfter: 40,
      centered: isCentered,
    );
  }
  final contactLine = joinNonEmpty(data.contactItems, separator: '  |  ');
  if (contactLine.isNotEmpty) {
    addParagraph(
      contactLine,
      sizeHalfPts: 18,
      colorHex: '4B5563',
      spaceAfter: 100,
      bottomBorder: true,
      borderColor: primaryHex,
      centered: isCentered,
    );
  }

  if (data.summary.trim().isNotEmpty) {
    addHeading('Summary');
    addParagraph(data.summary.trim(), sizeHalfPts: 20, spaceAfter: 80);
  }

  if (data.visibleExperiences.isNotEmpty) {
    addHeading('Experience');
    for (final exp in data.visibleExperiences) {
      final headerParts = [
        exp.role.trim().isNotEmpty ? exp.role.trim() : exp.company.trim(),
        if (exp.dateRangeText.isNotEmpty) exp.dateRangeText,
      ];
      addParagraph(
        headerParts.join('  |  '),
        sizeHalfPts: 21,
        bold: true,
        colorHex: primaryHex,
        spaceBefore: 60,
        spaceAfter: 20,
      );
      if (exp.role.trim().isNotEmpty && exp.organizationLine.isNotEmpty) {
        addParagraph(
          exp.organizationLine,
          sizeHalfPts: 19,
          italic: true,
          colorHex: '4B5563',
          spaceAfter: 30,
        );
      }
      for (final bullet in exp.bulletList) {
        addParagraph('•  $bullet', sizeHalfPts: 20, spaceAfter: 30);
      }
    }
  }

  if (data.visibleEducations.isNotEmpty) {
    addHeading('Education');
    for (final edu in data.visibleEducations) {
      final titleParts = [
        edu.degree.trim().isNotEmpty ? edu.degree.trim() : edu.institution.trim(),
        if (edu.dateRangeText.isNotEmpty) edu.dateRangeText,
      ];
      addParagraph(
        titleParts.join('  |  '),
        sizeHalfPts: 21,
        bold: true,
        colorHex: primaryHex,
        spaceBefore: 60,
        spaceAfter: 20,
      );
      final meta = joinNonEmpty([edu.institutionLine, edu.grade], separator: '  •  ');
      if (meta.isNotEmpty) {
        addParagraph(meta, sizeHalfPts: 19, colorHex: '4B5563', spaceAfter: 30);
      }
      if (edu.notes.trim().isNotEmpty) {
        addParagraph(edu.notes.trim(), sizeHalfPts: 20, spaceAfter: 30);
      }
    }
  }

  if (data.visibleProjects.isNotEmpty) {
    addHeading('Projects');
    for (final proj in data.visibleProjects) {
      final title = joinNonEmpty(
        [proj.name, proj.roleOrStack, proj.dateRange],
        separator: '  |  ',
      );
      addParagraph(
        title,
        sizeHalfPts: 20,
        bold: true,
        colorHex: primaryHex,
        spaceBefore: 50,
        spaceAfter: 20,
      );
      if (proj.summary.trim().isNotEmpty) {
        addParagraph(proj.summary.trim(), sizeHalfPts: 20, spaceAfter: 30);
      }
    }
  }

  if (data.skills.isNotEmpty) {
    addHeading('Skills');
    addParagraph(data.skills.join('  •  '), sizeHalfPts: 20, spaceAfter: 60);
  }

  if (data.certifications.isNotEmpty) {
    addHeading('Certifications');
    for (final cert in data.certifications) {
      addParagraph('•  $cert', sizeHalfPts: 20, spaceAfter: 30);
    }
  }

  if (data.languages.isNotEmpty) {
    addHeading('Languages');
    addParagraph(data.languages.join('  •  '), sizeHalfPts: 20, spaceAfter: 40);
  }

  final documentXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"'
      ' xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"'
      ' xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing">'
      '<w:body>'
      '${bodyBuf.toString()}'
      '<w:sectPr>'
      '<w:pgSz w:w="11906" w:h="16838"/>'
      '<w:pgMar w:top="720" w:right="864" w:bottom="720" w:left="864" w:header="360" w:footer="360" w:gutter="0"/>'
      '</w:sectPr>'
      '</w:body>'
      '</w:document>';

  final imageTypeTag = imageInfo != null
      ? '<Default Extension="${imageInfo.ext}" ContentType="${imageInfo.mime}"/>'
      : '';
  final contentTypesXml =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '$imageTypeTag'
      '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
      '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
      '</Types>';

  const relsXml =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
      '</Relationships>';

  final imageRelTag = imageInfo != null
      ? '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/profile_photo.${imageInfo.ext}"/>'
      : '';
  final documentRelsXml =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '$imageRelTag'
      '</Relationships>';

  final stylesXml =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:style w:type="paragraph" w:default="1" w:styleId="Normal">'
      '<w:name w:val="Normal"/>'
      '<w:rPr><w:rFonts w:ascii="$fontName" w:hAnsi="$fontName" w:cs="$fontName"/><w:sz w:val="20"/></w:rPr>'
      '</w:style>'
      '</w:styles>';

  final archive = Archive();
  void addTextFile(String path, String contents) {
    final bytes = utf8.encode(contents);
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  addTextFile('[Content_Types].xml', contentTypesXml);
  addTextFile('_rels/.rels', relsXml);
  addTextFile('word/_rels/document.xml.rels', documentRelsXml);
  addTextFile('word/styles.xml', stylesXml);
  addTextFile('word/document.xml', documentXml);
  if (imageInfo != null) {
    final photoBytes = data.photoBytes!;
    archive.addFile(
      ArchiveFile(
        'word/media/profile_photo.${imageInfo.ext}',
        photoBytes.length,
        photoBytes,
      ),
    );
  }

  return ZipEncoder().encodeBytes(archive);
}

// ---------------------------------------------------------------------------
// HTML Exporter (print-ready standalone page matching selected template)
// ---------------------------------------------------------------------------

String buildResumeHtml(ResumeData data, ResumeTemplate template) {
  final name = data.fullName.trim().isEmpty ? 'Resume' : data.fullName.trim();
  final fontCss = switch (template.fontFamily) {
    TemplateFontFamily.serif => 'Georgia, "Times New Roman", serif',
    TemplateFontFamily.mono => '"JetBrains Mono", "SFMono-Regular", Consolas, monospace',
    TemplateFontFamily.sans => '-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif',
  };
  final sectionTransform = template.uppercaseSectionTitles ? 'uppercase' : 'none';
  final isCentered = template.layout == TemplateLayout.centeredHeader;
  final headerAlign = isCentered ? 'center' : 'left';
  final b = StringBuffer();

  b.writeln('<!DOCTYPE html>');
  b.writeln('<html lang="en"><head><meta charset="UTF-8">');
  b.writeln('<meta name="viewport" content="width=device-width, initial-scale=1.0">');
  b.writeln('<title>${_escapeHtml(name)} - Resume</title>');
  b.writeln('<style>');
  b.writeln('body{font-family:$fontCss;color:#1f2937;background:#f3f4f6;margin:0;padding:32px;line-height:1.45;}');
  b.writeln('.page{max-width:794px;margin:0 auto;background:#fff;padding:${template.compactSpacing ? '36px 42px' : '48px 54px'};box-shadow:0 4px 20px rgba(0,0,0,.08);}');
  b.writeln('header{text-align:$headerAlign;padding-bottom:14px;margin-bottom:20px;border-bottom:2px solid #${template.primaryHex};${isCentered ? '' : 'display:flex;align-items:center;justify-content:space-between;gap:18px;'}}');
  b.writeln('.photo{width:76px;height:76px;object-fit:cover;border-radius:${isCentered ? '50%' : '10px'};border:2px solid #${template.accentHex}55;${isCentered ? 'margin-bottom:10px;' : 'flex-shrink:0;'}}');
  b.writeln('h1{margin:0;font-size:${template.compactSpacing ? '26px' : '30px'};color:#${template.primaryHex};}');
  b.writeln('.headline{margin:4px 0 0;font-size:14px;font-weight:600;color:#${template.accentHex};}');
  b.writeln('.contact{margin:8px 0 0;font-size:12px;color:#4b5563;}');
  b.writeln('section{margin-bottom:${template.compactSpacing ? '14px' : '20px'};}');
  b.writeln('h2{margin:0 0 8px;font-size:13px;letter-spacing:${template.uppercaseSectionTitles ? '0.08em' : '0'};text-transform:$sectionTransform;color:#${template.accentHex};${template.showDividers ? 'border-bottom:1px solid #d1d5db;padding-bottom:4px;' : ''}}');
  b.writeln('.entry{margin-bottom:${template.compactSpacing ? '9px' : '12px'};}');
  b.writeln('.row{display:flex;justify-content:space-between;align-items:baseline;gap:12px;}');
  b.writeln('.role{font-weight:700;font-size:13.5px;color:#${template.primaryHex};}');
  b.writeln('.dates{font-size:12px;color:#4b5563;white-space:nowrap;}');
  b.writeln('.org{font-size:12.5px;font-style:italic;color:#4b5563;margin:1px 0 4px;}');
  b.writeln('ul{margin:4px 0 0;padding-left:18px;}li{font-size:12.5px;margin-bottom:3px;}');
  b.writeln('p{font-size:12.5px;margin:0;}');
  b.writeln('@media print{body{background:#fff;padding:0;}.page{box-shadow:none;padding:0;}}');
  b.writeln('</style></head><body><main class="page">');

  final photoTag = data.hasPhoto
      ? '<img class="photo" alt="${_escapeHtml(name)}" src="data:${_escapeHtml(data.photoMimeType ?? 'image/png')};base64,${base64Encode(data.photoBytes!)}">'
      : '';

  b.writeln('<header>');
  if (isCentered && photoTag.isNotEmpty) b.writeln(photoTag);
  b.writeln('<div>');
  b.writeln('<h1>${_escapeHtml(name)}</h1>');
  if (data.headline.trim().isNotEmpty) {
    b.writeln('<div class="headline">${_escapeHtml(data.headline.trim())}</div>');
  }
  if (data.contactItems.isNotEmpty) {
    b.writeln('<div class="contact">${data.contactItems.map(_escapeHtml).join(' &nbsp;|&nbsp; ')}</div>');
  }
  b.writeln('</div>');
  if (!isCentered && photoTag.isNotEmpty) b.writeln(photoTag);
  b.writeln('</header>');

  if (data.summary.trim().isNotEmpty) {
    b.writeln('<section><h2>Summary</h2><p>${_escapeHtml(data.summary.trim())}</p></section>');
  }
  if (data.visibleExperiences.isNotEmpty) {
    b.writeln('<section><h2>Experience</h2>');
    for (final exp in data.visibleExperiences) {
      b.writeln('<div class="entry"><div class="row">');
      b.writeln('<span class="role">${_escapeHtml(exp.role.trim().isNotEmpty ? exp.role.trim() : exp.company.trim())}</span>');
      if (exp.dateRangeText.isNotEmpty) {
        b.writeln('<span class="dates">${_escapeHtml(exp.dateRangeText)}</span>');
      }
      b.writeln('</div>');
      if (exp.role.trim().isNotEmpty && exp.organizationLine.isNotEmpty) {
        b.writeln('<div class="org">${_escapeHtml(exp.organizationLine)}</div>');
      }
      if (exp.bulletList.isNotEmpty) {
        b.writeln('<ul>${exp.bulletList.map((t) => '<li>${_escapeHtml(t)}</li>').join()}</ul>');
      }
      b.writeln('</div>');
    }
    b.writeln('</section>');
  }
  if (data.visibleEducations.isNotEmpty) {
    b.writeln('<section><h2>Education</h2>');
    for (final edu in data.visibleEducations) {
      b.writeln('<div class="entry"><div class="row">');
      b.writeln('<span class="role">${_escapeHtml(edu.degree.trim().isNotEmpty ? edu.degree.trim() : edu.institution.trim())}</span>');
      if (edu.dateRangeText.isNotEmpty) {
        b.writeln('<span class="dates">${_escapeHtml(edu.dateRangeText)}</span>');
      }
      b.writeln('</div>');
      final meta = joinNonEmpty([edu.institutionLine, edu.grade], separator: ' • ');
      if (meta.isNotEmpty) {
        b.writeln('<div class="org">${_escapeHtml(meta)}</div>');
      }
      if (edu.notes.trim().isNotEmpty) {
        b.writeln('<p>${_escapeHtml(edu.notes.trim())}</p>');
      }
      b.writeln('</div>');
    }
    b.writeln('</section>');
  }
  if (data.visibleProjects.isNotEmpty) {
    b.writeln('<section><h2>Projects</h2>');
    for (final proj in data.visibleProjects) {
      final header = joinNonEmpty([proj.name, proj.roleOrStack], separator: ' — ');
      b.writeln('<div class="entry"><div class="row">');
      b.writeln('<span class="role">${_escapeHtml(header)}</span>');
      if (proj.dateRange.trim().isNotEmpty) {
        b.writeln('<span class="dates">${_escapeHtml(proj.dateRange.trim())}</span>');
      }
      b.writeln('</div>');
      if (proj.summary.trim().isNotEmpty) {
        b.writeln('<p>${_escapeHtml(proj.summary.trim())}</p>');
      }
      b.writeln('</div>');
    }
    b.writeln('</section>');
  }
  if (data.skills.isNotEmpty) {
    b.writeln('<section><h2>Skills</h2><p>${data.skills.map(_escapeHtml).join(' &bull; ')}</p></section>');
  }
  if (data.certifications.isNotEmpty) {
    b.writeln('<section><h2>Certifications</h2><ul>${data.certifications.map((c) => '<li>${_escapeHtml(c)}</li>').join()}</ul></section>');
  }
  if (data.languages.isNotEmpty) {
    b.writeln('<section><h2>Languages</h2><p>${data.languages.map(_escapeHtml).join(' &bull; ')}</p></section>');
  }

  b.writeln('</main></body></html>');
  return b.toString();
}

// ---------------------------------------------------------------------------
// Markdown & Plain Text Exporters
// ---------------------------------------------------------------------------

String buildResumeMarkdown(ResumeData data) {
  final b = StringBuffer();
  final name = data.fullName.trim().isEmpty ? 'Resume' : data.fullName.trim();
  b.writeln('# $name');
  if (data.headline.trim().isNotEmpty) {
    b.writeln('\n**${data.headline.trim()}**');
  }
  if (data.contactItems.isNotEmpty) {
    b.writeln('\n${data.contactItems.join(' | ')}');
  }
  if (data.summary.trim().isNotEmpty) {
    b.writeln('\n## Summary\n\n${data.summary.trim()}');
  }
  if (data.visibleExperiences.isNotEmpty) {
    b.writeln('\n## Experience');
    for (final exp in data.visibleExperiences) {
      final header = joinNonEmpty(
        [
          exp.role.trim().isNotEmpty ? exp.role.trim() : exp.company.trim(),
          exp.dateRangeText,
        ],
        separator: ' — ',
      );
      b.writeln('\n### $header');
      if (exp.role.trim().isNotEmpty && exp.organizationLine.isNotEmpty) {
        b.writeln('*${exp.organizationLine}*');
      }
      if (exp.bulletList.isNotEmpty) {
        b.writeln();
        for (final bullet in exp.bulletList) {
          b.writeln('- $bullet');
        }
      }
    }
  }
  if (data.visibleEducations.isNotEmpty) {
    b.writeln('\n## Education');
    for (final edu in data.visibleEducations) {
      final header = joinNonEmpty(
        [
          edu.degree.trim().isNotEmpty ? edu.degree.trim() : edu.institution.trim(),
          edu.dateRangeText,
        ],
        separator: ' — ',
      );
      b.writeln('\n### $header');
      final meta = joinNonEmpty([edu.institutionLine, edu.grade], separator: ' • ');
      if (meta.isNotEmpty) b.writeln(meta);
      if (edu.notes.trim().isNotEmpty) b.writeln(edu.notes.trim());
    }
  }
  if (data.visibleProjects.isNotEmpty) {
    b.writeln('\n## Projects');
    for (final proj in data.visibleProjects) {
      final header = joinNonEmpty(
        [proj.name, proj.roleOrStack, proj.dateRange],
        separator: ' — ',
      );
      b.writeln('\n### $header');
      if (proj.summary.trim().isNotEmpty) b.writeln(proj.summary.trim());
    }
  }
  if (data.skills.isNotEmpty) {
    b.writeln('\n## Skills\n\n${data.skills.join(', ')}');
  }
  if (data.certifications.isNotEmpty) {
    b.writeln('\n## Certifications\n');
    for (final cert in data.certifications) {
      b.writeln('- $cert');
    }
  }
  if (data.languages.isNotEmpty) {
    b.writeln('\n## Languages\n\n${data.languages.join(', ')}');
  }
  return b.toString().trim();
}

String buildResumePlainText(ResumeData data) {
  final b = StringBuffer();
  final name = data.fullName.trim().isEmpty ? 'Resume' : data.fullName.trim();
  b.writeln(name);
  if (data.headline.trim().isNotEmpty) b.writeln(data.headline.trim());
  if (data.contactItems.isNotEmpty) b.writeln(data.contactItems.join(' | '));

  void section(String title) {
    b.writeln('\n${title.toUpperCase()}');
    b.writeln('-' * title.length);
  }

  if (data.summary.trim().isNotEmpty) {
    section('Summary');
    b.writeln(data.summary.trim());
  }
  if (data.visibleExperiences.isNotEmpty) {
    section('Experience');
    for (final exp in data.visibleExperiences) {
      b.writeln(
        joinNonEmpty(
          [
            exp.role.trim().isNotEmpty ? exp.role.trim() : exp.company.trim(),
            exp.dateRangeText,
          ],
          separator: ' | ',
        ),
      );
      if (exp.role.trim().isNotEmpty && exp.organizationLine.isNotEmpty) {
        b.writeln(exp.organizationLine);
      }
      for (final bullet in exp.bulletList) {
        b.writeln('- $bullet');
      }
      b.writeln();
    }
  }
  if (data.visibleEducations.isNotEmpty) {
    section('Education');
    for (final edu in data.visibleEducations) {
      b.writeln(
        joinNonEmpty(
          [
            edu.degree.trim().isNotEmpty ? edu.degree.trim() : edu.institution.trim(),
            edu.dateRangeText,
          ],
          separator: ' | ',
        ),
      );
      final meta = joinNonEmpty([edu.institutionLine, edu.grade], separator: ' • ');
      if (meta.isNotEmpty) b.writeln(meta);
      if (edu.notes.trim().isNotEmpty) b.writeln(edu.notes.trim());
      b.writeln();
    }
  }
  if (data.visibleProjects.isNotEmpty) {
    section('Projects');
    for (final proj in data.visibleProjects) {
      b.writeln(
        joinNonEmpty(
          [proj.name, proj.roleOrStack, proj.dateRange],
          separator: ' | ',
        ),
      );
      if (proj.summary.trim().isNotEmpty) b.writeln(proj.summary.trim());
      b.writeln();
    }
  }
  if (data.skills.isNotEmpty) {
    section('Skills');
    b.writeln(data.skills.join(', '));
  }
  if (data.certifications.isNotEmpty) {
    section('Certifications');
    for (final cert in data.certifications) {
      b.writeln('- $cert');
    }
  }
  if (data.languages.isNotEmpty) {
    section('Languages');
    b.writeln(data.languages.join(', '));
  }
  return b.toString().trim();
}
