import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/l10n/app_localizations.dart';

class AboutDeveloperScreen extends StatelessWidget {
  const AboutDeveloperScreen({super.key});

  static const String nickname = 'morilogos';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return AppScaffold(
      header: AppHeader(
        title: l10n.aboutDeveloperTitle,
        backLabel: l10n.goBack,
        onBackTap: () => Navigator.of(context).maybePop(),
      ),
      child: AppScrollArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppHeader.topInset(context) + AppSpacing.lg,
            AppSpacing.lg,
            MediaQuery.paddingOf(context).bottom + AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.xl,
            children: [
              Column(
                spacing: AppSpacing.sm,
                children: [
                  ClipRRect(
                    borderRadius: AppRadii.lg,
                    child: Image.asset(
                      'assets/icon/developer_logo.jpg',
                      width: 72,
                      height: 72,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const AppGap.xs(),
                  AppText(
                    nickname,
                    variant: AppTextVariant.title,
                    textAlign: TextAlign.center,
                  ),
                  AppText(
                    l10n.aboutDeveloperBody,
                    variant: AppTextVariant.caption,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
              AppListGroup(
                children: [
                  for (final link in DeveloperLink.all(l10n))
                    _DeveloperLinkRow(link: link),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DeveloperLink {
  const DeveloperLink({
    required this.title,
    required this.icon,
    required this.url,
    this.value,
  });

  static List<DeveloperLink> all(AppLocalizations l10n) => [
    DeveloperLink(
      title: l10n.developerYouTube,
      icon: AppIcons.monitorPlay,
      url: Uri.parse('https://youtube.com/@morilogos'),
    ),
    DeveloperLink(
      title: l10n.developerTelegram,
      icon: AppIcons.send,
      url: Uri.parse('https://t.me/morilogos'),
    ),
    DeveloperLink(
      title: l10n.developerInstagram,
      icon: AppIcons.camera,
      url: Uri.parse('https://www.instagram.com/morilogos/'),
    ),
    DeveloperLink(
      title: l10n.developerGitHub,
      icon: AppIcons.code,
      url: Uri.parse('https://github.com/morilogos/mdocuments'),
      value: 'repo',
    ),
    DeveloperLink(
      title: l10n.developerPrivacyPolicy,
      icon: AppIcons.shieldCheck,
      url: Uri.parse(
        'https://morilogos.github.io/mdocuments/privacy-policy.html',
      ),
    ),
  ];

  final String title;
  final IconData icon;
  final Uri url;
  final String? value;

  Future<void> open() => launchUrl(url, mode: LaunchMode.externalApplication);
}

class _DeveloperLinkRow extends StatelessWidget {
  const _DeveloperLinkRow({required this.link});

  final DeveloperLink link;

  @override
  Widget build(BuildContext context) => AppListRow(
    title: link.title,
    leading: link.icon,
    value: link.value,
    trailing: const Icon(AppIcons.externalLink, size: 18),
    onTap: link.open,
  );
}
