import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';

MarkdownStyleSheet markdownDocumentStyle(BuildContext context) {
  final palette = context.tokens.palette;
  final body = AppTextStyles.body.copyWith(color: palette.ink);
  return MarkdownStyleSheet(
    p: body,
    h1: AppTextStyles.display.copyWith(color: palette.ink),
    h2: AppTextStyles.title.copyWith(color: palette.ink),
    h3: AppTextStyles.subtitle.copyWith(color: palette.ink),
    h4: AppTextStyles.item.copyWith(color: palette.ink),
    h5: AppTextStyles.label.copyWith(color: palette.ink),
    h6: AppTextStyles.caption.copyWith(
      color: palette.ink,
      fontWeight: FontWeight.w600,
    ),
    a: TextStyle(
      color: palette.ink,
      decorationColor: palette.ink,
      decoration: TextDecoration.underline,
    ),
    code: AppTextStyles.meta.copyWith(
      color: palette.ink,
      backgroundColor: palette.shade,
    ),
    blockquote: body.copyWith(color: palette.ink2),
    img: AppTextStyles.caption.copyWith(color: palette.ink2),
    listBullet: body,
    checkbox: body.copyWith(color: palette.ink2),
    tableHead: body.copyWith(fontWeight: FontWeight.w600),
    tableBody: body,
    tableBorder: TableBorder.all(color: palette.rule),
    tableHeadCellsDecoration: BoxDecoration(color: palette.shade),
    codeblockDecoration: BoxDecoration(color: palette.shade),
    blockquoteDecoration: BoxDecoration(
      border: Border(left: BorderSide(color: palette.ruleStrong, width: 3)),
    ),
    horizontalRuleDecoration: BoxDecoration(
      border: Border(top: BorderSide(color: palette.ruleStrong)),
    ),
  );
}

Widget markdownImageDescription(Uri uri, String? title, String? alt) =>
    AppText(alt ?? title ?? '', variant: AppTextVariant.caption);

class MarkdownScrollbars extends StatelessWidget {
  const MarkdownScrollbars({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => ScrollbarTheme(
    data: ScrollbarTheme.of(
      context,
    ).copyWith(thumbColor: WidgetStatePropertyAll(context.tokens.palette.ink3)),
    child: child,
  );
}
