/// Synth oscillator waveform options (independent of the audio package).
enum SynthWaveform {
  triangle('Triangle'),
  sine('Sine'),
  saw('Saw'),
  square('Square');

  final String label;

  const SynthWaveform(this.label);
}
