import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:streak_me/l10n/l10n.dart';
import 'package:streak_me/streak/run_progress.dart';
import 'package:streak_me/theme.dart';
import 'package:streak_me/ui/streak_copy.dart';

/// The active-list ring: check-in progress, and the count in the middle.
///
/// The whole arc is one color for the current percent: orange, then yellow,
/// then green. An empty ring is only the short orange stripe, and a full ring
/// is solid green. A check-in fills the arc. A day or week count waits until
/// that fill finishes, then flips into the next number.
class TodayRing extends StatefulWidget {
  const TodayRing({super.key, required this.progress});

  final RunProgress progress;

  /// How long the arc takes to catch up after a check-in.
  static const fillDuration = Duration(milliseconds: 480);

  /// How long the center number takes to flip into its next value.
  static const countFlipDuration = Duration(milliseconds: 460);

  @override
  State<TodayRing> createState() => _TodayRingState();
}

class _TodayRingState extends State<TodayRing>
    with SingleTickerProviderStateMixin {
  /// Enough of the circle to read as a stripe when nothing is logged yet.
  static const _minimumArc = 0.025;

  late final AnimationController _fill;
  late double _from;
  late int _heldCompleted;
  late int? _heldGoal;

  @override
  void initState() {
    super.initState();
    _fill = AnimationController(vsync: this, duration: TodayRing.fillDuration)
      ..value = 1;
    _from = widget.progress.fraction;
    _heldCompleted = widget.progress.completed;
    _heldGoal = widget.progress.goal;
    _fill.addStatusListener(_onFill);
  }

  @override
  void didUpdateWidget(TodayRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.progress;
    final previous = oldWidget.progress;
    final fractionChanged = previous.fraction != next.fraction;
    final countChanged =
        _heldCompleted != next.completed || _heldGoal != next.goal;
    if (!fractionChanged && !countChanged) return;
    if (fractionChanged) {
      final current = _from + (previous.fraction - _from) * _fill.value;
      _from = current;
      _fill.forward(from: 0);
    }
    final delayCount = !next.checkInCount && next.fraction >= 1 && countChanged;
    if (!delayCount) {
      _heldCompleted = next.completed;
      _heldGoal = next.goal;
    }
  }

  void _onFill(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    final next = widget.progress;
    if (_heldCompleted == next.completed && _heldGoal == next.goal) return;
    setState(() {
      _heldCompleted = next.completed;
      _heldGoal = next.goal;
    });
  }

  @override
  void dispose() {
    _fill.removeStatusListener(_onFill);
    _fill.dispose();
    super.dispose();
  }

  double _visualFraction() {
    return _from + (widget.progress.fraction - _from) * _fill.value;
  }

  @override
  Widget build(BuildContext context) {
    final progress = widget.progress;
    return Semantics(
      container: true,
      label: progressSemantics(context.l10n, progress),
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _fill,
        builder: (context, _) {
          final fraction = _visualFraction().clamp(0.0, 1.0);
          return _RingFace(
            completed: _heldCompleted,
            goal: _heldGoal,
            fraction: fraction,
          );
        },
      ),
    );
  }
}

class _RingFace extends StatelessWidget {
  const _RingFace({
    required this.completed,
    required this.goal,
    required this.fraction,
  });

  final int completed;
  final int? goal;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    final painted = fraction < _TodayRingState._minimumArc
        ? _TodayRingState._minimumArc
        : fraction;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox.square(
      dimension: 52,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _ArcPainter(
                progress: fraction,
                painted: painted,
                orange: dark
                    ? const Color(0xFFFF5E14)
                    : const Color(0xFFFF3D00),
                yellow: dark
                    ? const Color(0xFFFFD000)
                    : const Color(0xFFFFC400),
                green: palette.accent,
                track: palette.faint,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: _FlipCount(completed: completed, goal: goal),
          ),
        ],
      ),
    );
  }
}

