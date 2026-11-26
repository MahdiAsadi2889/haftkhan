import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:haft_khan/app/l10n/persian_utils.dart';
import 'package:haft_khan/core/models/game_models.dart';
import 'package:haft_khan/features/khans/data/khans_data.dart';

void main() {
  group('Persian utilities', () {
    test('converts ASCII digits to Persian numerals cleanly', () {
      expect(toPersianDigits(0), '۰');
      expect(toPersianDigits(1234567890), '۱۲۳۴۵۶۷۸۹۰');
      expect(toPersianDigits('خان 7 از 7'), 'خان ۷ از ۷');
    });

    test('formats durations as MM:SS in Persian digits', () {
      expect(formatDurationPersian(0), '۰۰:۰۰');
      expect(formatDurationPersian(65), '۰۱:۰۵');
      expect(formatDurationPersian(-10), '۰۰:۰۰');
    });

    test('maps difficulties to grid sizes and Persian labels', () {
      expect(getGridSize(Difficulty.easy), 3);
      expect(getGridSize(Difficulty.medium), 4);
      expect(getGridSize(Difficulty.hard), 5);
      expect(getDifficultyGridBadgeFa(Difficulty.easy), '۳×۳');
      expect(getDifficultyGridBadgeFa(Difficulty.medium), '۴×۴');
      expect(getDifficultyGridBadgeFa(Difficulty.hard), '۵×۵');
      expect(getDifficultyLabelFa(Difficulty.hard), 'سخت (۵×۵)');
    });
  });

  group('Khans educational dataset', () {
    test('defines all 7 sequential Khans with distinct stories and rewards', () {
      expect(kKhans.length, 7);
      final ids = kKhans.map((k) => k.id).toList();
      expect(ids, [1, 2, 3, 4, 5, 6, 7]);

      final rewardCodes = kKhans.map((k) => k.rewardCode).toSet();
      expect(rewardCodes.length, 7);

      for (final khan in kKhans) {
        expect(khan.titleFa.trim(), isNotEmpty);
        expect(khan.childStoryFa.trim(), isNotEmpty);
        expect(khan.shahnamehNoteFa.trim(), isNotEmpty);
        expect(khan.childStoryFa, isNot(equals(khan.shahnamehNoteFa)));
        expect(File(khan.assetImagePath).existsSync(), isTrue);
      }
    });
  });
}
