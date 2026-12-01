import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/l10n/persian_utils.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/models/game_models.dart';
import '../../../core/sync/game_notifier.dart';
import '../../khans/data/khans_data.dart';
import 'widgets/persian_ornaments.dart';

class MainMenuScreen extends ConsumerWidget {
  const MainMenuScreen({
    super.key,
    required this.onStartMap,
    required this.onContinueGame,
    required this.onOpenProgress,
    required this.onOpenSettings,
  });

  final VoidCallback onStartMap;
  final ValueChanged<int> onContinueGame;
  final VoidCallback onOpenProgress;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gameState = ref.watch(gameNotifierProvider);
    final snapshot = gameState.snapshot;
    final notifier = ref.read(gameNotifierProvider.notifier);
    final sound = ref.read(soundEngineProvider);

    final continueLevelId = snapshot.player.lastPlayedLevel.clamp(1, 7);
    final continueKhan = getKhanById(continueLevelId);
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 900;

    void handleFirstAudio() {
      sound.playTap();
      sound.unlockAndStartMusic();
    }

    return Scaffold(
      backgroundColor: AppColors.parchment,
      body: Column(
        children: [
          // Clean Top Bar
          Container(
            decoration: BoxDecoration(
              color: AppColors.parchment.withValues(alpha: 0.96),
              border: Border(
                bottom: BorderSide(
                  color: AppColors.saffron.withValues(alpha: 0.25),
                ),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ShamsehEmblem(size: 24, color: AppColors.saffron),
                        SizedBox(width: 8),
                        Text(
                          'هفت‌خوان',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: AppColors.lapis,
                          ),
                        ),
                      ],
                    ),
                    if (width >= 660)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton(
                            onPressed: () {
                              handleFirstAudio();
                              onStartMap();
                            },
                            child: const Text(
                              'نقشه سه‌بعدی',
                              style: TextStyle(
                                color: AppColors.slateBody,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              handleFirstAudio();
                              onOpenProgress();
                            },
                            child: const Text(
                              'پیشرفت من',
                              style: TextStyle(
                                color: AppColors.slateBody,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              handleFirstAudio();
                              onOpenSettings();
                            },
                            child: const Text(
                              'تنظیمات',
                              style: TextStyle(
                                color: AppColors.slateBody,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: () => notifier.updateAudioSettings(
                            soundEnabled: !snapshot.player.soundEnabled,
                            musicEnabled: snapshot.player.musicEnabled,
                          ),
                          tooltip: snapshot.player.soundEnabled
                              ? 'قطع افکت صوتی'
                              : 'روشن کردن افکت صوتی',
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.sandstone,
                            foregroundColor: snapshot.player.soundEnabled
                                ? AppColors.lapis
                                : const Color(0xFF94A3B8),
                            minimumSize: const Size(44, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(
                                color: AppColors.lapis.withValues(alpha: 0.14),
                              ),
                            ),
                          ),
                          icon: Icon(
                            snapshot.player.soundEnabled
                                ? Icons.volume_up_rounded
                                : Icons.volume_off_rounded,
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: () => notifier.updateAudioSettings(
                            soundEnabled: snapshot.player.soundEnabled,
                            musicEnabled: !snapshot.player.musicEnabled,
                          ),
                          tooltip: snapshot.player.musicEnabled
                              ? 'قطع موسیقی'
                              : 'روشن کردن موسیقی',
                          style: IconButton.styleFrom(
                            backgroundColor: snapshot.player.musicEnabled
                                ? AppColors.saffron
                                : AppColors.sandstone,
                            foregroundColor: snapshot.player.musicEnabled
                                ? Colors.white
                                : const Color(0xFF94A3B8),
                            minimumSize: const Size(44, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(
                                color: snapshot.player.musicEnabled
                                    ? AppColors.saffron
                                    : AppColors.lapis.withValues(alpha: 0.14),
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.music_note_rounded),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Scrollable Responsive Body
          Expanded(
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: isWide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: _buildHeroSection(
                                  snapshot,
                                  continueKhan,
                                  handleFirstAudio,
                                  sound,
                                ),
                              ),
                              const SizedBox(width: 28),
                              Expanded(
                                child: _buildTapestryCard(snapshot, sound),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildHeroSection(
                                snapshot,
                                continueKhan,
                                handleFirstAudio,
                                sound,
                              ),
                              const SizedBox(height: 22),
                              _buildTapestryCard(snapshot, sound),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroSection(
    GameSnapshot snapshot,
    KhanDefinition continueKhan,
    VoidCallback handleFirstAudio,
    dynamic sound,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'برگرفته از شاهنامه حکیم ابوالقاسم فردوسی',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: AppColors.turquoise,
              ),
            ),
            Text('·', style: TextStyle(color: AppColors.turquoise)),
            Text(
              'ویژه ۷ تا ۱۳ سال',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: AppColors.turquoise,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const Text(
          'هفت‌خوان: افسانه‌های ایران',
          style: TextStyle(
            fontSize: 32,
            height: 1.25,
            fontWeight: FontWeight.bold,
            color: AppColors.lapis,
          ),
        ),
        const SizedBox(height: 10),
        Text.rich(
          TextSpan(
            style: const TextStyle(
              fontSize: 15.5,
              height: 1.75,
              color: AppColors.slateBody,
            ),
            children: [
              const TextSpan(text: 'خوش آمدی '),
              TextSpan(
                text: snapshot.player.displayName,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.lapis,
                ),
              ),
              const TextSpan(
                text:
                    '! همراه با رستم دستان و اسب وفادارش «رخش» از هفت سرزمین شگفت‌انگیز بگذر، داستان هر خوان را بشنو و با حل پازل‌های تصویری نشان پهلوانی به دست آور.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Primary CTAs
        Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            if (snapshot.hasAnyProgress)
              ElevatedButton.icon(
                onPressed: () {
                  sound.unlockAndStartMusic();
                  onContinueGame(continueKhan.id);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.saffron,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(190, 52),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.play_arrow_rounded, size: 22),
                label: Text('ادامه بازی (${continueKhan.shortTitleFa})'),
              ),
            ElevatedButton.icon(
              onPressed: () {
                handleFirstAudio();
                onStartMap();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    snapshot.hasAnyProgress ? AppColors.lapis : AppColors.saffron,
                foregroundColor: Colors.white,
                minimumSize: const Size(170, 52),
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.explore_rounded, size: 20),
              label: Text(
                snapshot.hasAnyProgress ? 'نقشه سه‌بعدی هفت‌خوان' : 'شروع بازی',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Secondary action cards
        LayoutBuilder(
          builder: (context, constraints) {
            final twoCols = constraints.maxWidth >= 460;
            final progressCard = _MenuStatCard(
              icon: Icons.emoji_events_rounded,
              iconColor: AppColors.turquoise,
              title: 'پیشرفت من',
              subtitle:
                  '${toPersianDigits(snapshot.completedCount)} از ${toPersianDigits(7)} خوان · ${toPersianDigits(snapshot.player.totalStars)} ستاره',
              trailing: const Icon(
                Icons.star_rounded,
                color: AppColors.saffron,
                size: 18,
              ),
              onTap: () {
                handleFirstAudio();
                onOpenProgress();
              },
            );

            final settingsCard = _MenuStatCard(
              icon: Icons.settings_rounded,
              iconColor: AppColors.lapis,
              title: 'تنظیمات و صدا',
              subtitle: 'نام پهلوان، موسیقی و همگام‌سازی',
              onTap: () {
                handleFirstAudio();
                onOpenSettings();
              },
            );

            if (twoCols) {
              return Row(
                children: [
                  Expanded(child: progressCard),
                  const SizedBox(width: 12),
                  Expanded(child: settingsCard),
                ],
              );
            }
            return Column(
              children: [
                progressCard,
                const SizedBox(height: 10),
                settingsCard,
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildTapestryCard(GameSnapshot snapshot, dynamic sound) {
    return RepaintBoundary(
      child: Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF17325B), AppColors.lapis],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.saffron.withValues(alpha: 0.5),
          width: 1.8,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40091326),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          const Positioned(
            top: 8,
            right: 8,
            child: PersianCornerFiligree(size: 32, color: Color(0x66FBBF24)),
          ),
          const Positioned(
            bottom: 8,
            left: 8,
            child: PersianCornerFiligree(
              size: 32,
              color: Color(0x66FBBF24),
              rotate180: true,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'هفت منزل سفر رستم',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFFCD34D),
                      ),
                    ),
                    Text(
                      '${toPersianDigits(snapshot.rewards.length)} نشان از ${toPersianDigits(7)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFFCBD5E1),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 420 ? 3 : 2;
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: kKhans.map((khan) {
                        final prog = snapshot.levelsProgress[khan.id];
                        final status = prog?.status ??
                            (khan.id == 1 ? LevelStatus.unlocked : LevelStatus.locked);
                        final isLocked = status == LevelStatus.locked;
                        final isLastFull = khan.id == 7 && cols == 2;
                        final itemWidth = isLastFull
                            ? constraints.maxWidth
                            : (constraints.maxWidth - (cols - 1) * 10) / cols;

                        return SizedBox(
                          width: itemWidth,
                          height: isLastFull ? 132 : 124,
                          child: InkWell(
                            onTap: () {
                              sound.unlockAndStartMusic();
                              if (!isLocked) {
                                onContinueGame(khan.id);
                              } else {
                                sound.playTap();
                                onStartMap();
                              }
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: status == LevelStatus.completed
                                      ? AppColors.emeraldText.withValues(alpha: 0.7)
                                      : status == LevelStatus.unlocked
                                          ? AppColors.amberLight.withValues(alpha: 0.75)
                                          : Colors.white.withValues(alpha: 0.16),
                                  width: 1.4,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ColorFiltered(
                                    colorFilter: isLocked
                                        ? const ColorFilter.mode(
                                            Color(0x801E293B),
                                            BlendMode.darken,
                                          )
                                        : const ColorFilter.mode(
                                            Colors.transparent,
                                            BlendMode.multiply,
                                          ),
                                    child: Image.asset(
                                      khan.assetImagePath,
                                      cacheWidth: 320,
                                      gaplessPlayback: true,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(
                                        color: const Color(0xFF1B365D),
                                      ),
                                    ),
                                  ),
                                  Align(
                                    alignment: Alignment.bottomCenter,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 7,
                                      ),
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.bottomCenter,
                                          end: Alignment.topCenter,
                                          colors: [
                                            Color(0xE0000000),
                                            Color(0x70000000),
                                            Colors.transparent,
                                          ],
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              khan.shortTitleFa,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          if (status == LevelStatus.completed)
                                            const Icon(
                                              Icons.check_circle_rounded,
                                              color: AppColors.emeraldText,
                                              size: 16,
                                            )
                                          else if (status == LevelStatus.unlocked)
                                            const Icon(
                                              Icons.play_arrow_rounded,
                                              color: Color(0xFFFCD34D),
                                              size: 17,
                                            )
                                          else
                                            const Icon(
                                              Icons.lock_rounded,
                                              color: Color(0xFFCBD5E1),
                                              size: 15,
                                            ),
                                        ],
                                      ),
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
        ],
      ),
    ),
    );
  }
}

class _MenuStatCard extends StatelessWidget {
  const _MenuStatCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.trailing,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.sandstone,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppColors.lapis.withValues(alpha: 0.12),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: iconColor, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: AppColors.lapis,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.slateMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}