/// One color for the whole arc, chosen from how full the ring is.
class _ArcPainter extends CustomPainter {
  const _ArcPainter({
    required this.progress,
    required this.painted,
    required this.orange,
    required this.yellow,
    required this.green,
    required this.track,
  });

  final double progress;
  final double painted;
  final Color orange;
  final Color yellow;
  final Color green;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 5.0;
    final arc = Offset.zero & size;
    final ring = arc.deflate(stroke / 2);
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawArc(ring, 0, math.pi * 2, false, trackPaint);

    final share = progress.clamp(0.0, 1.0);
    final shown = share >= 1 ? 1.0 : painted.clamp(0.0, 1.0);
    final sweep = math.pi * 2 * shown;
    if (sweep <= 0) return;
    final color = share <= 0
        ? orange
        : share >= 1
        ? green
        : _tipColor(share);
    canvas.drawArc(
      ring,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  /// Orange, then yellow, then green, following how full the ring is.
  Color _tipColor(double share) {
    const yellowAt = 0.55;
    if (share <= yellowAt) {
      return Color.lerp(orange, yellow, share / yellowAt)!;
    }
    return Color.lerp(yellow, green, (share - yellowAt) / (1 - yellowAt))!;
  }

  @override
  bool shouldRepaint(_ArcPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.painted != painted ||
      oldDelegate.orange != orange ||
      oldDelegate.yellow != yellow ||
      oldDelegate.green != green ||
      oldDelegate.track != track;
}

/// Zooms and flips the old count away, then settles the new one into place.
class _FlipCount extends StatefulWidget {
  const _FlipCount({required this.completed, required this.goal});

  final int completed;
  final int? goal;

  @override
  State<_FlipCount> createState() => _FlipCountState();
}

class _FlipCountState extends State<_FlipCount>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flip;
  int? _outgoingCompleted;
  int? _outgoingGoal;

  @override
  void initState() {
    super.initState();
    _flip = AnimationController(
      vsync: this,
      duration: TodayRing.countFlipDuration,
    );
  }

  @override
  void didUpdateWidget(_FlipCount oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.completed == widget.completed &&
        oldWidget.goal == widget.goal) {
      return;
    }
    _outgoingCompleted = oldWidget.completed;
    _outgoingGoal = oldWidget.goal;
    _flip.forward(from: 0);
  }

  @override
  void dispose() {
    _flip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _flip,
      builder: (context, _) {
        final outgoing = _outgoingCompleted;
        if (outgoing == null || !_flip.isAnimating) {
          return _count(context, widget.completed, widget.goal);
        }
        final raw = _flip.value;
        if (raw < 0.5) {
          final turn = Curves.easeIn.transform(raw / 0.5);
          return _turned(
            context,
            completed: outgoing,
            goal: _outgoingGoal,
            scale: 1 + 0.4 * turn,
            angle: turn * math.pi / 2,
          );
        }
        final turn = Curves.easeOut.transform((raw - 0.5) / 0.5);
        return _turned(
          context,
          completed: widget.completed,
          goal: widget.goal,
          scale: 1.4 - 0.4 * turn,
          angle: (turn - 1) * math.pi / 2,
        );
      },
    );
  }

  Widget _turned(
    BuildContext context, {
    required int completed,
    required int? goal,
    required double scale,
    required double angle,
  }) {
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.008)
        ..rotateY(angle)
        ..scaleByDouble(scale, scale, 1, 1),
      child: _count(context, completed, goal),
    );
  }

  Widget _count(BuildContext context, int completed, int? goal) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text.rich(
        TextSpan(
          text: '$completed',
          children: [
            if (goal != null)
              TextSpan(
                text: '/$goal',
                style: text.labelSmall?.copyWith(
                  color: palette.muted,
                  letterSpacing: 0,
                ),
              ),
          ],
        ),
        style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
      ),
    );
  }
}
