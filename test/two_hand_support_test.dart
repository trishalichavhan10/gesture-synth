import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gesture_synth/features/audio/chords.dart';
import 'package:gesture_synth/features/audio/presets.dart';
import 'package:gesture_synth/features/gestures/hand_role_assigner.dart';
import 'package:gesture_synth/features/gestures/two_hand_mapper.dart';
import 'package:gesture_synth/features/tracking/hands_frame.dart';

void main() {
  group('HandRoleAssigner', () {
    test('assigns single visible hand to chord role', () {
      final assigner = HandRoleAssigner();
      final hand = syntheticHandWithFingers(
        const Point<double>(0.75, 0.5),
        extendedFingers: 3,
      );

      final result = assigner.assign([hand]);
      expect(result.count, 1);
      expect(result.chordHand, isNotNull);
      expect(result.melodyHand, isNull);
    });

    test('assigns left hand to chord and right hand to melody', () {
      final assigner = HandRoleAssigner();
      final right = syntheticHandWithFingers(
        const Point<double>(0.78, 0.5),
        extendedFingers: 2,
      );
      final left = syntheticHandWithFingers(
        const Point<double>(0.22, 0.5),
        extendedFingers: 4,
      );

      // Even when passed in reversed order, roles follow mirrored X position.
      final result = assigner.assign([right, left]);
      expect(result.count, 2);
      expect(result.chordHand!.pts[9].x, closeTo(0.22, 1e-6));
      expect(result.melodyHand!.pts[9].x, closeTo(0.78, 1e-6));
    });

    test('holds roles for 300ms when hands cross before swapping', () {
      final assigner = HandRoleAssigner(swapHoldSeconds: 0.30);

      // Initial positions: A on left (chord), B on right (melody).
      final a0 = syntheticHandWithFingers(
        const Point<double>(0.25, 0.5),
        extendedFingers: 1,
      );
      final b0 = syntheticHandWithFingers(
        const Point<double>(0.75, 0.5),
        extendedFingers: 2,
      );
      final initial = assigner.assign([a0, b0], dt: 0.05);
      expect(initial.chordHand!.pts[9].x, closeTo(0.25, 1e-6));

      // Move smoothly toward and past the centre so nearest-neighbour tracks identity.
      final aApproach = syntheticHandWithFingers(
        const Point<double>(0.48, 0.45),
        extendedFingers: 1,
      );
      final bApproach = syntheticHandWithFingers(
        const Point<double>(0.52, 0.55),
        extendedFingers: 2,
      );
      final approach = assigner.assign([aApproach, bApproach], dt: 0.05);
      expect(approach.chordHand!.pts[9].x, closeTo(0.48, 1e-6));

      final aMid = syntheticHandWithFingers(
        const Point<double>(0.55, 0.45),
        extendedFingers: 1,
      );
      final bMid = syntheticHandWithFingers(
        const Point<double>(0.45, 0.55),
        extendedFingers: 2,
      );

      // Crossed for 200ms (< 300ms): roles must NOT swap yet.
      HandsFrame held = initial;
      for (var i = 0; i < 4; i++) {
        held = assigner.assign([aMid, bMid], dt: 0.05);
      }
      expect(held.chordHand!.pts[9].x, closeTo(0.55, 1e-6));
      expect(held.melodyHand!.pts[9].x, closeTo(0.45, 1e-6));

      // Held crossed another 150ms (total 350ms >= 300ms): roles swap now!
      HandsFrame swapped = held;
      for (var i = 0; i < 3; i++) {
        swapped = assigner.assign([aMid, bMid], dt: 0.05);
      }
      expect(swapped.chordHand!.pts[9].x, closeTo(0.45, 1e-6));
      expect(swapped.melodyHand!.pts[9].x, closeTo(0.55, 1e-6));
    });

    test('cancels pending swap if hands uncross before 300ms', () {
      final assigner = HandRoleAssigner(swapHoldSeconds: 0.30);
      final a0 = syntheticHandWithFingers(
        const Point<double>(0.25, 0.5),
        extendedFingers: 1,
      );
      final b0 = syntheticHandWithFingers(
        const Point<double>(0.75, 0.5),
        extendedFingers: 2,
      );
      assigner.assign([a0, b0], dt: 0.05);

      // Cross briefly for 150ms.
      final aCross = syntheticHandWithFingers(
        const Point<double>(0.55, 0.5),
        extendedFingers: 1,
      );
      final bCross = syntheticHandWithFingers(
        const Point<double>(0.45, 0.5),
        extendedFingers: 2,
      );
      for (var i = 0; i < 3; i++) {
        assigner.assign([aCross, bCross], dt: 0.05);
      }

      // Uncross back.
      final aBack = syntheticHandWithFingers(
        const Point<double>(0.40, 0.5),
        extendedFingers: 1,
      );
      final bBack = syntheticHandWithFingers(
        const Point<double>(0.60, 0.5),
        extendedFingers: 2,
      );
      final back = assigner.assign([aBack, bBack], dt: 0.05);
      expect(back.chordHand!.pts[9].x, closeTo(0.40, 1e-6));
      expect(back.melodyHand!.pts[9].x, closeTo(0.60, 1e-6));
    });
  });

  group('TwoHandMapper.mapHandsFrame', () {
    test('closed fist keeps chord sustaining at low volume', () {
      final mapper = TwoHandMapper(
        key: const MusicalKey(root: MusicalKeyRoot.c, mode: KeyMode.major),
        preset: SynthPreset.brightSynth,
      );
      final open = HandsFrame([
        TrackedHand(
          frame: syntheticHandWithFingers(
            const Point<double>(0.25, 0.5),
            extendedFingers: 4, // F (IV)
          ),
          role: HandRole.chord,
        ),
      ]);
      for (var i = 0; i < 30; i++) {
        mapper.mapHandsFrame(open, dt: 0.02);
      }

      final fist = HandsFrame([
        TrackedHand(
          frame: syntheticHandWithFingers(
            const Point<double>(0.25, 0.5),
            extendedFingers: 0,
          ),
          role: HandRole.chord,
        ),
      ]);
      var result = mapper.mapHandsFrame(fist, dt: 0.05);
      for (var i = 0; i < 40; i++) {
        result = mapper.mapHandsFrame(fist, dt: 0.05);
      }

      expect(result.chord.displayLabel, 'F (IV)');
      expect(result.gate, isTrue);
      expect(result.volumes[0], greaterThan(0.01));
      expect(
        result.volumes[0],
        closeTo(TwoHandMapper.defaultChordFistSustainGain, 0.01),
      );
      expect(result.volumes[0], lessThan(TwoHandMapper.defaultChordVoiceGain));
    });

    test('single chord hand auto-plays arpeggio', () {
      final mapper = TwoHandMapper(
        key: const MusicalKey(root: MusicalKeyRoot.c, mode: KeyMode.major),
      );
      final single = HandsFrame([
        TrackedHand(
          frame: syntheticHandWithFingers(
            const Point<double>(0.3, 0.5),
            extendedFingers: 1,
          ),
          role: HandRole.chord,
        ),
      ]);

      final notes = <int>{};
      for (var i = 0; i < 40; i++) {
        final p = mapper.mapHandsFrame(single, dt: 0.05);
        expect(p.isArpeggio, isTrue);
        notes.add(p.melodyFreq.round());
      }
      expect(notes.length, greaterThanOrEqualTo(3));
    });

    test('melody hand Y drives filter brightness and pinch adds vibrato', () {
      final mapper = TwoHandMapper(
        key: const MusicalKey(root: MusicalKeyRoot.c, mode: KeyMode.major),
      );
      final chord = syntheticHandWithFingers(
        const Point<double>(0.2, 0.5),
        extendedFingers: 6, // Am (vi)
      );

      final highOpen = HandsFrame([
        TrackedHand(frame: chord, role: HandRole.chord),
        TrackedHand(
          frame: syntheticHandWithFingers(
            const Point<double>(0.8, 0.15), // high Y -> bright
            extendedFingers: 2,
            pinchAmount: 0.0, // unpinched -> low vibrato
          ),
          role: HandRole.melody,
        ),
      ]);
      var openParams = mapper.mapHandsFrame(highOpen);
      for (var i = 0; i < 30; i++) {
        openParams = mapper.mapHandsFrame(highOpen);
      }

      final lowPinched = HandsFrame([
        TrackedHand(frame: chord, role: HandRole.chord),
        TrackedHand(
          frame: syntheticHandWithFingers(
            const Point<double>(0.8, 0.85), // low Y -> darker
            extendedFingers: 2,
            pinchAmount: 1.0, // pinched -> vibrato!
          ),
          role: HandRole.melody,
        ),
      ]);
      var pinchedParams = mapper.mapHandsFrame(lowPinched);
      var maxVibDeviation = 0.0;
      for (var i = 0; i < 40; i++) {
        pinchedParams = mapper.mapHandsFrame(lowPinched);
        maxVibDeviation = max(
          maxVibDeviation,
          (pinchedParams.freqs[3] - pinchedParams.melodyFreq).abs(),
        );
      }

      expect(openParams.isArpeggio, isFalse);
      expect(openParams.chord.displayLabel, 'Am (vi)');
      expect(
        pinchedParams.filterBrightness,
        lessThan(openParams.filterBrightness),
      );
      expect(pinchedParams.cutoffHz, lessThan(openParams.cutoffHz));
      expect(pinchedParams.vibratoDepth, greaterThan(openParams.vibratoDepth));
      expect(maxVibDeviation, greaterThan(1.0));
    });
  });
}
