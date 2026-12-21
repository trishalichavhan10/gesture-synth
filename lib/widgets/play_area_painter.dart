import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../features/audio/chords.dart';
import '../features/audio/scales.dart';
import 'note_display.dart';

/// Subtle translucent stage overlay for:
/// - Touch fallback (left half = chord selection, right half = melody + filter)
/// - Theremin view (continuous horizontal pitch guide & brightness gradient)
/// - Glowing multi-touch halos under every active pointer.
class PlayAreaPainter extends CustomPainter {
  final MusicalScale scale;
  final MusicalKey musicalKey;
  final List<Offset> touchPositions; // Normalized 0..1
  final String activeChordLabel;
  final bool gate;
  final bool dualZone;
  final bool isTheremin;
  final bool transparentBackground;

  const PlayAreaPainter({
    required this.scale,
    this.musicalKey = const MusicalKey(),
    this.touchPositions = const [],
    this.activeChordLabel = '',
    required this.gate,
    this.dualZone = true,
    this.isTheremin = false,
    this.transparentBackground = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    if (!transparentBackground) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF0E1D2E),
              Color(0xFF09111E),
              Color(0xFF05080F),
            ],
          ).createShader(rect),
      );
    }

    if (isTheremin) {
      _paintMelodyGrid(canvas, size, startX: 0, showTopBrightnessWash: true);
    } else if (dualZone && !transparentBackground) {
      _paintChordZones(canvas, size);
      _paintMelodyGrid(canvas, size, startX: size.width / 2);
      canvas.drawLine(
        Offset(size.width / 2, 0),
        Offset(size.width / 2, size.height),
        Paint()
          ..color = AppTheme.accent.withValues(alpha: 0.25)
          ..strokeWidth = 1.2,
      );
    } else if (dualZone) {
      // Very light divider over live video so overlays stay airy.
      canvas.drawLine(
        Offset(size.width / 2, 0),
        Offset(size.width / 2, size.height),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.12)
          ..strokeWidth = 1.0,
      );
    }

    // Glowing multi-touch halos.
    final glowColor = gate ? AppTheme.accent : AppTheme.textMuted;
    for (final touch in touchPositions) {
      final center = Offset(
        touch.dx.clamp(0.0, 1.0) * size.width,
        touch.dy.clamp(0.0, 1.0) * size.height,
      );
      canvas.drawCircle(
        center,
        52,
        Paint()
          ..shader = RadialGradient(
            colors: [
              glowColor.withValues(alpha: 0.45),
              glowColor.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: center, radius: 52)),
      );
      canvas.drawCircle(
        center,
        14,
        Paint()
          ..color = glowColor.withValues(alpha: 0.9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }
  }

  void _paintChordZones(Canvas canvas, Size size) {
    final halfW = size.width / 2;
    final chords = buildDiatonicChords(musicalKey);
    const bandCount = 6;
    final topInset = size.height * 0.16;
    final bottomInset = size.height * 0.24;
    final usableH = max(120.0, size.height - topInset - bottomInset);
    final bandH = usableH / bandCount;

    for (var i = 0; i < bandCount && i < chords.length; i++) {
      final chord = chords[i];
      final top = topInset + i * bandH;
      final isActive = gate && chord.displayLabel == activeChordLabel;
      if (isActive) {
        canvas.drawRect(
          Rect.fromLTWH(0, top, halfW, bandH),
          Paint()
            ..shader = LinearGradient(
              colors: [
                AppTheme.accent.withValues(alpha: 0.22),
                Colors.transparent,
              ],
            ).createShader(Rect.fromLTWH(0, top, halfW, bandH)),
        );
      }
      if (i > 0) {
        canvas.drawLine(
          Offset(16, top),
          Offset(halfW - 12, top),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.05)
            ..strokeWidth = 1.0,
        );
      }
    }
  }

  void _paintMelodyGrid(
    Canvas canvas,
    Size size, {
    required double startX,
    bool showTopBrightnessWash = false,
  }) {
    final width = size.width - startX;
    if (width <= 0) return;

    if (showTopBrightnessWash && !transparentBackground) {
      canvas.drawRect(
        Rect.fromLTWH(startX, 0, width, size.height),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppTheme.accent.withValues(alpha: 0.14),
              Colors.transparent,
            ],
            stops: const [0.0, 0.55],
          ).createShader(Rect.fromLTWH(startX, 0, width, size.height)),
      );
    }

    final degrees = musicalKey.mode.semitones;
    final octaves = isTheremin ? 3 : 2;
    final totalSteps = octaves * degrees.length;
    if (totalSteps <= 0) return;

    final stepW = width / totalSteps;
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: transparentBackground ? 0.08 : 0.05)
      ..strokeWidth = 1.0;
    final rootPaint = Paint()
      ..color = AppTheme.accent.withValues(alpha: transparentBackground ? 0.22 : 0.18)
      ..strokeWidth = 1.2;

    final labelStride = max(1, (36.0 / max(stepW, 1.0)).ceil());
    final rootMidiBase = (4 + 1) * 12 + musicalKey.root.semitoneOffset;

    for (var step = 0; step < totalSteps; step++) {
      final x = startX + step * stepW;
      final isOctaveRoot = step % degrees.length == 0;

      if (step > 0) {
        canvas.drawLine(
          Offset(x, 0),
          Offset(x, size.height),
          isOctaveRoot ? rootPaint : linePaint,
        );
      }

      if (isTheremin && (step % labelStride == 0 || step == totalSteps - 1)) {
        final octave = step ~/ degrees.length;
        final midi = rootMidiBase + octave * 12 + degrees[step % degrees.length];
        final note = freqToNoteName(midiToFreq(midi));

        final tp = TextPainter(
          text: TextSpan(
            text: note,
            style: TextStyle(
              color: isOctaveRoot
                  ? AppTheme.accent.withValues(alpha: 0.72)
                  : Colors.white.withValues(alpha: 0.34),
              fontSize: 10,
              fontWeight: isOctaveRoot ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        final labelX = (x + stepW / 2 - tp.width / 2)
            .clamp(startX + 4.0, max<double>(startX + 4.0, size.width - tp.width - 4.0))
            .toDouble();
        tp.paint(canvas, Offset(labelX, size.height * 0.72));
      }
    }
  }

  @override
  bool shouldRepaint(covariant PlayAreaPainter oldDelegate) {
    return oldDelegate.scale != scale ||
        oldDelegate.musicalKey != musicalKey ||
        oldDelegate.activeChordLabel != activeChordLabel ||
        oldDelegate.gate != gate ||
        oldDelegate.dualZone != dualZone ||
        oldDelegate.isTheremin != isTheremin ||
        oldDelegate.transparentBackground != transparentBackground ||
        !_sameOffsets(oldDelegate.touchPositions, touchPositions);
  }

  bool _sameOffsets(List<Offset> a, List<Offset> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
