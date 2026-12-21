import 'package:flutter_soloud/flutter_soloud.dart';

import 'presets.dart';
import 'waveforms.dart';

/// 4-voice polyphonic wrapper around `flutter_soloud` 5.6.1.
///
/// Voices 0..2 carry the chord triad; voice 3 carries the melody/arpeggio.
/// All `flutter_soloud` API calls stay isolated in this file.
class SynthEngine {
  static const int voiceCount = 4;

  final SoLoud _soloud = SoLoud.instance;
  final List<AudioSource> _sources = [];
  final List<SoundHandle> _handles = [];
  bool _filterActive = false;

  bool get isReady =>
      _soloud.isInitialized &&
      _sources.length == voiceCount &&
      _handles.length == voiceCount;

  Future<void> init({
    SynthWaveform waveform = SynthWaveform.triangle,
    SynthPreset preset = SynthPreset.softPad,
  }) async {
    if (!_soloud.isInitialized) {
      await _soloud.init();
    }
    await dispose();

    final mappedWave = _mapWaveform(waveform);
    for (var i = 0; i < voiceCount; i++) {
      final source = await _soloud.loadWaveform(
        mappedWave,
        preset.superWave,
        preset.superWaveScale,
        preset.detune,
      );
      final handle = _soloud.play(source, volume: 0.0);
      _sources.add(source);
      _handles.add(handle);
    }

    _ensureLowPassFilter(preset.baseCutoffHz);
  }

  /// Backward-compatible single-voice update (silences extra voices).
  void update({required double freq, required double volume}) {
    if (!isReady) return;
    _soloud.setWaveformFreq(_sources[0], freq);
    _soloud.setVolume(_handles[0], volume.clamp(0.0, 1.0));
    for (var i = 1; i < voiceCount; i++) {
      _soloud.setVolume(_handles[i], 0.0);
    }
  }

  /// Updates all 4 polyphonic voices and global low-pass filter cutoff.
  void updateVoices({
    required List<double> freqs,
    required List<double> volumes,
    double? cutoffHz,
  }) {
    if (!isReady) return;
    for (var i = 0; i < voiceCount; i++) {
      if (i < freqs.length && freqs[i].isFinite && freqs[i] > 0) {
        _soloud.setWaveformFreq(_sources[i], freqs[i]);
      }
      final vol = i < volumes.length ? volumes[i].clamp(0.0, 1.0) : 0.0;
      _soloud.setVolume(_handles[i], vol);
    }
    if (cutoffHz != null && cutoffHz.isFinite) {
      _setLowPassCutoff(cutoffHz);
    }
  }

  void setWaveform(SynthWaveform waveform) {
    if (!_soloud.isInitialized) return;
    final mapped = _mapWaveform(waveform);
    for (final source in _sources) {
      _soloud.setWaveform(source, mapped);
    }
  }

  void applyPreset(SynthPreset preset) {
    if (!_soloud.isInitialized) return;
    final mapped = _mapWaveform(preset.waveform);
    for (final source in _sources) {
      _soloud.setWaveform(source, mapped);
      _soloud.setWaveformSuperWave(source, preset.superWave);
      _soloud.setWaveformScale(source, preset.superWaveScale);
      _soloud.setWaveformDetune(source, preset.detune);
    }
    _setLowPassCutoff(preset.baseCutoffHz);
  }

  Future<void> dispose() async {
    final handles = List<SoundHandle>.from(_handles);
    final sources = List<AudioSource>.from(_sources);
    _handles.clear();
    _sources.clear();

    if (!_soloud.isInitialized) {
      _filterActive = false;
      return;
    }

    if (_filterActive) {
      try {
        final filter = _soloud.filters.biquadResonantFilter;
        if (filter.isActive) {
          filter.deactivate();
        }
      } catch (_) {}
      _filterActive = false;
    }

    for (final handle in handles) {
      await _soloud.stop(handle);
    }
    for (final source in sources) {
      await _soloud.disposeSource(source);
    }
  }

  void _ensureLowPassFilter(double cutoffHz) {
    try {
      final filter = _soloud.filters.biquadResonantFilter;
      if (!filter.isActive) {
        filter.activate();
      }
      _filterActive = true;
      filter.type.value = 0.0; // LOWPASS
      filter.wet.value = 1.0;
      filter.resonance.value = 1.4;
      filter.frequency.value = cutoffHz.clamp(10.0, 20000.0);
    } catch (_) {
      _filterActive = false;
    }
  }

  void _setLowPassCutoff(double cutoffHz) {
    if (!_filterActive) return;
    try {
      _soloud.filters.biquadResonantFilter.frequency.value =
          cutoffHz.clamp(10.0, 20000.0);
    } catch (_) {}
  }

  WaveForm _mapWaveform(SynthWaveform waveform) {
    return switch (waveform) {
      SynthWaveform.triangle => WaveForm.triangle,
      SynthWaveform.sine => WaveForm.sin,
      SynthWaveform.saw => WaveForm.saw,
      SynthWaveform.square => WaveForm.square,
    };
  }
}
