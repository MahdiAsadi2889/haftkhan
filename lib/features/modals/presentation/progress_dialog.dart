import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/l10n/persian_utils.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/models/game_models.dart';
import '../../../core/sync/game_notifier.dart';
import '../../khans/data/khans_data.dart';
import '../../menu/presentation/widgets/persian_ornaments.dart';

class ProgressDialog extends ConsumerWidget {
  const ProgressDialog({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gameState = ref.watch(gameNotifierProvider);
    final snapshot = gameState.snapshot;
    final sound = ref.read(soundEngineProvider);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 660),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.parchment,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.saffron.withValues(alpha: 0.55),
              width: 1.8,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x73091326),
                blurRadius: 28,
                offset: Offset(0, 12),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.lapis, AppColors.lapisMid, AppColors.lapisDark],
                  ),
                  border: Border(
                    bottom: BorderSide(color: AppColors.saffron.withValues(alpha: 0.45)),
                  ),
                ),
                child: Row(
                  children: [
                    const ShamsehEmblem(size: 24, color: AppColors.amberLight),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'کارنامه پهلوانی ${snapshot.player.displayName}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        sound.playTap();
                        onClose();
                      },
                      tooltip: 'بستن',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.12),
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _KpiTile(
                              label: 'خوان‌های تکمیل‌شده',
                              value:
                                  '${toPersianDigits(snapshot.completedCount)} از ${toPersianDigits(7)}',
                              valueColor: AppColors.turquoise,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _KpiTile(
                              label: 'مجموع ستاره‌ها',
                              value:
                                  '${toPersianDigits(snapshot.player.totalStars)} از ${toPersianDigits(21)}',
                              valueColor: AppColors.saffron,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _KpiTile(
                              label: 'امتیاز کل',
                              value: toPersianDigits(snapshot.player.totalPoints),
                              valueColor: AppColors.lapis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      ...kKhans.map((khan) {
                        final prog = snapshot.levelsProgress[khan.id];
                        final status = prog?.status ??
                            (khan.id == 1 ? LevelStatus.unlocked : LevelStatus.locked);
                        final clearedDiffs = Difficulty.values
                            .where((d) => prog?.difficultyProgress.containsKey(d) ?? false)
                            .map(getDifficultyGridBadgeFa)
                            .toList();

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.sandstone,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.lapis.withValues(alpha: 0.12),
                            ),
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.asset(
                                  khan.assetImagePath,
                                  width: 50,
                                  height: 50,
                                  cacheWidth: 160,
                                  gaplessPlayback: true,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    width: 50,
                                    height: 50,
                                    color: AppColors.lapisMid,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      khan.titleFa,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13.5,
                                        color: AppColors.lapis,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 2,
                                      children: [
                                        Text(
                                          getDifficultyLabelFa(
                                            prog?.selectedDifficulty ?? Difficulty.easy,
                                          ),
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.slateMuted,
                                          ),
                                        ),
                                        if (status == LevelStatus.completed &&
                                            (prog?.bestScore ?? 0) > 0)
                                          Text(
                                            '· بهترین امتیاز: ${toPersianDigits(prog!.bestScore)}',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: AppColors.slateMuted,
                                            ),
                                          ),
                                        if (clearedDiffs.isNotEmpty)
                                          Text(
                                            '· سطوح تکمیل: ${clearedDiffs.join('، ')}',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: AppColors.turquoise,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (status == LevelStatus.completed)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.star_rounded,
                                      color: AppColors.saffron,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      toPersianDigits(prog?.bestStars ?? 0),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.saffron,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    const Icon(
                                      Icons.check_circle_rounded,
                                      color: AppColors.turquoise,
                                      size: 20,
                                    ),
                                  ],
                                )
                              else if (status == LevelStatus.unlocked)
                                const Text(
                                  'آماده بازی',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.saffronDark,
                                  ),
                                )
                              else
                                const Icon(
                                  Icons.lock_rounded,
                                  color: Color(0xFF94A3B8),
                                  size: 18,
                                ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.sandstone,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.saffron.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: AppColors.slateMuted),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}
