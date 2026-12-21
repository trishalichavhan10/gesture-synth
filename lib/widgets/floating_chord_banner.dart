import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import 'note_display.dart';

/// Large floating Roman numeral + chord name (e.g. "IV" / "F") rendered in
/// the upper centre of the stage. On every chord change it pops in with a
/// scale/fade animation, holds briefly, then settles to low opacity so the
/// webcam stage stays unobstructed.
///
/// In Theremin mode, displays the live pitch note name and Hz instead.
class FloatingChordBanner extends StatefulWidget {
  final String chordLabel;
  final double melodyFreq;
  final bool gate;
  final bool isArpeggio;
  final bool isTheremin;

  const FloatingChordBanner({
    super.key,
    required this.chordLabel,
    required this.melodyFreq,
    required this.gate,
    required this.isArpeggio,
    this.isTheremin = false,
  });

  @override
  State<FloatingChordBanner> createState() => _FloatingChordBannerState();
}

class _FloatingChordBannerState extends State<FloatingChordBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    );

    _opacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.25, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 12,
      ),
      TweenSequenceItem(
        tween: ConstantTween(1.0),
        weight: 28,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 0.24)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 60,
      ),
    ]).animate(_controller);

    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.84, end: 1.05)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 16,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.05, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 18,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 0.96)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 66,
      ),
    ]).animate(_controller);

    _controller.value = 1.0;
  }

  @override
  void didUpdateWidget(covariant FloatingChordBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed = widget.chordLabel != oldWidget.chordLabel ||
        (widget.gate && !oldWidget.gate) ||
        widget.isTheremin != oldWidget.isTheremin;
    if (changed && !widget.isTheremin) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isTheremin) {
      final note = freqToNoteName(widget.melodyFreq);
      final accent = widget.gate ? AppTheme.accent : Colors.white;
      return IgnorePointer(
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 220),
          opacity: widget.gate ? 0.92 : 0.34,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                note,
                style: TextStyle(
                  fontSize: 80,
                  fontWeight: FontWeight.w800,
                  height: 0.95,
                  letterSpacing: -2.0,
                  color: accent,
                  shadows: [
                    Shadow(
                      color: AppTheme.accent.withValues(alpha: 0.5),
                      blurRadius: 28,
                    ),
                    const Shadow(
                      color: Colors.black54,
                      blurRadius: 16,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${widget.melodyFreq.toStringAsFixed(1)} Hz',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.85),
                  fontFeatures: const [FontFeature.tabularFigures()],
                  shadows: const [Shadow(color: Colors.black87, blurRadius: 10)],
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Parse "Am (vi)" -> chordName: "Am", roman: "vi"
    String chordName = widget.chordLabel;
    String roman = '';
    final match = RegExp(r'^(.+?)\s*\((.+)\)$').firstMatch(widget.chordLabel);
    if (match != null) {
      chordName = match.group(1) ?? widget.chordLabel;
      roman = match.group(2) ?? '';
    }

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return Opacity(
            opacity: _opacity.value.clamp(0.18, 1.0),
            child: Transform.scale(
              scale: _scale.value,
              child: child,
            ),
          );
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              roman.isNotEmpty ? roman : chordName,
              style: TextStyle(
                fontSize: 92,
                fontWeight: FontWeight.w800,
                height: 0.92,
                letterSpacing: -2.0,
                color: Colors.white,
                shadows: [
                  Shadow(
                    color: AppTheme.accent.withValues(alpha: 0.65),
                    blurRadius: 34,
                  ),
                  const Shadow(
                    color: Colors.black54,
                    blurRadius: 18,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  chordName,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: AppTheme.accentSoft,
                    shadows: const [
                      Shadow(color: Colors.black87, blurRadius: 12),
                    ],
                  ),
                ),
                if (widget.isArpeggio && widget.gate) ...[
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.accent.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: AppTheme.accent.withValues(alpha: 0.6),
                      ),
                    ),
                    child: const Text(
                      'ARP',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: AppTheme.accent,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
