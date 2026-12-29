# ReFill — Resume Studio

A cross-platform Flutter resume builder designed to keep resumes clean, human-sounding, and free of awkward blank space.

## Live Demo

Hosted via GitHub Pages at: `https://a-supercube.github.io/ReFill/`

## Features

- **16 Categorized Templates** with multi-category filtering (`Sleek`, `Modern`, `Minimal`, `Classic`, `Executive`, `Creative`, `Technical`, `Academic`, `ATS-Friendly`) across 8 distinct layouts.
- **One-Time Details Entry**: Fill in your contact details, summary, experience, qualifications/education, optional projects, skills, certifications, and languages once and switch freely between templates.
- **Clean Omission**: Blank dates and empty sections are omitted automatically without dangling separators or negative space.
- **Proofreading, Conflict & Style Review**: Deterministic client-side checks for spelling typos, syntax slips, date conflicts/overlaps, duplicate entries, claimed-years mismatches, and generic/robotic phrasing, with one-click fixes.
- **Multi-Format Export**: Export directly to selectable **PDF**, editable **DOCX (Word)**, print-ready **HTML**, **Markdown**, or **Plain Text** with neutral metadata and zero AI watermarks.
- **Plain-Text Import**: Prefill details from an existing `.txt` or `.md` resume.

## Local Development

```bash
flutter pub get
flutter test
flutter run -d chrome
```
