import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/routine_repository.dart';
import '../domain/activity.dart';
import 'activity_edit_sheet.dart';

/// 선택한 날짜의 활동을 시각순으로 보여주는 타임라인(AC2) + 완료 체크(AC4).
class TimelineScreen extends StatefulWidget {
  const TimelineScreen({super.key});

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> {
  String? _selectedDay;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<RoutineRepository>();
    final days = repo.scheduledDays;

    if (days.isEmpty) {
      return const _EmptyState();
    }

    // 선택 날짜 보정: 없거나 더 이상 존재하지 않으면 첫 날로.
    final day = (_selectedDay != null && days.contains(_selectedDay))
        ? _selectedDay!
        : days.first;
    final activities = repo.activitiesForDay(day);

    return Scaffold(
      body: Column(
        children: [
          _DaySelector(
            days: days,
            selected: day,
            onSelected: (d) => setState(() => _selectedDay = d),
          ),
          const Divider(height: 1),
          Expanded(
            child: activities.isEmpty
                ? const Center(child: Text('이 날짜에 활동이 없습니다.'))
                : ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: activities.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) =>
                        _ActivityTile(activity: activities[i]),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => ActivityEditSheet.show(context, day: day),
        icon: const Icon(Icons.add),
        label: const Text('활동 추가'),
      ),
    );
  }
}

class _DaySelector extends StatelessWidget {
  const _DaySelector({
    required this.days,
    required this.selected,
    required this.onSelected,
  });

  final List<String> days;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 64,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        itemCount: days.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final d = days[i];
          final isSel = d == selected;
          return ChoiceChip(
            label: Text(_shortLabel(d)),
            selected: isSel,
            onSelected: (_) => onSelected(d),
          );
        },
      ),
    );
  }

  static String _shortLabel(String ymd) {
    final p = ymd.split('-');
    return '${p[1]}/${p[2]}';
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.activity});

  final Activity activity;

  @override
  Widget build(BuildContext context) {
    final done = activity.status == ActivityStatus.completed;
    final skipped = activity.status == ActivityStatus.skipped;
    final scheme = Theme.of(context).colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(activity.startTime,
                style: Theme.of(context).textTheme.titleMedium),
            Text(activity.endTime,
                style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        title: Text(
          activity.title,
          style: TextStyle(
            decoration: (done || skipped)
                ? TextDecoration.lineThrough
                : TextDecoration.none,
            color: skipped ? scheme.outline : null,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 2),
              child: Wrap(
                spacing: 6,
                runSpacing: 2,
                children: [
                  _Chip(text: activity.categoryLabel),
                  if (activity.mood != null)
                    _Chip(text: _moodLabel(activity.mood!)),
                ],
              ),
            ),
            if (activity.memo != null && activity.memo!.isNotEmpty)
              Text('📝 ${activity.memo!}',
                  style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        trailing: IconButton(
          icon: Icon(
            done ? Icons.check_circle : Icons.radio_button_unchecked,
            color: done ? scheme.primary : scheme.outline,
          ),
          tooltip: done ? '완료 취소' : '완료',
          onPressed: () {
            final controller = context.read<RoutineRepository>();
            controller.updateActivity(
              activity.copyWith(
                status:
                    done ? ActivityStatus.pending : ActivityStatus.completed,
                syncStatus: SyncStatus.pending,
                updatedAt: DateTime.now(),
              ),
            );
          },
        ),
        onTap: () => ActivityEditSheet.show(context, activity: activity),
      ),
    );
  }

  static String _moodLabel(Mood m) => switch (m) {
        Mood.veryBad => '😣 매우 나쁨',
        Mood.bad => '🙁 나쁨',
        Mood.neutral => '😐 보통',
        Mood.good => '🙂 좋음',
        Mood.veryGood => '😄 매우 좋음',
      };
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          color: Theme.of(context).colorScheme.onSecondaryContainer,
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_note_outlined,
                size: 64, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 16),
            Text('아직 일정이 없어요',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            const Text('‘계획 입력’ 탭에서 자연어로 루틴을 요청해 보세요.',
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
