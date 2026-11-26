import '../../features/khans/data/khans_data.dart';
import '../models/game_models.dart';

class ScoreAndStars {
  const ScoreAndStars({required this.stars, required this.score});
  final int stars;
  final int score;
}

ScoreAndStars calculatePuzzleScoreAndStars({
  required Difficulty difficulty,
  required int moves,
  required int elapsedSeconds,
}) {
  final safeMoves = moves < 1 ? 1 : moves;
  final safeSeconds = elapsedSeconds.clamp(0, 86400);

  final grid = difficulty == Difficulty.easy
      ? 3
      : difficulty == Difficulty.medium
          ? 4
          : 5;
  final tileCount = grid * grid;
  final parMoves3Stars = tileCount + (grid * 1.5).floor();
  final parMoves2Stars = tileCount * 2 + grid;

  var stars = 1;
  if (safeMoves <= parMoves3Stars) {
    stars = 3;
  } else if (safeMoves <= parMoves2Stars) {
    stars = 2;
  }

  final difficultyMultiplier = difficulty == Difficulty.easy
      ? 1.0
      : difficulty == Difficulty.medium
          ? 1.5
          : 2.2;
  final basePoints = (150 * difficultyMultiplier).round();
  final efficiencyBonus = ((parMoves2Stars - safeMoves) * 12).clamp(0, 100000);
  final speedBonus = (120 - (safeSeconds ~/ 2)).clamp(0, 90);
  final score = basePoints + efficiencyBonus + speedBonus;

  return ScoreAndStars(stars: stars, score: score);
}

