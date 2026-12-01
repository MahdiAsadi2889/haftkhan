import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haft_khan/core/audio/sound_engine.dart';
import 'package:haft_khan/core/database/app_database.dart';
import 'package:haft_khan/core/models/game_models.dart';
import 'package:haft_khan/core/sync/game_notifier.dart';
import 'package:haft_khan/core/sync/sync_client.dart';

class _FakeSyncClient implements SyncClient {
  int syncCalls = 0;
  int resetCalls = 0;
  bool shouldFail = false;

  @override
  Future<GameSnapshot?> initPlayer(String anonymousToken,
      {String? displayName}) async {
    if (shouldFail) throw Exception('Offline');
    return null;
  }

  @override
  Future<GameSnapshot?> resetPlayer(String anonymousToken) async {
    resetCalls++;
    if (shouldFail) throw Exception('Offline');
    return null;
  }

  @override
  Future<GameSnapshot?> syncProgress(
    String anonymousToken,
    List<PendingSyncItem> items,
  ) async {
    syncCalls++;
    if (shouldFail) throw Exception('Offline');
    await Future<void>.delayed(const Duration(milliseconds: 25));
    return null;
  }
}

class _SpySoundEngine extends SoundEngine {
  _SpySoundEngine() : super(enablePlayers: false);

  int unlockCalls = 0;
  bool? lastSetSoundEnabled;
  bool? lastSetMusicEnabled;

  @override
  void setPreferences({
    required bool soundEnabled,
    required bool musicEnabled,
    double? soundVolume,
    double? musicVolume,
  }) {
    lastSetSoundEnabled = soundEnabled;
    lastSetMusicEnabled = musicEnabled;
    super.setPreferences(
      soundEnabled: soundEnabled,
      musicEnabled: musicEnabled,
      soundVolume: soundVolume,
      musicVolume: musicVolume,
    );
  }

  @override
  Future<void> unlockAndStartMusic() async {
    unlockCalls++;
  }
}

void main() {
  group('AppDatabase & GameNotifier Offline/Sync Lifecycle', () {
    late AppDatabase db;
    late _FakeSyncClient fakeSync;
    late _SpySoundEngine headlessSound;
    late ProviderContainer container;

    setUp(() async {
      db = AppDatabase.inMemory();
      fakeSync = _FakeSyncClient();
      headlessSound = _SpySoundEngine();
      container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          syncClientProvider.overrideWithValue(fakeSync),
          soundEngineProvider.overrideWithValue(headlessSound),
        ],
      );
      await container.read(gameNotifierProvider.notifier).initialize(
            listenConnectivity: false,
          );
    });

    tearDown(() async {
      container.dispose();
      await db.close();
    });

    test(
        'startup initialize automatically starts epic background music when musicEnabled is true',
        () async {
      expect(headlessSound.lastSetMusicEnabled, isTrue);
      expect(headlessSound.unlockCalls, 1);

      // Disable music and persist; subsequent fresh initialize should NOT auto-start music
      await container.read(gameNotifierProvider.notifier).updateAudioSettings(
            soundEnabled: true,
            musicEnabled: false,
          );
      final afterDisable = container.read(gameNotifierProvider).snapshot.player;
      expect(afterDisable.musicEnabled, isFalse);

      final secondSpy = _SpySoundEngine();
      final secondContainer = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          syncClientProvider.overrideWithValue(fakeSync),
          soundEngineProvider.overrideWithValue(secondSpy),
        ],
      );
      addTearDown(secondContainer.dispose);
      await secondContainer.read(gameNotifierProvider.notifier).initialize(
            listenConnectivity: false,
          );
      expect(secondSpy.lastSetMusicEnabled, isFalse);
      expect(secondSpy.unlockCalls, 0);
    });

    test(
        'completing Khans sequentially unlocks next Khan and stores per-difficulty stats',
        () async {
      final notifier = container.read(gameNotifierProvider.notifier);
      notifier.setOnlineStatus(false);

      final res1 = await notifier.completeLevel(
        levelId: 1,
        difficulty: Difficulty.easy,
        moves: 10,
        elapsedSeconds: 30,
      );
      expect(res1.stars, 3);
      expect(res1.newlyUnlockedLevelId, 2);

      final res1Hard = await notifier.completeLevel(
        levelId: 1,
        difficulty: Difficulty.hard,
        moves: 28,
        elapsedSeconds: 45,
      );
      expect(res1Hard.stars, 3);

      // Verify state in memory and persisted directly inside SQLite
      final state = container.read(gameNotifierProvider);
      expect(state.snapshot.levelsProgress[1]?.status, LevelStatus.completed);
      expect(state.snapshot.levelsProgress[2]?.status, LevelStatus.unlocked);
      expect(
          state.snapshot.levelsProgress[1]?.difficultyProgress
              .containsKey(Difficulty.easy),
          isTrue);
      expect(
          state.snapshot.levelsProgress[1]?.difficultyProgress
              .containsKey(Difficulty.hard),
          isTrue);
      expect(state.snapshot.rewards.length, 1);
      expect(state.pendingCount, 2);

      // Simulate restart from SQLite database
      final reloaded = await db.loadOrCreateSnapshot();
      expect(reloaded.levelsProgress[1]?.status, LevelStatus.completed);
      expect(reloaded.levelsProgress[2]?.status, LevelStatus.unlocked);
      expect(
          reloaded.levelsProgress[1]?.difficultyProgress[Difficulty.hard]
              ?.bestStars,
          3);
    });

    test('monotonic lastPlayedLevel prevents backwards regression on replay',
        () async {
      final notifier = container.read(gameNotifierProvider.notifier);
      notifier.setOnlineStatus(false);

      await notifier.completeLevel(
        levelId: 1,
        difficulty: Difficulty.easy,
        moves: 10,
        elapsedSeconds: 20,
      );
      await notifier.completeLevel(
        levelId: 2,
        difficulty: Difficulty.easy,
        moves: 11,
        elapsedSeconds: 25,
      );
      expect(
          container.read(gameNotifierProvider).snapshot.player.lastPlayedLevel,
          3);

      // Replay Khan 1 -> lastPlayedLevel must remain 3 (never regress to 2)
      await notifier.completeLevel(
        levelId: 1,
        difficulty: Difficulty.medium,
        moves: 20,
        elapsedSeconds: 40,
      );
      expect(
          container.read(gameNotifierProvider).snapshot.player.lastPlayedLevel,
          3);
    });

    test(
        'offline reset wipes SQLite progress cleanly even when backend is unreachable',
        () async {
      final notifier = container.read(gameNotifierProvider.notifier);
      fakeSync.shouldFail = true;
      notifier.setOnlineStatus(false);

      await notifier.completeLevel(
        levelId: 1,
        difficulty: Difficulty.easy,
        moves: 10,
        elapsedSeconds: 20,
      );
      expect(container.read(gameNotifierProvider).snapshot.completedCount, 1);

      await notifier.resetProgress();
      final afterReset = container.read(gameNotifierProvider);
      expect(afterReset.snapshot.completedCount, 0);
      expect(afterReset.snapshot.levelsProgress[2]?.status, LevelStatus.locked);
      expect(afterReset.snapshot.rewards, isEmpty);

      final pending = await db.loadPendingSyncOps();
      expect(pending.length, 1);
      expect(pending.first.type, SyncOpType.resetProgress);
    });
  });
}
