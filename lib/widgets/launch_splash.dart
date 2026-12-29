import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'launch_motion.dart';

class LaunchSplash extends StatelessWidget {
  const LaunchSplash({
    super.key,
    required this.motion,
    required this.flyToTitle,
  });

  final LaunchMotion motion;
  final bool flyToTitle;

  static const double _iconSize = 64;
  static const double _gap = 12;
  static const double _lockupScale = 1.2;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);
    final center = size.center(Offset.zero);
    final base = Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
    final titleStyle = base.copyWith(
      fontFamily: AppTheme.fontFamily,
      fontSize: 28,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.6,
      color: p.ink,
    );
    final painter = TextPainter(
      text: TextSpan(text: 'Shotsearch', style: titleStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final wordW = painter.width;
    final wordH = painter.height;
    final iconAsset = dark
        ? 'assets/brand/logo_icon_dark.png'
        : 'assets/brand/logo_icon_light.png';

    final lockupW = _iconSize + _gap + wordW * _lockupScale;
    final iconLeft = center.dx - lockupW / 2;
    final iconTop = center.dy - _iconSize / 2;
    final startWordLeft =
        iconLeft + _iconSize + _gap + wordW * _lockupScale / 2 - wordW / 2;
    final startWordTop = center.dy - wordH / 2;

    Widget icon({double scale = 1, double opacity = 1}) => Positioned(
      left: iconLeft,
      top: iconTop,
      width: _iconSize,
      height: _iconSize,
      child: Opacity(
        opacity: opacity,
        child: Transform.scale(
          scale: scale,
          child: Image.asset(
            iconAsset,
            width: _iconSize,
            height: _iconSize,
            filterQuality: FilterQuality.medium,
          ),
        ),
      ),
    );

    Widget wordmark({
      required double left,
      required double top,
      required double scale,
    }) => Positioned(
      left: left,
      top: top,
      child: Transform.scale(
        scale: scale,
        alignment: Alignment.center,
        child: Text('Shotsearch', style: titleStyle),
      ),
    );

    Widget? scanLine() {
      if (!motion.scanRunning) return null;
      final t = kLaunchScanCurve.transform(
        motion.phase(kLaunchScanStartMs, kLaunchScanDurationMs),
      );
      final opacity = t < 0.8 ? 1.0 : 1 - (t - 0.8) / 0.2;
      return Positioned(
        left: iconLeft,
        top: iconTop,
        width: _iconSize,
        height: _iconSize,
        child: Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: CustomPaint(
              painter: _ScanBeamPainter(
                progress: t,
                primary: p.primary,
                core: dark ? Colors.white : const Color(0xFFEAFFF7),
                shadow: dark ? Colors.black : const Color(0xFF10201B),
              ),
            ),
          ),
        ),
      );
    }

    if (motion.reduceMotion) {
      final fade = 1 - motion.controller.value;
      return Opacity(
        opacity: fade.clamp(0.0, 1.0),
        child: ColoredBox(
          color: p.bg,
          child: Stack(
            children: [
              icon(),
              wordmark(
                left: startWordLeft,
                top: startWordTop,
                scale: _lockupScale,
              ),
            ],
          ),
        ),
      );
    }

    if (!flyToTitle) {
      final fade = kLaunchStandardCurve.transform(
        motion.phase(kLaunchFlyStartMs, kLaunchIconOutDurationMs),
      );
      final scan = scanLine();
      return Opacity(
        opacity: (1 - fade).clamp(0.0, 1.0),
        child: ColoredBox(
          color: p.bg,
          child: Stack(
            children: [
              icon(),
              wordmark(
                left: startWordLeft,
                top: startWordTop,
                scale: _lockupScale,
              ),
              ?scan,
            ],
          ),
        ),
      );
    }

    Rect? target;
    final titleContext = motion.titleKey.currentContext;
    if (titleContext != null) {
      final titleBox = titleContext.findRenderObject();
      if (titleBox is RenderBox && titleBox.hasSize) {
        final origin = titleBox.localToGlobal(Offset.zero);
        target = Rect.fromLTWH(origin.dx, origin.dy, wordW, wordH);
      }
    }

    final fly = kLaunchStandardCurve.transform(
      motion.phase(kLaunchFlyStartMs, kLaunchFlyDurationMs),
    );
    final targetLeft = target?.left ?? 20;
    final targetTop = target?.top ?? (MediaQuery.paddingOf(context).top + 12);
    final wordLeft = lerpDouble(startWordLeft, targetLeft, fly)!;
    final wordTop = lerpDouble(startWordTop, targetTop, fly)!;
    final wordScale = _lockupScale + (1 - _lockupScale) * fly;

    final iconOut = kLaunchStandardCurve.transform(
      motion.phase(kLaunchFlyStartMs, kLaunchIconOutDurationMs),
    );

    final scan = scanLine();
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (iconOut < 1) icon(scale: 1 - 0.2 * iconOut, opacity: 1 - iconOut),
        ?scan,
        wordmark(left: wordLeft, top: wordTop, scale: wordScale),
      ],
    );
  }
}

