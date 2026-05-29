import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/app_controller.dart';
import '../data/routine_repository.dart';
import '../domain/user_progress.dart';
import '../services/progress_service.dart';

/// 달성률 대시보드 — 월간 달성률(목표 80%), 주간·일간, 연속 미달성일,
/// 카테고리별 달성률을 보여준다(UserProgress 기반).
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<RoutineRepository>();
    final userId = context.read<AppController>().userId;
    // 화면 진입(=리빌드)마다 재계산 → 항상 권위값.
    final progress = const ProgressService()
        .compute(repo.activities, userId: userId, asOf: DateTime.now());

    if (repo.activities.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('아직 데이터가 없어요. 계획을 생성하고 활동을 체크인하면\n'
              '달성률이 여기 표시됩니다.',
              textAlign: TextAlign.center),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _MonthlyCard(progress: progress),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MiniStat(label: '주간(7일)', percent: progress.weeklyPercent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MiniStat(label: '오늘', percent: progress.dailyPercent),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _ConsecutiveFailCard(days: progress.consecutiveFailDays),
        const SizedBox(height: 20),
        Text('카테고리별 달성률 (최근 30일)',
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        ..._sortedCategories(progress.categoryCompletionMap)
            .map((e) => _CategoryBar(label: e.key, rate: e.value)),
      ],
    );
  }

  List<MapEntry<String, double>> _sortedCategories(Map<String, double> map) {
    final entries = map.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value)); // 낮은 달성률부터(편향 가시화)
    return entries;
  }
}

class _MonthlyCard extends StatelessWidget {
  const _MonthlyCard({required this.progress});
  final UserProgress progress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final meets = progress.meetsGoal;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('월간 달성률',
                    style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: meets
                        ? scheme.primaryContainer
                        : scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    meets ? '목표 달성 🎉' : '목표 80%',
                    style: TextStyle(
                      color: meets
                          ? scheme.onPrimaryContainer
                          : scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text('${progress.monthlyPercent}',
                    style: Theme.of(context)
                        .textTheme
                        .displayMedium
                        ?.copyWith(
                          color: meets ? scheme.primary : scheme.onSurface,
                          fontWeight: FontWeight.bold,
                        )),
                const Text(' %'),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress.monthlyCompletionRate.clamp(0.0, 1.0),
                minHeight: 10,
                color: meets ? scheme.primary : scheme.tertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.percent});
  final String label;
  final int percent;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 6),
            Text('$percent%',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}

class _ConsecutiveFailCard extends StatelessWidget {
  const _ConsecutiveFailCard({required this.days});
  final int days;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final warn = days >= 3; // 시드의 AI 개입 임계치(연속 3일).
    return Card(
      color: warn ? scheme.errorContainer : null,
      child: ListTile(
        leading: Icon(
          warn ? Icons.warning_amber_rounded : Icons.local_fire_department,
          color: warn ? scheme.onErrorContainer : scheme.outline,
        ),
        title: const Text('연속 미달성일'),
        subtitle: Text(warn
            ? '3일 이상 미달성 — 계획 재조정을 고려할 때예요.'
            : '꾸준히 가고 있어요.'),
        trailing: Text('$days일',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(
                  color: warn ? scheme.onErrorContainer : null,
                  fontWeight: FontWeight.bold,
                )),
      ),
    );
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({required this.label, required this.rate});
  final String label;
  final double rate;

  @override
  Widget build(BuildContext context) {
    final percent = (rate * 100).round();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label)),
              Text('$percent%',
                  style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: rate.clamp(0.0, 1.0),
              minHeight: 8,
            ),
          ),
        ],
      ),
    );
  }
}
