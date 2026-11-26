enum Difficulty {
  easy,
  medium,
  hard;

  static Difficulty fromString(Object? raw) {
    switch (raw) {
      case 'medium':
        return Difficulty.medium;
      case 'hard':
        return Difficulty.hard;
      case 'easy':
      default:
        return Difficulty.easy;
    }
  }

  static bool isValid(Object? raw) =>
      raw == 'easy' || raw == 'medium' || raw == 'hard';
}

enum LevelStatus {
  locked,
  unlocked,
  completed;

  static LevelStatus fromString(Object? raw, {LevelStatus fallback = LevelStatus.locked}) {
    switch (raw) {
      case 'locked':
        return LevelStatus.locked;
      case 'unlocked':
        return LevelStatus.unlocked;
      case 'completed':
        return LevelStatus.completed;
      default:
        return fallback;
    }
  }
}

enum KhanBiomeType {
  meadow,
  desert,
  dragonPass,
  garden,
  valley,
  fortress,
  cavern,
}

class KhanDefinition {
  const KhanDefinition({
    required this.id,
    required this.slug,
    required this.titleFa,
    required this.shortTitleFa,
    required this.subtitleFa,
    required this.mapDescriptionFa,
    required this.biomeType,
    required this.biomeLabelFa,
    required this.assetImagePath,
    required this.childStoryFa,
    required this.shahnamehNoteFa,
    required this.rewardCode,
    required this.rewardTitleFa,
    required this.rewardDescriptionFa,
    required this.encouragementFa,
    required this.accentColorHex,
  });

  final int id;
  final String slug;
  final String titleFa;
  final String shortTitleFa;
  final String subtitleFa;
  final String mapDescriptionFa;
  final KhanBiomeType biomeType;
  final String biomeLabelFa;
  final String assetImagePath;
  final String childStoryFa;
  final String shahnamehNoteFa;
  final String rewardCode;
  final String rewardTitleFa;
  final String rewardDescriptionFa;
  final String encouragementFa;
  final int accentColorHex;
}

class DifficultyProgressEntry {
  const DifficultyProgressEntry({
    required this.bestScore,
    required this.bestStars,
    required this.bestMoves,
    this.completedAt,
  });

  final int bestScore;
  final int bestStars;
  final int bestMoves;
  final String? completedAt;

  Map<String, dynamic> toJson() => {
        'bestScore': bestScore,
        'bestStars': bestStars,
        'bestMoves': bestMoves,
        'completedAt': completedAt,
      };

  factory DifficultyProgressEntry.fromJson(Map<String, dynamic> json) {
    return DifficultyProgressEntry(
      bestScore: (json['bestScore'] as num?)?.toInt() ?? 0,
      bestStars: (json['bestStars'] as num?)?.toInt() ?? 0,
      bestMoves: (json['bestMoves'] as num?)?.toInt() ?? 0,
      completedAt: json['completedAt'] as String?,
    );
  }
}

class PlayerLevelProgress {
  const PlayerLevelProgress({
    required this.levelId,
    required this.status,
    required this.selectedDifficulty,
    required this.bestScore,
    required this.bestStars,
    required this.bestMoves,
    this.completedAt,
    this.syncedAt,
    this.difficultyProgress = const {},
  });

  final int levelId;
  final LevelStatus status;
  final Difficulty selectedDifficulty;
  final int bestScore;
  final int bestStars;
  final int bestMoves;
  final String? completedAt;
  final String? syncedAt;
  final Map<Difficulty, DifficultyProgressEntry> difficultyProgress;

