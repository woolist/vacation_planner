/// 자연어 계획에서 생성된 시각 기반 단위 활동(Activity).
///
/// 시드 온톨로지의 Activity 엔티티를 따른다. AC1 범위에서는 AI가 생성한
/// 시각 기반 스케줄을 표현하는 데 필요한 필드를 모두 포함한다.
/// 모든 Activity는 `startTime`/`endTime`(HH:mm, 24시간)을 필수로 가진다.
enum ActivityStatus { pending, completed, skipped }

enum Mood { veryBad, bad, neutral, good, veryGood }

enum SyncStatus { synced, pending, conflict }

class Activity {
  Activity({
    required this.id,
    required this.userId,
    required this.planId,
    required this.day,
    required this.startTime,
    required this.endTime,
    required this.title,
    required this.categoryLabel,
    this.status = ActivityStatus.pending,
    this.memo,
    this.mood,
    this.syncStatus = SyncStatus.pending,
    required this.createdAt,
    required this.updatedAt,
  }) {
    if (!_isValidHhmm(startTime)) {
      throw FormatException('start_time must be HH:mm (24h): "$startTime"');
    }
    if (!_isValidHhmm(endTime)) {
      throw FormatException('end_time must be HH:mm (24h): "$endTime"');
    }
    if (!_isValidYmd(day)) {
      throw FormatException('day must be YYYY-MM-DD: "$day"');
    }
  }

  final String id;
  final String userId;
  final String planId;

  /// 활동 날짜 (YYYY-MM-DD).
  final String day;

  /// 시작 시각 (HH:mm, 24시간) — 필수.
  final String startTime;

  /// 종료 시각 (HH:mm, 24시간) — 필수.
  final String endTime;

  final String title;
  final String categoryLabel;
  final ActivityStatus status;
  final String? memo;
  final Mood? mood;
  final SyncStatus syncStatus;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// 일부 필드만 바꾼 복사본을 만든다(불변 객체 갱신용).
  ///
  /// `memo`/`mood`를 명시적으로 비우려면 `clearMemo`/`clearMood`를 사용한다
  /// (null 전달은 "변경 없음"을 의미하므로 구분이 필요하다).
  Activity copyWith({
    String? day,
    String? startTime,
    String? endTime,
    String? title,
    String? categoryLabel,
    ActivityStatus? status,
    String? memo,
    bool clearMemo = false,
    Mood? mood,
    bool clearMood = false,
    SyncStatus? syncStatus,
    DateTime? updatedAt,
  }) {
    return Activity(
      id: id,
      userId: userId,
      planId: planId,
      day: day ?? this.day,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      title: title ?? this.title,
      categoryLabel: categoryLabel ?? this.categoryLabel,
      status: status ?? this.status,
      memo: clearMemo ? null : (memo ?? this.memo),
      mood: clearMood ? null : (mood ?? this.mood),
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// 시작 시각을 자정 기준 분(minute-of-day)으로 환산.
  int get startMinuteOfDay => _toMinuteOfDay(startTime);

  /// 종료 시각을 자정 기준 분(minute-of-day)으로 환산.
  int get endMinuteOfDay => _toMinuteOfDay(endTime);

  static bool _isValidHhmm(String value) {
    final match = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').firstMatch(value);
    return match != null;
  }

  static bool _isValidYmd(String value) {
    return RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value);
  }

  static int _toMinuteOfDay(String hhmm) {
    final parts = hhmm.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'plan_id': planId,
        'day': day,
        'start_time': startTime,
        'end_time': endTime,
        'title': title,
        'category_label': categoryLabel,
        'status': status.name,
        'memo': memo,
        'mood': mood?.name,
        'sync_status': syncStatus.name,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };
}
