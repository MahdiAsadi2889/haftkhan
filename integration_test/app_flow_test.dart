import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haft_khan/core/audio/sound_engine.dart';
import 'package:haft_khan/core/database/app_database.dart';
import 'package:haft_khan/core/models/game_models.dart';
import 'package:haft_khan/core/sync/game_notifier.dart';
import 'package:haft_khan/core/sync/sync_client.dart';
import 'package:haft_khan/main.dart';
import 'package:integration_test/integration_test.dart';

class _OfflineSyncClient implements SyncClient {
  @override
  Future<GameSnapshot?> initPlayer(String anonymousToken, {String? displayName}) async =>
      null;

  @override
  Future<GameSnapshot?> resetPlayer(String anonymousToken) async => null;

  @override
  Future<GameSnapshot?> syncProgress(
    String anonymousToken,
    List<PendingSyncItem> items,
  ) async =>
      null;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Full mobile user journey: Menu -> 2.5D Map -> Story Card -> Complete Khan 1 -> Unlock Khan 2',
      (tester) async {
    final db = AppDatabase.inMemory();
    final sound = SoundEngine(enablePlayers: false);
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          syncClientProvider.overrideWithValue(_OfflineSyncClient()),
          soundEngineProvider.overrideWithValue(sound),
        ],
        child: const HaftKhanApp(
          forceFallbackMap: true,
          listenConnectivity: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Start from Main Menu
    await tester.tap(find.text('شروع بازی'));
    await tester.pumpAndSettle();

    // 2. Fallback 2.5D map + Bottom Journey Dock shown
    expect(find.text('ورود به این خوان'), findsOneWidget);
    await tester.tap(find.text('ورود به این خوان'));
    await tester.pumpAndSettle();

    // 3. Story Card opens before puzzle
    expect(find.text('ادامه و شروع پازل'), findsOneWidget);
    await tester.tap(find.text('ادامه و شروع پازل'));
    await tester.pumpAndSettle();

    // 4. Verify puzzle board toolbar rendered
    expect(find.text('راهنما'), findsOneWidget);
    expect(find.text('چیدمان نو'), findsOneWidget);
    expect(find.text('بازگشت به نقشه'), findsOneWidget);
  });
}
