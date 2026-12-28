import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Logo ranglari: fon, piyoda va undov belgisi.
const pine = Color(0xFF0F3A2B);
const cream = Color(0xFFF6EFDD);
const gold = Color(0xFFF2B632);

/// Logo foni ustidagi ikkinchi darajali yozuv.
const creamMuted = Color(0xFFB9CBBD);

const _light = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF1F6B4F),
  onPrimary: Colors.white,
  primaryContainer: Color(0xFFD3E6D8),
  onPrimaryContainer: pine,
  secondary: Color(0xFF8A5A00),
  onSecondary: Colors.white,
  secondaryContainer: Color(0xFFFCE7B4),
  onSecondaryContainer: Color(0xFF3A2700),
  tertiary: gold,
  onTertiary: pine,
  error: Color(0xFFB3261E),
  onError: Colors.white,
  surface: Color(0xFFF7F2E6),
  onSurface: Color(0xFF14261E),
  onSurfaceVariant: Color(0xFF55655B),
  surfaceContainerLowest: Color(0xFFFFFDF8),
  surfaceContainerLow: Color(0xFFFFFDF8),
  surfaceContainer: Color(0xFFFFFDF8),
  surfaceContainerHigh: Color(0xFFFFFDF8),
  surfaceContainerHighest: Color(0xFFEAE3D1),
  outline: Color(0xFF7C897F),
  outlineVariant: Color(0xFFE0D8C4),
  surfaceTint: Colors.transparent,
);

const _dark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFF86CFAC),
  onPrimary: pine,
  primaryContainer: Color(0xFF28604A),
  onPrimaryContainer: cream,
  secondary: gold,
  onSecondary: pine,
  secondaryContainer: Color(0xFF4A3D17),
  onSecondaryContainer: Color(0xFFFBE6B3),
  tertiary: gold,
  onTertiary: pine,
  error: Color(0xFFFFA59B),
  onError: Color(0xFF4A0B06),
  surface: Color(0xFF0A2219),
  onSurface: cream,
  onSurfaceVariant: creamMuted,
  surfaceContainerLowest: Color(0xFF123126),
  surfaceContainerLow: Color(0xFF123126),
  surfaceContainer: Color(0xFF123126),
  surfaceContainerHigh: Color(0xFF1A3D30),
  surfaceContainerHighest: Color(0xFF234A3B),
  outline: Color(0xFF7F9A8B),
  outlineVariant: Color(0xFF27493B),
  surfaceTint: Colors.transparent,
);

/// Figtree'da kirill harflari yo'q, ular shu shriftda chiqadi.
const fontFallback = ['Onest'];

ThemeData buildTheme(
  Brightness brightness, {
  BoardTheme board = BoardTheme.pine,
}) {
  final scheme = brightness == Brightness.light ? _light : _dark;
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  const buttonSize = Size(48, 48);
  const buttonText = TextStyle(
    fontFamily: 'Figtree',
    fontFamilyFallback: fontFallback,
    fontSize: 15,
    fontWeight: FontWeight.w700,
  );
  OutlineInputBorder inputBorder(Color color, double width) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );
  return ThemeData(
    extensions: [_BoardExtension(board)],
    colorScheme: scheme,
    fontFamily: 'Figtree',
    fontFamilyFallback: fontFallback,
    textTheme: const TextTheme(
      titleLarge: TextStyle(fontWeight: FontWeight.w800),
      titleMedium: TextStyle(fontWeight: FontWeight.w700),
      titleSmall: TextStyle(fontWeight: FontWeight.w600),
    ),
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: const AppBarTheme(
      backgroundColor: pine,
      foregroundColor: cream,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Figtree',
        fontFamilyFallback: fontFallback,
        color: cream,
        fontSize: 20,
        fontWeight: FontWeight.w800,
      ),
      systemOverlayStyle: SystemUiOverlayStyle.light,
    ),
    // Oltin rang ustida ham, qorong'i mavzuda ham aniq ko'rinsin.
    badgeTheme: const BadgeThemeData(
      backgroundColor: Color(0xFFB3261E),
      textColor: Colors.white,
    ),
    cardTheme: CardThemeData(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: scheme.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    // Asosiy harakat har doim logodagi undov rangida.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: buttonSize,
        shape: shape,
        textStyle: buttonText,
        backgroundColor: gold,
        foregroundColor: pine,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: buttonSize,
        shape: shape,
        textStyle: buttonText,
        side: BorderSide(color: scheme.outline),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        minimumSize: buttonSize,
        shape: shape,
        textStyle: buttonText,
        side: BorderSide(color: scheme.outlineVariant),
        backgroundColor: scheme.surfaceContainer,
        foregroundColor: scheme.onSurfaceVariant,
        selectedBackgroundColor: scheme.primaryContainer,
        selectedForegroundColor: scheme.onPrimaryContainer,
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.brightness == Brightness.light ? scheme.primary : gold,
      linearTrackColor: scheme.surfaceContainerHighest,
      linearMinHeight: 6,
      borderRadius: BorderRadius.circular(3),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: scheme.surfaceContainer,
      border: inputBorder(scheme.outline, 1),
      enabledBorder: inputBorder(scheme.outline, 1),
      focusedBorder: inputBorder(
        scheme.brightness == Brightness.light ? scheme.primary : gold,
        2,
      ),
    ),
  );
}

/// Yonma-yon joylashuv shu kenglikdan boshlanadi.
const wideBreakpoint = 840.0;

/// Doska ranglari, foydalanuvchi tanlaydi.
enum BoardTheme {
  /// Logo ranglarida.
  pine(Color(0xFFF3EAD3), Color(0xFF7FA38C)),
  brown(Color(0xFFF0D9B6), Color(0xFFB58863)),
  blue(Color(0xFFDEE3E6), Color(0xFF8CA2AD)),
  purple(Color(0xFFE9E1F0), Color(0xFF9A86B5)),
  grey(Color(0xFFE3E3E3), Color(0xFF9B9B9B));

  const BoardTheme(this.light, this.dark);

  final Color light;
  final Color dark;

  ChessboardColorScheme get colors {
    SolidColorChessboardBackground background({
      bool coordinates = false,
      Side orientation = Side.white,
    }) => SolidColorChessboardBackground(
      lightSquare: light,
      darkSquare: dark,
      coordinates: coordinates,
      orientation: orientation,
    );
    return ChessboardColorScheme(
      lightSquare: light,
      darkSquare: dark,
      background: background(),
      whiteCoordBackground: background(coordinates: true),
      blackCoordBackground: background(
        coordinates: true,
        orientation: Side.black,
      ),
      lastMove: const HighlightDetails(solidColor: lastMoveColor),
      selected: const HighlightDetails(solidColor: lastMoveColor),
      validMoves: const Color(0x33000000),
      validPremoves: const Color(0x40203085),
    );
  }
}

/// Oxirgi yurish kataklari ustidagi rang.
const lastMoveColor = Color(0x8CF2B632);

/// Tanlangan doskani mavzu orqali barcha ekranlarga yetkazadi.
class _BoardExtension extends ThemeExtension<_BoardExtension> {
  const _BoardExtension(this.board);

  final BoardTheme board;

  @override
  _BoardExtension copyWith() => this;

  @override
  _BoardExtension lerp(_BoardExtension? other, double t) =>
      t < 0.5 ? this : other ?? this;
}

extension BoardContext on BuildContext {
  BoardTheme get boardTheme =>
      Theme.of(this).extension<_BoardExtension>()?.board ?? BoardTheme.pine;
}
