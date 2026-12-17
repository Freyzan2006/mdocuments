import 'package:flutter/widgets.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;

import '../markdown/markdown_document_style.dart';

/// Renders the markup generated locally from structured Word content.
class WordDocumentBody extends StatelessWidget {
  const WordDocumentBody({required this.content, super.key});

  final String content;

  @override
  Widget build(BuildContext context) => MarkdownBody(
    data: content,
    styleSheet: markdownDocumentStyle(context)
        .copyWith(tableColumnWidth: const FixedColumnWidth(156)),
    inlineSyntaxes: [_TableLineBreak()],
    imageBuilder: markdownImageDescription,
  );
}

// The Word exporter represents paragraph breaks inside a Markdown cell as
// <br>. Translate this one tag into a Markdown line break without loading HTML.
class _TableLineBreak extends md.InlineSyntax {
  _TableLineBreak() : super(r'<br>');

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(md.Element.empty('br'));
    return true;
  }
}
