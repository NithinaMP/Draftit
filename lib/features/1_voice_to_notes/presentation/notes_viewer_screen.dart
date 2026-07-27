import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import '../data/models/lecture_model.dart';
import '../data/repositories/lecture_repository.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';

class NotesViewerScreen extends StatefulWidget {
  final String lectureId;
  const NotesViewerScreen({super.key, required this.lectureId});

  @override
  State<NotesViewerScreen> createState() => _NotesViewerScreenState();
}

class _NotesViewerScreenState extends State<NotesViewerScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  final LectureRepository _repo = LectureRepository();

  LectureModel? _lecture;
  bool _isLoading = true;
  String? _error;
  bool _transcriptExpanded = false;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _loadLecture();
  }

  Future<void> _loadLecture() async {
    try {
      final lecture = await _repo.getLecture(widget.lectureId);
      if (mounted) {
        setState(() {
          _lecture = lecture;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Failed to load notes';
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return _buildLoading();
    if (_error != null) return _buildError();
    if (_lecture == null) return _buildError(msg: 'Lecture not found');

    final lecture = _lecture!;

    return Scaffold(
      backgroundColor: AppTheme.bgOf(context),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(lecture),
            _buildTabBar(),
            Expanded(
              child: TabBarView(
                controller: _tabCtrl,
                children: [
                  _buildOverviewTab(lecture),
                  _buildStudyNotesTab(lecture),
                  _buildSkillsTab(lecture),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(LectureModel lecture) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 16, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                icon: Icon(Icons.arrow_back_ios_new_rounded,
                    color: AppTheme.textPrimaryOf(context)),
                onPressed: () => Navigator.pop(context),
              ),
              const Spacer(),
              IconButton(
                icon: Icon(Icons.copy_rounded,
                    color: AppTheme.textSecondaryOf(context), size: 20),
                tooltip: 'Copy notes',
                onPressed: () => _copyNotes(lecture),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lecture.title,
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimaryOf(context),
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.calendar_today_outlined,
                        size: 13, color: AppTheme.textSecondaryOf(context)),
                    const SizedBox(width: 5),
                    Text(
                      DateFormat('MMMM d, yyyy').format(lecture.createdAt),
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    const SizedBox(width: 16),
                    const Icon(Icons.bolt_rounded,
                        size: 13, color: AppTheme.amber),
                    const SizedBox(width: 4),
                    Text(
                      '${lecture.extractedSkills.length} skills',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 12,
                        color: AppTheme.amber,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      height: 44,
      decoration: BoxDecoration(
        color: AppTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderOf(context)),
      ),
      child: TabBar(
        controller: _tabCtrl,
        indicator: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppTheme.accent, Color(0xFF9D40FF)],
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelColor: Colors.white,
        unselectedLabelColor: AppTheme.textSecondaryOf(context),
        labelStyle: GoogleFonts.spaceGrotesk(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        tabs: const [
          Tab(text: 'Overview'),
          Tab(text: 'Study Notes'),
          Tab(text: 'Skills'),
        ],
      ),
    );
  }

  // ─── Overview Tab — quick summary + key points ──────────────────────────
  Widget _buildOverviewTab(LectureModel lecture) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppTheme.accent.withOpacity(0.1),
                  const Color(0xFF9D40FF).withOpacity(0.08),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.accent.withOpacity(0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: AppTheme.accent.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.auto_awesome_rounded,
                          color: AppTheme.accentLight, size: 16),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'AI Summary',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.accentLight,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  lecture.summary,
                  style: GoogleFonts.dmSans(
                    fontSize: 15,
                    color: AppTheme.textPrimaryOf(context),
                    height: 1.65,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          const SectionHeader(title: 'Key Points'),
          const SizedBox(height: 14),
          ...List.generate(lecture.keyPoints.length, (i) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    margin: const EdgeInsets.only(top: 1),
                    decoration: BoxDecoration(
                      color: AppTheme.amber.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Center(
                      child: Text(
                        '${i + 1}',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.amber,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      lecture.keyPoints[i],
                      style: GoogleFonts.dmSans(
                        fontSize: 15,
                        color: AppTheme.textPrimaryOf(context),
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),

          if (lecture.detailedNotes.isNotEmpty) ...[
            const SizedBox(height: 24),
            GestureDetector(
              onTap: () => _tabCtrl.animateTo(1),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF00C9FF).withOpacity(0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: const Color(0xFF00C9FF).withOpacity(0.25)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.menu_book_rounded,
                        color: Color(0xFF00C9FF), size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Full exam-ready study notes available →',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF00C9FF),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 24),

          GestureDetector(
            onTap: () =>
                setState(() => _transcriptExpanded = !_transcriptExpanded),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surfaceOf(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderOf(context)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.text_snippet_outlined,
                          color: AppTheme.textSecondaryOf(context), size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'Raw Transcript',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textSecondaryOf(context),
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        _transcriptExpanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        color: AppTheme.textSecondaryOf(context),
                      ),
                    ],
                  ),
                  if (_transcriptExpanded) ...[
                    const SizedBox(height: 12),
                    Divider(color: AppTheme.borderOf(context)),
                    const SizedBox(height: 12),
                    Text(
                      lecture.rawTranscript,
                      style: GoogleFonts.dmSans(
                        fontSize: 14,
                        color: AppTheme.textSecondaryOf(context),
                        height: 1.6,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 40),
        ],
      ),
    );
  }

  // ─── Study Notes Tab — the deep, exam-ready content with math ───────────
  Widget _buildStudyNotesTab(LectureModel lecture) {
    if (lecture.detailedNotes.trim().isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.menu_book_outlined,
                  color: AppTheme.textSecondaryOf(context), size: 40),
              const SizedBox(height: 16),
              Text(
                'No detailed study notes for this lecture',
                textAlign: TextAlign.center,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimaryOf(context),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'This lecture was recorded before this feature was added.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: _DetailedNotesRenderer(text: lecture.detailedNotes),
    );
  }

  Widget _buildSkillsTab(LectureModel lecture) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.amber.withOpacity(0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.amber.withOpacity(0.2)),
            ),
            child: Row(
              children: [
                const Icon(Icons.bolt_rounded, color: AppTheme.amber, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${lecture.extractedSkills.length} skills identified from this lecture. These power your Career Architect profile.',
                    style: GoogleFonts.dmSans(
                      fontSize: 14,
                      color: AppTheme.textPrimaryOf(context),
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const SectionHeader(
            title: 'Extracted Skills',
            subtitle: 'Automatically detected from your lecture',
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 3.0,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            itemCount: lecture.extractedSkills.length,
            itemBuilder: (context, i) {
              return Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceOf(context),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.accent.withOpacity(0.3)),
                ),
                child: Text(
                  lecture.extractedSkills[i],
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.accentLight,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  void _copyNotes(LectureModel lecture) {
    final text = '''${lecture.title}

SUMMARY
${lecture.summary}

KEY POINTS
${lecture.keyPoints.map((p) => '• $p').join('\n')}

STUDY NOTES
${lecture.detailedNotes}

SKILLS
${lecture.extractedSkills.join(', ')}
''';
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Notes copied to clipboard'),
        backgroundColor: AppTheme.success,
      ),
    );
  }

  Widget _buildLoading() {
    return Scaffold(
      backgroundColor: AppTheme.bgOf(context),
      body: Center(
        child: CircularProgressIndicator(color: AppTheme.accent),
      ),
    );
  }

  Widget _buildError({String? msg}) {
    return Scaffold(
      backgroundColor: AppTheme.bgOf(context),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: AppTheme.error, size: 40),
            const SizedBox(height: 16),
            Text(msg ?? _error ?? 'Error',
                style: TextStyle(color: AppTheme.textSecondaryOf(context))),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Go Back'),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
//  Detailed Notes Renderer — parses ## headings, - bullets, and LaTeX math
//  ($inline$ / $$block$$) from the AI text. Any equation that fails to
//  parse falls back to plain monospace text instead of crashing the screen.
// ═══════════════════════════════════════════════════════════════════════════
class _DetailedNotesRenderer extends StatelessWidget {
  final String text;
  const _DetailedNotesRenderer({required this.text});

  @override
  Widget build(BuildContext context) {
    final lines = text.split('\n');
    final widgets = <Widget>[];

    for (final rawLine in lines) {
      final line = rawLine.trimRight();

      if (line.trim().isEmpty) {
        widgets.add(const SizedBox(height: 10));
        continue;
      }

      // ## Heading
      if (line.trim().startsWith('## ')) {
        final isTips = line.toLowerCase().contains('tips') ||
            line.toLowerCase().contains('trick');
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 8),
          child: Row(children: [
            if (isTips)
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: Text('💡', style: TextStyle(fontSize: 18)),
              ),
            Expanded(
              child: Text(
                line.replaceFirst(RegExp(r'^#+\s*'), ''),
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: isTips ? AppTheme.amber : AppTheme.accentLight,
                ),
              ),
            ),
          ]),
        ));
        continue;
      }

      // - bullet
      if (line.trim().startsWith('- ')) {
        final content = line.trim().substring(2);
        widgets.add(Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 8, right: 8),
                child: Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppTheme.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Expanded(child: _MixedMathText(content)),
            ],
          ),
        ));
        continue;
      }

      // $$ block equation on its own line
      final trimmed = line.trim();


      if (trimmed.startsWith(r'$$') && trimmed.endsWith(r'$$') && trimmed.length > 4) {
        final formula = trimmed.substring(2, trimmed.length - 2);
        widgets.add(Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(vertical: 10),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          decoration: BoxDecoration(
            color: AppTheme.surfaceOf(context),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.accent.withOpacity(0.25)),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: _SafeMath(formula, fontSize: 18),
          ),
        ));
        continue;
      }

      // Regular paragraph — may still contain inline $...$ math
      widgets.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _MixedMathText(line),
      ));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }
}

/// Renders a line of text that may contain inline $...$ math segments,
/// mixed with plain text, wrapped naturally.
class _MixedMathText extends StatelessWidget {
  final String line;
  const _MixedMathText(this.line);

  @override
  Widget build(BuildContext context) {
    final parts = <InlineSpan>[];
    final regex = RegExp(r'\$(.+?)\$');
    int last = 0;

    for (final match in regex.allMatches(line)) {
      if (match.start > last) {
        parts.add(TextSpan(
          text: line.substring(last, match.start),
          style: GoogleFonts.dmSans(
            fontSize: 15,
            color: AppTheme.textPrimaryOf(context),
            height: 1.6,
          ),
        ));
      }
      parts.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: _SafeMath(match.group(1) ?? '', fontSize: 15),
        ),
      ));
      last = match.end;
    }

    if (last < line.length) {
      parts.add(TextSpan(
        text: line.substring(last),
        style: GoogleFonts.dmSans(
          fontSize: 15,
          color: AppTheme.textPrimaryOf(context),
          height: 1.6,
        ),
      ));
    }

    if (parts.isEmpty) {
      parts.add(TextSpan(
        text: line,
        style: GoogleFonts.dmSans(
          fontSize: 15,
          color: AppTheme.textPrimaryOf(context),
          height: 1.6,
        ),
      ));
    }

    return RichText(text: TextSpan(children: parts));
  }
}

/// Wraps flutter_math_fork's Math.tex with a try-catch fallback.
/// If the AI produces malformed LaTeX, this shows plain text instead
/// of crashing the entire Notes Viewer screen.
class _SafeMath extends StatelessWidget {
  final String formula;
  final double fontSize;
  const _SafeMath(this.formula, {required this.fontSize});

  @override
  Widget build(BuildContext context) {
    try {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,

        child: Math.tex(
          formula,
          textStyle: TextStyle(
            fontSize: fontSize,
            color: AppTheme.textPrimaryOf(context),
          ),
          onErrorFallback: (err) => Text(
            formula,
            style: GoogleFonts.robotoMono(
              fontSize: fontSize - 1,
              color: AppTheme.textPrimaryOf(context),
            ),
          ),
        ),
      );
    } catch (_) {
      return Text(
        formula,
        style: GoogleFonts.robotoMono(
          fontSize: fontSize - 1,
          color: AppTheme.textPrimaryOf(context),
        ),
      );
    }
  }
}