import 'package:flutter/widgets.dart';

import '../../../../core/constants/app_info.dart';
import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Kartu aplikasi (`p-12`): logo dalam kotak biru 36px, "INVENTERA Mobile",
/// versi dari [AppInfo] (sama dengan pubspec), dan tagline singkat.
class AppInfoCard extends StatelessWidget {
  const AppInfoCard({super.key});

  static String get versionLabel => 'Versi ${AppInfo.version} (Build ${AppInfo.buildNumber})';

  @override
  Widget build(BuildContext context) {
    final muted = AppTypography.bodySm.copyWith(color: AppColors.onSurfaceVariant);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Row(
            spacing: AppSpacing.md,
            children: [
              const InventeraLogoBadge(logoSize: 20, showShadow: false),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${AppInfo.name} Mobile', style: AppTypography.titleSm),
                    Text(versionLabel, style: muted.tabular),
                  ],
                ),
              ),
            ],
          ),
          Text(AppInfo.tagline, style: muted),
        ],
      ),
    );
  }
}
