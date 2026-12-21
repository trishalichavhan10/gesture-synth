import 'package:flutter_test/flutter_test.dart';
import 'package:gesture_synth/widgets/note_display.dart';

void main() {
  group('freqToNoteName', () {
    test('maps standard reference frequencies', () {
      expect(freqToNoteName(440.0), 'A4');
      expect(freqToNoteName(261.63), 'C4');
      expect(freqToNoteName(523.25), 'C5');
      expect(freqToNoteName(277.18), 'C#4');
      expect(freqToNoteName(110.0), 'A2');
    });

    test('returns placeholder for non-positive or non-finite values', () {
      expect(freqToNoteName(0.0), '--');
      expect(freqToNoteName(-100.0), '--');
      expect(freqToNoteName(double.nan), '--');
      expect(freqToNoteName(double.infinity), '--');
    });
  });
}
