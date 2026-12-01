import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../features/khans/data/khans_data.dart';
import '../audio/sound_engine.dart';
import '../database/app_database.dart';
import '../models/game_models.dart';
import '../scoring/scoring.dart';
import 'sync_client.dart';

class GameState {
  const GameState({
    required this.snapshot,
    required this.isLoaded,
    required this.isOnline,
    required this.isSyncing,
    required this.pendingCount,
  });

  final GameSnapshot snapshot;
  final bool isLoaded;
  final bool isOnline;
  final bool isSyncing;
  final int pendingCount;

  GameState copyWith({
    GameSnapshot? snapshot,
    bool? isLoaded,
    bool? isOnline,
    bool? isSyncing,
    int? pendingCount,
  }) {
    return GameState(
      snapshot: snapshot ?? this.snapshot,
      isLoaded: isLoaded ?? this.isLoaded,
      isOnline: isOnline ?? this.isOnline,
      isSyncing: isSyncing ?? this.isSyncing,
      pendingCount: pendingCount ?? this.pendingCount,
    );
  }
}

final databaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('AppDatabase must be overridden in ProviderScope');
});

final soundEngineProvider = Provider<SoundEnginePort>((ref) {
  final engine = SoundEngine();
  ref.onDispose(engine.dispose);
  return engine;
});

final syncClientProvider = Provider<SyncClient>((ref) {
  return HaftKhanSyncClient();
});

final gameNotifierProvider = NotifierProvider<GameNotifier, GameState>(
  GameNotifier.new,
);

class GameNotifier extends Notifier<GameState> {
  static const _uuid = Uuid();

  bool _syncing = false;
  bool _pendingFlush = false;
  Timer? _volumePersistTimer;
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  @override
  GameState build() {
    ref.onDispose(() {
      _volumePersistTimer?.cancel();
      _connSub?.cancel();
    });
    return GameState(
      snapshot: createInitialSnapshot('bootstrap-pending'),
      isLoaded: false,
      isOnline: true,
      isSyncing: false,
      pendingCount: 0,
    );
  }

  Future<void> initialize({bool listenConnectivity = true}) async {
    final db = ref.read(databaseProvider);
    final sound = ref.read(soundEngineProvider);

    final loadedSnapshot = await db.loadOrCreateSnapshot();
    final pendingOps = await db.loadPendingSyncOps();

    sound.setPreferences(
      soundEnabled: loadedSnapshot.player.soundEnabled,
      musicEnabled: loadedSnapshot.player.musicEnabled,
      soundVolume: loadedSnapshot.player.soundVolume,
      musicVolume: loadedSnapshot.player.musicVolume,
    );
    if (loadedSnapshot.player.musicEnabled) {
      unawaited(sound.unlockAndStartMusic());
    }

    var online = true;
    if (listenConnectivity) {
      try {
        final results = await Connectivity().checkConnectivity();
        online = results.any((r) => r != ConnectivityResult.none);
      } catch (_) {
        online = true;
      }

      _connSub?.cancel();
      _connSub = Connectivity().onConnectivityChanged.listen((results) {
        final nextOnline = results.any((r) => r != ConnectivityResult.none);
        state = state.copyWith(isOnline: nextOnline);
        if (nextOnline) {
          unawaited(flushSyncQueue());
        }
      });
    }

    state = GameState(
      snapshot: loadedSnapshot,
      isLoaded: true,
      isOnline: online,
      isSyncing: false,
      pendingCount: pendingOps.length,
    );

    if (online) {
      unawaited(flushSyncQueue());
    }
  }

  void setOnlineStatus(bool online) {
    state = state.copyWith(isOnline: online);
    if (online) {
      unawaited(flushSyncQueue());
    }
  }

