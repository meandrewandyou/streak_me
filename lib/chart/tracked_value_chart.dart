import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streak_me/check_in/check_in_display.dart';
import 'package:streak_me/check_in/photo_view.dart';
import 'package:streak_me/l10n/l10n.dart';
import 'package:streak_me/streak/chart_days.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/streak/check_in_photo.dart';
import 'package:streak_me/theme.dart';
import 'package:streak_me/ui/calendar_text.dart';

const _yTickBreadth = 36.0;

const _xTickBreadth = 28.0;

const _plotHeight = 200.0;

class TrackedValueChart extends StatefulWidget {
  const TrackedValueChart({
    super.key,
    required this.valueName,
    required this.days,
    required this.checkIns,
    required this.photoDirectory,
  });

  final String valueName;
  final List<ChartDay> days;
  final List<CheckIn> checkIns;
  final Directory? photoDirectory;

  @override
  State<TrackedValueChart> createState() => _TrackedValueChartState();
}

class _TrackedValueChartState extends State<TrackedValueChart> {
  List<LineBarSpot>? _pressed;

  void _press(FlTouchEvent event, LineTouchResponse? response) {
    if (event is! FlTapUpEvent) return;
    final spots = response?.lineBarSpots;
    setState(() {
      if (spots == null || spots.isEmpty) {
        _pressed = null;
      } else {
        _pressed = spots;
      }
    });
  }

