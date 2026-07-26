import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:draftit/core/constants/app_constants.dart';
import 'package:draftit/features/4_snap_notes/data/models/snap_note_model.dart';

class SnapNoteException implements Exception {
  final String message;
  final SnapNoteErrorType type;
  const SnapNoteException(this.message, this.type);
  @override
  String toString() => message;
}

enum SnapNoteErrorType {
  notConfigured,
  limitReached,
  networkError,
  notANotebook,
  parseError,
  unknown,
}

class SnapNoteService {
  static const _prompt = '''
You are an expert academic note organizer and subject-matter tutor.

Analyze this handwritten notebook image carefully.

Your task:
1. Extract ALL readable text, including diagram labels, arrows, and margin notes
2. Intelligently fix shorthand, abbreviations, and spelling errors
3. Infer missing words from context if handwriting is unclear
4. Organize everything into this EXACT JSON structure:

{
  "title": "Inferred topic of this note (concise, like a lecture title)",
  "summary": "2-3 sentence AI summary of the content",
  "sections": [
    {
      "heading": "Section heading",
      "content": "Paragraph or bullet points as plain text, use \\n for line breaks",
      "type": "paragraph"
    }
  ],
  "keyTerms": ["term1", "term2"],
  "extractedSkills": ["skill1", "skill2"],
  "confidence": 0.0,
  "detailed_notes": "THIS IS THE MOST IMPORTANT FIELD. See rules below."
}

Rules for "detailed_notes" (critical — read carefully):
- Write complete, in-depth study notes a student could learn the ENTIRE
  page from, without needing to see the original photo again.
- First silently determine if this page is STEM/technical (math, physics,
  chemistry, engineering, etc.) or conceptual (history, business, etc.),
  and adapt structure accordingly.
- For STEM pages: preserve EVERY formula, equation, and numeric example
  exactly as written. Write all formulas using LaTeX notation — inline
  math as \$formula\$ and important standalone equations as \$\$formula\$\$
  on their own line. Never simplify or drop a formula.
- For conceptual pages: preserve exact definitions, dates, names, and
  structured points, organized under clear subheadings.
- If — and ONLY if — the page shows a shortcut, memory trick, mnemonic,
  or faster solving method, include a "### Tips & Tricks" subsection with
  it verbatim. Do NOT invent tips that are not actually on the page.
- Structure with "## " subheadings matching the page's natural flow.
  Use "- " for bullet lists where natural.
- Write in full, clear sentences — professionally typed notes, not a
  compressed summary. Longer is correct; do not artificially shorten.

Other rules:
- Return ONLY valid JSON. No markdown fences. No explanation before or after.
- "confidence" is your honest 0.0-1.0 estimate of transcription accuracy.
- If the image is NOT a notebook/handwritten notes page (e.g. random photo,
  blank page, or unreadable), return exactly: {"error": "not_a_notebook"}
- "extractedSkills" should be technical/academic skills evident from the
  content (e.g. "data structures", "thermodynamics"), not generic words.
''';

  /// Compresses the image client-side before sending. Uses a higher
  /// resolution and quality than before — dense handwritten formulas and
  /// small text need more pixels to stay legible after compression, which
  /// was the root cause of "clearer photo" false-rejections. Also applies
  /// EXIF orientation correction so photos taken in portrait/landscape are
  /// never accidentally sent sideways.
  static Future<Uint8List> _compressImage(File file) async {
    final bytes = await file.readAsBytes();
    var decoded = img.decodeImage(bytes);
    if (decoded == null) {
      throw const SnapNoteException(
        'Could not read this image. Try a different photo.',
        SnapNoteErrorType.parseError,
      );
    }

    // FIX: Correct EXIF rotation. Phone cameras often store a rotation
    // TAG rather than physically rotating pixels — without this, a
    // perfectly sharp photo can be sent sideways/upside-down, which
    // looks "unclear" to the AI even though it looks fine in the gallery.
    decoded = img.bakeOrientation(decoded);

    // FIX: Resize using the higher AppConstants.maxImageDimension —
    // dense formula/handwriting text needs more resolution than general
    // photos to stay legible after JPEG compression.
    final resized = decoded.width > decoded.height
        ? img.copyResize(decoded, width: AppConstants.maxImageDimension)
        : img.copyResize(decoded, height: AppConstants.maxImageDimension);

    return Uint8List.fromList(
      img.encodeJpg(resized, quality: AppConstants.imageJpegQuality),
    );
  }

