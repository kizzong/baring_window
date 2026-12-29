import 'package:baring_windows/services/planner_store.dart';
import 'package:baring_windows/theme/app_colors.dart';
import 'package:baring_windows/theme/app_tokens.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// 할 일/루틴 추가·수정 창. 홈과 달력이 함께 쓴다.
/// [todoIndex]나 [routine]을 넘기면 수정, 둘 다 없으면 추가 화면이 된다.
Future<void> showItemEditor(
  BuildContext context, {
  required DateTime day,
  int? todoIndex,
  Item? routine,
}) {
  final c = context.colors;
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: c.dialogBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
    ),
    builder: (_) =>
        _ItemEditor(day: day, todoIndex: todoIndex, routine: routine),
  );
}

class _ItemEditor extends StatefulWidget {
  final DateTime day;
  final int? todoIndex;
  final Item? routine;

  const _ItemEditor({required this.day, this.todoIndex, this.routine});

  @override
  State<_ItemEditor> createState() => _ItemEditorState();
}

class _ItemEditorState extends State<_ItemEditor> {
  static const _notifyOptions = <(String, int?)>[
    ('없음', null),
    ('5분 전', 5),
    ('10분 전', 10),
    ('15분 전', 15),
    ('30분 전', 30),
    ('1시간 전', 60),
  ];

  final _title = TextEditingController();
  late bool _isRoutine = widget.routine != null;
  bool _daily = true;
  final Set<int> _days = {};
  TimeOfDay? _time;
  int? _notifyBefore;
  String? _titleError;
  String? _daysError;

  bool get _isEditing => widget.todoIndex != null || widget.routine != null;

