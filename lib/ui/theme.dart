import 'package:flutter/material.dart';

/// The look of a small theatre: a striped red curtain, a spotlit cue card,
/// spotlight-yellow buttons and near-black ink. Fredoka for display type,
/// Nunito Sans for everything else. Follows the phone's light or dark mode.
@immutable
class Stage extends ThemeExtension<Stage> {
  const Stage({
    required this.curtain,
    required this.curtain2,
    required this.card,
    required this.ink,
    required this.soft,
    required this.line,
    required this.miss,
  });

  static const spot = Color(0xFFFFD23F);
  static const spotInk = Color(0xFF1D0B10);
  static const good = Color(0xFF1F9D55);

  static const display = 'Fredoka';
  static const text = 'NunitoSans';

  static const light = Stage(
    curtain: Color(0xFFB0122C),
    curtain2: Color(0xFF8C0C22),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF1D0B10),
    soft: Color(0xFF6B4A52),
    line: Color(0xFFF0D9DD),
    miss: Color(0xFF767676),
  );

  static const dark = Stage(
    curtain: Color(0xFF5C0716),
    curtain2: Color(0xFF3D040E),
    card: Color(0xFF1D1114),
    ink: Color(0xFFFBEFF1),
    soft: Color(0xFFC9A9B0),
    line: Color(0xFF3A2329),
    miss: Color(0xFF6E6366),
  );

  final Color curtain;
  final Color curtain2;
  final Color card;
  final Color ink;
  final Color soft;
  final Color line;
  final Color miss;

  static Stage of(BuildContext context) =>
      Theme.of(context).extension<Stage>() ?? light;

  /// The spotlight tint used behind the "How a turn works" steps.
  Color get spotTint => Color.alphaBlend(spot.withValues(alpha: .18), card);

  /// The curtain tint used on a chosen deck or option.
  Color get chosenTint =>
      Color.alphaBlend(curtain.withValues(alpha: .12), card);

  @override
  Stage copyWith({
    Color? curtain,
    Color? curtain2,
    Color? card,
    Color? ink,
    Color? soft,
    Color? line,
    Color? miss,
  }) => Stage(
    curtain: curtain ?? this.curtain,
    curtain2: curtain2 ?? this.curtain2,
    card: card ?? this.card,
    ink: ink ?? this.ink,
    soft: soft ?? this.soft,
    line: line ?? this.line,
    miss: miss ?? this.miss,
  );

  @override
  Stage lerp(Stage? other, double t) {
    if (other == null) return this;
    return Stage(
      curtain: Color.lerp(curtain, other.curtain, t)!,
      curtain2: Color.lerp(curtain2, other.curtain2, t)!,
      card: Color.lerp(card, other.card, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      soft: Color.lerp(soft, other.soft, t)!,
      line: Color.lerp(line, other.line, t)!,
      miss: Color.lerp(miss, other.miss, t)!,
    );
  }
}

ThemeData buildTheme(Brightness brightness) {
  final stage = brightness == Brightness.dark ? Stage.dark : Stage.light;
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: Stage.text,
    colorScheme: ColorScheme.fromSeed(
      seedColor: stage.curtain,
      brightness: brightness,
      primary: stage.curtain,
      secondary: Stage.spot,
      surface: stage.card,
      onSurface: stage.ink,
    ),
    scaffoldBackgroundColor: stage.curtain,
    extensions: [stage],
  );
  return base.copyWith(
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: Stage.display,
        fontWeight: FontWeight.w700,
        fontSize: 22,
        color: Colors.white,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: stage.ink,
      contentTextStyle: TextStyle(
        fontFamily: Stage.text,
        color: stage.card,
        fontSize: 15,
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(cursorColor: stage.curtain),
  );
}

/// Display type: Fredoka, tight, for titles and the hidden word.
TextStyle displayStyle(double size, {Color? color, FontWeight? weight}) =>
    TextStyle(
      fontFamily: Stage.display,
      fontSize: size,
      height: 1.05,
      letterSpacing: -.2,
      fontWeight: weight ?? FontWeight.w700,
      color: color,
    );

