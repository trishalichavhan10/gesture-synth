import 'dart:math';

import '../audio/chords.dart';
import '../audio/presets.dart';
import '../tracking/hand_frame.dart';
import '../tracking/hands_frame.dart';

/// Pure-Dart output of [TwoHandMapper] for a 4-voice polyphonic synth.
///
/// Voices 0..2 = chord triad; voice 3 = melody (or auto-arpeggio when only one
/// hand is visible).
class TwoHandParams {
  final ChordInfo chord;
  final List<double> freqs; // Length 4
  final List<double> volumes; // Length 4
  final double melodyFreq;
  final double melodyVolume;
  final double filterBrightness; // 0..1
  final double cutoffHz;
  final double vibratoDepth; // 0..1 (driven by melody hand pinch)
  final int fingerCount; // 0..6
  final bool isArpeggio;
  final bool gate;

  const TwoHandParams({
    required this.chord,
    required this.freqs,
    required this.volumes,
    required this.melodyFreq,
    required this.melodyVolume,
    required this.filterBrightness,
    required this.cutoffHz,
    this.vibratoDepth = 0.0,
    required this.fingerCount,
    required this.isArpeggio,
    required this.gate,
  });

  double get overallVolume {
    if (volumes.isEmpty) return 0.0;
    var sum = 0.0;
    for (final v in volumes) {
      sum += v;
    }
    return (sum / volumes.length).clamp(0.0, 1.0);
  }
}

/// Counts extended fingers on a 21-point [HandFrame].
///
/// Returns 0 for a closed fist, 1..5 for extended fingers, and 6 when all five
/// fingers are extended with a wide thumb–pinky spread.
int countExtendedFingers(HandFrame frame) {
  if (frame.pts.length < HandFrame.landmarkCount) return 0;

  final wrist = frame.pts[HandFrame.wristIndex];
  final palm = frame.pts[HandFrame.palmCentreIndex];
  final palmSize = wrist.distanceTo(palm);
  if (palmSize <= 0.0) return 0;

  var count = 0;

  // Thumb: compare distance from pinky MCP (17) for tip (4) vs IP (3).
  final pinkyMcp = frame.pts[17];
  if (pinkyMcp.distanceTo(frame.pts[4]) >
      pinkyMcp.distanceTo(frame.pts[3]) * 1.12) {
    count++;
  }

  // Index, middle, ring, pinky: compare wrist distance of tip vs PIP.
  const fingerPairs = [(8, 6), (12, 10), (16, 14), (20, 18)];
  for (final (tip, pip) in fingerPairs) {
    if (wrist.distanceTo(frame.pts[tip]) >
        wrist.distanceTo(frame.pts[pip]) * 1.12) {
      count++;
    }
  }

  if (count == 5) {
    final spread = frame.pts[4].distanceTo(frame.pts[20]) / palmSize;
    if (spread > 2.25) {
      return 6;
    }
  }

  return count;
}

