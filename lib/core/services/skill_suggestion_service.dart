import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Computes "skills found in your notes that aren't in your Master Profile
/// yet" and remembers which suggestions the user dismissed, per account.
class SkillSuggestionService extends ChangeNotifier {
  SkillSuggestionService._();
  static final SkillSuggestionService instance = SkillSuggestionService._();

  static const _keyBase = 'dismissed_skills';

  final Set<String> _dismissed = {}; // normalized (trimmed, lowercase)
  String? _uid;
  bool _isLoaded = false;

  bool get isLoaded => _isLoaded;

  String get _key => '${_keyBase}_${_uid ?? "anon"}';

  static String normalize(String s) => s.trim().toLowerCase();

  /// Call when a user signs in.
  Future<void> loadForUser(String uid) async {
    if (_uid == uid && _isLoaded) return;
    _uid = uid;
    _isLoaded = false;
    _dismissed.clear();
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    if (_uid != uid) return; // user changed while we were loading

    _dismissed.addAll(prefs.getStringList(_key) ?? const <String>[]);
    _isLoaded = true;
    notifyListeners();
  }

  /// Call when the user signs out.
  void clearForSignOut() {
    _uid = null;
    _isLoaded = false;
    _dismissed.clear();
    notifyListeners();
  }

  /// [lectureSkills]: one skills list per lecture.
  /// [profileSkills]: skills already in the Master Profile.
  /// Returns display-cased, de-duplicated suggestions.
  List<String> computeSuggestions({
    required Iterable<List<String>> lectureSkills,
    required List<String> profileSkills,
  }) {
    if (!_isLoaded) return const [];

    final have = profileSkills.map(normalize).toSet();
    final seen = <String>{};
    final result = <String>[];

    for (final list in lectureSkills) {
      for (final raw in list) {
        final display = raw.trim();
        if (display.isEmpty) continue;
        final n = normalize(display);
        if (have.contains(n) || _dismissed.contains(n)) continue;
        if (!seen.add(n)) continue; // already suggested from another lecture
        result.add(display);
      }
    }
    return result;
  }

  /// "Not now" — hides these skills permanently for this account.
  Future<void> dismiss(List<String> skills) async {
    if (_uid == null || skills.isEmpty) return;
    _dismissed.addAll(skills.map(normalize));
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, _dismissed.toList());
  }
}