import 'dart:convert';

import 'package:selfcare_app/src/ai/ai_provider.dart';
import 'package:selfcare_app/src/ai/plan_generation_service.dart';
import 'package:selfcare_app/src/domain/plan.dart';
import 'package:flutter_test/flutter_test.dart';

/// 네트워크 없이 결정적으로 동작하는 가짜 AI 제공자.
class FakeAIProvider implements AIProvider {
  FakeAIProvider(this._response, {this.id = AiProviderId.openai});

  final String _response;
  @override
  final AiProviderId id;

  PlanGenerationRequest? lastRequest;

  @override
  Future<String> generatePlanSchedule(PlanGenerationRequest request) async {
    lastRequest = request;
    return _response;
  }
}

/// 결정적 ID 생성기.
String Function() seqIds() {
  var n = 0;
  return () => 'id-${n++}';
}

String scheduleJson(List<Map<String, String>> activities,
    {String sleepStart = '23:00', String sleepEnd = '07:00'}) {
  return jsonEncode({
    'sleep_start_time': sleepStart,
    'sleep_end_time': sleepEnd,
    'activities': activities,
  });
}

void main() {
  final fixedClock = DateTime.utc(2026, 5, 29, 9, 0, 0);

  group('PlanGenerationService.generate', () {
    test('한국어 요청을 기간 내 모든 날짜를 덮는 시각 기반 Activity 목록으로 변환한다', () async {
      // 2026-06-01 ~ 2026-06-03, 3일 모두 활동을 가진다.
      final provider = FakeAIProvider(scheduleJson([
        {
          'day': '2026-06-01',
          'start_time': '07:30',
          'end_time': '08:00',
          'title': '아침 스트레칭',
          'category_label': '운동',
        },
        {
          'day': '2026-06-02',
          'start_time': '09:00',
          'end_time': '10:00',
          'title': '독서',
          'category_label': '자기계발',
        },
        {
          'day': '2026-06-03',
          'start_time': '18:00',
          'end_time': '18:30',
          'title': '산책',
          'category_label': '운동',
        },
      ]));
      final service = PlanGenerationService(
        idGenerator: seqIds(),
        clock: () => fixedClock,
      );

      final result = await service.generate(
        PlanGenerationRequest(
          userId: 'anon-1',
          requestText: '6월 1일부터 3일까지 매일 가벼운 운동과 독서 루틴을 짜줘',
          startDate: '2026-06-01',
          endDate: '2026-06-03',
        ),
        provider,
      );

      // 모든 활동이 start_time/end_time(HH:mm)을 가진다.
      expect(result.activities, hasLength(3));
      for (final a in result.activities) {
        expect(RegExp(r'^\d{2}:\d{2}$').hasMatch(a.startTime), isTrue);
        expect(RegExp(r'^\d{2}:\d{2}$').hasMatch(a.endTime), isTrue);
        expect(a.endMinuteOfDay, greaterThan(a.startMinuteOfDay));
        expect(a.planId, result.plan.id);
        expect(a.userId, 'anon-1');
      }

      // 기간 내 모든 날짜를 빠짐없이 덮는다.
      final days = result.activities.map((a) => a.day).toSet();
      expect(days, {'2026-06-01', '2026-06-02', '2026-06-03'});

      // 호출에 사용된 제공자를 Plan.aiProvider 에 기록한다.
      expect(result.plan.aiProvider, AiProviderId.openai);
      expect(result.plan.startDate, '2026-06-01');
      expect(result.plan.endDate, '2026-06-03');
    });

    test('기존 카테고리 라벨이 제공자 요청에 전달된다(라벨 재사용 강제 경로)', () async {
      final provider = FakeAIProvider(scheduleJson([
        {
          'day': '2026-06-01',
          'start_time': '07:30',
          'end_time': '08:00',
          'title': '요가',
          'category_label': '운동',
        },
      ]));
      final service = PlanGenerationService(
        idGenerator: seqIds(),
        clock: () => fixedClock,
      );

      await service.generate(
        PlanGenerationRequest(
          userId: 'anon-1',
          requestText: '6월 1일 아침 요가',
          startDate: '2026-06-01',
          endDate: '2026-06-01',
          existingCategoryLabels: const ['운동', '자기계발'],
        ),
        provider,
      );

      expect(provider.lastRequest!.existingCategoryLabels,
          containsAll(['운동', '자기계발']));
    });

    test('명시되지 않은 수면 시간은 기본값 23:00–07:00 으로 추론된다', () async {
      final provider = FakeAIProvider(jsonEncode({
        'activities': [
          {
            'day': '2026-06-01',
            'start_time': '08:00',
            'end_time': '09:00',
            'title': '아침 루틴',
            'category_label': '루틴',
          }
        ],
      }));
      final service = PlanGenerationService(
        idGenerator: seqIds(),
        clock: () => fixedClock,
      );

      final result = await service.generate(
        PlanGenerationRequest(
          userId: 'anon-1',
          requestText: '6월 1일 아침 루틴',
          startDate: '2026-06-01',
          endDate: '2026-06-01',
        ),
        provider,
      );

      expect(result.plan.sleepStartTime, '23:00');
      expect(result.plan.sleepEndTime, '07:00');
    });

    test('기간 내 비어있는 날짜가 있으면 완전성 위반으로 거부한다', () async {
      // 6/1 ~ 6/3 요청이지만 6/2 가 빠져 있다.
      final provider = FakeAIProvider(scheduleJson([
        {
          'day': '2026-06-01',
          'start_time': '07:30',
          'end_time': '08:00',
          'title': '운동',
          'category_label': '운동',
        },
        {
          'day': '2026-06-03',
          'start_time': '07:30',
          'end_time': '08:00',
          'title': '운동',
          'category_label': '운동',
        },
      ]));
      final service = PlanGenerationService(
        idGenerator: seqIds(),
        clock: () => fixedClock,
      );

      expect(
        () => service.generate(
          PlanGenerationRequest(
            userId: 'anon-1',
            requestText: '6월 1일부터 3일까지',
            startDate: '2026-06-01',
            endDate: '2026-06-03',
          ),
          provider,
        ),
        throwsA(isA<PlanGenerationException>()),
      );
    });

    test('수면 구간(23:00–07:00)에 배치된 활동은 거부한다', () async {
      final provider = FakeAIProvider(scheduleJson([
        {
          'day': '2026-06-01',
          'start_time': '05:30', // 기상 전, 수면 구간
          'end_time': '06:00',
          'title': '새벽 활동',
          'category_label': '운동',
        },
      ]));
      final service = PlanGenerationService(
        idGenerator: seqIds(),
        clock: () => fixedClock,
      );

      expect(
        () => service.generate(
          PlanGenerationRequest(
            userId: 'anon-1',
            requestText: '6월 1일',
            startDate: '2026-06-01',
            endDate: '2026-06-01',
          ),
          provider,
        ),
        throwsA(isA<PlanGenerationException>()),
      );
    });

    test('활동이 하나도 없는 응답은 완전성 위반으로 거부한다', () async {
      // 빠짐없이 생성 보장: 빈 activities 는 기간을 전혀 덮지 못하므로 거부.
      final provider = FakeAIProvider(scheduleJson(const []));
      final service = PlanGenerationService(
        idGenerator: seqIds(),
        clock: () => fixedClock,
      );

      expect(
        () => service.generate(
          PlanGenerationRequest(
            userId: 'anon-1',
            requestText: '6월 1일 루틴',
            startDate: '2026-06-01',
            endDate: '2026-06-01',
          ),
          provider,
        ),
        throwsA(isA<PlanGenerationException>()),
      );
    });

    test('하루에 여러 활동이 있어도 모두 시각 기반으로 보존된다', () async {
      final provider = FakeAIProvider(scheduleJson([
        {
          'day': '2026-06-01',
          'start_time': '07:30',
          'end_time': '08:00',
          'title': '아침 스트레칭',
          'category_label': '운동',
        },
        {
          'day': '2026-06-01',
          'start_time': '09:00',
          'end_time': '10:30',
          'title': '독서',
          'category_label': '자기계발',
        },
        {
          'day': '2026-06-01',
          'start_time': '18:00',
          'end_time': '18:40',
          'title': '저녁 식사',
          'category_label': '식사',
        },
      ]));
      final service = PlanGenerationService(
        idGenerator: seqIds(),
        clock: () => fixedClock,
      );

      final result = await service.generate(
        PlanGenerationRequest(
          userId: 'anon-1',
          requestText: '6월 1일 하루를 운동/독서/식사로 채워줘',
          startDate: '2026-06-01',
          endDate: '2026-06-01',
        ),
        provider,
      );

      expect(result.activities, hasLength(3));
      // 모든 활동이 같은 날, 각각 start_time < end_time 을 가진다.
      for (final a in result.activities) {
        expect(a.day, '2026-06-01');
        expect(a.endMinuteOfDay, greaterThan(a.startMinuteOfDay));
      }
      // 시간순 정렬 여부와 무관하게 세 시각 슬롯이 모두 보존된다.
      final starts = result.activities.map((a) => a.startTime).toSet();
      expect(starts, {'07:30', '09:00', '18:00'});
    });

    test('기간 밖 날짜의 활동은 거부한다', () async {
      final provider = FakeAIProvider(scheduleJson([
        {
          'day': '2026-06-05', // 기간 밖
          'start_time': '08:00',
          'end_time': '09:00',
          'title': '운동',
          'category_label': '운동',
        },
      ]));
      final service = PlanGenerationService(
        idGenerator: seqIds(),
        clock: () => fixedClock,
      );

      expect(
        () => service.generate(
          PlanGenerationRequest(
            userId: 'anon-1',
            requestText: '6월 1일',
            startDate: '2026-06-01',
            endDate: '2026-06-01',
          ),
          provider,
        ),
        throwsA(isA<PlanGenerationException>()),
      );
    });
  });
}