/// The striped red curtain behind every screen.
class CurtainBackground extends StatelessWidget {
  const CurtainBackground({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final stage = Stage.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: stage.curtain),
      child: CustomPaint(
        painter: _CurtainPainter(stage.curtain2),
        child: child,
      ),
    );
  }
}

class _CurtainPainter extends CustomPainter {
  _CurtainPainter(this.fold);

  final Color fold;

  @override
  void paint(Canvas canvas, Size size) {
    // One fold 12 px wide every 80 px, as on the web version.
    final paint = Paint()..color = fold;
    for (double x = 34; x < size.width; x += 80) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 12, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_CurtainPainter old) => old.fold != fold;
}

/// The spotlit white card: rounded, with a yellow ring and a drop shadow.
class CueCard extends StatelessWidget {
  const CueCard({
    required this.child,
    this.padding = const EdgeInsets.all(22),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final stage = Stage.of(context);
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: stage.card,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(color: Stage.spot.withValues(alpha: .35), spreadRadius: 6),
          const BoxShadow(
            color: Color(0x40000000),
            offset: Offset(0, 18),
            spreadRadius: -8,
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: DefaultTextStyle.merge(
          style: TextStyle(color: stage.ink, fontSize: 16, height: 1.45),
          child: child,
        ),
      ),
    );
  }
}

enum ButtonTone { spot, good, miss, outline }

/// A full-width button. The spotlight-yellow one is the main action.
class StageButton extends StatelessWidget {
  const StageButton({
    required this.label,
    required this.onPressed,
    this.tone = ButtonTone.spot,
    this.icon,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final ButtonTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final stage = Stage.of(context);
    final (bg, fg) = switch (tone) {
      ButtonTone.spot => (Stage.spot, Stage.spotInk),
      ButtonTone.good => (Stage.good, Colors.white),
      ButtonTone.miss => (stage.miss, Colors.white),
      ButtonTone.outline => (Colors.transparent, stage.ink),
    };
    final style = FilledButton.styleFrom(
      backgroundColor: bg,
      foregroundColor: fg,
      disabledBackgroundColor: bg.withValues(alpha: .45),
      disabledForegroundColor: fg.withValues(alpha: .7),
      minimumSize: const Size.fromHeight(54),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: tone == ButtonTone.outline
            ? BorderSide(color: stage.line, width: 2)
            : BorderSide.none,
      ),
      textStyle: displayStyle(19, weight: FontWeight.w600),
    );
    final text = Text(label, textAlign: TextAlign.center);
    return icon == null
        ? FilledButton(onPressed: onPressed, style: style, child: text)
        : FilledButton.icon(
            onPressed: onPressed,
            style: style,
            icon: Icon(icon, size: 22),
            label: text,
          );
  }
}

/// A row of equal choices, one of them picked (the web page's segmented
/// control). Each choice is at least 44 points tall.
class Segmented<T> extends StatelessWidget {
  const Segmented({
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onChanged,
    this.keyOf,
    super.key,
  });

  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;
  final Key Function(T)? keyOf;

  @override
  Widget build(BuildContext context) {
    final stage = Stage.of(context);
    return Row(
      children: [
        for (final (i, value) in values.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              selected: value == selected,
              button: true,
              child: Material(
                key: keyOf?.call(value),
                color: value == selected ? stage.chosenTint : stage.card,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: value == selected ? stage.curtain : stage.line,
                    width: 2,
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onChanged(value),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 46),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 8,
                        ),
                        child: Text(
                          labelOf(value),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: stage.ink,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// A bold small label above a field or a group of choices.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(
      text,
      style: TextStyle(
        fontWeight: FontWeight.w800,
        fontSize: 14,
        color: Stage.of(context).ink,
      ),
    ),
  );
}

/// The numbered circle in front of a stage direction; yellow once read out.
class StepNumber extends StatelessWidget {
  const StepNumber(this.number, {required this.on, super.key});

  final int number;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final stage = Stage.of(context);
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? Stage.spot : stage.line,
      ),
      child: Text(
        '$number',
        style: displayStyle(
          17,
          color: on ? Stage.spotInk : stage.soft,
          weight: FontWeight.w700,
        ),
      ),
    );
  }
}
