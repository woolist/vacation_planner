import '../domain/plan.dart' show AiProviderId;

/// 계획 생성 요청. Phase 1에서 AI 호출은 '계획 생성' 1종으로 한정된다.
class PlanGenerationRequest {
  PlanGenerationRequest({
    required this.userId,
    required this.requestText,
    required this.startDate,
    required this.endDate,
    this.existingCategoryLabels = const [],
    this.sleepStartTime,
    this.sleepEndTime,
  });

  final String userId;

  /// 한국어 자연어 계획 요청 원문.
  final String requestText;

  /// 계획 기간 시작일 (YYYY-MM-DD).
  final String startDate;

  /// 계획 기간 종료일 (YYYY-MM-DD).
  final String endDate;

  /// UserCategoryRegistry 의 기존 라벨 목록. 시스템 프롬프트에 전달되어
  /// 의미상 동일한 활동에 대한 라벨 재사용을 강제한다.
  final List<String> existingCategoryLabels;

  /// 사용자가 명시적으로 지정한 취침/기상 시각(HH:mm). null 이면 AI 추출
  /// 또는 기본값(23:00–07:00)에 위임한다.
  final String? sleepStartTime;
  final String? sleepEndTime;
}

/// Phase 1 동안 모든 AI 호출을 격리하는 provider-agnostic 인터페이스.
///
/// OpenAI / Anthropic Claude / Google Gemini 구현이 이 추상 클래스 뒤에
/// 위치하여 기본 제공자를 자유롭게 교체할 수 있다.
abstract class AIProvider {
  /// 호출 당시 사용되는 제공자 식별자. Plan.aiProvider 에 기록된다.
  AiProviderId get id;

  /// 자연어 요청을 시각 기반 스케줄 JSON 문자열로 변환한다.
  ///
  /// 반환 JSON 스키마:
  /// {
  ///   "sleep_start_time": "23:00",
  ///   "sleep_end_time": "07:00",
  ///   "activities": [
  ///     {"day":"2026-06-01","start_time":"07:30","end_time":"08:00",
  ///      "title":"아침 스트레칭","category_label":"운동"}, ...
  ///   ]
  /// }
  Future<String> generatePlanSchedule(PlanGenerationRequest request);
}
