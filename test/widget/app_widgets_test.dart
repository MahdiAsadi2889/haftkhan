import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haft_khan/core/audio/sound_engine.dart';
import 'package:haft_khan/core/database/app_database.dart';
import 'package:haft_khan/core/models/game_models.dart';
import 'package:haft_khan/core/sync/game_notifier.dart';
import 'package:haft_khan/core/sync/sync_client.dart';
import 'package:haft_khan/features/khans/data/khans_data.dart';
import 'package:haft_khan/features/modals/presentation/story_card_dialog.dart';
import 'package:haft_khan/features/puzzle/presentation/puzzle_screen.dart';
import 'package:haft_khan/main.dart';

class _NoopSyncClient implements SyncClient {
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
  testWidgets('MainMenu renders Persian title, start CTA, and navigates to Settings & Progress',
      (tester) async {
    final db = AppDatabase.inMemory();
    final sound = SoundEngine(enablePlayers: false);
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          syncClientProvider.overrideWithValue(_NoopSyncClient()),
          soundEngineProvider.overrideWithValue(sound),
        ],
        child: const HaftKhanApp(
          forceFallbackMap: true,
          listenConnectivity: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('هفت‌خوان: افسانه‌های ایران'), findsOneWidget);
    expect(find.text('شروع بازی'), findsOneWidget);
    expect(find.text('پیشرفت من'), findsAtLeastNWidgets(1));
    expect(find.text('تنظیمات و صدا'), findsOneWidget);

    // Open Progress Modal
    await tester.tap(find.text('پیشرفت من').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('کارنامه پهلوانی'), findsOneWidget);
    await tester.tap(find.byTooltip('بستن'));
    await tester.pumpAndSettle();

    // Open Settings Modal
    await tester.tap(find.text('تنظیمات و صدا'));
    await tester.pumpAndSettle();
    expect(find.text('تنظیمات بازی'), findsOneWidget);
    expect(find.textContaining('محیط امن کودک'), findsOneWidget);
    await tester.tap(find.byTooltip('بستن'));
    await tester.pumpAndSettle();
  });

  testWidgets('StoryCardDialog shows both child story and distinct Shahnameh note plus difficulty selection',
      (tester) async {
    final sound = SoundEngine(enablePlayers: false);
    Difficulty picked = Difficulty.easy;
    var continued = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: StoryCardDialog(
            khan: kKhans.first,
            selectedDifficulty: Difficulty.easy,
            soundEngine: sound,
            onChangeDifficulty: (d) => picked = d,
            onContinue: () => continued = true,
            onDismiss: () {},
          ),
        ),
      ),
    );

    expect(find.text(kKhans.first.childStoryFa), findsOneWidget);
    expect(find.text(kKhans.first.shahnamehNoteFa), findsOneWidget);
    expect(find.text('آسان (۳×۳)'), findsOneWidget);
    expect(find.text('متوسط (۴×۴)'), findsOneWidget);
    expect(find.text('سخت (۵×۵)'), findsOneWidget);

    await tester.ensureVisible(find.text('سخت (۵×۵)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('سخت (۵×۵)'));
    await tester.pumpAndSettle();
    expect(picked, Difficulty.hard);

    await tester.ensureVisible(find.text('ادامه و شروع پازل'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ادامه و شروع پازل'));
    await tester.pumpAndSettle();
    expect(continued, isTrue);
  });

  testWidgets('PuzzleScreen completes puzzle via tap-to-swap and fires onComplete callback',
      (tester) async {
    final sound = SoundEngine(enablePlayers: false);
    int? completedMoves;

    // 3x3 board one swap away from solved: slot 1 has tile 2, slot 2 has tile 1
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: PuzzleScreen(
            khan: kKhans.first,
            difficulty: Difficulty.easy,
            soundEnabled: true,
            soundEngine: sound,
            initialTilesOverride: const [0, 2, 1, 3, 4, 5, 6, 7, 8],
            onToggleSound: () {},
            onChangeDifficulty: (_) {},
            onOpenStory: () {},
            onBackToMap: () {},
            onComplete: (moves, _) => completedMoves = moves,
          ),
        ),
      ),
    );

    expect(find.textContaining('۷ از ۹'), findsOneWidget);

    await tester.ensureVisible(find.bySemanticsLabel('قطعه ۲'));
    await tester.tap(find.bySemanticsLabel('قطعه ۲'));
    await tester.pump();
    await tester.ensureVisible(find.bySemanticsLabel('قطعه ۳'));
    await tester.tap(find.bySemanticsLabel('قطعه ۳'));
    await tester.pump(const Duration(milliseconds: 450));

    expect(completedMoves, 1);
  });
}
