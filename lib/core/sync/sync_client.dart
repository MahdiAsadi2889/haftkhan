import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/game_models.dart';

abstract class SyncClient {
  Future<GameSnapshot?> initPlayer(String anonymousToken, {String? displayName});
  Future<GameSnapshot?> syncProgress(String anonymousToken, List<PendingSyncItem> items);
  Future<GameSnapshot?> resetPlayer(String anonymousToken);
}

/// Primary sync client compatible with the existing Express + SQLite backend (/api/*)
/// and optional Supabase PostgreSQL RPC fallback when configured via --dart-define.
class HaftKhanSyncClient implements SyncClient {
  HaftKhanSyncClient({
    String? apiBaseUrl,
    http.Client? httpClient,
    bool enableSupabase = false,
  })  : _apiBaseUrl = (apiBaseUrl ??
                const String.fromEnvironment(
                  'API_BASE_URL',
                  defaultValue: 'https://ais-pre-d2yvjazp56utwwlpgfz3lx-563797378561.us-west1.run.app',
                ))
            .replaceAll(RegExp(r'/+$'), ''),
        _http = httpClient ?? http.Client(),
        _enableSupabase = enableSupabase;

  final String _apiBaseUrl;
  final http.Client _http;
  final bool _enableSupabase;

  @override
  Future<GameSnapshot?> initPlayer(String anonymousToken, {String? displayName}) async {
    if (_apiBaseUrl.isNotEmpty) {
      final uri = Uri.parse('$_apiBaseUrl/api/player/init');
      final res = await _http
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'anonymousToken': anonymousToken,
              if (displayName != null) 'displayName': displayName,
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return GameSnapshot.fromJson(
          Map<String, dynamic>.from(jsonDecode(res.body) as Map),
        );
      }
      throw Exception('Server init failed: ${res.statusCode}');
    }
    return null;
  }

  @override
  Future<GameSnapshot?> syncProgress(
    String anonymousToken,
    List<PendingSyncItem> items,
  ) async {
    if (_apiBaseUrl.isNotEmpty) {
      final uri = Uri.parse('$_apiBaseUrl/api/progress/sync');
      final res = await _http
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'anonymousToken': anonymousToken,
              'items': items.map((e) => e.toJson()).toList(),
            }),
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return GameSnapshot.fromJson(
          Map<String, dynamic>.from(jsonDecode(res.body) as Map),
        );
      }
      throw Exception('Server sync failed: ${res.statusCode}');
    }

    if (_enableSupabase) {
      final client = Supabase.instance.client;
      for (final item in items) {
        if (item.type == SyncOpType.levelCompletion && item.levelId != null) {
          await client.rpc(
            'sync_khan_completion',
            params: {
              'p_level_id': item.levelId,
              'p_difficulty': (item.difficulty ?? Difficulty.easy).name,
              'p_score': item.score ?? 100,
              'p_stars': item.stars ?? 1,
              'p_moves': item.moves ?? 1,
              'p_completed_at': item.completedAt ?? DateTime.now().toUtc().toIso8601String(),
            },
          );
        }
      }
    }
    return null;
  }

  @override
  Future<GameSnapshot?> resetPlayer(String anonymousToken) async {
    if (_apiBaseUrl.isNotEmpty) {
      final uri = Uri.parse('$_apiBaseUrl/api/player/reset');
      final res = await _http
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'anonymousToken': anonymousToken}),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return GameSnapshot.fromJson(
          Map<String, dynamic>.from(jsonDecode(res.body) as Map),
        );
      }
      throw Exception('Server reset failed: ${res.statusCode}');
    }
    return null;
  }
}
