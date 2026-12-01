import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../features/khans/data/khans_data.dart';
import '../models/game_models.dart';
import '../scoring/scoring.dart';

class AppDatabase extends GeneratedDatabase {
  AppDatabase._(super.executor);

  static const _uuid = Uuid();

  static Future<AppDatabase> openDefault() async {
    final dir = await getApplicationDocumentsDirectory();
    final dbFile = File(p.join(dir.path, 'haft_khan_mobile.db'));
    final executor = NativeDatabase.createInBackground(dbFile);
    final db = AppDatabase._(executor);
    await db._ensureInitialized();
    return db;
  }

  factory AppDatabase.inMemory() {
    final executor = NativeDatabase.memory();
    return AppDatabase._(executor);
  }

  bool _initialized = false;

  @override
  int get schemaVersion => 1;

  @override
  Iterable<TableInfo<Table, dynamic>> get allTables => const [];

  Future<void> ensureInitialized() => _ensureInitialized();

  Future<void> _ensureInitialized() async {
    if (_initialized) return;

    await customStatement('PRAGMA journal_mode = WAL');
    await customStatement('PRAGMA foreign_keys = ON');

    await customStatement('''
      CREATE TABLE IF NOT EXISTS levels (
        id INTEGER PRIMARY KEY,
        slug TEXT NOT NULL UNIQUE,
        title_fa TEXT NOT NULL,
        biome_type TEXT NOT NULL,
        reward_code TEXT NOT NULL,
        reward_title_fa TEXT NOT NULL
      )
    ''');

    await customStatement('''
      CREATE TABLE IF NOT EXISTS players (
        id TEXT PRIMARY KEY,
        anonymous_token TEXT NOT NULL UNIQUE,
        display_name TEXT NOT NULL DEFAULT 'پهلوان کوچک',
        last_played_level INTEGER NOT NULL DEFAULT 1,
        total_stars INTEGER NOT NULL DEFAULT 0,
        total_points INTEGER NOT NULL DEFAULT 0,
        sound_enabled INTEGER NOT NULL DEFAULT 1,
        music_enabled INTEGER NOT NULL DEFAULT 1,
        sound_volume REAL NOT NULL DEFAULT 0.8,
        music_volume REAL NOT NULL DEFAULT 0.7,
        updated_at TEXT NOT NULL
      )
    ''');

    await customStatement('''
      CREATE TABLE IF NOT EXISTS player_level_progress (
        id TEXT PRIMARY KEY,
        player_id TEXT NOT NULL REFERENCES players(id) ON DELETE CASCADE,
        level_id INTEGER NOT NULL REFERENCES levels(id) ON DELETE CASCADE,
        status TEXT NOT NULL CHECK(status IN ('locked', 'unlocked', 'completed')),
        selected_difficulty TEXT NOT NULL DEFAULT 'easy' CHECK(selected_difficulty IN ('easy', 'medium', 'hard')),
        best_score INTEGER NOT NULL DEFAULT 0,
        best_stars INTEGER NOT NULL DEFAULT 0,
        best_moves INTEGER NOT NULL DEFAULT 0,
        completed_at TEXT,
        synced_at TEXT,
        difficulty_progress_json TEXT NOT NULL DEFAULT '{}',
        UNIQUE(player_id, level_id)
      )
    ''');

    await customStatement('''
      CREATE TABLE IF NOT EXISTS player_rewards (
        id TEXT PRIMARY KEY,
        player_id TEXT NOT NULL REFERENCES players(id) ON DELETE CASCADE,
        level_id INTEGER NOT NULL REFERENCES levels(id) ON DELETE CASCADE,
        reward_code TEXT NOT NULL,
        title_fa TEXT NOT NULL,
        earned_at TEXT NOT NULL,
        UNIQUE(player_id, reward_code)
      )
    ''');

    await customStatement('''
      CREATE TABLE IF NOT EXISTS pending_sync_ops (
        id TEXT PRIMARY KEY,
        payload_json TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_mobile_progress_player ON player_level_progress(player_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_mobile_rewards_player ON player_rewards(player_id)',
    );

    await transaction(() async {
      for (final khan in kKhans) {
        await customInsert(
          '''
          INSERT INTO levels (id, slug, title_fa, biome_type, reward_code, reward_title_fa)
          VALUES (?, ?, ?, ?, ?, ?)
          ON CONFLICT(id) DO UPDATE SET
            slug = excluded.slug,
            title_fa = excluded.title_fa,
            biome_type = excluded.biome_type,
            reward_code = excluded.reward_code,
            reward_title_fa = excluded.reward_title_fa
          ''',
          variables: [
            Variable.withInt(khan.id),
            Variable.withString(khan.slug),
            Variable.withString(khan.titleFa),
            Variable.withString(khan.biomeType.name),
            Variable.withString(khan.rewardCode),
            Variable.withString(khan.rewardTitleFa),
          ],
        );
      }
    });

    _initialized = true;
  }

  Future<GameSnapshot> loadOrCreateSnapshot() async {
    await _ensureInitialized();
    final rows = await customSelect(
      'SELECT * FROM players LIMIT 1',
    ).get();

    if (rows.isEmpty) {
      final token = _uuid.v4();
      final initial = createInitialSnapshot(token);
      await saveSnapshot(initial);
      return initial;
    }

    final pRow = rows.first;
    final playerId = pRow.read<String>('id');
    final token = pRow.read<String>('anonymous_token');

    final progressRows = await customSelect(
      'SELECT * FROM player_level_progress WHERE player_id = ? ORDER BY level_id ASC',
      variables: [Variable.withString(playerId)],
    ).get();

    final levels = <int, PlayerLevelProgress>{};
    for (final r in progressRows) {
      final levelId = r.read<int>('level_id');
      final diffJson = r.read<String>('difficulty_progress_json');
      final diffMap = <Difficulty, DifficultyProgressEntry>{};
      try {
        final decoded = jsonDecode(diffJson);
        if (decoded is Map) {
          for (final d in Difficulty.values) {
            final item = decoded[d.name];
            if (item is Map) {
              diffMap[d] = DifficultyProgressEntry.fromJson(
                Map<String, dynamic>.from(item),
              );
            }
          }
        }
      } catch (_) {
        // Recover cleanly from malformed difficulty JSON
      }

      levels[levelId] = PlayerLevelProgress(
        levelId: levelId,
        status: LevelStatus.fromString(r.read<String>('status')),
        selectedDifficulty: Difficulty.fromString(r.read<String>('selected_difficulty')),
        bestScore: r.read<int>('best_score'),
        bestStars: r.read<int>('best_stars'),
        bestMoves: r.read<int>('best_moves'),
        completedAt: r.readNullable<String>('completed_at'),
        syncedAt: r.readNullable<String>('synced_at'),
        difficultyProgress: diffMap,
      );
    }

    final rewardRows = await customSelect(
      'SELECT * FROM player_rewards WHERE player_id = ? ORDER BY level_id ASC',
      variables: [Variable.withString(playerId)],
    ).get();

    final rewards = rewardRows
        .map(
          (r) => PlayerReward(
            levelId: r.read<int>('level_id'),
            rewardCode: r.read<String>('reward_code'),
            titleFa: r.read<String>('title_fa'),
            earnedAt: r.read<String>('earned_at'),
          ),
        )
        .toList();

    final rawSnapshot = GameSnapshot(
      player: PlayerProfile(
        id: playerId,
        anonymousToken: token,
        displayName: pRow.read<String>('display_name'),
        lastPlayedLevel: pRow.read<int>('last_played_level'),
        totalStars: pRow.read<int>('total_stars'),
        totalPoints: pRow.read<int>('total_points'),
        soundEnabled: pRow.read<int>('sound_enabled') == 1,
        musicEnabled: pRow.read<int>('music_enabled') == 1,
        soundVolume: pRow.read<double>('sound_volume'),
        musicVolume: pRow.read<double>('music_volume'),
        updatedAt: pRow.read<String>('updated_at'),
      ),
      levelsProgress: levels,
      rewards: rewards,
    );

    return sanitizeSnapshot(rawSnapshot, token);
  }

  Future<void> saveSnapshot(GameSnapshot snapshot) async {
    await _ensureInitialized();
    final safe = sanitizeSnapshot(snapshot, snapshot.player.anonymousToken);
    final p = safe.player;

    await transaction(() async {
      await customInsert(
        '''
        INSERT INTO players (
          id, anonymous_token, display_name, last_played_level,
          total_stars, total_points, sound_enabled, music_enabled,
          sound_volume, music_volume, updated_at
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(anonymous_token) DO UPDATE SET
          display_name = excluded.display_name,
          last_played_level = excluded.last_played_level,
          total_stars = excluded.total_stars,
          total_points = excluded.total_points,
          sound_enabled = excluded.sound_enabled,
          music_enabled = excluded.music_enabled,
          sound_volume = excluded.sound_volume,
          music_volume = excluded.music_volume,
          updated_at = excluded.updated_at
        ''',
        variables: [
          Variable.withString(p.id),
          Variable.withString(p.anonymousToken),
          Variable.withString(p.displayName),
          Variable.withInt(p.lastPlayedLevel),
          Variable.withInt(p.totalStars),
          Variable.withInt(p.totalPoints),
          Variable.withInt(p.soundEnabled ? 1 : 0),
          Variable.withInt(p.musicEnabled ? 1 : 0),
          Variable.withReal(p.soundVolume),
          Variable.withReal(p.musicVolume),
          Variable.withString(p.updatedAt),
        ],
      );

      final actualPlayerRow = await customSelect(
        'SELECT id FROM players WHERE anonymous_token = ?',
        variables: [Variable.withString(p.anonymousToken)],
      ).getSingle();
      final playerId = actualPlayerRow.read<String>('id');

      for (final khan in kKhans) {
        final lvl = safe.levelsProgress[khan.id]!;
        final diffJson = jsonEncode(
          lvl.difficultyProgress.map((k, v) => MapEntry(k.name, v.toJson())),
        );
        await customInsert(
          '''
          INSERT INTO player_level_progress (
            id, player_id, level_id, status, selected_difficulty,
            best_score, best_stars, best_moves, completed_at, synced_at, difficulty_progress_json
          )
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
          ON CONFLICT(player_id, level_id) DO UPDATE SET
            status = excluded.status,
            selected_difficulty = excluded.selected_difficulty,
            best_score = excluded.best_score,
            best_stars = excluded.best_stars,
            best_moves = excluded.best_moves,
            completed_at = excluded.completed_at,
            synced_at = excluded.synced_at,
            difficulty_progress_json = excluded.difficulty_progress_json
          ''',
          variables: [
            Variable.withString(_uuid.v4()),
            Variable.withString(playerId),
            Variable.withInt(khan.id),
            Variable.withString(lvl.status.name),
            Variable.withString(lvl.selectedDifficulty.name),
            Variable.withInt(lvl.bestScore),
            Variable.withInt(lvl.bestStars),
            Variable.withInt(lvl.bestMoves),
            lvl.completedAt != null
                ? Variable.withString(lvl.completedAt!)
                : const Variable<String>(null),
            lvl.syncedAt != null
                ? Variable.withString(lvl.syncedAt!)
                : const Variable<String>(null),
            Variable.withString(diffJson),
          ],
        );
      }

      await customUpdate(
        'DELETE FROM player_rewards WHERE player_id = ?',
        variables: [Variable.withString(playerId)],
      );
      for (final r in safe.rewards) {
        await customInsert(
          '''
          INSERT OR IGNORE INTO player_rewards (id, player_id, level_id, reward_code, title_fa, earned_at)
          VALUES (?, ?, ?, ?, ?, ?)
          ''',
          variables: [
            Variable.withString(_uuid.v4()),
            Variable.withString(playerId),
            Variable.withInt(r.levelId),
            Variable.withString(r.rewardCode),
            Variable.withString(r.titleFa),
            Variable.withString(r.earnedAt),
          ],
        );
      }
    });
  }

  Future<void> updatePlayerFields(PlayerProfile player) async {
    await _ensureInitialized();
    await customUpdate(
      '''
      UPDATE players
      SET display_name = ?,
          last_played_level = ?,
          sound_enabled = ?,
          music_enabled = ?,
          sound_volume = ?,
          music_volume = ?,
          updated_at = ?
      WHERE anonymous_token = ?
      ''',
      variables: [
        Variable.withString(player.displayName),
        Variable.withInt(player.lastPlayedLevel),
        Variable.withInt(player.soundEnabled ? 1 : 0),
        Variable.withInt(player.musicEnabled ? 1 : 0),
        Variable.withReal(player.soundVolume),
        Variable.withReal(player.musicVolume),
        Variable.withString(player.updatedAt),
        Variable.withString(player.anonymousToken),
      ],
    );
  }

  Future<List<PendingSyncItem>> loadPendingSyncOps() async {
    await _ensureInitialized();
    final rows = await customSelect(
      'SELECT payload_json FROM pending_sync_ops ORDER BY created_at ASC',
    ).get();

    final items = <PendingSyncItem>[];
    for (final row in rows) {
      try {
        final decoded = jsonDecode(row.read<String>('payload_json'));
        if (decoded is Map) {
          items.add(PendingSyncItem.fromJson(Map<String, dynamic>.from(decoded)));
        }
      } catch (_) {
        // Ignore malformed queue rows gracefully
      }
    }
    return items;
  }

  Future<void> enqueuePendingSyncOp(PendingSyncItem item) async {
    await _ensureInitialized();
    await customInsert(
      '''
      INSERT OR REPLACE INTO pending_sync_ops (id, payload_json, created_at)
      VALUES (?, ?, ?)
      ''',
      variables: [
        Variable.withString(item.id),
        Variable.withString(jsonEncode(item.toJson())),
        Variable.withString(item.createdAt),
      ],
    );
  }

  Future<void> removePendingSyncOps(Set<String> ids) async {
    if (ids.isEmpty) return;
    await _ensureInitialized();
    await transaction(() async {
      for (final id in ids) {
        await customUpdate(
          'DELETE FROM pending_sync_ops WHERE id = ?',
          variables: [Variable.withString(id)],
        );
      }
    });
  }

  Future<void> clearPendingSyncOps() async {
    await _ensureInitialized();
    await customUpdate('DELETE FROM pending_sync_ops');
  }
}
