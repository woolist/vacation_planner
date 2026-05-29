import 'activity.dart' show SyncStatus;

/// 사용자별 달성률 집계 지표(시드 온톨로지의 UserProgress 엔티티).
///
/// Activity로부터 동적으로 계산된다. 체크인 시 잠정값(is_provisional=true)으로
/// 즉시 갱신되고, 매일 00:01 전체 재계산이 권위값(false)으로 덮어쓴다.
/// (현재는 화면 진입 시마다 재계산하므로 항상 권위값으로 취급한다.)
class UserProgress {
  const UserProgress({
    required this.userId,
    required this.asOfDate,
    required this.dailyCompletionRate,
    required this.weeklyCompletionRate,
    required this.monthlyCompletionRate,
    required this.consecutiveFailDays,
    required this.categoryCompletionMap,
    this.isProvisional = false,
    required this.lastRecomputedAt,
    this.syncStatus = SyncStatus.pending,
  });

  final String userId;

  /// 집계 기준일 (YYYY-MM-DD).
  final String asOfDate;

  /// 당일 달성률 (0.0~1.0).
  final double dailyCompletionRate;

  /// 직전 7일 이동 달성률 (0.0~1.0).
  final double weeklyCompletionRate;

  /// 직전 30일 이동 달성률 (0.0~1.0, 목표 ≥0.8).
  final double monthlyCompletionRate;

  /// 연속 미달성 일수(일 달성률 < 0.5 기준).
  final int consecutiveFailDays;

  /// 카테고리 라벨 → 30일 달성률(0.0~1.0).
  final Map<String, double> categoryCompletionMap;

  final bool isProvisional;
  final DateTime lastRecomputedAt;
  final SyncStatus syncStatus;

  /// 월간 달성률을 0–100 정수 퍼센트로.
  int get monthlyPercent => (monthlyCompletionRate * 100).round();
  int get weeklyPercent => (weeklyCompletionRate * 100).round();
  int get dailyPercent => (dailyCompletionRate * 100).round();

  /// 개인 성공 기준(월 80%) 달성 여부.
  bool get meetsGoal => monthlyCompletionRate >= 0.8;
}
