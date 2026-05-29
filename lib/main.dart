import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'src/ai/fake_ai_provider.dart';
import 'src/app/app_controller.dart';
import 'src/data/routine_repository.dart';
import 'src/ui/home_screen.dart';

void main() {
  runApp(const SelfCareApp());
}

class SelfCareApp extends StatelessWidget {
  const SelfCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    final repository = RoutineRepository();
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: repository),
        ChangeNotifierProvider(
          create: (_) => AppController(
            repository: repository,
            // Phase 1: API 키 없이 동작하는 결정적 제공자.
            // 실제 LLM 연동 시 이 한 줄만 OpenAiProvider 등으로 교체한다.
            aiProvider: const FakeAIProvider(),
          ),
        ),
      ],
      child: MaterialApp(
        title: '자기관리 루틴',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorSchemeSeed: const Color(0xFF4C6EF5),
          useMaterial3: true,
        ),
        home: const HomeScreen(),
      ),
    );
  }
}
