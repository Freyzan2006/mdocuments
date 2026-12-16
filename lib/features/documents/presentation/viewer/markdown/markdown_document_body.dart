import 'package:flutter/widgets.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'markdown_code_block.dart';
import 'markdown_document_style.dart';

class MarkdownDocumentBody extends StatelessWidget {
  const MarkdownDocumentBody({
    required this.content,
    this.preview = false,
    super.key,
  });

  final String content;
  final bool preview;

  static Future<void> _openLink(String text, String? href, String title) async {
    final uri = href == null ? null : Uri.tryParse(href);
    if (uri == null ||
        uri.host.isEmpty ||
        (uri.scheme != 'https' && uri.scheme != 'http')) {
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) => MarkdownBody(
    data: content,
    builders: {'pre': MarkdownCodeBlockBuilder(showCopyButton: !preview)},
    styleSheet: markdownDocumentStyle(context),
    onTapLink: preview ? null : _openLink,
    imageBuilder: markdownImageDescription,
  );
}
