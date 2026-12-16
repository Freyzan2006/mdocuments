import 'package:flutter/widgets.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/l10n/app_localizations.dart';

import '../contract/document_viewer_controller.dart';

class DocumentPageIndicator extends StatefulWidget {
  const DocumentPageIndicator({required this.controller, super.key});

  final DocumentViewerController? controller;

  @override
  State<DocumentPageIndicator> createState() => _DocumentPageIndicatorState();
}

class _DocumentPageIndicatorState extends State<DocumentPageIndicator> {
  final _pageInputController = TextEditingController();

  @override
  void dispose() {
    _pageInputController.dispose();
    super.dispose();
  }

  void _showGoToPageDialog() {
    final pages = widget.controller?.pageNavigation;
    if (pages == null) return;

    final l10n = AppLocalizations.of(context)!;
    final currentPage = pages.currentPage ?? 1;
    final totalPages = pages.pageCount;

    _pageInputController.text = currentPage.toString();

    AppDialog.show(
      context: context,
      actionsWrap: false,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.sm,
        children: [
          Icon(AppIcons.fileText, size: 20, color: context.tokens.palette.ink2),
          Text(l10n.minimapJumpToPageHint),
        ],
      ),
      body: OrientationBuilder(
        builder: (context, orientation) {
          final isLandscape = orientation == Orientation.landscape;
          return Center(
            child: SizedBox(
              width: isLandscape ? 120 : 140,
              child: AppNumberInput(
                controller: _pageInputController,
                hint: l10n.minimapJumpToPageHint,
                min: 1,
                max: totalPages,
                autofocus: true,
                onSubmitted: (value) {
                  if (value != null && value >= 1 && value <= totalPages) {
                    pages.goToPage(value);
                  }
                  Navigator.of(context).pop();
                },
              ),
            ),
          );
        },
      ),
      actions: [
        AppTooltip(
          message: l10n.goBack,
          child: AppIconButton(
            icon: AppIcons.arrowLeft,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        AppTooltip(
          message: l10n.minimapJumpToPageHint,
          child: AppIconButton(
            icon: AppIcons.fileText,
            onPressed: () {
              final value = int.tryParse(_pageInputController.text);
              if (value != null && value >= 1 && value <= totalPages) {
                pages.goToPage(value);
              }
              Navigator.of(context).pop();
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    if (controller == null) return const SizedBox.shrink();

    final pages = controller.pageNavigation;
    if (pages != null) {
      // Still nothing to report until the page is known — don't fall through
      // to the percentage here or a paginated document would flash "0%" while
      // it loads.
      final currentPage = pages.currentPage;
      if (currentPage == null) return const SizedBox.shrink();
      return AppTappable(
        onPressed: _showGoToPageDialog,
        child: _chip('$currentPage / ${pages.pageCount}'),
      );
    }

    // No addressable pages: show how far through the document we are. Purely
    // a readout — there is no page to jump to, so it is not tappable.
    final scroll = controller.scrollNavigation;
    if (scroll == null) return const SizedBox.shrink();
    final percent = (scroll.readProgress * 100).round().clamp(0, 100);
    return _chip('$percent%');
  }

  Widget _chip(String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
    decoration: BoxDecoration(
      color: context.tokens.palette.shade,
      borderRadius: AppRadii.pill,
    ),
    child: AppText(
      label,
      variant: AppTextVariant.meta,
      color: context.tokens.palette.ink,
    ),
  );
}
