import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../app/l10n/persian_utils.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/models/game_models.dart';
import '../../../core/sync/game_notifier.dart';
import '../../khans/data/khans_data.dart';
import '../../menu/presentation/widgets/persian_ornaments.dart';
import 'fallback_map_25d.dart';

class _ProjectedPin {
  const _ProjectedPin({
    required this.id,
    required this.x,
    required this.y,
    required this.visible,
  });

  final int id;
  final double x;
  final double y;
  final bool visible;
}

class AdventureMapScreen extends ConsumerStatefulWidget {
  const AdventureMapScreen({
    super.key,
    required this.selectedLevelId,
    required this.onSelectLevel,
    required this.onEnterLevel,
    required this.onBackMenu,
    required this.onOpenProgress,
    required this.onOpenSettings,
    this.forceFallbackMap = false,
  });

  final int selectedLevelId;
  final ValueChanged<int> onSelectLevel;
  final ValueChanged<int> onEnterLevel;
  final VoidCallback onBackMenu;
  final VoidCallback onOpenProgress;
  final VoidCallback onOpenSettings;
  final bool forceFallbackMap;

  @override
  ConsumerState<AdventureMapScreen> createState() => _AdventureMapScreenState();
}

class _AdventureMapScreenState extends ConsumerState<AdventureMapScreen> {
  WebViewController? _webController;
  AppLifecycleListener? _mapLifecycleListener;
  bool _webglFailed = false;
  bool _mapReady = false;
  bool _dockCollapsed = false;
  String _qualityMode = 'balanced';
  List<_ProjectedPin> _pins = const [];

  @override
  void initState() {
    super.initState();
    if (!widget.forceFallbackMap) {
      _initWebView();
      _mapLifecycleListener = AppLifecycleListener(
        onPause: () => _sendMapCommand('if (window.HaftKhanMap) window.HaftKhanMap.setPaused(true);'),
        onHide: () => _sendMapCommand('if (window.HaftKhanMap) window.HaftKhanMap.setPaused(true);'),
        onResume: () => _sendMapCommand('if (window.HaftKhanMap) window.HaftKhanMap.setPaused(false);'),
      );
    }
  }

  @override
  void dispose() {
    _mapLifecycleListener?.dispose();
    super.dispose();
  }

