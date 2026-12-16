import 'package:flutter/material.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';

class DocumentTextScrollbars extends StatelessWidget {
  const DocumentTextScrollbars({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => ScrollbarTheme(
    data: ScrollbarTheme.of(
      context,
    ).copyWith(thumbColor: WidgetStatePropertyAll(context.tokens.palette.ink3)),
    child: child,
  );
}
