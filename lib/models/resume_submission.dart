import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:tokenizer/tokenizer.dart';

/// Metadata and optional plain-text preview for a selected resume file.
class SelectedResumeFile {
  const SelectedResumeFile({
    required this.name,
    this.extension,
    this.sizeBytes,
    this.path,
    this.previewText,
    this.tokenCount,
  });

  final String name;
  final String? extension;
  final int? sizeBytes;
  final String? path;
  final String? previewText;
  final int? tokenCount;

  bool get isPlainText {
    final ext = extension?.toLowerCase();
    return ext == 'txt' || ext == 'md';
  }

  /// Builds a [SelectedResumeFile] from raw bytes when available.
  static Future<SelectedResumeFile> fromBytes({
    required String name,
    String? extension,
    int? sizeBytes,
    String? path,
    Uint8List? bytes,
  }) async {
    final ext = extension?.toLowerCase();
    String? preview;
    int? tokens;

    if ((ext == 'txt' || ext == 'md') && bytes != null && bytes.isNotEmpty) {
      final decoded = utf8.decode(bytes, allowMalformed: true).trim();
      if (decoded.isNotEmpty) {
        preview = decoded.length > 600
            ? '${decoded.substring(0, 600)}...'
            : decoded;
        final extracted = await extractTokens(decoded);
        tokens = extracted.length;
      } else {
        tokens = 0;
      }
    }

    return SelectedResumeFile(
      name: name,
      extension: ext,
      sizeBytes: sizeBytes ?? bytes?.length,
      path: path,
      previewText: preview,
      tokenCount: tokens,
    );
  }
}

/// Represents a resume submitted locally during the current session.
class ResumeSubmission {
  const ResumeSubmission({
    required this.applicantName,
    required this.file,
    required this.submittedAt,
  });

  final String applicantName;
  final SelectedResumeFile file;
  final DateTime submittedAt;
}

/// Splits text into non-empty word tokens using `package:tokenizer`.
Future<List<String>> extractTokens(String text) async {
  final tokenizer = Tokenizer(
    {' ', '\n', '\r', '\t', ',', '.', ';', ':', '(', ')', '[', ']'},
    emitSeparators: false,
  );
  final wordPattern = RegExp(r'[A-Za-z0-9]');
  final tokens = await Stream<String>.value(text)
      .transform(tokenizer.transformer)
      .map((token) => token.trim())
      .where((token) => token.isNotEmpty && wordPattern.hasMatch(token))
      .toList();
  return tokens;
}

/// Formats a byte count as a human-readable string.
String formatFileSize(int? bytes) {
  if (bytes == null) return 'Unknown size';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}
