import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

const List<String> _noteNames = [
  'C',
  'C#',
  'D',
  'D#',
  'E',
  'F',
  'F#',
  'G',
  'G#',
  'A',
  'A#',
  'B',
];

/// Converts a frequency in Hz to the nearest equal-temperament note name (A4 = 440 Hz).
String freqToNoteName(double freq) {
  if (!freq.isFinite || freq <= 0) return '--';
  final midi = (69 + 12 * (log(freq / 440.0) / ln2)).round();
  final note = _noteNames[((midi % 12) + 12) % 12];
  final octave = (midi / 12).floor() - 1;
  return '$note$octave';
}

/// Large readable card highlighting note name, frequency, and vibrato depth,
/// with a compact secondary volume indicator.
class NoteDisplay extends StatelessWidget {
  final double freq;
  final double volume;
  final double maxVolume;
  final double vibratoDepth;
  final bool gate;

  const NoteDisplay({
    super.key,
    required this.freq,
    required this.volume,
    this.vibratoDepth = 0.0,
    required this.gate,
    this.maxVolume = 0.6,
  });

  @override
  Widget build(BuildContext context) {
    final note = freqToNoteName(freq);
    final volLevel = maxVolume > 0 ? (volume / maxVolume).clamp(0.0, 1.0) : 0.0;
    final vibLevel = vibratoDepth.clamp(0.0, 1.0);
    final accent = gate ? AppTheme.accent : Colors.grey;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      note,
                      style: textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: accent,
                        height: 1.0,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${freq.toStringAsFixed(1)} Hz',
                      style: textTheme.titleMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.72),
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Vib ${(vibLevel * 100).toStringAsFixed(0)}%',
                      style: textTheme.titleSmall?.copyWith(
                        color: accent.withValues(alpha: gate ? 0.95 : 0.7),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Text(
                        gate ? 'ACTIVE' : 'MUTED',
                        style: textTheme.labelMedium?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            // Primary modulation meter: Vibrato depth (palm Y).
            Container(
              height: 10,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(999),
              ),
              clipBehavior: Clip.antiAlias,
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: vibLevel,
                  heightFactor: 1.0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      gradient: LinearGradient(
                        colors: gate
                            ? const [Color(0xFF0097A7), AppTheme.accent]
                            : [
                                Colors.grey.shade700,
                                Colors.grey.shade500,
                              ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            // Compact secondary volume readout (hand open/closed).
            Row(
              children: [
                Text(
                  'Vol ${(volLevel * 100).toStringAsFixed(0)}%',
                  style: textTheme.labelSmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.55),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: volLevel,
                        heightFactor: 1.0,
                        child: ColoredBox(
                          color: Colors.white.withValues(alpha: gate ? 0.55 : 0.25),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
