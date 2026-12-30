import 'package:flutter/material.dart';
import '../services/storage_service.dart';

enum AppAccent {
  indigo('墨蓝', Color(0xFF1D4ED8), Color(0xFF60A5FA)),
  forest('松绿', Color(0xFF15803D), Color(0xFF4ADE80)),
  amber('琥珀', Color(0xFFD97706), Color(0xFFFBBF24)),
  crimson('绯红', Color(0xFFDC2626), Color(0xFFF87171));

  const AppAccent(this.label, this.lightSeed, this.darkSeed);

  final String label;
  final Color lightSeed;
  final Color darkSeed;
}

class ThemeController extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.light;
  AppAccent _accent = AppAccent.indigo;

  ThemeMode get themeMode => _themeMode;
  AppAccent get accent => _accent;

  bool get isDark => _themeMode == ThemeMode.dark;

  void loadFromStorage() {
    _themeMode = StorageService.instance.loadThemeMode();
    _accent = StorageService.instance.loadAccent();
    notifyListeners();
  }

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    StorageService.instance.saveThemeMode(mode);
    notifyListeners();
  }

  void toggleDarkMode() {
    setThemeMode(
      _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
    );
  }

  void setAccent(AppAccent accent) {
    if (_accent == accent) return;
    _accent = accent;
    StorageService.instance.saveAccent(accent);
    notifyListeners();
  }

  ThemeData buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final primary = isDark ? _accent.darkSeed : _accent.lightSeed;

    final colorScheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
      primary: primary,
    ).copyWith(
      surface: isDark ? const Color(0xFF0D0F12) : const Color(0xFFF4F3EE),
      surfaceContainerLowest:
          isDark ? const Color(0xFF13161B) : const Color(0xFFFFFFFF),
      surfaceContainerLow:
          isDark ? const Color(0xFF181C22) : const Color(0xFFEEECE6),
      surfaceContainer:
          isDark ? const Color(0xFF1E232B) : const Color(0xFFE5E3DC),
      surfaceContainerHigh:
          isDark ? const Color(0xFF262C36) : const Color(0xFFDAD7CE),
      outlineVariant:
          isDark ? const Color(0xFF2D333F) : const Color(0xFFC9C6BC),
      onSurface: isDark ? const Color(0xFFECEFF4) : const Color(0xFF141619),
      onSurfaceVariant:
          isDark ? const Color(0xFF8E96A4) : const Color(0xFF5C6068),
    );

    final boardColors = isDark
        ? BoardColors(
            boardBackground: const Color(0xFF0F1216),
            cellHidden: const Color(0xFF252A34),
            cellHiddenBorder: const Color(0xFF394150),
            cellRevealed: const Color(0xFF14181F),
            cellRevealedBorder: const Color(0xFF222833),
            cellFilled: primary,
            cellCross: const Color(0xFF6B7486),
            gridMinor: const Color(0xFF272D38),
            gridMajor: const Color(0xFF6C7689),
            highlight: primary.withValues(alpha: 0.16),
            clueBg: const Color(0xFF13161B),
            clueText: const Color(0xFFECEFF4),
            clueDoneText: const Color(0xFF4C5463),
            flagColor: const Color(0xFFFF5A5F),
            mineColor: const Color(0xFFEF4444),
            dangerBg: const Color(0xFF451A1C),
          )
        : BoardColors(
            boardBackground: const Color(0xFFE9E7E0),
            cellHidden: const Color(0xFFD5D2C9),
            cellHiddenBorder: const Color(0xFFAFACA2),
            cellRevealed: const Color(0xFFFCFBF8),
            cellRevealedBorder: const Color(0xFFE1DFD7),
            cellFilled: primary,
            cellCross: const Color(0xFF858992),
            gridMinor: const Color(0xFFD5D2C9),
            gridMajor: const Color(0xFF2A2E35),
            highlight: primary.withValues(alpha: 0.12),
            clueBg: const Color(0xFFF3F1EB),
            clueText: const Color(0xFF141619),
            clueDoneText: const Color(0xFFB3B1A8),
            flagColor: const Color(0xFFDC2626),
            mineColor: const Color(0xFFDC2626),
            dangerBg: const Color(0xFFFEE2E2),
          );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      dividerColor: colorScheme.outlineVariant,
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: colorScheme.onSurface,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLowest,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4),
          side: BorderSide(color: colorScheme.outlineVariant, width: 1),
        ),
      ),
      extensions: [boardColors],
    );
  }
}

