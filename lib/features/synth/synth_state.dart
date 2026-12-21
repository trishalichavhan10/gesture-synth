import '../audio/chords.dart';
import '../audio/presets.dart';
import '../audio/scales.dart';
import '../audio/waveforms.dart';
import '../gestures/synth_params.dart';
import '../tracking/hand_frame.dart';

enum InputMode { touch, camera, webcam }

class SynthState {
  final bool isRunning;
  final InputMode inputMode;
  final SynthParams params;
  final MusicalScale scale;
  final SynthWaveform waveform;
  final MusicalKey musicalKey;
  final SynthPreset preset;
  final String chordLabel;
  final double filterBrightness;
  final double vibratoDepth;
  final bool isArpeggio;
  final int fingerCount;
  final double wavePhase;
  final bool fistMode;
  final HandFrame? currentFrame;
  final HandFrame? secondaryFrame;
  final HandFrame? chordHand;
  final HandFrame? melodyHand;
  final int detectedHandCount;
  final String? errorMessage;
  final bool cameraPermissionDenied;

  const SynthState({
    this.isRunning = false,
    this.inputMode = InputMode.touch,
    this.params = const SynthParams.silent(),
    this.scale = MusicalScale.pentatonic,
    this.waveform = SynthWaveform.triangle,
    this.musicalKey = const MusicalKey(),
    this.preset = SynthPreset.softPad,
    this.chordLabel = 'C (I)',
    this.filterBrightness = 1.0,
    this.vibratoDepth = 0.0,
    this.isArpeggio = false,
    this.fingerCount = 0,
    this.wavePhase = 0.0,
    this.fistMode = false,
    this.currentFrame,
    this.secondaryFrame,
    this.chordHand,
    this.melodyHand,
    this.detectedHandCount = 0,
    this.errorMessage,
    this.cameraPermissionDenied = false,
  });

  SynthState copyWith({
    bool? isRunning,
    InputMode? inputMode,
    SynthParams? params,
    MusicalScale? scale,
    SynthWaveform? waveform,
    MusicalKey? musicalKey,
    SynthPreset? preset,
    String? chordLabel,
    double? filterBrightness,
    double? vibratoDepth,
    bool? isArpeggio,
    int? fingerCount,
    double? wavePhase,
    bool? fistMode,
    HandFrame? currentFrame,
    bool clearCurrentFrame = false,
    HandFrame? secondaryFrame,
    bool clearSecondaryFrame = false,
    HandFrame? chordHand,
    bool clearChordHand = false,
    HandFrame? melodyHand,
    bool clearMelodyHand = false,
    int? detectedHandCount,
    String? errorMessage,
    bool clearError = false,
    bool? cameraPermissionDenied,
  }) {
    return SynthState(
      isRunning: isRunning ?? this.isRunning,
      inputMode: inputMode ?? this.inputMode,
      params: params ?? this.params,
      scale: scale ?? this.scale,
      waveform: waveform ?? this.waveform,
      musicalKey: musicalKey ?? this.musicalKey,
      preset: preset ?? this.preset,
      chordLabel: chordLabel ?? this.chordLabel,
      filterBrightness: filterBrightness ?? this.filterBrightness,
      vibratoDepth: vibratoDepth ?? this.vibratoDepth,
      isArpeggio: isArpeggio ?? this.isArpeggio,
      fingerCount: fingerCount ?? this.fingerCount,
      wavePhase: wavePhase ?? this.wavePhase,
      fistMode: fistMode ?? this.fistMode,
      currentFrame:
          clearCurrentFrame ? null : (currentFrame ?? this.currentFrame),
      secondaryFrame:
          clearSecondaryFrame ? null : (secondaryFrame ?? this.secondaryFrame),
      chordHand: clearChordHand ? null : (chordHand ?? this.chordHand),
      melodyHand: clearMelodyHand ? null : (melodyHand ?? this.melodyHand),
      detectedHandCount: detectedHandCount ?? this.detectedHandCount,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      cameraPermissionDenied:
          cameraPermissionDenied ?? this.cameraPermissionDenied,
    );
  }
}
