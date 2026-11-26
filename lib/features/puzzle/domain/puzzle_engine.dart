import 'dart:math' as math;

class TileSwapResult {
  const TileSwapResult({
    required this.nextTiles,
    required this.swapped,
    required this.snappedIndices,
    required this.solved,
  });

  final List<int> nextTiles;
  final bool swapped;
  final List<int> snappedIndices;
  final bool solved;
}

class HintPair {
  const HintPair(this.firstIndex, this.secondIndex);
  final int firstIndex;
  final int secondIndex;
}

bool isPuzzleSolved(List<int> tiles) {
  if (tiles.isEmpty) return false;
  for (var i = 0; i < tiles.length; i++) {
    if (tiles[i] != i) return false;
  }
  return true;
}

bool canSwapTiles(List<int> tiles, int indexA, int indexB) {
  if (indexA == indexB) return false;
  if (indexA < 0 || indexB < 0 || indexA >= tiles.length || indexB >= tiles.length) {
    return false;
  }
  // Locked home pieces cannot be moved
  if (tiles[indexA] == indexA || tiles[indexB] == indexB) return false;
  return true;
}

TileSwapResult applyTileSwap(List<int> tiles, int indexA, int indexB) {
  if (!canSwapTiles(tiles, indexA, indexB)) {
    return TileSwapResult(
      nextTiles: tiles,
      swapped: false,
      snappedIndices: const [],
      solved: isPuzzleSolved(tiles),
    );
  }

  final nextTiles = List<int>.from(tiles);
  final tmp = nextTiles[indexA];
  nextTiles[indexA] = nextTiles[indexB];
  nextTiles[indexB] = tmp;

  final snapped = <int>[];
  if (nextTiles[indexA] == indexA) snapped.add(indexA);
  if (nextTiles[indexB] == indexB) snapped.add(indexB);

  return TileSwapResult(
    nextTiles: nextTiles,
    swapped: true,
    snappedIndices: snapped,
    solved: isPuzzleSolved(nextTiles),
  );
}

HintPair? getSmartHintPair(List<int> tiles) {
  for (var i = 0; i < tiles.length; i++) {
    if (tiles[i] != i) {
      return HintPair(i, tiles[i]);
    }
  }
  return null;
}

List<int> createShuffledBoard(int gridSize, {math.Random? random}) {
  final rng = random ?? math.Random();
  final safeGrid = gridSize < 2 ? 2 : gridSize;
  final total = safeGrid * safeGrid;
  final maxPreSolved = (total * 0.25).floor();
  final arr = List<int>.generate(total, (i) => i);

  for (var attempt = 0; attempt < 25; attempt++) {
    for (var i = arr.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final tmp = arr[i];
      arr[i] = arr[j];
      arr[j] = tmp;
    }

    var alreadyCorrect = 0;
    for (var i = 0; i < total; i++) {
      if (arr[i] == i) alreadyCorrect++;
    }
    if (alreadyCorrect <= maxPreSolved && !isPuzzleSolved(arr)) {
      return List<int>.from(arr);
    }
  }

  // Deterministic cyclic derangement fallback (0 pre-solved)
  final deranged = List<int>.generate(total, (i) => (i + 1) % total);
  for (var i = deranged.length - 1; i > 0; i--) {
    final j = rng.nextInt(i);
    if (deranged[i] != j && deranged[j] != i) {
      final tmp = deranged[i];
      deranged[i] = deranged[j];
      deranged[j] = tmp;
    }
  }
  return deranged;
}
