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
  Widget build(BuildContext context) {
    final style = markdownDocumentStyle(context)
        .copyWith(tableColumnWidth: const FixedColumnWidth(156));
    return MarkdownBody(
      data: content,
      extensionSet: _wordMarkup,
      styleSheet: style,
      inlineSyntaxes: [_WordInlineFormatting()],
      builders: {'u': _WordUnderline()},
      onTapLink: preview ? null : openDocumentWebLink,
      imageBuilder: markdownImageDescription,
    );
  }
}

class _WordUnderline extends MarkdownElementBuilder {
  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final style = (parentStyle ?? const TextStyle()).copyWith(
      decoration: TextDecoration.underline,
    );
    return Text.rich(TextSpan(children: _spans(element, style)));
  }

  List<InlineSpan> _spans(md.Element element, TextStyle style) => [
    for (final child in element.children ?? const <md.Node>[])
      if (child is md.Element)
        ..._spans(child, switch (child.tag) {
          'strong' => style.copyWith(fontWeight: FontWeight.bold),
          'em' => style.copyWith(fontStyle: FontStyle.italic),
          _ => style,
        })
      else
        TextSpan(text: child.textContent, style: style),
  ];
}

// The Word exporter writes these inline tags for features Markdown lacks.
class _WordInlineFormatting extends md.InlineSyntax {
  _WordInlineFormatting() : super(r'<br>|<u>(.*?)</u>');

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final underlined = match[1];
    parser.addNode(
      underlined == null
          ? md.Element.empty('br')
          : md.Element('u', parser.document.parseInline(underlined)),
    );
    return true;
  }
}