  Future<void> flushSyncQueue() async {
    if (_syncing) {
      _pendingFlush = true;
      return;
    }
    if (!state.isOnline) return;

    final db = ref.read(databaseProvider);
    final syncClient = ref.read(syncClientProvider);

    _syncing = true;
    state = state.copyWith(isSyncing: true);

    try {
      final items = await db.loadPendingSyncOps();
      final token = state.snapshot.player.anonymousToken;

      final serverSnapshot = items.isNotEmpty
          ? await syncClient.syncProgress(token, items)
          : await syncClient.initPlayer(token);

      if (serverSnapshot != null) {
        final syncedIds = items.map((e) => e.id).toSet();
        await db.removePendingSyncOps(syncedIds);
        final remaining = await db.loadPendingSyncOps();
        final hasPendingReset = remaining.any((op) => op.type == SyncOpType.resetProgress);

        final merged = mergeServerAndLocalSnapshots(
          serverSnapshot,
          state.snapshot,
          hasPendingReset: hasPendingReset,
        );
        await db.saveSnapshot(merged);
        state = state.copyWith(
          snapshot: merged,
          pendingCount: remaining.length,
        );
      }
    } catch (_) {
      // Keep local state and offline queue intact for automatic retry
    } finally {
      _syncing = false;
      state = state.copyWith(isSyncing: false);
      if (_pendingFlush && state.isOnline) {
        _pendingFlush = false;
        final remaining = await db.loadPendingSyncOps();
        if (remaining.isNotEmpty) {
          unawaited(flushSyncQueue());
        }
      } else {
        _pendingFlush = false;
      }
    }
  }

  Future<void> _enqueueAndSync(PendingSyncItem item) async {
    final db = ref.read(databaseProvider);
    await db.enqueuePendingSyncOp(item);
    final pending = await db.loadPendingSyncOps();
    state = state.copyWith(pendingCount: pending.length);
    if (state.isOnline) {
      unawaited(flushSyncQueue());
    }
  }

  Future<void> setLevelDifficulty(int levelId, Difficulty difficulty) async {
    final prev = state.snapshot;
    final existing = prev.levelsProgress[levelId];
    if (existing == null) return;

    final updatedLevels = Map<int, PlayerLevelProgress>.from(prev.levelsProgress);
    updatedLevels[levelId] = existing.copyWith(selectedDifficulty: difficulty);

    final next = GameSnapshot(
      player: prev.player,
      levelsProgress: updatedLevels,
      rewards: prev.rewards,
    );
    state = state.copyWith(snapshot: next);
    await ref.read(databaseProvider).saveSnapshot(next);

    await _enqueueAndSync(
      PendingSyncItem(
        id: _uuid.v4(),
        type: SyncOpType.difficultyChange,
        levelId: levelId,
        difficulty: difficulty,
        createdAt: DateTime.now().toUtc().toIso8601String(),
      ),
    );
  }

  Future<void> setLastPlayedLevel(int levelId) async {
    final prev = state.snapshot;
    final clamped = levelId.clamp(1, 7);
    if (prev.levelsProgress[clamped]?.status == LevelStatus.locked) return;

    final now = DateTime.now().toUtc().toIso8601String();
    final next = GameSnapshot(
      player: prev.player.copyWith(lastPlayedLevel: clamped, updatedAt: now),
      levelsProgress: prev.levelsProgress,
      rewards: prev.rewards,
    );
    state = state.copyWith(snapshot: next);
    await ref.read(databaseProvider).updatePlayerFields(next.player);

    await _enqueueAndSync(
      PendingSyncItem(
        id: _uuid.v4(),
        type: SyncOpType.settingsUpdate,
        lastPlayedLevel: clamped,
        createdAt: now,
      ),
    );
  }

