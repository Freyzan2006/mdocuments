import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:reader_documents/core/ui_kit/ui_kit.dart';

import '../common/code_syntax.dart';
import '../common/copy_code_button.dart';

/// Handles block code. Inline code keeps the Markdown reader's inline style.
final class MarkdownCodeBlockBuilder extends MarkdownElementBuilder {
  MarkdownCodeBlockBuilder({this.showCopyButton = true});

  final bool showCopyButton;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final code = element.children?.firstOrNull;
    if (code is! md.Element || code.tag != 'code') return null;
    final attribute = code.attributes['class'];
    const prefix = 'language-';
    final language = attribute != null && attribute.startsWith(prefix)
        ? attribute.substring(prefix.length)
        : null;
    final source = code.textContent;
    return _MarkdownCodeBlock(
      key: ValueKey((source, language)),
      source: source,
      language: language,
      showCopyButton: showCopyButton,
    );
  }
}

class _MarkdownCodeBlock extends StatefulWidget {
  const _MarkdownCodeBlock({
    required this.source,
    required this.language,
    required this.showCopyButton,
    super.key,
  });

  final String source;
  final String? language;
  final bool showCopyButton;

  @override
  State<_MarkdownCodeBlock> createState() => _MarkdownCodeBlockState();
}

class _MarkdownCodeBlockState extends State<_MarkdownCodeBlock> {
  final _scroll = ScrollController();
  // The Markdown parser adds one terminal newline to the code block.
  late final String _displayText = widget.source.endsWith('\n')
      ? widget.source.substring(0, widget.source.length - 1)
      : widget.source;
  late final _syntax = CodeSyntax(_displayText, widget.language);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.tokens.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showCopyButton)
          SelectionContainer.disabled(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.xs,
                0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (widget.language case final language?)
                    Expanded(
                      child: AppText(
                        language,
                        variant: AppTextVariant.meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  CopyCodeButton(source: widget.source),
                ],
              ),
            ),
          ),
        Scrollbar(
          controller: _scroll,
          child: SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Text.rich(
              _syntax.span(palette),
              style: AppTextStyles.meta.copyWith(color: palette.ink),
            ),
          ),
        ),
      ],
    );
  }
}
