import 'package:flutter/widgets.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:reader_documents/core/ui_kit/ui_kit.dart';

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
    [
      for (final syntax in md.ExtensionSet.gitHubFlavored.blockSyntaxes)
        if (syntax is md.TableSyntax) const _WordTableSyntax() else syntax,
    ],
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
      builders: {
        'u': _WordUnderline(),
        _WordDescriptionTable.syntaxTag: _WordDescriptionTableBuilder(
          preview: preview,
        ),
      },
      onTapLink: preview ? null : openDocumentWebLink,
      imageBuilder: markdownImageDescription,
    );
  }
}

class _WordTableSyntax extends md.TableSyntax {
  const _WordTableSyntax();

  @override
  md.Node? parse(md.BlockParser parser) {
    final table = super.parse(parser);
    if (table is! md.Element) return table;

    final parts = table.children?.whereType<md.Element>().toList();
    if (parts == null || parts.length != 2) return table;
    final head = parts.first.children?.singleOrNull;
    if (head is! md.Element) return table;
    final intro = _rowText(head);
    if (intro.length != 2 || intro.first.length < 80 || intro.last.isNotEmpty) {
      return table;
    }

    final rows = parts.last.children
        ?.whereType<md.Element>()
        .map(_rowText)
        .toList();
    if (rows == null || rows.length < 2) return table;
    final entries = <(String, String)>[];
    for (final row in rows) {
      if (row.length != 2 ||
          row.first.isEmpty ||
          row.first.length > 90 ||
          row.last.length < 60 ||
          row.last.length <= row.first.length) {
        return table;
      }
      entries.add((row.first, row.last));
    }
    return _WordDescriptionTable(intro.first, entries);
  }

  List<String> _rowText(md.Element row) => [
    for (final cell in row.children ?? const <md.Node>[])
      cell.textContent.trim(),
  ];
}

class _WordDescriptionTable extends md.Element {
  _WordDescriptionTable(this.intro, this.rows) : super.empty(syntaxTag);

  static const syntaxTag = 'word-description-table';

  final String intro;
  final List<(String, String)> rows;
}

class _WordDescriptionTableBuilder extends MarkdownElementBuilder {
  _WordDescriptionTableBuilder({required this.preview});

  final bool preview;

  @override
  bool isBlockElement() => true;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final table = element as _WordDescriptionTable;
    final rule = context.tokens.palette.rule;
    return LayoutBuilder(
      builder: (context, constraints) {
        final stackDescriptions = constraints.maxWidth < 560;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              child: WordDocumentBody(content: table.intro, preview: preview),
            ),
            for (final (label, description) in table.rows)
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: rule)),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: stackDescriptions
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: AppSpacing.sm,
                          children: [
                            WordDocumentBody(
                              content: '### $label',
                              preview: preview,
                            ),
                            WordDocumentBody(
                              content: description,
                              preview: preview,
                            ),
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: AppSpacing.lg,
                          children: [
                            Expanded(
                              child: WordDocumentBody(
                                content: '### $label',
                                preview: preview,
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: WordDocumentBody(
                                content: description,
                                preview: preview,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
          ],
        );
      },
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