class _ScanBeamPainter extends CustomPainter {
  const _ScanBeamPainter({
    required this.progress,
    required this.primary,
    required this.core,
    required this.shadow,
  });

  final double progress;
  final Color primary;
  final Color core;
  final Color shadow;

  static const double _trailHeight = 26;
  static const double _tailHeight = 8;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final beamY = progress * size.height;
    final rect = Offset.zero & size;

    canvas.save();
    canvas.clipRect(rect);

    final trailTop = beamY - _trailHeight;
    final trailRect = Rect.fromLTRB(0, trailTop, w, beamY);
    if (trailRect.bottom > 0 && trailRect.top < size.height) {
      canvas.drawRect(
        trailRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              primary.withValues(alpha: 0),
              primary.withValues(alpha: 0.10),
              primary.withValues(alpha: 0.32),
            ],
            stops: const [0, 0.55, 1],
          ).createShader(trailRect),
      );

      final linePaint = Paint()
        ..color = primary.withValues(alpha: 0.16)
        ..strokeWidth = 0.6;
      for (double y = trailTop + 2; y < beamY; y += 2.4) {
        final t = ((y - trailTop) / _trailHeight).clamp(0.0, 1.0);
        linePaint.color = primary.withValues(alpha: 0.04 + 0.12 * t);
        canvas.drawLine(Offset(0, y), Offset(w, y), linePaint);
      }

      final grain = Paint();
      var seed = (beamY * 7 + 11).floor();
      int next() {
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        return seed;
      }

      for (var i = 0; i < 26; i++) {
        final x = (next() % 1000) / 1000 * w;
        final y = trailTop + (next() % 1000) / 1000 * _trailHeight;
        if (y < 0 || y > beamY) continue;
        final r = 0.35 + (next() % 100) / 100 * 0.75;
        grain.color = core.withValues(
          alpha: 0.10 + (next() % 100) / 100 * 0.22,
        );
        canvas.drawCircle(Offset(x, y), r, grain);
      }
    }

    final tailRect = Rect.fromLTRB(0, beamY, w, beamY + _tailHeight);
    if (tailRect.top < size.height) {
      canvas.drawRect(
        tailRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              primary.withValues(alpha: 0.30),
              primary.withValues(alpha: 0.08),
              primary.withValues(alpha: 0),
            ],
            stops: const [0, 0.45, 1],
          ).createShader(tailRect),
      );
    }

    final horizontal = LinearGradient(
      colors: [
        primary.withValues(alpha: 0),
        primary.withValues(alpha: 0.85),
        primary,
        primary.withValues(alpha: 0.85),
        primary.withValues(alpha: 0),
      ],
      stops: const [0, 0.16, 0.5, 0.84, 1],
    );

    final shadowPaint = Paint()
      ..color = shadow.withValues(alpha: 0.22)
      ..strokeWidth = 2.4
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6);
    canvas.drawLine(
      Offset(0, beamY + 2.4),
      Offset(w, beamY + 2.4),
      shadowPaint,
    );

    final haloPaint = Paint()
      ..shader = horizontal.createShader(Rect.fromLTWH(0, beamY - 4, w, 8))
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5.5);
    canvas.drawLine(Offset(0, beamY), Offset(w, beamY), haloPaint);

    final glowPaint = Paint()
      ..shader = horizontal.createShader(Rect.fromLTWH(0, beamY - 2.5, w, 5))
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.4);
    canvas.drawLine(Offset(0, beamY), Offset(w, beamY), glowPaint);

    final corePaint = Paint()
      ..shader = LinearGradient(
        colors: [
          core.withValues(alpha: 0),
          core.withValues(alpha: 0.85),
          core,
          core.withValues(alpha: 0.85),
          core.withValues(alpha: 0),
        ],
        stops: const [0.04, 0.22, 0.5, 0.78, 0.96],
      ).createShader(Rect.fromLTWH(0, beamY - 1.2, w, 2.4))
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, beamY), Offset(w, beamY), corePaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(_ScanBeamPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.primary != primary ||
      oldDelegate.core != core ||
      oldDelegate.shadow != shadow;
}
