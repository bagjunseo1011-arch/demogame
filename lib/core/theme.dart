import 'package:flutter/material.dart';

const pixelBg = Color(0xFF12101A);
const pixelPanel = Color(0xFF1D1A2B);
const pixelLine = Color(0xFF3B3652);
const pixelGold = Color(0xFFFFD25A);
const pixelText = Color(0xFFE8E4F2);
const pixelDim = Color(0xFFA8A2BC);
const pixelRed = Color(0xFFEC7A5A);
const pixelGreen = Color(0xFF6FD26A);

/// Questions and explanations: sentences need more room than UI labels.
const readingText = TextStyle(fontSize: 16, height: 1.5);

const _square = RoundedRectangleBorder(
  side: BorderSide(color: pixelLine, width: 2),
);

// Galmuri11 is drawn for 12 px; multiples of 12 stay sharp.
const _text = TextTheme(
  headlineMedium: TextStyle(fontSize: 24),
  titleMedium: TextStyle(fontSize: 12),
  bodyLarge: TextStyle(fontSize: 12),
  bodyMedium: TextStyle(fontSize: 12),
  labelLarge: TextStyle(fontSize: 12),
);

final pixelTheme = ThemeData(
  brightness: Brightness.dark,
  fontFamily: 'Galmuri11',
  scaffoldBackgroundColor: pixelBg,
  colorScheme: const ColorScheme.dark(
    primary: pixelGold,
    onPrimary: pixelBg,
    secondaryContainer: pixelLine,
    onSecondaryContainer: pixelGold,
    surface: pixelPanel,
    onSurface: pixelText,
    error: pixelRed,
  ),
  textTheme: _text.apply(bodyColor: pixelText, displayColor: pixelText),
  appBarTheme: const AppBarTheme(
    backgroundColor: pixelPanel,
    foregroundColor: pixelText,
    elevation: 0,
    titleTextStyle: TextStyle(
      fontFamily: 'Galmuri11',
      fontSize: 12,
      color: pixelText,
    ),
  ),
  cardTheme: const CardThemeData(
    color: pixelPanel,
    shape: _square,
    elevation: 0,
    margin: EdgeInsets.zero,
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: pixelGold,
      foregroundColor: pixelBg,
      shape: const RoundedRectangleBorder(),
      minimumSize: const Size(48, 48),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: pixelText,
      side: const BorderSide(color: pixelLine, width: 2),
      shape: const RoundedRectangleBorder(),
      minimumSize: const Size(48, 48),
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      foregroundColor: pixelGold,
      shape: const RoundedRectangleBorder(),
      minimumSize: const Size(48, 48),
    ),
  ),
  inputDecorationTheme: const InputDecorationTheme(
    filled: true,
    fillColor: pixelPanel,
    border: OutlineInputBorder(borderRadius: BorderRadius.zero),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.zero,
      borderSide: BorderSide(color: pixelLine, width: 2),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.zero,
      borderSide: BorderSide(color: pixelGold, width: 2),
    ),
  ),
  navigationBarTheme: NavigationBarThemeData(
    backgroundColor: pixelPanel,
    indicatorColor: pixelLine,
    indicatorShape: const RoundedRectangleBorder(),
    labelTextStyle: WidgetStateProperty.all(
      const TextStyle(fontFamily: 'Galmuri11', fontSize: 12),
    ),
  ),
);
