import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../features/tracking/hand_frame.dart';

/// Paints a glowing 21-point MediaPipe hand skeleton, radiant palm orb, and an
/// optional small role badge near the wrist (e.g. "Chords" or "Melody").
///
/// Converts pure-Dart [Point<double>] coordinates to [Offset] only at draw time.
class HandOverlayPainter extends CustomPainter {
  static const List<(int, int)> bonePairs = [
    // Thumb
    (0, 1), (1, 2), (2, 3), (3, 4),
    // Index
    (0, 5), (5, 6), (6, 7), (7, 8),
    // Middle
    (5, 9), (9, 10), (10, 11), (11, 12),
    // Ring
    (9, 13), (13, 14), (14, 15), (15, 16),
    // Pinky + palm base
    (13, 17), (17, 18), (18, 19), (19, 20), (0, 17),
  ];

  final HandFrame? frame;
  final bool gate;
  final Color accentColor;
  final String? label;

  const HandOverlayPainter({
    required this.frame,
    required this.gate,
    this.accentColor = AppTheme.accent,
    this.label,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final hand = frame;
    if (hand == null || hand.pts.length < HandFrame.landmarkCount) return;

    Offset toOffset(Point<double> p) =>
        Offset(p.x * size.width, p.y * size.height);

    final color = gate ? accentColor : AppTheme.textMuted;

    // Outer neon bloom along bones.
    final glowPaint = Paint()
      ..color = color.withValues(alpha: gate ? 0.36 : 0.14)
      ..strokeWidth = 7.5
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

    final bonePaint = Paint()
      ..color = color.withValues(alpha: gate ? 0.92 : 0.55)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    for (final (a, b) in bonePairs) {
      final pA = toOffset(hand.pts[a]);
      final pB = toOffset(hand.pts[b]);
      canvas.drawLine(pA, pB, glowPaint);
      canvas.drawLine(pA, pB, bonePaint);
    }

    // Joints + brighter fingertip halos.
    const tipSet = {4, 8, 12, 16, 20};
    final jointGlow = Paint()
      ..color = color.withValues(alpha: gate ? 0.40 : 0.12)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    final jointCore = Paint()
      ..color = gate ? Colors.white : AppTheme.textMuted
      ..style = PaintingStyle.fill;
    final jointRing = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    for (var i = 0; i < hand.pts.length; i++) {
      final pt = toOffset(hand.pts[i]);
      final isTip = tipSet.contains(i);
      if (isTip) {
        canvas.drawCircle(pt, 9.0, jointGlow);
      }
      canvas.drawCircle(pt, isTip ? 5.2 : 3.8, jointRing);
      canvas.drawCircle(pt, isTip ? 2.4 : 1.5, jointCore);
    }

    // Radiant orb at landmark 9 (palm centre).
    final palmOffset = toOffset(hand.pts[HandFrame.palmCentreIndex]);
    canvas.drawCircle(
      palmOffset,
      46,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: gate ? 0.45 : 0.16),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: palmOffset, radius: 46)),
    );
    canvas.drawCircle(
      palmOffset,
      14,
      Paint()
        ..color = color.withValues(alpha: gate ? 0.32 : 0.12)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      palmOffset,
      14,
      Paint()
        ..color = color.withValues(alpha: gate ? 0.9 : 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    canvas.drawCircle(
      palmOffset,
      4.5,
      Paint()..color = gate ? Colors.white : AppTheme.textMuted,
    );

    // Optional small wrist label pill ("Chords" / "Melody").
    final badgeText = label;
    if (badgeText != null && badgeText.isNotEmpty) {
      final wristOffset = toOffset(hand.pts[HandFrame.wristIndex]);
      final tp = TextPainter(
        text: TextSpan(
          text: badgeText,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      const padX = 8.0;
      const padY = 4.0;
      final pillW = tp.width + padX * 2;
      final pillH = tp.height + padY * 2;
      final left = (wristOffset.dx - pillW / 2)
          .clamp(8.0, max<double>(8.0, size.width - pillW - 8.0))
          .toDouble();
      final top = (wristOffset.dy + 14.0)
          .clamp(8.0, max<double>(8.0, size.height - pillH - 8.0))
          .toDouble();

      final pillRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, pillW, pillH),
        const Radius.circular(999),
      );
      canvas.drawRRect(
        pillRect,
        Paint()..color = const Color(0xCC070B14),
      );
      canvas.drawRRect(
        pillRect,
        Paint()
          ..color = color.withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
      tp.paint(canvas, Offset(left + padX, top + padY));
    }
  }

  @override
  bool shouldRepaint(covariant HandOverlayPainter oldDelegate) {
    return oldDelegate.frame != frame ||
        oldDelegate.gate != gate ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.label != label;
  }
}
