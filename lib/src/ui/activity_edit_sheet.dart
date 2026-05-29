import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/app_controller.dart';
import '../domain/activity.dart';

/// 활동 추가·수정·삭제용 바텀시트(AC8 수동 편집).
///
/// [activity]가 주어지면 수정, null이면 [day]에 새 활동을 만든다.
class ActivityEditSheet extends StatefulWidget {
  const ActivityEditSheet({super.key, this.activity, this.day})
      : assert(activity != null || day != null,
            'activity(수정) 또는 day(신규) 중 하나는 필요');

  final Activity? activity;
  final String? day;

  static Future<void> show(
    BuildContext context, {
    Activity? activity,
    String? day,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: ActivityEditSheet(activity: activity, day: day),
      ),
    );
  }

  @override
  State<ActivityEditSheet> createState() => _ActivityEditSheetState();
}

class _ActivityEditSheetState extends State<ActivityEditSheet> {
  late final TextEditingController _title;
  late final TextEditingController _category;
  late final TextEditingController _memo;
  late TimeOfDay _start;
  late TimeOfDay _end;
  late ActivityStatus _status;
  Mood? _mood;

  bool get _isEditing => widget.activity != null;

  @override
  void initState() {
    super.initState();
    final a = widget.activity;
    _title = TextEditingController(text: a?.title ?? '');
    _category = TextEditingController(text: a?.categoryLabel ?? '기타');
    _memo = TextEditingController(text: a?.memo ?? '');
    _start = _parse(a?.startTime ?? '09:00');
    _end = _parse(a?.endTime ?? '10:00');
    _status = a?.status ?? ActivityStatus.pending;
    _mood = a?.mood;
  }

  @override
  void dispose() {
    _title.dispose();
    _category.dispose();
    _memo.dispose();
    super.dispose();
  }

  static TimeOfDay _parse(String hhmm) {
    final p = hhmm.split(':');
    return TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1]));
  }

  static String _fmt(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _start : _end,
    );
    if (picked == null) return;
    setState(() => isStart ? _start = picked : _end = picked);
  }

  void _save() {
    final controller = context.read<AppController>();
    final messenger = ScaffoldMessenger.of(context);

    if (_fmt(_end).compareTo(_fmt(_start)) <= 0) {
      messenger.showSnackBar(
        const SnackBar(content: Text('종료 시각은 시작 시각보다 늦어야 합니다.')),
      );
      return;
    }
    final title = _title.text.trim();
    if (title.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('활동 제목을 입력하세요.')),
      );
      return;
    }
    final category = _category.text.trim().isEmpty ? '기타' : _category.text.trim();

    if (_isEditing) {
      final updated = widget.activity!.copyWith(
        title: title,
        categoryLabel: category,
        startTime: _fmt(_start),
        endTime: _fmt(_end),
        status: _status,
        memo: _memo.text.trim().isEmpty ? null : _memo.text.trim(),
        clearMemo: _memo.text.trim().isEmpty,
        mood: _mood,
        clearMood: _mood == null,
      );
      controller.saveEditedActivity(updated);
    } else {
      // 신규: 빈 활동 생성 후 입력값으로 갱신.
      final blank = controller.createBlankActivity(widget.day!);
      controller.saveEditedActivity(
        blank.copyWith(
          title: title,
          categoryLabel: category,
          startTime: _fmt(_start),
          endTime: _fmt(_end),
          status: _status,
          memo: _memo.text.trim().isEmpty ? null : _memo.text.trim(),
          mood: _mood,
        ),
      );
    }
    Navigator.of(context).pop();
  }

  void _delete() {
    final controller = context.read<AppController>();
    controller.deleteActivity(widget.activity!.id);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  _isEditing ? '활동 수정' : '활동 추가',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const Spacer(),
                if (_isEditing)
                  IconButton(
                    onPressed: _delete,
                    icon: const Icon(Icons.delete_outline),
                    tooltip: '삭제',
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              decoration: const InputDecoration(
                labelText: '제목',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _category,
              decoration: const InputDecoration(
                labelText: '카테고리',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickTime(isStart: true),
                    icon: const Icon(Icons.schedule, size: 18),
                    label: Text('시작 ${_fmt(_start)}'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickTime(isStart: false),
                    icon: const Icon(Icons.schedule, size: 18),
                    label: Text('종료 ${_fmt(_end)}'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('상태', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            SegmentedButton<ActivityStatus>(
              segments: const [
                ButtonSegment(value: ActivityStatus.pending, label: Text('예정')),
                ButtonSegment(value: ActivityStatus.completed, label: Text('완료')),
                ButtonSegment(value: ActivityStatus.skipped, label: Text('건너뜀')),
              ],
              selected: {_status},
              onSelectionChanged: (s) => setState(() => _status = s.first),
            ),
            const SizedBox(height: 16),
            Text('기분/컨디션', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (final m in Mood.values)
                  ChoiceChip(
                    label: Text(_moodLabel(m)),
                    selected: _mood == m,
                    onSelected: (sel) =>
                        setState(() => _mood = sel ? m : null),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _memo,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: '메모(선택)',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _save,
                child: const Text('저장'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _moodLabel(Mood m) => switch (m) {
        Mood.veryBad => '매우 나쁨',
        Mood.bad => '나쁨',
        Mood.neutral => '보통',
        Mood.good => '좋음',
        Mood.veryGood => '매우 좋음',
      };
}
