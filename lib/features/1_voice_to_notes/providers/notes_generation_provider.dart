import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../data/models/lecture_model.dart';
import '../data/repositories/lecture_repository.dart';
import '../data/services/ai_service.dart';

enum NotesStatus { idle, transcribing, structuring, saving, done, error }

class NotesGenerationProvider extends ChangeNotifier {
  final AiService _aiService = AiService();
  final LectureRepository _repository = LectureRepository();

  NotesStatus _status = NotesStatus.idle;
  LectureModel? _lastLecture;
  String? _errorMessage;

  NotesStatus get status => _status;
  LectureModel? get lastLecture => _lastLecture;
  String? get errorMessage => _errorMessage;

  bool get isProcessing =>
      _status == NotesStatus.transcribing ||
          _status == NotesStatus.structuring ||
          _status == NotesStatus.saving;

  int get currentStep {
    switch (_status) {
      case NotesStatus.transcribing: return 0;
      case NotesStatus.structuring:  return 1;
      case NotesStatus.saving:       return 2;
      case NotesStatus.done:         return 3;
      default:                       return -1;
    }
  }

  Future<void> processAudio({
    required String audioPath,
    required String lectureId,
  }) async {
    _errorMessage = null;

    try {
      // Step 1 — Read and transcribe
      _setStatus(NotesStatus.transcribing);
      final file = File(audioPath);
      if (!file.existsSync()) {
        throw Exception('AUDIO_FILE_MISSING: File not found at $audioPath');
      }

      final Uint8List audioBytes = await file.readAsBytes();

      // Reject if file is too small — less than ~3 seconds of audio
      // 16kHz AAC at 128kbps ≈ 16000 bytes/sec minimum
      if (audioBytes.isEmpty || audioBytes.length < 10000) {
        throw Exception('TOO_SHORT: Recording is too short. Please speak for at least 3 seconds.');
      }

      // final transcript = await _aiService.transcribeAudio(audioBytes);
      //
      // if (transcript.trim().isEmpty) {
      //   throw Exception('NO_SPEECH: No speech detected in recording');
      // }

      final transcript = await _aiService.transcribeAudio(audioBytes);
      final cleanedTranscript = transcript.trim();

      if (cleanedTranscript.isEmpty) {
        throw Exception('NO_SPEECH: No speech detected in recording');
      }

// Whisper frequently hallucinates short filler text for silent or
// near-silent audio instead of returning a truly empty string — things
// like a lone period, "you", "thank you.", "bye bye." A real lecture
// segment should contain multiple genuine words, so anything this short
// is treated the same as silence.
      final wordCount = cleanedTranscript
          .split(RegExp(r'\s+'))
          .where((w) => w.trim().isNotEmpty)
          .length;

      const knownHallucinations = {
        'you', 'thank you', 'thank you.', 'thanks.', 'thanks for watching',
        'bye', 'bye bye', '.', '..', '...', 'okay', 'ok.',
      };

      if (wordCount < 4 ||
          knownHallucinations.contains(cleanedTranscript.toLowerCase())) {
        throw Exception('NO_SPEECH: No speech detected in recording');
      }

      // Step 2 — Structure
      _setStatus(NotesStatus.structuring);
      final structured = await _aiService.structureTranscript(transcript);

      // Step 3 — Save
      _setStatus(NotesStatus.saving);
      final lecture = LectureModel(
        id: lectureId,
        title: _str(structured['title'], 'Untitled Lecture'),
        rawTranscript: transcript,
        summary: _str(structured['summary'], ''),
        keyPoints: _list(structured['key_points']),
        extractedSkills: _list(structured['extracted_skills']),
        createdAt: DateTime.now(),
        detailedNotes: _str(structured['detailed_notes'], ''),
      );

      await _repository.saveLecture(lecture);
      _lastLecture = lecture;
      _setStatus(NotesStatus.done);
    } catch (e) {
      debugPrint(' processAudio failed: $e');
      _errorMessage = _friendlyMessage(e.toString());
      _setStatus(NotesStatus.error);
    }
  }

  void reset() {
    _status = NotesStatus.idle;
    _lastLecture = null;
    _errorMessage = null;
    notifyListeners();
  }

  String _str(dynamic v, String fallback) =>
      (v is String && v.isNotEmpty) ? v : fallback;

  List<String> _list(dynamic v) =>
      v is List ? v.map((e) => e.toString()).toList() : [];

  String _friendlyMessage(String raw) {
    if (raw.contains('AUTH_ERROR')) {
      return 'Unable to connect to the AI service. Please try again later.';
    }

    if (raw.contains('RATE_LIMIT')) {
      return 'You have reached the request limit. Please wait a minute and try again.';
    }

    if (raw.contains('TIMEOUT')) {
      return 'The request timed out. Please check your internet connection and try again.';
    }

    if (raw.contains('NO_SPEECH')) {
      return 'No speech was detected. Please speak clearly and try again.';
    }

    if (raw.contains('TOO_SHORT')) {
      return 'The recording is too short. Please record for at least 3 seconds and try again.';
    }

    if (raw.contains('AUDIO_FILE_MISSING') || raw.contains('AUDIO_EMPTY')) {
      return 'We couldn\'t access the recording. Please record again and try once more.';
    }

    if (raw.contains('JSON_PARSE_ERROR')) {
      return 'We couldn\'t generate notes from this recording. Please try again.';
    }

    if (raw.contains('NETWORK_ERROR')) {
      return 'No internet connection. Please check your network and try again.';
    }

    if (raw.contains('SERVICE_DOWN')) {
      return 'The AI service is temporarily unavailable. Please try again later.';
    }

    return 'Something went wrong while generating your notes. Please try again.';
  }
  void _setStatus(NotesStatus s) {
    _status = s;
    notifyListeners();
  }
}