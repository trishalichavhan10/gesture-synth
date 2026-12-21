import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../features/audio/waveforms.dart';

/// Frameless glowing waveform ribbon floating over the video stage,
/// reacting in real time to the audio output level.
class WaveformVisualizer extends StatelessWidget {
  final SynthWaveform waveform;
  final double level; // 0..1
  final bool gate;
  final double phase;

  const WaveformVisualizer({
    super.key,
    required this.waveform,
    required this.level,
    required this.gate,
    required this.phase,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        height: 54,
        width: double.infinity,
        child: CustomPaint(
          painter: _WaveformRibbonPainter(
            waveform: waveform,
            level: level.clamp(0.0, 1.0),
            gate: gate,
            phase: phase,
          ),
        ),
      ),
    );
  }
}

class _WaveformRibbonPainter extends CustomPainter {
  final SynthWaveform waveform;
  final double level;
  final bool gate;
  final double phase;

  const _WaveformRibbonPainter({
    required this.waveform,
    required this.level,
    required this.gate,
    required this.phase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height / 2;
    final activeLevel = gate ? max(0.14, level) : 0.04;
    final amp = (size.height * 0.40) * activeLevel.clamp(0.04, 1.0);
    final color = gate ? AppTheme.accent : Colors.white.withValues(alpha: 0.45);

    double shapeAt(double angle) => switch (waveform) {
          SynthWaveform.sine => sin(angle),
          SynthWaveform.square => sin(angle) >= 0 ? 0.85 : -0.85,
          SynthWaveform.saw => 2.0 * ((angle / (2.0 * pi)) % 1.0) - 1.0,
          SynthWaveform.triangle =>
            2.0 * (2.0 * ((angle / (2.0 * pi)) % 1.0) - 1.0).abs() - 1.0,
        };

    const samples = 128;
    const cycles = 4.5;

    final primaryPath = Path();
    final echoPath = Path();
    final fillPath = Path()..moveTo(0, midY);

    for (var i = 0; i <= samples; i++) {
      final t = i / samples;
      // Taper edges gently to zero so the ribbon floats organically over video.
      final window = sin(t * pi);
      final angle = t * cycles * 2.0 * pi + phase;
      final primaryY = midY - shapeAt(angle) * amp * window;
      final echoY = midY - shapeAt(angle - 0.55) * amp * 0.65 * window;
      final x = t * size.width;

      if (i == 0) {
        primaryPath.moveTo(x, primaryY);
        echoPath.moveTo(x, echoY);
      } else {
        primaryPath.lineTo(x, primaryY);
        echoPath.lineTo(x, echoY);
      }
      fillPath.lineTo(x, primaryY);
    }

    fillPath
      ..lineTo(size.width, midY)
      ..close();

    // Soft glowing ribbon fill.
    if (gate) {
      canvas.drawPath(
        fillPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              AppTheme.accentDeep.withValues(alpha: 0.0),
              AppTheme.accent.withValues(alpha: 0.22 * activeLevel),
              AppTheme.accentSoft.withValues(alpha: 0.26 * activeLevel),
              AppTheme.accent.withValues(alpha: 0.22 * activeLevel),
              AppTheme.accentDeep.withValues(alpha: 0.0),
            ],
          ).createShader(Offset.zero & size),
      );
    }

    // Secondary harmonic ribbon trail.
    canvas.drawPath(
      echoPath,
      Paint()
        ..color = AppTheme.accentDeep.withValues(alpha: gate ? 0.45 : 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );

    // Wide blurred neon halo.
    if (gate) {
      canvas.drawPath(
        primaryPath,
        Paint()
          ..color = color.withValues(alpha: 0.42)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8.0
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
    }

    // Crisp luminous ribbon core.
    canvas.drawPath(
      primaryPath,
      Paint()
        ..shader = LinearGradient(
          colors: gate
              ? [
                  AppTheme.accent.withValues(alpha: 0.15),
                  AppTheme.accentSoft,
                  Colors.white,
                  AppTheme.accentSoft,
                  AppTheme.accent.withValues(alpha: 0.15),
                ]
              : [
                  Colors.white.withValues(alpha: 0.05),
                  Colors.white.withValues(alpha: 0.35),
                  Colors.white.withValues(alpha: 0.05),
                ],
        ).createShader(Offset.zero & size)
        ..style = PaintingStyle.stroke
        ..strokeWidth = gate ? 2.6 : 1.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _WaveformRibbonPainter oldDelegate) {
    return oldDelegate.waveform != waveform ||
        oldDelegate.level != level ||
        oldDelegate.gate != gate ||
        oldDelegate.phase != phase;
  }
}
