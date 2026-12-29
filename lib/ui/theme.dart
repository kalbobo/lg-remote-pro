import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

class Ui3Palette extends ThemeExtension<Ui3Palette> {
  const Ui3Palette({
    required this.isDark,
    required this.l0,
    required this.l1,
    required this.l2,
    required this.recessed,
    required this.hairline,
    required this.hairlineStrong,
    required this.primary,
    required this.primaryHover,
    required this.primaryFg,
    required this.tintHover,
    required this.tintActive,
    required this.activeBorder,
    required this.inputBg,
    required this.text,
    required this.textSecondary,
    required this.muted,
    required this.statusGreen,
    required this.statusGreenBg,
    required this.statusWarn,
    required this.statusWarnBg,
    required this.statusError,
    required this.statusErrorBg,
    required this.stopBg,
    required this.stopBorder,
    required this.stopText,
  });

  final bool isDark;
  final Color l0;
  final Color l1;
  final Color l2;
  final Color recessed;
  final Color hairline;
  final Color hairlineStrong;
  final Color primary;
  final Color primaryHover;
  final Color primaryFg;
  final Color tintHover;
  final Color tintActive;
  final Color activeBorder;
  final Color inputBg;
  final Color text;
  final Color textSecondary;
  final Color muted;
  final Color statusGreen;
  final Color statusGreenBg;
  final Color statusWarn;
  final Color statusWarnBg;
  final Color statusError;
  final Color statusErrorBg;
  final Color stopBg;
  final Color stopBorder;
  final Color stopText;

  static const Ui3Palette warmPaper = Ui3Palette(
    isDark: false,
    l0: Color(0xFFFDFDFB),
    l1: Color(0xFFF6F5F0),
    l2: Color(0xFFEFECE3),
    recessed: Color(0xFFEAE7DE),
    hairline: Color(0x161C1B18),
    hairlineStrong: Color(0x301C1B18),
    primary: Color(0xFFB86B14),
    primaryHover: Color(0xFF9E5A0E),
    primaryFg: Color(0xFFFFFFFF),
    tintHover: Color(0x0C1C1B18),
    tintActive: Color(0x17B86B14),
    activeBorder: Color(0x40B86B14),
    inputBg: Color(0x0C1C1B18),
    text: Color(0xFF1C1B18),
    textSecondary: Color(0xFF434039),
    muted: Color(0xFF6B6860),
    statusGreen: Color(0xFF16794B),
    statusGreenBg: Color(0x1A16794B),
    statusWarn: Color(0xFF9A7B00),
    statusWarnBg: Color(0x1C9A7B00),
    statusError: Color(0xFFC93B3B),
    statusErrorBg: Color(0x1AC93B3B),
    stopBg: Color(0xFFFDF2F2),
    stopBorder: Color(0xFFC93B3B),
    stopText: Color(0xFFB83232),
  );

  static const Ui3Palette midnightSlate = Ui3Palette(
    isDark: true,
    l0: Color(0xFF0F1624),
    l1: Color(0xFF131C2D),
    l2: Color(0xFF192438),
    recessed: Color(0xFF0B111C),
    hairline: Color(0x1C8FA3BF),
    hairlineStrong: Color(0x3D8FA3BF),
    primary: Color(0xFFE09A42),
    primaryHover: Color(0xFFEAA959),
    primaryFg: Color(0xFF111827),
    tintHover: Color(0x148FA3BF),
    tintActive: Color(0x1CE09A42),
    activeBorder: Color(0x4CE09A42),
    inputBg: Color(0x108FA3BF),
    text: Color(0xFFEEF3F8),
    textSecondary: Color(0xFFB7C4D6),
    muted: Color(0xFF8296B2),
    statusGreen: Color(0xFF34C782),
    statusGreenBg: Color(0x1F34C782),
    statusWarn: Color(0xFFEAB308),
    statusWarnBg: Color(0x1FEAB308),
    statusError: Color(0xFFEF6A6A),
    statusErrorBg: Color(0x1FEF6A6A),
    stopBg: Color(0x24EF6A6A),
    stopBorder: Color(0xFFE06C6C),
    stopText: Color(0xFFF28B8B),
  );

