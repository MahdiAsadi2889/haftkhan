import 'package:flutter_test/flutter_test.dart';
import 'package:haft_khan/core/models/game_models.dart';
import 'package:haft_khan/core/scoring/scoring.dart';

void main() {
  group('Scoring and Star Thresholds', () {
    test('awards 3 stars for efficient par solve and scales difficulty multiplier', () {
      final easyFast = calculatePuzzleScoreAndStars(
        difficulty: Difficulty.easy,
        moves: 8,
        elapsedSeconds: 20,
      );
      expect(easyFast.stars, 3);
      expect(easyFast.score, greaterThan(250));

      final hardFast = calculatePuzzleScoreAndStars(
        difficulty: Difficulty.hard,
        moves: 26,
        elapsedSeconds: 30,
      );
      expect(hardFast.stars, 3);
      expect(hardFast.score, greaterThan(easyFast.score));
    });

    test('awards 2 stars mid-par and at least 1 star for higher move counts', () {
      final twoStars = calculatePuzzleScoreAndStars(
        difficulty: Difficulty.easy,
        moves: 18,
        elapsedSeconds: 120,
      );
      expect(twoStars.stars, 2);

      final oneStar = calculatePuzzleScoreAndStars(
        difficulty: Difficulty.easy,
        moves: 40,
        elapsedSeconds: 500,
      );
      expect(oneStar.stars, 1);
      expect(oneStar.score, 150);
    });
  });

  group('Sanitization and Snapshot Merge', () {
    test('sanitizeDisplayName strips unsafe chars and limits length', () {
      expect(sanitizeDisplayName('  <script>رستم</script>  '), 'scriptرستم/script');
      expect(sanitizeDisplayName('   '), 'پهلوان کوچک');
      expect(sanitizeDisplayName('آ' * 50).length, 32);
    });

    test('sanitizeSnapshot enforces sequential Khan unlock invariant', () {
      final base = createInitialSnapshot('tok-1');
      final tampered = GameSnapshot(
        player: base.player.copyWith(lastPlayedLevel: 5, totalStars: 99),
        levelsProgress: {
          ...base.levelsProgress,
          1: base.levelsProgress[1]!.copyWith(status: LevelStatus.locked),
          4: base.levelsProgress[4]!.copyWith(
            status: LevelStatus.completed,
            bestScore: 500,
            bestStars: 3,
          ),
        },
        rewards: const [],
      );

      final safe = sanitizeSnapshot(tampered, 'tok-1');
      expect(safe.levelsProgress[1]?.status, LevelStatus.unlocked);
      expect(safe.levelsProgress[4]?.status, LevelStatus.locked);
      expect(safe.levelsProgress[4]?.bestScore, 0);
      expect(safe.player.lastPlayedLevel, 1);
      expect(safe.player.totalStars, 0);
    });

    test('mergeServerAndLocalSnapshots respects hasPendingReset flag', () {
      final server = createInitialSnapshot('tok-1');
      final serverProgressed = GameSnapshot(
        player: server.player.copyWith(totalStars: 3, lastPlayedLevel: 2),
        levelsProgress: {
          ...server.levelsProgress,
          1: server.levelsProgress[1]!.copyWith(
            status: LevelStatus.completed,
            bestStars: 3,
            bestScore: 300,
            bestMoves: 9,
          ),
          2: server.levelsProgress[2]!.copyWith(status: LevelStatus.unlocked),
        },
        rewards: [
          const PlayerReward(
            levelId: 1,
            rewardCode: 'medal_khan_1_loyalty',
            titleFa: 'نشان وفای رخش',
            earnedAt: '2026-01-01T00:00:00Z',
          ),
        ],
      );

      final localReset = createInitialSnapshot('tok-1');
      final afterResetMerge = mergeServerAndLocalSnapshots(
        serverProgressed,
        localReset,
        hasPendingReset: true,
      );
      expect(afterResetMerge.completedCount, 0);
      expect(afterResetMerge.rewards, isEmpty);

      final afterNormalMerge = mergeServerAndLocalSnapshots(
        serverProgressed,
        localReset,
        hasPendingReset: false,
      );
      expect(afterNormalMerge.completedCount, 1);
      expect(afterNormalMerge.levelsProgress[2]?.status, LevelStatus.unlocked);
    });
  });
}
