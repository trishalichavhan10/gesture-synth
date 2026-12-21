import 'dart:math';

import '../tracking/hand_frame.dart';
import '../tracking/hands_frame.dart';

/// Pure-Dart role assigner for up to two tracked hands (after selfie mirroring).
///
/// - 0 hands: returns [HandsFrame.empty].
/// - 1 hand: always assigned [HandRole.chord] (so auto-arpeggio engages).
/// - 2 hands: leftmost palm X is [HandRole.chord], rightmost is [HandRole.melody].
///   Once two hands have roles, if they cross, roles are held for [swapHoldSeconds]
///   (default 300 ms) before swapping so brief crossings don't cause chord jumps.
class HandRoleAssigner {
  static const double defaultSwapHoldSeconds = 0.30;

  final double swapHoldSeconds;

  Point<double>? _prevChordPalm;
  Point<double>? _prevMelodyPalm;
  double _pendingSwapSeconds = 0.0;

  HandRoleAssigner({
    this.swapHoldSeconds = defaultSwapHoldSeconds,
  });

  HandsFrame assign(List<HandFrame> rawHands, {double dt = 1.0 / 60.0}) {
    final valid = [
      for (final h in rawHands)
        if (h.pts.length >= HandFrame.landmarkCount) h,
    ];

    if (valid.isEmpty) {
      reset();
      return HandsFrame.empty;
    }

    if (valid.length == 1) {
      _pendingSwapSeconds = 0.0;
      _prevChordPalm = valid.first.pts[HandFrame.palmCentreIndex];
      _prevMelodyPalm = null;
      return HandsFrame([
        TrackedHand(frame: valid.first, role: HandRole.chord),
      ]);
    }

    final h0 = valid[0];
    final h1 = valid[1];
    final p0 = h0.pts[HandFrame.palmCentreIndex];
    final p1 = h1.pts[HandFrame.palmCentreIndex];

    // If we didn't previously track both hands, assign directly by mirrored X.
    if (_prevChordPalm == null || _prevMelodyPalm == null) {
      return _assignByPosition(h0, h1, p0, p1);
    }

    // Match incoming hands to previous roles using minimum total 2D distance
    // (Hungarian for N=2).
    final keepDist =
        p0.distanceTo(_prevChordPalm!) + p1.distanceTo(_prevMelodyPalm!);
    final flipDist =
        p1.distanceTo(_prevChordPalm!) + p0.distanceTo(_prevMelodyPalm!);

    final chordCandidate = keepDist <= flipDist ? h0 : h1;
    final melodyCandidate = keepDist <= flipDist ? h1 : h0;
    final chordPalm = chordCandidate.pts[HandFrame.palmCentreIndex];
    final melodyPalm = melodyCandidate.pts[HandFrame.palmCentreIndex];

    // Check whether hands have crossed horizontally (chord hand is now right of melody).
    if (chordPalm.x > melodyPalm.x) {
      _pendingSwapSeconds += dt > 0 ? dt : 0.0;
      if (_pendingSwapSeconds >= swapHoldSeconds) {
        // Held crossed long enough: commit the role swap!
        _pendingSwapSeconds = 0.0;
        _prevChordPalm = melodyPalm;
        _prevMelodyPalm = chordPalm;
        return HandsFrame([
          TrackedHand(frame: melodyCandidate, role: HandRole.chord),
          TrackedHand(frame: chordCandidate, role: HandRole.melody),
        ]);
      }
      // Still inside hold window: keep existing roles to prevent jumping.
      _prevChordPalm = chordPalm;
      _prevMelodyPalm = melodyPalm;
      return HandsFrame([
        TrackedHand(frame: chordCandidate, role: HandRole.chord),
        TrackedHand(frame: melodyCandidate, role: HandRole.melody),
      ]);
    }

    // Not crossed: cancel any pending swap and keep roles.
    _pendingSwapSeconds = 0.0;
    _prevChordPalm = chordPalm;
    _prevMelodyPalm = melodyPalm;
    return HandsFrame([
      TrackedHand(frame: chordCandidate, role: HandRole.chord),
      TrackedHand(frame: melodyCandidate, role: HandRole.melody),
    ]);
  }

  HandsFrame _assignByPosition(
    HandFrame h0,
    HandFrame h1,
    Point<double> p0,
    Point<double> p1,
  ) {
    _pendingSwapSeconds = 0.0;
    if (p0.x <= p1.x) {
      _prevChordPalm = p0;
      _prevMelodyPalm = p1;
      return HandsFrame([
        TrackedHand(frame: h0, role: HandRole.chord),
        TrackedHand(frame: h1, role: HandRole.melody),
      ]);
    }
    _prevChordPalm = p1;
    _prevMelodyPalm = p0;
    return HandsFrame([
      TrackedHand(frame: h1, role: HandRole.chord),
      TrackedHand(frame: h0, role: HandRole.melody),
    ]);
  }

  void reset() {
    _prevChordPalm = null;
    _prevMelodyPalm = null;
    _pendingSwapSeconds = 0.0;
  }
}