/// Builds a synthetic 21-point [HandFrame] with exactly [extendedFingers] (0..6)
/// fingers raised, useful for unit tests and dual-hand touch mode.
HandFrame syntheticHandWithFingers(
  Point<double> palm, {
  required int extendedFingers,
  double pinchAmount = 0.0,
}) {
  final n = extendedFingers.clamp(0, 6);
  const palmSize = 0.14;
  final px = palm.x;
  final py = palm.y;
  final pts = List<Point<double>>.filled(HandFrame.landmarkCount, palm);

  pts[0] = Point<double>(px, py + palmSize); // wrist
  pts[9] = palm; // middle MCP / palm centre

  // Thumb (1..4) — raised when n >= 5 (and extra wide when n == 6).
  // When pinchAmount > 0, pull thumb tip toward the index tip (landmark 8).
  final thumbOpen = n >= 5;
  final thumbSpread = n >= 6 ? 0.22 : (thumbOpen ? 0.15 : 0.02);
  final openThumbTip = Point<double>(px - thumbSpread, py + (thumbOpen ? -0.02 : 0.02));
  final indexTip = Point<double>(px - 0.045, py + (n >= 1 ? -0.17 : 0.06));
  final pinchT = pinchAmount.clamp(0.0, 1.0);
  pts[1] = Point<double>(px - 0.04, py + 0.09);
  pts[2] = Point<double>(px - 0.075, py + 0.05);
  pts[3] = Point<double>(px - (thumbOpen ? 0.105 : 0.045), py + 0.01);
  pts[4] = Point<double>(
    openThumbTip.x + (indexTip.x - openThumbTip.x) * pinchT,
    openThumbTip.y + (indexTip.y - openThumbTip.y) * pinchT,
  );

  // Index (5..8), Middle (9..12), Ring (13..16), Pinky (17..20)
  void setFinger({
    required int mcpIdx,
    required int pipIdx,
    required int dipIdx,
    required int tipIdx,
    required double xOffset,
    required bool open,
    double extraSpread = 0.0,
  }) {
    pts[mcpIdx] = Point<double>(px + xOffset, py - 0.02);
    pts[pipIdx] = Point<double>(
      px + xOffset,
      py + (open ? -0.075 : 0.02),
    );
    pts[dipIdx] = Point<double>(
      px + xOffset + extraSpread * 0.5,
      py + (open ? -0.12 : 0.045),
    );
    pts[tipIdx] = Point<double>(
      px + xOffset + extraSpread,
      py + (open ? -0.17 : 0.06),
    );
  }

  setFinger(
    mcpIdx: 5,
    pipIdx: 6,
    dipIdx: 7,
    tipIdx: 8,
    xOffset: -0.045,
    open: n >= 1,
  );
  // Keep landmark 9 at palm centre while setting middle finger joints.
  pts[10] = Point<double>(px, py + (n >= 2 ? -0.08 : 0.02));
  pts[11] = Point<double>(px, py + (n >= 2 ? -0.13 : 0.045));
  pts[12] = Point<double>(px, py + (n >= 2 ? -0.18 : 0.06));
  setFinger(
    mcpIdx: 13,
    pipIdx: 14,
    dipIdx: 15,
    tipIdx: 16,
    xOffset: 0.045,
    open: n >= 3,
  );
  setFinger(
    mcpIdx: 17,
    pipIdx: 18,
    dipIdx: 19,
    tipIdx: 20,
    xOffset: 0.085,
    open: n >= 4,
    extraSpread: n >= 6 ? 0.09 : 0.0,
  );

  return HandFrame(pts);
}

/// Measures thumb–index openness as brightness 0..1 (pinched = 0, open = 1).
double measurePinchBrightness(HandFrame frame) {
  if (frame.pts.length < HandFrame.landmarkCount) return 1.0;
  final wrist = frame.pts[HandFrame.wristIndex];
  final palm = frame.pts[HandFrame.palmCentreIndex];
  final palmSize = wrist.distanceTo(palm);
  if (palmSize <= 0.0) return 1.0;

  final ratio = frame.pts[4].distanceTo(frame.pts[8]) / palmSize;
  return ((ratio - 0.22) / 0.95).clamp(0.0, 1.0);
}

/// Pure-Dart two-hand mapper:
/// - Left hand: extended finger count (1..6) selects the diatonic chord degree
///   (0 / closed fist = silence).
/// - Right hand: palm X selects melody note quantized to the key across 2
///   octaves; thumb–index pinch controls filter brightness.
/// - Single hand: drives the chord and auto-plays a simple arpeggio on voice 4.
class TwoHandMapper {
  static const double defaultMinCutoffHz = 350.0;
  static const double defaultMaxCutoffHz = 13000.0;
  static const double defaultChordVoiceGain = 0.22;
  static const double defaultChordFistSustainGain = 0.06;
  static const double defaultMelodyVoiceGain = 0.30;
  static const double defaultVibratoRateHz = 5.5;
  static const double defaultMaxVibratoRatio = 0.025;
  static const double defaultArpStepSeconds = 0.18;
  static const double defaultDtSeconds = 1.0 / 60.0;

  MusicalKey _key;
  SynthPreset preset;
  late List<ChordInfo> _chords;

  int _selectedDegree = 1;
  final List<double> _voiceVolumes = [0.0, 0.0, 0.0, 0.0];
  final List<double> _voiceFreqs = [261.63, 329.63, 392.00, 261.63];
  double _brightness = 1.0;
  double _vibratoDepth = 0.0;
  double _vibratoPhase = 0.0;
  double _arpTimer = 0.0;
  int _arpStep = 0;