  Widget? _pointPopup(TextStyle label, StreakPalette palette) {
    final spots = _pressed;
    if (spots == null || spots.isEmpty) return null;
    final index = spots.first.x.round();
    if (index < 0 || index >= widget.days.length) return null;
    final day = widget.days[index].day;
    final pictures = [
      for (final checkIn in checkInPhotosOnDay(widget.checkIns, day))
        if (storedCheckInPhoto(
              checkIn,
              widget.photoDirectory,
              width: 88,
              height: 88,
              fit: BoxFit.cover,
              semanticLabel: context.l10n.checkInPhoto(
                formatDate(context.l10n, day),
              ),
            )
            case final picture?)
          (
            checkIn,
            CheckInPhotoButton(
              checkIn: checkIn,
              photoDirectory: widget.photoDirectory,
              child: picture,
            ),
          ),
    ];
    return Material(
      color: palette.sheetSolid,
      elevation: 0,
      borderRadius: const BorderRadius.all(Radius.circular(14)),
      child: Container(
        key: const Key('chartCheckInPopup'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          border: Border.all(color: palette.faint),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1F000000),
              blurRadius: 18,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _chartTooltipText(
                context.l10n,
                widget.days,
                widget.checkIns,
                widget.valueName,
                spots.first.x,
              ),
              style: label.copyWith(color: palette.ink),
              textWidthBasis: TextWidthBasis.longestLine,
            ),
            if (pictures.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  for (final (checkIn, picture) in pictures)
                    ClipRRect(
                      key: ValueKey('chart-photo-${checkIn.id}'),
                      borderRadius: const BorderRadius.all(Radius.circular(10)),
                      child: picture,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    final label = (Theme.of(context).textTheme.bodySmall ?? const TextStyle())
        .copyWith(color: palette.muted, fontWeight: FontWeight.w600);
    return SizedBox(
      key: const Key('trackedValueChart'),
      height: _plotHeight + _xTickBreadth,
      child: _ChartVerticalScroll(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final plotWidth = constraints.maxWidth - _yTickBreadth;
            final popup = _pointPopup(label, palette);
            return Stack(
              fit: StackFit.expand,
              children: [
                LineChart(
                  _trackedValueChartData(
                    context.l10n,
                    widget.days,
                    plotWidth,
                    label,
                    palette,
                    onPress: _press,
                    pressed: _pressed,
                  ),
                  duration: Duration.zero,
                  transformationConfig: const FlTransformationConfig(
                    scaleAxis: FlScaleAxis.horizontal,
                    panEnabled: true,
                    scaleEnabled: true,
                    maxScale: 8,
                  ),
                ),
                if (popup != null)
                  Positioned(top: 4, left: _yTickBreadth + 4, child: popup),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Forwards a one-finger vertical drag to the detail list.
///
/// The chart accepts its own scale gesture for pinch and pan, so that drag
/// would never reach the list. A second finger, or a horizontal drag, stays
/// with the chart.
class _ChartVerticalScroll extends StatefulWidget {
  const _ChartVerticalScroll({required this.child});

  final Widget child;

  @override
  State<_ChartVerticalScroll> createState() => _ChartVerticalScrollState();
}

class _ChartVerticalScrollState extends State<_ChartVerticalScroll> {
  final _pointers = <int>{};
  int? _leader;
  Offset? _origin;
  var _vertical = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _end,
      onPointerCancel: _end,
      child: widget.child,
    );
  }

  void _down(PointerDownEvent event) {
    _pointers.add(event.pointer);
    if (_pointers.length == 1) {
      _leader = event.pointer;
      _origin = event.position;
      _vertical = false;
      return;
    }
    _vertical = false;
  }

  void _move(PointerMoveEvent event) {
    if (_pointers.length != 1 || event.pointer != _leader) return;
    final origin = _origin;
    if (origin == null) return;
    if (!_vertical) {
      final moved = event.position - origin;
      if (moved.distance < 18 || moved.dy.abs() <= moved.dx.abs()) return;
      _vertical = true;
    }
    final position = Scrollable.maybeOf(context)?.position;
    if (position == null || !position.hasContentDimensions) return;
    final next = (position.pixels - event.delta.dy).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    position.jumpTo(next.toDouble());
  }

  void _end(PointerEvent event) {
    _pointers.remove(event.pointer);
    if (_pointers.isNotEmpty) return;
    _leader = null;
    _origin = null;
    _vertical = false;
  }
}

LineChartData _trackedValueChartData(
  AppLocalizations l10n,
  List<ChartDay> days,
  double plotWidth,
  TextStyle label,
  StreakPalette palette, {
  required void Function(FlTouchEvent event, LineTouchResponse? response)
  onPress,
  List<LineBarSpot>? pressed,
}) {
  final scale = _chartYScale(days);
  final last = (days.length - 1).toDouble();
  final labeled = _labeledDayIndexes(l10n, days, plotWidth, label);
  return LineChartData(
    minX: -0.45,
    maxX: last + 0.45,
    minY: scale.$1,
    maxY: scale.$2,
    backgroundColor: const Color(0x00000000),
    gridData: FlGridData(
      show: true,
      drawVerticalLine: false,
      horizontalInterval: scale.$3,
      getDrawingHorizontalLine: (value) =>
          FlLine(color: palette.faint, strokeWidth: 1, dashArray: const [4, 4]),
    ),
    borderData: FlBorderData(show: false),
    showingTooltipIndicators: [
      if (pressed != null && pressed.isNotEmpty)
        ShowingTooltipIndicators(pressed),
    ],
    lineTouchData: LineTouchData(
      handleBuiltInTouches: false,
      touchCallback: onPress,
      touchSpotThreshold: 18,
      distanceCalculator: (touch, spot) => (touch - spot).distance,
      getTouchedSpotIndicator: (bar, indexes) => [
        for (final _ in indexes)
          TouchedSpotIndicatorData(
            FlLine(
              color: palette.accent.withValues(alpha: 0.4),
              strokeWidth: 1.5,
              dashArray: const [3, 3],
            ),
            FlDotData(
              getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
                radius: 7,
                color: palette.accent,
                strokeWidth: 3,
                strokeColor: palette.sheetSolid,
              ),
            ),
          ),
      ],
      touchTooltipData: LineTouchTooltipData(
        tooltipBorderRadius: const BorderRadius.all(Radius.circular(12)),
        tooltipPadding: EdgeInsets.zero,
        maxContentWidth: 200,
        fitInsideHorizontally: true,
        fitInsideVertically: true,
        getTooltipColor: (spot) => const Color(0x00000000),
        getTooltipItems: (spots) => [for (final _ in spots) null],
      ),
    ),
    clipData: const FlClipData.all(),
    titlesData: FlTitlesData(
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: _yTickBreadth,
          interval: scale.$3,
          getTitlesWidget: (value, meta) => Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              _chartAxisNumber(value),
              style: label,
              textAlign: TextAlign.right,
            ),
          ),
        ),
      ),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: _xTickBreadth,
          interval: 1,
          minIncluded: false,
          maxIncluded: false,
          getTitlesWidget: (value, meta) =>
              _chartDayTitle(l10n, days, labeled, value, label),
        ),
      ),
    ),
    lineBarsData: [
      LineChartBarData(
        spots: [
          for (var index = 0; index < days.length; index++)
            if (days[index].total != null)
              FlSpot(index.toDouble(), days[index].total!.toDouble()),
        ],
        color: palette.accent,
        barWidth: 3,
        isCurved: true,
        curveSmoothness: 0.25,
        preventCurveOverShooting: true,
        isStrokeCapRound: true,
        isStrokeJoinRound: true,
        belowBarData: BarAreaData(
          show: true,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              palette.accent.withValues(alpha: 0.28),
              palette.accent.withValues(alpha: 0),
            ],
          ),
        ),
        showingIndicators: [
          if (pressed != null)
            for (final spot in pressed) spot.spotIndex,
        ],
        dotData: FlDotData(
          getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
            radius: 4,
            color: palette.accent,
            strokeWidth: 2,
            strokeColor: palette.sheetSolid,
          ),
        ),
      ),
    ],
  );
}

