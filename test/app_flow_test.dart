import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:selfcare_app/src/ai/fake_ai_provider.dart';
import 'package:selfcare_app/src/app/app_controller.dart';
import 'package:selfcare_app/src/data/routine_repository.dart';
import 'package:selfcare_app/src/domain/activity.dart';
import 'package:selfcare_app/src/ui/home_screen.dart';

/// 입력→생성→타임라인→완료 체크의 핵심 사용자 흐름을 위젯 레벨에서 검증한다.
Widget _harness(RoutineRepository repo, AppController controller) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: repo),
      ChangeNotifierProvider.value(value: controller),
    ],
    child: const MaterialApp(home: HomeScreen()),
  );
}

void main() {
  testWidgets('계획 생성 후 타임라인에 활동이 보이고 완료 체크가 반영된다', (tester) async {
    final repo = RoutineRepository();
    final controller = AppController(
      repository: repo,
      aiProvider: const FakeAIProvider(),
    );

    await tester.pumpWidget(_harness(repo, controller));

    // 초기: 계획 입력 화면.
    expect(find.text('일정 생성'), findsOneWidget);

    // 컨트롤러로 직접 1일치 생성(파일피커/날짜선택 UI 우회, 결정적).
    // FakeAIProvider 가 실제 Future.delayed 를 쓰므로 runAsync 로 감싸 가짜
    // 시계 데드락을 피한다.
    late bool ok;
    await tester.runAsync(() async {
      ok = await controller.generatePlan(
        requestText: '테스트 루틴',
        startDate: '2026-06-01',
        endDate: '2026-06-01',
      );
    });
    expect(ok, isTrue);
    expect(repo.activitiesForDay('2026-06-01'), isNotEmpty);

    await tester.pumpAndSettle();

    // 타임라인 탭으로 이동.
    await tester.tap(find.text('타임라인'));
    await tester.pumpAndSettle();

    // FakeAIProvider 템플릿의 첫 활동(07:30 아침 스트레칭)이 보인다.
    // (ListView는 보이는 항목만 빌드하므로 화면 상단 항목으로 검증한다.)
    expect(find.text('아침 스트레칭'), findsOneWidget);

    // 첫 활동을 완료 처리: pending 개수가 줄어든다.
    final before = repo
        .activitiesForDay('2026-06-01')
        .where((a) => a.status == ActivityStatus.completed)
        .length;
    await tester.tap(find.byTooltip('완료').first);
    await tester.pumpAndSettle();
    final after = repo
        .activitiesForDay('2026-06-01')
        .where((a) => a.status == ActivityStatus.completed)
        .length;
    expect(after, before + 1);
  });
}