  PlayerLevelProgress copyWith({
    LevelStatus? status,
    Difficulty? selectedDifficulty,
    int? bestScore,
    int? bestStars,
    int? bestMoves,
    String? completedAt,
    String? syncedAt,
    Map<Difficulty, DifficultyProgressEntry>? difficultyProgress,
  }) {
    return PlayerLevelProgress(
      levelId: levelId,
      status: status ?? this.status,
      selectedDifficulty: selectedDifficulty ?? this.selectedDifficulty,
      bestScore: bestScore ?? this.bestScore,
      bestStars: bestStars ?? this.bestStars,
      bestMoves: bestMoves ?? this.bestMoves,
      completedAt: completedAt ?? this.completedAt,
      syncedAt: syncedAt ?? this.syncedAt,
      difficultyProgress: difficultyProgress ?? this.difficultyProgress,
    );
  }

  Map<String, dynamic> toJson() => {
        'levelId': levelId,
        'status': status.name,
        'selectedDifficulty': selectedDifficulty.name,
        'bestScore': bestScore,
        'bestStars': bestStars,
        'bestMoves': bestMoves,
        'completedAt': completedAt,
        'syncedAt': syncedAt,
        'difficultyProgress': difficultyProgress.map(
          (k, v) => MapEntry(k.name, v.toJson()),
        ),
      };

  factory PlayerLevelProgress.fromJson(Map<String, dynamic> json) {
    final diffMap = <Difficulty, DifficultyProgressEntry>{};
    final rawDiff = json['difficultyProgress'];
    if (rawDiff is Map) {
      for (final d in Difficulty.values) {
        final entry = rawDiff[d.name];
        if (entry is Map) {
          diffMap[d] = DifficultyProgressEntry.fromJson(
            Map<String, dynamic>.from(entry),
          );
        }
      }
    }

    return PlayerLevelProgress(
      levelId: (json['levelId'] as num?)?.toInt() ?? 1,
      status: LevelStatus.fromString(json['status']),
      selectedDifficulty: Difficulty.fromString(json['selectedDifficulty']),
      bestScore: (json['bestScore'] as num?)?.toInt() ?? 0,
      bestStars: (json['bestStars'] as num?)?.toInt() ?? 0,
      bestMoves: (json['bestMoves'] as num?)?.toInt() ?? 0,
      completedAt: json['completedAt'] as String?,
      syncedAt: json['syncedAt'] as String?,
      difficultyProgress: diffMap,
    );
  }
}

class PlayerReward {
  const PlayerReward({
    required this.levelId,
    required this.rewardCode,
    required this.titleFa,
    required this.earnedAt,
  });

  final int levelId;
  final String rewardCode;
  final String titleFa;
  final String earnedAt;

  Map<String, dynamic> toJson() => {
        'levelId': levelId,
        'rewardCode': rewardCode,
        'titleFa': titleFa,
        'earnedAt': earnedAt,
      };

  factory PlayerReward.fromJson(Map<String, dynamic> json) {
    return PlayerReward(
      levelId: (json['levelId'] as num?)?.toInt() ?? 1,
      rewardCode: json['rewardCode'] as String? ?? '',
      titleFa: json['titleFa'] as String? ?? '',
      earnedAt: json['earnedAt'] as String? ?? DateTime.now().toUtc().toIso8601String(),
    );
  }
}

class PlayerProfile {
  const PlayerProfile({
    required this.id,
    required this.anonymousToken,
    required this.displayName,
    required this.lastPlayedLevel,
    required this.totalStars,
    required this.totalPoints,
    required this.soundEnabled,
    required this.musicEnabled,
    this.soundVolume = 0.8,
    this.musicVolume = 0.7,
    required this.updatedAt,
  });

  final String id;
  final String anonymousToken;
  final String displayName;
  final int lastPlayedLevel;
  final int totalStars;
  final int totalPoints;
  final bool soundEnabled;
  final bool musicEnabled;
  final double soundVolume;
  final double musicVolume;
  final String updatedAt;

