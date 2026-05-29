import '../domain/activity.dart';
import '../domain/user_progress.dart';

/// Activity 목록으로부터 [UserProgress] 집계 지표를 계산하는 순수 서비스.
///
/// 모든 계산은 주입된 [asOf] 날짜를 기준으로 하며 부수효과가 없어 결정적으로
/// 테스트할 수 있다.
class ProgressService {
  const ProgressService();

  /// 완료로 인정하는 상태(건너뜀·예정은 미완료).
  static bool _isDone(Activity a) => a.status == ActivityStatus.completed;

  UserProgress compute(
    List<Activity> activities, {
    required String userId,
    required DateTime asOf,
  }) {
    final asOfDay = _fmt(asOf);

    return UserProgress(
      userId: userId,
      asOfDate: asOfDay,
      dailyCompletionRate: _rateForDays(activities, asOf, 1),
      weeklyCompletionRate: _rateForDays(activities, asOf, 7),
      monthlyCompletionRate: _rateForDays(activities, asOf, 30),
      consecutiveFailDays: _consecutiveFailDays(activities, asOf),
      categoryCompletionMap: _categoryMap(activities, asOf, 30),
      lastRecomputedAt: asOf,
    );
  }

  /// asOf 기준 직전 [windowDays]일(asOf 포함)의 완료/전체 비율.
  /// 해당 구간에 활동이 없으면 0.0.
  double _rateForDays(List<Activity> activities, DateTime asOf, int windowDays) {
    final from = _dateOnly(asOf).subtract(Duration(days: windowDays - 1));
    final to = _dateOnly(asOf);
    var total = 0;
    var done = 0;
    for (final a in activities) {
      final d = _parse(a.day);
      if (d.isBefore(from) || d.isAfter(to)) continue;
      total++;
      if (_isDone(a)) done++;
    }
    if (total == 0) return 0.0;
    return done / total;
  }

  /// asOf부터 과거로, "활동이 있는 날" 중 일 달성률 < 0.5 가 연속된 일수.
  /// 첫 번째로 달성률 ≥ 0.5 인 날을 만나면 멈춘다. 활동이 없는 날은 건너뛴다.
  int _consecutiveFailDays(List<Activity> activities, DateTime asOf) {
    final byDay = <String, List<Activity>>{};
    for (final a in activities) {
      byDay.putIfAbsent(a.day, () => []).add(a);
    }
    var count = 0;
    var cursor = _dateOnly(asOf);
    // 안전 상한: 최대 365일 과거까지만 검사.
    for (var i = 0; i < 365; i++) {
      final key = _fmt(cursor);
      final dayActs = byDay[key];
      if (dayActs != null && dayActs.isNotEmpty) {
        final done = dayActs.where(_isDone).length;
        final rate = done / dayActs.length;
        if (rate < 0.5) {
          count++;
        } else {
          break; // 달성한 날을 만나면 연속 종료.
        }
      }
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return count;
  }

  /// asOf 기준 직전 [windowDays]일의 카테고리별 완료/전체 비율.
  Map<String, double> _categoryMap(
      List<Activity> activities, DateTime asOf, int windowDays) {
    final from = _dateOnly(asOf).subtract(Duration(days: windowDays - 1));
    final to = _dateOnly(asOf);
    final total = <String, int>{};
    final done = <String, int>{};
    for (final a in activities) {
      final d = _parse(a.day);
      if (d.isBefore(from) || d.isAfter(to)) continue;
      total[a.categoryLabel] = (total[a.categoryLabel] ?? 0) + 1;
      if (_isDone(a)) {
        done[a.categoryLabel] = (done[a.categoryLabel] ?? 0) + 1;
      }
    }
    final out = <String, double>{};
    for (final entry in total.entries) {
      out[entry.key] = (done[entry.key] ?? 0) / entry.value;
    }
    return out;
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime _parse(String ymd) {
    final p = ymd.split('-').map(int.parse).toList();
    return DateTime(p[0], p[1], p[2]);
  }

  static String _fmt(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