  @override
  Ui3Palette copyWith({
    bool? isDark,
    Color? l0,
    Color? l1,
    Color? l2,
    Color? recessed,
    Color? hairline,
    Color? hairlineStrong,
    Color? primary,
    Color? primaryHover,
    Color? primaryFg,
    Color? tintHover,
    Color? tintActive,
    Color? activeBorder,
    Color? inputBg,
    Color? text,
    Color? textSecondary,
    Color? muted,
    Color? statusGreen,
    Color? statusGreenBg,
    Color? statusWarn,
    Color? statusWarnBg,
    Color? statusError,
    Color? statusErrorBg,
    Color? stopBg,
    Color? stopBorder,
    Color? stopText,
  }) {
    return Ui3Palette(
      isDark: isDark ?? this.isDark,
      l0: l0 ?? this.l0,
      l1: l1 ?? this.l1,
      l2: l2 ?? this.l2,
      recessed: recessed ?? this.recessed,
      hairline: hairline ?? this.hairline,
      hairlineStrong: hairlineStrong ?? this.hairlineStrong,
      primary: primary ?? this.primary,
      primaryHover: primaryHover ?? this.primaryHover,
      primaryFg: primaryFg ?? this.primaryFg,
      tintHover: tintHover ?? this.tintHover,
      tintActive: tintActive ?? this.tintActive,
      activeBorder: activeBorder ?? this.activeBorder,
      inputBg: inputBg ?? this.inputBg,
      text: text ?? this.text,
      textSecondary: textSecondary ?? this.textSecondary,
      muted: muted ?? this.muted,
      statusGreen: statusGreen ?? this.statusGreen,
      statusGreenBg: statusGreenBg ?? this.statusGreenBg,
      statusWarn: statusWarn ?? this.statusWarn,
      statusWarnBg: statusWarnBg ?? this.statusWarnBg,
      statusError: statusError ?? this.statusError,
      statusErrorBg: statusErrorBg ?? this.statusErrorBg,
      stopBg: stopBg ?? this.stopBg,
      stopBorder: stopBorder ?? this.stopBorder,
      stopText: stopText ?? this.stopText,
    );
  }

  @override
  Ui3Palette lerp(ThemeExtension<Ui3Palette>? other, double t) {
    if (other is! Ui3Palette) return this;
    return Ui3Palette(
      isDark: t < 0.5 ? isDark : other.isDark,
      l0: Color.lerp(l0, other.l0, t)!,
      l1: Color.lerp(l1, other.l1, t)!,
      l2: Color.lerp(l2, other.l2, t)!,
      recessed: Color.lerp(recessed, other.recessed, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      hairlineStrong: Color.lerp(hairlineStrong, other.hairlineStrong, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryHover: Color.lerp(primaryHover, other.primaryHover, t)!,
      primaryFg: Color.lerp(primaryFg, other.primaryFg, t)!,
      tintHover: Color.lerp(tintHover, other.tintHover, t)!,
      tintActive: Color.lerp(tintActive, other.tintActive, t)!,
      activeBorder: Color.lerp(activeBorder, other.activeBorder, t)!,
      inputBg: Color.lerp(inputBg, other.inputBg, t)!,
      text: Color.lerp(text, other.text, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      statusGreen: Color.lerp(statusGreen, other.statusGreen, t)!,
      statusGreenBg: Color.lerp(statusGreenBg, other.statusGreenBg, t)!,
      statusWarn: Color.lerp(statusWarn, other.statusWarn, t)!,
      statusWarnBg: Color.lerp(statusWarnBg, other.statusWarnBg, t)!,
      statusError: Color.lerp(statusError, other.statusError, t)!,
      statusErrorBg: Color.lerp(statusErrorBg, other.statusErrorBg, t)!,
      stopBg: Color.lerp(stopBg, other.stopBg, t)!,
      stopBorder: Color.lerp(stopBorder, other.stopBorder, t)!,
      stopText: Color.lerp(stopText, other.stopText, t)!,
    );
  }
}

extension Ui3ContextX on BuildContext {
  Ui3Palette get ui3 =>
      Theme.of(this).extension<Ui3Palette>() ?? Ui3Palette.warmPaper;
}

ThemeData buildAppTheme({bool dark = false}) {
  final p = dark ? Ui3Palette.midnightSlate : Ui3Palette.warmPaper;
  final scheme = dark
      ? ColorScheme.dark(
          primary: p.primary,
          onPrimary: p.primaryFg,
          secondary: p.primaryHover,
          onSecondary: p.primaryFg,
          surface: p.l1,
          onSurface: p.text,
          error: p.statusError,
          onError: Colors.white,
        )
      : ColorScheme.light(
          primary: p.primary,
          onPrimary: p.primaryFg,
          secondary: p.primaryHover,
          onSecondary: p.primaryFg,
          surface: p.l1,
          onSurface: p.text,
          error: p.statusError,
          onError: Colors.white,
        );

  return ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    scaffoldBackgroundColor: p.l0,
    colorScheme: scheme,
    extensions: [p],
    dividerColor: p.hairline,
    appBarTheme: AppBarTheme(
      backgroundColor: p.l1,
      foregroundColor: p.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.l1,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.l1,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(18)),
        side: BorderSide(color: p.hairlineStrong),
      ),
    ),
    textTheme: ThemeData(
      brightness: dark ? Brightness.dark : Brightness.light,
    ).textTheme.apply(
          bodyColor: p.text,
          displayColor: p.text,
        ),
  );
}

