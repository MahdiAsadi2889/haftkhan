import 'package:flutter/material.dart';

import '../../../app/l10n/persian_utils.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/audio/sound_engine.dart';
import '../../../core/models/game_models.dart';
import '../../menu/presentation/widgets/persian_ornaments.dart';

class VictoryDialog extends StatelessWidget {
  const VictoryDialog({
    super.key,
    required this.khan,
    required this.stars,
    required this.score,
    required this.moves,
    required this.newlyUnlockedLevelId,
    required this.soundEngine,
    required this.onReplay,
    required this.onBackToMap,
    required this.onNextKhan,
  });

  final KhanDefinition khan;
  final int stars;
  final int score;
  final int moves;
  final int? newlyUnlockedLevelId;
  final SoundEnginePort soundEngine;
  final VoidCallback onReplay;
  final VoidCallback onBackToMap;
  final ValueChanged<int> onNextKhan;

  @override
  Widget build(BuildContext context) {
    final isFinalKhan = khan.id == 7;
    final nextKhanId = khan.id < 7 ? khan.id + 1 : null;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.parchment,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.saffron, width: 2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x73091326),
                blurRadius: 28,
                offset: Offset(0, 12),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Ornamental Lapis Header
                Stack(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [AppColors.lapisMid, AppColors.lapis],
                        ),
                        border: Border(
                          bottom: BorderSide(
                            color: AppColors.saffron.withValues(alpha: 0.5),
                            width: 1.5,
                          ),
                        ),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFF59E0B), AppColors.saffron],
                              ),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.amber.shade200.withValues(alpha: 0.5),
                              ),
                            ),
                            child: const Icon(
                              Icons.emoji_events_rounded,
                              color: Colors.white,
                              size: 32,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const ShamsehEmblem(size: 20, color: AppColors.amberLight),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  khan.encouragementFa,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.amberLight,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              const ShamsehEmblem(size: 20, color: AppColors.amberLight),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isFinalKhan
                                ? 'تبریک بزرگ! هر هفت خوان رستم را با سربلندی به پایان رساندی!'
                                : khan.titleFa,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 13.5, color: Color(0xFFE2E8F0)),
                          ),
                        ],
                      ),
                    ),
                    const Positioned(
                      top: 8,
                      right: 8,
                      child: PersianCornerFiligree(size: 30, color: AppColors.amberLight),
                    ),
                    const Positioned(
                      top: 8,
                      left: 8,
                      child: PersianCornerFiligree(
                        size: 30,
                        color: AppColors.amberLight,
                        mirrorX: true,
                      ),
                    ),
                  ],
                ),

                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      // 1-3 Stars
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(3, (index) {
                          final earned = (index + 1) <= stars;
                          return Container(
                            width: 54,
                            height: 54,
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            decoration: BoxDecoration(
                              color: earned ? const Color(0xFFFEF3C7) : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: earned ? AppColors.saffron : const Color(0xFFCBD5E1),
                              ),
                            ),
                            child: Icon(
                              earned ? Icons.star_rounded : Icons.star_outline_rounded,
                              size: 34,
                              color: earned ? AppColors.saffron : const Color(0xFF94A3B8),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 16),

                      // Score & Moves
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.sandstone,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.lapis.withValues(alpha: 0.1),
                                ),
                              ),
                              child: Column(
                                children: [
                                  const Text(
                                    'امتیاز کسب‌شده',
                                    style: TextStyle(fontSize: 12, color: AppColors.slateMuted),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    toPersianDigits(score),
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.saffron,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.sandstone,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.lapis.withValues(alpha: 0.1),
                                ),
                              ),
                              child: Column(
                                children: [
                                  const Text(
                                    'تعداد حرکت',
                                    style: TextStyle(fontSize: 12, color: AppColors.slateMuted),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    toPersianDigits(moves),
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.lapis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Collectible Medal Banner
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.turquoise.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.turquoise.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.turquoise,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.workspace_premium_rounded,
                                color: Colors.white,
                                size: 26,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'نشان افتخار دریافت شد',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.turquoise,
                                    ),
                                  ),
                                  Text(
                                    khan.rewardTitleFa,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.lapis,
                                    ),
                                  ),
                                  Text(
                                    khan.rewardDescriptionFa,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.slateMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      if (newlyUnlockedLevelId != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFFDE68A)),
                          ),
                          child: Text(
                            'مسیر نقشه روشن شد و خوان ${toPersianDigits(newlyUnlockedLevelId!)} باز شد!',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: AppColors.saffronDark,
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        alignment: WrapAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () {
                              soundEngine.playTap();
                              onReplay();
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.lapis,
                              side: BorderSide(color: AppColors.lapis.withValues(alpha: 0.25)),
                              minimumSize: const Size(118, 46),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(Icons.replay_rounded, size: 18),
                            label: const Text('بازی دوباره'),
                          ),
                          ElevatedButton.icon(
                            onPressed: () {
                              soundEngine.playTap();
                              onBackToMap();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.lapis,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(138, 46),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(Icons.map_rounded, size: 18),
                            label: const Text('بازگشت به نقشه'),
                          ),
                          if (nextKhanId != null)
                            ElevatedButton.icon(
                              onPressed: () {
                                soundEngine.playTap();
                                onNextKhan(nextKhanId);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.saffron,
                                foregroundColor: Colors.white,
                                minimumSize: const Size(132, 46),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: const Icon(Icons.arrow_back_rounded, size: 18),
                              label: const Text('خوان بعدی'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
