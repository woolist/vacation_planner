import 'package:flutter/foundation.dart';

import '../domain/activity.dart';
import '../domain/plan.dart';

/// 앱의 단일 데이터 출처(in-memory). 오프라인에서 일정 조회·완료 체크·편집이
/// 모두 이 저장소만으로 동작한다(네트워크 불필요).
///
/// Phase 1 다음 단계에서 이 인터페이스 뒤에 로컬 DB(Drift/Hive 등)와 Firebase
/// 동기화 계층을 추가한다. UI는 [ChangeNotifier]만 바라보므로 저장 백엔드가
/// 바뀌어도 화면 코드는 영향받지 않는다.
class RoutineRepository extends ChangeNotifier {
  final List<Plan> _plans = [];
  final List<Activity> _activities = [];

  List<Plan> get plans => List.unmodifiable(_plans);
  List<Activity> get activities => List.unmodifiable(_activities);

  /// 계획 생성 결과(Plan + Activity 목록)를 통째로 저장한다.
  void addPlanWithActivities(Plan plan, List<Activity> activities) {
    _plans.add(plan);
    _activities.addAll(activities);
    notifyListeners();
  }

  /// 특정 날짜(YYYY-MM-DD)의 활동을 시각순으로 반환.
  List<Activity> activitiesForDay(String day) {
    final list = _activities.where((a) => a.day == day).toList()
      ..sort((a, b) => a.startMinuteOfDay.compareTo(b.startMinuteOfDay));
    return list;
  }

  /// 활동이 존재하는 모든 날짜(오름차순).
  List<String> get scheduledDays {
    final days = _activities.map((a) => a.day).toSet().toList()..sort();
    return days;
  }

  /// 기존 활동을 교체(완료 체크/메모/기분/시각 편집 등에 사용).
  void updateActivity(Activity updated) {
    final i = _activities.indexWhere((a) => a.id == updated.id);
    if (i == -1) return;
    _activities[i] = updated;
    notifyListeners();
  }

  /// 활동 추가(수동 일정 편집).
  void addActivity(Activity activity) {
    _activities.add(activity);
    notifyListeners();
  }

  /// 활동 삭제(수동 일정 편집).
  void removeActivity(String activityId) {
    _activities.removeWhere((a) => a.id == activityId);
    notifyListeners();
  }

  /// 지금까지 등장한 카테고리 라벨 집합(라벨 재사용 강제 경로에 전달).
  List<String> get knownCategoryLabels {
    final set = <String>{};
    for (final a in _activities) {
      set.add(a.categoryLabel);
    }
    return set.toList()..sort();
  }
}
