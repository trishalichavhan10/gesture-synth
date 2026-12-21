import 'hand_frame.dart';

/// Musical role assigned to a tracked hand after mirroring.
enum HandRole { chord, melody }

/// A single 21-landmark hand paired with its assigned musical [role].
class TrackedHand {
  final HandFrame frame;
  final HandRole role;

  const TrackedHand({
    required this.frame,
    required this.role,
  });
}

/// Pure-Dart container holding up to two tracked hands with assigned roles.
///
/// [HandFrame] remains unchanged for single-hand and touch fallback code.
class HandsFrame {
  static const HandsFrame empty = HandsFrame([]);

  final List<TrackedHand> hands;

  const HandsFrame(this.hands);

  bool get isEmpty => hands.isEmpty;
  bool get isSingleHand => hands.length == 1;
  bool get isTwoHands => hands.length >= 2;
  int get count => hands.length;

  HandFrame? get chordHand {
    for (final hand in hands) {
      if (hand.role == HandRole.chord) return hand.frame;
    }
    return null;
  }

  HandFrame? get melodyHand {
    for (final hand in hands) {
      if (hand.role == HandRole.melody) return hand.frame;
    }
    return null;
  }

  List<HandFrame> get rawFrames => [for (final hand in hands) hand.frame];
}