  Future<LevelCompletionResult> completeLevel({
    required int levelId,
    required Difficulty difficulty,
    required int moves,
    required int elapsedSeconds,
  }) async {
    final prev = state.snapshot;
    final current = prev.levelsProgress[levelId];
    if (current == null || current.status == LevelStatus.locked) {
      return const LevelCompletionResult(stars: 0, score: 0);
    }

    final calc = calculatePuzzleScoreAndStars(
      difficulty: difficulty,
      moves: moves,
      elapsedSeconds: elapsedSeconds,
    );
    final now = DateTime.now().toUtc().toIso8601String();
    final khan = getKhanById(levelId);
    int? newlyUnlockedLevelId;

    final nextProgress = Map<int, PlayerLevelProgress>.from(prev.levelsProgress);
    final nextDiffMap = Map<Difficulty, DifficultyProgressEntry>.from(
      current.difficultyProgress,
    );
    final prevDiff = nextDiffMap[difficulty];

    nextDiffMap[difficulty] = DifficultyProgressEntry(
      bestScore: (prevDiff?.bestScore ?? 0) > calc.score ? prevDiff!.bestScore : calc.score,
      bestStars: (prevDiff?.bestStars ?? 0) > calc.stars ? prevDiff!.bestStars : calc.stars,
      bestMoves: prevDiff != null && prevDiff.bestMoves > 0
          ? (prevDiff.bestMoves < moves ? prevDiff.bestMoves : moves)
          : moves,
      completedAt: prevDiff?.completedAt ?? now,
    );

    nextProgress[levelId] = PlayerLevelProgress(
      levelId: levelId,
      status: LevelStatus.completed,
      selectedDifficulty: difficulty,
      bestScore: current.bestScore > calc.score ? current.bestScore : calc.score,
      bestStars: current.bestStars > calc.stars ? current.bestStars : calc.stars,
      bestMoves: current.bestMoves > 0
          ? (current.bestMoves < moves ? current.bestMoves : moves)
          : moves,
      completedAt: current.completedAt ?? now,
      syncedAt: current.syncedAt,
      difficultyProgress: nextDiffMap,
    );

    if (levelId < 7) {
      final nextLvl = nextProgress[levelId + 1];
      if (nextLvl != null && nextLvl.status == LevelStatus.locked) {
        nextProgress[levelId + 1] = nextLvl.copyWith(status: LevelStatus.unlocked);
        newlyUnlockedLevelId = levelId + 1;
      }
    }

    final nextRewards = List<PlayerReward>.from(prev.rewards);
    if (!nextRewards.any((r) => r.rewardCode == khan.rewardCode)) {
      nextRewards.add(
        PlayerReward(
          levelId: levelId,
          rewardCode: khan.rewardCode,
          titleFa: khan.rewardTitleFa,
          earnedAt: now,
        ),
      );
      nextRewards.sort((a, b) => a.levelId.compareTo(b.levelId));
    }

    final totalStars = nextProgress.values.fold<int>(0, (s, l) => s + l.bestStars);
    final totalPoints = nextProgress.values.fold<int>(0, (s, l) => s + l.bestScore);
    final targetNext = levelId < 7 ? levelId + 1 : 7;
    final monotonicLastPlayed = prev.player.lastPlayedLevel > targetNext
        ? prev.player.lastPlayedLevel
        : targetNext;

    final nextSnapshot = GameSnapshot(
      player: prev.player.copyWith(
        lastPlayedLevel: monotonicLastPlayed,
        totalStars: totalStars,
        totalPoints: totalPoints,
        updatedAt: now,
      ),
      levelsProgress: nextProgress,
      rewards: nextRewards,
    );

    state = state.copyWith(snapshot: nextSnapshot);
    await ref.read(databaseProvider).saveSnapshot(nextSnapshot);

    await _enqueueAndSync(
      PendingSyncItem(
        id: _uuid.v4(),
        type: SyncOpType.levelCompletion,
        levelId: levelId,
        difficulty: difficulty,
        score: calc.score,
        stars: calc.stars,
        moves: moves,
        elapsedSeconds: elapsedSeconds,
        completedAt: now,
        rewardCode: khan.rewardCode,
        rewardTitleFa: khan.rewardTitleFa,
        createdAt: now,
      ),
    );

    return LevelCompletionResult(
      stars: calc.stars,
      score: calc.score,
      newlyUnlockedLevelId: newlyUnlockedLevelId,
    );
  }

