import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../features/audio/chords.dart';

/// Suggests the next diatonic chord degree (1..7) in a classic progression.
int suggestNextChordDegree(int currentDegree, KeyMode mode) {
  if (mode == KeyMode.minor) {
    return switch (currentDegree) {
      1 => 6, // i -> VI
      2 => 5, // ii° -> v
      3 => 7, // III -> VII
      4 => 5, // iv -> v
      5 => 1, // v -> i
      6 => 7, // VI -> VII
      7 => 1, // VII -> i
      _ => 1,
    };
  }
  return switch (currentDegree) {
    1 => 4, // I -> IV
    2 => 5, // ii -> V
    3 => 6, // iii -> vi
    4 => 5, // IV -> V
    5 => 1, // V -> I
    6 => 4, // vi -> IV
    7 => 1, // vii° -> I
    _ => 1,
  };
}

/// Bottom row of 7 diatonic chord pads for the active key.
///
/// - Minimum height 64px (exceeds 56px touch target requirement).
/// - Horizontally scrollable on narrow phones, centred on wide laptops.
/// - Active pad is lit and enlarged; the suggested next chord carries a subtle
///   cyan outline.
class ChordPadsBar extends StatelessWidget {
  final MusicalKey musicalKey;
  final String activeChordLabel;
  final bool gate;
  final ValueChanged<ChordInfo>? onPadDown;
  final VoidCallback? onPadUp;

  const ChordPadsBar({
    super.key,
    required this.musicalKey,
    required this.activeChordLabel,
    required this.gate,
    this.onPadDown,
    this.onPadUp,
  });

  @override
  Widget build(BuildContext context) {
    final chords = buildDiatonicChords(musicalKey);
    var activeIndex =
        chords.indexWhere((c) => c.displayLabel == activeChordLabel);
    if (activeIndex < 0) activeIndex = 0;

    final nextDegree =
        suggestNextChordDegree(chords[activeIndex].degree, musicalKey.mode);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 560;
        final padWidth = isCompact ? 68.0 : 88.0;
        final padHeight = isCompact ? 64.0 : 70.0;

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: (constraints.maxWidth - 32).clamp(0.0, double.infinity),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < chords.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  _ChordPad(
                    chord: chords[i],
                    width: padWidth,
                    height: padHeight,
                    isActive: gate && i == activeIndex,
                    isSelected: !gate && i == activeIndex,
                    isNext: chords[i].degree == nextDegree,
                    onTapDown:
                        onPadDown != null ? () => onPadDown!(chords[i]) : null,
                    onTapUp: onPadUp,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ChordPad extends StatelessWidget {
  final ChordInfo chord;
  final double width;
  final double height;
  final bool isActive;
  final bool isSelected;
  final bool isNext;
  final VoidCallback? onTapDown;
  final VoidCallback? onTapUp;

  const _ChordPad({
    required this.chord,
    required this.width,
    required this.height,
    required this.isActive,
    required this.isSelected,
    required this.isNext,
    this.onTapDown,
    this.onTapUp,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = isActive
        ? AppTheme.accent
        : isNext
            ? AppTheme.accent.withValues(alpha: 0.48)
            : isSelected
                ? Colors.white.withValues(alpha: 0.32)
                : Colors.white.withValues(alpha: 0.14);

    return AnimatedScale(
      scale: isActive ? 1.09 : 1.0,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: onTapDown != null ? (_) => onTapDown!() : null,
        onTapUp: onTapUp != null ? (_) => onTapUp!() : null,
        onTapCancel: onTapUp,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          width: width,
          height: height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: borderColor,
              width: isActive ? 2.0 : (isNext ? 1.5 : 1.0),
            ),
            gradient: isActive
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppTheme.accent.withValues(alpha: 0.38),
                      AppTheme.accentDeep.withValues(alpha: 0.45),
                    ],
                  )
                : LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xCC121A28),
                      const Color(0xD90A0F1A),
                    ],
                  ),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: AppTheme.accent.withValues(alpha: 0.45),
                      blurRadius: 18,
                      spreadRadius: -2,
                    ),
                  ]
                : isNext
                    ? [
                        BoxShadow(
                          color: AppTheme.accent.withValues(alpha: 0.12),
                          blurRadius: 10,
                        ),
                      ]
                    : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                chord.roman,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isActive
                      ? Colors.white
                      : isNext
                          ? AppTheme.accent.withValues(alpha: 0.9)
                          : AppTheme.textMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                chord.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: isActive
                      ? Colors.white
                      : AppTheme.textPrimary.withValues(alpha: 0.92),
                ),
              ),
              if (isNext && !isActive)
                Container(
                  margin: const EdgeInsets.only(top: 3),
                  width: 14,
                  height: 2,
                  decoration: BoxDecoration(
                    color: AppTheme.accent.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
