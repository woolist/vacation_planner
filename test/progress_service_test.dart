import 'package:flutter_test/flutter_test.dart';
import 'package:selfcare_app/src/domain/activity.dart';
import 'package:selfcare_app/src/services/progress_service.dart';

/// 테스트용 Activity 생성 헬퍼.
Activity act(
  String day,
  String start,
  String title, {
  ActivityStatus status = ActivityStatus.pending,
  String category = '운동',
}) {
  final now = DateTime.utc(2026, 6, 1);
  // start+1시간을 종료로(간단히).
  final h = int.parse(start.split(':')[0]);
  final end = '${(h + 1).toString().padLeft(2, '0')}:${start.split(':')[1]}';
  return Activity(
    id: '$day-$start-$title',
    userId: 'u1',
    planId: 'p1',
    day: day,
    startTime: start,
    endTime: end,
    title: title,
    categoryLabel: category,
    status: status,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  const service = ProgressService();
  final asOf = DateTime(2026, 6, 10); // 기준일

  test('당일 달성률은 완료/전체로 계산된다', () {
    final acts = [
      act('2026-06-10', '08:00', 'a', status: ActivityStatus.completed),
      act('2026-06-10', '09:00', 'b', status: ActivityStatus.completed),
      act('2026-06-10', '10:00', 'c', status: ActivityStatus.pending),
      act('2026-06-10', '11:00', 'd', status: ActivityStatus.skipped),
    ];
    final p = service.compute(acts, userId: 'u1', asOf: asOf);
    expect(p.dailyPercent, 50); // 2/4
  });

  test('월간 달성률과 80% 목표 달성 여부', () {
    final acts = <Activity>[];
    // 최근 5일간 매일 2개, 모두 완료 → 100%
    for (var d = 6; d <= 10; d++) {
      final day = '2026-06-${d.toString().padLeft(2, '0')}';
      acts.add(act(day, '08:00', 'x', status: ActivityStatus.completed));
      acts.add(act(day, '09:00', 'y', status: ActivityStatus.completed));
    }
    final p = service.compute(acts, userId: 'u1', asOf: asOf);
    expect(p.monthlyPercent, 100);
    expect(p.meetsGoal, isTrue);
  });

  test('연속 미달성일은 달성한 날을 만나면 멈춘다', () {
    final acts = [
      // 6/10, 6/9: 미달성(0/1) → 연속 2일
      act('2026-06-10', '08:00', 'a', status: ActivityStatus.pending),
      act('2026-06-09', '08:00', 'b', status: ActivityStatus.skipped),
      // 6/8: 달성(1/1) → 연속 종료
      act('2026-06-08', '08:00', 'c', status: ActivityStatus.completed),
      // 6/7: 미달성이지만 6/8에서 이미 끊김
      act('2026-06-07', '08:00', 'd', status: ActivityStatus.pending),
    ];
    final p = service.compute(acts, userId: 'u1', asOf: asOf);
    expect(p.consecutiveFailDays, 2);
  });

  test('카테고리별 달성률 맵', () {
    final acts = [
      act('2026-06-10', '08:00', 'r1',
          status: ActivityStatus.completed, category: '운동'),
      act('2026-06-10', '09:00', 'r2',
          status: ActivityStatus.pending, category: '운동'),
      act('2026-06-10', '12:00', 'm1',
          status: ActivityStatus.completed, category: '식사'),
    ];
    final p = service.compute(acts, userId: 'u1', asOf: asOf);
    expect(p.categoryCompletionMap['운동'], 0.5); // 1/2
    expect(p.categoryCompletionMap['식사'], 1.0); // 1/1
  });

  test('활동이 없으면 0%', () {
    final p = service.compute([], userId: 'u1', asOf: asOf);
    expect(p.monthlyPercent, 0);
    expect(p.consecutiveFailDays, 0);
    expect(p.categoryCompletionMap, isEmpty);
  });
}
