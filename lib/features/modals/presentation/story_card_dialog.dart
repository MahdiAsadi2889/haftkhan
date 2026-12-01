import 'package:flutter/material.dart';

import '../../../app/l10n/persian_utils.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/audio/sound_engine.dart';
import '../../../core/models/game_models.dart';

class _DifficultyOption {
  const _DifficultyOption({
    required this.id,
    required this.title,
    required this.subtitle,
  });

  final Difficulty id;
  final String title;
  final String subtitle;
}

const List<_DifficultyOption> _difficultyOptions = [
  _DifficultyOption(
    id: Difficulty.easy,
    title: 'آسان (۳×۳)',
    subtitle: '۹ قطعه · مناسب ۷ تا ۹ سال',
  ),
  _DifficultyOption(
    id: Difficulty.medium,
    title: 'متوسط (۴×۴)',
    subtitle: '۱۶ قطعه · چالش متعادل',
  ),
  _DifficultyOption(
    id: Difficulty.hard,
    title: 'سخت (۵×۵)',
    subtitle: '۲۵ قطعه · برای پهلوانان!',
  ),
];

class StoryCardDialog extends StatefulWidget {
  const StoryCardDialog({
    super.key,
    required this.khan,
    required this.selectedDifficulty,
    required this.soundEngine,
    required this.onChangeDifficulty,
    required this.onContinue,
    required this.onDismiss,
    this.isInPuzzle = false,
  });

  final KhanDefinition khan;
  final Difficulty selectedDifficulty;
  final SoundEnginePort soundEngine;
  final ValueChanged<Difficulty> onChangeDifficulty;
  final VoidCallback onContinue;
  final VoidCallback onDismiss;
  final bool isInPuzzle;

  @override
  State<StoryCardDialog> createState() => _StoryCardDialogState();
}

class _StoryCardDialogState extends State<StoryCardDialog> {
  late Difficulty _currentDifficulty;
  String? _precachedPath;

  @override
  void initState() {
    super.initState();
    _currentDifficulty = widget.selectedDifficulty;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final path = widget.khan.assetImagePath;
    if (_precachedPath != path) {
      _precachedPath = path;
      precacheImage(AssetImage(path), context).catchError((_) {});
    }
  }

  @override
  void didUpdateWidget(covariant StoryCardDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedDifficulty != widget.selectedDifficulty) {
      _currentDifficulty = widget.selectedDifficulty;
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.sizeOf(context).width;
    final isWide = screenW >= 620;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.parchment,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.saffron.withValues(alpha: 0.4),
              width: 1.5,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66091326),
                blurRadius: 28,
                offset: Offset(0, 12),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.lapis,
                  border: Border(
                    bottom: BorderSide(
                      color: AppColors.saffron.withValues(alpha: 0.35),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.menu_book_rounded, color: AppColors.amberLight, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'خوان ${toPersianDigits(widget.khan.id)} از ۷ · ${widget.khan.biomeLabelFa}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.amberLight,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.khan.titleFa,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        widget.soundEngine.playTap();
                        widget.onDismiss();
                      },
                      tooltip: 'بستن کارت آموزشی',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.12),
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),

              // Body
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isWide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 5, child: _buildIllustration()),
                            const SizedBox(width: 16),
                            Expanded(flex: 7, child: _buildStorySections()),
                          ],
                        )
                      else ...[
                        _buildIllustration(),
                        const SizedBox(height: 16),
                        _buildStorySections(),
                      ],
                      if (!widget.isInPuzzle) ...[
                        const SizedBox(height: 18),
                        const Divider(height: 1),
                        const SizedBox(height: 14),
                        const Text(
                          'انتخاب سطح دشواری پازل برای این خوان:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.slateMuted,
                          ),
                        ),
                        const SizedBox(height: 10),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final horizontal = constraints.maxWidth >= 480;
                            if (horizontal) {
                              return Row(
                                children: _difficultyOptions.map((opt) {
                                  return Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 4),
                                      child: _buildDifficultyCard(opt),
                                    ),
                                  );
                                }).toList(),
                              );
                            }
                            return Column(
                              children: _difficultyOptions.map((opt) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: _buildDifficultyCard(opt),
                                );
                              }).toList(),
                            );
                          },
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          OutlinedButton(
                            onPressed: () {
                              widget.soundEngine.playTap();
                              widget.onDismiss();
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.lapis,
                              side: BorderSide(
                                color: AppColors.lapis.withValues(alpha: 0.25),
                              ),
                              minimumSize: const Size(108, 46),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(widget.isInPuzzle ? 'بازگشت به پازل' : 'بازگشت به نقشه'),
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                widget.soundEngine.playTap();
                                widget.onContinue();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.saffron,
                                foregroundColor: Colors.white,
                                minimumSize: const Size(150, 46),
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: const Icon(Icons.play_arrow_rounded, size: 20),
                              label: Text(widget.isInPuzzle ? 'ادامه بازی' : 'ادامه و شروع پازل'),
                            ),
                          ),
                        ],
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
  }

  Widget _buildIllustration() {
    return RepaintBoundary(
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.sandstone,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.saffron.withValues(alpha: 0.35)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.asset(
            widget.khan.assetImagePath,
            cacheWidth: 768,
            gaplessPlayback: true,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              color: AppColors.lapisMid,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(16),
              child: Text(
                widget.khan.shortTitleFa,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStorySections() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.auto_awesome_rounded, color: AppColors.turquoise, size: 17),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                'داستان این خوان برای کودکان و نوجوانان',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.turquoise,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          widget.khan.childStoryFa,
          style: const TextStyle(
            fontSize: 14.5,
            height: 1.7,
            color: AppColors.lapis,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: AppColors.sandstone,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.saffron.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.history_edu_rounded, color: AppColors.saffronDark, size: 16),
                  SizedBox(width: 6),
                  Text(
                    'در متن اصیل شاهنامه فردوسی',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.saffronDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                widget.khan.shahnamehNoteFa,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.65,
                  color: AppColors.slateBody,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDifficultyCard(_DifficultyOption opt) {
    final active = _currentDifficulty == opt.id;
    return InkWell(
      onTap: () {
        widget.soundEngine.playTap();
        setState(() => _currentDifficulty = opt.id);
        widget.onChangeDifficulty(opt.id);
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: active ? AppColors.lapis : AppColors.sandstone,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active
                ? AppColors.saffron
                : AppColors.lapis.withValues(alpha: 0.16),
            width: active ? 1.6 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              opt.title,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13.5,
                color: active ? Colors.white : AppColors.lapis,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              opt.subtitle,
              style: TextStyle(
                fontSize: 11.5,
                color: active ? const Color(0xFFFDE68A) : AppColors.slateMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
