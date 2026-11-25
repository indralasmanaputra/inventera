import 'package:flutter/widgets.dart';

import '../../../../core/theme/theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Tombol "Aksi Cepat": kartu p-12, kotak ikon 40px + label `label-sm` (gap-8).
class QuickActionCard extends StatelessWidget {
  const QuickActionCard({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.tone = IconTileTone.primarySoft,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final IconTileTone tone;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      onPressed: onPressed,
      semanticLabel: label,
      child: Column(
        spacing: AppSpacing.sm,
        children: [
          IconTile.large(icon: icon, tone: tone),
          Text(
            label,
            style: AppTypography.labelSm,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
