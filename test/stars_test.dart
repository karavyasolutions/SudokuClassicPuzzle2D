import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku_game/data/models.dart';
import 'package:sudoku_game/engine/generator.dart';

void main() {
  const min = 60 * 1000;
  int st(Difficulty d, int minutes, int mistakes) =>
      StarRules.stars(level: d, ms: minutes * min, mistakes: mistakes);

  test('mistakes: 0-5 = 3 stars, 6-10 = 2 stars, 11+ = 1 star (fast solve)', () {
    for (final m in [0, 3, 5]) {
      expect(st(Difficulty.easy, 1, m), 3);
    }
    for (final m in [6, 8, 10]) {
      expect(st(Difficulty.easy, 1, m), 2);
    }
    for (final m in [11, 20]) {
      expect(st(Difficulty.easy, 1, m), 1);
    }
  });

  test('time limits per level (no mistakes)', () {
    expect(st(Difficulty.beginner, 5, 0), 3);
    expect(StarRules.stars(level: Difficulty.beginner, ms: 5 * min + 1000, mistakes: 0), 2);
    expect(st(Difficulty.beginner, 10, 0), 2);
    expect(st(Difficulty.beginner, 11, 0), 1);
    expect(st(Difficulty.medium, 12, 0), 3);
    expect(st(Difficulty.medium, 20, 0), 2);
    expect(st(Difficulty.expert, 25, 0), 3);
    expect(st(Difficulty.expert, 41, 0), 1);
  });

  test('the lower of time and mistakes wins', () {
    expect(st(Difficulty.easy, 20, 0), 1); // slow
    expect(st(Difficulty.easy, 1, 12), 1); // many mistakes
    expect(st(Difficulty.easy, 10, 2), 2); // 2-star time
    expect(st(Difficulty.easy, 4, 7), 2); // 2-star mistakes
  });

  test('each rating explains how to do better', () {
    String r(int minutes, int m) => StarRules.reason(level: Difficulty.easy, ms: minutes * min, mistakes: m);
    expect(r(4, 0), contains('Perfect'));
    expect(r(10, 0), allOf(contains('3 stars'), contains('08:00')));
    expect(r(4, 7), allOf(contains('3 stars'), contains('at most 5 mistakes')));
    expect(r(30, 15), allOf(contains('2 stars'), contains('15:00'), contains('at most 10 mistakes')));
  });
}