  /// Sends the image to Gemini and returns a structured [SnapNoteResult].
  /// Tries the primary model first; automatically retries with the
  /// fallback model on a 429 rate-limit response.
  static Future<SnapNoteResult> transcribeImage(File imageFile) async {
    if (!AppConstants.isGeminiKeyValid) {
      throw const SnapNoteException(
        'Snap a Note is not configured yet. Please contact support.',
        SnapNoteErrorType.notConfigured,
      );
    }

    final compressedBytes = await _compressImage(imageFile);
    final base64Image = base64Encode(compressedBytes);

    final body = jsonEncode({
      'contents': [
        {
          'parts': [
            {
              'inline_data': {
                'mime_type': 'image/jpeg',
                'data': base64Image,
              }
            },
            {'text': _prompt},
          ]
        }
      ],
      'generationConfig': {
        'temperature': 0.2,
        'maxOutputTokens': 4096,
      },
    });

    Future<http.Response> sendRequest(String model) async {
      final url = Uri.parse(
        '${AppConstants.geminiBaseUrl}/$model:generateContent'
            '?key=${AppConstants.geminiApiKey}',
      );
      return await http
          .post(url,
          headers: {'Content-Type': 'application/json'}, body: body)
          .timeout(const Duration(seconds: 30));
    }

    http.Response response;
    try {
      response = await sendRequest(AppConstants.geminiVisionModel);
      if (response.statusCode == 429) {
        response = await sendRequest(AppConstants.geminiVisionFallback);
      }
    } catch (_) {
      throw const SnapNoteException(
        'Could not reach the server. Check your internet connection and try again.',
        SnapNoteErrorType.networkError,
      );
    }

    if (response.statusCode == 429) {
      throw const SnapNoteException(
        'Our AI service is busy right now. Please try again in a moment.',
        SnapNoteErrorType.networkError,
      );
    }

    if (response.statusCode != 200) {
      throw SnapNoteException(
        'Something went wrong reading your notes (code ${response.statusCode}). Please try again.',
        SnapNoteErrorType.unknown,
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;

    String? rawText;
    try {
      final candidates = decoded['candidates'] as List?;
      final parts = candidates?.first['content']['parts'] as List?;
      rawText = parts?.first['text'] as String?;
    } catch (_) {
      rawText = null;
    }

    if (rawText == null || rawText.trim().isEmpty) {
      throw const SnapNoteException(
        'AI could not read this image. Try a clearer, well-lit photo.',
        SnapNoteErrorType.parseError,
      );
    }

    final cleaned = rawText
        .trim()
        .replaceAll(RegExp(r'^```json\s*', multiLine: true), '')
        .replaceAll(RegExp(r'^```\s*', multiLine: true), '')
        .replaceAll(RegExp(r'```\s*$', multiLine: true), '')
        .trim();

    Map<String, dynamic> json;
    try {
      json = jsonDecode(cleaned) as Map<String, dynamic>;
    } catch (_) {
      throw const SnapNoteException(
        'AI gave an unexpected response. Please try again with a clearer photo.',
        SnapNoteErrorType.parseError,
      );
    }

    if (json.containsKey('error') && json['error'] == 'not_a_notebook') {
      throw const SnapNoteException(
        'This doesn\'t look like a notebook page. Try snapping a clear photo of your handwritten notes.',
        SnapNoteErrorType.notANotebook,
      );
    }

    try {
      return SnapNoteResult.fromJson(json);
    } catch (_) {
      throw const SnapNoteException(
        'AI response was incomplete. Please try again.',
        SnapNoteErrorType.parseError,
      );
    }
  }
}