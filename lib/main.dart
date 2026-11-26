import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/theme/app_theme.dart';
import 'core/database/app_database.dart';
import 'core/models/game_models.dart';
import 'core/sync/game_notifier.dart';
import 'features/khans/data/khans_data.dart';
import 'features/map/presentation/adventure_map_screen.dart';
import 'features/menu/presentation/main_menu_screen.dart';
import 'features/modals/presentation/progress_dialog.dart';
import 'features/modals/presentation/settings_dialog.dart';
import 'features/modals/presentation/story_card_dialog.dart';
import 'features/modals/presentation/victory_dialog.dart';
import 'features/puzzle/presentation/puzzle_screen.dart';

enum AppView { menu, map, puzzle }

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  if (supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty) {
    try {
      await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
    } catch (_) {
      // Offline-first SQLite remains active cleanly if Supabase setup fails
    }
  }

  final db = await AppDatabase.openDefault();

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
      ],
      child: const HaftKhanApp(),
    ),
  );
}

class HaftKhanApp extends ConsumerStatefulWidget {
  const HaftKhanApp({
    super.key,
    this.forceFallbackMap = false,
    this.listenConnectivity = true,
  });

  final bool forceFallbackMap;
  final bool listenConnectivity;

  @override
  ConsumerState<HaftKhanApp> createState() => _HaftKhanAppState();
}

class _HaftKhanAppState extends ConsumerState<HaftKhanApp> {
  AppLifecycleListener? _lifecycleListener;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(gameNotifierProvider.notifier).initialize(
            listenConnectivity: widget.listenConnectivity,
          );
    });
    _lifecycleListener = AppLifecycleListener(
      onPause: () => ref.read(soundEngineProvider).handleAppLifecyclePaused(true),
      onHide: () => ref.read(soundEngineProvider).handleAppLifecyclePaused(true),
      onResume: () => ref.read(soundEngineProvider).handleAppLifecyclePaused(false),
    );
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'هفت‌خوان: افسانه‌های ایران',
      debugShowCheckedModeBanner: false,
      locale: const Locale('fa'),
      supportedLocales: const [Locale('fa')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.buildTheme(),
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: HaftKhanShell(forceFallbackMap: widget.forceFallbackMap),
    );
  }
}

class HaftKhanShell extends ConsumerStatefulWidget {
  const HaftKhanShell({
    super.key,
    this.forceFallbackMap = false,
    this.initialTilesOverride,
  });

  final bool forceFallbackMap;
  final List<int>? initialTilesOverride;

  @override
  ConsumerState<HaftKhanShell> createState() => _HaftKhanShellState();
}

class _HaftKhanShellState extends ConsumerState<HaftKhanShell> {
  AppView _view = AppView.menu;
  int _selectedLevelId = 1;
  int _puzzleRunKey = 0;

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(gameNotifierProvider);
    final snapshot = gameState.snapshot;
    final notifier = ref.read(gameNotifierProvider.notifier);
    final sound = ref.read(soundEngineProvider);

    if (!gameState.isLoaded) {
      return const Scaffold(
        backgroundColor: AppColors.parchment,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: AppColors.saffron),
              SizedBox(height: 14),
              Text(
                'در حال آماده‌سازی سفر هفت‌خوان رستم...',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      );
    }

    final activeKhan = getKhanById(_selectedLevelId);
    final activeLevelProgress = snapshot.levelsProgress[_selectedLevelId];
    final activeDifficulty = activeLevelProgress?.selectedDifficulty ?? Difficulty.easy;

    void openProgressDialog() {
      showDialog<void>(
        context: context,
        builder: (ctx) => ProgressDialog(onClose: () => Navigator.of(ctx).pop()),
      );
    }

    void openSettingsDialog() {
      showDialog<void>(
        context: context,
        builder: (ctx) => SettingsDialog(onClose: () => Navigator.of(ctx).pop()),
      );
    }

