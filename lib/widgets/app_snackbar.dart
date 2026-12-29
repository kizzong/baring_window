import 'package:baring_windows/theme/app_colors.dart';
import 'package:baring_windows/theme/app_tokens.dart';
import 'package:flutter/material.dart';

/// 앱 전체에서 같은 모양으로 쓰는 하단 안내 메시지
void showAppSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
  VoidCallback? onUndo,
}) {
  final c = context.colors;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle,
              color: isError ? c.danger : c.success,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: AppFont.label,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: c.dialogBg,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: c.borderColor),
        ),
        duration: Duration(seconds: onUndo == null ? 2 : 5),
        persist: false,
        action: onUndo == null
            ? null
            : SnackBarAction(
                label: '되돌리기',
                textColor: c.primary,
                onPressed: onUndo,
              ),
      ),
    );
}