String sanitizeDisplayName(String? raw) {
  if (raw == null) return 'پهلوان کوچک';
  final stripped = raw
      .replaceAll(RegExp(r'[<>`"\x27\\]'), '')
      .replaceAll(RegExp(r'[\u0000-\u001F\u007F]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (stripped.isEmpty) return 'پهلوان کوچک';
  return stripped.length > 32 ? stripped.substring(0, 32) : stripped;
}

GameSnapshot createInitialSnapshot(String token) {
  final now = DateTime.now().toUtc().toIso8601String();
  final levels = <int, PlayerLevelProgress>{};
  for (final khan in kKhans) {
    levels[khan.id] = PlayerLevelProgress(
      levelId: khan.id,
      status: khan.id == 1 ? LevelStatus.unlocked : LevelStatus.locked,
      selectedDifficulty: Difficulty.easy,
      bestScore: 0,
      bestStars: 0,
      bestMoves: 0,
    );
  }
  return GameSnapshot(
    player: PlayerProfile(
      id: token,
      anonymousToken: token,
      displayName: 'پهلوان کوچک',
      lastPlayedLevel: 1,
      totalStars: 0,
      totalPoints: 0,
      soundEnabled: true,
      musicEnabled: true,
      soundVolume: 0.8,
      musicVolume: 0.7,
      updatedAt: now,
    ),
    levelsProgress: levels,
    rewards: const [],
  );
}

GameSnapshot sanitizeSnapshot(GameSnapshot? raw, String fallbackToken) {
  if (raw == null) return createInitialSnapshot(fallbackToken);

  final levelsProgress = <int, PlayerLevelProgress>{};
  var prevCompleted = true;

  for (final khan in kKhans) {
    final entry = raw.levelsProgress[khan.id];
    var status = entry?.status ?? (khan.id == 1 ? LevelStatus.unlocked : LevelStatus.locked);
    if (khan.id == 1 && status == LevelStatus.locked) {
      status = LevelStatus.unlocked;
    }
    if (khan.id > 1 && !prevCompleted) {
      status = LevelStatus.locked;
    }

    final cleared = status == LevelStatus.completed;
    final cleanDiff = <Difficulty, DifficultyProgressEntry>{};
    if (cleared && entry != null) {
      entry.difficultyProgress.forEach((diff, val) {
        if (val.bestScore > 0 || val.bestStars > 0 || val.bestMoves > 0) {
          cleanDiff[diff] = DifficultyProgressEntry(
            bestScore: val.bestScore < 0 ? 0 : val.bestScore,
            bestStars: val.bestStars.clamp(0, 3),
            bestMoves: val.bestMoves < 0 ? 0 : val.bestMoves,
            completedAt: val.completedAt,
          );
        }
      });
    }

    levelsProgress[khan.id] = PlayerLevelProgress(
      levelId: khan.id,
      status: status,
      selectedDifficulty: entry?.selectedDifficulty ?? Difficulty.easy,
      bestScore: cleared ? ((entry?.bestScore ?? 0) < 0 ? 0 : entry!.bestScore) : 0,
      bestStars: cleared ? (entry?.bestStars ?? 0).clamp(0, 3) : 0,
      bestMoves: cleared ? ((entry?.bestMoves ?? 0) < 0 ? 0 : entry!.bestMoves) : 0,
      completedAt: cleared ? entry?.completedAt : null,
      syncedAt: entry?.syncedAt,
      difficultyProgress: cleanDiff,
    );
    prevCompleted = status == LevelStatus.completed;
  }

  final rewardMap = <String, PlayerReward>{};
  for (final r in raw.rewards) {
    final khan = kKhans.where((k) => k.id == r.levelId).firstOrNull;
    if (khan == null || levelsProgress[r.levelId]?.status != LevelStatus.completed) {
      continue;
    }
    rewardMap.putIfAbsent(
      khan.rewardCode,
      () => PlayerReward(
        levelId: khan.id,
        rewardCode: khan.rewardCode,
        titleFa: khan.rewardTitleFa,
        earnedAt: r.earnedAt,
      ),
    );
  }
  for (final khan in kKhans) {
    if (levelsProgress[khan.id]?.status == LevelStatus.completed &&
        !rewardMap.containsKey(khan.rewardCode)) {
      rewardMap[khan.rewardCode] = PlayerReward(
        levelId: khan.id,
        rewardCode: khan.rewardCode,
        titleFa: khan.rewardTitleFa,
        earnedAt: levelsProgress[khan.id]?.completedAt ?? DateTime.now().toUtc().toIso8601String(),
      );
    }
  }

  final totalStars = levelsProgress.values.fold<int>(0, (s, l) => s + l.bestStars);
  final totalPoints = levelsProgress.values.fold<int>(0, (s, l) => s + l.bestScore);

  final highestUnlocked = kKhans.reversed
          .where((k) => levelsProgress[k.id]?.status != LevelStatus.locked)
          .firstOrNull
          ?.id ??
      1;
  final rawLast = raw.player.lastPlayedLevel.clamp(1, 7);
  final lastPlayed =
      levelsProgress[rawLast]?.status == LevelStatus.locked ? highestUnlocked : rawLast;

  return GameSnapshot(
    player: PlayerProfile(
      id: raw.player.id.isNotEmpty ? raw.player.id : fallbackToken,
      anonymousToken: fallbackToken,
      displayName: sanitizeDisplayName(raw.player.displayName),
      lastPlayedLevel: lastPlayed,
      totalStars: totalStars,
      totalPoints: totalPoints,
      soundEnabled: raw.player.soundEnabled,
      musicEnabled: raw.player.musicEnabled,
      soundVolume: raw.player.soundVolume.clamp(0.0, 1.0),
      musicVolume: raw.player.musicVolume.clamp(0.0, 1.0),
      updatedAt: raw.player.updatedAt,
    ),
    levelsProgress: levelsProgress,
    rewards: rewardMap.values.toList()..sort((a, b) => a.levelId.compareTo(b.levelId)),
  );
}

GameSnapshot mergeServerAndLocalSnapshots(
  GameSnapshot serverSnapshot,
  GameSnapshot local, {
  required bool hasPendingReset,
}) {
  if (hasPendingReset) return local;

  final mergedProgress = <int, PlayerLevelProgress>{...serverSnapshot.levelsProgress};
  for (final khan in kKhans) {
    final s = serverSnapshot.levelsProgress[khan.id];
    final l = local.levelsProgress[khan.id];
    if (s == null && l != null) {
      mergedProgress[khan.id] = l;
    } else if (s != null && l != null) {
      final bestStatus = l.status.index > s.status.index ? l.status : s.status;
      final mergedDiff = <Difficulty, DifficultyProgressEntry>{};
      for (final d in Difficulty.values) {
        final ld = l.difficultyProgress[d];
        final sd = s.difficultyProgress[d];
        if (ld != null || sd != null) {
          final lMoves = ld?.bestMoves ?? 0;
          final sMoves = sd?.bestMoves ?? 0;
          mergedDiff[d] = DifficultyProgressEntry(
            bestScore: (ld?.bestScore ?? 0) > (sd?.bestScore ?? 0)
                ? ld!.bestScore
                : (sd?.bestScore ?? 0),
            bestStars: (ld?.bestStars ?? 0) > (sd?.bestStars ?? 0)
                ? ld!.bestStars
                : (sd?.bestStars ?? 0),
            bestMoves: lMoves > 0 && sMoves > 0
                ? (lMoves < sMoves ? lMoves : sMoves)
                : (lMoves > sMoves ? lMoves : sMoves),
            completedAt: ld?.completedAt ?? sd?.completedAt,
          );
        }
      }

      mergedProgress[khan.id] = PlayerLevelProgress(
        levelId: khan.id,
        status: bestStatus,
        selectedDifficulty: l.selectedDifficulty,
        bestScore: l.bestScore > s.bestScore ? l.bestScore : s.bestScore,
        bestStars: l.bestStars > s.bestStars ? l.bestStars : s.bestStars,
        bestMoves: l.bestMoves > 0 && s.bestMoves > 0
            ? (l.bestMoves < s.bestMoves ? l.bestMoves : s.bestMoves)
            : (l.bestMoves > s.bestMoves ? l.bestMoves : s.bestMoves),
        completedAt: l.completedAt ?? s.completedAt,
        syncedAt: s.syncedAt,
        difficultyProgress: mergedDiff,
      );
    }
  }

  final rewardMap = <String, PlayerReward>{};
  for (final r in [...serverSnapshot.rewards, ...local.rewards]) {
    rewardMap.putIfAbsent(r.rewardCode, () => r);
  }

  final bestLastPlayed = local.player.lastPlayedLevel > serverSnapshot.player.lastPlayedLevel
      ? local.player.lastPlayedLevel
      : serverSnapshot.player.lastPlayedLevel;

  return sanitizeSnapshot(
    GameSnapshot(
      player: serverSnapshot.player.copyWith(
        lastPlayedLevel: bestLastPlayed,
        soundVolume: local.player.soundVolume,
        musicVolume: local.player.musicVolume,
      ),
      levelsProgress: mergedProgress,
      rewards: rewardMap.values.toList()..sort((a, b) => a.levelId.compareTo(b.levelId)),
    ),
    local.player.anonymousToken,
  );
}
