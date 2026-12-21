/// Pure-Dart parameters emitted by [GestureMapper] and consumed by the synth.
class SynthParams {
  /// Vibrato-modulated frequency in Hz sent to the audio engine.
  final double freq;

  /// Unmodulated quantized frequency in Hz (keeps note display steady).
  final double noteFreq;

  /// Output volume in 0..1 (driven by hand openness; closed fist = 0).
  final double volume;

  /// Smoothed hand openness in 0..1.
  final double openness;

  /// Smoothed vibrato depth in 0..1 (driven by palm Y; higher = deeper).
  final double vibratoDepth;

  final bool gate;

  const SynthParams({
    required this.freq,
    double? noteFreq,
    required this.volume,
    required this.openness,
    this.vibratoDepth = 0.0,
    required this.gate,
  }) : noteFreq = noteFreq ?? freq;

  const SynthParams.silent({this.freq = 261.63})
      : noteFreq = freq,
        volume = 0.0,
        openness = 0.0,
        vibratoDepth = 0.0,
        gate = false;
}