  TwoHandMapper({
    this._key = const MusicalKey(),
    this.preset = SynthPreset.softPad,
  }) {
    _chords = buildDiatonicChords(_key);
    _voiceFreqs[0] = _chords[0].freqs[0];
    _voiceFreqs[1] = _chords[0].freqs[1];
    _voiceFreqs[2] = _chords[0].freqs[2];
    _voiceFreqs[3] = midiToFreq(_chords[0].midiNotes[0] + 12);
  }

  MusicalKey get key => _key;
  set key(MusicalKey next) {
    if (_key == next) return;
    _key = next;
    _chords = buildDiatonicChords(_key);
  }

  List<ChordInfo> get chords => _chords;

  TwoHandParams map(
    List<HandFrame> hands, {
    double dt = defaultDtSeconds,
    int? chordDegreeOverride,
    double? melodyXOverride,
    double? brightnessOverride,
  }) {
    final safeDt = dt <= 0 ? defaultDtSeconds : dt;

    if (hands.isEmpty) {
      final chord = _chords[(_selectedDegree - 1).clamp(0, _chords.length - 1)];
      _applyEnvelope(
        targetVolumes: const [0.0, 0.0, 0.0, 0.0],
        dt: safeDt,
      );
      return TwoHandParams(
        chord: chord,
        freqs: List<double>.from(_voiceFreqs),
        volumes: List<double>.from(_voiceVolumes),
        melodyFreq: _voiceFreqs[3],
        melodyVolume: _voiceVolumes[3],
        filterBrightness: _brightness,
        cutoffHz: _cutoffFromBrightness(_brightness),
        fingerCount: 0,
        isArpeggio: false,
        gate: false,
      );
    }

    final sorted = List<HandFrame>.from(hands)
      ..sort(
        (a, b) => a.pts[HandFrame.palmCentreIndex].x
            .compareTo(b.pts[HandFrame.palmCentreIndex].x),
      );

    final chordHand = sorted.first;
    final hasTwoHands = sorted.length >= 2;
    final melodyHand = hasTwoHands ? sorted.last : null;

    final fingerCount =
        chordDegreeOverride ?? countExtendedFingers(chordHand);
    final chordGate = fingerCount > 0;
    if (chordGate) {
      _selectedDegree = fingerCount.clamp(1, 6);
    }
    final chord = _chords[(_selectedDegree - 1).clamp(0, _chords.length - 1)];

    for (var i = 0; i < 3; i++) {
      _voiceFreqs[i] = chord.freqs[i];
    }

    double targetMelodyFreq = _voiceFreqs[3];
    double targetMelodyVol = 0.0;
    double targetBrightness = brightnessOverride ?? 1.0;
    var isArpeggio = false;

    if (hasTwoHands && melodyHand != null) {
      final melodyX =
          (melodyXOverride ?? melodyHand.pts[HandFrame.palmCentreIndex].x)
              .clamp(0.0, 1.0);
      targetMelodyFreq = _quantizeMelodyToKey(melodyX);
      targetMelodyVol = defaultMelodyVoiceGain;
      targetBrightness =
          (brightnessOverride ?? measurePinchBrightness(melodyHand))
              .clamp(0.0, 1.0);
      _arpTimer = 0.0;
    } else if (chordGate) {
      // Single hand visible: auto-play a simple triad arpeggio on voice 4.
      isArpeggio = true;
      _arpTimer += safeDt;
      if (_arpTimer >= defaultArpStepSeconds) {
        _arpTimer -= defaultArpStepSeconds;
        _arpStep = (_arpStep + 1) % 4;
      }
      final arpMidi = switch (_arpStep) {
        0 => chord.midiNotes[0] + 12,
        1 => chord.midiNotes[1] + 12,
        2 => chord.midiNotes[2] + 12,
        _ => chord.midiNotes[0] + 24,
      };
      targetMelodyFreq = midiToFreq(arpMidi);
      targetMelodyVol = defaultMelodyVoiceGain * 0.8;
      targetBrightness = (brightnessOverride ?? 0.85).clamp(0.0, 1.0);
    } else {
      _arpTimer = 0.0;
      _arpStep = 0;
    }

    // Smooth melody glide slightly while keeping chord pitch crisp.
    _voiceFreqs[3] += (targetMelodyFreq - _voiceFreqs[3]) * (isArpeggio ? 0.65 : 0.35);
    _brightness += (targetBrightness - _brightness) * 0.25;

    final chordVol = chordGate ? defaultChordVoiceGain : 0.0;
    _applyEnvelope(
      targetVolumes: [chordVol, chordVol, chordVol, targetMelodyVol],
      dt: safeDt,
    );

    return TwoHandParams(
      chord: chord,
      freqs: List<double>.from(_voiceFreqs),
      volumes: List<double>.from(_voiceVolumes),
      melodyFreq: _voiceFreqs[3],
      melodyVolume: _voiceVolumes[3],
      filterBrightness: _brightness,
      cutoffHz: _cutoffFromBrightness(_brightness),
      fingerCount: fingerCount,
      isArpeggio: isArpeggio,
      gate: chordGate || (hasTwoHands && targetMelodyVol > 0.0),
    );
  }

