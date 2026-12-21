import 'dart:math';

import '../audio/scales.dart';
import '../tracking/hand_frame.dart';
import 'synth_params.dart';

/// Pure-Dart mapper from [HandFrame] landmarks to smoothed [SynthParams].
///
/// Mapping:
/// - palm X -> pitch (quantized to the active scale across 3 octaves from C4)
/// - hand open/closed -> volume (closed fist = silence)
/// - palm Y -> vibrato depth (higher = deeper vibrato)
///
/// Designed to be called ~60 times per second.
class GestureMapper {
  static const double defaultBaseFreq = 261.63; // C4
  static const int defaultOctaves = 3;
  static const double defaultOpenThreshold = 0.35;
  static const double defaultMaxVolume = 0.6;
  static const double defaultSmoothing = 0.28;
  static const double defaultNullDecay = 0.8;
  static const double defaultVibratoRateHz = 5.5;
  static const double defaultMaxVibratoRatio = 0.03; // ~±50 cents
  static const double defaultDtSeconds = 1.0 / 60.0;

  final double baseFreq;
  final int octaves;
  final double openThreshold;
  final double maxVolume;
  final double smoothing;
  final double nullDecay;
  final double vibratoRateHz;
  final double maxVibratoRatio;

  MusicalScale scale;

  double _noteFreq;
  double _volume = 0.0;
  double _openness = 0.0;
  double _vibratoDepth = 0.0;
  double _vibratoPhase = 0.0;

  GestureMapper({
    this.scale = MusicalScale.pentatonic,
    this.baseFreq = defaultBaseFreq,
    this.octaves = defaultOctaves,
    this.openThreshold = defaultOpenThreshold,
    this.maxVolume = defaultMaxVolume,
    this.smoothing = defaultSmoothing,
    this.nullDecay = defaultNullDecay,
    this.vibratoRateHz = defaultVibratoRateHz,
    this.maxVibratoRatio = defaultMaxVibratoRatio,
  }) : _noteFreq = baseFreq;

  SynthParams map(HandFrame? frame, {double dt = defaultDtSeconds}) {
    if (frame == null || frame.pts.length < HandFrame.landmarkCount) {
      _volume *= nullDecay;
      _openness *= nullDecay;
      _vibratoDepth *= nullDecay;
      return SynthParams(
        freq: _noteFreq,
        noteFreq: _noteFreq,
        volume: _volume,
        openness: _openness,
        vibratoDepth: _vibratoDepth,
        gate: false,
      );
    }

    final wrist = frame.pts[HandFrame.wristIndex];
    final palm = frame.pts[HandFrame.palmCentreIndex];
    final palmSize = wrist.distanceTo(palm);

    double rawOpenness = 0.0;
    if (palmSize > 0.0) {
      var tipDistSum = 0.0;
      for (final index in HandFrame.fingerTipIndices) {
        tipDistSum += wrist.distanceTo(frame.pts[index]);
      }
      final avgTipDist = tipDistSum / HandFrame.fingerTipIndices.length;
      rawOpenness = ((avgTipDist / palmSize) - 1.0).clamp(0.0, 1.0);
    }

    final gate = rawOpenness > openThreshold;
    final targetFreq = _quantizeFreq(palm.x.clamp(0.0, 1.0));
    final openNorm =
        ((rawOpenness - openThreshold) / (1.0 - openThreshold)).clamp(0.0, 1.0);
    final targetVolume = gate ? openNorm * maxVolume : 0.0;
    final targetVibrato = gate ? (1.0 - palm.y.clamp(0.0, 1.0)) : 0.0;

    _noteFreq += (targetFreq - _noteFreq) * smoothing;
    _volume += (targetVolume - _volume) * smoothing;
    _openness += (rawOpenness - _openness) * smoothing;
    _vibratoDepth += (targetVibrato - _vibratoDepth) * smoothing;

    _vibratoPhase = (_vibratoPhase + 2.0 * pi * vibratoRateHz * dt) % (2.0 * pi);
    final vibratoFactor = 1.0 + _vibratoDepth * maxVibratoRatio * sin(_vibratoPhase);
    final modulatedFreq = _noteFreq * vibratoFactor;

    return SynthParams(
      freq: modulatedFreq,
      noteFreq: _noteFreq,
      volume: _volume,
      openness: _openness,
      vibratoDepth: _vibratoDepth,
      gate: gate,
    );
  }

  void reset() {
    _noteFreq = baseFreq;
    _volume = 0.0;
    _openness = 0.0;
    _vibratoDepth = 0.0;
    _vibratoPhase = 0.0;
  }

  double _quantizeFreq(double normalizedX) {
    final degrees = scale.semitones;
    final totalSteps = octaves * degrees.length;
    final step = (normalizedX * totalSteps).floor().clamp(0, totalSteps - 1);
    final octave = step ~/ degrees.length;
    final semitone = octave * 12 + degrees[step % degrees.length];
    return baseFreq * pow(2.0, semitone / 12.0).toDouble();
  }
}
