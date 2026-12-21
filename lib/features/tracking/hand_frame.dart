import 'dart:math';

/// 21 MediaPipe hand landmarks using pure-Dart [Point<double>] coordinates.
///
/// Normalized 0..1 (x right, y down).
/// Index 0 = wrist, 9 = palm centre, fingertips = 4, 8, 12, 16, 20.
class HandFrame {
  static const int landmarkCount = 21;
  static const int wristIndex = 0;
  static const int palmCentreIndex = 9;
  static const int thumbTipIndex = 4;
  static const List<int> fingerTipIndices = [8, 12, 16, 20];

  final List<Point<double>> pts;

  const HandFrame(this.pts);

  /// Builds a synthetic 21-landmark hand centred around [palm].
  ///
  /// The wrist sits below the palm and fingers extend upward when [open] is
  /// true; when [open] is false, fingertips sit close to the palm (a fist).
  /// Relative geometry is intentionally not clamped to 0..1 so dragging to the
  /// top or bottom edge preserves hand openness and palm size.
  factory HandFrame.synthetic(Point<double> palm, {bool open = true}) {
    const palmSize = 0.14;
    final px = palm.x;
    final py = palm.y;

    final wrist = Point<double>(px, py + palmSize);
    final palmCentre = Point<double>(px, py);

    // Extension above palm centre: open ≈ 2.0 * palmSize from wrist -> openness 1.0,
    // closed ≈ palmSize from wrist -> openness 0.0.
    final tipYOffset = open ? -0.145 : 0.008;
    final midYOffset = open ? -0.095 : 0.025;
    final mcpYOffset = -0.02;

    final pts = List<Point<double>>.filled(landmarkCount, palmCentre);
    pts[wristIndex] = wrist;

    // Thumb (1..4)
    pts[1] = Point<double>(px - 0.04, py + 0.09);
    pts[2] = Point<double>(px - 0.075, py + 0.05);
    pts[3] = Point<double>(px - (open ? 0.11 : 0.05), py + (open ? 0.01 : 0.03));
    pts[4] = Point<double>(px - (open ? 0.14 : 0.025), py + (open ? -0.02 : 0.02));

    // Index (5..8)
    pts[5] = Point<double>(px - 0.045, py + mcpYOffset);
    pts[6] = Point<double>(px - 0.05, py + (open ? -0.065 : 0.005));
    pts[7] = Point<double>(px - 0.052, py + midYOffset);
    pts[8] = Point<double>(px - 0.054, py + tipYOffset + (open ? 0.01 : 0.0));

    // Middle (9..12)
    pts[9] = palmCentre;
    pts[10] = Point<double>(px, py + (open ? -0.07 : 0.005));
    pts[11] = Point<double>(px, py + midYOffset - (open ? 0.01 : 0.0));
    pts[12] = Point<double>(px, py + tipYOffset - (open ? 0.01 : 0.0));

    // Ring (13..16)
    pts[13] = Point<double>(px + 0.04, py + mcpYOffset + 0.01);
    pts[14] = Point<double>(px + 0.045, py + (open ? -0.06 : 0.005));
    pts[15] = Point<double>(px + 0.047, py + midYOffset);
    pts[16] = Point<double>(px + 0.049, py + tipYOffset + (open ? 0.01 : 0.0));

    // Pinky (17..20)
    pts[17] = Point<double>(px + 0.08, py + mcpYOffset + 0.025);
    pts[18] = Point<double>(px + 0.085, py + (open ? -0.045 : 0.015));
    pts[19] = Point<double>(px + 0.088, py + (open ? -0.075 : 0.025));
    pts[20] = Point<double>(px + 0.09, py + tipYOffset + (open ? 0.03 : 0.0));

    return HandFrame(pts);
  }
}
