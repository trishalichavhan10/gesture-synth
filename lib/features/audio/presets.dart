import 'waveforms.dart';

/// Instrument presets defining waveform, envelope, optional superwave detune,
/// and default filter cutoff. Pure Dart — no audio-package imports.
enum SynthPreset {
  brightSynth(
    label: 'Bright Synth',
    waveform: SynthWaveform.saw,
    attackSeconds: 0.04,
    releaseSeconds: 0.18,
    superWave: true,
    detune: 0.25,
    superWaveScale: 0.12,
    baseCutoffHz: 9000.0,
  ),
  softPad(
    label: 'Soft Pad',
    waveform: SynthWaveform.triangle,
    attackSeconds: 0.28,
    releaseSeconds: 0.55,
    superWave: true,
    detune: 0.18,
    superWaveScale: 0.16,
    baseCutoffHz: 3200.0,
  ),
  pluck(
    label: 'Pluck',
    waveform: SynthWaveform.square,
    attackSeconds: 0.015,
    releaseSeconds: 0.12,
    superWave: false,
    detune: 0.0,
    superWaveScale: 1.0,
    baseCutoffHz: 5500.0,
  ),
  bass(
    label: 'Bass',
    waveform: SynthWaveform.saw,
    attackSeconds: 0.03,
    releaseSeconds: 0.16,
    superWave: false,
    detune: 0.0,
    superWaveScale: 1.0,
    baseCutoffHz: 1400.0,
  ),
  bell(
    label: 'Bell',
    waveform: SynthWaveform.sine,
    attackSeconds: 0.01,
    releaseSeconds: 0.45,
    superWave: true,
    detune: 0.5,
    superWaveScale: 0.2,
    baseCutoffHz: 12000.0,
  );

  final String label;
  final SynthWaveform waveform;
  final double attackSeconds;
  final double releaseSeconds;
  final bool superWave;
  final double detune;
  final double superWaveScale;
  final double baseCutoffHz;

  const SynthPreset({
    required this.label,
    required this.waveform,
    required this.attackSeconds,
    required this.releaseSeconds,
    required this.superWave,
    required this.detune,
    required this.superWaveScale,
    required this.baseCutoffHz,
  });
}
