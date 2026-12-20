import 'dart:math' as math;

/// The widest a single column of cards or form fields grows. Past it the
/// column stays centred, so a landscape phone or tablet does not stretch it.
const singleColumnWidth = 600.0;

/// Side padding that centres content at most [maxWidth] wide inside
/// [available], keeping at least [minSide] on each side.
double centeredSide(
  double available, {
  double maxWidth = singleColumnWidth,
  double minSide = 16,
}) => math.max(minSide, (available - maxWidth) / 2);