  Future<void> updateAudioSettings({
    required bool soundEnabled,
    required bool musicEnabled,
  }) async {
    final prev = state.snapshot;
    final sound = ref.read(soundEngineProvider);
    sound.setPreferences(
      soundEnabled: soundEnabled,
      musicEnabled: musicEnabled,
      soundVolume: prev.player.soundVolume,
      musicVolume: prev.player.musicVolume,
    );
    if (musicEnabled) {
      unawaited(sound.unlockAndStartMusic());
    }

    final now = DateTime.now().toUtc().toIso8601String();
    final next = GameSnapshot(
      player: prev.player.copyWith(
        soundEnabled: soundEnabled,
        musicEnabled: musicEnabled,
        updatedAt: now,
      ),
      levelsProgress: prev.levelsProgress,
      rewards: prev.rewards,
    );
    state = state.copyWith(snapshot: next);
    await ref.read(databaseProvider).updatePlayerFields(next.player);

    await _enqueueAndSync(
      PendingSyncItem(
        id: _uuid.v4(),
        type: SyncOpType.settingsUpdate,
        soundEnabled: soundEnabled,
        musicEnabled: musicEnabled,
        createdAt: now,
      ),
    );
  }

  Future<void> updateAudioVolumes({
    required double soundVolume,
    required double musicVolume,
  }) async {
    final sv = soundVolume.clamp(0.0, 1.0);
    final mv = musicVolume.clamp(0.0, 1.0);
    final prev = state.snapshot;
    ref.read(soundEngineProvider).setPreferences(
          soundEnabled: prev.player.soundEnabled,
          musicEnabled: prev.player.musicEnabled,
          soundVolume: sv,
          musicVolume: mv,
        );

    final next = GameSnapshot(
      player: prev.player.copyWith(
        soundVolume: sv,
        musicVolume: mv,
        updatedAt: DateTime.now().toUtc().toIso8601String(),
      ),
      levelsProgress: prev.levelsProgress,
      rewards: prev.rewards,
    );
    state = state.copyWith(snapshot: next);

    _volumePersistTimer?.cancel();
    _volumePersistTimer = Timer(const Duration(milliseconds: 220), () {
      unawaited(ref.read(databaseProvider).updatePlayerFields(next.player));
    });
  }

  Future<void> updateDisplayName(String displayName) async {
    final cleaned = sanitizeDisplayName(displayName);
    final prev = state.snapshot;
    final now = DateTime.now().toUtc().toIso8601String();
    final next = GameSnapshot(
      player: prev.player.copyWith(displayName: cleaned, updatedAt: now),
      levelsProgress: prev.levelsProgress,
      rewards: prev.rewards,
    );
    state = state.copyWith(snapshot: next);
    await ref.read(databaseProvider).updatePlayerFields(next.player);

    await _enqueueAndSync(
      PendingSyncItem(
        id: _uuid.v4(),
        type: SyncOpType.settingsUpdate,
        displayName: cleaned,
        createdAt: now,
      ),
    );
  }

  Future<void> resetProgress() async {
    final prev = state.snapshot.player;
    final fresh = createInitialSnapshot(prev.anonymousToken);
    final preserved = GameSnapshot(
      player: fresh.player.copyWith(
        id: prev.id,
        displayName: prev.displayName,
        soundEnabled: prev.soundEnabled,
        musicEnabled: prev.musicEnabled,
        soundVolume: prev.soundVolume,
        musicVolume: prev.musicVolume,
      ),
      levelsProgress: fresh.levelsProgress,
      rewards: const [],
    );

    final db = ref.read(databaseProvider);
    await db.clearPendingSyncOps();
    await db.saveSnapshot(preserved);
    state = state.copyWith(snapshot: preserved, pendingCount: 0);

    try {
      if (!state.isOnline) throw Exception('Offline');
      await ref.read(syncClientProvider).resetPlayer(prev.anonymousToken);
    } catch (_) {
      await _enqueueAndSync(
        PendingSyncItem(
          id: _uuid.v4(),
          type: SyncOpType.resetProgress,
          createdAt: DateTime.now().toUtc().toIso8601String(),
        ),
      );
    }
  }
}
