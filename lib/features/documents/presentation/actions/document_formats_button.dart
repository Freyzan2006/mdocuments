import 'package:flutter/widgets.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/l10n/app_localizations.dart';

import '../../data/models/document_file.dart';

class DocumentFormatsButton extends StatelessWidget {
  const DocumentFormatsButton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final title = l10n.supportedDocumentFormats;
    return AppTooltip(
      message: title,
      child: AppIconButton(
        icon: AppIcons.files,
        semanticsLabel: title,
        onPressed: () => AppSheet.showContent<void>(
          context: context,
          dismissLabel: l10n.cancel,
          builder: (context, scrollController) => SingleChildScrollView(
            controller: scrollController,
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: _DocumentFormats(title: title),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DocumentFormats extends StatelessWidget {
  const _DocumentFormats({required this.title});

  static const _maxInlineExtensions = 3;

  final String title;

  @override
  Widget build(BuildContext context) {
    final inlineFormats = DocumentType.supported
        .where((type) => type.extensions.length <= _maxInlineExtensions)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        Semantics(
          header: true,
          child: AppText(title, variant: AppTextVariant.title),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final cardWidth = width >= 264
                ? (width - AppSpacing.sm) / 2
                : width;
            final fullWidthIndex = inlineFormats.length.isOdd
                ? inlineFormats.length - 1
                : -1;
            return Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final (index, type) in inlineFormats.indexed)
                  SizedBox(
                    width: index == fullWidthIndex ? width : cardWidth,
                    child: _FormatCard(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: AppSpacing.sm,
                          children: [
                            Row(
                              spacing: AppSpacing.sm,
                              children: [
                                _FormatIcon(type: type),
                                Expanded(
                                  child: AppText(
                                    type.label,
                                    variant: AppTextVariant.item,
                                  ),
                                ),
                              ],
                            ),
                            _Extensions(type: type),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        for (final type in DocumentType.supported)
          if (type.extensions.length > _maxInlineExtensions)
            _ExpandableFormat(key: ValueKey(type), type: type),
      ],
    );
  }
}

class _ExpandableFormat extends StatefulWidget {
  const _ExpandableFormat({required this.type, super.key});

  final DocumentType type;

  @override
  State<_ExpandableFormat> createState() => _ExpandableFormatState();
}

class _ExpandableFormatState extends State<_ExpandableFormat> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final type = widget.type;
    final count = AppLocalizations.of(context)!
        .formatExtensionCount(type.extensions.length);
    final palette = context.tokens.palette;

    return _FormatCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            expanded: _expanded,
            child: AppTappable.builder(
              onPressed: () => setState(() => _expanded = !_expanded),
              builder: (context, state) => AppFocusRing(
                visible: state.focused,
                borderRadius: AppRadii.md,
                child: ColoredBox(
                  color: state.pressed
                      ? palette.shade
                      : const Color(0x00000000),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      spacing: AppSpacing.md,
                      children: [
                        _FormatIcon(type: type),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppText(type.label, variant: AppTextVariant.item),
                              AppText(count, variant: AppTextVariant.caption),
                            ],
                          ),
                        ),
                        Icon(
                          _expanded ? AppIcons.chevronUp : AppIcons.chevronDown,
                          size: 18,
                          color: palette.ink2,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.md,
              ),
              child: _Extensions(type: type),
            ),
        ],
      ),
    );
  }
}

class _FormatCard extends StatelessWidget {
  const _FormatCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.tokens.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.paper,
        borderRadius: AppRadii.md,
        border: Border.all(color: palette.rule),
      ),
      child: ClipRRect(borderRadius: AppRadii.md, child: child),
    );
  }
}

class _FormatIcon extends StatelessWidget {
  const _FormatIcon({required this.type});

  final DocumentType type;

  @override
  Widget build(BuildContext context) {
    final palette = context.tokens.palette;
    final (icon, light, dark) = switch (type) {
      DocumentType.pdf => (
        LucideIcons.fileText,
        const Color(0xFFAE3442),
        const Color(0xFFFFA2AF),
      ),
      DocumentType.docx => (
        LucideIcons.filePenLine,
        const Color(0xFF295CB5),
        const Color(0xFF9DBDFF),
      ),
      DocumentType.powerpoint => (
        LucideIcons.presentation,
        const Color(0xFFB54B24),
        const Color(0xFFFFB49A),
      ),
      DocumentType.doc => (
        LucideIcons.fileType,
        const Color(0xFF3E5186),
        const Color(0xFFB2BFF6),
      ),
      DocumentType.djvu => (
        LucideIcons.scanLine,
        const Color(0xFF8D5719),
        const Color(0xFFF5BC77),
      ),
      DocumentType.plainText => (
        LucideIcons.alignLeft,
        const Color(0xFF24665C),
        const Color(0xFF8AD4C6),
      ),
      DocumentType.markdown => (
        LucideIcons.notebookPen,
        const Color(0xFF7548A7),
        const Color(0xFFD5AAFF),
      ),
      DocumentType.sourceCode => (
        LucideIcons.codeXml,
        const Color(0xFF235F87),
        const Color(0xFF8FCEF4),
      ),
      _ => (AppIcons.file, palette.ink2, palette.ink2),
    };
    final color = palette.isDark ? dark : light;

    return Container(
      width: AppSpacing.xl2,
      height: AppSpacing.xl2,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: AppRadii.sm,
      ),
      child: Icon(icon, size: 18, color: color),
    );
  }
}

class _Extensions extends StatelessWidget {
  const _Extensions({required this.type});

  final DocumentType type;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.xs,
    runSpacing: AppSpacing.xs,
    children: [
      for (final extension in type.extensions)
        DecoratedBox(
          decoration: BoxDecoration(
            color: context.tokens.palette.shade,
            borderRadius: AppRadii.xs,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            child: AppText('.$extension', variant: AppTextVariant.code),
          ),
        ),
    ],
  );
}
