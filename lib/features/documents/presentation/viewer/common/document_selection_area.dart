import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SelectedContent;
import 'package:flutter/services.dart';
import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/features/documents/data/models/document_highlight.dart';

import '../contract/document_text_selection.dart';
import '../contract/document_viewer.dart';

/// Connects Flutter's selectable text to the document reader's common menu.
class DocumentSelectionArea extends StatefulWidget {
  const DocumentSelectionArea({
    required this.buildContextMenu,
    required this.child,
    this.onBackgroundTap,
    super.key,
  });

  final DocumentContextMenuBuilder buildContextMenu;
  final Widget child;
  final VoidCallback? onBackgroundTap;

  @override
  State<DocumentSelectionArea> createState() => DocumentSelectionAreaState();
}

class DocumentSelectionAreaState extends State<DocumentSelectionArea> {
  final _selectionArea = GlobalKey<SelectionAreaState>();
  final _controls = AppTextSelectionControls();
  String _text = '';
  bool _allSelected = false;

  void _onSelectionChanged(SelectedContent? content) {
    _text = content?.plainText ?? '';
    _allSelected = false;
  }

  void clearSelection() {
    final region = _selectionArea.currentState?.selectableRegion;
    region?.hideToolbar();
    region?.clearSelection();
  }

  void _onBackgroundTap() {
    clearSelection();
    widget.onBackgroundTap?.call();
  }

  void _selectAll(SelectableRegionState region) {
    if (!region.mounted) return;
    region.selectAll(SelectionChangedCause.toolbar);
    _allSelected = _text.isNotEmpty;
  }

  Widget _buildMenu(BuildContext context, SelectableRegionState region) {
    final menu = widget.buildContextMenu(
      context,
      _RegionTextSelection(_text, _allSelected, () => _selectAll(region)),
      () {
        if (!region.mounted) return;
        region.hideToolbar();
        region.clearSelection();
      },
    );
    if (menu == null) return const SizedBox.shrink();

    final anchors = region.contextMenuAnchors;
    final padding =
        MediaQuery.paddingOf(context) + const EdgeInsets.all(AppSpacing.sm);
    final origin = Offset(padding.left, padding.top);
    const gap = Offset(0, AppSpacing.sm);
    return Padding(
      padding: padding,
      child: CustomSingleChildLayout(
        delegate: _DocumentSelectionMenuLayout(
          anchorAbove: anchors.primaryAnchor - origin - gap,
          anchorBelow:
              (anchors.secondaryAnchor ?? anchors.primaryAnchor) - origin + gap,
        ),
        child: menu,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SelectionArea(
    key: _selectionArea,
    selectionControls: _controls,
    onSelectionChanged: _onSelectionChanged,
    contextMenuBuilder: _buildMenu,
    child: widget.onBackgroundTap == null
        ? widget.child
        : Stack(
            children: [
              // Let blank space receive taps without covering text or links.
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: _onBackgroundTap,
                ),
              ),
              widget.child,
            ],
          ),
  );
}

/// A selection may extend far beyond the viewport after Select All.
class _DocumentSelectionMenuLayout extends TextSelectionToolbarLayoutDelegate {
  _DocumentSelectionMenuLayout({
    required super.anchorAbove,
    required super.anchorBelow,
  });

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final position = super.getPositionForChild(size, childSize);
    final bottom = (size.height - childSize.height).clamp(0.0, size.height);
    return Offset(position.dx, position.dy.clamp(0.0, bottom));
  }
}

class _RegionTextSelection implements DocumentTextSelection {
  const _RegionTextSelection(
    this._text,
    this.isSelectingAllText,
    this._selectAll,
  );

  final String _text;

  @override
  final bool isSelectingAllText;

  final VoidCallback _selectAll;

  @override
  void selectAllText() => _selectAll();

  @override
  bool get isCopyAllowed => true;

  @override
  bool get hasSelectedText => _text.isNotEmpty;

  @override
  Future<String> getSelectedText() async => _text;

  @override
  void copyTextSelection() => Clipboard.setData(ClipboardData(text: _text));

  @override
  DocumentHighlightDraft? get highlightDraft => null;
}
