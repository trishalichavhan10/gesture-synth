import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gesture_synth/features/audio/chords.dart';
import 'package:gesture_synth/features/audio/presets.dart';
import 'package:gesture_synth/features/gestures/two_hand_mapper.dart';

void main() {
  group('buildDiatonicChords', () {
    test('builds C major triads I through vii°', () {
      final chords = buildDiatonicChords(
        const MusicalKey(root: MusicalKeyRoot.c, mode: KeyMode.major),
      );
      expect(chords, hasLength(7));
      expect(chords.map((c) => c.displayLabel).toList(), [
        'C (I)',
        'Dm (ii)',
        'Em (iii)',
        'F (IV)',
        'G (V)',
        'Am (vi)',
        'Bdim (vii°)',
      ]);
    });

    test('builds A minor triads i through VII', () {
      final chords = buildDiatonicChords(
        const MusicalKey(root: MusicalKeyRoot.a, mode: KeyMode.minor),
      );
      expect(chords, hasLength(7));
      expect(chords[0].displayLabel, 'Am (i)');
      expect(chords[1].displayLabel, 'Bdim (ii°)');
      expect(chords[2].displayLabel, 'C (III)');
      expect(chords[5].displayLabel, 'F (VI)');
      expect(chords[6].displayLabel, 'G (VII)');
    });
  });

  group('countExtendedFingers', () {
    test('counts 0 through 6 extended fingers on synthetic hands', () {
      const palm = Point<double>(0.3, 0.5);
      for (var expected = 0; expected <= 6; expected++) {
        final hand = syntheticHandWithFingers(palm, extendedFingers: expected);
        expect(countExtendedFingers(hand), expected);
      }
    });
  });

  group('TwoHandMapper', () {
    test('left hand finger count selects chord degree (1..6)', () {
      final mapper = TwoHandMapper(
        key: const MusicalKey(root: MusicalKeyRoot.c, mode: KeyMode.major),
      );
      final left = syntheticHandWithFingers(
        const Point<double>(0.25, 0.5),
        extendedFingers: 6,
      );
      final params = mapper.map([left]);
      expect(params.chord.displayLabel, 'Am (vi)');
      expect(params.gate, isTrue);
      expect(params.isArpeggio, isTrue);
    });

    test('single hand triggers auto-arpeggio that cycles notes over time', () {
      final mapper = TwoHandMapper(
        key: const MusicalKey(root: MusicalKeyRoot.c, mode: KeyMode.major),
        preset: SynthPreset.brightSynth,
      );
      final hand = syntheticHandWithFingers(
        const Point<double>(0.3, 0.5),
        extendedFingers: 1,
      );

      final seen = <int>{};
      for (var i = 0; i < 60; i++) {
        final p = mapper.map([hand], dt: 0.05);
        expect(p.isArpeggio, isTrue);
        seen.add(p.melodyFreq.round());
      }
      expect(seen.length, greaterThanOrEqualTo(3));
    });

    test('two hands control chord and melody independently with pinch filter',
        () {
      final mapper = TwoHandMapper(
        key: const MusicalKey(root: MusicalKeyRoot.c, mode: KeyMode.major),
      );
      final left = syntheticHandWithFingers(
        const Point<double>(0.2, 0.5),
        extendedFingers: 4, // IV = F
      );
      final rightOpen = syntheticHandWithFingers(
        const Point<double>(0.85, 0.5),
        extendedFingers: 2,
        pinchAmount: 0.0,
      );
      final rightPinched = syntheticHandWithFingers(
        const Point<double>(0.85, 0.5),
        extendedFingers: 2,
        pinchAmount: 1.0,
      );

      var openParams = mapper.map([left, rightOpen]);
      for (var i = 0; i < 20; i++) {
        openParams = mapper.map([left, rightOpen]);
      }
      expect(openParams.isArpeggio, isFalse);
      expect(openParams.chord.displayLabel, 'F (IV)');

      var pinchedParams = mapper.map([left, rightPinched]);
      for (var i = 0; i < 20; i++) {
        pinchedParams = mapper.map([left, rightPinched]);
      }
      expect(
        pinchedParams.filterBrightness,
        lessThan(openParams.filterBrightness),
      );
      expect(pinchedParams.cutoffHz, lessThan(openParams.cutoffHz));
    });

    test('fist silences chord when no melody hand is present', () {
      final mapper = TwoHandMapper(preset: SynthPreset.pluck);
      final fist = syntheticHandWithFingers(
        const Point<double>(0.3, 0.5),
        extendedFingers: 0,
      );
      var params = mapper.map([fist]);
      for (var i = 0; i < 40; i++) {
        params = mapper.map([fist]);
      }
      expect(params.gate, isFalse);
      expect(params.overallVolume, closeTo(0.0, 0.001));
    });
  });
}
