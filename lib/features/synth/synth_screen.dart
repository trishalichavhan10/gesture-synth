import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../widgets/chord_pads_bar.dart';
import '../../widgets/floating_chord_banner.dart';
import '../../widgets/hand_overlay_painter.dart';
import '../../widgets/play_area_painter.dart';
import '../../widgets/stage_sheets.dart';
import '../../widgets/waveform_visualizer.dart';
import '../../widgets/webcam_preview.dart';
import '../audio/chords.dart';
import 'synth_controller.dart';
import 'synth_state.dart';

enum _StageView { chords, theremin }

class SynthScreen extends ConsumerStatefulWidget {
  const SynthScreen({super.key});

  @override
  ConsumerState<SynthScreen> createState() => _SynthScreenState();
}

class _SynthScreenState extends ConsumerState<SynthScreen> {
  final Map<int, Offset> _activePointers = {};
  _StageView _stageView = _StageView.chords;
  int? _heldPadDegree;

  void _syncTouchPointers(Size size, SynthController controller) {
    if (size.width <= 0 || size.height <= 0) return;

    Point<double>? leftPalm;
    Point<double>? rightPalm;

    if (_stageView == _StageView.theremin) {
      // Theremin view: entire stage drives melody pitch (X) and filter (Y).
      if (_activePointers.isNotEmpty) {
        final pos = _activePointers.values.last;
        final nx = (pos.dx / size.width).clamp(0.0, 1.0);
        final ny = (pos.dy / size.height).clamp(0.0, 1.0);
        // Map full screen X (0..1) into controller's right-half melody range (0.5..1.0).
        rightPalm = Point<double>(0.5 + nx * 0.5, ny);
        leftPalm = const Point<double>(0.25, 0.5);
      }
      controller.updateTouchHands(leftPalm: leftPalm, rightPalm: rightPalm);
      return;
    }

    for (final pos in _activePointers.values) {
      final nx = (pos.dx / size.width).clamp(0.0, 1.0);
      final ny = (pos.dy / size.height).clamp(0.0, 1.0);
      if (nx < 0.5) {
        leftPalm = Point<double>(nx, ny);
      } else {
        rightPalm = Point<double>(nx, ny);
      }
    }

    if (leftPalm == null && _heldPadDegree != null) {
      final y = ((_heldPadDegree! - 0.5) / 6.0).clamp(0.0, 0.99);
      leftPalm = Point<double>(0.25, y);
    }

    controller.updateTouchHands(leftPalm: leftPalm, rightPalm: rightPalm);
  }

  void _handlePadDown(ChordInfo chord, SynthController controller) {
    final mappedDegree = chord.degree.clamp(1, 6);
    setState(() => _heldPadDegree = mappedDegree);
    final y = ((mappedDegree - 0.5) / 6.0).clamp(0.0, 0.99);
    controller.updateTouchHands(leftPalm: Point<double>(0.25, y));
  }

  void _handlePadUp(SynthController controller) {
    if (_heldPadDegree == null) return;
    setState(() => _heldPadDegree = null);
    controller.updateTouchHands(leftPalm: null);
  }

  void _showErrorSnackBar(SynthState next, SynthController controller) {
    final message = next.errorMessage;
    if (message == null) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 5),
        showCloseIcon: true,
        action: next.cameraPermissionDenied
            ? SnackBarAction(
                label: 'Open settings',
                onPressed: controller.openCameraSettings,
              )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(synthControllerProvider);
    final controller = ref.read(synthControllerProvider.notifier);

