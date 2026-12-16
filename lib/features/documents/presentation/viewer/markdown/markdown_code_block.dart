import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:highlight/highlight.dart' as syntax;
import 'package:highlight/languages/all.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/l10n/app_localizations.dart';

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
  late final List<syntax.Node>? _tokens = _highlight(
    _displayText,
    widget.language,
  );

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.source));
    if (!mounted) return;
    AppToast.show(
      context: context,
      icon: AppIcons.copy,
      title: Text(AppLocalizations.of(context)!.copiedToClipboard),
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.tokens.palette;
    final tokens = _tokens;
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
                  AppButton(
                    onPressed: _copy,
                    variant: AppButtonVariant.ghost,
                    size: AppButtonSize.sm,
                    mainAxisSize: MainAxisSize.min,
                    prefix: const Icon(AppIcons.copy),
                    child: Text(AppLocalizations.of(context)!.contextMenuCopy),
                  ),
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
              TextSpan(
                text: tokens == null ? _displayText : null,
                children: tokens?.map((node) => _span(node, palette)).toList(),
              ),
              style: AppTextStyles.meta.copyWith(color: palette.ink),
            ),
          ),
        ),
      ],
    );
  }
}

const _maxHighlightedLength = 20000;
const _maxDetectedLength = 1500;
final _languageDetector = syntax.Highlight()
  ..registerLanguages({
    for (final name in [
      'bash',
      'dart',
      'javascript',
      'json',
      'python',
      'rust',
      'sql',
      'yaml',
    ])
      name: allLanguages[name]!,
  });

List<syntax.Node>? _highlight(String code, String? language) {
  if (code.isEmpty || code.length > _maxHighlightedLength) return null;
  try {
    if (language != null) {
      return syntax.highlight.parse(code, language: language).nodes;
    }
    final sample = code.length <= _maxDetectedLength
        ? code
        : code.substring(0, _maxDetectedLength);
    final detected = _languageDetector.parse(sample, autoDetection: true);
    if (sample.length == code.length) return detected.nodes;
    final detectedLanguage = detected.language;
    return detectedLanguage == null
        ? null
        : syntax.highlight.parse(code, language: detectedLanguage).nodes;
  } catch (_) {
    return null;
  }
}

TextSpan _span(syntax.Node node, AppPalette palette) {
  final dark = palette.brightness == Brightness.dark;
  final color = switch (node.className) {
    'comment' || 'quote' => palette.ink3,
    'keyword' ||
    'selector-tag' ||
    'type' => dark ? const Color(0xFFA9C4FF) : const Color(0xFF264FA3),
    'string' || 'regexp' || 'template-string' =>
      dark ? const Color(0xFFA9D9A2) : const Color(0xFF23683F),
    'number' ||
    'literal' ||
    'built_in' => dark ? const Color(0xFFFFC487) : const Color(0xFF8B4606),
    'title' ||
    'attr' ||
    'attribute' ||
    'variable' => dark ? const Color(0xFFE3B9F5) : const Color(0xFF723887),
    _ => null,
  };
  return TextSpan(
    text: node.value,
    style: color == null ? null : TextStyle(color: color),
    children: node.children?.map((child) => _span(child, palette)).toList(),
  );
}
