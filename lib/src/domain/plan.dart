import 'activity.dart' show SyncStatus;

/// 호출 당시 사용된 AI 제공자. Plan.aiProvider 에 항상 기록된다.
enum AiProviderId { openai, anthropic, google }

/// 사용자가 자연어로 요청한 단일 계획(자연어 요청 1건당 1개).
///
/// 시드 온톨로지의 Plan 엔티티를 따른다.
class Plan {
  Plan({
    required this.id,
    required this.userId,
    required this.requestText,
    required this.startDate,
    required this.endDate,
    this.sleepStartTime = '23:00',
    this.sleepEndTime = '07:00',
    required this.aiProvider,
    this.syncStatus = SyncStatus.pending,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String userId;

  /// 사용자가 입력한 자연어 계획 요청 원문.
  final String requestText;

  /// 계획 기간 시작일 (YYYY-MM-DD).
  final String startDate;

  /// 계획 기간 종료일 (YYYY-MM-DD).
  final String endDate;

  /// 추출 또는 기본값(23:00) 추론된 취침 시각 (HH:mm).
  final String sleepStartTime;

  /// 추출 또는 기본값(07:00) 추론된 기상 시각 (HH:mm).
  final String sleepEndTime;

  /// 호출 당시 사용된 AI 제공자 — 항상 기록.
  final AiProviderId aiProvider;

  final SyncStatus syncStatus;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'request_text': requestText,
        'start_date': startDate,
        'end_date': endDate,
        'sleep_start_time': sleepStartTime,
        'sleep_end_time': sleepEndTime,
        'ai_provider': aiProvider.name,
        'sync_status': syncStatus.name,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };
}
