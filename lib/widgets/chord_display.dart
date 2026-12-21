import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import 'note_display.dart';

/// Studio OLED-style hero readout displaying the active chord (e.g. "Am (vi)"),
/// melody note, filter brightness bar, and compact secondary volume meter.
class ChordDisplay extends StatelessWidget {
  final String chordLabel;
  final double melodyFreq;
  final double filterBrightness;
  final double volume;
  final bool isArpeggio;
  final bool gate;

  const ChordDisplay({
    super.key,
    required this.chordLabel,
    required this.melodyFreq,
    required this.filterBrightness,
    required this.volume,
    required this.isArpeggio,
    required this.gate,
  });

  @override
  Widget build(BuildContext context) {
    final note = freqToNoteName(melodyFreq);
    final brightness = filterBrightness.clamp(0.0, 1.0);
    final vol = volume.clamp(0.0, 1.0);
    final accent = gate ? AppTheme.accent : AppTheme.textMuted;
    final textTheme = Theme.of(context).textTheme;

    // Split "Am (vi)" -> chord "Am" + roman "vi" for richer visual hierarchy.
    String mainChord = chordLabel;
    String? roman;
    final match = RegExp(r'^(.+?)\s*\((.+)\)$').firstMatch(chordLabel);
    if (match != null) {
      mainChord = match.group(1) ?? chordLabel;
      roman = match.group(2);
    }

    final statusLabel = !gate
        ? 'MUTED'
        : isArpeggio
            ? 'ARPEGGIO'
            : 'ACTIVE';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        borderRadius: AppTheme.roundedRadius,
        border: Border.all(
          color: gate
              ? AppTheme.accent.withValues(alpha: 0.45)
              : AppTheme.border,
          width: gate ? 1.3 : 1.0,
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gate
              ? [
                  AppTheme.accentDeep.withValues(alpha: 0.18),
                  AppTheme.surface,
                  const Color(0xFF0C121D),
                ]
              : const [
                  AppTheme.surface,
                  Color(0xFF0C111B),
                ],
        ),
        boxShadow: gate
            ? [
                BoxShadow(
                  color: AppTheme.accent.withValues(alpha: 0.12),
                  blurRadius: 24,
                  spreadRadius: -6,
                ),
              ]
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 10,
              children: [
                // Left: hero chord name + Roman numeral chip.
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 140),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: ScaleTransition(
                          scale: Tween<double>(begin: 0.94, end: 1.0)
                              .animate(anim),
                          child: child,
                        ),
                      ),
                      child: Text(
                        mainChord,
                        key: ValueKey(mainChord),
                        style: textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: gate ? AppTheme.textPrimary : AppTheme.textMuted,
                          height: 1.0,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                    if (roman != null) ...[
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          roman,
                          style: textTheme.titleSmall?.copyWith(
                            color: accent,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),

                // Right: melody note + Hz + status badge.
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.music_note_rounded,
                            size: 14,
                            color: accent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            note,
                            style: textTheme.titleSmall?.copyWith(
                              color: AppTheme.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${melodyFreq.toStringAsFixed(0)} Hz',
                            style: textTheme.labelSmall?.copyWith(
                              color: AppTheme.textMuted,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: gate
                                  ? AppTheme.accent
                                  : AppTheme.textMuted.withValues(alpha: 0.6),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            statusLabel,
                            style: textTheme.labelSmall?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Filter brightness meter (primary) + compact Vol readout (secondary).
            Row(
              children: [
                Text(
                  'FILTER',
                  style: textTheme.labelSmall?.copyWith(
                    color: AppTheme.textMuted,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: AnimatedFractionallySizedBox(
                        duration: const Duration(milliseconds: 60),
                        widthFactor: brightness,
                        heightFactor: 1.0,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            gradient: LinearGradient(
                              colors: gate
                                  ? const [
                                      Color(0xFF00838F),
                                      AppTheme.accent,
                                    ]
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
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 34,
                  child: Text(
                    '${(brightness * 100).toStringAsFixed(0)}%',
                    textAlign: TextAlign.right,
                    style: textTheme.labelSmall?.copyWith(
                      color: gate ? AppTheme.accent : AppTheme.textMuted,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 1,
                  height: 12,
                  color: AppTheme.border,
                ),
                const SizedBox(width: 12),
                Text(
                  'VOL ${(vol * 100).toStringAsFixed(0)}%',
                  style: textTheme.labelSmall?.copyWith(
                    color: AppTheme.textMuted.withValues(alpha: 0.72),
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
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
