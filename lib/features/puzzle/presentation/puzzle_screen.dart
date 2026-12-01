import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/l10n/persian_utils.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/audio/sound_engine.dart';
import '../../../core/models/game_models.dart';
import '../domain/puzzle_engine.dart';

class PuzzleScreen extends StatefulWidget {
  const PuzzleScreen({
    super.key,
    required this.khan,
    required this.difficulty,
    required this.soundEnabled,
    required this.soundEngine,
    required this.onToggleSound,
    required this.onChangeDifficulty,
    required this.onOpenStory,
    required this.onBackToMap,
    required this.onComplete,
    this.initialTilesOverride,
  });

  final KhanDefinition khan;
  final Difficulty difficulty;
  final bool soundEnabled;
  final SoundEnginePort soundEngine;
  final VoidCallback onToggleSound;
  final ValueChanged<Difficulty> onChangeDifficulty;
  final VoidCallback onOpenStory;
  final VoidCallback onBackToMap;
  final void Function(int moves, int elapsedSeconds) onComplete;

  /// Optional deterministic board override strictly for testing repeatable swaps/wins
  final List<int>? initialTilesOverride;

  @override
  State<PuzzleScreen> createState() => _PuzzleScreenState();
}

class _PuzzleScreenState extends State<PuzzleScreen> {
  late int _gridSize;
  late List<int> _tiles;
  int _moves = 0;
  final ValueNotifier<int> _elapsedNotifier = ValueNotifier<int>(0);
  int? _selectedIndex;
  bool _showPreview = false;
  HintPair? _hintPair;
  Set<int> _justSnappedIndices = const {};
  bool _solvedTriggered = false;
  String? _precachedImagePath;

  Timer? _clockTimer;
  Timer? _snapTimer;
  Timer? _completeTimer;

  @override
  void initState() {
    super.initState();
    _initPuzzleState(useOverride: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _precacheCurrentArtwork();
  }

  void _precacheCurrentArtwork() {
    final path = widget.khan.assetImagePath;
    if (_precachedImagePath == path) return;
    _precachedImagePath = path;
    unawaited(
      precacheImage(
        ResizeImage(AssetImage(path), width: 640),
        context,
      ).catchError((_) {}),
    );
  }

  @override
  void didUpdateWidget(covariant PuzzleScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.khan.id != widget.khan.id) {
      _precacheCurrentArtwork();
    }
    if (oldWidget.khan.id != widget.khan.id ||
        oldWidget.difficulty != widget.difficulty) {
      _initPuzzleState(useOverride: false);
    }
  }

  @override
  void dispose() {
    _cancelAllTimers();
    _elapsedNotifier.dispose();
    super.dispose();
  }

  void _cancelAllTimers() {
    _clockTimer?.cancel();
    _clockTimer = null;
    _snapTimer?.cancel();
    _snapTimer = null;
    _completeTimer?.cancel();
    _completeTimer = null;
  }

  void _initPuzzleState({required bool useOverride}) {
    _cancelAllTimers();
    _gridSize = getGridSize(widget.difficulty);
    final total = _gridSize * _gridSize;
    final override = useOverride ? widget.initialTilesOverride : null;
    if (override != null && override.length == total) {
      _tiles = List<int>.from(override);
    } else {
      _tiles = createShuffledBoard(_gridSize);
    }
    _moves = 0;
    _elapsedNotifier.value = 0;
    _selectedIndex = null;
    _hintPair = null;
    _justSnappedIndices = const {};
    _solvedTriggered = false;
    _startClockTimer();
  }

