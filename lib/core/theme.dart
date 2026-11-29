import 'package:flutter/material.dart';

const pixelBg = Color(0xFF12101A);
const pixelPanel = Color(0xFF1D1A2B);
const pixelLine = Color(0xFF3B3652);
const pixelGold = Color(0xFFFFD25A);
const pixelText = Color(0xFFE8E4F2);
const pixelDim = Color(0xFFA8A2BC);
const pixelRed = Color(0xFFEC7A5A);
const pixelGreen = Color(0xFF6FD26A);

/// A hard, unblurred drop shadow: panels sit above the page like pixel cards.
const pixelShadow = [BoxShadow(color: Color(0xFF07060B), offset: Offset(6, 6))];

/// A card that sits above the page: flat fill, a 2 px border and a hard shadow.
class PixelPanel extends StatelessWidget {
  const PixelPanel({
    super.key,
    required this.child,
    this.border = pixelLine,
    this.color = pixelPanel,
    this.padding = const EdgeInsets.all(16),
    this.shadow = true,
  });
  final Widget child;
  final Color border, color;
  final EdgeInsetsGeometry padding;
  final bool shadow;

  @override
  Widget build(BuildContext context) => Container(
    // The shadow falls into the page margin on the right. Never null: a margin
    // that comes and goes would remount the child and lose its state.
    margin: shadow ? const EdgeInsets.only(bottom: 6) : EdgeInsets.zero,
    padding: padding,
    decoration: BoxDecoration(
      color: color,
      border: Border.all(color: border, width: 2),
      boxShadow: shadow ? pixelShadow : null,
    ),
    child: child,
  );
}

/// Draws a button as a raised pixel block: light top edge, thick dark bottom
/// edge that flattens when pressed, so the button sinks under the finger.
Widget Function(BuildContext, Set<WidgetState>, Widget?) _bevel(
  Color face,
  Color light,
  Color dark, {
  Color disabledFace = pixelLine,
}) => (context, states, child) {
  final down = states.contains(WidgetState.pressed);
  final off = states.contains(WidgetState.disabled);
  return AnimatedContainer(
    duration: const Duration(milliseconds: 60),
    margin: EdgeInsets.only(top: down ? 3 : 0),
    decoration: BoxDecoration(
      color: off ? disabledFace : face,
      border: Border(
        top: BorderSide(color: off ? pixelLine : light, width: 2),
        left: BorderSide(color: off ? pixelLine : light, width: 2),
        right: BorderSide(color: off ? pixelBg : dark, width: 2),
        bottom: BorderSide(color: off ? pixelBg : dark, width: down ? 2 : 5),
      ),
    ),
    child: child,
  );
};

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
      backgroundColor: Colors.transparent,
      disabledBackgroundColor: Colors.transparent,
      foregroundColor: pixelBg,
      shape: const RoundedRectangleBorder(),
      minimumSize: const Size(48, 52),
      padding: EdgeInsets.zero,
      overlayColor: Colors.transparent,
      backgroundBuilder: _bevel(
        pixelGold,
        const Color(0xFFFFF0B0),
        const Color(0xFF9A6A12),
      ),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: pixelText,
      side: BorderSide.none,
      shape: const RoundedRectangleBorder(),
      minimumSize: const Size(48, 52),
      overlayColor: Colors.transparent,
      backgroundBuilder: _bevel(
        pixelPanel,
        const Color(0xFF4E4870),
        const Color(0xFF0B0A12),
        disabledFace: pixelPanel,
      ),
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
