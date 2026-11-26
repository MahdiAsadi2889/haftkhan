import '../../core/models/game_models.dart';

const List<String> _persianDigits = [
  '۰',
  '۱',
  '۲',
  '۳',
  '۴',
  '۵',
  '۶',
  '۷',
  '۸',
  '۹',
];

String toPersianDigits(Object input) {
  final raw = input.toString();
  final buffer = StringBuffer();
  for (final codeUnit in raw.codeUnits) {
    if (codeUnit >= 48 && codeUnit <= 57) {
      buffer.write(_persianDigits[codeUnit - 48]);
    } else {
      buffer.writeCharCode(codeUnit);
    }
  }
  return buffer.toString();
}

String formatDurationPersian(int totalSeconds) {
  final safe = totalSeconds < 0 ? 0 : totalSeconds;
  final mins = safe ~/ 60;
  final secs = safe % 60;
  final mm = mins.toString().padLeft(2, '0');
  final ss = secs.toString().padLeft(2, '0');
  return toPersianDigits('$mm:$ss');
}

String getDifficultyLabelFa(Difficulty difficulty) {
  switch (difficulty) {
    case Difficulty.easy:
      return 'آسان (۳×۳)';
    case Difficulty.medium:
      return 'متوسط (۴×۴)';
    case Difficulty.hard:
      return 'سخت (۵×۵)';
  }
}

String getDifficultyGridBadgeFa(Difficulty difficulty) {
  switch (difficulty) {
    case Difficulty.easy:
      return '۳×۳';
    case Difficulty.medium:
      return '۴×۴';
    case Difficulty.hard:
      return '۵×۵';
  }
}

int getGridSize(Difficulty difficulty) {
  switch (difficulty) {
    case Difficulty.easy:
      return 3;
    case Difficulty.medium:
      return 4;
    case Difficulty.hard:
      return 5;
  }
}
