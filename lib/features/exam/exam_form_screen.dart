import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/dates.dart';
import '../../core/game_rules.dart';
import '../../core/theme.dart';
import '../auth/auth_providers.dart';
import 'exam.dart';
import 'qnet_api.dart';

/// Ends onboarding; the router then moves a new hero on to the tabs.
Future<void> finishOnboarding() =>
    userDoc(FirebaseAuth.instance.currentUser!.uid).update({'onboarded': true});

class ExamFormScreen extends StatefulWidget {
  const ExamFormScreen({super.key, this.first = false});

  /// Shown right after making a character: saving or skipping ends onboarding.
  final bool first;

  @override
  State<ExamFormScreen> createState() => _ExamFormScreenState();
}

class _ExamFormScreenState extends State<ExamFormScreen> {
  final _level = TextEditingController(text: '${GameRules.defaultTargetLevel}');
  ExamType _type = ExamType.toeic;
  DateTime? _date;
  String? _error;
  bool _busy = false;
  bool _added = false;

  @override
  void dispose() {
    _level.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = seoulToday();
    final picked = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: dateOnly(today.year + 3, 12, 31),
      initialDate: _date ?? today,
    );
    if (picked != null) {
      setState(() => _date = dateOnly(picked.year, picked.month, picked.day));
    }
  }

  Future<void> _pickFromQnet() async {
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      backgroundColor: pixelPanel,
      shape: const RoundedRectangleBorder(),
      builder: (_) => const _QnetSheet(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final level = int.tryParse(_level.text);
    final date = _date;
    if (date == null) {
      setState(() => _error = '시험일을 선택해 주세요.');
      return;
    }
    if (level == null || level < 1 || level > GameRules.maxTargetLevel) {
      setState(() => _error = '목표 레벨은 1~${GameRules.maxTargetLevel} 사이여야 합니다.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // A retry after onboarding failed must not add the exam twice.
      if (!_added) {
        await addExam(
          Exam(id: '', type: _type, date: date, targetLevel: level),
        );
        _added = true;
      }
      if (widget.first) {
        await finishOnboarding();
      } else if (mounted) {
        context.pop();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '저장하지 못했습니다. 다시 시도해 주세요.';
        });
      }
    }
  }

  Future<void> _skip() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await finishOnboarding();
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '저장하지 못했습니다. 다시 시도해 주세요.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final date = _date;
    return Scaffold(
      appBar: AppBar(
        title: const Text('시험 등록'),
        automaticallyImplyLeading: !widget.first,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (widget.first) ...[
                        const Text('준비 중인 시험을 등록하면 그 시험 문제로 전투합니다.'),
                        const SizedBox(height: 16),
                      ],
                      const Text('시험 종류'),
                      const SizedBox(height: 8),
                      SegmentedButton<ExamType>(
                        showSelectedIcon: false,
                        style: SegmentedButton.styleFrom(
                          shape: const RoundedRectangleBorder(),
                          minimumSize: const Size(48, 48),
                        ),
                        segments: [
                          for (final t in ExamType.values)
                            ButtonSegment(value: t, label: Text(t.label)),
                        ],
                        selected: {_type},
                        onSelectionChanged: (s) =>
                            setState(() => _type = s.first),
                      ),
                      const SizedBox(height: 24),
                      const Text('시험일'),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: _pickDate,
                        child: Text(date == null ? '날짜 선택' : koreanDate(date)),
                      ),
                      const SizedBox(height: 8),
                      if (_type == ExamType.engineer)
                        TextButton(
                          onPressed: _pickFromQnet,
                          child: const Text('큐넷 일정 불러오기 (정보처리기사)'),
                        )
                      else
                        const Text(
                          '토익은 시험일을 직접 선택해 주세요.',
                          style: TextStyle(color: pixelDim),
                        ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: _level,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          labelText: '목표 레벨',
                          helperText: '시험 전날 D-day 보스에 도전할 수 있는 레벨입니다.',
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(_error!, style: const TextStyle(color: pixelRed)),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton(
                        onPressed: _busy ? null : _save,
                        child: const Text('등록'),
                      ),
                      if (widget.first) ...[
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _busy ? null : _skip,
                          child: const Text('나중에 등록하기'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QnetSheet extends StatefulWidget {
  const _QnetSheet();

  @override
  State<_QnetSheet> createState() => _QnetSheetState();
}

class _QnetSheetState extends State<_QnetSheet> {
  late Future<List<QnetSchedule>> _schedules = _load();

  Future<List<QnetSchedule>> _load() => fetchEngineerSchedules(seoulToday());

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: FutureBuilder(
          future: _schedules,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: Text('일정을 불러오는 중...'));
            }
            if (snap.hasError) {
              return _message(
                '일정을 불러오지 못했습니다.\n시험일은 직접 선택할 수 있습니다.',
                retry: true,
              );
            }
            final list = snap.requireData;
            if (list.isEmpty) {
              return _message('앞으로 예정된 일정이 없습니다.\n시험일을 직접 선택해 주세요.');
            }
            return ListView(
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    '기간제 시험은 시작일이 선택됩니다. 실제 응시일이 다르면 직접 바꿔 주세요.',
                    style: TextStyle(color: pixelDim),
                  ),
                ),
                for (final s in list)
                  ListTile(
                    title: Text(s.label),
                    subtitle: Text(
                      '${koreanDate(s.start)} ~ ${koreanDate(s.end)}',
                    ),
                    onTap: () => Navigator.pop(context, _firstFuture(s)),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// A sitting already under way can't be registered for a day in the past.
  DateTime _firstFuture(QnetSchedule s) {
    final today = seoulToday();
    return s.start.isBefore(today) ? today : s.start;
  }

  Widget _message(String text, {bool retry = false}) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(text, textAlign: TextAlign.center),
        if (retry) ...[
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () => setState(() => _schedules = _load()),
            child: const Text('다시 시도'),
          ),
        ],
      ],
    ),
  );
}
