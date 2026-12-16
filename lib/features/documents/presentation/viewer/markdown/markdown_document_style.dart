import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';

MarkdownStyleSheet markdownDocumentStyle(BuildContext context) {
  final palette = context.tokens.palette;
  return MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
    p: AppTextStyles.body.copyWith(color: palette.ink),
    h1: AppTextStyles.display.copyWith(color: palette.ink),
    h2: AppTextStyles.title.copyWith(color: palette.ink),
    h3: AppTextStyles.subtitle.copyWith(color: palette.ink),
    a: TextStyle(color: palette.ink, decoration: TextDecoration.underline),
    code: AppTextStyles.meta.copyWith(
      color: palette.ink,
      backgroundColor: palette.shade,
    ),
    codeblockDecoration: BoxDecoration(color: palette.shade),
    blockquoteDecoration: BoxDecoration(
      border: Border(left: BorderSide(color: palette.ruleStrong, width: 3)),
    ),
    tableBorder: TableBorder.all(color: palette.rule),
  );
}

Widget markdownImageDescription(Uri uri, String? title, String? alt) =>
    Text(alt ?? title ?? '', style: AppTextStyles.caption);
