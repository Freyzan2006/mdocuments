import 'package:flutter/widgets.dart';
import 'package:highlight/highlight.dart' as syntax;
import 'package:highlight/languages/all.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';

/// Parses source once and applies token colors for the active app palette.
final class CodeSyntax {
  CodeSyntax(this.source, String? language)
    : _tokens = _highlight(source, language);

  final String source;
  final List<syntax.Node>? _tokens;

  TextSpan span(AppPalette palette) {
    final tokens = _tokens;
    return TextSpan(
      text: tokens == null ? source : null,
      children: tokens?.map((node) => _span(node, palette)).toList(),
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
