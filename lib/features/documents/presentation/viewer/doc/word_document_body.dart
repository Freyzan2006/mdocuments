import 'package:flutter/widgets.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;

import '../common/document_web_link.dart';
import '../markdown/markdown_document_style.dart';

/// Renders the markup generated locally from structured Word content.
class WordDocumentBody extends StatelessWidget {
  const WordDocumentBody({
    required this.content,
    this.preview = false,
    super.key,
  });

  // Word hyperlinks already carry a destination. Automatic links inside
  // their labels would prevent Markdown from parsing the enclosing link.
  static final _wordMarkup = md.ExtensionSet(
    md.ExtensionSet.gitHubFlavored.blockSyntaxes,
    [
      for (final syntax in md.ExtensionSet.gitHubFlavored.inlineSyntaxes)
        if (syntax is! md.AutolinkExtensionSyntax) syntax,
    ],
  );

  final String content;
  final bool preview;

  @override
  Widget build(BuildContext context) => MarkdownBody(
    data: content,
    extensionSet: _wordMarkup,
    styleSheet: markdownDocumentStyle(context)
        .copyWith(tableColumnWidth: const FixedColumnWidth(156)),
    inlineSyntaxes: [_TableLineBreak()],
    onTapLink: preview ? null : openDocumentWebLink,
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
