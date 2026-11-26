import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:haft_khan/features/puzzle/domain/puzzle_engine.dart';

void main() {
  group('PuzzleEngine', () {
    for (final grid in [3, 4, 5]) {
      test('createShuffledBoard(${grid}x$grid) produces valid non-solved permutation <= 25% pre-solved', () {
        final rng = math.Random(42 + grid);
        final total = grid * grid;
        final maxPreSolved = (total * 0.25).floor();

        for (var i = 0; i < 25; i++) {
          final board = createShuffledBoard(grid, random: rng);
          expect(board.length, total);
          expect(isPuzzleSolved(board), isFalse);

          final sorted = List<int>.from(board)..sort();
          expect(sorted, List<int>.generate(total, (idx) => idx));

          var preSolved = 0;
          for (var j = 0; j < total; j++) {
            if (board[j] == j) preSolved++;
          }
          expect(preSolved, lessThanOrEqualTo(maxPreSolved));
        }
      });
    }

    test('prevents moving pieces already locked in their home position', () {
      // Index 0 is locked in place (tile 0 == slot 0)
      const tiles = [0, 2, 1, 3];
      expect(canSwapTiles(tiles, 0, 1), isFalse);
      expect(canSwapTiles(tiles, 1, 0), isFalse);
      expect(canSwapTiles(tiles, 1, 2), isTrue);

      final lockedAttempt = applyTileSwap(tiles, 0, 1);
      expect(lockedAttempt.swapped, isFalse);
      expect(lockedAttempt.nextTiles, tiles);
    });

    test('detects single and double home-slot snaps without false win trigger', () {
      // Only indices 1 and 2 are swapped -> swapping them solves puzzle and snaps both
      const almostSolved = [0, 2, 1, 3, 4, 5, 6, 7, 8];
      final res = applyTileSwap(almostSolved, 1, 2);
      expect(res.swapped, isTrue);
      expect(res.snappedIndices, containsAll([1, 2]));
      expect(res.solved, isTrue);

      // Partial solve: indices 1 & 2 snap, but 3 & 4 remain swapped -> not solved yet
      const multiUnsolved = [0, 2, 1, 4, 3, 5, 6, 7, 8];
      final partial = applyTileSwap(multiUnsolved, 1, 2);
      expect(partial.swapped, isTrue);
      expect(partial.snappedIndices, containsAll([1, 2]));
      expect(partial.solved, isFalse);
    });

    test('getSmartHintPair solves any 3x3, 4x4, and 5x5 board monotonically', () {
      final rng = math.Random(1234);
      for (final grid in [3, 4, 5]) {
        var tiles = createShuffledBoard(grid, random: rng);
        var safety = 0;
        while (!isPuzzleSolved(tiles) && safety < grid * grid * 2) {
          final pair = getSmartHintPair(tiles);
          expect(pair, isNotNull);
          final next = applyTileSwap(tiles, pair!.firstIndex, pair.secondIndex);
          expect(next.swapped, isTrue);
          tiles = next.nextTiles;
          safety++;
        }
        expect(isPuzzleSolved(tiles), isTrue);
      }
    });
  });
}
