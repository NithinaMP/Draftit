import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:draftit/core/theme/app_theme.dart';
import 'package:draftit/core/widgets/app_widgets.dart';
import 'package:draftit/features/1_voice_to_notes/data/models/lecture_model.dart';
import 'package:draftit/features/1_voice_to_notes/data/repositories/lecture_repository.dart';
import 'package:draftit/features/4_snap_notes/data/models/snap_note_model.dart';
import 'package:draftit/features/4_snap_notes/data/services/snap_note_service.dart';
import 'package:draftit/features/4_snap_notes/data/services/snap_usage_service.dart';

enum _SnapStage { pickSource, processing, result, error }

class SnapNoteScreen extends StatefulWidget {
  const SnapNoteScreen({super.key});

  @override
  State<SnapNoteScreen> createState() => _SnapNoteScreenState();
}

class _SnapNoteScreenState extends State<SnapNoteScreen> {
  final _lectureRepo = LectureRepository();

  _SnapStage _stage = _SnapStage.pickSource;
  File? _imageFile;
  SnapNoteResult? _result;
  String? _errorMessage;
  SnapUsageStatus? _usage;
  bool _saving = false;
  bool _isPickingImage = false; // prevents double-tap race condition


  @override
  void initState() {
    super.initState();
    _loadUsage();
  }

  Future<void> _loadUsage() async {
    final status = await SnapUsageService.getStatus();
    if (mounted) setState(() => _usage = status);
  }



  // Future<void> _pickImage(ImageSource source) async {
  //   final status = await SnapUsageService.getStatus();
  //   if (!status.canSnap) {
  //     if (mounted) setState(() => _usage = status);
  //     return;
  //   }
  //
  //   final picker = ImagePicker();
  //   final picked = await picker.pickImage(source: source, imageQuality: 90);
  //   if (picked == null) return;
  //
  //   setState(() {
  //     _imageFile = File(picked.path);
  //     _stage = _SnapStage.processing;
  //   });
  //
  //   await _processImage();
  // }
  Future<void> _pickImage(ImageSource source) async {
    if (_isPickingImage) return; // prevent double taps
    _isPickingImage = true;

    try {
      final status = await SnapUsageService.getStatus();

      if (!status.canSnap) {
        if (mounted) setState(() => _usage = status);
        return;
      }

      final picker = ImagePicker();

      final picked = await picker.pickImage(
        source: source,
        imageQuality: 90,
      );

      if (picked == null) return;

      setState(() {
        _imageFile = File(picked.path);
        _stage = _SnapStage.processing;
      });

      await _processImage();
    } finally {
      _isPickingImage = false;
    }
  }

