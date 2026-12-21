import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gesture_synth/features/audio/scales.dart';
import 'package:gesture_synth/features/gestures/gesture_mapper.dart';
import 'package:gesture_synth/features/tracking/hand_frame.dart';

import 'helpers/fake_hand_frames.dart';

void main() {
  group('HandFrame.synthetic', () {
    test('creates 21 landmarks with wrist below palm', () {
      const palm = Point<double>(0.5, 0.5);
      final frame = HandFrame.synthetic(palm, open: true);

      expect(frame.pts, hasLength(21));
      expect(frame.pts[HandFrame.palmCentreIndex], palm);
      expect(frame.pts[HandFrame.wristIndex].y, greaterThan(palm.y));
    });

    test('places fingertips closer to palm when closed', () {
      const palm = Point<double>(0.5, 0.5);
      final open = HandFrame.synthetic(palm, open: true);
      final closed = HandFrame.synthetic(palm, open: false);

      for (final i in HandFrame.fingerTipIndices) {
        expect(
          closed.pts[i].distanceTo(palm),
          lessThan(open.pts[i].distanceTo(palm)),
        );
      }
    });
  });

  group('GestureMapper', () {
    test('open hand opens gate and drives volume from openness', () {
      final mapper = GestureMapper();
      final frame = openHandAt(0.0, 0.5);

      var params = mapper.map(frame);
      expect(params.gate, isTrue);
      // Exponential smoothing: first call moves part-way from 0.
      expect(params.volume, greaterThan(0.0));
      expect(params.volume, lessThan(0.6));

      for (var i = 0; i < 60; i++) {
        params = mapper.map(frame);
      }
      expect(params.openness, greaterThan(0.35));
      expect(params.volume, closeTo(0.6, 0.02));
    });

    test('closed fist closes gate and silences volume', () {
      final mapper = GestureMapper();
      for (var i = 0; i < 40; i++) {
        mapper.map(openHandAt(0.5, 0.1));
      }

      var params = mapper.map(fistAt(0.5, 0.1));
      expect(params.gate, isFalse);

      for (var i = 0; i < 60; i++) {
        params = mapper.map(fistAt(0.5, 0.1));
      }
      expect(params.openness, lessThanOrEqualTo(0.35));
      expect(params.volume, closeTo(0.0, 0.001));
    });

    test('palm X quantizes pitch across 3 pentatonic octaves from C4', () {
      final mapper = GestureMapper(scale: MusicalScale.pentatonic);

      // Far left -> degree 0 (C4 = 261.63 Hz), y = 1.0 (no vibrato).
      var low = mapper.map(openHandAt(0.0, 1.0));
      for (var i = 0; i < 60; i++) {
        low = mapper.map(openHandAt(0.0, 1.0));
      }
      expect(low.noteFreq, closeTo(261.63, 0.1));
      expect(low.freq, closeTo(261.63, 0.1));

      // Far right -> 3rd octave, last pentatonic degree (33 semitones above C4).
      var high = mapper.map(openHandAt(1.0, 1.0));
      for (var i = 0; i < 60; i++) {
        high = mapper.map(openHandAt(1.0, 1.0));
      }
      final expectedHigh = 261.63 * pow(2.0, 33 / 12.0).toDouble();
      expect(high.noteFreq, closeTo(expectedHigh, 0.5));
      expect(high.noteFreq, greaterThan(low.noteFreq));
    });

    test('palm Y controls vibrato depth (top = deep, bottom = none)', () {
      final topMapper = GestureMapper();
      final bottomMapper = GestureMapper();

      var top = topMapper.map(openHandAt(0.2, 0.0));
      var bottom = bottomMapper.map(openHandAt(0.2, 1.0));
      var maxDeviation = 0.0;
      for (var i = 0; i < 60; i++) {
        top = topMapper.map(openHandAt(0.2, 0.0));
        bottom = bottomMapper.map(openHandAt(0.2, 1.0));
        maxDeviation = max(maxDeviation, (top.freq - top.noteFreq).abs());
      }

      expect(top.gate, isTrue);
      expect(bottom.gate, isTrue);
      expect(top.vibratoDepth, closeTo(1.0, 0.01));
      expect(bottom.vibratoDepth, closeTo(0.0, 0.01));
      expect(maxDeviation, greaterThan(1.0));
      expect(bottom.freq, closeTo(bottom.noteFreq, 1e-6));
    });

    test('null hand multiplies volume by 0.8 each call and closes gate', () {
      final mapper = GestureMapper();
      var params = mapper.map(openHandAt(0.3, 0.0));
      for (var i = 0; i < 60; i++) {
        params = mapper.map(openHandAt(0.3, 0.0));
      }
      final beforeNull = params.volume;
      final vibBeforeNull = params.vibratoDepth;
      expect(beforeNull, greaterThan(0.5));

      final afterOneNull = mapper.map(null);
      expect(afterOneNull.gate, isFalse);
      expect(afterOneNull.volume, closeTo(beforeNull * 0.8, 1e-6));
      expect(afterOneNull.vibratoDepth, closeTo(vibBeforeNull * 0.8, 1e-6));

      final afterTwoNull = mapper.map(null);
      expect(afterTwoNull.volume, closeTo(beforeNull * 0.8 * 0.8, 1e-6));
    });

    test('switching scale changes mapped pitch immediately for the same X', () {
      final mapper = GestureMapper(scale: MusicalScale.pentatonic);
      // At x = 0.15: pentatonic step 2 (E4, +4) vs chromatic step 5 (F4, +5).
      final diffFrame = openHandAt(0.15, 1.0);

      var pent = mapper.map(diffFrame);
      for (var i = 0; i < 60; i++) {
        pent = mapper.map(diffFrame);
      }
      final expectedPent = 261.63 * pow(2.0, 4 / 12.0).toDouble();
      expect(pent.noteFreq, closeTo(expectedPent, 0.5));

      mapper.scale = MusicalScale.chromatic;
      var chrom = mapper.map(diffFrame);
      expect(chrom.noteFreq, greaterThan(pent.noteFreq));
      for (var i = 0; i < 60; i++) {
        chrom = mapper.map(diffFrame);
      }
      final expectedChrom = 261.63 * pow(2.0, 5 / 12.0).toDouble();
      expect(chrom.noteFreq, closeTo(expectedChrom, 0.5));
    });
  });
}
