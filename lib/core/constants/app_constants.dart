// import 'package:flutter_dotenv/flutter_dotenv.dart';
//
// class AppConstants {
//   static String get groqApiKey {
//     final key = dotenv.env['GROQ_API_KEY'] ?? '';
//     return key;
//   }
//
//   static bool get isKeyValid {
//     final key = groqApiKey;
//     return key.isNotEmpty &&
//         key != 'gsk_paste_your_actual_key_here' &&
//         key.startsWith('gsk_') &&
//         key.length > 20;
//   }
//
//   // Groq model IDs
//   static const String whisperModel = 'whisper-large-v3';
//   // static const String textModel    = 'llama-3.1-8b-instant';
//   static const String textModel = 'llama-3.3-70b-versatile';
//
//   // Firestore
//   static const String usersCollection    = 'users';
//   static const String lecturesCollection = 'lectures';
//
//   // Hive
//   static const String lecturesBoxName = 'lectures_box';
//   static const int    lectureTypeId   = 0;
// }

import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConstants {
  // ── Groq (existing — used for audio transcription + text generation) ──────
  static String get groqApiKey {
    final key = dotenv.env['GROQ_API_KEY'] ?? '';
    return key;
  }

  static bool get isKeyValid {
    final key = groqApiKey;
    return key.isNotEmpty &&
        key != 'gsk_paste_your_actual_key_here' &&
        key.startsWith('gsk_') &&
        key.length > 20;
  }

  // Groq model IDs
  static const String whisperModel = 'whisper-large-v3';
  static const String textModel = 'llama-3.3-70b-versatile';

  // ── Gemini (NEW — used ONLY for Snap a Note vision feature) ────────────────
  // Isolated from Groq on purpose: if Gemini ever changes, only this one
  // feature is affected, not the whole app.
  static String get geminiApiKey {
    final key = dotenv.env['GEMINI_API_KEY'] ?? '';
    return key;
  }

  static bool get isGeminiKeyValid {
    final key = geminiApiKey;
    return key.isNotEmpty && key.length > 20;
  }

  // Stable GA vision model — NOT a "Preview" model, safe for production
  static const String geminiVisionModel = 'gemini-2.5-flash';
  // Fallback — higher RPD, use if 2.5 quota hits
  static const String geminiVisionFallback = 'gemini-2.0-flash';

  static const String geminiBaseUrl =
      'https://generativelanguage.googleapis.com/v1beta/models';

  // ── Firestore ───────────────────────────────────────────────────────────────
  static const String usersCollection = 'users';
  static const String lecturesCollection = 'lectures';
  static const String snapUsageSubcollection = 'snapUsage';

  // ── Hive ─────────────────────────────────────────────────────────────────────
  static const String lecturesBoxName = 'lectures_box';
  static const int lectureTypeId = 0;

  // ── Snap a Note limits ────────────────────────────────────────────────────────
  static const int dailySnapLimit = 10; // free-tier-safe daily cap per user
  static const int maxImageDimension = 1024; // px, before compression
  static const int imageJpegQuality = 75; // compression quality
}