    ref.listen<SynthState>(synthControllerProvider, (previous, next) {
      if (!mounted) return;
      if (next.errorMessage != null &&
          next.errorMessage != previous?.errorMessage) {
        _showErrorSnackBar(next, controller);
      } else if (next.errorMessage == null && previous?.errorMessage != null) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
      }
      if (!next.isRunning &&
          (_activePointers.isNotEmpty || _heldPadDegree != null)) {
        setState(() {
          _activePointers.clear();
          _heldPadDegree = null;
        });
      }
    });

    final isTouch = state.inputMode == InputMode.touch;
    final isWebcam = state.inputMode == InputMode.webcam;
    final isTheremin = _stageView == _StageView.theremin;
    final showIdleHint = !state.isRunning ||
        state.detectedHandCount == 0 ||
        (state.detectedHandCount == 1 && !isTheremin);

    final idleHint = !state.isRunning
        ? (isWebcam
            ? 'Tap Start & allow webcam'
            : isTouch
                ? 'Tap Start, then drag or tap pads'
                : 'Tap Start to begin')
        : state.detectedHandCount == 1
            ? 'Show your other hand for melody'
            : isTheremin
                ? (isTouch
                    ? 'Glide across screen for pitch & filter'
                    : 'Move your hand to play Theremin')
                : (isTouch
                    ? 'Left: chord  •  Right: melody'
                    : 'Show your hands to play');

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final stageSize = Size(constraints.maxWidth, constraints.maxHeight);
          final touchPoints = [
            for (final pos in _activePointers.values)
              if (stageSize.width > 0 && stageSize.height > 0)
                Offset(
                  (pos.dx / stageSize.width).clamp(0.0, 1.0),
                  (pos.dy / stageSize.height).clamp(0.0, 1.0),
                ),
          ];

          return Stack(
            fit: StackFit.expand,
            children: [
              // Layer 0: Full-screen mirrored webcam video (or dark studio stage).
              if (isWebcam)
                const WebcamPreview()
              else
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(0.0, -0.35),
                      radius: 1.15,
                      colors: [
                        Color(0xFF102438),
                        Color(0xFF090F1A),
                        Color(0xFF04060B),
                      ],
                    ),
                  ),
                ),

              // Layer 1: Darkening scrim for high overlay readability.
              const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xA604060B),
                        Color(0x4204060B),
                        Color(0x3804060B),
                        Color(0xC204060B),
                      ],
                      stops: [0.0, 0.24, 0.62, 1.0],
                    ),
                  ),
                ),
              ),

              // Layer 2: Interactive stage surface + glowing hand skeleton.
              Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: isTouch
                    ? (e) {
                        setState(
                          () => _activePointers[e.pointer] = e.localPosition,
                        );
                        _syncTouchPointers(stageSize, controller);
                      }
                    : null,
                onPointerMove: isTouch
                    ? (e) {
                        setState(
                          () => _activePointers[e.pointer] = e.localPosition,
                        );
                        _syncTouchPointers(stageSize, controller);
                      }
                    : null,
                onPointerUp: isTouch
                    ? (e) {
                        setState(() => _activePointers.remove(e.pointer));
                        _syncTouchPointers(stageSize, controller);
                      }
                    : null,
                onPointerCancel: isTouch
                    ? (e) {
                        setState(() => _activePointers.remove(e.pointer));
                        _syncTouchPointers(stageSize, controller);
                      }
                    : null,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(
                      painter: PlayAreaPainter(
                        scale: state.scale,
                        musicalKey: state.musicalKey,
                        touchPositions: touchPoints,
                        activeChordLabel: state.chordLabel,
                        gate: state.params.gate,
                        dualZone: isTouch && !isTheremin,
                        isTheremin: isTheremin,
                        transparentBackground: true,
                      ),
                    ),
                    if (state.chordHand != null)
                      CustomPaint(
                        painter: HandOverlayPainter(
                          frame: state.chordHand,
                          gate: state.params.gate,
                          accentColor: AppTheme.accent,
                          label: 'Chords',
                        ),
                      ),
                    if (state.melodyHand != null)
                      CustomPaint(
                        painter: HandOverlayPainter(
                          frame: state.melodyHand,
                          gate: state.params.gate,
                          accentColor: AppTheme.melodyAccent,
                          label: 'Melody',
                        ),
                      ),
                  ],
                ),
              ),

              // Layer 3: Slim floating top bar with tabs.
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  bottom: false,
                  child: _SlimTopBar(
                    isRunning: state.isRunning,
                    stageView: _stageView,
                    keyBadge: state.musicalKey.label,
                    onSelectView: (view) {
                      setState(() {
                        _stageView = view;
                        _activePointers.clear();
                        _heldPadDegree = null;
                      });
                      controller.clearTouchHands();
                    },
                    onOpenSettings: () => showSynthSettingsSheet(context),
                    onOpenHelp: () => showSynthHelpSheet(context),
                  ),
                ),
              ),

              // Layer 4: Large floating Roman numeral & chord name in upper centre.
              Positioned(
                top: 0,
                left: 16,
                right: 16,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 74),
                    child: Center(
                      child: FloatingChordBanner(
                        chordLabel: state.chordLabel,
                        melodyFreq: state.params.noteFreq,
                        gate: state.params.gate,
                        isArpeggio: state.isArpeggio,
                        isTheremin: isTheremin,
                      ),
                    ),
                  ),
                ),
              ),

              // Layer 5: Subtle centred idle / guidance cue.
              if (showIdleHint)
                IgnorePointer(
                  child: Center(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 24),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x9E070B14),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                      ),
                      child: Text(
                        idleHint,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ),
                ),

              // Layer 6: Bottom stage dock (round Start/Stop -> waveform ribbon -> 7 chord pads).
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Round Start/Stop button at bottom centre.
                        _RoundStartStopButton(
                          isRunning: state.isRunning,
                          onPressed: state.isRunning
                              ? controller.stop
                              : controller.start,
                        ),
                        const SizedBox(height: 6),

                        // Glowing waveform ribbon just above the chord pads.
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: WaveformVisualizer(
                            waveform: state.waveform,
                            level: state.params.volume * 2.5,
                            gate: state.params.gate,
                            phase: state.wavePhase,
                          ),
                        ),
                        const SizedBox(height: 6),

                        // Bottom row of 7 chord pads (or compact legend in Theremin mode).
                        if (!isTheremin)
                          ChordPadsBar(
                            musicalKey: state.musicalKey,
                            activeChordLabel: state.chordLabel,
                            gate: state.params.gate,
                            onPadDown: isTouch
                                ? (chord) => _handlePadDown(chord, controller)
                                : null,
                            onPadUp: isTouch
                                ? () => _handlePadUp(controller)
                                : null,
                          )
                        else
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            child: Text(
                              '← LOWER PITCH   •   BRIGHTNESS ↑   •   HIGHER PITCH →',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                                color: Colors.white.withValues(alpha: 0.62),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SlimTopBar extends StatelessWidget {
  final bool isRunning;
  final _StageView stageView;
  final String keyBadge;
  final ValueChanged<_StageView> onSelectView;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenHelp;

  const _SlimTopBar({
    required this.isRunning,
    required this.stageView,
    required this.keyBadge,
    required this.onSelectView,
    required this.onOpenSettings,
    required this.onOpenHelp,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.glassSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.glassHighlight),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 780;
          final brand = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppTheme.accent, AppTheme.accentDeep],
                  ),
                ),
                child: const Icon(
                  Icons.graphic_eq_rounded,
                  size: 16,
                  color: Color(0xFF001C20),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'Gesture Synth',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isRunning
                      ? AppTheme.liveGreen
                      : AppTheme.textMuted.withValues(alpha: 0.45),
                  boxShadow: isRunning
                      ? [
                          BoxShadow(
                            color: AppTheme.liveGreen.withValues(alpha: 0.7),
                            blurRadius: 8,
                          ),
                        ]
                      : null,
                ),
              ),
              if (!isCompact) ...[
                const SizedBox(width: 10),
                Text(
                  keyBadge,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
            ],
          );

          final tabs = SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _NavTab(
                  label: 'Chords',
                  selected: stageView == _StageView.chords,
                  onTap: () => onSelectView(_StageView.chords),
                ),
                const SizedBox(width: 4),
                _NavTab(
                  label: 'Theremin',
                  selected: stageView == _StageView.theremin,
                  onTap: () => onSelectView(_StageView.theremin),
                ),
                const SizedBox(width: 4),
                _NavTab(
                  label: 'Settings',
                  icon: Icons.tune_rounded,
                  selected: false,
                  onTap: onOpenSettings,
                ),
                const SizedBox(width: 4),
                _NavTab(
                  label: 'Help',
                  icon: Icons.help_outline_rounded,
                  selected: false,
                  onTap: onOpenHelp,
                ),
              ],
            ),
          );

          if (isCompact) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    brand,
                    const Spacer(),
                    Text(
                      keyBadge,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Align(alignment: Alignment.centerLeft, child: tabs),
              ],
            );
          }

          return Row(
            children: [
              brand,
              const SizedBox(width: 12),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: tabs,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const _NavTab({
    required this.label,
    this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: selected
              ? AppTheme.accent.withValues(alpha: 0.2)
              : Colors.transparent,
          border: Border.all(
            color: selected
                ? AppTheme.accent.withValues(alpha: 0.6)
                : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: selected ? AppTheme.accent : AppTheme.textMuted,
              ),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? AppTheme.accent : AppTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundStartStopButton extends StatelessWidget {
  final bool isRunning;
  final VoidCallback onPressed;

  const _RoundStartStopButton({
    required this.isRunning,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isRunning ? AppTheme.stopRed : AppTheme.accent;
    final fg = isRunning ? Colors.white : const Color(0xFF001C20);

    return Tooltip(
      message: isRunning ? 'Stop' : 'Start',
      child: GestureDetector(
        onTap: onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: bg,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.4),
              width: 2.0,
            ),
            boxShadow: [
              BoxShadow(
                color: bg.withValues(alpha: 0.55),
                blurRadius: 24,
                spreadRadius: -2,
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Icon(
            isRunning ? Icons.stop_rounded : Icons.play_arrow_rounded,
            size: 34,
            color: fg,
          ),
        ),
      ),
    );
  }
}