    void openStoryDialog({required int levelId, required bool isInPuzzle}) {
      showDialog<void>(
        context: context,
        builder: (ctx) {
          return Consumer(
            builder: (ctx, dialogRef, _) {
              final snap = dialogRef.watch(gameNotifierProvider).snapshot;
              final khan = getKhanById(levelId);
              final diff = snap.levelsProgress[levelId]?.selectedDifficulty ?? Difficulty.easy;
              return StoryCardDialog(
                khan: khan,
                selectedDifficulty: diff,
                soundEngine: sound,
                isInPuzzle: isInPuzzle,
                onChangeDifficulty: (d) =>
                    dialogRef.read(gameNotifierProvider.notifier).setLevelDifficulty(levelId, d),
                onDismiss: () => Navigator.of(ctx).pop(),
                onContinue: () {
                  Navigator.of(ctx).pop();
                  if (!isInPuzzle) {
                    setState(() {
                      _selectedLevelId = levelId;
                      _puzzleRunKey += 1;
                      _view = AppView.puzzle;
                    });
                  }
                },
              );
            },
          );
        },
      );
    }

    void enterLevel(int levelId) {
      final status = snapshot.levelsProgress[levelId]?.status;
      if (status == null || status == LevelStatus.locked) return;
      sound.playSelectKhan();
      setState(() => _selectedLevelId = levelId);
      unawaited(notifier.setLastPlayedLevel(levelId));
      openStoryDialog(levelId: levelId, isInPuzzle: false);
    }

    Widget activeScreen;
    switch (_view) {
      case AppView.menu:
        activeScreen = MainMenuScreen(
          onStartMap: () {
            sound.unlockAndStartMusic();
            setState(() {
              _selectedLevelId = snapshot.player.lastPlayedLevel.clamp(1, 7);
              _view = AppView.map;
            });
          },
          onContinueGame: (levelId) {
            sound.unlockAndStartMusic();
            setState(() {
              _selectedLevelId = levelId;
              _view = AppView.map;
            });
            enterLevel(levelId);
          },
          onOpenProgress: openProgressDialog,
          onOpenSettings: openSettingsDialog,
        );
      case AppView.map:
        activeScreen = AdventureMapScreen(
          selectedLevelId: _selectedLevelId,
          forceFallbackMap: widget.forceFallbackMap,
          onSelectLevel: (id) => setState(() => _selectedLevelId = id),
          onEnterLevel: enterLevel,
          onBackMenu: () => setState(() => _view = AppView.menu),
          onOpenProgress: openProgressDialog,
          onOpenSettings: openSettingsDialog,
        );
      case AppView.puzzle:
        activeScreen = PuzzleScreen(
          key: ValueKey('puzzle-${activeKhan.id}-${activeDifficulty.name}-$_puzzleRunKey'),
          khan: activeKhan,
          difficulty: activeDifficulty,
          soundEnabled: snapshot.player.soundEnabled,
          soundEngine: sound,
          initialTilesOverride: widget.initialTilesOverride,
          onToggleSound: () => notifier.updateAudioSettings(
            soundEnabled: !snapshot.player.soundEnabled,
            musicEnabled: snapshot.player.musicEnabled,
          ),
          onChangeDifficulty: (d) => notifier.setLevelDifficulty(activeKhan.id, d),
          onOpenStory: () => openStoryDialog(levelId: activeKhan.id, isInPuzzle: true),
          onBackToMap: () => setState(() => _view = AppView.map),
          onComplete: (moves, elapsedSeconds) async {
            final res = await notifier.completeLevel(
              levelId: activeKhan.id,
              difficulty: activeDifficulty,
              moves: moves,
              elapsedSeconds: elapsedSeconds,
            );
            if (!mounted) return;
            sound.playVictory();
            if (res.newlyUnlockedLevelId != null) {
              sound.playUnlock();
            }

            unawaited(
              showDialog<void>(
                context: context,
                barrierDismissible: false,
                builder: (ctx) => VictoryDialog(
                  khan: activeKhan,
                  stars: res.stars,
                  score: res.score,
                  moves: moves,
                  newlyUnlockedLevelId: res.newlyUnlockedLevelId,
                  soundEngine: sound,
                  onReplay: () {
                    Navigator.of(ctx).pop();
                    setState(() => _puzzleRunKey += 1);
                  },
                  onBackToMap: () {
                    Navigator.of(ctx).pop();
                    setState(() {
                      if (res.newlyUnlockedLevelId != null) {
                        _selectedLevelId = res.newlyUnlockedLevelId!;
                      }
                      _view = AppView.map;
                    });
                  },
                  onNextKhan: (nextId) {
                    Navigator.of(ctx).pop();
                    setState(() {
                      _selectedLevelId = nextId;
                      _view = AppView.map;
                    });
                    openStoryDialog(levelId: nextId, isInPuzzle: false);
                  },
                ),
              ),
            );
          },
        );
    }

    return activeScreen;
  }
}