class BoardColors extends ThemeExtension<BoardColors> {
  const BoardColors({
    required this.boardBackground,
    required this.cellHidden,
    required this.cellHiddenBorder,
    required this.cellRevealed,
    required this.cellRevealedBorder,
    required this.cellFilled,
    required this.cellCross,
    required this.gridMinor,
    required this.gridMajor,
    required this.highlight,
    required this.clueBg,
    required this.clueText,
    required this.clueDoneText,
    required this.flagColor,
    required this.mineColor,
    required this.dangerBg,
  });

  final Color boardBackground;
  final Color cellHidden;
  final Color cellHiddenBorder;
  final Color cellRevealed;
  final Color cellRevealedBorder;
  final Color cellFilled;
  final Color cellCross;
  final Color gridMinor;
  final Color gridMajor;
  final Color highlight;
  final Color clueBg;
  final Color clueText;
  final Color clueDoneText;
  final Color flagColor;
  final Color mineColor;
  final Color dangerBg;

  static BoardColors of(BuildContext context) {
    return Theme.of(context).extension<BoardColors>()!;
  }

  @override
  BoardColors copyWith({
    Color? boardBackground,
    Color? cellHidden,
    Color? cellHiddenBorder,
    Color? cellRevealed,
    Color? cellRevealedBorder,
    Color? cellFilled,
    Color? cellCross,
    Color? gridMinor,
    Color? gridMajor,
    Color? highlight,
    Color? clueBg,
    Color? clueText,
    Color? clueDoneText,
    Color? flagColor,
    Color? mineColor,
    Color? dangerBg,
  }) {
    return BoardColors(
      boardBackground: boardBackground ?? this.boardBackground,
      cellHidden: cellHidden ?? this.cellHidden,
      cellHiddenBorder: cellHiddenBorder ?? this.cellHiddenBorder,
      cellRevealed: cellRevealed ?? this.cellRevealed,
      cellRevealedBorder: cellRevealedBorder ?? this.cellRevealedBorder,
      cellFilled: cellFilled ?? this.cellFilled,
      cellCross: cellCross ?? this.cellCross,
      gridMinor: gridMinor ?? this.gridMinor,
      gridMajor: gridMajor ?? this.gridMajor,
      highlight: highlight ?? this.highlight,
      clueBg: clueBg ?? this.clueBg,
      clueText: clueText ?? this.clueText,
      clueDoneText: clueDoneText ?? this.clueDoneText,
      flagColor: flagColor ?? this.flagColor,
      mineColor: mineColor ?? this.mineColor,
      dangerBg: dangerBg ?? this.dangerBg,
    );
  }

  @override
  BoardColors lerp(ThemeExtension<BoardColors>? other, double t) {
    if (other is! BoardColors) return this;
    return BoardColors(
      boardBackground: Color.lerp(boardBackground, other.boardBackground, t)!,
      cellHidden: Color.lerp(cellHidden, other.cellHidden, t)!,
      cellHiddenBorder: Color.lerp(cellHiddenBorder, other.cellHiddenBorder, t)!,
      cellRevealed: Color.lerp(cellRevealed, other.cellRevealed, t)!,
      cellRevealedBorder:
          Color.lerp(cellRevealedBorder, other.cellRevealedBorder, t)!,
      cellFilled: Color.lerp(cellFilled, other.cellFilled, t)!,
      cellCross: Color.lerp(cellCross, other.cellCross, t)!,
      gridMinor: Color.lerp(gridMinor, other.gridMinor, t)!,
      gridMajor: Color.lerp(gridMajor, other.gridMajor, t)!,
      highlight: Color.lerp(highlight, other.highlight, t)!,
      clueBg: Color.lerp(clueBg, other.clueBg, t)!,
      clueText: Color.lerp(clueText, other.clueText, t)!,
      clueDoneText: Color.lerp(clueDoneText, other.clueDoneText, t)!,
      flagColor: Color.lerp(flagColor, other.flagColor, t)!,
      mineColor: Color.lerp(mineColor, other.mineColor, t)!,
      dangerBg: Color.lerp(dangerBg, other.dangerBg, t)!,
    );
  }
}
