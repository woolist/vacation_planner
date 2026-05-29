import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../ai/ai_provider.dart';
import '../ai/plan_generation_service.dart';
import '../data/routine_repository.dart';
import '../domain/activity.dart';

/// 계획 생성 요청의 진행 상태.
enum GenerationStatus { idle, loading, success, error }

/// 화면과 도메인 서비스/저장소를 잇는 컨트롤러.
///
/// UI는 이 [ChangeNotifier] 하나만 구독하면 계획 생성·일정 조회·체크인·편집을
/// 모두 수행할 수 있다.
class AppController extends ChangeNotifier {
  AppController({
    required this.repository,
    required AIProvider aiProvider,
    PlanGenerationService? service,
    String? userId,
    Uuid? uuid,
  })  : _aiProvider = aiProvider,
        _uuid = uuid ?? const Uuid(),
        userId = userId ?? 'anon-local' {
    _service = service ??
        PlanGenerationService(idGenerator: () => _uuid.v4());
  }

  final RoutineRepository repository;
  final AIProvider _aiProvider;
  final Uuid _uuid;
  final String userId;
  late final PlanGenerationService _service;

  GenerationStatus status = GenerationStatus.idle;
  String? errorMessage;

  /// 자연어 요청 + 기간으로 계획을 생성하여 저장소에 반영한다.
  Future<bool> generatePlan({
    required String requestText,
    required String startDate,
    required String endDate,
    String? sleepStartTime,
    String? sleepEndTime,
  }) async {
    status = GenerationStatus.loading;
    errorMessage = null;
    notifyListeners();

    try {
      final result = await _service.generate(
        PlanGenerationRequest(
          userId: userId,
          requestText: requestText,
          startDate: startDate,
          endDate: endDate,
          existingCategoryLabels: repository.knownCategoryLabels,
          sleepStartTime: sleepStartTime,
          sleepEndTime: sleepEndTime,
        ),
        _aiProvider,
      );
      repository.addPlanWithActivities(result.plan, result.activities);
      status = GenerationStatus.success;
      notifyListeners();
      return true;
    } catch (e) {
      status = GenerationStatus.error;
      errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  // ── 체크인 ─────────────────────────────────────────────────────────────

  /// 완료 체크 + 선택적 메모/기분 입력.
  void checkIn(
    Activity activity, {
    required ActivityStatus status,
    String? memo,
    Mood? mood,
  }) {
    repository.updateActivity(
      activity.copyWith(
        status: status,
        memo: memo,
        mood: mood,
        syncStatus: SyncStatus.pending,
        updatedAt: DateTime.now(),
      ),
    );
  }

  // ── 수동 편집 ──────────────────────────────────────────────────────────

  /// 빈 활동 1개를 해당 날짜에 추가하고 반환(편집 시트의 신규 생성 경로).
  Activity createBlankActivity(String day) {
    final now = DateTime.now();
    final activity = Activity(
      id: _uuid.v4(),
      userId: userId,
      planId: 'manual',
      day: day,
      startTime: '09:00',
      endTime: '10:00',
      title: '새 활동',
      categoryLabel: '기타',
      createdAt: now,
      updatedAt: now,
    );
    repository.addActivity(activity);
    return activity;
  }

  void saveEditedActivity(Activity updated) {
    repository.updateActivity(
      updated.copyWith(syncStatus: SyncStatus.pending, updatedAt: DateTime.now()),
    );
  }

  void deleteActivity(String id) => repository.removeActivity(id);
}
