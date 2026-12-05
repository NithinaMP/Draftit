import 'package:flutter/material.dart';
import '../data/local/hive_exam_box.dart';
import '../data/models/exam_question_model.dart';
import '../data/models/answer_evaluation_model.dart';
import '../data/services/exam_ai_service.dart';
import '../data/services/answer_grader_service.dart';
import '../../1_voice_to_notes/data/models/lecture_model.dart';
import '../../1_voice_to_notes/providers/lectures_provider.dart';

enum ExamGenStatus { idle, generating, done, error }
enum GradingStatus { idle, grading, done, error }

class ExamPredictorProvider extends ChangeNotifier {
  final ExamAiService _examService = ExamAiService();
  final AnswerGraderService _graderService = AnswerGraderService();
  final HiveExamBox _examBox = HiveExamBox();

  // ── Generation state ───────────────────────────────────────────────────────
  ExamGenStatus _genStatus = ExamGenStatus.idle;
  List<ExamQuestion> _questions = [];
  String? _genError;

  // ── Grading state ──────────────────────────────────────────────────────────
  GradingStatus _gradingStatus = GradingStatus.idle;
  AnswerEvaluation? _lastEvaluation;
  String? _gradingError;

  // ── Mastery tracking ───────────────────────────────────────────────────────
  // Tracks cumulative scores per lecture for mastery check
  // key = lectureId, value = list of scores (0-100 each)
  final Map<String, List<int>> _lectureScores = {};

  LectureModel? _currentLecture;

  // ── Question coverage (which lectures already have generated questions) ───
  final Set<String> _lecturesWithQuestions = {};
  String _coverageSignature = '';
  bool _coverageLoaded = false;

  bool get coverageLoaded => _coverageLoaded;
  bool hasQuestionsFor(String lectureId) =>
      _lecturesWithQuestions.contains(lectureId);

  /// Checks local storage for which lectures already have questions.
  /// Cheap to call repeatedly: it only does work when the lecture list changes.
  Future<void> refreshCoverage(List<LectureModel> lectures) async {
    final signature = lectures.map((l) => l.id).join('|');
    if (signature.isEmpty || signature == _coverageSignature) return;
    _coverageSignature = signature;

    try {
      final ids = lectures.map((l) => l.id).toSet();
      final found = <String>{};
      for (final l in lectures) {
        final saved = await _examBox.getQuestionsForLecture(l.id);
        if (saved.isNotEmpty) found.add(l.id);
      }
      // A newer refresh (or a user change) started while we were reading.
      if (signature != _coverageSignature) return;

      final next = {..._lecturesWithQuestions.where(ids.contains), ...found};
      final changed = !_coverageLoaded ||
          next.length != _lecturesWithQuestions.length ||
          !next.containsAll(_lecturesWithQuestions);

      if (changed) {
        _lecturesWithQuestions
          ..clear()
          ..addAll(next);
        _coverageLoaded = true;
        notifyListeners();
      }
    } catch (_) {
      _coverageSignature = ''; // allow a retry next time
    }
  }

  // ── Getters ────────────────────────────────────────────────────────────────
  ExamGenStatus get genStatus => _genStatus;
  GradingStatus get gradingStatus => _gradingStatus;
  List<ExamQuestion> get questions => _questions;
  List<ExamQuestion> get twoMarkQuestions =>
      _questions.where((q) => q.marks == 2).toList();
  List<ExamQuestion> get fiveMarkQuestions =>
      _questions.where((q) => q.marks == 5).toList();
  List<ExamQuestion> get tenMarkQuestions =>
      _questions.where((q) => q.marks == 10).toList();
  String? get genError => _genError;
  AnswerEvaluation? get lastEvaluation => _lastEvaluation;
  String? get gradingError => _gradingError;
  LectureModel? get currentLecture => _currentLecture;
  bool get isGenerating => _genStatus == ExamGenStatus.generating;
  bool get isGrading => _gradingStatus == GradingStatus.grading;

  /// Load existing questions for a lecture from Hive
  Future<void> loadQuestionsForLecture(LectureModel lecture) async {
    _currentLecture = lecture;
    _genError = null;
    _genStatus = ExamGenStatus.idle;
    notifyListeners();

    final cached = await _examBox.getQuestionsForLecture(lecture.id);
    if (cached.isNotEmpty) {
      _lecturesWithQuestions.add(lecture.id);   // ← add

      _questions = cached;
      _genStatus = ExamGenStatus.done;
      notifyListeners();
    }
  }

