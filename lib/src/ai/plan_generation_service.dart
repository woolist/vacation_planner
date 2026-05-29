import 'dart:convert';

import '../domain/activity.dart';
import '../domain/plan.dart';
import 'ai_provider.dart';

/// 계획 생성 결과 — Plan 1개와 그에 속한 Activity 목록.
class PlanGenerationResult {
  PlanGenerationResult({required this.plan, required this.activities});

  final Plan plan;
  final List<Activity> activities;
}

/// AI 응답이 시드 계약을 위반했을 때 던지는 예외.
class PlanGenerationException implements Exception {
  PlanGenerationException(this.message);
  final String message;
  @override
  String toString() => 'PlanGenerationException: $message';
}

/// 한국어 자연어 요청 → 시각 기반 Activity 목록 생성 서비스.
///
/// AC1 핵심:
///  - 사용자 지정 기간 [startDate, endDate] 의 모든 날짜를 빠짐없이 채운다.
///  - 모든 Activity 는 start_time/end_time(HH:mm) 을 가진다.
///  - 수면 구간(기본 23:00–07:00)에는 활동을 배치하지 않는다.
///  - 호출에 사용된 제공자를 Plan.aiProvider 에 기록한다.
class PlanGenerationService {
  PlanGenerationService({
    required this.idGenerator,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// 결정적 테스트를 위해 주입 가능한 ID 생성기. (실 구현에서는 UUID v4)
  final String Function() idGenerator;
  final DateTime Function() _clock;

  Future<PlanGenerationResult> generate(
    PlanGenerationRequest request,
    AIProvider provider,
  ) async {
    final startDate = _parseDate(request.startDate, 'start_date');
    final endDate = _parseDate(request.endDate, 'end_date');
    if (endDate.isBefore(startDate)) {
      throw PlanGenerationException(
          'end_date(${request.endDate}) must not precede start_date(${request.startDate})');
    }

    final raw = await provider.generatePlanSchedule(request);
    final Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(raw) as Map<String, dynamic>;
    } catch (e) {
      throw PlanGenerationException('AI response is not valid JSON object: $e');
    }

    final sleepStart = request.sleepStartTime ??
        (decoded['sleep_start_time'] as String?) ??
        '23:00';
    final sleepEnd = request.sleepEndTime ??
        (decoded['sleep_end_time'] as String?) ??
        '07:00';

    final now = _clock();
    final planId = idGenerator();
    final plan = Plan(
      id: planId,
      userId: request.userId,
      requestText: request.requestText,
      startDate: request.startDate,
      endDate: request.endDate,
      sleepStartTime: sleepStart,
      sleepEndTime: sleepEnd,
      aiProvider: provider.id,
      createdAt: now,
      updatedAt: now,
    );

    final rawActivities = decoded['activities'];
    if (rawActivities is! List || rawActivities.isEmpty) {
      throw PlanGenerationException('AI response contains no activities');
    }

    final sleepStartMin = _toMinuteOfDay(sleepStart);
    final sleepEndMin = _toMinuteOfDay(sleepEnd);

    final activities = <Activity>[];
    final coveredDays = <String>{};
    for (final entry in rawActivities) {
      if (entry is! Map) {
        throw PlanGenerationException('activity entry is not an object: $entry');
      }
      final day = entry['day'] as String?;
      final start = entry['start_time'] as String?;
      final end = entry['end_time'] as String?;
      final title = entry['title'] as String?;
      final category = entry['category_label'] as String?;
      if (day == null || start == null || end == null || title == null ||
          category == null) {
        throw PlanGenerationException(
            'activity missing required field(s): $entry');
      }

      final activity = Activity(
        id: idGenerator(),
        userId: request.userId,
        planId: planId,
        day: day,
        startTime: start,
        endTime: end,
        title: title,
        categoryLabel: category,
        createdAt: now,
        updatedAt: now,
      );

      // 시각 정합성: 시작 < 종료 (동일 일자 내 활동 가정).
      if (activity.endMinuteOfDay <= activity.startMinuteOfDay) {
        throw PlanGenerationException(
            'end_time must be after start_time for "$title" ($start-$end)');
      }

      // 수면 구간 배제.
      if (_overlapsSleep(activity.startMinuteOfDay, activity.endMinuteOfDay,
          sleepStartMin, sleepEndMin)) {
        throw PlanGenerationException(
            'activity "$title" ($start-$end) falls within sleep window '
            '($sleepStart-$sleepEnd)');
      }

      // 기간 경계 검증.
      final activityDate = _parseDate(day, 'activity.day');
      if (activityDate.isBefore(startDate) || activityDate.isAfter(endDate)) {
        throw PlanGenerationException(
            'activity day($day) is outside requested period '
            '(${request.startDate}..${request.endDate})');
      }

      activities.add(activity);
      coveredDays.add(day);
    }

    // 빠짐없이(완전성) 검증: 기간 내 모든 날짜가 최소 1개 활동을 가져야 한다.
    final missing = <String>[];
    for (var d = startDate;
        !d.isAfter(endDate);
        d = d.add(const Duration(days: 1))) {
      final key = _formatDate(d);
      if (!coveredDays.contains(key)) missing.add(key);
    }
    if (missing.isNotEmpty) {
      throw PlanGenerationException(
          'period not fully covered; missing days: ${missing.join(", ")}');
    }

    return PlanGenerationResult(plan: plan, activities: activities);
  }

  /// 활동 구간 [aStart,aEnd) 이 수면 구간과 겹치는지. 수면 구간은 자정을
  /// 넘어갈 수 있다(예: 23:00–07:00).
  static bool _overlapsSleep(
      int aStart, int aEnd, int sleepStart, int sleepEnd) {
    if (sleepStart == sleepEnd) return false; // 수면 구간 없음
    if (sleepStart < sleepEnd) {
      // 같은 날 안의 구간.
      return aStart < sleepEnd && aEnd > sleepStart;
    }
    // 자정을 넘는 구간: [sleepStart,1440) ∪ [0,sleepEnd)
    final overlapsLate = aEnd > sleepStart; // 23:00 이후
    final overlapsEarly = aStart < sleepEnd; // 07:00 이전
    return overlapsLate || overlapsEarly;
  }

  static int _toMinuteOfDay(String hhmm) {
    final m = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').firstMatch(hhmm);
    if (m == null) {
      throw PlanGenerationException('invalid HH:mm time: "$hhmm"');
    }
    return int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
  }

  static DateTime _parseDate(String ymd, String field) {
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(ymd)) {
      throw PlanGenerationException('$field must be YYYY-MM-DD: "$ymd"');
    }
    final parts = ymd.split('-').map(int.parse).toList();
    return DateTime(parts[0], parts[1], parts[2]);
  }

  static String _formatDate(DateTime d) {
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return '${d.year}-$mm-$dd';
  }
}