  Future<void> _processImage() async {
    if (_imageFile == null) return;
    try {
      final result = await SnapNoteService.transcribeImage(_imageFile!);
      await SnapUsageService.incrementUsage();
      await _loadUsage();
      if (!mounted) return;
      setState(() {
        _result = result;
        _stage = _SnapStage.result;
      });
    } on SnapNoteException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _stage = _SnapStage.error;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Something went wrong. Please try again.';
        _stage = _SnapStage.error;
      });
    }
  }

  void _retry() {
    setState(() {
      _imageFile = null;
      _result = null;
      _errorMessage = null;
      _stage = _SnapStage.pickSource;
    });
  }

  Future<void> _saveAsLecture() async {
    if (_result == null || _saving) return;
    setState(() => _saving = true);

    // Generate a Firestore-style auto ID — matches the pattern your
    // LecturesProvider/Firestore stream already expects for documents.
    final newId = FirebaseFirestore.instance.collection('_').doc().id;

    final lecture = LectureModel(
      id: newId,
      title: _result!.title,
      rawTranscript: _result!.fullBodyText,
      summary: _result!.summary,
      keyPoints: _result!.asKeyPoints,
      extractedSkills: _result!.extractedSkills,
      createdAt: DateTime.now(),
    );

    try {
      // Direct repository write — matches how saveLecture() is used
      // elsewhere in the app (e.g. markMastered in LecturesProvider).
      // LecturesProvider's Firestore stream picks this up automatically.
      await _lectureRepo.saveLecture(lecture);
      if (!mounted) return;
      Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not save note. Please try again.'),
        backgroundColor: AppTheme.error,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgOf(context),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context),
            Expanded(child: _buildBody(context)),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 16, 20, 0),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded,
                color: AppTheme.textPrimaryOf(context)),
            onPressed: () => Navigator.pop(context),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Snap a Note',
                    style: Theme.of(context).textTheme.titleLarge),
                Text('Turn handwritten pages into clean notes',
                    style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    switch (_stage) {
      case _SnapStage.pickSource:
        return _buildPickSource(context);
      case _SnapStage.processing:
        return _buildProcessing(context);
      case _SnapStage.result:
        return _buildResult(context);
      case _SnapStage.error:
        return _buildError(context);
    }
  }

  Widget _buildPickSource(BuildContext context) {
    final usage = _usage;
    final limitReached = usage != null && !usage.canSnap;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF00C9FF), Color(0xFF92FE9D)],
              ),
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF00C9FF).withOpacity(0.35),
                  blurRadius: 30,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: const Icon(Icons.document_scanner_rounded,
                color: Colors.white, size: 44),
          ),
          const SizedBox(height: 28),
          Text(
            'Snap your notebook page',
            style: GoogleFonts.playfairDisplay(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimaryOf(context),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'AI will read your handwriting and turn it into clean, structured study notes — automatically.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 32),
          if (usage != null) _buildUsageBadge(context, usage),
          const SizedBox(height: 24),
          if (limitReached)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.amber.withOpacity(0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.amber.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.nightlight_round,
                      color: AppTheme.amber, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Daily limit reached. Resets at midnight 🌙',
                      style: GoogleFonts.dmSans(
                          fontSize: 13,
                          color: AppTheme.textSecondaryOf(context)),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            SizedBox(
              width: double.infinity,
              child: GradientButton(
                label: 'Take a Photo',
                icon: Icons.camera_alt_rounded,
                onPressed: () => _pickImage(ImageSource.camera),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _pickImage(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined, size: 18),
                label: const Text('Choose from Gallery'),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: AppTheme.borderOf(context)),
                  foregroundColor: AppTheme.textPrimaryOf(context),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildUsageBadge(BuildContext context, SnapUsageStatus usage) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: AppTheme.borderOf(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.bolt_rounded,
              size: 14,
              color: usage.remaining > 2 ? AppTheme.success : AppTheme.amber),
          const SizedBox(width: 6),
          Text(
            '${usage.remaining} of ${usage.limit} snaps left today',
            style: GoogleFonts.spaceGrotesk(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondaryOf(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProcessing(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_imageFile != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child:
                Image.file(_imageFile!, height: 160, fit: BoxFit.cover),
              ),
            const SizedBox(height: 28),
            const SizedBox(
              width: 56,
              height: 56,
              child: CircularProgressIndicator(
                color: Color(0xFF00C9FF),
                strokeWidth: 3,
              ),
            ),
            const SizedBox(height: 28),
            Text(
              'Reading Your Notes',
              style: GoogleFonts.playfairDisplay(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimaryOf(context),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'AI is transcribing your handwriting and\norganizing it into structured notes...',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResult(BuildContext context) {
    final r = _result!;
    final confidencePct = (r.confidence * 100).round();
    final confColor = r.confidence >= 0.85
        ? AppTheme.success
        : r.confidence >= 0.6
        ? AppTheme.amber
        : AppTheme.error;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: confColor.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: confColor.withOpacity(0.25)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.auto_awesome_rounded,
                          color: confColor, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'AI read this with $confidencePct% confidence',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: confColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(r.title, style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppTheme.accent.withOpacity(0.1),
                        AppTheme.accent.withOpacity(0.03),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border:
                    Border.all(color: AppTheme.accent.withOpacity(0.25)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.accent.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.auto_awesome_rounded,
                              color: AppTheme.accentLight, size: 16),
                        ),
                        const SizedBox(width: 10),
                        Text('AI Summary',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.accentLight,
                            )),
                      ]),
                      const SizedBox(height: 12),
                      Text(
                        r.summary,
                        style: GoogleFonts.dmSans(
                          fontSize: 14,
                          height: 1.6,
                          color: AppTheme.textPrimaryOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                if (r.sections.isNotEmpty) ...[
                  Text('Structured Notes',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  ...r.sections.map((s) => Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceOf(context),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.borderOf(context)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.heading,
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimaryOf(context),
                            )),
                        const SizedBox(height: 8),
                        Text(s.content,
                            style: GoogleFonts.dmSans(
                              fontSize: 13,
                              height: 1.6,
                              color: AppTheme.textSecondaryOf(context),
                            )),
                      ],
                    ),
                  )),
                  const SizedBox(height: 8),
                ],
                if (r.keyTerms.isNotEmpty) ...[
                  Text('Key Terms',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children:
                    r.keyTerms.map((t) => SkillChip(label: t)).toList(),
                  ),
                  const SizedBox(height: 20),
                ],
                if (r.extractedSkills.isNotEmpty) ...[
                  Text('Extracted Skills',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: r.extractedSkills
                        .map((s) => SkillChip(label: s, highlighted: true))
                        .toList(),
                  ),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            children: [
              SizedBox(
                width: double.infinity,
                child: GradientButton(
                  label: _saving ? 'Saving...' : 'Save as Lecture',
                  icon: Icons.bookmark_added_rounded,
                  isLoading: _saving,
                  onPressed: _saving ? null : _saveAsLecture,
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: _saving ? null : _retry,
                child: Text('Snap Another',
                    style: GoogleFonts.dmSans(
                        fontSize: 13,
                        color: AppTheme.textSecondaryOf(context))),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildError(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.error.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.error_outline_rounded,
                  color: AppTheme.error, size: 40),
            ),
            const SizedBox(height: 24),
            Text(
              'Couldn\'t Read That',
              style: GoogleFonts.playfairDisplay(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimaryOf(context),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _errorMessage ?? 'Something went wrong. Please try again.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              child: GradientButton(
                label: 'Try Again',
                icon: Icons.refresh_rounded,
                onPressed: _retry,
              ),
            ),
          ],
        ),
      ),
    );
  }
}