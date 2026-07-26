import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import '../../../../core/network/groq_client.dart';

class AiService {
  final GroqClient _client = GroqClient();

  /// Transcribe audio bytes using Groq Whisper
  Future<String> transcribeAudio(Uint8List audioBytes) async {
    final filename = 'lecture_${DateTime.now().millisecondsSinceEpoch}.m4a';
    return _client.transcribeAudio(audioBytes, filename);
  }

  /// Structure raw transcript into JSON using Groq Llama 3.3 —
  /// now produces both a quick summary AND full exam-ready study notes.
  Future<Map<String, dynamic>> structureTranscript(String transcript) async {
    const systemPrompt =
        'You are an expert academic note-taker and subject-matter tutor. '
        'Your job is to analyze lecture transcripts and produce BOTH a quick '
        'overview AND complete, exam-ready study notes. '
        'Always respond with ONLY valid JSON — no explanation, no markdown, no code fences.';

    final userMessage = '''
Analyze this lecture transcript and return a JSON object with exactly these fields:

- "title": string (5-8 words summarizing the topic)
- "summary": string (3-5 sentences summarizing key concepts, for a quick overview)
- "key_points": array of 4-6 strings (most important points, for a quick recap)
- "extracted_skills": array of strings (specific skills mentioned, e.g. "linear regression", "public speaking")
- "detailed_notes": string — THIS IS THE MOST IMPORTANT FIELD. Write complete,
  in-depth study notes a student could learn the ENTIRE topic from, without
  needing to re-listen to the lecture. Rules for this field:

  1. First, silently determine if this is a STEM/technical lecture (math,
     physics, chemistry, computer science, engineering, etc.) or a
     conceptual/humanities lecture (history, literature, business, etc.),
     and adapt the structure accordingly.

  2. For STEM lectures: preserve EVERY formula, equation, and numeric
     example exactly as taught. Write all formulas using LaTeX notation —
     inline math as \$formula\$ and standalone/important equations as
     \$\$formula\$\$ on their own line. Include step-by-step derivations or
     worked examples if the lecturer walked through any. Never simplify or
     drop a formula, even a simple one.

  3. For conceptual/humanities lectures: preserve exact definitions, dates,
     names, structured arguments, and comparisons made in the lecture,
     organized under clear subheadings.

  4. If — and ONLY if — the lecturer mentioned a shortcut, memory trick,
     mnemonic, or a faster way to solve/remember something, include a
     "### Tips & Tricks" subsection with it verbatim. Do NOT invent tips
     that were not actually mentioned in the transcript.

  5. Structure the notes with "## " subheadings matching how the lecture
     naturally flowed (e.g. "## Definition", "## Derivation", "## Worked
     Example", "## Tips & Tricks"). Use "- " for bullet lists where natural.

  6. Write in full, clear sentences — this field should read like
     professionally typed lecture notes, not a compressed summary. Longer
     is correct here; do not artificially shorten this field.

TRANSCRIPT:
$transcript
''';

    final raw = await _client.generateText(
      systemPrompt: systemPrompt,
      userMessage: userMessage,
      maxTokens: 3000,
    );
    debugPrint("========== RAW AI RESPONSE ==========");
    debugPrint(raw);
    debugPrint("=====================================");

    final cleaned = raw
        .replaceAll('```json', '')
        .replaceAll('```', '')
        .trim();

    final start = cleaned.indexOf('{');
    final end = cleaned.lastIndexOf('}');

    if (start == -1 || end == -1) {
      throw Exception('JSON_PARSE_ERROR: No JSON object found in: $cleaned');
    }

    return jsonDecode(cleaned.substring(start, end + 1)) as Map<String, dynamic>;
  }
}