  void _initWebView() {
    try {
      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(AppColors.mapSky)
        ..addJavaScriptChannel(
          'HaftKhanMapChannel',
          onMessageReceived: _handleBridgeMessage,
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (_) {
              _pushStateToBridge();
            },
            onWebResourceError: (_) {
              if (mounted) {
                setState(() => _webglFailed = true);
              }
            },
          ),
        )
        ..loadFlutterAsset('assets/map3d/index.html');
      _webController = controller;
    } catch (_) {
      _webglFailed = true;
    }
  }

  void _handleBridgeMessage(JavaScriptMessage message) {
    if (!mounted) return;
    try {
      final decoded = jsonDecode(message.message);
      if (decoded is! Map) return;
      final type = decoded['type'];
      if (type == 'ready') {
        setState(() => _mapReady = true);
        _pushStateToBridge();
      } else if (type == 'webgl_failed') {
        setState(() => _webglFailed = true);
      } else if (type == 'khan_selected') {
        final levelId = (decoded['levelId'] as num?)?.toInt();
        if (levelId != null && levelId >= 1 && levelId <= 7) {
          ref.read(soundEngineProvider).playSelectKhan();
          widget.onSelectLevel(levelId);
        }
      } else if (type == 'pins_updated') {
        final rawPins = decoded['pins'];
        if (rawPins is List) {
          final nextPins = <_ProjectedPin>[];
          for (final item in rawPins) {
            if (item is Map) {
              final id = (item['id'] as num?)?.toInt();
              final x = (item['x'] as num?)?.toDouble();
              final y = (item['y'] as num?)?.toDouble();
              final visible = item['visible'] == true;
              if (id != null && x != null && y != null) {
                nextPins.add(_ProjectedPin(id: id, x: x, y: y, visible: visible));
              }
            }
          }
          setState(() => _pins = nextPins);
        }
      }
    } catch (_) {
      // Ignore malformed bridge events cleanly
    }
  }

  @override
  void didUpdateWidget(covariant AdventureMapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedLevelId != widget.selectedLevelId) {
      _pushStateToBridge();
    }
  }

  void _pushStateToBridge() {
    final controller = _webController;
    if (controller == null || _webglFailed || widget.forceFallbackMap) return;

    final snapshot = ref.read(gameNotifierProvider).snapshot;
    final levelsMap = <String, dynamic>{};
    snapshot.levelsProgress.forEach((id, lvl) {
      levelsMap[id.toString()] = {
        'levelId': lvl.levelId,
        'status': lvl.status.name,
        'bestStars': lvl.bestStars,
      };
    });

    final payload = jsonEncode({
      'selectedLevelId': widget.selectedLevelId,
      'qualityMode': _qualityMode,
      'levelsProgress': levelsMap,
    });
    unawaited(
      controller.runJavaScript(
        'if (window.HaftKhanMap) { window.HaftKhanMap.setState($payload); }',
      ),
    );
  }

  void _sendMapCommand(String js) {
    final controller = _webController;
    if (controller == null || _webglFailed || widget.forceFallbackMap) return;
    unawaited(controller.runJavaScript(js));
  }

  void _selectKhanWithAudio(int id) {
    ref.read(soundEngineProvider).playSelectKhan();
    widget.onSelectLevel(id);
    _sendMapCommand('if (window.HaftKhanMap) { window.HaftKhanMap.selectKhan($id); }');
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(gameNotifierProvider);
    final snapshot = gameState.snapshot;
    final notifier = ref.read(gameNotifierProvider.notifier);
    final sound = ref.read(soundEngineProvider);

    final selectedKhan = getKhanById(widget.selectedLevelId);
    final selectedProgress = snapshot.levelsProgress[selectedKhan.id];
    final selectedStatus = selectedProgress?.status ??
        (selectedKhan.id == 1 ? LevelStatus.unlocked : LevelStatus.locked);

    final usingFallback = widget.forceFallbackMap || _webglFailed;

    return Scaffold(
      backgroundColor: AppColors.mapSky,
      body: Column(
        children: [
          // Top SafeArea Map Header
          Container(
            decoration: BoxDecoration(
              color: const Color(0xF513294B),
              border: Border(
                bottom: BorderSide(color: AppColors.saffron.withValues(alpha: 0.35)),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    ElevatedButton.icon(
                      onPressed: () {
                        sound.playTap();
                        widget.onBackMenu();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.12),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(92, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.home_rounded, size: 17),
                      label: const Text('منوی اصلی', style: TextStyle(fontSize: 12)),
                    ),
                    if (MediaQuery.sizeOf(context).width >= 540) ...[
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'نقشه هفت‌خوان',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ] else
                      const Spacer(),
                    InkWell(
                      onTap: () {
                        sound.playTap();
                        widget.onOpenProgress();
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.amberLight.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              color: AppColors.amberLight,
                              size: 16,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              toPersianDigits(snapshot.player.totalStars),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '(${toPersianDigits(snapshot.completedCount)}/${toPersianDigits(7)})',
                              style: const TextStyle(
                                color: Color(0xFFCBD5E1),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      onPressed: () => notifier.updateAudioSettings(
                        soundEnabled: !snapshot.player.soundEnabled,
                        musicEnabled: snapshot.player.musicEnabled,
                      ),
                      tooltip: 'صدا',
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      padding: const EdgeInsets.all(6),
                      icon: Icon(
                        snapshot.player.soundEnabled
                            ? Icons.volume_up_rounded
                            : Icons.volume_off_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    IconButton(
                      onPressed: () => notifier.updateAudioSettings(
                        soundEnabled: snapshot.player.soundEnabled,
                        musicEnabled: !snapshot.player.musicEnabled,
                      ),
                      tooltip: 'موسیقی',
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      padding: const EdgeInsets.all(6),
                      icon: Icon(
                        Icons.music_note_rounded,
                        color: snapshot.player.musicEnabled
                            ? AppColors.amberLight
                            : const Color(0xFF94A3B8),
                        size: 20,
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        sound.playTap();
                        widget.onOpenSettings();
                      },
                      tooltip: 'تنظیمات',
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      padding: const EdgeInsets.all(6),
                      icon: const Icon(
                        Icons.settings_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Main 3D Scene / Fallback Viewport + Projected Pins + Bottom Journey Dock
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (usingFallback)
                  FallbackMap25D(
                    levelsProgress: snapshot.levelsProgress,
                    selectedLevelId: widget.selectedLevelId,
                    soundEngine: sound,
                    onSelectLevel: widget.onSelectLevel,
                    onEnterLevel: widget.onEnterLevel,
                  )
                else ...[
                  if (_webController != null)
                    RepaintBoundary(
                      child: WebViewWidget(controller: _webController!),
                    ),
                  if (!_mapReady)
                    Container(
                      color: AppColors.mapSky.withValues(alpha: 0.72),
                      alignment: Alignment.center,
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: AppColors.saffron),
                          SizedBox(height: 12),
                          Text(
                            'در حال آماده‌سازی نقشه سه‌بعدی هفت‌خوان...',
                            style: TextStyle(color: Colors.white, fontSize: 13.5),
                          ),
                        ],
                      ),
                    ),
                  // Projected Persian Map Markers overlaid on the 3D scene
                  ..._pins.where((p) => p.visible).map((pin) {
                    final khan = getKhanById(pin.id);
                    final prog = snapshot.levelsProgress[pin.id];
                    final status = prog?.status ??
                        (pin.id == 1 ? LevelStatus.unlocked : LevelStatus.locked);
                    final isSelected = pin.id == widget.selectedLevelId;
                    final stars = prog?.bestStars ?? 0;

                    return Positioned(
                      left: pin.x,
                      top: pin.y,
                      child: FractionalTranslation(
                        translation: const Offset(-0.5, -1.0),
                        child: GestureDetector(
                          onTap: () => _selectKhanWithAudio(pin.id),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.parchment
                                  : status == LevelStatus.completed
                                      ? const Color(0xF00D3330)
                                      : status == LevelStatus.unlocked
                                          ? const Color(0xF010223E)
                                          : const Color(0xE61E293B),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.saffron
                                    : status == LevelStatus.completed
                                        ? AppColors.emeraldText
                                        : status == LevelStatus.unlocked
                                            ? AppColors.amberLight
                                            : const Color(0xFF64748B),
                                width: isSelected ? 2 : 1.2,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x55000000),
                                  blurRadius: 10,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  status == LevelStatus.completed
                                      ? Icons.check_circle_rounded
                                      : status == LevelStatus.unlocked
                                          ? Icons.explore_rounded
                                          : Icons.lock_rounded,
                                  size: 14,
                                  color: status == LevelStatus.completed
                                      ? AppColors.emeraldText
                                      : status == LevelStatus.unlocked
                                          ? AppColors.amberLight
                                          : const Color(0xFF94A3B8),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  khan.shortTitleFa,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                    color: isSelected ? AppColors.lapis : Colors.white,
                                  ),
                                ),
                                if (status == LevelStatus.completed && stars > 0) ...[
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.star_rounded,
                                    size: 13,
                                    color: AppColors.amberLight,
                                  ),
                                  Text(
                                    toPersianDigits(stars),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isSelected
                                          ? AppColors.saffronDark
                                          : AppColors.amberLight,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],

                // Collapsible Bottom Journey Dock
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 960),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              InkWell(
                                onTap: () {
                                  sound.playMapInteract();
                                  setState(() => _dockCollapsed = !_dockCollapsed);
                                },
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(12),
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xF510223E),
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(12),
                                    ),
                                    border: Border.all(
                                      color: AppColors.saffron.withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const ShamsehEmblem(
                                        size: 16,
                                        color: AppColors.amberLight,
                                      ),
                                      const SizedBox(width: 6),
                                      Icon(
                                        _dockCollapsed
                                            ? Icons.keyboard_arrow_up_rounded
                                            : Icons.keyboard_arrow_down_rounded,
                                        color: const Color(0xFFFDE68A),
                                        size: 18,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        _dockCollapsed
                                            ? 'نمایش راهنمای هفت‌خوان'
                                            : 'بستن نوار برای تماشای نقشه',
                                        style: const TextStyle(
                                          color: Color(0xFFFDE68A),
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (!_dockCollapsed)
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: const Color(0xF510223E),
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: AppColors.saffron.withValues(alpha: 0.45),
                                    ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0x88000000),
                                        blurRadius: 20,
                                        offset: Offset(0, 8),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.center,
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(12),
                                            child: Container(
                                              width: 64,
                                              height: 64,
                                              decoration: BoxDecoration(
                                                border: Border.all(
                                                  color: AppColors.saffron
                                                      .withValues(alpha: 0.65),
                                                ),
                                              ),
                                              child: Image.asset(
                                                selectedKhan.assetImagePath,
                                                cacheWidth: 192,
                                                gaplessPlayback: true,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) =>
                                                    Container(color: AppColors.lapisMid),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Wrap(
                                                  spacing: 6,
                                                  runSpacing: 2,
                                                  children: [
                                                    Text(
                                                      'خوان ${toPersianDigits(selectedKhan.id)} از ۷',
                                                      style: const TextStyle(
                                                        fontSize: 11.5,
                                                        color: Color(0xFFFCD34D),
                                                      ),
                                                    ),
                                                    const Text(
                                                      '·',
                                                      style: TextStyle(
                                                        color: Color(0xFFFCD34D),
                                                      ),
                                                    ),
                                                    Text(
                                                      selectedStatus ==
                                                              LevelStatus.completed
                                                          ? 'تکمیل‌شده (${toPersianDigits(selectedProgress?.bestStars ?? 0)} ستاره)'
                                                          : selectedStatus ==
                                                                  LevelStatus.unlocked
                                                              ? 'آماده ماجراجویی'
                                                              : 'قفل است',
                                                      style: TextStyle(
                                                        fontSize: 11.5,
                                                        fontWeight: FontWeight.bold,
                                                        color: selectedStatus ==
                                                                LevelStatus.completed
                                                            ? AppColors.emeraldText
                                                            : selectedStatus ==
                                                                    LevelStatus.unlocked
                                                                ? const Color(0xFFFDE68A)
                                                                : const Color(0xFF94A3B8),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  selectedKhan.titleFa,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 15.5,
                                                    fontWeight: FontWeight.bold,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                                Text(
                                                  selectedKhan.mapDescriptionFa,
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: Color(0xFFE2E8F0),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          if (!usingFallback)
                                            Expanded(
                                              child: Wrap(
                                                spacing: 4,
                                                runSpacing: 4,
                                                children: [
                                                  _MapToolbarIconBtn(
                                                    icon: Icons.zoom_in_rounded,
                                                    tooltip: 'بزرگ‌نمایی',
                                                    onTap: () {
                                                      sound.playMapInteract();
                                                      _sendMapCommand(
                                                        'if (window.HaftKhanMap) window.HaftKhanMap.zoom(0.8);',
                                                      );
                                                    },
                                                  ),
                                                  _MapToolbarIconBtn(
                                                    icon: Icons.zoom_out_rounded,
                                                    tooltip: 'کوچک‌نمایی',
                                                    onTap: () {
                                                      sound.playMapInteract();
                                                      _sendMapCommand(
                                                        'if (window.HaftKhanMap) window.HaftKhanMap.zoom(1.25);',
                                                      );
                                                    },
                                                  ),
                                                  TextButton.icon(
                                                    onPressed: () {
                                                      sound.playMapInteract();
                                                      _sendMapCommand(
                                                        'if (window.HaftKhanMap) window.HaftKhanMap.resetOverview();',
                                                      );
                                                    },
                                                    style: TextButton.styleFrom(
                                                      foregroundColor:
                                                          const Color(0xFFE2E8F0),
                                                      padding: const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                      ),
                                                    ),
                                                    icon: const Icon(
                                                      Icons.visibility_rounded,
                                                      size: 16,
                                                    ),
                                                    label: const Text(
                                                      'نمای کل',
                                                      style: TextStyle(fontSize: 11.5),
                                                    ),
                                                  ),
                                                  TextButton.icon(
                                                    onPressed: () {
                                                      sound.playMapInteract();
                                                      final next = _qualityMode == 'high'
                                                          ? 'balanced'
                                                          : 'high';
                                                      setState(() => _qualityMode = next);
                                                      _sendMapCommand(
                                                        'if (window.HaftKhanMap) window.HaftKhanMap.setQuality("$next");',
                                                      );
                                                    },
                                                    style: TextButton.styleFrom(
                                                      foregroundColor:
                                                          const Color(0xFFFDE68A),
                                                      padding: const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                      ),
                                                    ),
                                                    icon: const Icon(
                                                      Icons.tune_rounded,
                                                      size: 16,
                                                    ),
                                                    label: Text(
                                                      _qualityMode == 'high'
                                                          ? 'کیفیت: بالا'
                                                          : 'کیفیت: متعادل',
                                                      style: const TextStyle(
                                                        fontSize: 11.5,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            )
                                          else
                                            const Spacer(),
                                          const SizedBox(width: 8),
                                          if (selectedStatus != LevelStatus.locked)
                                            ElevatedButton.icon(
                                              onPressed: () =>
                                                  widget.onEnterLevel(selectedKhan.id),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: AppColors.saffron,
                                                foregroundColor: Colors.white,
                                                minimumSize: const Size(146, 44),
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 14,
                                                ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius: BorderRadius.circular(12),
                                                ),
                                              ),
                                              icon: const Icon(
                                                Icons.play_arrow_rounded,
                                                size: 18,
                                              ),
                                              label: Text(
                                                selectedStatus == LevelStatus.completed
                                                    ? 'بازبینی و بازی دوباره'
                                                    : 'ورود به این خوان',
                                                style: const TextStyle(fontSize: 12.5),
                                              ),
                                            )
                                          else
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 12,
                                                vertical: 10,
                                              ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xE61E293B),
                                                borderRadius: BorderRadius.circular(12),
                                                border: Border.all(
                                                  color: const Color(0xFF475569),
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(
                                                    Icons.lock_rounded,
                                                    size: 15,
                                                    color: Color(0xFF94A3B8),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    'ابتدا خوان ${toPersianDigits(selectedKhan.id - 1)} را کامل کن',
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      color: Color(0xFFCBD5E1),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Divider(
                                        height: 1,
                                        color: AppColors.amberLight.withValues(alpha: 0.2),
                                      ),
                                      const SizedBox(height: 10),
                                      // Connected 7-Khan Stepper
                                      SizedBox(
                                        height: 40,
                                        child: Row(
                                          children: [
                                            IconButton(
                                              onPressed: widget.selectedLevelId <= 1
                                                  ? null
                                                  : () => _selectKhanWithAudio(
                                                        (widget.selectedLevelId - 1)
                                                            .clamp(1, 7),
                                                      ),
                                              tooltip: 'خوان قبلی',
                                              icon: const Icon(
                                                Icons.chevron_right_rounded,
                                                color: Colors.white,
                                              ),
                                            ),
                                            Expanded(
                                              child: ListView.separated(
                                                scrollDirection: Axis.horizontal,
                                                itemCount: kKhans.length,
                                                separatorBuilder: (_, __) =>
                                                    const SizedBox(width: 6),
                                                itemBuilder: (context, index) {
                                                  final k = kKhans[index];
                                                  final st =
                                                      snapshot.levelsProgress[k.id]?.status ??
                                                          (k.id == 1
                                                              ? LevelStatus.unlocked
                                                              : LevelStatus.locked);
                                                  final active = k.id == widget.selectedLevelId;

                                                  return InkWell(
                                                    onTap: () => _selectKhanWithAudio(k.id),
                                                    borderRadius: BorderRadius.circular(10),
                                                    child: Container(
                                                      padding: const EdgeInsets.symmetric(
                                                        horizontal: 12,
                                                      ),
                                                      alignment: Alignment.center,
                                                      decoration: BoxDecoration(
                                                        color: active
                                                            ? AppColors.saffron
                                                            : st == LevelStatus.completed
                                                                ? const Color(0xFF064E3B)
                                                                : st == LevelStatus.unlocked
                                                                    ? const Color(0xFF1E293B)
                                                                    : const Color(0xFF0F172A),
                                                        borderRadius:
                                                            BorderRadius.circular(10),
                                                        border: Border.all(
                                                          color: active
                                                              ? const Color(0xFFFCD34D)
                                                              : st == LevelStatus.completed
                                                                  ? AppColors.emeraldText
                                                                      .withValues(alpha: 0.45)
                                                                  : st == LevelStatus.unlocked
                                                                      ? AppColors.amberLight
                                                                          .withValues(alpha: 0.35)
                                                                      : const Color(0xFF334155),
                                                        ),
                                                      ),
                                                      child: Row(
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          Icon(
                                                            st == LevelStatus.completed
                                                                ? Icons.auto_awesome_rounded
                                                                : st == LevelStatus.locked
                                                                    ? Icons.lock_rounded
                                                                    : Icons.explore_rounded,
                                                            size: 13,
                                                            color: active
                                                                ? Colors.white
                                                                : st == LevelStatus.completed
                                                                    ? const Color(0xFF6EE7B7)
                                                                    : st == LevelStatus.unlocked
                                                                        ? const Color(0xFFFCD34D)
                                                                        : const Color(0xFF94A3B8),
                                                          ),
                                                          const SizedBox(width: 5),
                                                          Text(
                                                            'خوان ${toPersianDigits(k.id)}',
                                                            style: TextStyle(
                                                              fontSize: 12,
                                                              fontWeight: FontWeight.bold,
                                                              color: active
                                                                  ? Colors.white
                                                                  : st == LevelStatus.locked
                                                                      ? const Color(0xFF94A3B8)
                                                                      : Colors.white,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                            ),
                                            IconButton(
                                              onPressed: widget.selectedLevelId >= 7
                                                  ? null
                                                  : () => _selectKhanWithAudio(
                                                        (widget.selectedLevelId + 1)
                                                            .clamp(1, 7),
                                                      ),
                                              tooltip: 'خوان بعدی',
                                              icon: const Icon(
                                                Icons.chevron_left_rounded,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MapToolbarIconBtn extends StatelessWidget {
  const _MapToolbarIconBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      style: IconButton.styleFrom(
        backgroundColor: Colors.white.withValues(alpha: 0.08),
        foregroundColor: const Color(0xFFE2E8F0),
        minimumSize: const Size(36, 36),
      ),
      icon: Icon(icon, size: 18),
    );
  }
}