  /// Generate fresh exam blueprint via Groq
  Future<void> generateBlueprint(LectureModel lecture) async {
    _currentLecture = lecture;
    _genError = null;
    _genStatus = ExamGenStatus.generating;
    notifyListeners();

    try {
      final questions = await _examService.generateExamBlueprint(
        lectureId: lecture.id,
        lectureTitle: lecture.title,
        transcript: lecture.rawTranscript,
        summary: lecture.summary,
      );

      await _examBox.saveQuestionsForLecture(lecture.id, questions);
      _questions = questions;
      if (questions.isNotEmpty) _lecturesWithQuestions.add(lecture.id);   // ← add

      _genStatus = ExamGenStatus.done;
      notifyListeners();
    } catch (e) {
      _genError = _friendlyError(e.toString());
      _genStatus = ExamGenStatus.error;
      notifyListeners();
    }
  }

  /// Grade a student's answer — and check mastery after grading
  Future<void> gradeAnswer({
    required ExamQuestion question,
    required String studentAnswer,
    required LecturesProvider lecturesProvider,
    required double syllabusProgress, // 0.0 to 1.0 from SyllabusProvider
  }) async {
    if (_currentLecture == null) return;

    _gradingError = null;
    _lastEvaluation = null;
    _gradingStatus = GradingStatus.grading;
    notifyListeners();

    try {
      final evaluation = await _graderService.gradeAnswer(
        question: question,
        studentAnswer: studentAnswer,
        lectureTranscript: _currentLecture!.rawTranscript,
        lectureSummary: _currentLecture!.summary,
      );

      _lastEvaluation = evaluation;
      _gradingStatus = GradingStatus.done;
      notifyListeners();

      // ── Mastery check ──────────────────────────────────────────────────────
      // Track this score against the current lecture
      final lectureId = _currentLecture!.id;
      _lectureScores.putIfAbsent(lectureId, () => []);
      _lectureScores[lectureId]!.add((evaluation.scorePercent * 100).toInt());

      // Calculate average score across all graded answers for this lecture
      final scores = _lectureScores[lectureId]!;
      final avgScore = scores.reduce((a, b) => a + b) / scores.length;

      // Mastery = average score ≥ 70% AND syllabus fully covered (100%)
      final examPassed = avgScore >= 70;
      final syllabusCovered = syllabusProgress >= 1.0;

      if (examPassed && syllabusCovered) {
        await lecturesProvider.markMastered(lectureId);
      }
    } catch (e) {
      _gradingError = _friendlyError(e.toString());
      _gradingStatus = GradingStatus.error;
      notifyListeners();
    }
  }

  void resetGrading() {
    _lastEvaluation = null;
    _gradingError = null;
    _gradingStatus = GradingStatus.idle;
    notifyListeners();
  }

  void clearForNewUser() {
    _genStatus = ExamGenStatus.idle;
    _gradingStatus = GradingStatus.idle;
    _questions = [];
    _genError = null;
    _gradingError = null;
    _lastEvaluation = null;
    _currentLecture = null;
    _lectureScores.clear();
    _lecturesWithQuestions.clear();
    _coverageSignature = '';
    _coverageLoaded = false;
    notifyListeners();
  }

  void resetAll() {
    _genStatus = ExamGenStatus.idle;
    _gradingStatus = GradingStatus.idle;
    _questions = [];
    _genError = null;
    _gradingError = null;
    _lastEvaluation = null;
    _currentLecture = null;
    _lectureScores.clear();
    _lecturesWithQuestions.clear();
    _coverageSignature = '';
    _coverageLoaded = false;
    notifyListeners();
  }

  String _friendlyError(String raw) {
    if (raw.contains('AUTH_ERROR')) {
      return 'Unable to connect to the AI service. Please try again later.';
    }

    if (raw.contains('RATE_LIMIT')) {
      return 'You have reached the request limit. Please wait a minute and try again.';
    }

    if (raw.contains('TIMEOUT')) {
      return 'The request took too long. Please check your connection and try again.';
    }

    if (raw.contains('NETWORK_ERROR')) {
      return 'No internet connection. Please check your network and try again.';
    }

    if (raw.contains('SERVICE_DOWN')) {
      return 'The AI service is temporarily unavailable. Please try again later.';
    }

    return 'Something went wrong while generating your notes. Please try again.';
  }
}