  /// Role-aware two-hand mapping:
  /// - Chord hand: finger count selects the chord degree (1..6) and sustains.
  ///   A closed fist (0 fingers) keeps the chord sustaining at low volume.
  /// - Melody hand: X picks a note in the key (2 octaves), Y sets filter
  ///   brightness, and thumb–index pinch adds vibrato.
  /// - Only one hand visible: acts as chord hand and auto-plays an arpeggio.
  TwoHandParams mapHandsFrame(
    HandsFrame handsFrame, {
    double dt = defaultDtSeconds,
    int? chordDegreeOverride,
    double? melodyXOverride,
    double? brightnessOverride,
    double? vibratoOverride,
  }) {
    final safeDt = dt <= 0 ? defaultDtSeconds : dt;

    if (handsFrame.isEmpty) {
      final chord = _chords[(_selectedDegree - 1).clamp(0, _chords.length - 1)];
      _vibratoDepth *= 0.85;
      _applyEnvelope(
        targetVolumes: const [0.0, 0.0, 0.0, 0.0],
        dt: safeDt,
      );
      return TwoHandParams(
        chord: chord,
        freqs: List<double>.from(_voiceFreqs),
        volumes: List<double>.from(_voiceVolumes),
        melodyFreq: _voiceFreqs[3],
        melodyVolume: _voiceVolumes[3],
        filterBrightness: _brightness,
        cutoffHz: _cutoffFromBrightness(_brightness),
        vibratoDepth: _vibratoDepth,
        fingerCount: 0,
        isArpeggio: false,
        gate: false,
      );
    }

    final chordHand = handsFrame.chordHand;
    final melodyHand = handsFrame.melodyHand;
    final hasChord = chordHand != null;
    final hasMelody = melodyHand != null;

    var fingerCount = 0;
    var isFist = false;
    if (hasChord) {
      fingerCount = chordDegreeOverride ?? countExtendedFingers(chordHand);
      if (fingerCount > 0) {
        _selectedDegree = fingerCount.clamp(1, 6);
      } else {
        isFist = true;
      }
    }

    final chord = _chords[(_selectedDegree - 1).clamp(0, _chords.length - 1)];
    for (var i = 0; i < 3; i++) {
      _voiceFreqs[i] = chord.freqs[i];
    }

    double targetChordVol = 0.0;
    if (hasChord) {
      targetChordVol =
          isFist ? defaultChordFistSustainGain : defaultChordVoiceGain;
    }

    double targetMelodyFreq = _voiceFreqs[3];
    double targetMelodyVol = 0.0;
    double targetBrightness = brightnessOverride ?? 0.85;
    double targetVibrato = 0.0;
    var isArpeggio = false;

    if (hasMelody) {
      final melodyPalm = melodyHand.pts[HandFrame.palmCentreIndex];
      final melodyX = (melodyXOverride ?? melodyPalm.x).clamp(0.0, 1.0);
      targetMelodyFreq = _quantizeMelodyToKey(melodyX);
      targetMelodyVol = defaultMelodyVoiceGain;
      // Palm Y sets filter brightness (higher hand = brighter filter).
      targetBrightness =
          (brightnessOverride ?? (1.0 - melodyPalm.y)).clamp(0.0, 1.0);
      // Pinch (closer thumb & index tip) adds vibrato depth.
      targetVibrato =
          (vibratoOverride ?? (1.0 - measurePinchBrightness(melodyHand)))
              .clamp(0.0, 1.0);
      _arpTimer = 0.0;
    } else if (hasChord) {
      // Single hand visible: acts as chord hand and auto-plays an arpeggio.
      isArpeggio = true;
      _arpTimer += safeDt;
      if (_arpTimer >= defaultArpStepSeconds) {
        _arpTimer -= defaultArpStepSeconds;
        _arpStep = (_arpStep + 1) % 4;
      }
      final arpMidi = switch (_arpStep) {
        0 => chord.midiNotes[0] + 12,
        1 => chord.midiNotes[1] + 12,
        2 => chord.midiNotes[2] + 12,
        _ => chord.midiNotes[0] + 24,
      };
      targetMelodyFreq = midiToFreq(arpMidi);
      targetMelodyVol =
          isFist ? defaultChordFistSustainGain : defaultMelodyVoiceGain * 0.8;
      targetBrightness = (brightnessOverride ?? (isFist ? 0.45 : 0.85)).clamp(0.0, 1.0);
    }

    _voiceFreqs[3] +=
        (targetMelodyFreq - _voiceFreqs[3]) * (isArpeggio ? 0.65 : 0.35);
    _brightness += (targetBrightness - _brightness) * 0.25;
    _vibratoDepth += (targetVibrato - _vibratoDepth) * 0.25;

    _vibratoPhase =
        (_vibratoPhase + 2.0 * pi * defaultVibratoRateHz * safeDt) % (2.0 * pi);
    final vibratoRatio = 1.0 + _vibratoDepth * defaultMaxVibratoRatio * sin(_vibratoPhase);
    final modulatedMelodyFreq = _voiceFreqs[3] * vibratoRatio;

    _applyEnvelope(
      targetVolumes: [
        targetChordVol,
        targetChordVol,
        targetChordVol,
        targetMelodyVol,
      ],
      dt: safeDt,
    );

    final outFreqs = [
      _voiceFreqs[0],
      _voiceFreqs[1],
      _voiceFreqs[2],
      modulatedMelodyFreq,
    ];

    return TwoHandParams(
      chord: chord,
      freqs: outFreqs,
      volumes: List<double>.from(_voiceVolumes),
      melodyFreq: _voiceFreqs[3],
      melodyVolume: _voiceVolumes[3],
      filterBrightness: _brightness,
      cutoffHz: _cutoffFromBrightness(_brightness),
      vibratoDepth: _vibratoDepth,
      fingerCount: fingerCount,
      isArpeggio: isArpeggio,
      gate: hasChord || hasMelody,
    );
  }

