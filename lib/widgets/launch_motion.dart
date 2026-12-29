import 'package:material_ui/material_ui.dart';

const int kLaunchTotalMs = 1290;
const int kLaunchScanStartMs = 150;
const int kLaunchScanDurationMs = 450;
const int kLaunchFlyStartMs = 650;
const int kLaunchFlyDurationMs = 450;
const int kLaunchIconOutDurationMs = 200;
const int kLaunchRevealStartMs = 850;
const int kLaunchRevealDurationMs = 300;
const int kLaunchReducedFadeMs = 200;

const Cubic kLaunchStandardCurve = Cubic(0.2, 0, 0, 1);
const Cubic kLaunchScanCurve = Cubic(0.42, 0, 0.58, 1);

class LaunchMotion {
  LaunchMotion({required this.controller, required this.reduceMotion});

  final AnimationController controller;
  final bool reduceMotion;
  final GlobalKey titleKey = GlobalKey();

  int get elapsedMs => (controller.value * kLaunchTotalMs).round();

  double phase(int startMs, int durationMs) =>
      ((elapsedMs - startMs) / durationMs).clamp(0.0, 1.0);

  bool get titleVisible =>
      reduceMotion || elapsedMs >= kLaunchFlyStartMs + kLaunchFlyDurationMs;

  bool get scanRunning =>
      !reduceMotion &&
      elapsedMs >= kLaunchScanStartMs &&
      elapsedMs < kLaunchScanStartMs + kLaunchScanDurationMs;
}

class LaunchReveal extends StatelessWidget {
  const LaunchReveal({
    super.key,
    required this.motion,
    required this.startMs,
    required this.child,
  });

  final LaunchMotion? motion;
  final int startMs;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final m = motion;
    if (m == null || m.reduceMotion) return child;
    return AnimatedBuilder(
      animation: m.controller,
      child: child,
      builder: (context, child) {
        final t = kLaunchStandardCurve.transform(
          m.phase(startMs, kLaunchRevealDurationMs),
        );
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 14 * (1 - t)),
            child: child,
          ),
        );
      },
    );
  }
}
