import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/app_controller.dart';

/// 한국어 자연어 요청 + 기간을 입력받아 AI(현재는 결정적 스텁)로 일정을 생성한다.
class PlanInputScreen extends StatefulWidget {
  const PlanInputScreen({super.key});

  @override
  State<PlanInputScreen> createState() => _PlanInputScreenState();
}

class _PlanInputScreenState extends State<PlanInputScreen> {
  final _requestController = TextEditingController(
    text: '매일 규칙적인 계획을 짜줘. 러닝 2회, 수면, 독서, 이직준비, 식사 2회, 간식 1회를 포함해줘.',
  );
  DateTime _start = DateTime.now();
  DateTime _end = DateTime.now().add(const Duration(days: 6));

  @override
  void dispose() {
    _requestController.dispose();
    super.dispose();
  }

  String _fmt(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _start : _end;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _start = picked;
        if (_end.isBefore(_start)) _end = _start;
      } else {
        _end = picked;
        if (_end.isBefore(_start)) _start = _end;
      }
    });
  }

  Future<void> _generate() async {
    final controller = context.read<AppController>();
    final ok = await controller.generatePlan(
      requestText: _requestController.text.trim(),
      startDate: _fmt(_start),
      endDate: _fmt(_end),
    );
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    if (ok) {
      final days = _end.difference(_start).inDays + 1;
      messenger.showSnackBar(
        SnackBar(content: Text('$days일치 일정이 생성됐어요. 타임라인 탭에서 확인하세요.')),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(content: Text('생성 실패: ${controller.errorMessage ?? "알 수 없는 오류"}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final loading = controller.status == GenerationStatus.loading;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('어떤 루틴을 원하시나요?',
            style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text('자연어로 적어주세요. AI가 기간 내 매일의 시각 기반 일정을 만들어 줍니다.',
            style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 16),
        TextField(
          controller: _requestController,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(
            labelText: '계획 요청',
            border: OutlineInputBorder(),
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _DateField(
                label: '시작일',
                value: _fmt(_start),
                onTap: () => _pickDate(isStart: true),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _DateField(
                label: '종료일',
                value: _fmt(_end),
                onTap: () => _pickDate(isStart: false),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: loading ? null : _generate,
          icon: loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.auto_awesome),
          label: Text(loading ? '생성 중…' : '일정 생성'),
        ),
        if (controller.status == GenerationStatus.error &&
            controller.errorMessage != null) ...[
          const SizedBox(height: 16),
          Card(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                controller.errorMessage!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          suffixIcon: const Icon(Icons.calendar_today, size: 18),
        ),
        child: Text(value),
      ),
    );
  }
}
