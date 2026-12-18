import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:reader_documents/core/ui_kit/ui_kit.dart';
import 'package:reader_documents/l10n/app_localizations.dart';

class AboutDeveloperScreen extends StatelessWidget {
  const AboutDeveloperScreen({super.key});

  static const String nickname = 'morilogos';
  static const String youtubeUrl = 'https://youtube.com/@morilogos';
  static const String telegramUrl = 'https://t.me/morilogos';
  static const String instagramUrl = 'https://www.instagram.com/morilogos/';
  static const String githubUrl = 'https://github.com/morilogos/mdocuments';
  static const String privacyPolicyUrl =
      'https://morilogos.github.io/mdocuments/privacy-policy.html';

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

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
                  AppListRow(
                    title: l10n.developerYouTube,
                    leading: AppIcons.monitorPlay,
                    chevron: true,
                    onTap: () => _open(youtubeUrl),
                  ),
                  AppListRow(
                    title: l10n.developerTelegram,
                    leading: AppIcons.send,
                    chevron: true,
                    onTap: () => _open(telegramUrl),
                  ),
                  AppListRow(
                    title: l10n.developerInstagram,
                    leading: AppIcons.camera,
                    chevron: true,
                    onTap: () => _open(instagramUrl),
                  ),
                  AppListRow(
                    title: l10n.developerGitHub,
                    leading: AppIcons.code,
                    value: 'repo',
                    chevron: true,
                    onTap: () => _open(githubUrl),
                  ),
                  AppListRow(
                    title: l10n.developerPrivacyPolicy,
                    leading: AppIcons.shieldCheck,
                    chevron: true,
                    onTap: () => _open(privacyPolicyUrl),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