/// UI 3.0 Option 1 pure unadorned capsule theme switch (58x28).
/// Track morphs Warm Beige (#DFD2B5) -> Sunset (#E35D33) -> Midnight (#101A2D)
/// while the 22px disc knob glides along a subtle arc and crossfades Sun/Crescent.
class CapsuleThemeSwitch extends StatefulWidget {
  const CapsuleThemeSwitch({
    super.key,
    required this.isDark,
    required this.onToggle,
  });

  final bool isDark;
  final VoidCallback onToggle;

  @override
  State<CapsuleThemeSwitch> createState() => _CapsuleThemeSwitchState();
}

class _CapsuleThemeSwitchState extends State<CapsuleThemeSwitch>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _morph;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      value: widget.isDark ? 1.0 : 0.0,
    );
    _morph = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOutCubic);
  }

  @override
  void didUpdateWidget(covariant CapsuleThemeSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isDark != widget.isDark) {
      if (widget.isDark) {
        _ctrl.forward();
      } else {
        _ctrl.reverse();
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.ui3;
    return Semantics(
      button: true,
      toggled: widget.isDark,
      label: widget.isDark ? '切換為淺色主題' : '切換為深色主題',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onToggle,
        child: AnimatedBuilder(
          animation: _morph,
          builder: (context, _) {
            return CustomPaint(
              size: const Size(58, 28),
              painter: _CapsuleSwitchPainter(
                morph: _morph.value,
                borderColor: p.hairlineStrong,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CapsuleSwitchPainter extends CustomPainter {
  _CapsuleSwitchPainter({
    required this.morph,
    required this.borderColor,
  });

  final double morph;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = h / 2;

    const warmBeige = Color(0xFFDFD2B5);
    const sunset = Color(0xFFE35D33);
    const midnight = Color(0xFF101A2D);
    final trackColor = morph < 0.45
        ? Color.lerp(warmBeige, sunset, (morph / 0.45).clamp(0.0, 1.0))!
        : Color.lerp(sunset, midnight, ((morph - 0.45) / 0.55).clamp(0.0, 1.0))!;

    final trackRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, w, h),
      Radius.circular(r),
    );
    canvas.drawRRect(trackRect, Paint()..color = trackColor);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0.5, 0.5, w - 1, h - 1),
        Radius.circular(r),
      ),
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    const knobRadius = 11.0;
    const startCx = 3.0 + knobRadius;
    final endCx = w - 3.0 - knobRadius;
    final cx = startCx + (endCx - startCx) * morph;
    final cy = h / 2 - 2.2 * math.sin(math.pi * morph);

    final knobFill = Color.lerp(const Color(0xFFFFFDF8), const Color(0xFF162238), morph)!;
    final knobStroke = Color.lerp(const Color(0x5CB86B14), const Color(0x6BF2C265), morph)!;

    canvas.drawCircle(Offset(cx, cy), knobRadius, Paint()..color = knobFill);
    canvas.drawCircle(
      Offset(cx, cy),
      knobRadius - 0.5,
      Paint()
        ..color = knobStroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // Sun icon (copper-amber)
    final sunAlpha = (1.0 - morph * 1.65).clamp(0.0, 1.0);
    if (sunAlpha > 0.01) {
      final sunPaint = Paint()
        ..color = const Color(0xFFB86B14).withValues(alpha: sunAlpha)
        ..strokeWidth = 1.35
        ..strokeCap = StrokeCap.round;
      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate(morph * 70 * math.pi / 180);
      canvas.drawCircle(Offset.zero, 2.9, Paint()..color = sunPaint.color);
      for (var i = 0; i < 8; i++) {
        final angle = i * (math.pi / 4);
        canvas.drawLine(
          Offset(math.cos(angle) * 4.5, math.sin(angle) * 4.5),
          Offset(math.cos(angle) * 6.1, math.sin(angle) * 6.1),
          sunPaint,
        );
      }
      canvas.restore();
    }

    // Crescent moon icon (warm amber gold)
    final moonAlpha = ((morph - 0.35) * 1.65).clamp(0.0, 1.0);
    if (moonAlpha > 0.01) {
      final moonPaint = Paint()
        ..color = const Color(0xFFF2C265).withValues(alpha: moonAlpha)
        ..style = PaintingStyle.fill;
      const s = 14.0 / 24.0;
      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate((1.0 - morph) * -65 * math.pi / 180);
      canvas.translate(-12 * s, -12 * s);
      final path = Path()
        ..moveTo(20.6 * s, 14.8 * s)
        ..cubicTo(19.2 * s, 15.4 * s, 17.6 * s, 15.7 * s, 15.9 * s, 15.7 * s)
        ..cubicTo(10.6 * s, 15.7 * s, 6.3 * s, 11.4 * s, 6.3 * s, 6.1 * s)
        ..cubicTo(6.3 * s, 4.4 * s, 6.7 * s, 2.8 * s, 7.5 * s, 1.5 * s)
        ..cubicTo(3.6 * s, 3.0 * s, 1.0 * s, 6.8 * s, 1.0 * s, 11.3 * s)
        ..cubicTo(1.0 * s, 17.1 * s, 5.7 * s, 21.8 * s, 11.5 * s, 21.8 * s)
        ..cubicTo(15.6 * s, 21.8 * s, 19.2 * s, 19.2 * s, 20.6 * s, 14.8 * s)
        ..close();
      canvas.drawPath(path, moonPaint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _CapsuleSwitchPainter oldDelegate) {
    return oldDelegate.morph != morph || oldDelegate.borderColor != borderColor;
  }
}

/// UI 3.0 frameless horizontal underline tab bar with 2px sliding primary indicator (150ms OutCubic).
class Ui3UnderlineTabBar extends StatelessWidget {
  const Ui3UnderlineTabBar({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
    this.height = 42,
    this.expand = true,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final double height;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final p = context.ui3;
    return Container(
      height: height,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.hairline)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = labels.length;
          final slotWidth = expand ? constraints.maxWidth / count : 84.0;
          final indicatorLeft = selectedIndex * slotWidth;
          return Stack(
            children: [
              Row(
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  for (var i = 0; i < count; i++)
                    SizedBox(
                      width: slotWidth,
                      height: height,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelected(i),
                        child: Center(
                          child: Text(
                            labels[i],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: i == selectedIndex ? FontWeight.w800 : FontWeight.w600,
                              color: i == selectedIndex ? p.primary : p.muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 150),
                curve: Curves.easeOutCubic,
                left: indicatorLeft + 12,
                width: math.max(16, slotWidth - 24),
                bottom: 0,
                height: 2.2,
                child: Container(
                  decoration: BoxDecoration(
                    color: p.primary,
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
