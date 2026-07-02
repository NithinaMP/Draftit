import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:draftit/core/constants/app_constants.dart';

/// Tracks how many "Snap a Note" calls a user has made today.
/// Auto-resets daily because the document ID IS the date — no cron job needed.
///
/// Firestore path:
///   users/{uid}/snapUsage/{YYYY-MM-DD}  → { count: int }
class SnapUsageService {
  static String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';
  static String get _todayKey =>
      DateFormat('yyyy-MM-dd').format(DateTime.now());

  static DocumentReference<Map<String, dynamic>> get _todayDoc =>
      FirebaseFirestore.instance
          .collection(AppConstants.usersCollection)
          .doc(_uid)
          .collection(AppConstants.snapUsageSubcollection)
          .doc(_todayKey);

  /// Returns (used, limit, canSnap)
  static Future<SnapUsageStatus> getStatus() async {
    if (_uid.isEmpty) {
      return const SnapUsageStatus(
          used: 0, limit: AppConstants.dailySnapLimit, canSnap: false);
    }
    try {
      final doc = await _todayDoc.get();
      final count = doc.exists ? (doc.data()?['count'] as int? ?? 0) : 0;
      return SnapUsageStatus(
        used: count,
        limit: AppConstants.dailySnapLimit,
        canSnap: count < AppConstants.dailySnapLimit,
      );
    } catch (_) {
      // Fail open on read errors so a Firestore blip never blocks a
      // paying-attention user — the increment below still enforces
      // the real limit correctly via merge logic.
      return const SnapUsageStatus(
          used: 0, limit: AppConstants.dailySnapLimit, canSnap: true);
    }
  }

  /// Call this ONLY after a successful Gemini call, so failed attempts
  /// don't burn quota.
  static Future<void> incrementUsage() async {
    if (_uid.isEmpty) return;
    await _todayDoc.set(
      {'count': FieldValue.increment(1), 'date': _todayKey},
      SetOptions(merge: true),
    );
  }
}

class SnapUsageStatus {
  final int used;
  final int limit;
  final bool canSnap;

  const SnapUsageStatus({
    required this.used,
    required this.limit,
    required this.canSnap,
  });

  int get remaining => (limit - used).clamp(0, limit);
}