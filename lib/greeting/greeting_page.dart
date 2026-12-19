import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:streak_me/greeting/icon_growth.dart';
import 'package:streak_me/theme.dart';

/// The welcome shown once, before the first-time settings.
///
/// The words come into focus line by line, then a watering can grows the
/// sprout that becomes the app icon. "Let's start" closes the page.
class GreetingPage extends StatefulWidget {
  const GreetingPage({super.key});

  static Route<void> route() => PageRouteBuilder<void>(
    pageBuilder: (context, animation, secondaryAnimation) =>
        const GreetingPage(),
    transitionDuration: const Duration(milliseconds: 400),
    reverseTransitionDuration: const Duration(milliseconds: 350),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        FadeTransition(opacity: animation, child: child),
  );

  @override
  State<GreetingPage> createState() => _GreetingPageState();
}

class _GreetingPageState extends State<GreetingPage>
    with TickerProviderStateMixin {
  late final _words = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  late final _growth = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4600),
  );
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _words.value = 1;
      _growth.value = 1;
      return;
    }
    _words.forward().whenComplete(() {
      if (mounted) _growth.forward();
    });
  }

  @override
  void dispose() {
    _words.dispose();
    _growth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    final iconSide = (MediaQuery.sizeOf(context).shortestSide * 0.5).clamp(
      140.0,
      240.0,
    );
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: StreakBackdrop(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 48,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _FocusIn(
                      animation: _words,
                      interval: const Interval(0, 0.45),
                      child: Text(
                        'Hi!',
                        style: text.displayMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: palette.ink,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _FocusIn(
                      animation: _words,
                      interval: const Interval(0.2, 0.7),
                      child: Text(
                        'Streakme is a free app that works completely '
                        'offline, with no account needed.',
                        textAlign: TextAlign.center,
                        style: text.titleMedium?.copyWith(color: palette.ink),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _FocusIn(
                      animation: _words,
                      interval: const Interval(0.4, 0.9),
                      child: Text(
                        'Keep track of whatever is on your mind, from habits '
                        'to small daily promises, and watch your progress '
                        'grow day by day.',
                        textAlign: TextAlign.center,
                        style: text.bodyLarge?.copyWith(color: palette.muted),
                      ),
                    ),
                    const SizedBox(height: 36),
                    ExcludeSemantics(
                      child: SizedBox.square(
                        dimension: iconSide,
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: IconGrowthPainter(_growth),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 40),
                    _FocusIn(
                      animation: _words,
                      interval: const Interval(0.6, 1),
                      child: FilledButton.icon(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_forward_rounded),
                        iconAlignment: IconAlignment.end,
                        label: const Text("Let's start"),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fades its child in while it rises a little and its blur clears.
class _FocusIn extends StatelessWidget {
  const _FocusIn({
    required this.animation,
    required this.interval,
    required this.child,
  });

  final Animation<double> animation;
  final Interval interval;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final eased = CurvedAnimation(
      parent: animation,
      curve: Interval(interval.begin, interval.end, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: eased,
      child: child,
      builder: (context, child) {
        final v = eased.value;
        if (v >= 1) return child!;
        final blur = 10 * (1 - v);
        return Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(0, 18 * (1 - v)),
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