  PlayerProfile copyWith({
    String? id,
    String? displayName,
    int? lastPlayedLevel,
    int? totalStars,
    int? totalPoints,
    bool? soundEnabled,
    bool? musicEnabled,
    double? soundVolume,
    double? musicVolume,
    String? updatedAt,
  }) {
    return PlayerProfile(
      id: id ?? this.id,
      anonymousToken: anonymousToken,
      displayName: displayName ?? this.displayName,
      lastPlayedLevel: lastPlayedLevel ?? this.lastPlayedLevel,
      totalStars: totalStars ?? this.totalStars,
      totalPoints: totalPoints ?? this.totalPoints,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      musicEnabled: musicEnabled ?? this.musicEnabled,
      soundVolume: soundVolume ?? this.soundVolume,
      musicVolume: musicVolume ?? this.musicVolume,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'anonymousToken': anonymousToken,
        'displayName': displayName,
        'lastPlayedLevel': lastPlayedLevel,
        'totalStars': totalStars,
        'totalPoints': totalPoints,
        'soundEnabled': soundEnabled,
        'musicEnabled': musicEnabled,
        'soundVolume': soundVolume,
        'musicVolume': musicVolume,
        'updatedAt': updatedAt,
      };

  factory PlayerProfile.fromJson(Map<String, dynamic> json) {
    return PlayerProfile(
      id: json['id'] as String? ?? '',
      anonymousToken: json['anonymousToken'] as String? ?? '',
      displayName: json['displayName'] as String? ?? 'پهلوان کوچک',
      lastPlayedLevel: (json['lastPlayedLevel'] as num?)?.toInt() ?? 1,
      totalStars: (json['totalStars'] as num?)?.toInt() ?? 0,
      totalPoints: (json['totalPoints'] as num?)?.toInt() ?? 0,
      soundEnabled: json['soundEnabled'] as bool? ?? true,
      musicEnabled: json['musicEnabled'] as bool? ?? true,
      soundVolume: (json['soundVolume'] as num?)?.toDouble() ?? 0.8,
      musicVolume: (json['musicVolume'] as num?)?.toDouble() ?? 0.7,
      updatedAt: json['updatedAt'] as String? ?? DateTime.now().toUtc().toIso8601String(),
    );
  }
}

class GameSnapshot {
  const GameSnapshot({
    required this.player,
    required this.levelsProgress,
    required this.rewards,
  });

  final PlayerProfile player;
  final Map<int, PlayerLevelProgress> levelsProgress;
  final List<PlayerReward> rewards;

  bool get hasAnyProgress => levelsProgress.values.any(
        (lvl) => lvl.status == LevelStatus.completed || lvl.bestScore > 0,
      );

  int get completedCount =>
      levelsProgress.values.where((l) => l.status == LevelStatus.completed).length;

  Map<String, dynamic> toJson() => {
        'player': player.toJson(),
        'levelsProgress': levelsProgress.map((k, v) => MapEntry(k.toString(), v.toJson())),
        'rewards': rewards.map((r) => r.toJson()).toList(),
      };

