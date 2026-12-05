import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../core/navigation/shell_tab_controller.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/services/skill_suggestion_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../2_study_buddy/providers/exam_predictor_provider.dart';
import '../../../2_study_buddy/providers/syllabus_provider.dart';
import '../../../3_career_builder/providers/master_profile_provider.dart';
import '../../providers/lectures_provider.dart';

enum InsightAction { openExamTab, openCareerTab, openSyllabus }

class InsightItem {
  final IconData icon;
  final Color color;
  final String text;
  final InsightAction action;

  const InsightItem({
    required this.icon,
    required this.color,
    required this.text,
    required this.action,
  });
}

/// Pure logic, no UI. Everything is computed locally from data the app
/// already has — no AI calls, no network.
class InsightsBuilder {
  static List<InsightItem> build({
    required LecturesProvider lectures,
    required ExamPredictorProvider exam,
    required MasterProfileProvider profile,
    required SyllabusProvider syllabus,
  }) {
    final items = <InsightItem>[];
    if (lectures.isLoading) return items;
    final all = lectures.lectures;

    // 1. Lectures that still have no exam questions.
    if (all.isNotEmpty && exam.coverageLoaded) {
      final missing = all.where((l) => !exam.hasQuestionsFor(l.id)).length;
      if (missing > 0) {
        items.add(InsightItem(
          icon: Icons.quiz_outlined,
          color: AppTheme.amber,
          text: missing == 1
              ? '1 lecture has no exam questions yet'
              : '$missing lectures have no exam questions yet',
          action: InsightAction.openExamTab,
        ));
      }
    }

    // 2. Skills found in notes but missing from the Master Profile.
    // Only once the saved profile has loaded (same safety rule as the banner).
    final profileReady = profile.status == ProfileStatus.done ||
        profile.status == ProfileStatus.saving ||
        profile.status == ProfileStatus.translating;
    if (all.isNotEmpty && profileReady) {
      final suggestions = SkillSuggestionService.instance.computeSuggestions(
        lectureSkills: all.map((l) => l.extractedSkills),
        profileSkills: profile.profile.skills,
      );
      if (suggestions.isNotEmpty) {
        items.add(InsightItem(
          icon: Icons.bolt_rounded,
          color: AppTheme.accentLight,
          text: suggestions.length == 1
              ? '1 skill from your notes can go on your resume'
              : '${suggestions.length} skills from your notes can go on your resume',
          action: InsightAction.openCareerTab,
        ));
      }
    }

    // 3. Syllabus coverage, only if a syllabus exists.
    if (syllabus.hasUnits) {
      final pct = (syllabus.overallProgress * 100).round();
      items.add(InsightItem(
        icon: Icons.map_outlined,
        color: AppTheme.success,
        text: '$pct% of your syllabus covered so far',
        action: InsightAction.openSyllabus,
      ));
    }

    return items.take(3).toList();
  }
}

class InsightsCard extends StatelessWidget {
  const InsightsCard({super.key});

  void _handle(BuildContext context, InsightAction action) {
    switch (action) {
      case InsightAction.openExamTab:
        ShellTabController.goTo(ShellTabController.examAi);
        break;
      case InsightAction.openCareerTab:
        ShellTabController.goTo(ShellTabController.career);
        break;
      case InsightAction.openSyllabus:
        Navigator.pushNamed(context, AppRouter.syllabus);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: SkillSuggestionService.instance,
      builder: (context, _) {
        return Consumer4<LecturesProvider, ExamPredictorProvider,
            MasterProfileProvider, SyllabusProvider>(
          builder: (context, lectures, exam, profile, syllabus, _) {
            // Make sure coverage is known even if the Exam AI tab hasn't
            // refreshed it yet. Guarded inside the provider.
            if (!lectures.isLoading) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                exam.refreshCoverage(lectures.lectures);
              });
            }

            final items = InsightsBuilder.build(
              lectures: lectures,
              exam: exam,
              profile: profile,
              syllabus: syllabus,
            );
            if (items.isEmpty) return const SizedBox.shrink();

            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceOf(context),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.borderOf(context)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.auto_awesome_rounded,
                            color: AppTheme.accentLight, size: 16),
                        const SizedBox(width: 8),
                        Text(
                          'Insights',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.accentLight,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ...items.map((item) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _handle(context, item.action),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: item.color.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(item.icon,
                                  size: 16, color: item.color),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                item.text,
                                style: GoogleFonts.dmSans(
                                  fontSize: 14,
                                  color: AppTheme.textPrimaryOf(context),
                                  height: 1.4,
                                ),
                              ),
                            ),
                            Icon(Icons.chevron_right_rounded,
                                size: 18,
                                color: AppTheme.textSecondaryOf(context)),
                          ],
                        ),
                      ),
                    )),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}