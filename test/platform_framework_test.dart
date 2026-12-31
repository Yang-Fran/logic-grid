import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:puzzle_collection/services/rating_service.dart';
import 'package:puzzle_collection/widgets/rating_widgets.dart';
import 'package:puzzle_collection/widgets/timeline_dock.dart';
import 'package:puzzle_collection/widgets/timeline_history.dart';

void main() {
  group('RatingService & thin achievements', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await RatingService.instance.init();
    });

    test('starts unrated at 1000 and climbs on clean wins with achievements',
        () async {
      final initial = RatingService.instance.getRating('nonogram');
      expect(initial.hasPlayed, isFalse);
      expect(initial.rating, RatingService.initialRating);
      expect(initial.achievement, RatingAchievement.none);

      // Win several hard puzzles to cross 1200 bronze threshold
      RatingUpdateResult? last;
      for (var i = 0; i < 6; i++) {
        last = await RatingService.instance.recordResult(
          gameId: 'nonogram',
          puzzleRating: 1450,
          won: true,
        );
        expect(last.delta, greaterThan(0));
      }
      expect(last!.current.rating, greaterThanOrEqualTo(1200));
      expect(last.current.achievement, RatingAchievement.bronzeTrophy);
      expect(last.current.rankedGames, 6);
      expect(last.current.wins, 6);

      // Clean win on easy puzzle never loses rating
      final easyWin = await RatingService.instance.recordResult(
        gameId: 'nonogram',
        puzzleRating: 700,
        won: true,
        hintsUsed: 0,
      );
      expect(easyWin.delta, greaterThanOrEqualTo(1));

      // Hint usage discounts gain compared to clean win
      final cleanA = await RatingService.instance.recordResult(
        gameId: 'net_a',
        puzzleRating: 1200,
        won: true,
        hintsUsed: 0,
      );
      final hintedB = await RatingService.instance.recordResult(
        gameId: 'net_b',
        puzzleRating: 1200,
        won: true,
        hintsUsed: 3,
      );
      expect(cleanA.delta, greaterThan(hintedB.delta));
    });

    test('resetGame clears only that game rating and trophy/crown', () async {
      for (var i = 0; i < 6; i++) {
        await RatingService.instance.recordResult(
          gameId: 'slitherlink',
          puzzleRating: 1500,
          won: true,
        );
      }
      await RatingService.instance.recordResult(
        gameId: 'sudoku',
        puzzleRating: 1200,
        won: true,
      );

      await RatingService.instance.resetGame('slitherlink');

      final resetSlither = RatingService.instance.getRating('slitherlink');
      expect(resetSlither.hasPlayed, isFalse);
      expect(resetSlither.rating, RatingService.initialRating);
      expect(resetSlither.achievement, RatingAchievement.none);

      // Other games remain intact
      final sudoku = RatingService.instance.getRating('sudoku');
      expect(sudoku.hasPlayed, isTrue);
      expect(sudoku.rating, greaterThan(RatingService.initialRating));
    });
  });

  group('TimelineHistory DFS checkpoints', () {
    test('supports undo, redo, nested checkpoints, and revert', () {
      final h = TimelineHistory<int>(0);
      expect(h.canUndo, isFalse);
      expect(h.canRedo, isFalse);
      expect(h.canRevertToCheckpoint, isFalse);

      h.push(1);
      h.push(2);
      expect(h.toggleCheckpoint(), isTrue); // mark at index 2 (value 2)
      expect(h.isCurrentMarked, isTrue);
      expect(h.checkpointCount, 1);

      h.push(3);
      h.push(4);
      expect(h.toggleCheckpoint(), isTrue); // nested mark at index 4 (value 4)
      h.push(5);
      h.push(6);
      expect(h.checkpointCount, 2);
      expect(h.canRevertToCheckpoint, isTrue);

      // Jump back to nested checkpoint (4)
      expect(h.revertToCheckpoint(), 4);
      expect(h.current, 4);
      expect(h.canRedo, isTrue); // redo tail preserved

      // Jump back again to outer checkpoint (2)
      expect(h.revertToCheckpoint(), 2);
      expect(h.current, 2);
      expect(h.canRevertToCheckpoint, isFalse);

      // Branching from 2 prunes invalidated future checkpoint (4)
      h.push(20);
      expect(h.checkpointCount, 1);
      expect(h.checkpointIndices, [2]);
      expect(h.canRedo, isFalse);
      expect(h.revertToCheckpoint(), 2);
    });

    test('shifts checkpoints cleanly when maxLength trims oldest states', () {
      final h = TimelineHistory<int>(0, maxLength: 4);
      h.push(1);
      h.push(2);
      h.toggleCheckpoint(); // at index 2 (value 2)
      h.push(3);
      h.push(4); // trims 0; state 2 moves to index 1
      expect(h.length, 4);
      expect(h.checkpointIndices, [1]);
      expect(h.revertToCheckpoint(), 2);
    });
  });

  group('Framework widgets smoke test', () {
    testWidgets('HubRatingSummaryBar and TimelineDock render cleanly',
        (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await RatingService.instance.init();

      var undoTapped = false;
      var markTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: const Padding(
              padding: EdgeInsets.all(16),
              child: HubRatingSummaryBar(
                gameId: 'nonogram',
                gameTitle: '数织',
                totalGames: 12,
              ),
            ),
            bottomNavigationBar: TimelineDock(
              canUndo: true,
              canRedo: false,
              isCurrentMarked: false,
              checkpointCount: 0,
              canRevertToCheckpoint: false,
              onUndo: () => undoTapped = true,
              onRedo: () {},
              onToggleCheckpoint: () => markTapped = true,
              onRevertToCheckpoint: () {},
            ),
          ),
        ),
      );

      expect(find.text('累计对局'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('未定级'), findsOneWidget);
      expect(find.text('撤销'), findsOneWidget);
      expect(find.text('打点'), findsOneWidget);

      await tester.tap(find.text('撤销'));
      await tester.tap(find.text('打点'));
      expect(undoTapped, isTrue);
      expect(markTapped, isTrue);
    });
  });
}
