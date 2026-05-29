import 'dart:convert';

import '../domain/plan.dart';
import 'ai_provider.dart';

/// API 키 없이 오프라인에서 동작하는 결정적 AI 제공자.
///
/// 실제 LLM(OpenAI/Claude/Gemini) 연동 전, 앱 전체 흐름(입력→생성→타임라인→
/// 체크인→편집)을 end-to-end 로 돌려보기 위한 스텁이다. 시드의 PlanGenerationService
/// 계약(모든 날짜를 빠짐없이 덮고, 수면 구간을 피하며, HH:mm 시각을 가진다)을
/// 만족하는 일과 템플릿을 기간 내 매일 반복 배치한다.
///
/// 추후 같은 [AIProvider] 인터페이스를 구현하는 OpenAiProvider 등으로 교체하면
/// 호출부(PlanGenerationService) 변경 없이 실제 생성으로 전환된다.
class FakeAIProvider implements AIProvider {
  const FakeAIProvider({this.id = AiProviderId.openai});

  @override
  final AiProviderId id;

  @override
  Future<String> generatePlanSchedule(PlanGenerationRequest request) async {
    // 약간의 지연으로 실제 네트워크 호출 느낌만 흉내.
    await Future<void>.delayed(const Duration(milliseconds: 250));

    final sleepStart = request.sleepStartTime ?? '23:00';
    final sleepEnd = request.sleepEndTime ?? '07:00';

    final days = _daysInRange(request.startDate, request.endDate);
    final activities = <Map<String, String>>[];
    for (final day in days) {
      for (final slot in _dailyTemplate(request)) {
        activities.add({
          'day': day,
          'start_time': slot.start,
          'end_time': slot.end,
          'title': slot.title,
          'category_label': slot.category,
        });
      }
    }

    return jsonEncode({
      'sleep_start_time': sleepStart,
      'sleep_end_time': sleepEnd,
      'activities': activities,
    });
  }

  /// 하루치 고정 일과 템플릿(07:00–23:00 깨어있는 시간 내, 수면 구간 회피).
  ///
  /// 사용자가 기존 카테고리 라벨을 제공하면 가능한 한 그 라벨을 재사용한다.
  List<_Slot> _dailyTemplate(PlanGenerationRequest request) {
    final cats = request.existingCategoryLabels;
    String cat(String preferred, List<String> aliases) {
      for (final a in [preferred, ...aliases]) {
        if (cats.contains(a)) return a;
      }
      return preferred;
    }

    return [
      _Slot('07:30', '08:00', '아침 스트레칭', cat('운동', const ['스트레칭'])),
      _Slot('08:00', '08:40', '아침 식사', cat('식사', const ['아침'])),
      _Slot('09:00', '10:30', '독서', cat('자기계발', const ['독서', '학습'])),
      _Slot('10:30', '12:00', '이직 준비', cat('이직준비', const ['커리어', '공부'])),
      _Slot('12:00', '13:00', '점심 식사', cat('식사', const ['점심'])),
      _Slot('14:00', '15:30', '이직 준비', cat('이직준비', const ['커리어', '공부'])),
      _Slot('16:00', '16:20', '간식', cat('간식', const [])),
      _Slot('17:30', '18:10', '러닝', cat('운동', const ['러닝'])),
      _Slot('18:30', '19:10', '저녁 식사', cat('식사', const ['저녁'])),
      _Slot('20:00', '21:00', '회고/휴식', cat('휴식', const ['회고'])),
    ];
  }

  static List<String> _daysInRange(String start, String end) {
    final s = _parse(start);
    final e = _parse(end);
    final out = <String>[];
    for (var d = s; !d.isAfter(e); d = d.add(const Duration(days: 1))) {
      out.add(_fmt(d));
    }
    return out;
  }

  static DateTime _parse(String ymd) {
    final p = ymd.split('-').map(int.parse).toList();
    return DateTime(p[0], p[1], p[2]);
  }

  static String _fmt(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

class _Slot {
  const _Slot(this.start, this.end, this.title, this.category);
  final String start;
  final String end;
  final String title;
  final String category;
}
