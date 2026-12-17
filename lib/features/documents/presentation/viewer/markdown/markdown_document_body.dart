import 'package:flutter/widgets.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

import '../common/document_web_link.dart';
import 'markdown_code_block.dart';
import 'markdown_document_style.dart';

class MarkdownDocumentBody extends StatelessWidget {
  const MarkdownDocumentBody({
    required this.content,
    this.preview = false,
    super.key,
  });

  final String content;
  final bool preview;

  @override
  Widget build(BuildContext context) => MarkdownBody(
    data: content,
    builders: {'pre': MarkdownCodeBlockBuilder(showCopyButton: !preview)},
    styleSheet: markdownDocumentStyle(context),
    onTapLink: preview ? null : openDocumentWebLink,
    imageBuilder: markdownImageDescription,
  );
}
