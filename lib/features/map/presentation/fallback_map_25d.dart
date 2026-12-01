import 'package:flutter/material.dart';

import '../../../app/l10n/persian_utils.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/audio/sound_engine.dart';
import '../../../core/models/game_models.dart';
import '../../khans/data/khans_data.dart';
import '../../menu/presentation/widgets/persian_ornaments.dart';

/// Pure Flutter 2.5D fallback map displayed cleanly when WebGL is unavailable
/// on older Android GPUs (or inside headless widget/integration tests).
class FallbackMap25D extends StatelessWidget {
  const FallbackMap25D({
    super.key,
    required this.levelsProgress,
    required this.selectedLevelId,
    required this.soundEngine,
    required this.onSelectLevel,
    required this.onEnterLevel,
  });

  final Map<int, PlayerLevelProgress> levelsProgress;
  final int selectedLevelId;
  final SoundEnginePort soundEngine;
  final ValueChanged<int> onSelectLevel;
  final ValueChanged<int> onEnterLevel;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.mapSky,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 220),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ShamsehEmblem(size: 26, color: AppColors.amberLight),
                        SizedBox(width: 10),
                        Text(
                          'نقشه سفر هفت‌خوان رستم',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFFCD34D),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'حالت نمایش ۲.۵ بعدی',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFFCBD5E1),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 760
                        ? 3
                        : constraints.maxWidth >= 460
                            ? 2
                            : 1;
                    final cardW = (constraints.maxWidth - (cols - 1) * 14) / cols;

                    return Wrap(
                      spacing: 14,
                      runSpacing: 14,
                      children: kKhans.map((khan) {
                        final prog = levelsProgress[khan.id];
                        final status = prog?.status ??
                            (khan.id == 1 ? LevelStatus.unlocked : LevelStatus.locked);
                        final isLocked = status == LevelStatus.locked;
                        final isSelected = khan.id == selectedLevelId;

                        return SizedBox(
                          width: cardW,
                          child: InkWell(
                            onTap: () {
                              soundEngine.playSelectKhan();
                              onSelectLevel(khan.id);
                              if (!isLocked) {
                                onEnterLevel(khan.id);
                              }
                            },
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isLocked
                                    ? const Color(0xB81E293B)
                                    : const Color(0xFF173058),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.amberLight
                                      : isLocked
                                          ? const Color(0xFF475569)
                                          : AppColors.amberLight.withValues(alpha: 0.45),
                                  width: isSelected ? 2 : 1.2,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: SizedBox(
                                      height: 132,
                                      width: double.infinity,
                                      child: ColorFiltered(
                                        colorFilter: isLocked
                                            ? const ColorFilter.mode(
                                                Color(0x881E293B),
                                                BlendMode.darken,
                                              )
                                            : const ColorFilter.mode(
                                                Colors.transparent,
                                                BlendMode.multiply,
                                              ),
                                        child: Image.asset(
                                          khan.assetImagePath,
                                          cacheWidth: 360,
                                          gaplessPlayback: true,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => Container(
                                            color: AppColors.lapisMid,
                                            alignment: Alignment.center,
                                            child: Text(
                                              khan.shortTitleFa,
                                              style: const TextStyle(color: Colors.white),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          khan.shortTitleFa,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14.5,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                      if (status == LevelStatus.completed)
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              toPersianDigits(prog?.bestStars ?? 0),
                                              style: const TextStyle(
                                                color: AppColors.amberLight,
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            const SizedBox(width: 2),
                                            const Icon(
                                              Icons.check_circle_rounded,
                                              color: AppColors.emeraldText,
                                              size: 18,
                                            ),
                                          ],
                                        )
                                      else if (status == LevelStatus.unlocked)
                                        const Icon(
                                          Icons.explore_rounded,
                                          color: AppColors.amberLight,
                                          size: 18,
                                        )
                                      else
                                        const Icon(
                                          Icons.lock_rounded,
                                          color: Color(0xFF94A3B8),
                                          size: 17,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    khan.mapDescriptionFa,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      height: 1.55,
                                      color: Color(0xFFCBD5E1),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
