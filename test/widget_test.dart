import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_collection/games/binairo/binairo_engine.dart';
import 'package:puzzle_collection/games/breakout/breakout_engine.dart';
import 'package:puzzle_collection/games/fifteen/fifteen_engine.dart';
import 'package:puzzle_collection/games/hexlink/hexlink_engine.dart';
import 'package:puzzle_collection/games/loopover/loopover_engine.dart';
import 'package:puzzle_collection/games/minesweeper/minesweeper_engine.dart';
import 'package:puzzle_collection/games/net/net_engine.dart';
import 'package:puzzle_collection/games/nonogram/nonogram_engine.dart';
import 'package:puzzle_collection/games/numberlink/numberlink_engine.dart';
import 'package:puzzle_collection/games/polyomino/polyomino_engine.dart';
import 'package:puzzle_collection/games/samegame/samegame_engine.dart';
import 'package:puzzle_collection/games/schulte/schulte_engine.dart';
import 'package:puzzle_collection/games/slitherlink/slitherlink_engine.dart';
import 'package:puzzle_collection/games/snake/snake_engine.dart';
import 'package:puzzle_collection/games/sudoku/sudoku_engine.dart';
import 'package:puzzle_collection/games/tilelink/tilelink_engine.dart';
import 'package:puzzle_collection/games/untangle/untangle_engine.dart';
import 'package:puzzle_collection/games/watersort/watersort_engine.dart';
import 'package:puzzle_collection/main.dart';
import 'package:puzzle_collection/services/currency_service.dart';
import 'package:puzzle_collection/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.instance.init();
    await CurrencyService.instance.init();
  });

  test('CurrencyService persists small starter balance, awards, and spends',
      () async {
    expect(CurrencyService.instance.balance, 10);
    expect(CurrencyService.rewardForPuzzle(tier: 3, isNewBest: true), 4);

    await CurrencyService.instance.award(3);
    expect(CurrencyService.instance.balance, 13);

    expect(await CurrencyService.instance.spend(2), isTrue);
    expect(CurrencyService.instance.balance, 11);

    expect(await CurrencyService.instance.spend(50), isFalse);
    expect(CurrencyService.instance.balance, 11);
  });

  group('Core Logic & Arcade Engines', () {
    test('Minesweeper classic, brainburner, hell, and logical hints work', () {
      final classic = generateNoGuessBoardSync(
        config: MinesweeperConfig.beginner,
        safeR: 4,
        safeC: 4,
        seed: 42,
      );
      expect(classic.isNoGuessVerified, isTrue);
      final hint = findLogicalHint(classic);
      expect(hint, isNotNull);
      expect(hint!.hasConflict, isFalse);

      final brain = generateBrainburnerBoardSync(
        config: MinesweeperConfig.brainPortrait,
        seed: 99,
      );
      expect(brain.isNoGuessVerified, isTrue);
      expect(brain.mineCount, 48);

      final hell = generateHellBoardSync(
        config: MinesweeperConfig.hell6x6,
        seed: 77,
      );
      expect(hell.isNoGuessVerified, isTrue);
      expect(hell.rows, 6);
      expect(hell.cols, 6);
      expect(hell.mineCount, 14);
      final hellHint = findLogicalHint(hell);
      expect(hellHint, isNotNull);

      // Hitting a mine only reveals the exploded mine and allows 1-step undo
      final mineIdx = classic.mines.indexOf(true);
      expect(mineIdx, isNonNegative);
      classic.reveal(mineIdx ~/ classic.cols, mineIdx % classic.cols);
      expect(classic.status, MinesweeperStatus.lost);
      expect(classic.canUndoExplosion, isTrue);
      expect(classic.undoExplosion(), isTrue);
      expect(classic.status, MinesweeperStatus.playing);
      expect(classic.revealed[mineIdx], isFalse);
      expect(classic.explodedIndex, isNull);
    });

    test('Nonogram + Slitherlink + Untangle engines work cleanly', () {
      final nonoClassic = generateNonogramSync(NonogramConfig.size8, seed: 11);
      expect(nonoClassic.isLineSolvable, isTrue);
      final filled = nonoClassic.solution.where((v) => v).length;
      expect(filled / (nonoClassic.rows * nonoClassic.cols), inInclusiveRange(0.30, 0.75));

      final nonoEndgame =
          generateNonogramSync(NonogramConfig.endgame6x6, seed: 19);
      expect(nonoEndgame.rows, 6);
      final nonoState = NonogramGameState(nonoEndgame);
      final nonoHint = findNonogramHint(nonoState);
      expect(nonoHint, isNotNull);
      expect(nonoHint!.hasConflict, isFalse);

      final slither = generateSlitherlinkSync(SlitherlinkConfig.size5, seed: 7);
      expect(slither.clues.length, 25);

      final untangle = generateUntanglePuzzle(UntangleConfig.n10, seed: 13);
      expect(untangle.crossingCount, greaterThan(0));
    });

    test('Snake buffered turns prevent accidental 180-degree suicide', () {
      final cfg = SnakeConfig.presetsFor(SnakeVariant.walled).first;
      final snake = SnakeEngine(cfg, seed: 1);
      // Moving right: queueing left is ignored, queueing down then left is valid!
      snake.queueDirection(SnakeDir.left);
      expect(snake.step(), SnakeStepResult.moved);
      expect(snake.direction, SnakeDir.right);

      snake.queueDirection(SnakeDir.down);
      snake.queueDirection(SnakeDir.left);
      snake.step();
      expect(snake.direction, SnakeDir.down);
      snake.step();
      expect(snake.direction, SnakeDir.left);
    });

    test('SameGame previews then blasts connected group and undoes', () {
      final cfg = SameGameConfig.presetsFor(SameGameVariant.classic).first;
      final game = SameGameEngine(cfg, seed: 2);
      // Force (0,0) and (0,1) to share color 0
      game.grid[game.indexOf(0, 0)] = 0;
      game.grid[game.indexOf(0, 1)] = 0;
      expect(game.tapCell(0, 0), 0); // preview
      expect(game.selectedGroup.length, greaterThanOrEqualTo(2));
      final blasted = game.tapCell(0, 0); // blast
      expect(blasted, greaterThanOrEqualTo(2));
      expect(game.score, greaterThan(0));
      expect(game.undo(), isTrue);
      expect(game.score, 0);
    });

    test('TileLink finds <=2-bend link path across outer border and clears pair',
        () {
      final cfg = TileLinkConfig.presetsFor(TileLinkVariant.zen).first;
      final game = TileLinkEngine(cfg, seed: 3);
      // Force top-row edge pair (0,0) and (0,2) with same symbol -> linkable via top outer border!
      game.grid[game.indexOf(0, 0)] = 0;
      game.grid[game.indexOf(0, 2)] = 0;
      final path = game.findLinkPath(0, 0, 0, 2);
      expect(path, isNotNull);
      expect(game.tapCell(0, 0), isFalse);
      expect(game.tapCell(0, 2), isTrue);
      expect(game.grid[game.indexOf(0, 0)], -1);
      expect(game.grid[game.indexOf(0, 2)], -1);
    });

    test('Breakout loads micro-brick matrix', () {
      final micro = BreakoutEngine(
        BreakoutConfig.presetsFor(BreakoutVariant.micro).first,
        seed: 7,
      );
      expect(micro.bricks.length, greaterThan(250));
    });

    test('Net, WaterSort, and HexLink engines generate and play cleanly', () {
      final net = generateNetPuzzle(
        NetConfig.presetsFor(NetVariant.classic).first,
        seed: 5,
      );
      expect(net.poweredCount, greaterThanOrEqualTo(1));
      expect(net.rotateCell(0, 0), isTrue);

      final ws = generateWaterSortPuzzle(
        WaterSortConfig.presetsFor(WaterSortVariant.mystery).first,
        seed: 9,
      );
      expect(ws.tubes.length, 6);
      expect(ws.tapTube(0), 0); // selects tube 0
      expect(ws.tapTube(4), greaterThanOrEqualTo(1)); // pours into empty tube 4
      expect(ws.undo(), isTrue);

      final hex = HexLinkEngine(
        HexLinkConfig.presetsFor(HexLinkVariant.pairLink).first,
        seed: 12,
      );
      hex.grid[hex.indexOf(0, 0)] = 0;
      hex.grid[hex.indexOf(0, 2)] = 0;
      expect(hex.findHexPath(0, 0, 0, 2), isNotNull);
      expect(hex.tapCell(0, 0), 0);
      expect(hex.tapCell(0, 2), 2);
    });

    test('7 new basic games (Schulte, Fifteen, Loopover, Binairo, Sudoku, Numberlink, Polyomino) work cleanly', () {
      final schulte = SchulteGameState.generate(3, seed: 1);
      expect(schulte.numbers.length, 9);
      final idx1 = schulte.numbers.indexOf(1);
      expect(schulte.tapCell(idx1), isTrue);
      expect(schulte.nextExpected, 2);

      final fifteen = FifteenGameState.generate(3, seed: 2);
      expect(fifteen.isWon, isFalse);
      expect(fifteen.tiles.length, 9);

      final loopover = LoopoverGameState.generate(3, seed: 3);
      expect(loopover.isWon, isFalse);
      loopover.shiftRow(0, 1);
      expect(loopover.moves, 1);

      final binairo = generateBinairoSync(BinairoConfig.s6, seed: 4);
      expect(binairo.solution.length, 36);

      final sudoku = generateSudokuSync(SudokuConfig.easy, seed: 5);
      expect(sudoku.solution.length, 81);
      final sState = SudokuGameState(sudoku);
      expect(sState.isWon, isFalse);

      final nl = generateNumberlinkPuzzle(5, seed: 6);
      expect(nl.pairCount, greaterThanOrEqualTo(3));

      final poly = generatePolyominoPuzzle(PolyominoConfig.s4x4, seed: 7);
      expect(poly.pieces.length, greaterThanOrEqualTo(3));
    });
  });

  testWidgets('Home filters 8 clean games and opens Settings', (tester) async {
    await tester.pumpWidget(const PuzzleCollectionApp());
    expect(find.text('无猜扫雷'), findsOneWidget);
    expect(find.text('数织'), findsOneWidget);

    await tester.tap(find.text('消除益智'));
    await tester.pumpAndSettle();
    expect(find.text('同色消除'), findsOneWidget);
    expect(find.text('连连看'), findsOneWidget);

    await tester.tap(find.text('街机反应'));
    await tester.pumpAndSettle();
    expect(find.text('打砖块'), findsOneWidget);
    expect(find.text('贪吃蛇'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.text('设置'), findsOneWidget);
  });
}
