import 'package:flutter/material.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';

import '../common/code_syntax.dart';
import '../common/copy_code_button.dart';

class SourceCodeView extends StatefulWidget {
  const SourceCodeView({
    required this.source,
    required this.language,
    this.preview = false,
    super.key,
  });

  final String source;
  final String? language;
  final bool preview;

  @override
  State<SourceCodeView> createState() => _SourceCodeViewState();
}

class _SourceCodeViewState extends State<SourceCodeView> {
  final _scroll = ScrollController();
  late final _code = widget.source
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n');
  late final _syntax = CodeSyntax(_code, widget.language ?? 'plaintext');
  late final _lineNumbers = List.generate(
    '\n'.allMatches(_code).length + 1,
    (index) => '${index + 1}',
  ).join('\n');

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.tokens.palette;
    final style = AppTextStyles.meta.copyWith(color: palette.ink);
    final strut = StrutStyle.fromTextStyle(style, forceStrutHeight: true);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.preview)
          SelectionContainer.disabled(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: CopyCodeButton(
                source: widget.source,
                inlineFeedback: true,
              ),
            ),
          ),
        // A short code block leaves the rest of the row tappable.
        Align(
          alignment: AlignmentDirectional.topStart,
          child: Scrollbar(
            controller: _scroll,
            child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.md,
                children: [
                  SelectionContainer.disabled(
                    child: ExcludeSemantics(
                      child: Text(
                        _lineNumbers,
                        textAlign: TextAlign.right,
                        style: style.copyWith(color: palette.ink3),
                        strutStyle: strut,
                      ),
                    ),
                  ),
                  Text.rich(
                    _syntax.span(palette),
                    style: style,
                    strutStyle: strut,
                    textDirection: TextDirection.ltr,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
