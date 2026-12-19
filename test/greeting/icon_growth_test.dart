import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streak_me/greeting/icon_art.dart';
import 'package:streak_me/greeting/icon_growth.dart';

void main() {
  test('the can is placed where the icon generator puts it', () {
    final placed = MatrixUtils.transformPoint(
      iconCanMatrix(),
      Offset(iconCanProbe.$1, iconCanProbe.$2),
    );
    expect(placed.dx, closeTo(iconCanProbeInTile.$1, 0.01));
    expect(placed.dy, closeTo(iconCanProbeInTile.$2, 0.01));
  });

  test('the last frame is the launcher icon', () {
    final frame = IconGrowthFrame.at(1);
    expect(frame.tileScale, closeTo(1, 1e-9));
    expect(frame.tileOpacity, 1);
    expect(frame.soilLift, 0);
    expect(frame.soilOpacity, 1);
    expect(frame.canShift, iconCanShift);
    expect(frame.canAngle, iconCanAngle);
    expect(frame.canOpacity, 1);
    expect(frame.stemGrowth, 1);
    expect(frame.leafGrowth, [1, 1, 1]);
    expect(frame.fallingDrops, isEmpty);
    expect(frame.restingDropsOpacity, 1);
  });

  test('the first frame is empty and water falls while the can pours', () {
    final first = IconGrowthFrame.at(0);
    expect(first.tileOpacity, 0);
    expect(first.stemGrowth, 0);
    expect(first.fallingDrops, isEmpty);

    final pouring = IconGrowthFrame.at(0.5);
    expect(pouring.canAngle, iconCanAngle);
    expect(pouring.fallingDrops, isNotEmpty);
    expect(pouring.stemGrowth, greaterThan(0));
  });
}
