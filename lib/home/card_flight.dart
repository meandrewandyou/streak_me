import 'package:material_ui/material_ui.dart';

/// Shrinks [child] from [from] into [to], the way a window minimizes into the Dock.
class CardFlight extends StatefulWidget {
  const CardFlight({
    super.key,
    required this.from,
    required this.to,
    required this.onDone,
    required this.child,
  });

  final Rect from;
  final Rect to;
  final VoidCallback onDone;
  final Widget child;

  static const duration = Duration(milliseconds: 310);

  @override
  State<CardFlight> createState() => _CardFlightState();
}

class _CardFlightState extends State<CardFlight>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flight;
  var _finished = false;

  @override
  void initState() {
    super.initState();
    _flight = AnimationController(vsync: this, duration: CardFlight.duration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _finish();
      })
      ..forward();
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _flight.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _flight,
        builder: (context, child) {
          final t = Curves.easeInCubic.transform(_flight.value);
          final scale = 1 + (0.05 - 1) * t;
          final center = Offset.lerp(widget.from.center, widget.to.center, t)!;
          final left = center.dx - widget.from.width * scale / 2;
          final top = center.dy - widget.from.height * scale / 2;
          final fade = t < 0.82 ? 1.0 : (1 - (t - 0.82) / 0.18).clamp(0.0, 1.0);
          return Stack(
            children: [
              Positioned(
                left: left,
                top: top,
                width: widget.from.width,
                height: widget.from.height,
                child: Opacity(
                  opacity: fade,
                  child: Transform.scale(
                    alignment: Alignment.topLeft,
                    scale: scale,
                    child: child,
                  ),
                ),
              ),
            ],
          );
        },
        child: widget.child,
      ),
    );
  }
}