  void _startClockTimer() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _solvedTriggered) return;
      _elapsedNotifier.value += 1;
    });
  }

  int get _correctCount {
    var count = 0;
    for (var i = 0; i < _tiles.length; i++) {
      if (_tiles[i] == i) count++;
    }
    return count;
  }

  void _performSwap(int indexA, int indexB) {
    if (_solvedTriggered) return;
    final result = applyTileSwap(_tiles, indexA, indexB);
    if (!result.swapped) return;

    final nextMoves = _moves + 1;
    final solvedElapsed = _elapsedNotifier.value;

    if (result.snappedIndices.isNotEmpty) {
      widget.soundEngine.playSnap();
    } else {
      widget.soundEngine.playSwap();
    }

    setState(() {
      _tiles = result.nextTiles;
      _moves = nextMoves;
      _selectedIndex = null;
      _hintPair = null;
      _justSnappedIndices = result.snappedIndices.toSet();
      if (result.solved) {
        _solvedTriggered = true;
        _clockTimer?.cancel();
      }
    });

    if (result.snappedIndices.isNotEmpty) {
      _snapTimer?.cancel();
      _snapTimer = Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        setState(() => _justSnappedIndices = const {});
      });
    }

    if (result.solved) {
      _completeTimer?.cancel();
      _completeTimer = Timer(const Duration(milliseconds: 380), () {
        if (!mounted) return;
        widget.onComplete(nextMoves, solvedElapsed);
      });
    }
  }

  void _handleTileTap(int idx) {
    if (_solvedTriggered) return;
    if (_tiles[idx] == idx) return;

    if (_selectedIndex == null) {
      widget.soundEngine.playTap();
      setState(() => _selectedIndex = idx);
    } else if (_selectedIndex == idx) {
      widget.soundEngine.playTap();
      setState(() => _selectedIndex = null);
    } else {
      _performSwap(_selectedIndex!, idx);
    }
  }

  void _handleSmartHint() {
    if (_solvedTriggered) return;
    widget.soundEngine.playTap();
    final pair = getSmartHintPair(_tiles);
    if (pair != null) {
      setState(() => _hintPair = pair);
    }
  }

  void _handleReshuffle() {
    if (_solvedTriggered) return;
    widget.soundEngine.playTap();
    setState(() {
      _initPuzzleState(useOverride: false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.sizeOf(context).width;
    final isWide = screenW >= 920;
    final totalTiles = _gridSize * _gridSize;

    return Scaffold(
      backgroundColor: AppColors.parchment,
      body: Column(
        children: [
          // Top Toolbar
          Container(
            decoration: BoxDecoration(
              color: AppColors.lapis,
              border: Border(
                bottom: BorderSide(color: AppColors.saffron.withValues(alpha: 0.35)),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () {
                            widget.soundEngine.playTap();
                            widget.onBackToMap();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white.withValues(alpha: 0.12),
                            foregroundColor: Colors.white,
                            minimumSize: const Size(124, 42),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                          label: const Text('بازگشت به نقشه', style: TextStyle(fontSize: 12.5)),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'خوان ${toPersianDigits(widget.khan.id)}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFFFCD34D),
                              ),
                            ),
                            Text(
                              widget.khan.shortTitleFa,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        // Difficulty switcher
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: Difficulty.values.map((diff) {
                              final active = widget.difficulty == diff;
                              return InkWell(
                                onTap: () {
                                  widget.soundEngine.playTap();
                                  widget.onChangeDifficulty(diff);
                                },
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: active
                                        ? AppColors.saffron
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    getDifficultyGridBadgeFa(diff),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: active
                                          ? Colors.white
                                          : const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: () {
                            widget.soundEngine.playTap();
                            widget.onOpenStory();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.turquoise,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(106, 42),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.menu_book_rounded, size: 17),
                          label: const Text('داستان خوان', style: TextStyle(fontSize: 12)),
                        ),
                        IconButton(
                          onPressed: widget.onToggleSound,
                          tooltip:
                              widget.soundEnabled ? 'قطع صدا' : 'روشن کردن صدا',
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white.withValues(alpha: 0.12),
                            foregroundColor: Colors.white,
                            minimumSize: const Size(42, 42),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: Icon(
                            widget.soundEnabled
                                ? Icons.volume_up_rounded
                                : Icons.volume_off_rounded,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Main Puzzle Stage
          Expanded(
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1080),
                    child: isWide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 8,
                                child: _buildBoardColumn(totalTiles),
                              ),
                              const SizedBox(width: 24),
                              Expanded(
                                flex: 4,
                                child: _buildReferenceGuideCard(),
                              ),
                            ],
                          )
                        : Column(
                            children: [
                              _buildBoardColumn(totalTiles),
                              const SizedBox(height: 18),
                              _buildReferenceGuideCard(),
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

  Widget _buildBoardColumn(int totalTiles) {
    return Column(
      children: [
        // Metrics Strip
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.sandstone,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.lapis.withValues(alpha: 0.12)),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text.rich(
                      TextSpan(
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.lapis,
                        ),
                        children: [
                          const TextSpan(text: 'قطعات درست: '),
                          TextSpan(
                            text:
                                '${toPersianDigits(_correctCount)} از ${toPersianDigits(totalTiles)}',
                            style: const TextStyle(
                              color: AppColors.turquoise,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text('|', style: TextStyle(color: AppColors.lapis.withValues(alpha: 0.3))),
                    Text.rich(
                      TextSpan(
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.lapis,
                        ),
                        children: [
                          const TextSpan(text: 'حرکت: '),
                          TextSpan(
                            text: toPersianDigits(_moves),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    Text('|', style: TextStyle(color: AppColors.lapis.withValues(alpha: 0.3))),
                    ValueListenableBuilder<int>(
                      valueListenable: _elapsedNotifier,
                      builder: (context, elapsedSec, _) {
                        return Text.rich(
                          TextSpan(
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.lapis,
                            ),
                            children: [
                              const TextSpan(text: 'زمان: '),
                              TextSpan(
                                text: formatDurationPersian(elapsedSec),
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton.icon(
                      onPressed: _solvedTriggered ? null : _handleSmartHint,
                      style: TextButton.styleFrom(
                        backgroundColor: const Color(0xFFFEF3C7),
                        foregroundColor: const Color(0xFF92400E),
                        minimumSize: const Size(82, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.lightbulb_rounded, size: 16),
                      label: const Text(
                        'راهنما',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _solvedTriggered ? null : _handleReshuffle,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.lapis,
                        side: BorderSide(color: AppColors.lapis.withValues(alpha: 0.16)),
                        minimumSize: const Size(94, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text(
                        'چیدمان نو',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Interactive Square Puzzle Grid (strictly LTR for geometric alignment)
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: AspectRatio(
            aspectRatio: 1,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.lapis,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.saffron.withValues(alpha: 0.55),
                  width: 2,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x40091326),
                    blurRadius: 24,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: RepaintBoundary(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    const gap = 6.0;
                    final boardSide = constraints.maxWidth;
                    final tileSide = (boardSide - gap * (_gridSize - 1)) / _gridSize;

                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: GridView.builder(
                          physics: const NeverScrollableScrollPhysics(),
                          padding: EdgeInsets.zero,
                          itemCount: _tiles.length,
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: _gridSize,
                            mainAxisSpacing: gap,
                            crossAxisSpacing: gap,
                          ),
                          itemBuilder: (context, idx) {
                            final tileId = _tiles[idx];
                            final isLockedInPlace = tileId == idx;
                            final isSelected = _selectedIndex == idx;
                            final isHintHighlighted = _hintPair != null &&
                                (_hintPair!.firstIndex == idx ||
                                    _hintPair!.secondIndex == idx);
                            final isJustSnapped = _justSnappedIndices.contains(idx);

                            return DragTarget<int>(
                              onWillAcceptWithDetails: (details) =>
                                  !_solvedTriggered &&
                                  canSwapTiles(_tiles, details.data, idx),
                              onAcceptWithDetails: (details) {
                                _performSwap(details.data, idx);
                              },
                              builder: (context, candidateData, _) {
                                final isDropTarget = candidateData.isNotEmpty;
                                final tileContent = AnimatedScale(
                                  scale: isJustSnapped
                                      ? 1.05
                                      : isDropTarget
                                          ? 1.03
                                          : isSelected
                                              ? 0.95
                                              : 1.0,
                                  duration: const Duration(milliseconds: 140),
                                  child: _buildTileSurface(
                                    slotIndex: idx,
                                    tileId: tileId,
                                    isLockedInPlace: isLockedInPlace,
                                    isSelected: isSelected,
                                    isDropTarget: isDropTarget,
                                    isHintHighlighted: isHintHighlighted,
                                  ),
                                );

                                if (isLockedInPlace || _solvedTriggered) {
                                  return tileContent;
                                }

                                return Draggable<int>(
                                  data: idx,
                                  feedback: Material(
                                    color: Colors.transparent,
                                    child: Container(
                                      width: tileSide,
                                      height: tileSide,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: AppColors.amberLight,
                                          width: 2.5,
                                        ),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x70000000),
                                            blurRadius: 14,
                                            offset: Offset(0, 6),
                                          ),
                                        ],
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: _PuzzleTileImage(
                                        imagePath: widget.khan.assetImagePath,
                                        gridSize: _gridSize,
                                        tileId: tileId,
                                        accentColorHex: widget.khan.accentColorHex,
                                      ),
                                    ),
                                  ),
                                  childWhenDragging: Opacity(
                                    opacity: 0.25,
                                    child: tileContent,
                                  ),
                                  child: GestureDetector(
                                    onTap: () => _handleTileTap(idx),
                                    child: tileContent,
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                      if (_showPreview)
                        IgnorePointer(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Opacity(
                              opacity: 0.35,
                              child: Image.asset(
                                widget.khan.assetImagePath,
                                fit: BoxFit.cover,
                              cacheWidth: 640,
                                gaplessPlayback: true,
                                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'قطعات را با کشیدن و رها کردن (Drag & Drop) یا با لمس دو قطعه جابه‌جا کن تا تصویر کامل شود.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: AppColors.slateMuted),
        ),
      ],
    );
  }

  Widget _buildTileSurface({
    required int slotIndex,
    required int tileId,
    required bool isLockedInPlace,
    required bool isSelected,
    required bool isDropTarget,
    required bool isHintHighlighted,
  }) {
    Color borderColor = Colors.transparent;
    double borderWidth = 0;

    if (isDropTarget) {
      borderColor = const Color(0xFF38BDF8);
      borderWidth = 3;
    } else if (isSelected) {
      borderColor = AppColors.amberLight;
      borderWidth = 3;
    } else if (isHintHighlighted) {
      borderColor = const Color(0xFFFCD34D);
      borderWidth = 3;
    } else if (isLockedInPlace) {
      borderColor = AppColors.turquoise;
      borderWidth = 2;
    }

    return Semantics(
      label: 'قطعه ${toPersianDigits(slotIndex + 1)}',
      button: !isLockedInPlace,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: borderWidth > 0
              ? Border.all(color: borderColor, width: borderWidth)
              : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _PuzzleTileImage(
              imagePath: widget.khan.assetImagePath,
              gridSize: _gridSize,
              tileId: tileId,
              accentColorHex: widget.khan.accentColorHex,
            ),
            if (isLockedInPlace && !_solvedTriggered)
              Positioned(
                top: 4,
                right: 4,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: AppColors.turquoise.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: Colors.white,
                    size: 14,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildReferenceGuideCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.sandstone,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.lapis.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'تصویر راهنمای این خوان',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.lapis,
                ),
              ),
              ElevatedButton.icon(
                onPressed: () {
                  widget.soundEngine.playTap();
                  setState(() => _showPreview = !_showPreview);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.lapis,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(110, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: Icon(
                  _showPreview
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  size: 15,
                ),
                label: Text(
                  _showPreview ? 'مخفی کردن سایه' : 'سایه روی جدول',
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 240),
              child: AspectRatio(
                aspectRatio: 1,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.saffron.withValues(alpha: 0.35)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    widget.khan.assetImagePath,
                    cacheWidth: 512,
                    gaplessPlayback: true,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(color: AppColors.lapisMid),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'هر قطعه که در جای درست خود قرار گیرد، قفل می‌شود و علامت سبز دریافت می‌کند.',
            style: TextStyle(
              fontSize: 12,
              height: 1.6,
              color: AppColors.slateMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _PuzzleTileImage extends StatelessWidget {
  const _PuzzleTileImage({
    required this.imagePath,
    required this.gridSize,
    required this.tileId,
    required this.accentColorHex,
  });

  final String imagePath;
  final int gridSize;
  final int tileId;
  final int accentColorHex;

  @override
  Widget build(BuildContext context) {
    final origRow = tileId ~/ gridSize;
    final origCol = tileId % gridSize;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final fullW = w * gridSize;
        final fullH = h * gridSize;

        return ClipRect(
          child: OverflowBox(
            maxWidth: fullW,
            maxHeight: fullH,
            minWidth: fullW,
            minHeight: fullH,
            alignment: Alignment.topLeft,
            child: Transform.translate(
              offset: Offset(-origCol * w, -origRow * h),
              child: Image.asset(
                imagePath,
                width: fullW,
                height: fullH,
                cacheWidth: 640,
                gaplessPlayback: true,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, __, ___) => Container(
                  width: fullW,
                  height: fullH,
                  color: Color(accentColorHex).withValues(alpha: 0.25),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
