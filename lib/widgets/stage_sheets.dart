import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../features/audio/chords.dart';
import '../features/audio/presets.dart';
import '../features/audio/scales.dart';
import '../features/audio/waveforms.dart';
import '../features/synth/synth_controller.dart';
import '../features/synth/synth_state.dart';

/// Opens the Settings modal bottom sheet with Key, Mode, Preset, Waveform,
/// Scale, Fist (mute), and the input switcher.
Future<void> showSynthSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => const _SettingsSheetBody(),
  );
}

class _SettingsSheetBody extends ConsumerWidget {
  const _SettingsSheetBody();

  Widget _buildDropdown<T>({
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return InputDecorator(
      decoration: InputDecoration(labelText: label),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          isDense: true,
          borderRadius: BorderRadius.circular(14),
          dropdownColor: AppTheme.surfaceElevated,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(synthControllerProvider);
    final controller = ref.read(synthControllerProvider.notifier);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.tune_rounded, color: AppTheme.accent, size: 22),
                const SizedBox(width: 10),
                Text(
                  'Settings',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Input mode switcher.
            Text(
              'INPUT SOURCE',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppTheme.textMuted,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                  ),
            ),
            const SizedBox(height: 8),
            SegmentedButton<InputMode>(
              showSelectedIcon: false,
              segments: [
                const ButtonSegment(
                  value: InputMode.touch,
                  label: Text('Touch'),
                  icon: Icon(Icons.touch_app_outlined, size: 18),
                ),
                const ButtonSegment(
                  value: InputMode.camera,
                  label: Text('Camera'),
                  icon: Icon(Icons.videocam_outlined, size: 18),
                ),
                if (kIsWeb)
                  const ButtonSegment(
                    value: InputMode.webcam,
                    label: Text('Webcam'),
                    icon: Icon(Icons.laptop_chromebook, size: 18),
                  ),
              ],
              selected: {state.inputMode},
              onSelectionChanged: (selection) {
                controller.setInputMode(selection.first);
              },
            ),
            const SizedBox(height: 18),

            // Key + Mode.
            Row(
              children: [
                Expanded(
                  child: _buildDropdown<MusicalKeyRoot>(
                    label: 'Key',
                    value: state.musicalKey.root,
                    items: [
                      for (final root in MusicalKeyRoot.values)
                        DropdownMenuItem(value: root, child: Text(root.label)),
                    ],
                    onChanged: (root) {
                      if (root != null) {
                        controller.setMusicalKey(
                          state.musicalKey.copyWith(root: root),
                        );
                      }
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildDropdown<KeyMode>(
                    label: 'Mode',
                    value: state.musicalKey.mode,
                    items: [
                      for (final mode in KeyMode.values)
                        DropdownMenuItem(value: mode, child: Text(mode.label)),
                    ],
                    onChanged: (mode) {
                      if (mode != null) {
                        controller.setMusicalKey(
                          state.musicalKey.copyWith(mode: mode),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Preset + Waveform.
            Row(
              children: [
                Expanded(
                  child: _buildDropdown<SynthPreset>(
                    label: 'Preset',
                    value: state.preset,
                    items: [
                      for (final preset in SynthPreset.values)
                        DropdownMenuItem(
                          value: preset,
                          child: Text(
                            preset.label,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (preset) {
                      if (preset != null) controller.setPreset(preset);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildDropdown<SynthWaveform>(
                    label: 'Waveform',
                    value: state.waveform,
                    items: [
                      for (final waveform in SynthWaveform.values)
                        DropdownMenuItem(
                          value: waveform,
                          child: Text(
                            waveform.label,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (waveform) {
                      if (waveform != null) controller.setWaveform(waveform);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Scale + Fist mute toggle (in Touch fallback).
            Row(
              children: [
                Expanded(
                  child: _buildDropdown<MusicalScale>(
                    label: 'Scale',
                    value: state.scale,
                    items: [
                      for (final scale in MusicalScale.values)
                        DropdownMenuItem(
                          value: scale,
                          child: Text(scale.label),
                        ),
                    ],
                    onChanged: (scale) {
                      if (scale != null) controller.setScale(scale);
                    },
                  ),
                ),
                if (state.inputMode == InputMode.touch) ...[
                  const SizedBox(width: 12),
                  FilterChip(
                    label: const Text('Fist (mute)'),
                    selected: state.fistMode,
                    onSelected: controller.setFistMode,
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

/// Opens the 3-step first-run guide modal bottom sheet.
Future<void> showSynthHelpSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  color: AppTheme.accent,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Text(
                  'Quick Start Guide',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const _GuideStep(
              step: '1',
              icon: Icons.play_circle_outline_rounded,
              title: 'Start the Stage',
              description:
                  'Tap the round Start button at the bottom centre and allow camera access — or switch to Touch mode inside Settings.',
            ),
            const SizedBox(height: 14),
            const _GuideStep(
              step: '2',
              icon: Icons.front_hand_outlined,
              title: 'Move Your Hands',
              description:
                  'Left hand finger count (1–6) picks the chord; a closed fist silences it. Right hand X plays melody notes and thumb–index pinch shapes the filter.',
            ),
            const SizedBox(height: 14),
            const _GuideStep(
              step: '3',
              icon: Icons.tune_rounded,
              title: 'Shape Your Sound',
              description:
                  'Use Chords for full harmony with suggested next pads, Theremin for continuous pitch performance, and Settings for keys, presets, and waveforms.',
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.of(sheetContext).pop(),
              child: const Text('Got it'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _GuideStep extends StatelessWidget {
  final String step;
  final IconData icon;
  final String title;
  final String description;

  const _GuideStep({
    required this.step,
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppTheme.accent.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: AppTheme.accent.withValues(alpha: 0.45),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            step,
            style: const TextStyle(
              color: AppTheme.accent,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 16, color: AppTheme.accentSoft),
                  const SizedBox(width: 6),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                description,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.38,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