  void reset() {
    _selectedDegree = 1;
    _arpTimer = 0.0;
    _arpStep = 0;
    _brightness = 1.0;
    _vibratoDepth = 0.0;
    _vibratoPhase = 0.0;
    for (var i = 0; i < _voiceVolumes.length; i++) {
      _voiceVolumes[i] = 0.0;
    }
  }

  double _quantizeMelodyToKey(double normalizedX) {
    final scale = _key.mode.semitones;
    const octaves = 2;
    final totalSteps = octaves * scale.length;
    final step = (normalizedX * totalSteps).floor().clamp(0, totalSteps - 1);
    final octave = step ~/ scale.length;
    final degree = step % scale.length;
    final midi = (4 + 1 + octave) * 12 + _key.root.semitoneOffset + scale[degree];
    return midiToFreq(midi);
  }

  double _cutoffFromBrightness(double brightness) {
    final b = brightness.clamp(0.0, 1.0);
    // Exponential feel across human hearing range.
    final minLog = log(defaultMinCutoffHz);
    final maxLog = log(min(defaultMaxCutoffHz, max(preset.baseCutoffHz, defaultMinCutoffHz * 2)));
    return exp(minLog + (maxLog - minLog) * b);
  }

  void _applyEnvelope({
    required List<double> targetVolumes,
    required double dt,
  }) {
    final attackAlpha =
        (1.0 - exp(-dt / max(preset.attackSeconds, 0.005))).clamp(0.02, 1.0);
    final releaseAlpha =
        (1.0 - exp(-dt / max(preset.releaseSeconds, 0.005))).clamp(0.01, 1.0);

    for (var i = 0; i < 4; i++) {
      final target = targetVolumes[i];
      final current = _voiceVolumes[i];
      final alpha = target > current ? attackAlpha : releaseAlpha;
      final next = current + (target - current) * alpha;
      _voiceVolumes[i] = next < 0.0005 && target == 0.0 ? 0.0 : next;
    }
  }
}