String _chartTooltipText(
  AppLocalizations l10n,
  List<ChartDay> days,
  List<CheckIn> checkIns,
  String valueName,
  double spotX,
) {
  final index = spotX.round();
  if (index < 0 || index >= days.length) return '';
  final day = days[index];
  final logged = [
    for (final checkIn in checkIns)
      if (checkIn.value != null &&
          sameCalendarDay(checkIn.calendarDay, day.day))
        checkIn,
  ]..sort((a, b) => a.indexWithinDay.compareTo(b.indexWithinDay));
  final lines = <String>[formatDate(l10n, day.day)];
  for (final checkIn in logged) {
    lines.add('${_chartAxisNumber(checkIn.value!.toDouble())} $valueName');
  }
  final total = day.total;
  if (logged.length > 1 && total != null) {
    lines.add(
      l10n.chartTotal('${_chartAxisNumber(total.toDouble())} $valueName'),
    );
  }
  return lines.join('\n');
}

/// Lowest tick, highest tick, and the step between them.
(double, double, double) _chartYScale(List<ChartDay> days) {
  double? low;
  double? high;
  for (final day in days) {
    final total = day.total;
    if (total == null) continue;
    final value = total.toDouble();
    low = low == null || value < low ? value : low;
    high = high == null || value > high ? value : high;
  }
  var min = low ?? 0;
  var max = high ?? 0;
  if (min > 0) min = 0;
  if (max < 0) max = 0;
  if (min == max) {
    max = min + 1;
  }
  final step = _niceStep(max - min);
  var niceMin = (min / step).floor() * step;
  var niceMax = (max / step).ceil() * step;
  if ((high ?? min) >= niceMax) niceMax += step;
  if ((low ?? max) <= niceMin && niceMin != 0) niceMin -= step;
  if (niceMax == niceMin) niceMax = niceMin + step;
  return (niceMin, niceMax, step);
}

double _niceStep(double span) {
  final raw = span / 4;
  if (raw <= 0) return 1;
  var magnitude = 1.0;
  if (raw < 1) {
    while (magnitude > raw) {
      magnitude /= 10;
    }
  } else {
    while (magnitude * 10 <= raw) {
      magnitude *= 10;
    }
  }
  final residual = raw / magnitude;
  final nice = residual <= 1
      ? 1
      : residual <= 2
      ? 2
      : residual <= 5
      ? 5
      : 10;
  return nice * magnitude;
}

Set<int> _labeledDayIndexes(
  AppLocalizations l10n,
  List<ChartDay> days,
  double plotWidth,
  TextStyle label,
) {
  final count = days.length;
  if (count <= 1) return {0};
  final labelWidth = _widestDayLabel(l10n, days, label) + 8;
  final width = plotWidth.isFinite && plotWidth > 0 ? plotWidth : labelWidth;
  final gap = width / (count - 1 + 0.9);
  if (gap >= labelWidth) {
    return {for (var index = 0; index < count; index++) index};
  }
  final step = (labelWidth / gap).ceil().clamp(1, count);
  final labeled = <int>[];
  for (var index = 0; index < count; index += step) {
    labeled.add(index);
  }
  if (labeled.last != count - 1) {
    if (count - 1 - labeled.last < step) {
      labeled[labeled.length - 1] = count - 1;
    } else {
      labeled.add(count - 1);
    }
  }
  return labeled.toSet();
}

double _widestDayLabel(
  AppLocalizations l10n,
  List<ChartDay> days,
  TextStyle label,
) {
  var widest = 0.0;
  for (final day in days) {
    final painter = TextPainter(
      text: TextSpan(text: shortDay(l10n, day.day), style: label),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    if (painter.width > widest) widest = painter.width;
  }
  return widest;
}

Widget _chartDayTitle(
  AppLocalizations l10n,
  List<ChartDay> days,
  Set<int> labeled,
  double value,
  TextStyle label,
) {
  final index = value.round();
  if ((value - index).abs() > 0.05 || !labeled.contains(index)) {
    return const SizedBox.shrink();
  }
  if (index < 0 || index >= days.length) return const SizedBox.shrink();
  return Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(shortDay(l10n, days[index].day), style: label),
  );
}

String _chartAxisNumber(double value) {
  final nearest = value.roundToDouble();
  if ((value - nearest).abs() < 0.001) return nearest.toInt().toString();
  return value.toStringAsFixed(1);
}
