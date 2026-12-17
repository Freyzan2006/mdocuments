import 'package:url_launcher/url_launcher.dart';

Future<void> openDocumentWebLink(
  String text,
  String? href,
  String title,
) async {
  final uri = href == null ? null : Uri.tryParse(href);
  if (uri == null ||
      uri.host.isEmpty ||
      (uri.scheme != 'https' && uri.scheme != 'http')) {
    return;
  }
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}
