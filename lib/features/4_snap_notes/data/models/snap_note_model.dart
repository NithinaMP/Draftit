/// Result of a Gemini vision transcription — NOT a Hive model.
/// This is transient data shown in the preview screen before the user
/// decides to save it as a permanent LectureModel.
class SnapNoteResult {
  final String title;
  final String summary;
  final List<SnapNoteSection> sections;
  final List<String> keyTerms;
  final List<String> extractedSkills;
  final double confidence;
  // NEW — full-depth study notes, matching Voice-to-Notes pipeline.
  // Preserves formulas (LaTeX), worked examples, and tips/tricks.
  final String detailedNotes;

  const SnapNoteResult({
    required this.title,
    required this.summary,
    required this.sections,
    required this.keyTerms,
    required this.extractedSkills,
    required this.confidence,
    this.detailedNotes = '',
  });

  factory SnapNoteResult.fromJson(Map<String, dynamic> json) {
    return SnapNoteResult(
      title: (json['title'] as String?)?.trim().isNotEmpty == true
          ? json['title'] as String
          : 'Untitled Note',
      summary: (json['summary'] as String?) ?? '',
      sections: (json['sections'] as List?)
          ?.map((s) => SnapNoteSection.fromJson(s as Map<String, dynamic>))
          .toList() ??
          [],
      keyTerms:
      (json['keyTerms'] as List?)?.map((e) => e.toString()).toList() ??
          [],
      extractedSkills: (json['extractedSkills'] as List?)
          ?.map((e) => e.toString())
          .toList() ??
          [],
      confidence:
      (json['confidence'] as num?)?.toDouble().clamp(0.0, 1.0) ?? 0.7,
      detailedNotes: (json['detailed_notes'] as String?) ?? '',
    );
  }

  /// Combines all sections into a single readable transcript-like body —
  /// used for LectureModel.rawTranscript so the full content is preserved.
  String get fullBodyText {
    return sections.map((s) => '${s.heading}\n${s.content}').join('\n\n');
  }

  /// Section headings + first line of content, flattened into bullet-style
  /// key points — matches LectureModel.keyPoints (List<String>).
  List<String> get asKeyPoints {
    if (sections.isEmpty) return keyTerms;
    return sections.map((s) {
      final firstLine = s.content.split('\n').first.trim();
      return s.heading.isNotEmpty ? '${s.heading}: $firstLine' : firstLine;
    }).toList();
  }
}

class SnapNoteSection {
  final String heading;
  final String content;
  final String type;

  const SnapNoteSection({
    required this.heading,
    required this.content,
    required this.type,
  });

  factory SnapNoteSection.fromJson(Map<String, dynamic> json) {
    return SnapNoteSection(
      heading: (json['heading'] as String?) ?? '',
      content: (json['content'] as String?) ?? '',
      type: (json['type'] as String?) ?? 'paragraph',
    );
  }
}