  factory GameSnapshot.fromJson(Map<String, dynamic> json) {
    final rawLevels = json['levelsProgress'];
    final levels = <int, PlayerLevelProgress>{};
    if (rawLevels is Map) {
      rawLevels.forEach((key, value) {
        final id = int.tryParse(key.toString());
        if (id != null && value is Map) {
          levels[id] = PlayerLevelProgress.fromJson(Map<String, dynamic>.from(value));
        }
      });
    }

    final rawRewards = json['rewards'];
    final rewards = <PlayerReward>[];
    if (rawRewards is List) {
      for (final item in rawRewards) {
        if (item is Map) {
          rewards.add(PlayerReward.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    final rawPlayer = json['player'];
    final player = rawPlayer is Map
        ? PlayerProfile.fromJson(Map<String, dynamic>.from(rawPlayer))
        : PlayerProfile(
            id: '',
            anonymousToken: '',
            displayName: 'پهلوان کوچک',
            lastPlayedLevel: 1,
            totalStars: 0,
            totalPoints: 0,
            soundEnabled: true,
            musicEnabled: true,
            updatedAt: DateTime.now().toUtc().toIso8601String(),
          );

    return GameSnapshot(player: player, levelsProgress: levels, rewards: rewards);
  }
}

enum SyncOpType {
  levelCompletion('level_completion'),
  difficultyChange('difficulty_change'),
  settingsUpdate('settings_update'),
  resetProgress('reset_progress');

  const SyncOpType(this.wireName);
  final String wireName;

  static SyncOpType fromWire(String raw) {
    for (final val in values) {
      if (val.wireName == raw) return val;
    }
    return SyncOpType.settingsUpdate;
  }
}

class PendingSyncItem {
  const PendingSyncItem({
    required this.id,
    required this.type,
    this.levelId,
    this.difficulty,
    this.score,
    this.stars,
    this.moves,
    this.elapsedSeconds,
    this.completedAt,
    this.rewardCode,
    this.rewardTitleFa,
    this.soundEnabled,
    this.musicEnabled,
    this.displayName,
    this.lastPlayedLevel,
    required this.createdAt,
  });

  final String id;
  final SyncOpType type;
  final int? levelId;
  final Difficulty? difficulty;
  final int? score;
  final int? stars;
  final int? moves;
  final int? elapsedSeconds;
  final String? completedAt;
  final String? rewardCode;
  final String? rewardTitleFa;
  final bool? soundEnabled;
  final bool? musicEnabled;
  final String? displayName;
  final int? lastPlayedLevel;
  final String createdAt;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'id': id,
      'type': type.wireName,
      'createdAt': createdAt,
    };
    if (levelId != null) map['levelId'] = levelId;
    if (difficulty != null) map['difficulty'] = difficulty!.name;
    if (score != null) map['score'] = score;
    if (stars != null) map['stars'] = stars;
    if (moves != null) map['moves'] = moves;
    if (elapsedSeconds != null) map['elapsedSeconds'] = elapsedSeconds;
    if (completedAt != null) map['completedAt'] = completedAt;
    if (rewardCode != null) map['rewardCode'] = rewardCode;
    if (rewardTitleFa != null) map['rewardTitleFa'] = rewardTitleFa;
    if (soundEnabled != null) map['soundEnabled'] = soundEnabled;
    if (musicEnabled != null) map['musicEnabled'] = musicEnabled;
    if (displayName != null) map['displayName'] = displayName;
    if (lastPlayedLevel != null) map['lastPlayedLevel'] = lastPlayedLevel;
    return map;
  }

  factory PendingSyncItem.fromJson(Map<String, dynamic> json) {
    return PendingSyncItem(
      id: json['id'] as String? ?? '',
      type: SyncOpType.fromWire(json['type'] as String? ?? 'settings_update'),
      levelId: (json['levelId'] as num?)?.toInt(),
      difficulty: json['difficulty'] != null ? Difficulty.fromString(json['difficulty']) : null,
      score: (json['score'] as num?)?.toInt(),
      stars: (json['stars'] as num?)?.toInt(),
      moves: (json['moves'] as num?)?.toInt(),
      elapsedSeconds: (json['elapsedSeconds'] as num?)?.toInt(),
      completedAt: json['completedAt'] as String?,
      rewardCode: json['rewardCode'] as String?,
      rewardTitleFa: json['rewardTitleFa'] as String?,
      soundEnabled: json['soundEnabled'] as bool?,
      musicEnabled: json['musicEnabled'] as bool?,
      displayName: json['displayName'] as String?,
      lastPlayedLevel: (json['lastPlayedLevel'] as num?)?.toInt(),
      createdAt: json['createdAt'] as String? ?? DateTime.now().toUtc().toIso8601String(),
    );
  }
}

class LevelCompletionResult {
  const LevelCompletionResult({
    required this.stars,
    required this.score,
    this.newlyUnlockedLevelId,
  });

  final int stars;
  final int score;
  final int? newlyUnlockedLevelId;
}
