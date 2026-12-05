import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../1_voice_to_notes/providers/lectures_provider.dart';
import '../../providers/master_profile_provider.dart';
import '../../../../core/services/skill_suggestion_service.dart';
import '../../../../core/theme/app_theme.dart';
import 'skill_suggestion_banner.dart';

/// Self-contained: rebuilds when lectures change, when the profile changes,
/// and when dismissed-skills change. Renders nothing when there is nothing
/// to suggest.
class SkillSuggestionSection extends StatelessWidget {
  const SkillSuggestionSection({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: SkillSuggestionService.instance,
      builder: (context, _) {
        return Consumer2<LecturesProvider, MasterProfileProvider>(
          builder: (context, lectures, profileProv, _) {
            // SAFETY: only suggest once the saved profile has really loaded.
            // If we added skills to a not-yet-loaded (blank) profile, the save
            // could overwrite the user's real profile in Hive.
            final profileReady = profileProv.status == ProfileStatus.done ||
                profileProv.status == ProfileStatus.saving ||
                profileProv.status == ProfileStatus.translating;

            if (!profileReady || lectures.isLoading) {
              return const SizedBox.shrink();
            }

            final suggestions =
            SkillSuggestionService.instance.computeSuggestions(
              lectureSkills: lectures.lectures.map((l) => l.extractedSkills),
              profileSkills: profileProv.profile.skills,
            );

            if (suggestions.isEmpty) return const SizedBox.shrink();

            return SkillSuggestionBanner(
              skills: suggestions,
              onAdd: () async {
                final messenger = ScaffoldMessenger.of(context);
                final count = suggestions.length;
                await profileProv.syncLectureSkills(suggestions);
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                        '$count skill${count > 1 ? "s" : ""} added to your profile'),
                    backgroundColor: AppTheme.success,
                  ),
                );
              },
              onDismiss: () =>
                  SkillSuggestionService.instance.dismiss(suggestions),
            );
          },
        );
      },
    );
  }
}