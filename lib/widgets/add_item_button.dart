import 'package:baring_windows/theme/app_colors.dart';
import 'package:baring_windows/theme/app_tokens.dart';
import 'package:baring_windows/widgets/item_editor_sheet.dart';
import 'package:flutter/material.dart';

/// 홈과 달력의 같은 자리에 놓이는 할 일/루틴 추가 버튼
class AddItemButton extends StatelessWidget {
  final DateTime Function() day;
  const AddItemButton({super.key, required this.day});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      heroTag: null,
      tooltip: '할 일이나 루틴 추가',
      onPressed: () => showItemEditor(context, day: day()),
      backgroundColor: context.colors.primary,
      foregroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: const Icon(Icons.add, size: 28),
    );
  }
}
