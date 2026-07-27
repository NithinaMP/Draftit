import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Single source of truth for onboarding + tooltip state, scoped per
/// signed-in Firebase account (via UID).
class OnboardingService extends ChangeNotifier {
  OnboardingService._internal();
  static final OnboardingService instance = OnboardingService._internal();

  static const _keyOnboardingDone = 'onboarding_done';

  static const String tooltipDashboard = 'tooltip_dashboard_mic';
  static const String tooltipExam      = 'tooltip_exam_lecture_select';
  static const String tooltipCareer    = 'tooltip_career_profile_banner';
  static const String tooltipJd        = 'tooltip_jd_paste_field';

  final Set<String> _seenTooltips = {};
  bool _onboardingDone = false;
  bool _isLoaded = false;
  String? _uid;

  bool get isLoaded => _isLoaded;
  bool get onboardingDone => _onboardingDone;

  String _scopedKey(String base) => '${base}_${_uid ?? "anon"}';

  /// Call this whenever a user signs in — pass their Firebase UID.
  Future<void> loadForUser(String uid) async {
    if (_uid == uid && _isLoaded) return; // already loaded for this account
    _isLoaded = false;
    _uid = uid;
    _seenTooltips.clear();
    _onboardingDone = false;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    _onboardingDone = prefs.getBool(_scopedKey(_keyOnboardingDone)) ?? false;
    for (final key in [
      tooltipDashboard,
      tooltipExam,
      tooltipCareer,
      tooltipJd,
    ]) {
      if (prefs.getBool(_scopedKey(key)) ?? false) _seenTooltips.add(key);
    }

    _isLoaded = true;
    notifyListeners();
  }

  /// Call this on sign-out.
  void clearForSignOut() {
    _uid = null;
    _isLoaded = false;
    _onboardingDone = false;
    _seenTooltips.clear();
    notifyListeners();
  }

  bool hasSeenTooltip(String key) => _seenTooltips.contains(key);

  Future<void> markTooltipSeen(String key) async {
    if (_seenTooltips.contains(key)) return;
    _seenTooltips.add(key);
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_scopedKey(key), true);
  }

  Future<void> markOnboardingDone() async {
    if (_onboardingDone) return;
    _onboardingDone = true;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_scopedKey(_keyOnboardingDone), true);
  }

  /// Testing/debug helper — resets state for the CURRENT account only.
  Future<void> resetAll() async {
    _seenTooltips.clear();
    _onboardingDone = false;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_scopedKey(_keyOnboardingDone));
    await prefs.remove(_scopedKey(tooltipDashboard));
    await prefs.remove(_scopedKey(tooltipExam));
    await prefs.remove(_scopedKey(tooltipCareer));
    await prefs.remove(_scopedKey(tooltipJd));
  }
}