  @override
  void initState() {
    super.initState();
    Item? item = widget.routine;
    if (widget.todoIndex != null) {
      final todos = PlannerStore.todosFor(widget.day);
      if (widget.todoIndex! < todos.length) item = todos[widget.todoIndex!];
    }
    if (item == null) return;
    _title.text = item['title'] ?? '';
    _daily = item['type'] != 'weekly';
    _days.addAll(List<int>.from(item['days'] ?? []));
    _notifyBefore = item['notifyBefore'] as int?;
    if (item['time'] != null) {
      final parts = (item['time'] as String).split(':');
      _time = TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
    }
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  void _submit() {
    final title = _title.text.trim();
    setState(() {
      _titleError = title.isEmpty
          ? (_isRoutine ? '루틴 이름을 입력해 주세요' : '할 일을 입력해 주세요')
          : null;
      _daysError = _isRoutine && !_daily && _days.isEmpty
          ? '반복할 요일을 하나 이상 골라 주세요'
          : null;
    });
    if (_titleError != null || _daysError != null) return;

    final time = _time;
    final item = <String, dynamic>{
      'title': title,
      'time': time == null ? null : '${_two(time.hour)}:${_two(time.minute)}',
      'notifyBefore': time == null ? null : _notifyBefore,
      if (_isRoutine) ...{
        'type': _daily ? 'daily' : 'weekly',
        'days': _daily ? null : (_days.toList()..sort()),
      },
    };

    if (widget.routine != null) {
      PlannerStore.editRoutine('${widget.routine!['id']}', item);
    } else if (widget.todoIndex != null) {
      PlannerStore.editTodo(widget.day, widget.todoIndex!, item);
    } else if (_isRoutine) {
      PlannerStore.addRoutine(item);
    } else {
      PlannerStore.addTodo(widget.day, item);
    }
    Navigator.pop(context);
  }

  Future<void> _pickTime() async {
    FocusScope.of(context).unfocus();
    final c = context.colors;
    final now = TimeOfDay.now();
    var picked = DateTime(
      2000,
      1,
      1,
      _time?.hour ?? now.hour,
      _time?.minute ?? now.minute,
    );
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: c.dialogBg,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: 300,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(
                        '취소',
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: AppFont.body,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(
                        '확인',
                        style: TextStyle(
                          color: c.primary,
                          fontSize: AppFont.body,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: CupertinoTheme(
                  data: CupertinoThemeData(
                    brightness: c.brightness,
                    textTheme: CupertinoTextThemeData(
                      dateTimePickerTextStyle: TextStyle(
                        color: c.textPrimary,
                        fontSize: AppFont.title,
                      ),
                    ),
                  ),
                  child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.time,
                    initialDateTime: picked,
                    onDateTimeChanged: (dt) => picked = dt,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed == true && mounted) {
      setState(() => _time = TimeOfDay.fromDateTime(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = _isRoutine ? '루틴' : '할 일';

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        20 +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: c.subtle.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  _isEditing ? '$name 수정' : '새로 추가',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: AppFont.title,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: '닫기',
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.close, color: c.subtle),
              ),
            ],
          ),
          if (!_isRoutine) ...[
            const SizedBox(height: 4),
            Text(
              DateFormat('M월 d일 (E)', 'ko').format(widget.day),
              style: TextStyle(
                color: c.textSecondary,
                fontSize: AppFont.label,
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (!_isEditing) ...[
            Row(
              children: [
                Expanded(
                  child: _Choice(
                    label: '할 일',
                    selected: !_isRoutine,
                    onTap: () => setState(() => _isRoutine = false),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Choice(
                    label: '루틴 (반복)',
                    selected: _isRoutine,
                    onTap: () => setState(() => _isRoutine = true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
          TextField(
            controller: _title,
            autofocus: !_isEditing,
            maxLength: 20,
            textInputAction: TextInputAction.done,
            onChanged: (_) {
              if (_titleError != null) setState(() => _titleError = null);
            },
            style: TextStyle(color: c.textPrimary, fontSize: AppFont.body),
            decoration: InputDecoration(
              hintText: _isRoutine ? '예: 물 2리터 마시기' : '예: 영어 단어 30개 외우기',
              hintStyle: TextStyle(color: c.subtle),
              counterStyle: TextStyle(color: c.subtle),
              errorText: _titleError,
              errorStyle: TextStyle(color: c.danger),
              filled: true,
              fillColor: c.inputBg,
              enabledBorder: _border(c.borderColor),
              focusedBorder: _border(c.primary),
              errorBorder: _border(c.danger),
              focusedErrorBorder: _border(c.danger),
            ),
          ),
          if (_isRoutine) ...[
            const SizedBox(height: 8),
            _label(c, '반복'),
            Row(
              children: [
                Expanded(
                  child: _Choice(
                    label: '매일',
                    selected: _daily,
                    onTap: () => setState(() {
                      _daily = true;
                      _daysError = null;
                    }),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Choice(
                    label: '특정 요일',
                    selected: !_daily,
                    onTap: () => setState(() => _daily = false),
                  ),
                ),
              ],
            ),
            if (!_daily) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  for (int day = 1; day <= 7; day++) ...[
                    if (day > 1) const SizedBox(width: 4),
                    Expanded(
                      child: _Choice(
                        label: PlannerStore.dayNames[day - 1],
                        selected: _days.contains(day),
                        onTap: () => setState(() {
                          if (!_days.remove(day)) _days.add(day);
                          _daysError = null;
                        }),
                      ),
                    ),
                  ],
                ],
              ),
            ],
            if (_daysError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _daysError!,
                  style: TextStyle(color: c.danger, fontSize: AppFont.caption),
                ),
              ),
          ],
          const SizedBox(height: 16),
          _label(c, '시간 (선택)'),
          Row(
            children: [
              Expanded(
                child: _Choice(
                  icon: Icons.access_time_rounded,
                  label: _time == null
                      ? '시간 정하기'
                      : '${_two(_time!.hour)}:${_two(_time!.minute)}',
                  selected: _time != null,
                  onTap: _pickTime,
                ),
              ),
              if (_time != null)
                IconButton(
                  tooltip: '시간 지우기',
                  onPressed: () => setState(() {
                    _time = null;
                    _notifyBefore = null;
                  }),
                  icon: Icon(Icons.close, size: 20, color: c.subtle),
                ),
            ],
          ),
          if (_time != null) ...[
            const SizedBox(height: 16),
            _label(c, '알림'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (label, value) in _notifyOptions)
                  _Choice(
                    label: label,
                    selected: _notifyBefore == value,
                    onTap: () => setState(() => _notifyBefore = value),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _submit,
            style: FilledButton.styleFrom(
              backgroundColor: c.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.lg),
              ),
            ),
            child: Text(
              _isEditing ? '저장' : '$name 추가',
              style: const TextStyle(
                fontSize: AppFont.body,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(AppColors c, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: TextStyle(
            color: c.textSecondary,
            fontSize: AppFont.label,
            fontWeight: FontWeight.w600,
          ),
        ),
      );

  OutlineInputBorder _border(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: color),
      );
}

class _Choice extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = selected ? c.primary : c.textSecondary;
    final radius = BorderRadius.circular(AppRadius.md);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? c.primary.withValues(alpha: 0.12) : c.inputBg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: selected ? c.primary : c.borderColor),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: kMinTouch),
            padding: EdgeInsets.symmetric(
              horizontal: label.length == 1 ? 0 : 12, // 요일은 좁은 칸에 들어간다
              vertical: 8,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: color),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: color,
                    fontSize: AppFont.label,
                    fontWeight: FontWeight.w700,
                  ),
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
